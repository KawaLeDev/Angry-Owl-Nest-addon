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
--
-- Leader panel (D54): buffs are also read DIRECTLY on every group member,
-- add-on or not (C_UnitAuras works on raid units out of combat; in combat,
-- during a boss or in PvP the values are secret and the scan is skipped).
-- Class buffs are checked only when a class that casts them is in the group.
-- Spell ids are the classic ones; names are read from them, English names as
-- a fallback. UNVERIFIED on Forever: test in game, fix the ids here.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Guild = ns.Util, ns.Schema, ns.Bus, ns.Guild
local RaidCheck = ns:Module("RaidCheck", { deps = { "Players" } })
ns.RaidCheck = RaidCheck

RaidCheck.ANSWER_GAP = 20
RaidCheck.WAIT = 6                     -- seconds the results stay "waiting"
RaidCheck.LOW_DURABILITY = 30

-- Flasks (spell ids of their buffs). Any buff named "Flask of ..." also counts.
-- Checked 2026-12-24 (Metaforge Forever consumables): all 9 Forever flasks are named
-- "Flask of ...", the 4 new ones too (Natural Accuracy, Aggression, Precision,
-- Swiftness, level 55), so the name catches them whatever their spell id.
-- Class buffs below are matched by spell id OR by English name, for the same reason.
RaidCheck.FLASKS = { [17626] = true, [17627] = true, [17628] = true, [17629] = true }
RaidCheck.FLASK_PREFIX = "Flask of "
RaidCheck.WELL_FED = 19705           -- "Well Fed": its name, localized, is matched on buffs

-- Class buffs: { key, label, class that casts it, { spell id = English name }, manaOnly }
RaidCheck.BUFFS = {
    { key = "fort", label = "Fortitude", class = "PRIEST",
      spells = { [1243] = "Power Word: Fortitude", [21562] = "Prayer of Fortitude" } },
    { key = "motw", label = "Mark", class = "DRUID",
      spells = { [1126] = "Mark of the Wild", [21849] = "Gift of the Wild" } },
    { key = "int", label = "Intellect", class = "MAGE", manaOnly = true,
      spells = { [1459] = "Arcane Intellect", [23028] = "Arcane Brilliance" } },
    { key = "bless", label = "Blessing", class = "PALADIN",
      spells = { [19740] = "Blessing of Might", [19742] = "Blessing of Wisdom", [20217] = "Blessing of Kings",
          [1038] = "Blessing of Salvation", [19977] = "Blessing of Light", [20911] = "Blessing of Sanctuary",
          [25782] = "Greater Blessing of Might", [25894] = "Greater Blessing of Wisdom",
          [25898] = "Greater Blessing of Kings", [25895] = "Greater Blessing of Salvation",
          [25890] = "Greater Blessing of Light", [25899] = "Greater Blessing of Sanctuary" } },
}
RaidCheck.NO_MANA = { WARRIOR = true, ROGUE = true }

local S = Schema
local KEY = S.Str(48)
local answeredAt = {}                 -- [askerKey] = time
local shownName = {}                  -- [charKey] = name as the game wrote it (for non-members)
local current                         -- { at, by, rows = { [charKey] = row } }
local unitOf = {}                     -- [charKey] = unit token, from the last GroupKeys()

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
    unitOf = {}
    local me = ns.Transport.MyKey()
    if me then keys[1] = me; seen[me] = true; unitOf[me] = "player" end
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    local prefix = (IsInRaid and IsInRaid()) and "raid" or "party"
    for i = 1, n do
        local name = Util.UnitName(prefix .. i)
        local key = name and Util.CharKey(name)
        if key and not seen[key] then
            seen[key] = true
            keys[#keys + 1] = key
            unitOf[key] = prefix .. i
            shownName[key] = Util.DisplayName(name)
        end
    end
    return keys
end


----------------------------------------------------------------------
-- Reading buffs on any group member (out of combat, no add-on needed)
----------------------------------------------------------------------
local nameCache
local function spellName(id, english)
    local get = (C_Spell and C_Spell.GetSpellName) or (GetSpellInfo and function(i) return (GetSpellInfo(i)) end)
    if get then
        local ok, name = pcall(get, id)
        if ok and Util.Readable(name) and type(name) == "string" and name ~= "" then return name end
    end
    return english
end

-- [buff name] = buff key, and the set of flask names; built once.
local function names()
    if nameCache then return nameCache end
    local byName, flask = {}, {}
    for _, b in ipairs(RaidCheck.BUFFS) do
        for id, en in pairs(b.spells) do
            byName[en] = b.key
            byName[spellName(id, en)] = b.key
        end
    end
    for id in pairs(RaidCheck.FLASKS) do
        local n = spellName(id, nil)
        if n then flask[n] = true end
    end
    nameCache = { byName = byName, flask = flask, fed = wellFedName() }
    return nameCache
end
function RaidCheck._ResetNames() nameCache = nil end

local function classOf(unit)
    if not UnitClass then return nil end
    local ok, _, file = pcall(UnitClass, unit)
    return ok and Util.Readable(file) and file or nil
end

-- The classes in the group, as a set.
local function groupClasses()
    local set = {}
    for _, unit in pairs(unitOf) do
        local c = classOf(unit)
        if c then set[c] = true end
    end
    return set
end

-- { f = flask, w = fed, has = { [buff key] = true } } for a unit, or nil when
-- it cannot be read now (combat, secret values, out of reach).
function RaidCheck.ScanUnit(unit)
    if InCombatLockdown and InCombatLockdown() then return nil end
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not (get and unit) then return nil end
    if UnitExists and not UnitExists(unit) then return nil end
    -- Too far away: the game sends no buffs, which would read as "nothing".
    if UnitIsVisible then
        local okV, vis = pcall(UnitIsVisible, unit)
        if okV and vis == false then return nil end
    end
    local n = names()
    local out = { f = false, w = false, has = {} }
    for i = 1, 40 do
        local ok, aura = pcall(get, unit, i, "HELPFUL")
        if not ok then return nil end
        if not aura then break end
        local id, name = aura.spellId, aura.name
        if not Util.Readable(id, name) then return nil end
        if RaidCheck.FLASKS[id] or (type(name) == "string" and (n.flask[name]
            or name:sub(1, #RaidCheck.FLASK_PREFIX) == RaidCheck.FLASK_PREFIX)) then out.f = true end
        if n.fed and name == n.fed then out.w = true end
        local key = name and n.byName[name]
        if key then out.has[key] = true end
    end
    return out
end

-- The class buffs `unit` lacks, given the classes in the group: { label, ... }.
local function missingBuffs(unit, scan, classes)
    local miss = {}
    local cls = classOf(unit)
    for _, b in ipairs(RaidCheck.BUFFS) do
        if classes[b.class] and not scan.has[b.key] and not (b.manaOnly and cls and RaidCheck.NO_MANA[cls]) then
            miss[#miss + 1] = b.label
        end
    end
    return miss
end

local function row(key, state)
    local info = ns.Players.CharInfo(key)
    local name = (info.name ~= key and info.name) or shownName[key] or info.name or key
    local r = { key = key, name = name, class = info.class, member = Guild.IsMember(key) }
    if state then
        r.answered, r.durability, r.flask, r.fed, r.il, r.version = true, state.d, state.f, state.w, state.il, state.v
    end
    local old = current and current.rows[key]
    if old and old.scanned then r.scanned, r.missing, r.flask, r.fed = true, old.missing, old.flask, old.fed end
    return r
end

-- Read buffs on every listed member again (out of combat). What the game
-- shows wins over what a member's add-on reported for flask and food.
function RaidCheck.Rescan()
    if not current then return false end
    if InCombatLockdown and InCombatLockdown() then return false end
    local classes = groupClasses()
    for key, r in pairs(current.rows) do
        local unit = unitOf[key]
        local scan = unit and RaidCheck.ScanUnit(unit)
        if scan then
            r.scanned, r.flask, r.fed = true, scan.f, scan.w
            r.missing = missingBuffs(unit, scan, classes)
        end
    end
    Bus.Emit("RaidCheck.Changed")
    return true
end

function RaidCheck.UnitOf(key) return unitOf[key] end

-- Leader panel: who may see it. The group leader or an assistant, or an officer.
function RaidCheck.IsLeader()
    local ok1, lead = pcall(function() return UnitIsGroupLeader and UnitIsGroupLeader("player") end)
    local ok2, assist = pcall(function() return UnitIsGroupAssistant and UnitIsGroupAssistant("player") end)
    if (ok1 and lead == true) or (ok2 and assist == true) then return true end
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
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
    RaidCheck.Rescan()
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
        if not (r.answered or r.scanned) then return 0 end
        local s = 10 - #(r.missing or {})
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
    local none, repair, flask, food, buffs = {}, {}, {}, {}, {}
    for _, r in ipairs(list) do
        if not r.answered then none[#none + 1] = r.name end
        if r.answered and (r.durability or 100) < RaidCheck.LOW_DURABILITY then
            repair[#repair + 1] = string.format("%s (%d%%)", r.name, r.durability)
        end
        if r.answered or r.scanned then
            if not r.flask then flask[#flask + 1] = r.name end
            if not r.fed then food[#food + 1] = r.name end
        end
        if r.missing and #r.missing > 0 then
            buffs[#buffs + 1] = string.format("%s (%s)", r.name, table.concat(r.missing, ", "))
        end
    end
    local L, parts = ns.L, {}
    if #buffs > 0 then parts[#parts + 1] = L["Missing buffs: "] .. table.concat(buffs, ", ") end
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
