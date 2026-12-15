----------------------------------------------------------------------
-- Angry Owl Nest - Announcements (D61, Kawa 2026-12-11)
--
-- Ready-made chat messages the officers share: the guild recruitment text,
-- "looking for players" for an event we organise... Every officer sends one
-- with a click, to Trade, General, LookingForGroup, Say or Guild. Nothing is
-- ever sent without that click (Blizzard policy; CHANNEL and SAY need a
-- hardware event anyway).
--
--   "annc"  officer record: { u = saved at, m = { { n = name, t = text } } };
--           the newest record from an officer wins (one shared list).
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Replica, ns.Guild
local Announce = ns:Module("Announce", { deps = { "Replica" } })
ns.Announce = Announce

Announce.NAME_MAX = 30
Announce.TEXT_MAX = 255          -- one chat line
Announce.MAX = 8

-- Where a message can go: chat type and, for channels, the start of the
-- channel's name as the game lists it ("Trade - City", "General - Orgrimmar").
Announce.TARGETS = {
    { key = "trade", label = "Trade", channel = "trade" },
    { key = "general", label = "General", channel = "general" },
    { key = "lfg", label = "LookingForGroup", channel = "lookingforgroup" },
    { key = "say", label = "Say", chat = "SAY" },
    { key = "guild", label = "Guild", chat = "GUILD" },
}

local S = Schema
Announce.SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40),
    m = S.List(S.Obj({ n = S.Text(Announce.NAME_MAX), t = S.Text(Announce.TEXT_MAX) }), Announce.MAX) })
Replica.Kind("annc", { schema = Announce.SCHEMA, max = 50 })

-- The guild's messages: { {n, t} } (newest officer list), maybe empty.
function Announce.List()
    local best
    for _, rec in Replica.Each("annc") do
        if Guild.IsOfficer(rec.a) and (not best or rec.d.u > best.d.u) then best = rec end
    end
    return best and best.d.m or {}
end

-- The guild's recruitment text (Kawa 2026-12-15): the message whose name
-- has "recruit" in it. Friends of the guild read it on their Recruitment page.
function Announce.Recruitment()
    for _, m in ipairs(Announce.List()) do
        if Util.Lower(m.n):find("recruit", 1, true) then return m.t end
    end
    return nil
end

function Announce.CanEdit()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

local function publish(list)
    local d = Schema.Validate(Announce.SCHEMA, { u = Util.Now(), m = list })
    if not d then return nil, "The message could not be saved." end
    Replica.Publish("annc", d)
    Bus.Emit("Announce.Changed")
    return true
end

local function copy()
    local out = {}
    for i, m in ipairs(Announce.List()) do out[i] = { n = m.n, t = m.t } end
    return out
end

-- Officer: save message `i` (nil = a new one). Line breaks become spaces.
function Announce.Save(i, name, text)
    if not Announce.CanEdit() then return nil, "Only officers can change the messages." end
    name = Util.CleanText(name or "", Announce.NAME_MAX) or ""
    text = Util.CleanText(text or "", Announce.TEXT_MAX) or ""   -- line breaks become spaces
    if name == "" then return nil, "Give the message a name." end
    if text == "" then return nil, "Write the message first." end
    local list = copy()
    if i and list[i] then list[i] = { n = name, t = text }
    else
        if #list >= Announce.MAX then return nil, "8 messages at most: delete one first." end
        list[#list + 1] = { n = name, t = text }
        i = #list
    end
    local ok, err = publish(list)
    if not ok then return nil, err end
    return i
end

function Announce.Remove(i)
    if not Announce.CanEdit() then return nil, "Only officers can change the messages." end
    local list = copy()
    if not list[i] then return nil end
    table.remove(list, i)
    return publish(list)
end

-- The id of the joined channel whose name starts with `prefix`, or nil.
local function channelId(prefix)
    if not GetChannelList then return nil end
    local t = { GetChannelList() }
    for j = 1, #t, 3 do
        local id, name = t[j], t[j + 1]
        if type(name) == "string" and Util.Lower(name):sub(1, #prefix) == prefix then return id end
    end
end
Announce._ChannelId = channelId

-- Send message `i` to target `key`. Called from a button click only.
function Announce.Send(i, key)
    if not Announce.CanEdit() then return nil, "Only officers can send the guild's messages." end
    local m = Announce.List()[i]
    if not m then return nil, "No such message." end
    local target
    for _, t in ipairs(Announce.TARGETS) do if t.key == key then target = t end end
    if not target then return nil end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if not send then return nil, "Chat is not available." end
    if target.chat then
        local ok, err = pcall(send, m.t, target.chat)
        if not ok then return nil, tostring(err) end
        return true
    end
    local id = channelId(target.channel)
    if not id then return nil, string.format("You are not in the %s channel here.", target.label) end
    local ok, err = pcall(send, m.t, "CHANNEL", nil, id)
    if not ok then return nil, tostring(err) end
    return true
end
