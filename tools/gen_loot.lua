-- Angry Owl Nest - build AngryOwlNest/Data/Loot.lua from AtlasLoot Classic Forever.
--
--   lua5.1 tools/gen_loot.lua <AtlasLootClassic_DungeonsAndRaids/data.lua> <version> [out]
--
-- Source: "AtlasLoot Classic Forever" by Sliccer (CurseForge project 1422985,
-- GNU GPL v2), a fork of AtlasLootClassic (Hoizame). Its data file is run
-- here with small stand-ins for the AtlasLoot and game functions it calls,
-- then the loot tables are written out as plain item ids per boss.
-- Kept: every dungeon (classic dungeons carry the Forever additions) and the
-- Forever raids. Left out: classic raids that are not in WoW Forever
-- (Molten Core, Zul'Gurub, Blackwing Lair, Ahn'Qiraj, Naxxramas, world bosses),
-- extra lists (keys, sets, books) and drop rates (Classic numbers).
local src, version, out = arg[1], arg[2] or "?", arg[3] or "AngryOwlNest/Data/Loot.lua"
assert(src, "usage: lua5.1 tools/gen_loot.lua <data.lua> <version> [out]")

local SKIP = { WorldBosses = true, MoltenCore = true, ["Zul'Gurub"] = true, BlackwingLair = true,
    TheRuinsofAhnQiraj = true, TheTempleofAhnQiraj = true, Naxxramas = true }
-- Forever names and sizes (gamingcy.com/blog/wow-forever-raids-and-dungeons, checked 2026-12-13).
local RAIDS = {
    BarrowDeepsRaid = { "Barrow Deeps", 10 },
    MountHyjal = { "Hyjal Summit", 20 },
    OnyxiasLairNew = { "Onyxia's Lair", 40 },
}
local FOREVER_DUNGEONS = { TheHallOfThanes = 1, TheRuinsOfLordaeron = 2, ExcavationSiteWetlands = 3,
    TheCityOfDalaran = 4, TheDrownedCity = 5, TheKrolDokStronghold = 6, TheAlcazPrison = 7,
    TheBlackmawHold = 8, ShapersTerrace = 9 }
local AREA = { [2437] = "Ragefire Chasm", [718] = "Wailing Caverns", [1581] = "The Deadmines",
    [209] = "Shadowfang Keep", [719] = "Blackfathom Deeps", [717] = "The Stockade", [721] = "Gnomeregan",
    [491] = "Razorfen Kraul", [796] = "Scarlet Monastery", [722] = "Razorfen Downs", [1337] = "Uldaman",
    [1176] = "Zul'Farrak", [2100] = "Maraudon", [1477] = "The Temple of Atal'Hakkar",
    [1584] = "Blackrock Depths", [2557] = "Dire Maul", [2057] = "Scholomance", [2017] = "Stratholme" }

-- Stand-ins -----------------------------------------------------------
local anything = setmetatable({}, { __index = function() return function() end end })
local function frame() return setmetatable({}, { __index = function() return function() return nil end end }) end
local data = {}
local dataMeta = {}
local n = 0
local function newKey(prefix) n = n + 1; return prefix .. n end
function dataMeta.AddDifficulty(_, name) return newKey("DIFF:" .. tostring(name) .. ":") end
function dataMeta.AddContentType(_, name) return "CT:" .. tostring(name) end
function dataMeta.AddItemTableType(_, name) return "IT:" .. tostring(name) end
function dataMeta.AddExtraItemTableType(_, name) return "XT:" .. tostring(name) end
setmetatable(data, { __index = dataMeta })

local AL = setmetatable({}, { __index = function(_, k) return k end })
_G.AtlasLoot = {
    CLASSIC_VERSION_NUM = 11500, WRATH_VERSION_NUM = 30000,
    ItemDB = { Add = function() return data end },
    Locales = AL,
    ReturnForGameVersion = function(classic) return classic end,
    -- We stand for the Classic-era client: "at least Wrath" is false (holiday
    -- bosses of later expansions drop out), "below Wrath" is true.
    GameVersion_LT = function(_, _, a) return a end,
    GameVersion_GE = function() return false end,
    GameVersion_EQ = function() return false end,
    Data = anything, GUI = anything,
}
_G.C_Map = { GetAreaInfo = function(id) return AREA[id] or error("unknown area " .. tostring(id)) end }
_G.UnitFactionGroup = function() return "Horde" end
_G.FACTION_HORDE, _G.FACTION_ALLIANCE = "Horde", "Alliance"
_G.CreateFrame = frame
_G.hooksecurefunc = function() end
_G.ATLASLOOT_IT_AMOUNT1, _G.ATLASLOOT_IT_AMOUNT2 = "amount1", "amount2"
_G.ATLASLOOT_IT_HORDE, _G.ATLASLOOT_IT_ALLIANCE = "horde", "alliance"
_G.ATLASLOOT_DUNGEON_COLOR, _G.ATLASLOOT_RAID20_COLOR, _G.ATLASLOOT_RAID40_COLOR = {}, {}, {}

local chunk = assert(loadfile(src))
chunk("AtlasLootClassic_DungeonsAndRaids")

-- Extract -------------------------------------------------------------
local RENAME = { ["UNCONFIRMED WICH BOSS DROPS THIS"] = "Boss not confirmed yet" }
local function clean(name)
    name = RENAME[name] or tostring(name or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    return (name:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function itemsOf(boss)
    -- The first difficulty list with items (dungeons: NORMAL; raids: the raid one).
    local best
    for k, v in pairs(boss) do
        if type(k) == "string" and k:find("^DIFF:") and type(v) == "table" then
            local ids, seen = {}, {}
            for _, row in ipairs(v) do
                -- Faction items: both versions (the guild is Horde, friends may not be).
                local id = type(row) == "table" and (row[2] or row.horde)
                if type(row) == "table" and type(row.alliance) == "number" and not seen[row.alliance] and row.horde then
                    seen[row.alliance] = true
                    ids[#ids + 1] = row.alliance
                end
                if type(id) == "number" and id > 0 and id < 2 ^ 31 and not seen[id] then
                    seen[id] = true
                    ids[#ids + 1] = id
                end
            end
            if #ids > 0 and (not best or #ids > #best) then best = ids end
        end
    end
    return best
end

local list = {}
for key, inst in pairs(data) do
    if type(inst) == "table" and type(inst.items) == "table" and not SKIP[key] then
        local raid = RAIDS[key]
        local isRaid = raid or (tostring(inst.ContentType or ""):find("Raid") ~= nil)
        if not isRaid or raid then
            local bosses = {}
            for _, b in ipairs(inst.items) do
                if type(b) == "table" and (not b.ExtraList or clean(b.name):lower():find("trash")) then
                    local ids = itemsOf(b)
                    local name = clean(b.name)
                    if ids and name ~= "" then
                        bosses[#bosses + 1] = { n = name, i = ids, trash = name:lower():find("trash") ~= nil }
                    end
                end
            end
            if #bosses > 0 then
                list[#list + 1] = {
                    k = key, n = raid and raid[1] or (clean(inst.name) ~= "" and clean(inst.name)) or AREA[inst.MapID] or key, raid = raid and true or false,
                    size = raid and raid[2] or 5, inst = tonumber(inst.InstanceID), forever = (raid or FOREVER_DUNGEONS[key]) and true or false,
                    order = raid and 0 or (FOREVER_DUNGEONS[key] and 1 or 2), b = bosses,
                }
            end
        end
    end
end
table.sort(list, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    if a.raid and b.raid then return a.size < b.size end
    if FOREVER_DUNGEONS[a.k] and FOREVER_DUNGEONS[b.k] then return FOREVER_DUNGEONS[a.k] < FOREVER_DUNGEONS[b.k] end
    return a.n < b.n
end)

-- Write ---------------------------------------------------------------
local function q(s) return string.format("%q", s) end
local lines = {
    "-- GENERATED by tools/gen_loot.lua: do not edit by hand.",
    "-- Loot tables from \"AtlasLoot Classic Forever\" " .. version .. " by Sliccer (CurseForge project 1422985),",
    "-- a fork of AtlasLootClassic by Hoizame. Licensed GNU GPL v2: see LICENSE and README (Credits).",
    "-- Per instance: k key, n name, r raid, s size, id game instance id (GetInstanceInfo), f new in Forever,",
    "-- b bosses { n name, t trash, i item ids }.",
    "local _, ns = ...",
    "ns.LootData = { source = " .. q("AtlasLoot Classic Forever " .. version) .. ", instances = {",
}
local items, bosses = 0, 0
for _, inst in ipairs(list) do
    lines[#lines + 1] = string.format("{ k = %s, n = %s, r = %s, s = %d, id = %s, f = %s, b = {",
        q(inst.k), q(inst.n), tostring(inst.raid), inst.size, inst.inst and tostring(inst.inst) or "nil", tostring(inst.forever))
    for _, b in ipairs(inst.b) do
        bosses = bosses + 1
        items = items + #b.i
        lines[#lines + 1] = string.format("  { n = %s,%s i = { %s } },", q(b.n), b.trash and " t = true," or "",
            table.concat(b.i, ", "))
    end
    lines[#lines + 1] = "} },"
end
lines[#lines + 1] = "} }"
local fh = assert(io.open(out, "w"))
fh:write(table.concat(lines, "\n"), "\n")
fh:close()
print(string.format("%d instances, %d bosses, %d item rows -> %s", #list, bosses, items, out))
