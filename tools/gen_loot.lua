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

-- Cross-check fixes for the Forever raids (2026-12-19) ----------------
-- AtlasLoot is the base. Then each raid boss list is corrected with two more
-- sources: the "Dungeon Journal" add-on by Exehn (3.0.13, boss and loot lists
-- checked in game) and Wowhead Forever's drop data (which boss or boss chest
-- the item was looted from). Item ids only: facts, no text copied.
-- Rule: Wowhead drop data wins, then Dungeon Journal, then AtlasLoot.
-- An item no source places yet goes on the boss it most likely belongs to
-- (Kawa 2026-12-19: "put them on the boss they should belong to"); those are
-- marked GUESS below and listed in docs/LOOT-SOURCES.md.
local RAID_FIXES = {
    BarrowDeepsRaid = {
        rename = { ["Umbrinoth (Bonus Boss)"] = "Umbrinoth" },
        move = {
            [278943] = "Del'lynar Songwood", -- Bracers of Elsewhere: Wowhead (Del'lynar's Effects), DJ
            [278665] = "Del'lynar Songwood", -- Riftbite: DJ
            [278671] = "Del'lynar Songwood", -- Parallax (2% haste staff): Wowhead, DJ
            [278940] = "Del'lynar Songwood", -- Circlet of Preserved Moments: DJ
            [278945] = "Del'lynar Songwood", -- The Uncertain Circle: DJ
            [279499] = "Del'lynar Songwood", -- Paradox Band: Wowhead, DJ
            [278971] = "Del'lynar Songwood", -- Gloves of Distant Self: Wowhead
            [278670] = "Ravus and Darlissa", -- Edge of Obsession: Wowhead (Darlissa), DJ
            [278944] = "Sonya Darkhallow", -- Waistguard of the Inexorable: DJ
            [278957] = "Sonya Darkhallow", -- Buriza-Do Kyanon: DJ
            [278976] = "Sonya Darkhallow", -- Footpads of Final Judgment: DJ
            [278979] = "Sonya Darkhallow", -- Warden's Resolve: DJ
            [278980] = "Sonya Darkhallow", -- Hunter's Trophy: DJ
            [278978] = "Sonya Darkhallow", -- Bracers of Unending Watch: GUESS (Warden theme)
            [279503] = "Sonya Darkhallow", -- Talons of the Iron Raven: GUESS (item level 75, last boss)
            [278970] = "Umbrinoth", -- Legwraps of Gathering Flame: Wowhead
            [278608] = "Umbrinoth", -- Demonhide Harness: DJ
            [278923] = "Umbrinoth", -- Grips of Tortured Worlds: DJ
            [278926] = "Umbrinoth", -- Fallen World Girdle: Wowhead, DJ
            [278678] = "Umbrinoth", -- Drazhuul, Harvester of Empires: GUESS (demon theme)
            [278925] = "Umbrinoth", -- Skullforged Pauldrons: GUESS (demon theme)
            -- New epics seen in game Dec 18 (Kami Labs + ForeverChanges list them, no boss named).
            [278973] = "Umbrinoth", -- Warhide Vest: Wowhead (dropped by Umbrinoth, 2026-12-21)
            [278986] = "Umbrinoth", -- Defiance Waistcord: Wowhead (dropped by Umbrinoth, 2026-12-21)
            [278990] = "Umbrinoth", -- Left Tusk of Umbrinoth: TO BE CONFIRMED (name)
            [280573] = "Umbrinoth", -- Right Tusk of Umbrinoth: TO BE CONFIRMED (name)
            [278915] = "Umbrinoth", -- Pauldrons of Shattered Summits: TO BE CONFIRMED
            [278917] = "Umbrinoth", -- Drape of the Black March: TO BE CONFIRMED
            [278922] = "Umbrinoth", -- Legion Commander Mantle: TO BE CONFIRMED
            [278974] = "Umbrinoth", -- Dreadbound Sabatons: TO BE CONFIRMED
        },
        -- Shown "(To be confirmed)" in the add-on: seen in game, boss not known by any source yet.
        tbc = { 278915, 278917, 278922, 278974, 278990, 280573 },
        -- Recipes from the raid's trash (DJ; Wowhead: e.g. Frost Elemental).
        trash = { 279295, 279296, 279297, 279298, 279299, 279300, 279301, 279302, 279303, 279304, 279305,
            279306, 279307, 279308, 279309, 279310, 279311, 279312, 279313, 279314, 279315, 279316, 279317,
            279318, 279319, 279320, 279321, 279322 },
    },
    MountHyjal = {
        move = {
            [278441] = "Nythus the Dreambound", -- Dreamless Sky Epaulets: Wowhead (Dreambound Cache)
            [278452] = "The Wild King", -- Warplate of Burden: GUESS (no data anywhere yet)
            [280212] = "The Wild King", -- Band of Fallen Ambition: Wowhead, DJ
            [280603] = "The Wild King", -- Gray Druid Moose Mount: Wowhead, DJ
        },
        trash = { 279295, 279296, 279297, 279298, 279299, 279300, 279301, 279302, 279304, 279305, 279306,
            279307, 279308, 279309, 279312, 279313, 279315, 279316, 279317, 279318, 279319, 279320, 279321,
            279322 },
    },
    OnyxiasLairNew = {
        move = {
            [17966] = "Onyxia", -- Onyxia Hide Backpack: Wowhead, DJ
            [18423] = "Onyxia", -- Head of Onyxia: DJ
            [18705] = "Onyxia", -- Mature Black Dragon Sinew: DJ
            [21106] = "Onyxia", -- Draconic for Dummies: DJ
            [21108] = "Onyxia", -- Draconic for Dummies: DJ
        },
    },
}

local TBC = {}                  -- item ids shown "(To be confirmed)"
local function applyFixes(inst)
    local fx = RAID_FIXES[inst.k]
    if not fx then return end
    for _, id in ipairs(fx.tbc or {}) do
        assert(fx.move and fx.move[id], "tbc item " .. id .. " has no boss in " .. inst.k)
        TBC[#TBC + 1] = id
    end
    local byName = {}
    for _, b in ipairs(inst.b) do
        b.n = (fx.rename and fx.rename[b.n]) or b.n
        byName[b.n] = b
    end
    -- Take every moved item out of every list, then put it on its boss.
    for _, b in ipairs(inst.b) do
        local keep = {}
        for _, id in ipairs(b.i) do
            if not (fx.move and fx.move[id]) then keep[#keep + 1] = id end
        end
        b.i = keep
    end
    local ids = {}
    for id in pairs(fx.move or {}) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local b = assert(byName[fx.move[id]], "unknown boss " .. fx.move[id] .. " in " .. inst.k)
        b.i[#b.i + 1] = id
    end
    if fx.trash then
        local t = byName.Trash
        if not t then
            t = { n = "Trash", i = {}, trash = true }
            inst.b[#inst.b + 1] = t
            byName.Trash = t
        end
        local seen = {}
        for _, id in ipairs(t.i) do seen[id] = true end
        for _, id in ipairs(fx.trash) do
            if not seen[id] then seen[id] = true; t.i[#t.i + 1] = id end
        end
    end
    -- Drop lists left empty (e.g. "Boss not confirmed yet" once all are placed).
    local kept = {}
    for _, b in ipairs(inst.b) do
        if #b.i > 0 then kept[#kept + 1] = b end
    end
    inst.b = kept
end
for _, inst in ipairs(list) do applyFixes(inst) end

-- Write ---------------------------------------------------------------
local function q(s) return string.format("%q", s) end
local lines = {
    "-- GENERATED by tools/gen_loot.lua: do not edit by hand.",
    "-- Loot tables from \"AtlasLoot Classic Forever\" " .. version .. " by Sliccer (CurseForge project 1422985),",
    "-- a fork of AtlasLootClassic by Hoizame. Licensed GNU GPL v2: see LICENSE and README (Credits).",
    "-- Per instance: k key, n name, r raid, s size, id game instance id (GetInstanceInfo), f new in Forever,",
    "-- b bosses { n name, t trash, i item ids }. tbc = items whose boss is not confirmed yet.",
    "-- Forever raids cross-checked with the Dungeon Journal add-on and Wowhead Forever drop data:",
    "-- see RAID_FIXES in tools/gen_loot.lua and docs/LOOT-SOURCES.md.",
    "local _, ns = ...",
    "ns.LootData = { source = " .. q("AtlasLoot Classic Forever " .. version .. ", raids cross-checked with Dungeon Journal and Wowhead") .. ", instances = {",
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
table.sort(TBC)
local tbc = {}
for i, id in ipairs(TBC) do tbc[i] = "[" .. id .. "] = true" end
lines[#lines + 1] = "}, tbc = { " .. table.concat(tbc, ", ") .. " } }"
local fh = assert(io.open(out, "w"))
fh:write(table.concat(lines, "\n"), "\n")
fh:close()
print(string.format("%d instances, %d bosses, %d item rows -> %s", #list, bosses, items, out))
