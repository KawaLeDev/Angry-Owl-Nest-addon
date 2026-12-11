----------------------------------------------------------------------
-- Angry Owl Nest - Boss health (D52)
--
-- Kawa (2026-12-11): when a member targets a raid or dungeon boss, note its
-- maximum health and share it, so Raid > Guides shows the real number.
-- Passive and silent: nothing to click. Only reading what the target frame
-- already shows; no protected action.
--
-- The modern client hides combat numbers from add-ons ("secret values"):
-- the boss's health may be unreadable in combat or inside instances. So it
-- is read only OUT OF COMBAT, and only when the game lets the add-on read
-- it (Util.Readable). If the game hides it, nothing is recorded; /nest boss
-- says what happened with the last boss targeted.
--
--   "bosshp"  one record per character: { u, m = { [npcID] = { n = name, h = max health, t = when } } }
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local BossHealth = ns:Module("BossHealth", { deps = { "Replica", "Players", "Export" } })
ns.BossHealth = BossHealth

BossHealth.MAX = 64
local S = Schema
local READING = S.Obj({ n = S.Text(48), h = S.Int(1, 2 ^ 40), t = S.Int(0, 2 ^ 40) })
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
    local ok, a = pcall(fn, ...)
    if ok then return a end
    return nil
end

-- Look at the target. Returns true when a reading was recorded.
function BossHealth.Read()
    if not (UnitExists and call(UnitExists, "target")) then return false end
    if UnitIsPlayer and call(UnitIsPlayer, "target") then return false end
    local level = call(UnitLevel, "target")
    local class = call(UnitClassification, "target")
    if not Util.Readable(level, class) then return false end
    if level ~= -1 and class ~= "worldboss" then return false end      -- bosses only ("??" level)
    local name = call(UnitName, "target")
    local guid = call(UnitGUID, "target")
    if not Util.Readable(name, guid) or type(name) ~= "string" then return false end
    local npc = BossHealth.NpcID(guid)
    if not npc then return false end
    if InCombatLockdown and InCombatLockdown() then
        last = { name = name, why = "in combat" }
        return false
    end
    local hp = call(UnitHealthMax, "target")
    if not Util.Readable(hp) or type(hp) ~= "number" or hp < 1 then
        last = { name = name, why = "hidden" }
        return false
    end
    hp = math.floor(hp)
    last = { name = name, hp = hp }
    local m = mine()
    if not m then return false end
    local old = m.m[npc]
    if old and old.h == hp and Util.Now() - old.t < 86400 then return false end
    m.m[npc] = { n = Util.CleanText(name, 48), h = hp, t = Util.Now() }
    -- Keep the newest readings only.
    local ids = {}
    for id in pairs(m.m) do ids[#ids + 1] = id end
    if #ids > BossHealth.MAX then
        table.sort(ids, function(a, b) return m.m[a].t < m.m[b].t end)
        for i = 1, #ids - BossHealth.MAX do m.m[ids[i]] = nil end
    end
    if not told[npc] then
        told[npc] = true
        ns.Print(string.format(ns.L["Boss health noted for the guild: %s, %s."], name, BossHealth.Format(hp)))
    end
    ns.Coalesce("bosshp.publish", 10, function()
        local mm = mine()
        if mm and Guild.InGuild() then
            mm.u = math.max(Util.Now(), mm.u + 1)
            Replica.Publish("bosshp", mm)
        end
    end)
    Bus.Emit("BossHealth.Changed")
    return true
end

-- The guild's newest reading for each boss: { [lower name] = { npc, name, hp, at, by } }.
function BossHealth.All()
    local out = {}
    for who, rec in Replica.Each("bosshp") do
        if Guild.IsMember(who) then
            for npc, r in pairs(rec.d.m) do
                local k = Util.Lower(r.n)
                if not out[k] or r.t > out[k].at then out[k] = { npc = npc, name = r.n, hp = r.h, at = r.t, by = who } end
            end
        end
    end
    return out
end

function BossHealth.Of(name)
    if type(name) ~= "string" then return nil end
    return BossHealth.All()[Util.Lower(name)]
end

-- /nest boss: what happened with the last boss targeted.
function BossHealth.Report()
    local L = ns.L
    if not last then
        ns.Print(L["No boss targeted yet. Target a boss out of combat."])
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
    for _, r in pairs(BossHealth.All()) do
        list[#list + 1] = { npc_id = r.npc, name = r.name, health = r.hp, seen_at = Json.Time(r.at),
            seen_by = Util.Slug(r.by) }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end)

function BossHealth:OnEnable()
    Bus.On("PLAYER_TARGET_CHANGED", function() pcall(BossHealth.Read) end)
    -- Targeted during the fight: try again once it is over.
    Bus.On("PLAYER_REGEN_ENABLED", function() ns.After(1, function() pcall(BossHealth.Read) end) end)
    Bus.On("Replica.Changed", function(_, kind) if kind == "bosshp" then Bus.Emit("BossHealth.Changed") end end)
end
