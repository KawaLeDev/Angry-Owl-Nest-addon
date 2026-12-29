----------------------------------------------------------------------
-- Angry Owl Nest - Raid briefing (D55, D147)
--
-- Before a pull, the raid leader (or an assistant, or an officer) opens
-- Guild > Raid briefing, picks a boss and clicks "Publish to the raid".
-- Every group member with the add-on then gets the window opened on the
-- same page: the leader's reminders, the boss's positions drawing and the
-- leader's extra slides. Out of combat only: the Midnight client (Forever)
-- can refuse add-on messages during a fight (AddOnMessageLockdown, 12.0).
--
--   * Reminders: start from the DO THIS lines of the boss's Encyclopedia
--     card; the leader edits them freely (MAX_LINES lines). Extra slides:
--     a title + lines each (SLIDES at most). Drafts are kept per boss in
--     the leader's own saved variables (account.briefing), not shared.
--   * "brf2": the whole briefing, on the group channel (RAID/PARTY), open
--     kind (friends of the guild and pugs with the add-on hear it too); a
--     member believes it only from the leader or an assistant of their group.
--   * "brf": the older card for add-on versions before 0.50.0 (first 4
--     lines, GUILD, D55). New clients ignore a "brf" that has w = true
--     (its "brf2" twin carries everything); an old leader's ready check
--     still shows the small card.
--   * "bmap" (0.53.0, D158): "Show to raid" on a boss page: only the boss page id. Each group member with the add-on
--     sees that boss's drawing in a small window (UI/GuideReader.lua ShowShared), without the add-on opening.
--   * Pull timer: C_PartyInfo.DoCountdown, from a button click only.
--     Nothing goes to chat without a click.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Guild = ns.Util, ns.Schema, ns.Bus, ns.Guild
local Briefing = ns:Module("Briefing", { deps = { "Protocol", "RaidCheck", "Guides" } })
ns.Briefing = Briefing

Briefing.LINES = 4          -- the older card (and the DO THIS lines of a raid card)
Briefing.LINE_MAX = 120
Briefing.MAX_LINES = 8      -- reminders on the new page
Briefing.SLIDES = 3         -- extra slides
Briefing.TITLE_MAX = 48
Briefing.PULL = 10

local S = Schema
local LINES = S.List(S.Text(Briefing.LINE_MAX), Briefing.LINES)
local MANY = S.List(S.Text(Briefing.LINE_MAX), Briefing.MAX_LINES)
Briefing.SCHEMA = S.Obj({ b = S.Opt(S.Str(96)), n = S.Text(64), x = MANY,
    s = S.Opt(S.List(S.Obj({ h = S.Text(Briefing.TITLE_MAX), x = MANY }), Briefing.SLIDES)) })

local last                -- the briefing on show: { b, n, x, s, by, at }

local selected            -- boss page id picked in the panel (this session)

----------------------------------------------------------------------
-- Text
----------------------------------------------------------------------
-- Text to briefing lines: { line, ... }, at most LINES of LINE_MAX letters.
-- Lines are split on new lines, then on sentences when there is only one.
-- The "DO THIS" heading of the raid cards is not a line.
function Briefing.Lines(text, max)
    max = max or Briefing.LINES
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
        if line and line ~= "" and line ~= "DO THIS" and #out < max then out[#out + 1] = line end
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
-- Drafts (the leader's own, per boss)
----------------------------------------------------------------------
local function drafts()
    local acc = ns.Store.Account()
    if type(acc.briefing) ~= "table" then acc.briefing = {} end
    return acc.briefing
end

local function copyLines(list, max)
    local out = {}
    for _, line in ipairs(type(list) == "table" and list or {}) do
        line = Util.CleanText(line, Briefing.LINE_MAX)
        if line and line ~= "" and #out < max then out[#out + 1] = line end
    end
    return out
end

-- A clean briefing: { x = lines, s = { { h, x }, ... } } within the limits.
function Briefing.Clean(d)
    d = type(d) == "table" and d or {}
    local out = { x = copyLines(d.x, Briefing.MAX_LINES), s = {} }
    for _, sl in ipairs(type(d.s) == "table" and d.s or {}) do
        local h = type(sl) == "table" and Util.CleanText(sl.h, Briefing.TITLE_MAX) or nil
        local x = type(sl) == "table" and copyLines(sl.x, Briefing.MAX_LINES) or {}
        if ((h and h ~= "") or #x > 0) and #out.s < Briefing.SLIDES then
            out.s[#out.s + 1] = { h = (h and h ~= "") and h or ("Slide " .. (#out.s + 2)), x = x }
        end
    end
    return out
end

-- The draft for a boss: my saved one, else the DO THIS lines of its card.
function Briefing.Draft(pageId)
    local saved = pageId and drafts()[pageId]
    if saved then return Briefing.Clean(saved), true end
    return { x = Briefing.Text(pageId) or {}, s = {} }, false
end

function Briefing.SaveDraft(pageId, d) if pageId then drafts()[pageId] = Briefing.Clean(d) end end
function Briefing.ResetDraft(pageId) if pageId then drafts()[pageId] = nil end end

-- The briefing on show (published by me or received): { b, n, x, s, by, at } or nil.
function Briefing.Last() return last end

----------------------------------------------------------------------
-- Publishing and receiving
----------------------------------------------------------------------
local function groupChannel()
    if IsInRaid and IsInRaid() then return "RAID" end
    if (IsInGroup and IsInGroup()) or (GetNumGroupMembers and GetNumGroupMembers() > 0) then return "PARTY" end
end

local function fighting()
    if InCombatLockdown and InCombatLockdown() then return true end
    local ok, v = pcall(function() return IsEncounterInProgress and IsEncounterInProgress() end)
    return ok and v == true
end

local function open()
    ns.OutOfCombat(function()
        if ns.Window and ns.Window.Show then ns.Window.Show("guild", "briefing") end
    end)
end

-- Leader: publish the boss's briefing (d = { x, s }) to the group and keep it as my draft.
-- Alone, it only shows on my screen (a rehearsal).
function Briefing.Publish(pageId, d)
    if not ns.RaidCheck.IsLeader() then return false, "Only the raid leader, assistants and officers." end
    if fighting() then return false, "Not in combat." end
    local boss = pageId and ns.Guides.Get(pageId)
    if not boss then return false, "Pick a boss first." end
    d = Briefing.Clean(d)
    if #d.x == 0 and #d.s == 0 then return false, "Write at least one line." end
    Briefing.SaveDraft(pageId, d)
    local name = Util.CleanText(boss.name, 64) or "?"
    local me = ns.Transport.MyKey()
    last = { b = pageId, n = name, x = d.x, s = d.s, by = me and Util.DisplayName(me), at = time and time() or 0 }
    local channel = groupChannel()
    if channel then
        ns.Protocol.Send("brf2", { b = pageId, n = name, x = d.x, s = #d.s > 0 and d.s or nil },
            { channel = channel, priority = "alert" })
        -- Older add-ons: their small card with the first lines (guild members of my group).
        local keys = {}
        for _, k in ipairs(ns.RaidCheck.GroupKeys()) do
            if k ~= me and Guild.IsMember(k) and #keys < 40 then keys[#keys + 1] = k end
        end
        local old = {}
        for i = 1, math.min(Briefing.LINES, #d.x) do old[i] = d.x[i] end
        if #keys > 0 and #old > 0 then
            ns.Protocol.Send("brf", { t = keys, n = name, x = old, w = true }, { channel = "GUILD" })
        end
    end
    Bus.Emit("Briefing.Changed")
    open()
    return true, channel and "Published." or "Not in a group: only you see it."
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

local function onBrief2(msg)
    if msg.senderKey == ns.Transport.MyKey() or not leadsMyGroup(msg.senderKey) then return end
    local d = msg.data
    last = { b = d.b, n = d.n, x = d.x, s = d.s or {}, by = msg.sender, at = time and time() or 0 }
    Bus.Emit("Briefing.Changed")
    open()
end

-- Show one boss's positions drawing on everyone's screen (alone: only on mine).
function Briefing.ShowMap(pageId)
    if not ns.RaidCheck.IsLeader() then return false, "Leader only" end
    if fighting() then return false, "Not in combat." end
    local boss = pageId and ns.Guides.Get(pageId)
    if not (boss and boss.map) then return false, "No drawing" end
    local channel = groupChannel()
    if channel then ns.Protocol.Send("bmap", { b = pageId }, { channel = channel, priority = "alert" }) end
    Bus.Emit("Briefing.Map", boss.map, boss.name)
    return true
end

-- Believed from the leader or an assistant of my group, or from an officer of my guild who is in it.
local function onMap(msg)
    if msg.senderKey == ns.Transport.MyKey() or fighting() then return end
    if not leadsMyGroup(msg.senderKey)
        and not (ns.RaidCheck.UnitOf(msg.senderKey) and Guild.IsOfficer(msg.senderKey)) then return end
    local boss = ns.Guides.Get(msg.data.b)
    if boss and boss.map then Bus.Emit("Briefing.Map", boss.map, boss.name, msg.sender) end
end

-- The older message (D55): only from a leader on a version before 0.50.0.
local function onBrief(msg)
    local me = ns.Transport.MyKey()
    if msg.senderKey == me or msg.data.w then return end
    local listed = false
    for _, k in ipairs(msg.data.t) do if k == me then listed = true end end
    if not listed or not leadsMyGroup(msg.senderKey) then return end
    Bus.Emit("Briefing.Show", msg.data.n, msg.data.x)
end

-- Start a ready check (button click).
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
        schema = S.Obj({ t = S.List(S.Str(48), 40), n = S.Text(64), x = LINES, w = S.Opt(S.Bool()) }),
        handler = onBrief })
    ns.Protocol.Register("brf2", { channels = { RAID = true, PARTY = true }, authority = "any", open = true,
        schema = Briefing.SCHEMA, handler = onBrief2 })
    ns.Protocol.Register("bmap", { channels = { RAID = true, PARTY = true }, authority = "any", open = true,
        schema = S.Obj({ b = S.Str(96) }), handler = onMap })
    Bus.On("Guides.Changed", function() Bus.Emit("Briefing.Changed") end)
end
