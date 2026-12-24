----------------------------------------------------------------------
-- Angry Owl Nest - Replication of records
--
-- Modules declare record kinds (one record per character for "char",
-- "prof", "cd"...). Replica keeps every client's copy of the guild's
-- records in step (docs/ARCHITECTURE.md §6):
--
--   hello  GUILD, at login and every 15 min: per kind, a count and a digest
--   invq   WHISPER: "send me your inventory of kind K"
--   inv    WHISPER: { id = revision } pages
--   get    WHISPER: the ids we lack or hold older
--   rec    a record; GUILD when its owner publishes, WHISPER when answering
--
-- A record is the author's own word. A copy that did not come from its
-- author is kept as unconfirmed, unless an officer vouches for it; a
-- confirmed copy is never replaced by an unconfirmed one.
-- Forgery guards (developer review of v0.19.0, findings 1-3):
--   * a relayed copy of one of MY records is never stored unless an officer
--     vouches for it (I am the source of my own records), and never sent on;
--   * kinds whose author must be an officer (CONFIRMED_ONLY) are only read
--     from confirmed copies: a record "by an officer" sent by someone else
--     counts once the officer (or another officer) confirms it;
--   * a record whose own stamp `u` is in the future is refused (it would win
--     every "newest" choice for ever).
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Guild, Store = ns.Util, ns.Schema, ns.Bus, ns.Guild, ns.Store
local Replica = ns:Module("Replica", { deps = { "Protocol" } })
ns.Replica = Replica

Replica.HELLO_DELAY = 15
Replica.HELLO_EVERY = 15 * 60
Replica.INV_PAGE = 120
Replica.GET_MAX = 24
Replica.PULL_LOCK = 30          -- seconds one kind is pulled from one peer at a time
Replica.HELLO_KINDS = 32          -- kinds in a hello's `k`; more go in `k2` (D56)
Replica.REPLY_JITTER = { 2, 8 } -- seconds before answering a hello
-- Kinds pulled first after a login or a wipe (smaller number first; others after).
Replica.FIRST = { rules = 1, team = 1.5, evt = 2, rsvp = 3, gst = 4, char = 5, sr = 6, hrd = 7, avail = 8, news = 9, charter = 10 }
-- Read again from the author when the copy came through someone else: an older
-- version passes a record on without the fields it does not know (D127).
Replica.FIRST_HAND = { evt = true }
Replica.CONFIRMED_ONLY = {
    rules = true, banmod = true, spend = true, lh = true, lhs = true, srl = true, hrd = true, news = true,
    annc = true, rcls = true, att = true, don = true, charter = true, fchart = true, guide = true, guidemod = true,
    kosmod = true, shop = true, farm = true, pick = true, team = true, talk = true,
    trial = true, trop = true, esb = true, esl = true, sri = true,
}

-- A record's own stamp (field u) must not be in the future.
local function stampOk(data)
    return type(data) ~= "table" or type(data.u) ~= "number" or Util.StampOk(data.u)
end
Replica._StampOk = stampOk

local kinds = {}
local kindOrder = {}
local pullLock = {}             -- [kind] = expires at
local repliedTo = {}            -- [senderKey] = time we last answered their hello
local officerHello = {}         -- [kind] = an officer whose hello the pull lock skipped

local clock = function() return (GetTime and GetTime()) or 0 end
Replica._SetClock = function(fn) clock = fn end

-- Answers are rate-limited per asker, so one client cannot make everybody
-- send the whole guild's data again and again.
Replica.ANSWER_WINDOW = 60
Replica.ANSWER_INV_PER_KIND = 2     -- inventories per asker per window, per kind of record
                                    -- (the number of kinds is fixed by our code, not by the asker)
Replica.ANSWER_REC_MAX = 150        -- records per asker per window
local answered = {}                 -- [senderKey] = { since, inv, rec }

local function allow(senderKey, what, n)
    local now = clock()
    local a = answered[senderKey]
    if not a or now - a.since > Replica.ANSWER_WINDOW then
        a = { since = now, inv = 0, rec = 0 }
        answered[senderKey] = a
    end
    local cap = (what == "inv") and (Replica.ANSWER_INV_PER_KIND * math.max(1, #kindOrder)) or Replica.ANSWER_REC_MAX
    if a[what] + n > cap then return false end
    a[what] = a[what] + n
    return true
end

-- The records of `kind` in the current guild, or nil outside a guild.
local function bucket(kind)
    local name = Guild.Name()
    if not name then return nil end
    return Store.Sub(Store.Guild(name).records, kind)
end
Replica.Bucket = bucket

----------------------------------------------------------------------
-- Declaring kinds
----------------------------------------------------------------------
-- def = {
--   schema   ns.Schema spec of the record's data
--   max      most records kept (default 600)
--   idOk     fn(id, author) -> bool; default: id is the author's key
--   onChange fn(id, rec) after a record was stored or replaced
--   restore  fn(id, data) when a copy of one of MY records comes back from a
--            guildmate (D51: a lost SavedVariables file, a new PC): the
--            module takes it back into its own data if it is newer, so my
--            next publish continues it instead of overwriting it
--   officers true: officers only (D132). Sent on the officers' add-on channel,
--            given to and kept by officers, absent from other players' hellos
--   days     a record older than this is dropped everywhere
-- }
function Replica.Kind(kind, def)
    assert(type(kind) == "string" and #kind <= 16 and not kinds[kind], "bad or duplicate record kind")
    assert(def.schema, "schema required")
    def.max = def.max or 600
    def.idOk = def.idOk or function(id, author) return id == author end
    kinds[kind] = def
    kindOrder[#kindOrder + 1] = kind
end

-- Set a kind's restore function (see Replica.Kind), once the module's own data is reachable.
function Replica.OnRestore(kind, fn)
    assert(kinds[kind], "unknown kind")
    kinds[kind].restore = fn
end

-- For a module's restore function: take `data` back into `t[key]` when it is
-- newer (field u). Returns true when it did.
function Replica.TakeBack(t, key, data)
    local mine = t[key]
    if not stampOk(data) then return false end
    if type(mine) == "table" and (mine.u or 0) >= (data.u or 0) then return false end
    t[key] = data
    return true
end

function Replica.Get(kind, id)
    local b = bucket(kind)
    return b and b[id] or nil
end

-- Every record of a kind, as pairs(id, rec). A filter (Rules: revoked
-- players, D84) can hide records; EachRaw sees them all.
local filter
function Replica.SetFilter(fn) filter = fn end
local function each(kind, useFilter)
    local b = bucket(kind) or {}
    local strict = Replica.CONFIRMED_ONLY[kind]
    if not strict and not (useFilter and filter) then return pairs(b) end
    local id
    return function()
        local rec
        repeat
            id, rec = next(b, id)
            if id == nil then return nil end
            if not strict or rec.c then
                if not (useFilter and filter) then return id, rec end
                local ok, keep = pcall(filter, kind, rec)
                if not ok or keep then return id, rec end
            end
        until false
    end
end
function Replica.EachRaw(kind) return each(kind, false) end
function Replica.Each(kind) return each(kind, true) end

-- Records for officers only (def.officers): may this player hold them?
local function mayHold(def, key) return not def.officers or Guild.IsOfficer(key) end
local function expired(def, rev) return def.days ~= nil and rev < Util.Now() - def.days * 86400 end

-- Count and digest of what we hold of `kind`.
function Replica.Digest(kind)
    local b = bucket(kind)
    if not b then return 0, 0 end
    local def = kinds[kind]
    local parts = {}
    for id, rec in pairs(b) do
        if not (def and expired(def, rec.r)) then parts[#parts + 1] = id .. ":" .. rec.r end
    end
    table.sort(parts)
    return #parts, Util.Adler32(table.concat(parts, ";"))
end

----------------------------------------------------------------------
-- Storing
----------------------------------------------------------------------
-- Store a record if it wins over what we hold. Returns true when stored.
function Replica.Put(kind, id, author, rev, data, confirmed, via)
    local def = kinds[kind]
    local b = bucket(kind)
    if not (def and b) then return false end
    if type(id) ~= "string" or not def.idOk(id, author) then return false end
    if ns.Rules and ns.Rules.StopStoring and ns.Rules.StopStoring(kind) then return false end   -- my access is revoked (D85)
    -- My own records come from me, or from an officer who vouches for them (restore after a lost SavedVariables).
    if not confirmed and author == ns.Transport.MyKey() then return false end
    if not stampOk(data) or expired(def, rev) then return false end
    local old = b[id]
    if old then
        if old.a ~= author then return false end
        if old.c and not confirmed then return false end           -- never downgrade
        if rev < old.r then return false end
        -- Same revision: only a confirmed copy over an unconfirmed one, or the author's own over a passed-on one.
        local better = confirmed and (not old.c or (via == nil and old.via and Replica.FIRST_HAND[kind]))
        if rev == old.r and not better then return false end
    else
        -- A new id: make room, dropping the oldest unconfirmed record first.
        local n, oldestId, oldestRank = 0, nil, nil
        for rid, rec in pairs(b) do
            n = n + 1
            local rank = (rec.c and 2 ^ 41 or 0) + (rec.r or 0)
            if not oldestRank or rank < oldestRank then oldestId, oldestRank = rid, rank end
        end
        if n >= def.max and oldestId then b[oldestId] = nil end
    end
    b[id] = { a = author, r = rev, d = data, c = confirmed and true or false, via = via, at = Util.Now() }
    if def.onChange then
        local ok, err = pcall(def.onChange, id, b[id])
        if not ok then ns.Log("error", "onChange %s: %s", kind, err) end
    end
    if def.restore and via ~= nil and author == ns.Transport.MyKey() then
        local ok, err = pcall(def.restore, id, Util.Copy(data))
        if not ok then ns.Log("error", "restore %s: %s", kind, err) end
    end
    Bus.Emit("Replica.Changed", kind, id)
    return true
end

-- Publish one of my own records: store it (confirmed) and send it to the
-- guild. Its revision is the server time, strictly above the last one.
-- `id` defaults to my key; a kind with several records per author (idOk)
-- may give another id, which idOk must accept for me.
function Replica.Publish(kind, data, id)
    local def = kinds[kind]
    local me = ns.Transport.MyKey()
    if not (def and me) then return false end
    id = id or me
    if not def.idOk(id, me) then return false end
    local clean, err = Schema.Validate(def.schema, data)
    if clean == nil then
        ns.Log("error", "own %s record invalid: %s", kind, tostring(err))
        return false
    end
    local old = Replica.Get(kind, id)
    local rev = math.max(Util.Now(), old and old.r + 1 or 0)
    if not Replica.Put(kind, id, me, rev, clean, true, nil) then return false end
    return ns.Protocol.Send("rec", { k = kind, id = id, r = rev, x = clean }, { channel = def.officers and "OFFICER" or "GUILD", stamp = rev })
end

----------------------------------------------------------------------
-- Messages
----------------------------------------------------------------------
local S = Schema
local KIND = S.Str(16, "^[%a][%w_]*$")
local ID = S.Str(64)

local function sendHello(channel, target)
    if not Guild.InGuild() then return end
    -- Older versions accept at most HELLO_KINDS kinds in `k` and ignore unknown
    -- fields: the kinds after the first HELLO_KINDS go in `k2` (D56), so a
    -- new kind never gets our hellos dropped by an older version.
    local k, k2 = {}, nil
    for i, kind in ipairs(kindOrder) do
        if mayHold(kinds[kind], ns.Transport.MyKey()) then    -- an officers' kind: not a word from the others
            local n, h = Replica.Digest(kind)
            if i <= Replica.HELLO_KINDS then
                k[kind] = { n = n, h = h }
            else
                k2 = k2 or {}
                k2[kind] = { n = n, h = h }
            end
        end
    end
    ns.Protocol.Send("hello", { k = k, k2 = k2, ver = ns.VERSION:sub(1, 24) }, { channel = channel, target = target })
end
Replica.SendHello = sendHello

-- Is this copy worth asking its author for? The digest only compares revisions:
-- it never tells that a copy is unconfirmed or passed on by an older version.
local function wantsAuthor(kind, rec)
    return not rec.c or (Replica.FIRST_HAND[kind] and rec.via ~= nil)
end

local confirmWithAuthor

-- `senderKey` is online: ask for their own copy of what we hold second-hand.
-- Returns true when an officer could confirm copies of `kind` we cannot read yet.
local function askSender(kind, senderKey)
    if not (Replica.CONFIRMED_ONLY[kind] or Replica.FIRST_HAND[kind]) then return false end
    local unread = false
    for id, rec in pairs(bucket(kind) or {}) do
        if rec.a == senderKey and wantsAuthor(kind, rec) then
            confirmWithAuthor(senderKey, kind, id)
        elseif not rec.c and Replica.CONFIRMED_ONLY[kind] then
            unread = true
        end
    end
    return unread and Guild.IsOfficer(senderKey)
end

local function onHello(msg)
    local now = clock()
    local differs = false
    local all = msg.data.k
    if msg.data.k2 then
        all = {}
        for kind, v in pairs(msg.data.k) do all[kind] = v end
        for kind, v in pairs(msg.data.k2) do all[kind] = all[kind] or v end
    end
    -- What players see first is asked first (Kawa 2026-12-19: after a wipe the
    -- events came last): each peer answers its whispers in the order asked.
    local order = {}
    for kind in pairs(all) do order[#order + 1] = kind end
    table.sort(order, function(x, y)
        local px, py = Replica.FIRST[x] or 99, Replica.FIRST[y] or 99
        if px ~= py then return px < py end
        return x < y
    end)
    for _, kind in ipairs(order) do
        local theirs = all[kind]
        if kinds[kind] and mayHold(kinds[kind], ns.Transport.MyKey()) and mayHold(kinds[kind], msg.senderKey) then
            local n, h = Replica.Digest(kind)
            local unread = theirs.n > 0 and askSender(kind, msg.senderKey)
            if theirs.n > 0 and (theirs.h ~= h or unread) then
                differs = differs or theirs.h ~= h
                if (pullLock[kind] or 0) <= now then
                    pullLock[kind] = now + Replica.PULL_LOCK
                    ns.Protocol.Send("invq", { k = kind }, { channel = "WHISPER", target = msg.replyTo })
                elseif Guild.IsOfficer(msg.senderKey) then
                    -- Kept: only an officer can give my own records back (onRecord).
                    officerHello[kind] = msg.replyTo
                end
            elseif theirs.n == 0 and n > 0 then
                differs = true
            end
        end
    end
    -- Answer a guild hello with ours, so a member who just logged in learns
    -- what we hold. Never answer a whispered hello (no ping-pong).
    if differs and msg.channel == "GUILD" and (repliedTo[msg.senderKey] or -math.huge) + 60 < now then
        repliedTo[msg.senderKey] = now
        local lo, hi = Replica.REPLY_JITTER[1], Replica.REPLY_JITTER[2]
        ns.After(lo + math.random() * (hi - lo), function() sendHello("WHISPER", msg.replyTo) end)
    end
end

local function onInvRequest(msg)
    local kind = msg.data.k
    local b = kinds[kind] and bucket(kind)
    if not b or not mayHold(kinds[kind], msg.senderKey) or not allow(msg.senderKey, "inv", 1) then return end
    local ids = {}
    for id, rec in pairs(b) do if not expired(kinds[kind], rec.r) then ids[#ids + 1] = id end end
    table.sort(ids)
    local pages = math.max(1, math.ceil(#ids / Replica.INV_PAGE))
    for p = 1, pages do
        local items = {}
        for i = (p - 1) * Replica.INV_PAGE + 1, math.min(#ids, p * Replica.INV_PAGE) do
            items[ids[i]] = b[ids[i]].r
        end
        ns.Protocol.Send("inv", { k = kind, p = p, np = pages, items = items },
            { channel = "WHISPER", target = msg.replyTo, priority = "bulk" })
    end
end

local function onInventory(msg)
    local kind = msg.data.k
    local b = kinds[kind] and bucket(kind)
    if not b then return end
    local want = {}
    for id, rev in pairs(msg.data.items) do
        local mine = b[id]
        if not mine or mine.r < rev or (mine.r == rev and not mine.c) then want[#want + 1] = id end
    end
    table.sort(want)
    for i = 1, #want, Replica.GET_MAX do
        local ids = {}
        for j = i, math.min(#want, i + Replica.GET_MAX - 1) do ids[#ids + 1] = want[j] end
        ns.Protocol.Send("get", { k = kind, ids = ids }, { channel = "WHISPER", target = msg.replyTo, priority = "bulk" })
    end
end

local function onGet(msg)
    local kind = msg.data.k
    local b = kinds[kind] and bucket(kind)
    if not b or not mayHold(kinds[kind], msg.senderKey) or not allow(msg.senderKey, "rec", #msg.data.ids) then return end
    local iAmOfficer = Guild.IsOfficer(ns.Transport.MyKey())
    for _, id in ipairs(msg.data.ids) do
        local rec = b[id]
        if rec and not (rec.a == ns.Transport.MyKey() and not rec.c) then
            ns.Protocol.Send("rec", { k = kind, id = id, r = rec.r, x = rec.d }, {
                channel = "WHISPER", target = msg.replyTo, priority = "bulk",
                author = rec.a, stamp = rec.r, vouch = iAmOfficer and rec.c or nil,
            })
        end
    end
end

-- A record that reached us second-hand (unconfirmed): ask its author for
-- their own copy, if they are online. At most one request per author a minute.
local askAuthor, askedAt, pendingAsk = {}, {}, {}
function confirmWithAuthor(author, kind, id)
    local m = Guild.Member(author)
    if not (m and m.online) then return end
    askAuthor[author] = askAuthor[author] or {}
    askAuthor[author][kind] = askAuthor[author][kind] or {}
    askAuthor[author][kind][id] = true
    if pendingAsk[author] then return end            -- already scheduled: it will carry this id too
    pendingAsk[author] = true
    -- At most one request per author a minute: wait for the minute if needed.
    local delay = math.max(3 + math.random() * 5, (askedAt[author] or -math.huge) + 60 - clock())
    ns.After(delay, function()
        pendingAsk[author] = nil
        askedAt[author] = clock()
        local wanted = askAuthor[author]
        askAuthor[author] = nil
        for k, set in pairs(wanted or {}) do
            local ids = {}
            for rid in pairs(set) do
                local rec = Replica.Get(k, rid)
                if rec and wantsAuthor(k, rec) and #ids < Replica.GET_MAX then ids[#ids + 1] = rid end
            end
            if #ids > 0 then
                table.sort(ids)
                ns.Protocol.Send("get", { k = k, ids = ids },
                    { channel = "WHISPER", target = Guild.WhisperName(author), priority = "bulk" })
            end
        end
    end)
end
Replica._ConfirmWithAuthor = confirmWithAuthor

local function onRecord(msg)
    local kind, id, rev = msg.data.k, msg.data.id, msg.data.r
    local def = kinds[kind]
    if not def then return end
    if not Util.StampOk(rev) then return end
    -- Records are about guild members only: a made-up name fills nothing.
    if not Guild.IsMember(msg.author) then return end
    if not (mayHold(def, ns.Transport.MyKey()) and mayHold(def, msg.senderKey) and mayHold(def, msg.author)) then return end
    local clean = Schema.Validate(def.schema, msg.data.x)
    if clean == nil then return end
    local stored = Replica.Put(kind, id, msg.author, rev, clean, msg.confirmed,
        msg.senderKey ~= msg.author and msg.senderKey or nil)
    if stored and not msg.confirmed then confirmWithAuthor(msg.author, kind, id) end
    -- My own record from a non-officer is refused (security, 0.20.0): after a
    -- reinstall, ask an officer whose hello the pull lock skipped instead.
    if not stored and not msg.confirmed and msg.author == ns.Transport.MyKey() and officerHello[kind] then
        ns.Protocol.Send("invq", { k = kind }, { channel = "WHISPER", target = officerHello[kind] })
        officerHello[kind] = nil
    end
end

function Replica:OnInitialize()
    local P = ns.Protocol
    P.Register("hello", { channels = { GUILD = true, WHISPER = true }, authority = "any",
        schema = S.Obj({ k = S.Map(KIND, S.Obj({ n = S.Int(0, 100000), h = S.Int(0, 2 ^ 32) }), Replica.HELLO_KINDS),
                         k2 = S.Opt(S.Map(KIND, S.Obj({ n = S.Int(0, 100000), h = S.Int(0, 2 ^ 32) }), 64)),
                         ver = S.Opt(S.Str(24)) }),
        handler = onHello })
    P.Register("invq", { channels = { WHISPER = true }, authority = "any",
        schema = S.Obj({ k = KIND }), handler = onInvRequest })
    P.Register("inv", { channels = { WHISPER = true }, authority = "any",
        schema = S.Obj({ k = KIND, p = S.Int(1, 100), np = S.Int(1, 100),
                         items = S.Map(ID, S.Int(0, 2 ^ 40), Replica.INV_PAGE) }),
        handler = onInventory })
    P.Register("get", { channels = { WHISPER = true }, authority = "any",
        schema = S.Obj({ k = KIND, ids = S.List(ID, Replica.GET_MAX) }), handler = onGet })
    P.Register("rec", { channels = { GUILD = true, OFFICER = true, WHISPER = true }, authority = "self",
        schema = S.Obj({ k = KIND, id = ID, r = S.Int(0, 2 ^ 40), x = S.Raw() }), handler = onRecord })
end

-- Records read back from disk are checked like received ones: a damaged or
-- hand-edited SavedVariables file must not break the interface.
function Replica.CheckStored()
    local dropped = 0
    for kind, def in pairs(kinds) do
        local b = bucket(kind)
        -- No longer an officer (only when the game clearly says so): the officers' records go.
        local mine = ns.Transport.MyKey()
        local out = def.officers and Guild.officerChatPrivate and Guild.Member(mine) and not Guild.IsOfficer(mine)
        if b then
            for id, rec in pairs(b) do
                local ok = not out and not (type(rec) == "table" and Util.Int(rec.r, 0) and expired(def, rec.r)) and type(id) == "string" and type(rec) == "table" and type(rec.a) == "string"
                    and Util.Int(rec.r, 0) and def.idOk(id, rec.a)
                local clean = ok and Schema.Validate(def.schema, rec.d)
                if clean and not stampOk(clean) then clean = nil end
                if clean and rec.a == ns.Transport.MyKey() and rec.c ~= true then clean = nil end
                if clean then
                    rec.d, rec.c = clean, rec.c == true
                else
                    b[id] = nil
                    dropped = dropped + 1
                end
            end
        end
    end
    if dropped > 0 then ns.Log("warn", "%d stored records dropped as invalid", dropped) end
    return dropped
end

-- Has the guild had time to send back my own records after login? Ledgers
-- wait for it before writing into an empty local copy (D51).
local startedAt
Replica.SETTLE = 90
function Replica.Settled() return startedAt ~= nil and Util.Now() - startedAt >= Replica.SETTLE end

function Replica:OnEnable()
    startedAt = Util.Now()
    -- Once the guild is known (the roster may come a little after login).
    local checked = false
    Bus.On("Guild.Changed", function()
        if not checked and Guild.InGuild() then
            checked = true
            Replica.CheckStored()
        end
    end)
    ns.After(Replica.HELLO_DELAY, function() sendHello("GUILD") end)
    -- Once more: guildmates whose roster did not list us yet dropped the first.
    ns.After(Replica.HELLO_DELAY + 30, function() sendHello("GUILD") end)
    ns.Ticker(Replica.HELLO_EVERY, function() sendHello("GUILD") end)
end

-- Tests: reset session state.
function Replica._Reset()
    for k in pairs(pullLock) do pullLock[k] = nil end
    for k in pairs(repliedTo) do repliedTo[k] = nil end
    for k in pairs(officerHello) do officerHello[k] = nil end
    for k in pairs(answered) do answered[k] = nil end
end
