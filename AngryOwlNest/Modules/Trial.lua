----------------------------------------------------------------------
-- Angry Owl Nest - Trial period of new members (D137, Kawa 2026-12-23)
--
--   * Whoever joins the guild is on trial for 1 week. Officers may add one
--     more week, so 2 weeks at most; without a decision the second week
--     starts by itself, and after it the member is a full member.
--   * On trial: no loot in a full guild raid (everyone in the raid is in the
--     guild). As soon as one player from outside is in it, a pick-up raid:
--     loot like everyone else (Trial.Blocks, asked by the loot tools).
--   * Members who were already there, and characters of a player who has a
--     member outside the trial (alts), are not on trial.
--
-- Joins are read by the officers' add-ons, nobody types anything: the game's
-- "has joined the guild" line, and the guild's own log for those who joined
-- while no officer was online.
--
--   "trial"  officers' records { u, m = { [char key] = { at = joined, u = decided,
--            s = on | renew | full | no | skip } }, ap = { u, t = the rules shown
--            to who applies } }. Per character the newest entry counts. An
--            entry made from a join carries the join's own time as `u`, so a
--            decision always beats it, and joining again starts a new trial.
--   "trop"   officers only: opinions { u, m = { [char key] = { u, v = yes |
--            unsure | no, n = a few words } } }. Never sent to members.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Trial = ns:Module("Trial", { deps = { "Replica", "Players", "Rules", "Charter", "Export" } })
ns.Trial = Trial

local DAY = 86400
Trial.WEEK = 7 * DAY
Trial.MAX = 2 * Trial.WEEK
Trial.SHOW_ENDED = 14 * DAY        -- an ended trial stays on the officers' page this long
Trial.KEEP = 60 * DAY              -- and in my record this long
Trial.MAX_ENTRIES = 80             -- written; 200 accepted
Trial.SAME_JOIN = 2 * 3600         -- the guild log counts in whole hours: this close = the same join
Trial.LOG_EVERY = 30 * 60
Trial.TEXT_MAX = 1200
Trial.NOTE_MAX = 160
Trial.OPINIONS = { "yes", "unsure", "no" }
Trial.DECISIONS = { "on", "renew", "full", "no", "skip" }

local S = Schema
local STAMP = S.Int(0, 2 ^ 40)
Trial.TEXT = S.Obj({ u = STAMP, t = S.Opt(S.Text(1800)) })     -- t absent = the add-on's own text
Trial.SCHEMA = S.Obj({ u = STAMP, m = S.Map(S.Str(64), S.Obj({ at = STAMP, u = STAMP, s = S.Tag() }), 200),
    ap = S.Opt(Trial.TEXT) })
Trial.OPINION_SCHEMA = S.Obj({ u = STAMP,
    m = S.Map(S.Str(64), S.Obj({ u = STAMP, v = S.Tag(), n = S.Opt(S.Text(200)) }), 200) })
Replica.Kind("trial", { schema = Trial.SCHEMA, max = 60 })
Replica.Kind("trop", { schema = Trial.OPINION_SCHEMA, max = 60, officers = true, days = 90 })

local function isIn(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end

local cache
local function invalidate()
    cache = nil
    Bus.Emit("Trial.Changed")
end

function Trial.CanEdit()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

-- The newest entry of each character: { [char key] = { at, u, s, by } }.
local function entries()
    if cache then return cache end
    cache = {}
    for _, rec in Replica.Each("trial") do
        if ns.Rules.Trusted(rec.a) then
            for key, e in pairs(rec.d.m) do
                local best = cache[key]
                if not best or e.u > best.u then cache[key] = { at = e.at, u = e.u, s = e.s, by = rec.a } end
            end
        end
    end
    return cache
end

-- on | no (not accepted) | full | skip (no trial needed) | over (2 weeks went by without a decision).
local function stateOf(e, now)
    if e.s == "full" or e.s == "skip" or e.s == "no" then return e.s end
    return now >= e.at + Trial.MAX and "over" or "on"
end

-- The trial of a PERSON, asked with any of their characters, or nil:
-- { key, keys, at, state, renewed, week, day, half, ends, u, by }. An alt of a
-- member who is not on trial has none. half / ends = end of week 1 / week 2.
function Trial.Of(key, now)
    key = Util.CharKey(key or "")
    if not key or not Guild.IsMember(key) then return nil end
    now = now or Util.Now()
    local all = entries()
    local p = ns.Players.OfChar(key)
    local first, last, free
    local keys, renewed, refused = {}, false, false
    for _, k in ipairs(p and p.chars or { key }) do
        if Guild.IsMember(k) then
            local e = all[k]
            if not e or Guild.IsOfficer(k) then return nil end
            local s = stateOf(e, now)
            keys[#keys + 1] = k
            if not first or e.at < first.e.at then first = { k = k, e = e } end
            if not last or e.u > last.u then last = e end
            if s == "no" then refused = true elseif s ~= "on" then free = s end
            renewed = renewed or e.s == "renew"
        end
    end
    if not first then return nil end
    local at = first.e.at
    return { key = first.k, keys = keys, at = at, half = at + Trial.WEEK, ends = at + Trial.MAX, renewed = renewed,
        state = refused and "no" or free or "on", week = now >= at + Trial.WEEK and 2 or 1,
        day = math.min(14, math.floor(math.max(0, now - at) / DAY) + 1), u = last.u, by = last.by }
end

-- On trial now (or not accepted): no loot in a full guild raid.
function Trial.Active(key, now)
    local t = Trial.Of(key, now)
    return t ~= nil and (t.state == "on" or t.state == "no")
end

----------------------------------------------------------------------
-- Loot: who may not roll in the raid I am in
----------------------------------------------------------------------
-- The raid's members { { key, name } }, or nil when I am in no raid or a name is hidden by the game.
local function raidMembers()
    if not (IsInRaid and IsInRaid() and GetNumGroupMembers) then return nil end
    local out = {}
    for i = 1, GetNumGroupMembers() or 0 do
        local name = Util.UnitName("raid" .. i)
        local key = name and Util.CharKey(name)
        if not key then return nil end
        out[#out + 1] = { key = key, name = Util.DisplayName(name) }
    end
    return #out > 0 and out or nil
end

-- A raid with guild members only, no pick-up player. Second value: its members.
function Trial.GuildRaid()
    local list = raidMembers()
    if not list then return false end
    for _, x in ipairs(list) do if not Guild.IsMember(x.key) then return false end end
    return true, list
end

-- The raid's members who get no loot in it: { { key, name } }, empty in a pick-up raid.
function Trial.Blocked()
    local out = {}
    local full, list = Trial.GuildRaid()
    for _, x in ipairs(full and list or {}) do if Trial.Active(x.key) then out[#out + 1] = x end end
    return out
end

-- Is this player (any spelling; a first name alone when nobody else in the raid has it) one of them?
function Trial.Blocks(name)
    if type(name) ~= "string" or name == "" or next(entries()) == nil then return false end
    local blocked = Trial.Blocked()
    if #blocked == 0 then return false end
    local key = Util.CharKey(name)
    for _, x in ipairs(blocked) do if x.key == key then return true end end
    if not key or key:find(" ", 1, true) then return false end
    local _, list = Trial.GuildRaid()
    local n = 0
    for _, x in ipairs(list or {}) do if x.key:match("^%S+") == key then n = n + 1 end end
    for _, x in ipairs(blocked) do if n == 1 and x.key:match("^%S+") == key then return true end end
    return false
end

----------------------------------------------------------------------
-- Officers: trials and decisions
----------------------------------------------------------------------
-- A copy of my own record of `kind`, to change and publish.
local function mine(kind)
    local rec = Replica.Get(kind, ns.Transport.MyKey() or "")
    return rec and Util.Copy(rec.d) or { u = 0, m = {} }
end

local function publish(kind, d)
    local now = Util.Now()
    d.u = math.max(now, d.u + 1)
    -- Forget what is long over; someone not accepted who is still here stays.
    local keys = {}
    for k, e in pairs(d.m) do
        local stays = e.s == "no" and Guild.IsMember(k)
        if not stays and e.u < now - Trial.KEEP then d.m[k] = nil else keys[#keys + 1] = k end
    end
    table.sort(keys, function(a, b) return d.m[a].u > d.m[b].u end)
    for i = Trial.MAX_ENTRIES + 1, #keys do d.m[keys[i]] = nil end
    local ok = Replica.Publish(kind, d)
    invalidate()
    return ok
end

-- Several joins read at once make one record. joins = { [char key] = joined at }.
local function start(joins)
    if not Trial.CanEdit() then return 0 end
    local d, n = mine("trial"), 0
    for key, at in pairs(joins) do
        local e = entries()[key]
        if Guild.IsMember(key) and not Guild.IsOfficer(key) and not (e and e.u >= at - Trial.SAME_JOIN) then
            d.m[key] = { at = at, u = at, s = "on" }
            n = n + 1
        end
    end
    if n > 0 then publish("trial", d) end
    return n
end

-- Officer: put a member on trial by hand, from now.
function Trial.Start(name)
    if not Trial.CanEdit() then return nil, "Only officers can decide on trials." end
    local key = Util.CharKey(name or "")
    if not key or key == "" then return nil, "Type a character name." end
    if not Guild.IsMember(key) then return nil, "This character is not in the guild." end
    if Guild.IsOfficer(key) then return nil, "Officers are never on trial." end
    if Trial.Active(key) then return nil, "This player is already on trial." end
    local d, now = mine("trial"), Util.Now()
    local p = ns.Players.OfChar(key)
    for _, k in ipairs(p and p.chars or { key }) do
        if Guild.IsMember(k) then
            if Guild.IsOfficer(k) then return nil, "Officers are never on trial." end
            local e = entries()[k]
            d.m[k] = { at = now, u = math.max(now, e and e.u + 1 or 0), s = "on" }
        end
    end
    publish("trial", d)
    return true
end

-- Officer: decide on a trial (Trial.DECISIONS).
function Trial.Decide(key, what)
    if not Trial.CanEdit() then return nil, "Only officers can decide on trials." end
    local t = Trial.Of(key)
    if not (t and isIn(Trial.DECISIONS, what)) then return nil, "This player is no longer on trial." end
    local now = Util.Now()
    if what == "full" and now < t.half then return nil, "The trial lasts 1 week at least." end
    local d = mine("trial")
    for _, k in ipairs(t.keys) do
        local e = entries()[k]
        d.m[k] = { at = e.at, u = math.max(now, e.u + 1), s = what }
    end
    publish("trial", d)
    return true
end

-- Officer: my opinion on someone on trial (officers only see it).
function Trial.Say(key, value, note)
    if not Trial.CanEdit() then return nil, "Only officers can decide on trials." end
    local t = Trial.Of(key)
    if not t then return nil, "This player is no longer on trial." end
    if not isIn(Trial.OPINIONS, value) then return nil, "Pick your opinion first." end
    note = Util.CleanText(note or "", Trial.NOTE_MAX)
    local d = mine("trop")
    d.m[t.key] = { u = Util.Now(), v = value, n = note ~= "" and note or nil }
    publish("trop", d)
    return true
end

-- The officers' opinions on a trial, oldest first: { { by, name, v, n, at, mine } }.
function Trial.Opinions(t)
    local out, me = {}, ns.Transport.MyKey()
    for _, rec in Replica.Each("trop") do
        if Guild.IsOfficer(rec.a) then
            local best
            for _, k in ipairs(t.keys) do
                local o = rec.d.m[k]
                if o and o.u >= t.at - Trial.SAME_JOIN and (not best or o.u > best.u) then best = o end
            end
            if best then
                out[#out + 1] = { by = rec.a, name = ns.Players.CharInfo(rec.a).name, v = best.v, n = best.n, at = best.u,
                    mine = rec.a == me }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.by < b.by
    end)
    return out
end

-- Does this trial wait for the officers? From the end of the first week, and
-- again in the last 2 days when they added the second one.
function Trial.Due(t, now)
    now = now or Util.Now()
    return t.state == "on" and now >= (t.renewed and t.ends - 2 * DAY or t.half)
end

-- The officers' page: one line per person, waiting ones first, then the
-- running trials (the soonest end first), then the ones that ended lately.
function Trial.List(now)
    now = now or Util.Now()
    local out, seen = {}, {}
    for key in pairs(entries()) do
        local t = Trial.Of(key, now)
        if t and not seen[t.key] then
            seen[t.key] = true
            local over = t.state == "over" and t.ends or (t.state ~= "on" and t.u) or nil
            if t.state == "no" or not over or now - over < Trial.SHOW_ENDED then
                local p, info = ns.Players.OfChar(t.key), ns.Players.CharInfo(t.key)
                t.name, t.class, t.level = p and p.name or info.name, p and p.class or info.class, p and p.level or info.level
                t.online = info.online
                t.due = Trial.Due(t, now)
                t.opinions = Trial.Opinions(t)
                for _, o in ipairs(t.opinions) do if o.mine then t.mine = o end end
                out[#out + 1] = t
            end
        end
    end
    local function rank(t) return t.due and 0 or t.state == "on" and 1 or 2 end
    table.sort(out, function(a, b)
        if rank(a) ~= rank(b) then return rank(a) < rank(b) end
        if a.at ~= b.at then return a.at < b.at end
        return a.key < b.key
    end)
    return out
end

function Trial.Waiting()
    local n = 0
    if Trial.CanEdit() then for _, t in ipairs(Trial.List()) do if t.due then n = n + 1 end end end
    return n
end

----------------------------------------------------------------------
-- The rules shown to who applies (Friend of the guild > Recruitment)
----------------------------------------------------------------------
function Trial.DefaultText()
    return string.format(ns.L["Every new member of %s starts with a trial."], ns.Brand.guild) .. "\n\n"
        .. ns.L["- The trial lasts 1 week. The officers can add a second week: 2 weeks at most."] .. "\n"
        .. ns.L["- During the trial you get no loot in full guild raids. When the raid is open to pick-up players, you can get loot like everyone else."] .. "\n"
        .. ns.L["- The officers give their opinion during the trial. Once it is over, you are a full member."] .. "\n\n"
        .. ns.L["Characters of someone who is already a full member have no trial."]
end

-- The guild's text: text, saved at (nil = never changed), written by the officers?
function Trial.Text()
    local best
    for _, rec in Replica.Each("trial") do
        if rec.d.ap and ns.Rules.Trusted(rec.a) and (not best or rec.d.ap.u > best.u) then best = rec.d.ap end
    end
    if best and best.t and best.t ~= "" then return ns.Charter.Unwrap(best.t), best.u, true end
    return Trial.DefaultText(), best and best.u or nil, false
end

-- Officer: save it (nil or the add-on's own text = back to that one).
function Trial.SetText(text)
    if not Trial.CanEdit() then return nil, "Only officers can decide on trials." end
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #text > Trial.TEXT_MAX then return nil, "This text is too long." end
    local own = text ~= "" and text ~= Trial.DefaultText()
    local _, at = Trial.Text()
    local d = mine("trial")
    d.ap = { u = math.max(Util.Now(), (at or 0) + 1), t = own and ns.Charter.Wrap(text) or nil }
    publish("trial", d)
    return true
end

----------------------------------------------------------------------
-- Reading the joins (officers' add-ons)
----------------------------------------------------------------------
local joined = {}                  -- [char key] = time, waiting for the roster to know them

local function flush()
    if not Trial.CanEdit() then return end
    -- My own record first (a new PC gets it back from another officer).
    if not Replica.Get("trial", ns.Transport.MyKey()) and not Replica.Settled() then
        ns.Coalesce("trial.flush", 60, flush)
        return
    end
    local ready = {}
    for key, at in pairs(joined) do if Guild.IsMember(key) then ready[key], joined[key] = at, nil end end
    if next(ready) then start(ready) end
end

-- The guild's own log: joins of the last 2 weeks, since this officer has this version.
local function readLog()
    if not (Trial.CanEdit() and GetNumGuildEvents and GetGuildEventInfo) then return end
    local g, now = Store.Guild(Guild.Name()), Util.Now()
    if type(g.trialSince) ~= "number" then g.trialSince = now end       -- members already here: no trial
    local ok, n = pcall(GetNumGuildEvents)
    if not ok or not Util.Readable(n) then return end
    for i = 1, tonumber(n) or 0 do
        local okE, kind, who, _, _, y, m, d, h = pcall(GetGuildEventInfo, i)
        if okE and Util.Readable(kind, who, y, m, d, h) and kind == "join" and type(who) == "string" then
            local at = now - (((y or 0) * 365 + (m or 0) * 30 + (d or 0)) * 24 + (h or 0)) * 3600
            local key = Util.CharKey(who)
            if key and at > g.trialSince and at > now - Trial.MAX and at > (joined[key] or 0) then joined[key] = at end
        end
    end
    flush()
end
Trial._ReadLog = readLog

local function askLog()
    if Trial.CanEdit() and QueryGuildEventLog then pcall(QueryGuildEventLog) end
end

local JOIN
local function onSystem(text)
    if type(text) ~= "string" or not Util.Readable(text) or not Trial.CanEdit() then return end
    if not JOIN then
        local f = _G.ERR_GUILD_JOIN_S or "%s has joined the guild."
        JOIN = "^" .. f:gsub("([%(%)%.%-%+%[%]%?%*%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
    end
    local who = text:match(JOIN)
    local key = who and Util.CharKey(Util.CleanText(who, 80) or "")
    if not key then return end
    joined[key] = Util.Now()
    Guild.Request()
    ns.Coalesce("trial.flush", 5, flush)
end

----------------------------------------------------------------------
-- Export section "trials" (never the opinions)
----------------------------------------------------------------------
local WORD = { on = "on_trial", no = "not_accepted", full = "full_member", over = "full_member", skip = "no_trial" }
ns.Export.Section("trials", function()
    local Json, list = ns.Json, ns.Json.Array()
    for _, t in ipairs(Trial.List()) do
        list[#list + 1] = { character = Util.Slug(t.key), joined_at = Json.Time(t.at), first_week_ends = Json.Time(t.half),
            ends_at = Json.Time(t.ends), second_week = t.renewed or t.week == 2, state = WORD[t.state] }
    end
    return list
end)

function Trial:OnEnable()
    Bus.On("Replica.Changed", function(_, kind) if kind == "trial" or kind == "trop" then invalidate() end end)
    Bus.On("Guild.Changed", function()
        invalidate()
        if next(joined) then ns.Coalesce("trial.flush", 5, flush) end
    end)
    Bus.On("CHAT_MSG_SYSTEM", function(_, text) pcall(onSystem, text) end)
    Bus.On("GUILD_EVENT_LOG_UPDATE", function() ns.Coalesce("trial.log", 2, readLog) end)
    ns.After(30, askLog)
    ns.Ticker(Trial.LOG_EVERY, askLog)
end
