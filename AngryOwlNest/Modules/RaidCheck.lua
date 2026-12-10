----------------------------------------------------------------------
-- Angry Owl Nest - Pre-raid check (out of combat only)
--
-- Combat information is secret on the modern client, and an add-on cannot
-- read another player's durability at all. So the check works like a ready
-- check between add-ons: the leader asks the group (guild channel, with the
-- list of group members), and each member's add-on answers with its OWN
-- state, read out of combat:
--   d   lowest durability of the equipped items, in percent
--   f   a flask is active
--   w   "Well Fed" (food buff) is active
--   il  equipped item level
--   v   add-on version
-- Members without the add-on simply do not answer. Values a member reports
-- about themselves are their word (like everything "self" here): enough to
-- see who forgot to repair, not proof.
--
-- Messages: "rcq" (GUILD) { t = { charKey, ... } }, "rc" (WHISPER back).
-- A member answers a given asker at most once every 20 seconds.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Guild = ns.Util, ns.Schema, ns.Bus, ns.Guild
local RaidCheck = ns:Module("RaidCheck", { deps = { "Players" } })
ns.RaidCheck = RaidCheck

RaidCheck.ANSWER_GAP = 20
RaidCheck.WAIT = 6                     -- seconds the results stay "waiting"
RaidCheck.LOW_DURABILITY = 30

-- Flasks (spell ids of their buffs). The list may need Forever additions.
RaidCheck.FLASKS = { [17626] = true, [17627] = true, [17628] = true, [17629] = true }
RaidCheck.WELL_FED = 19705           -- "Well Fed": its name, localized, is matched on buffs

local S = Schema
local KEY = S.Str(48)
local answeredAt = {}                 -- [askerKey] = time
local shownName = {}                  -- [charKey] = name as the game wrote it (for non-members)
local current                         -- { at, by, rows = { [charKey] = row } }

local function clock() return (GetTime and GetTime()) or Util.Now() end

----------------------------------------------------------------------
-- Reading my own state (out of combat)
----------------------------------------------------------------------
local function lowestDurability()
    if not GetInventoryItemDurability then return nil end
    local low
    for slot = 1, 18 do
        local ok, cur, max = pcall(GetInventoryItemDurability, slot)
        if ok and Util.Readable(cur, max) and cur and max and max > 0 then
            local p = math.floor(cur * 100 / max + 0.5)
            if not low or p < low then low = p end
        end
    end
    return low or 100
end

local function wellFedName()
    local get = (C_Spell and C_Spell.GetSpellName) or (GetSpellInfo and function(id) return (GetSpellInfo(id)) end)
    if not get then return nil end
    local ok, name = pcall(get, RaidCheck.WELL_FED)
    return ok and Util.Readable(name) and name or nil
end

local function myBuffs()
    local flask, fed = false, false
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get then return flask, fed end
    local fedName = wellFedName()
    for i = 1, 40 do
        local ok, aura = pcall(get, "player", i, "HELPFUL")
        if not ok or not aura then break end
        local id, name = aura.spellId, aura.name
        if Util.Readable(id) and RaidCheck.FLASKS[id] then flask = true end
        if fedName and Util.Readable(name) and name == fedName then fed = true end
    end
    return flask, fed
end

-- My state, or nil in combat (secret values, and no time to check anyway).
function RaidCheck.MyState()
    if InCombatLockdown and InCombatLockdown() then return nil end
    local flask, fed = myBuffs()
    local me = ns.Characters.Me()
    local info = me and ns.Players.CharInfo(me.key) or {}
    return { d = lowestDurability(), f = flask, w = fed, il = info.il, v = ns.VERSION:sub(1, 16) }
end

----------------------------------------------------------------------
-- The group
----------------------------------------------------------------------
-- My group's members: { charKey, ... } (me alone when not in a group).
function RaidCheck.GroupKeys()
    local keys, seen = {}, {}
    local me = ns.Transport.MyKey()
    if me then keys[1] = me; seen[me] = true end
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    local prefix = (IsInRaid and IsInRaid()) and "raid" or "party"
    for i = 1, n do
        local name = Util.UnitName(prefix .. i)
        local key = name and Util.CharKey(name)
        if key and not seen[key] then
            seen[key] = true
            keys[#keys + 1] = key
            shownName[key] = Util.DisplayName(name)
        end
    end
    return keys
end

local function row(key, state)
    local info = ns.Players.CharInfo(key)
    local name = (info.name ~= key and info.name) or shownName[key] or info.name or key
    local r = { key = key, name = name, class = info.class, member = Guild.IsMember(key) }
    if state then
        r.answered, r.durability, r.flask, r.fed, r.il, r.version = true, state.d, state.f, state.w, state.il, state.v
    end
    return r
end

-- Ask the group. Returns false (and why) when it cannot run now.
function RaidCheck.Start()
    if InCombatLockdown and InCombatLockdown() then return false, "Not in combat." end
    local keys = RaidCheck.GroupKeys()
    current = { at = clock(), by = ns.Transport.MyKey(), rows = {} }
    for _, k in ipairs(keys) do current.rows[k] = row(k, nil) end
    -- Me, directly.
    local me = ns.Transport.MyKey()
    if me then current.rows[me] = row(me, RaidCheck.MyState()) end
    if #keys > 1 and Guild.InGuild() then
        local ask = {}
        for _, k in ipairs(keys) do if k ~= me and Guild.IsMember(k) and #ask < 40 then ask[#ask + 1] = k end end
        if #ask > 0 then ns.Protocol.Send("rcq", { t = ask }, { channel = "GUILD" }) end
    end
    Bus.Emit("RaidCheck.Changed")
    ns.After(RaidCheck.WAIT, function() Bus.Emit("RaidCheck.Changed") end)
    return true
end

-- The latest check, as a list (worst first): rows and whether still waiting.
function RaidCheck.Results()
    if not current then return nil end
    local list = {}
    for _, r in pairs(current.rows) do list[#list + 1] = r end
    local function score(r)
        if not r.answered then return 0 end
        local s = 10
        if (r.durability or 100) < RaidCheck.LOW_DURABILITY then s = s - 4 end
        if not r.flask then s = s - 2 end
        if not r.fed then s = s - 1 end
        return s
    end
    table.sort(list, function(a, b)
        if score(a) ~= score(b) then return score(a) < score(b) end
        return a.name < b.name
    end)
    return list, clock() - current.at < RaidCheck.WAIT
end

-- "Not answered: X. Repair: Y (12%). No flask: Z." for the group chat, or nil.
function RaidCheck.Summary()
    local list = RaidCheck.Results()
    if not list then return nil end
    local none, repair, flask, food = {}, {}, {}, {}
    for _, r in ipairs(list) do
        if not r.answered then none[#none + 1] = r.name
        else
            if (r.durability or 100) < RaidCheck.LOW_DURABILITY then
                repair[#repair + 1] = string.format("%s (%d%%)", r.name, r.durability)
            end
            if not r.flask then flask[#flask + 1] = r.name end
            if not r.fed then food[#food + 1] = r.name end
        end
    end
    local L, parts = ns.L, {}
    if #repair > 0 then parts[#parts + 1] = L["Repair: "] .. table.concat(repair, ", ") end
    if #flask > 0 then parts[#parts + 1] = L["No flask: "] .. table.concat(flask, ", ") end
    if #food > 0 then parts[#parts + 1] = L["Not fed: "] .. table.concat(food, ", ") end
    if #none > 0 then parts[#parts + 1] = L["No add-on: "] .. table.concat(none, ", ") end
    if #parts == 0 then return L["[Angry Owl] Check: everyone is ready."] end
    return "[Angry Owl] " .. table.concat(parts, ". ") .. "."
end

----------------------------------------------------------------------
-- Network
----------------------------------------------------------------------
local function onAsk(msg)
    local me = ns.Transport.MyKey()
    local listed = false
    for _, k in ipairs(msg.data.t) do if k == me then listed = true end end
    if not listed or msg.senderKey == me then return end
    local now = clock()
    if (answeredAt[msg.senderKey] or -math.huge) + RaidCheck.ANSWER_GAP > now then return end
    answeredAt[msg.senderKey] = now
    local state = RaidCheck.MyState()
    if not state then return end
    ns.Protocol.Send("rc", state, { channel = "WHISPER", target = msg.replyTo })
end

local function onAnswer(msg)
    if not (current and current.rows[msg.senderKey]) then return end   -- only people I asked
    if not msg.confirmed then return end                               -- their own state only
    current.rows[msg.senderKey] = row(msg.senderKey, msg.data)
    Bus.Emit("RaidCheck.Changed")
end

function RaidCheck:OnInitialize()
    local P = ns.Protocol
    P.Register("rcq", { channels = { GUILD = true }, authority = "any",
        schema = S.Obj({ t = S.List(KEY, 40) }), handler = onAsk })
    P.Register("rc", { channels = { WHISPER = true }, authority = "self",
        schema = S.Obj({ d = S.Int(0, 100), f = S.Bool(), w = S.Bool(), il = S.Opt(S.Int(0, 1000)),
            v = S.Opt(S.Str(16)) }), handler = onAnswer })
end
