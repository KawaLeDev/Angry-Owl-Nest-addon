----------------------------------------------------------------------
-- Angry Owl Nest - Conversations of the officers' inbox (D132)
--
-- An officer answers an application or an idea from Officers > Inbox. The
-- answer is a normal whisper; it and the replies are kept as a conversation
-- that every officer can read, so two officers never answer twice.
--
--   "talk"  one record per officer, person and page:
--           { u, p = the person's key, n = their name,
--             e = { { at, t = text, o = true when the officer wrote it } } }
--
-- Privacy:
--   * only conversations started from the Inbox are kept: an officer's other
--     whispers are never read into a record;
--   * the person is told first (Talks.NOTICE), by whisper;
--   * keeping stops Talks.SHARE_DAYS after the officer's last message from
--     the Inbox, or at once with Stop sharing;
--   * the records travel on the officers' add-on channel and are only given
--     to officers (Replica: def.officers); never exported.
--
-- What Forever 1.60.1 allows (Blizzard's API documentation of that client):
-- whispers can be read and sent by an add-on outdoors; in dungeons, raids,
-- boss fights and PvP matches their text is secret, so nothing is kept there.
-- A whisper to someone offline is refused: the text stays with the officer.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Store, Replica, Guild, Bus = ns.Util, ns.Schema, ns.Store, ns.Replica, ns.Guild, ns.Bus
local Talks = ns:Module("Talks", { deps = { "Replica", "Players", "Transport" } })
ns.Talks = Talks

Talks.TEXT_MAX = 255                 -- bytes, the game's limit for a chat message
Talks.SHARE_DAYS = 3
Talks.DAYS = 90                      -- like the ideas
Talks.PAGE_LINES, Talks.PAGE_BYTES = 30, 2400   -- a page is sent whole at each message: keep it small
Talks.PAGES = 9
Talks.WAIT = 6                       -- seconds the game has to confirm a whisper
Talks.NOTICE = "[Angry Owl Nest] Hi! This is about your message to the officers. All the officers can read this conversation."

local S = Schema
local STAMP = S.Int(0, 2 ^ 40)
Talks.SCHEMA = S.Obj({ u = STAMP, p = S.Str(64), n = S.Text(48),
    e = S.List(S.Obj({ at = STAMP, t = S.Text(Talks.TEXT_MAX), o = S.Opt(S.Bool()) }), Talks.PAGE_LINES) })

-- "<officer>|<number of the person's key>#<page>": the whole name would not
-- always fit the 64 characters of a record id.
local function idOf(me, person, page)
    return string.format("%s|%.0f#%d", me, Util.Adler32(person), page)
end
Replica.Kind("talk", { schema = Talks.SCHEMA, max = 400, officers = true, days = Talks.DAYS,
    idOk = function(id, author)
        return id:sub(1, #author + 1) == author .. "|" and id:sub(#author + 2):find("^%d+#[1-9]$") ~= nil
    end })

----------------------------------------------------------------------
-- Who is who
----------------------------------------------------------------------
-- One name for all the characters of a player (the first in the alphabet),
-- the character itself outside the guild.
function Talks.Group(key)
    local p = ns.Players.OfChar(key)
    return p and p.chars[1] or key
end

local function me() return ns.Transport.MyKey() end
function Talks.CanUse() return Guild.IsOfficer(me()) end

local function lockdown()
    local f = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if not f then return false end
    local ok, v = pcall(f)
    return ok and v == true
end
Talks.Lockdown = lockdown

-- The character to whisper: `key`, or the player's character who is online.
-- Returns its key and whether it is online (nil = unknown, outside the guild).
function Talks.Target(key)
    local m = Guild.Member(key)
    if not m then return key, nil end
    if m.online then return key, true end
    local p = ns.Players.OfChar(key)
    for _, k in ipairs(p and p.chars or {}) do
        local o = Guild.Member(k)
        if o and o.online then return k, true end
    end
    return key, false
end

----------------------------------------------------------------------
-- What is shared: [my character | person] = until
----------------------------------------------------------------------
local function shares()
    local name = Guild.Name()
    if not name then return {} end
    return Store.Sub(Store.Guild(name), "talkShare")
end

-- Until when my whispers with this person are kept, or nil.
function Talks.SharedUntil(key)
    local my, now, group, best = me(), Util.Now(), Talks.Group(key), nil
    if not my then return nil end
    for id, till in pairs(shares()) do
        local who, person = id:match("^(.-)|(.+)$")
        if type(till) ~= "number" or till <= now then
            shares()[id] = nil
        elseif who == my and Talks.Group(person) == group and till > (best or 0) then
            best = till
        end
    end
    return best
end

local function share(key) shares()[me() .. "|" .. key] = Util.Now() + Talks.SHARE_DAYS * 86400 end

function Talks.Stop(key)
    local my, group = me(), Talks.Group(key)
    for id in pairs(shares()) do
        local who, person = id:match("^(.-)|(.+)$")
        if who == my and Talks.Group(person) == group then shares()[id] = nil end
    end
    Bus.Emit("Talks.Changed")
end

----------------------------------------------------------------------
-- Keeping lines
----------------------------------------------------------------------
local function bytes(e)
    local n = 0
    for _, x in ipairs(e) do n = n + #x.t + 24 end
    return n
end

local function keep(key, name, text, out)
    local my = me()
    local t = Util.CleanText(text, Talks.TEXT_MAX)
    if not (my and t and t ~= "") then return end
    local page, d = 1, nil
    for i = Talks.PAGES, 1, -1 do
        local rec = Replica.Get("talk", idOf(my, key, i))
        if rec then page, d = i, Util.Copy(rec.d); break end
    end
    if d and page < Talks.PAGES and (#d.e >= Talks.PAGE_LINES or bytes(d.e) + #t > Talks.PAGE_BYTES) then
        page, d = page + 1, nil
    end
    d = d or { u = 0, p = key, n = name, e = {} }
    d.n = name
    d.e[#d.e + 1] = { at = Util.Now(), t = t, o = out or nil }
    while #d.e > Talks.PAGE_LINES or bytes(d.e) > Talks.PAGE_BYTES + Talks.TEXT_MAX do table.remove(d.e, 1) end
    d.u = math.max(Util.Now(), d.u + 1)
    Replica.Publish("talk", d, idOf(my, key, page))
end

-- Every line of the officers with this person, oldest first:
-- { { at, text, out, by = officer's key } }.
function Talks.Lines(key)
    local all = Talks.All()
    return all[Talks.Group(key)] or {}
end

-- Every conversation: [person's group] = lines.
function Talks.All()
    local out, since = {}, Util.Now() - Talks.DAYS * 86400
    if not Talks.CanUse() then return out end
    for id, rec in Replica.Each("talk") do
        local g = Talks.Group(rec.d.p)
        local list = out[g] or {}
        out[g] = list
        for i, x in ipairs(rec.d.e) do
            if x.at >= since then
                list[#list + 1] = { at = x.at, text = x.t, out = x.o == true, by = rec.a, id = id, i = i }
            end
        end
    end
    for _, list in pairs(out) do
        table.sort(list, function(a, b)
            if a.at ~= b.at then return a.at < b.at end
            if a.id ~= b.id then return a.id < b.id end
            return a.i < b.i
        end)
    end
    return out
end

----------------------------------------------------------------------
-- Sending (from the Send button only)
----------------------------------------------------------------------
local pending          -- { key, n } the whisper waiting for the game's word
local count = 0

function Talks.Pending() return pending ~= nil end

local function fail(why)
    local p = pending
    pending = nil
    if p then Bus.Emit("Talks.Failed", p.key, why) end
end

-- Whisper `text` to the person. Returns true when it left (Talks.Sent or
-- Talks.Failed follows), or nil and a line for the officer.
function Talks.Send(key, name, text)
    if not Talks.CanUse() then return nil, "Only officers can answer here." end
    if pending then return nil, "The last message is still on its way." end
    text = (text or ""):gsub("[%c]+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil, "Write your message first." end
    if #text > Talks.TEXT_MAX then return nil, "Too long: the game allows 255 characters (accents count double)." end
    if Talks.Group(key) == Talks.Group(me()) then return nil, "This is you." end
    if lockdown() then return nil, "Not in a dungeon, raid or battleground: send it once you are out." end
    local target, online = Talks.Target(key)
    if online == false then return nil, "They are offline. The game only delivers whispers to players who are online." end
    local to = Guild.WhisperName(target) or ((Util.DisplayName(name) or name):gsub(" ", "-"))
    -- pending first: the game may answer at once.
    count = count + 1
    pending = { key = target, person = key, n = count }
    if not Talks.SharedUntil(key) then
        local ok, err = ns.Chat(Talks.NOTICE, "WHISPER", to)
        if not ok then pending = nil; return nil, err end
    end
    if pending then
        local ok, err = ns.Chat(text, "WHISPER", to)
        if not ok then pending = nil; return nil, err end
    end
    local mine = count
    ns.After(Talks.WAIT, function()
        if pending and pending.n == mine then
            fail("The game did not confirm this message. Look at your chat before you send it again.")
        end
    end)
    return true
end

----------------------------------------------------------------------
-- What the game tells
----------------------------------------------------------------------
-- The server part of "First-Surname-Server" / "First Surname-Server".
local function serverOf(full)
    if type(full) ~= "string" then return nil end
    return full:match("^[^-]* [^-]*%-(.+)$") or full:match("^[^- ]+%-[^- ]+%-(.+)$")
end

-- Another player of the same name on another server is somebody else.
local function sameServer(sender)
    local m = Guild.Member(sender)
    local a, b = m and serverOf(m.full), serverOf(sender)
    return not (a and b) or a:lower() == b:lower()
end

local function onSent(_, text, to)
    if not Util.Readable(text, to) or type(text) ~= "string" or not Talks.CanUse() then return end
    local key = Util.CharKey(to)
    if not key then return end
    if text == Talks.NOTICE then return end
    local mine = pending and pending.key == key
    if mine then share(key) end       -- delivered, and they were told: kept from now on, or three more days
    if not Talks.SharedUntil(key) then return end
    keep(key, Util.DisplayName(to), text, true)
    if mine then
        local p = pending
        pending = nil
        Bus.Emit("Talks.Sent", p.person)
    end
end

local function onReply(_, text, from)
    if not Util.Readable(text, from) or type(text) ~= "string" or not Talks.CanUse() then return end
    local key = Util.CharKey(from)
    if key and sameServer(from) and Talks.SharedUntil(key) then keep(key, Util.DisplayName(from), text, false) end
end

-- "No player named X is currently playing."
local function onSystem(_, text)
    if not pending or not Util.Readable(text) or type(text) ~= "string" then return end
    local name = ns.Transport.NotFoundName(text)
    local key = name and Util.CharKey(name)
    if key and (key == pending.key or key == pending.key:match("^(%S+)")) then
        fail("They are offline: nothing was delivered. Your text is still here.")
    end
end

function Talks:OnEnable()
    Bus.On("CHAT_MSG_WHISPER_INFORM", onSent)
    Bus.On("CHAT_MSG_WHISPER", onReply)
    Bus.On("CHAT_MSG_SYSTEM", onSystem)
    Bus.On("Replica.Changed", function(_, kind) if kind == "talk" then Bus.Emit("Talks.Changed") end end)
end
