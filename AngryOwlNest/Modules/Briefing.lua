----------------------------------------------------------------------
-- Angry Owl Nest - Pre-pull briefing (D54)
--
-- A few short lines per boss ("P1: face the tail away..."), shown on every
-- group member's screen when the leader starts a ready check.
--
--   * Text: the first lines of the boss's page in the Encyclopedia (Guides).
--     Officers change it there; no record of its own (the hello message
--     carries at most 32 record kinds, all taken).
--   * Which boss: the leader's target when it is a boss of our guides, else
--     the boss picked in PvE > Leader panel.
--   * READY_CHECK started by me (leader or assistant): my add-on sends the
--     boss's lines to the group members of the guild ("brf", GUILD with the
--     list of keys). A member shows them only if the sender is the leader or
--     an assistant of their own group. Nothing goes to chat without a click.
--   * Pull timer: C_PartyInfo.DoCountdown, from a button click only.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Guild = ns.Util, ns.Schema, ns.Bus, ns.Guild
local Briefing = ns:Module("Briefing", { deps = { "Protocol", "RaidCheck", "Guides" } })
ns.Briefing = Briefing

Briefing.LINES = 4
Briefing.LINE_MAX = 120
Briefing.PULL = 10

local S = Schema
local LINES = S.List(S.Text(Briefing.LINE_MAX), Briefing.LINES)

local selected            -- boss page id picked in the panel (this session)

----------------------------------------------------------------------
-- Text
----------------------------------------------------------------------
-- Text to briefing lines: { line, ... }, at most LINES of LINE_MAX letters.
-- Lines are split on new lines, then on sentences when there is only one.
-- The "DO THIS" heading of the raid cards is not a line.
function Briefing.Lines(text)
    if type(text) ~= "string" then return {} end
    local raw = {}
    for line in text:gsub("\r", ""):gmatch("[^\n]+") do raw[#raw + 1] = line end
    if #raw == 1 then
        raw = {}
        for sentence in text:gmatch("[^%.!?]+[%.!?]*") do raw[#raw + 1] = sentence end
    end
    local out = {}
    for _, line in ipairs(raw) do
        line = Util.CleanText(line, Briefing.LINE_MAX)
        if line and line ~= "" and line ~= "DO THIS" and #out < Briefing.LINES then out[#out + 1] = line end
    end
    return out
end

-- The briefing for a boss page: { line, ... } or nil.
function Briefing.Text(pageId)
    local page = ns.Guides.Get(pageId)
    local lines = page and Briefing.Lines(page.o) or {}
    return #lines > 0 and lines or nil
end

----------------------------------------------------------------------
-- Which boss
----------------------------------------------------------------------
-- All boss pages: { page, ... } in guide order.
function Briefing.Bosses()
    local list = {}
    for _, inst in ipairs(ns.Guides.Instances()) do
        for _, b in ipairs(inst.bosses or {}) do list[#list + 1] = b end
    end
    return list
end

local function bossByName(name)
    if type(name) ~= "string" or name == "" then return nil end
    name = name:lower()
    for _, b in ipairs(Briefing.Bosses()) do
        if type(b.name) == "string" and b.name:lower() == name then return b end
    end
end

function Briefing.Select(pageId) selected = pageId; Bus.Emit("Briefing.Changed") end

-- The boss the briefing is for: my target if it is one of our bosses, else the pick.
function Briefing.Current()
    local name = Util.UnitName("target")
    local b = bossByName(name and Util.DisplayName(name))
    if b then return b end
    return selected and ns.Guides.Get(selected) or nil
end

----------------------------------------------------------------------
-- Sending and showing
----------------------------------------------------------------------
-- Leader: send the current boss's briefing to the group, and show it to me.
function Briefing.Send()
    if not ns.RaidCheck.IsLeader() then return false, "Only the raid leader, assistants and officers." end
    local boss = Briefing.Current()
    if not boss then return false, "Pick a boss first." end
    local lines = Briefing.Text(boss.id)
    if not lines then return false, "No briefing for this boss." end
    local me = ns.Transport.MyKey()
    local keys = {}
    for _, k in ipairs(ns.RaidCheck.GroupKeys()) do
        if k ~= me and Guild.IsMember(k) and #keys < 40 then keys[#keys + 1] = k end
    end
    if #keys > 0 then
        ns.Protocol.Send("brf", { t = keys, n = Util.CleanText(boss.name, 64), x = lines }, { channel = "GUILD" })
    end
    Bus.Emit("Briefing.Show", boss.name, lines)
    return true
end

-- Is `key` the leader or an assistant of my group?
local function leadsMyGroup(key)
    ns.RaidCheck.GroupKeys()
    local unit = ns.RaidCheck.UnitOf(key)
    if not unit then return false end
    for _, f in ipairs({ UnitIsGroupLeader, UnitIsGroupAssistant }) do
        local ok, v = pcall(f, unit)
        if ok and v == true then return true end
    end
    return false
end

local function onBrief(msg)
    local me = ns.Transport.MyKey()
    if msg.senderKey == me then return end
    local listed = false
    for _, k in ipairs(msg.data.t) do if k == me then listed = true end end
    if not listed or not leadsMyGroup(msg.senderKey) then return end
    Bus.Emit("Briefing.Show", msg.data.n, msg.data.x)
end

-- Start a ready check (button click). The READY_CHECK event then sends the briefing.
function Briefing.ReadyCheck()
    local f = (C_PartyInfo and C_PartyInfo.DoReadyCheck) or DoReadyCheck
    if not f then return false end
    return (pcall(f))
end

-- Start the pull timer for the group (button click).
function Briefing.Pull(seconds)
    local f = C_PartyInfo and C_PartyInfo.DoCountdown
    if not f then return false end
    local ok = pcall(f, seconds or Briefing.PULL)
    return ok
end

function Briefing:OnInitialize()
    ns.Protocol.Register("brf", { channels = { GUILD = true }, authority = "any",
        schema = S.Obj({ t = S.List(S.Str(48), 40), n = S.Text(64), x = LINES }),
        handler = onBrief })
    Bus.On("READY_CHECK", function(_, initiator)
        if not Util.Readable(initiator) or type(initiator) ~= "string" then return end
        if Util.CharKey(initiator) ~= ns.Transport.MyKey() then return end
        Briefing.Send()
    end)
    Bus.On("Guides.Changed", function() Bus.Emit("Briefing.Changed") end)
end
