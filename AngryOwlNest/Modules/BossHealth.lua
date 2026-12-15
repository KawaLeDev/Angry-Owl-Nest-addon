----------------------------------------------------------------------
-- Angry Owl Nest - Boss data bank (D52, D53)
--
-- Kawa (2026-12-11): when a member targets (or mouses over) a boss in a
-- dungeon or a raid, note what the game shows about it and share it, so
-- Encyclopedia > Guides shows real numbers. Passive and silent: nothing to click,
-- only reading what the target frame already shows; no protected action.
--
-- Noted: name, max health, max mana, creature type and family, level,
-- classification, the instance, and the spells it was seen casting.
-- Not available to add-ons: armor and resistances (UnitArmor and
-- UnitResistance only work on the player and pets), and the combat log
-- (closed to add-ons since the Midnight client).
--
-- The modern client hides combat numbers from add-ons ("secret values"):
-- health is read only OUT OF COMBAT and only when Util.Readable says the
-- game lets us; spells are kept only when their id is readable. Otherwise
-- nothing is noted; /nest boss tells what happened with the last boss.
--
--   "bosshp"  one record per character: { u, m = { [npcID] = { n, h, t, mp, ty, fa, lv, cl, z, s } } }
--             (the newest bosses this account saw; the guild merges them)
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local BossHealth = ns:Module("BossHealth", { deps = { "Replica", "Players", "Export" } })
ns.BossHealth = BossHealth

BossHealth.MAX = 40               -- bosses per record (a record must fit in one message)
BossHealth.SPELLS = 8             -- spells per boss per record
local S = Schema
local READING = S.Obj({
    n = S.Text(48),                        -- name
    h = S.Int(1, 2 ^ 40),                  -- max health
    t = S.Int(0, 2 ^ 40),                  -- when
    mp = S.Opt(S.Int(0, 2 ^ 40)),          -- max mana (0 = none)
    ty = S.Opt(S.Text(24)),                -- creature type ("Elemental")
    fa = S.Opt(S.Text(24)),                -- family ("Spider")
    lv = S.Opt(S.Int(-1, 100)),            -- level, -1 = "??"
    cl = S.Opt(S.Tag()),                   -- classification ("worldboss", "elite"...)
    z = S.Opt(S.Text(40)),                 -- instance
    s = S.Opt(S.List(S.Int(1, 2 ^ 31), 16)),   -- spells seen
})
BossHealth.SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), m = S.Map(S.Int(1, 2 ^ 31), READING, 80) })
Replica.Kind("bosshp", { schema = BossHealth.SCHEMA, max = 800 })

local last                   -- what happened with the last boss targeted (for /nest boss)
local told = {}              -- npcID -> true once reported in chat this session

local function mine()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    g.bosshp = (type(g.bosshp) == "table" and Schema.Validate(BossHealth.SCHEMA, g.bosshp)) or { u = 0, m = {} }
    return g.bosshp
end

-- "Creature-0-1-2-3-12345-0000" -> 12345
function BossHealth.NpcID(guid)
    if type(guid) ~= "string" then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(id)
end

-- "1,234,567"
function BossHealth.Format(n)
    local s = tostring(math.floor(n or 0))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end

local function call(fn, ...)
    if not fn then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
    return nil
end

local function readable(v, kind) return v ~= nil and Util.Readable(v) and type(v) == kind end

-- The dungeon or raid I am in: name, or nil outside one.
function BossHealth.Instance()
    if not GetInstanceInfo then return nil end
    local ok, name, itype = pcall(GetInstanceInfo)
    if not (ok and readable(name, "string") and readable(itype, "string")) then return nil end
    if itype ~= "party" and itype ~= "raid" then return nil end
    return name
end

-- Is this unit a boss? "??" level, world boss, the game's boss flag, or a
-- boss named in our guides or in the loot tables (AtlasLoot Forever names
-- every boss of every dungeon and raid; bug 2026-12-15: Barrow Deeps bosses
-- were not recognised, they are not "??" and not in the guides).
local guideBosses
local function isNamedBoss(name)
    if not guideBosses then
        guideBosses = {}
        for _, inst in ipairs(ns.GuideData or {}) do
            for _, b in ipairs(inst.bosses or {}) do
                if type(b.name) == "string" then guideBosses[Util.Lower(b.name)] = true end
            end
        end
        for _, inst in ipairs((ns.LootData and ns.LootData.instances) or {}) do
            for _, b in ipairs(inst.b or {}) do
                if type(b.n) == "string" and not b.t then guideBosses[Util.Lower(b.n)] = true end
            end
        end
    end
    return guideBosses[Util.Lower(name)] == true
end
BossHealth._IsNamedBoss = isNamedBoss

local function isBoss(unit, name, level, class)
    if level == -1 or class == "worldboss" then return true end
    local flag = call(UnitIsBossMob, unit)
    if readable(flag, "boolean") and flag then return true end
    -- The boss frames (boss1..5) only show bosses.
    if type(unit) == "string" and unit:match("^boss%d$") then return true end
    return isNamedBoss(name)
end

-- Why the last tries noted nothing (/nest boss, and kept in the saved data
-- for checking: account.bossDiag, at most 12 lines).
local function why(name, reason, unit)
    local a = Store.Account()
    a.bossDiag = type(a.bossDiag) == "table" and a.bossDiag or {}
    local d = a.bossDiag
    local last1 = d[#d]
    if last1 and last1.n == name and last1.w == reason then last1.t = Util.Now(); return end
    d[#d + 1] = { n = name, w = reason, u = unit, t = Util.Now() }
    while #d > 12 do table.remove(d, 1) end
end
BossHealth._Why = why

-- A number id for a boss: from its GUID when the game shows it, else from its
-- name (a stable hash above 2^30, never a real creature id).
local function idOf(guid, name)
    local npc = BossHealth.NpcID(guid)
    if npc then return npc end
    local h = 0
    for i = 1, #name do h = (h * 31 + name:byte(i)) % 1000000007 end
    return 2 ^ 30 + h % (2 ^ 30)
end

local function publishSoon()
    ns.Coalesce("bosshp.publish", 10, function()
        ns.OutOfCombat(function()
            local mm = mine()
            if mm and Guild.InGuild() then
                mm.u = math.max(Util.Now(), mm.u + 1)
                Replica.Publish("bosshp", mm)
            end
        end)
    end)
end

local function trim(m)
    local ids = {}
    for id in pairs(m.m) do ids[#ids + 1] = id end
    if #ids <= BossHealth.MAX then return end
    table.sort(ids, function(a, b) return m.m[a].t < m.m[b].t end)
    for i = 1, #ids - BossHealth.MAX do m.m[ids[i]] = nil end
end

-- Look at a unit ("target", "mouseover"). Returns true when something new was noted.
function BossHealth.Read(unit)
    unit = unit or "target"
    if not call(UnitExists, unit) then return false end
    if call(UnitIsPlayer, unit) then return false end
    local zone = BossHealth.Instance()
    local level = call(UnitLevel, unit)
    local class = call(UnitClassification, unit)
    local name = call(UnitName, unit)
    local guid = call(UnitGUID, unit)
    if not readable(name, "string") then return false end
    if not (readable(level, "number") and readable(class, "string")) then
        if isNamedBoss(name) then why(name, "level hidden", unit) end
        return false
    end
    -- In a dungeon or a raid; outside, only world bosses.
    if not zone and level ~= -1 and class ~= "worldboss" then return false end
    if not isBoss(unit, name, level, class) then return false end
    local npc = math.floor(idOf(readable(guid, "string") and guid or nil, name))
    if InCombatLockdown and InCombatLockdown() then
        if unit == "target" then last = { name = name, why = "in combat" } end
        why(name, "in combat", unit)
        return false
    end
    local hp = call(UnitHealthMax, unit)
    if not readable(hp, "number") or hp < 1 then
        if unit == "target" then last = { name = name, why = "hidden" } end
        why(name, readable(hp, "number") and "no health" or "health hidden", unit)
        return false
    end
    hp = math.floor(hp)
    local mp = call(UnitPowerMax, unit, 0)                       -- 0 = mana
    local ty, fa = call(UnitCreatureType, unit), call(UnitCreatureFamily, unit)
    local r = {
        n = Util.CleanText(name, 48), h = hp, t = Util.Now(),
        mp = readable(mp, "number") and mp >= 0 and math.floor(mp) or nil,
        ty = readable(ty, "string") and Util.CleanText(ty, 24) or nil,
        fa = readable(fa, "string") and Util.CleanText(fa, 24) or nil,
        lv = level, cl = class:match("^[a-z][a-z_]*$") and #class <= 16 and class or nil,
        z = zone and Util.CleanText(zone, 40) or nil,
    }
    if unit == "target" then last = { name = name, hp = hp } end
    why(name, "noted", unit)
    local m = mine()
    if not m then return false end
    local old = m.m[npc]
    r.s = old and old.s or nil
    local same = old and old.h == r.h and old.mp == r.mp and old.ty == r.ty and old.z == r.z
    if same and Util.Now() - old.t < 86400 then return false end
    m.m[npc] = r
    trim(m)
    if not told[npc] then
        told[npc] = true
        ns.Print(string.format(ns.L["Boss noted for the guild: %s, %s health."], name, BossHealth.Format(hp)))
    end
    publishSoon()
    Bus.Emit("BossHealth.Changed")
    return true
end

-- A spell a unit started casting. Kept for bosses we noted, when the game
-- lets us read which spell it is.
function BossHealth.SawCast(unit, spellID)
    if type(unit) ~= "string" or not readable(spellID, "number") then return false end
    local guid = call(UnitGUID, unit)
    if not readable(guid, "string") then return false end
    local npc = BossHealth.NpcID(guid)
    if not npc then
        local nm = call(UnitName, unit)
        npc = readable(nm, "string") and math.floor(idOf(nil, nm)) or nil
    end
    local m = mine()
    local r = npc and m and m.m[npc]
    if not r then return false end
    r.s = r.s or {}
    for _, id in ipairs(r.s) do if id == spellID then return false end end
    if #r.s >= BossHealth.SPELLS then return false end
    r.s[#r.s + 1] = math.floor(spellID)
    publishSoon()
    Bus.Emit("BossHealth.Changed")
    return true
end

-- The guild's knowledge of each boss: { [lower name] = { npc, name, hp, mp, type, family, level, class,
-- zone, spells = { id, ... }, at, by } }. Numbers: the newest reading; spells: everyone's.
function BossHealth.All()
    local out, spells = {}, {}
    for who, rec in Replica.Each("bosshp") do
        if Guild.IsMember(who) then
            for npc, r in pairs(rec.d.m) do
                local k = Util.Lower(r.n)
                if not out[k] or r.t > out[k].at then
                    out[k] = { npc = npc, name = r.n, hp = r.h, mp = r.mp, type = r.ty, family = r.fa, level = r.lv,
                        class = r.cl, zone = r.z, at = r.t, by = who }
                end
                spells[k] = spells[k] or {}
                for _, id in ipairs(r.s or {}) do spells[k][id] = true end
            end
        end
    end
    for k, b in pairs(out) do
        b.spells = {}
        for id in pairs(spells[k] or {}) do b.spells[#b.spells + 1] = id end
        table.sort(b.spells)
    end
    return out
end

function BossHealth.Of(name)
    if type(name) ~= "string" then return nil end
    return BossHealth.All()[Util.Lower(name)]
end

function BossHealth.SpellName(id)
    local get = (C_Spell and C_Spell.GetSpellName) or (GetSpellInfo and function(x) return (GetSpellInfo(x)) end)
    local name = get and call(get, id)
    return readable(name, "string") and name or ("spell " .. id)
end

-- /nest boss: what happened with the last boss targeted.
function BossHealth.Report()
    local L = ns.L
    if not last then
        ns.Print(L["No boss targeted yet. Target a boss out of combat, in a dungeon or a raid."])
    elseif last.hp then
        ns.Print(string.format(L["Last boss: %s, %s health (shared with the guild)."], last.name, BossHealth.Format(last.hp)))
    elseif last.why == "in combat" then
        ns.Print(string.format(L["Last boss: %s. In combat: target it again out of combat."], last.name))
    else
        ns.Print(string.format(L["Last boss: %s. The game hides its health from add-ons here."], last.name))
    end
end

ns.Export.Section("boss_health", function()
    local Json, list = ns.Json, ns.Json.Array()
    for _, b in pairs(BossHealth.All()) do
        local spells = Json.Array()
        for i, id in ipairs(b.spells) do spells[i] = { id = id, name = BossHealth.SpellName(id) } end
        list[#list + 1] = { npc_id = b.npc, name = b.name, health = b.hp, mana = b.mp or Json.null,
            creature_type = b.type or Json.null, family = b.family or Json.null, level = b.level or Json.null,
            classification = b.class or Json.null, instance = b.zone or Json.null, spells = spells,
            seen_at = Json.Time(b.at), seen_by = Util.Slug(b.by) }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end)

function BossHealth:OnEnable()
    Bus.On("PLAYER_TARGET_CHANGED", function() pcall(BossHealth.Read, "target") end)
    Bus.On("UPDATE_MOUSEOVER_UNIT", function() pcall(BossHealth.Read, "mouseover") end)
    -- Nobody needs to target the boss (bug 2026-12-15: nothing was noted
    -- because raiders only target it in combat): its name plate shows up
    -- when the raid walks near it, before the pull.
    Bus.On("NAME_PLATE_UNIT_ADDED", function(_, unit) pcall(BossHealth.Read, unit) end)
    Bus.On("INSTANCE_ENCOUNTER_ENGAGE_UNIT", function()
        for i = 1, 5 do pcall(BossHealth.Read, "boss" .. i) end
    end)
    -- Group members' targets, out of combat (someone usually targets the boss before the pull).
    Bus.On("UNIT_TARGET", function(_, unit)
        if type(unit) == "string" and (unit:match("^party%d$") or unit:match("^raid%d+$")) then
            pcall(BossHealth.Read, unit .. "target")
        end
    end)
    -- Targeted during the fight: try again once it is over.
    Bus.On("PLAYER_REGEN_ENABLED", function() ns.After(1, function() pcall(BossHealth.Read, "target") end) end)
    local function cast(_, unit, _, spellID) pcall(BossHealth.SawCast, unit, spellID) end
    Bus.On("UNIT_SPELLCAST_START", cast)
    Bus.On("UNIT_SPELLCAST_CHANNEL_START", cast)
    Bus.On("UNIT_SPELLCAST_SUCCEEDED", cast)
    Bus.On("Replica.Changed", function(_, kind) if kind == "bosshp" then Bus.Emit("BossHealth.Changed") end end)
end
