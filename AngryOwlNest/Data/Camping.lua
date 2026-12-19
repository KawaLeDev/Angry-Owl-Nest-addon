-- Camping on WoW Forever 1.60.1 (Encyclopedia > Camping, Kawa 2026-12-17): campfire kits, every camp
-- object of every profession (tiers 1-3), their buffs, materials, blueprints and who drops them.
-- Item ids and drop sources: AllTheThings' WoW Forever database (MIT License, Copyright (c) 2026
-- AllTheThings WoW Addon, https://github.com/ATTWoWAddon/AllTheThings), commit a34aafe.
-- Drop chances: Wowhead WoW Forever item pages (player-reported averages), read 2026-12-17.
-- Buff values at level 60, materials and rules cross-checked with wow-professions.com, wowforever.be,
-- mmonster.co, themythlands.com, rankedboost.com and Blizzard's camping article. In our own words.
-- Research notes: knowledge/data/professions/camping-forever.md.
-- Text tokens, turned into game links by the page: {i:ID:Name} item.
-- mats / tools: { item id, count, name }. drops: { boss, place, chance in % or nil }.
local _, ns = ...

local D = {}
ns.CampingData = D

D.rules = {
    { "HOW IT WORKS", "1. A cook places a campfire (Cooking).\n"
        .. "2. Each player places ONE camp object next to it. A Basic Campfire holds 3 objects, a Journeyman 5, an Expert 10.\n"
        .. "3. Sit (/sit) or craft next to the fire for 1 minute: you get CAMP BENEFITS, one buff with the effect of every object, "
        .. "for 1 hour. Sit again to add objects placed later.\n"
        .. "4. Anyone gets the buffs, with or without the professions." },
    { "GOOD TO KNOW", "- All camp objects share a 1 hour cooldown: one object per player per hour.\n"
        .. "- Campfire: 5 minutes cooldown, it burns about 10 minutes.\n"
        .. "- Camp buffs are weaker copies of class buffs and never stack with them. Since 18 Dec the camp buff "
        .. "stays on you but gives nothing while the class buff is up (any rank), and works again when it ends: "
        .. "e.g. Mana Well shows 0 mp5 during Blessing of Wisdom.\n"
        .. "- Make objects in advance: they stack by 20 in your bags.\n"
        .. "- Tier 2 and tier 3 objects give the tier 1 buff of their profession too, and can be placed over the tier 1 object to replace it.\n"
        .. "- Tier 1 comes from the trainer (skill 20) or the quest Camping 101. Tiers 2 and 3 need a BLUEPRINT that drops in dungeons; "
        .. "the special tier 3 material drops from the same boss as its blueprint." },
    { "FOR A RAID NIGHT", "- An Expert Campfire holds 10 objects: one cook and 10 players with different professions fill it.\n"
        .. "- Class buffs win, so place the objects whose class buff your raid lacks (no druid: Enchanted Lute; no priest: First Aid Kit, Faction Banner).\n"
        .. "- Buffs for everyone: Fish Bowl (8% all stats), Camp Chair (2% crit, but not with a druid's Leader of the Pack or Moonkin Aura), Lodestone (melee attack power).\n"
        .. "- Not checked yet: whether Camp Benefits stay on you when you zone into a raid. Look at your buffs after you zone in." },
    { "REPORTED BY PLAYERS, NOT CONFIRMED", "- Rock Garden: Blizzard said it did not give the Lodestone buff; the ore node is slow to mine.\n"
        .. "- Arcane Salvager: a Boosted Disenchanting buff next to it, maybe a chance of one more of the best result.\n"
        .. "- Cookie's Feast: a small Stamina food (3 Stamina for 15 minutes in the beta).\n"
        .. "- Scarlet Banner: a camp object of no profession and no buff, from a puzzle in the Scarlet Monastery Library." },
    { "ABOUT DROP CHANCES", "Drop chances live on Blizzard's servers. The numbers here are what Wowhead players recorded on Forever "
        .. "(December 2026): your luck will vary. Sources: AllTheThings (MIT), Wowhead, wow-professions.com, wowforever.be." },
}

-- Campfire kits (Cooking). learn = skill to learn the blueprint, use = skill to place the fire.
D.fires = {
    { item = 279981, name = "Basic Campfire Kit", slots = 3, learn = 1, use = 1,
      mats = { { 4470, 1, "Simple Wood" } }, tools = { { 4471, 1, "Flint and Tinder" } } },
    { item = 279961, name = "Journeyman Campfire Kit", slots = 5, learn = 90, use = 90,
      bp = 273087, bpName = "Blueprint: Journeyman Campfire", drops = { { "Lord Serpentis", "Wailing Caverns", 6.56 } },
      mats = { { 11291, 1, "Star Wood" } }, tools = { { 4471, 1, "Flint and Tinder" } } },
    { item = 279974, name = "Expert Campfire Kit", slots = 10, learn = 200, use = 220,
      bp = 273101, bpName = "Blueprint: Expert Campfire", drops = { { "Slavecrusher Grox", "Krol'dok Stronghold", 4.07 } },
      mats = { { 272941, 1, "Thick Logs" } }, tools = { { 4471, 1, "Flint and Tinder" } },
      note = "Thick Logs cost about 18 to 20 gold each at the vendor. The blueprint is learned at 200, the kit needs 220." },
}
D.woodNote = "All woods are sold by trade goods vendors."

-- Professions in the same order as Encyclopedia > Professions. tiers[1..3]: skill, item, name,
-- buff (tier 1, level 60 value) and stack (the class buff it does not stack with), or does (tiers 2-3).
D.profs = {
    { line = 171, icon = "Trade_Alchemy", tiers = {
        { skill = 20, item = 279956, name = "Mana Well", buff = "up to 29 mana every 5 seconds", stack = "Blessing of Wisdom",
          mats = { { 2447, 1, "Peacebloom" }, { 3371, 1, "Empty Vial" } } },
        { skill = 140, item = 279970, name = "Fermenter", does = "a station some Alchemy recipes need",
          bp = 273085, drops = { { "Rath'mael", "Ruins of Lordaeron", 7.31 } },
          mats = { { 3372, 1, "Leaded Vial" }, { 3356, 1, "Kingsblood" }, { 2452, 1, "Swiftthistle" } } },
        { skill = 300, item = 279990, name = "Alchemy Laboratory", does = "a station some Alchemy recipes need",
          bp = 273112, drops = { { "Ras Frostwhisper", "Scholomance", 3.17 } },
          mats = { { 273125, 1, "Lich's Index Finger" }, { 8925, 1, "Crystal Vial" }, { 13463, 2, "Dreamfoil" } } },
    } },
    { line = 164, icon = "Trade_BlackSmithing", tiers = {
        { skill = 20, item = 279944, name = "Sharpening Wheel", buff = "up to 34 Strength", stack = "Strength of Earth Totem",
          mats = { { 2835, 1, "Rough Stone" }, { 2840, 1, "Copper Bar" } } },
        { skill = 140, item = 279988, name = "Anvil", does = "an anvil: craft plans anywhere",
          bp = 273086, drops = { { "Gilnid", "The Deadmines", 7.08 } },
          mats = { { 2841, 5, "Bronze Bar" }, { 3478, 2, "Coarse Grinding Stone" }, { 2319, 2, "Medium Leather" } } },
        { skill = 300, item = 279955, name = "Master Forge", does = "a station many Blacksmithing plans need",
          bp = 273113, drops = { { "Golem Lord Argelmach", "Blackrock Depths", 3.70 } },
          mats = { { 273127, 1, "Golem Heart" }, { 12359, 5, "Thorium Bar" }, { 8170, 2, "Rugged Leather" } } },
    } },
    { line = 333, icon = "Trade_Engraving", tiers = {
        { skill = 20, item = 279976, name = "Enchanted Lute", buff = "308 armor, +13 all stats, +22 all resistances",
          stack = "Mark of the Wild", mats = { { 4470, 1, "Simple Wood" }, { 10940, 1, "Strange Dust" } } },
        { skill = 140, item = 279985, name = "Arcane Salvager", does = "better disenchanting next to it (see Encyclopedia > Disenchanting)",
          bp = 273103, drops = { { "Charlga Razorflank", "Razorfen Kraul" }, { "Shade of the Archmage", "City of Dalaran" },
              { "Rath'mael", "Ruins of Lordaeron" } },
          mats = { { 11137, 2, "Vision Dust" }, { 11174, 1, "Lesser Nether Essence" } }, tools = { { 11130, 1, "Runed Golden Rod" } } },
        { skill = 300, item = 279987, name = "Arcane Forge", does = "a station some Enchanting formulas need",
          bp = 273116, drops = { { "Nanaya", "The Shaper's Terrace", 3.69 } },
          mats = { { 273128, 1, "Maker's Spark" }, { 14344, 2, "Large Brilliant Shard" }, { 16203, 4, "Greater Eternal Essence" } } },
    } },
    { line = 202, icon = "Trade_Engineering", tiers = {
        { skill = 20, item = 279950, name = "Reagent Bot", buff = "no buff: a vendor that sells class reagents and profession supplies",
          mats = { { 4359, 1, "Handful of Copper Bolts" }, { 4361, 1, "Copper Tube" } } },
        { skill = 140, item = 279949, name = "Repair Bot", does = "the Reagent Bot plus repairs for the whole camp",
          bp = 273092, drops = { { "Sneed", "The Deadmines", 7.32 } },
          mats = { { 4375, 2, "Whirring Bronze Gizmo" }, { 4371, 1, "Bronze Tube" }, { 4234, 1, "Heavy Leather" } },
          tools = { { 6219, 1, "Arclight Spanner" } } },
        { skill = 300, item = 279989, name = "Anarchist's Workbench", does = "a station some Engineering schematics need",
          bp = 273117, drops = { { "Ezra Grimm", "Stratholme", 4.00 } },
          mats = { { 273129, 1, "Essence of Anarchy" }, { 15994, 2, "Thorium Widget" } }, tools = { { 6219, 1, "Arclight Spanner" } } },
    } },
    { line = 165, icon = "INV_Misc_ArmorKit_17", tiers = {
        { skill = 20, item = 279978, name = "Camp Tent", buff = "rested XP up to 5% of a level, once per hour, then Boosted Rest for 1 hour",
          mats = { { 2318, 5, "Light Leather" } } },
        { skill = 125, item = 279941, name = "Tanning Rack", does = "a station many Leatherworking patterns need",
          bp = 273096, drops = { { "Razorclaw the Butcher", "Shadowfang Keep", 7.44 } },
          mats = { { 2319, 5, "Medium Leather" }, { 2321, 3, "Fine Thread" }, { 4470, 2, "Simple Wood" } } },
        { skill = 300, item = 279945, name = "Sewing Machine", does = "a station many Leatherworking patterns need",
          bp = 273121, drops = { { "Vectus", "Scholomance", 3.61 } },
          mats = { { 273130, 1, "Undeath Engine" }, { 8170, 5, "Rugged Leather" }, { 14341, 1, "Rune Thread" } } },
    } },
    { line = 197, icon = "Trade_Tailoring", tiers = {
        { skill = 20, item = 279972, name = "Faction Banner", buff = "up to 32 Spirit, for your own faction only", stack = "Divine Spirit",
          mats = { { 2996, 1, "Bolt of Linen Cloth" }, { 2320, 1, "Coarse Thread" } } },
        { skill = 140, item = 279943, name = "Spinning Wheel", does = "a station many Tailoring patterns need",
          bp = 273099, drops = { { "Unstable Sentinel", "City of Dalaran", 7.29 } },
          mats = { { 4470, 2, "Simple Wood" }, { 4305, 5, "Bolt of Silk Cloth" }, { 2321, 3, "Fine Thread" } } },
        { skill = 300, item = 279959, name = "Loom", does = "a station many Tailoring patterns need",
          bp = 273124, drops = { { "Baroness Anastari", "Stratholme", 6.79 } },
          mats = { { 273131, 1, "Bottled Screams" }, { 14048, 4, "Bolt of Runecloth" }, { 4470, 4, "Simple Wood" } } },
    } },
    { line = 182, icon = "Trade_Herbalism", tiers = {
        { skill = 20, item = 279962, name = "Incense Candle", buff = "up to 25 Intellect", stack = "Arcane Intellect",
          mats = { { 2447, 1, "Peacebloom" }, { 765, 1, "Silverleaf" } } },
        { skill = 140, item = 279964, name = "Greenhouse", does = "grows herbs from the seeds you plant in it",
          bp = 273106, drops = { { "Shadetooth", "Excavation Site: Wetlands", 6.78 } },
          mats = { { 4470, 2, "Simple Wood" }, { 8836, 1, "Arthas' Tears" }, { 8831, 1, "Purple Lotus" } } },
        { skill = 300, item = 279947, name = "Seed Hybridizer", does = "multiplies seeds or turns them into rarer ones; it can fail, and takes no Scarce Herb Seeds",
          bp = 273120, drops = { { "Tendris Warpwood", "Dire Maul", 6.86 } },
          mats = { { 13465, 4, "Mountain Silversage" }, { 8925, 1, "Crystal Vial" }, { 14047, 2, "Runecloth" } } },
    } },
    { line = 186, icon = "Trade_Mining", tiers = {
        { skill = 20, item = 279960, name = "Lodestone", buff = "up to 90 melee attack power", stack = "Blessing of Might",
          mats = { { 2835, 1, "Rough Stone" }, { 2840, 1, "Copper Bar" } } },
        { skill = 140, item = 279948, name = "Rock Garden", does = "a common ore node grows next to it over time",
          bp = 273097, drops = { { "Relic Guardian", "Excavation Site: Wetlands", 6.61 } },
          mats = { { 2838, 2, "Heavy Stone" }, { 2772, 1, "Iron Ore" }, { 2842, 1, "Silver Bar" } } },
        { skill = 300, item = 279952, name = "Molten Foundry", does = "the station Smelt Heavy Thorium needs",
          bp = 273122, drops = { { "Ambassador Flamelash", "Blackrock Depths", 3.46 } },
          mats = { { 12359, 5, "Thorium Bar" }, { 12365, 2, "Dense Stone" }, { 6037, 1, "Truesilver Bar" } } },
    } },
    { line = 393, icon = "INV_Misc_Pelt_Wolf_01", tiers = {
        { skill = 20, item = 279979, name = "Camp Chair", buff = "+2% critical strike chance", stack = "Moonkin Aura and Leader of the Pack",
          mats = { { 2318, 3, "Light Leather" }, { 4470, 2, "Simple Wood" } } },
        { skill = 140, item = 279969, name = "Field Guide", does = "a book: anyone who reads it learns Track Beasts",
          bp = 273098, drops = { { "Lady Anacondra", "Wailing Caverns", 6.24 } },
          mats = { { 2319, 3, "Medium Leather" }, { 5784, 2, "Slimy Murloc Scale" }, { 2321, 1, "Fine Thread" } } },
        { skill = 300, item = 279938, name = "Trapper's Workbench", does = "a workbench that holds 1 trap",
          bp = 273109, drops = { { "The Beast", "Blackrock Spire (upper)" }, { "Houndmaster Loksey", "Scarlet Monastery Library" } },
          mats = { { 4470, 2, "Simple Wood" }, { 4234, 4, "Heavy Leather" }, { 3575, 1, "Iron Bar" } } },
    } },
    { line = 185, icon = "INV_Misc_Food_15", fires = true, tiers = {
        { skill = 1, campfire = true },
        { skill = 140, item = 279957, name = "Cookie's Feast", does = "Stamina food for everyone at the camp (needs a cooking fire next to it)",
          bp = 273102, drops = { { "Cookie", "The Deadmines", 7.15 } },
          mats = { { 12037, 2, "Mystery Meat" }, { 12204, 1, "Heavy Kodo Meat" }, { 3713, 1, "Soothing Spices" } } },
        { skill = 300, item = 279982, name = "Iron Oven", does = "a station the most advanced Cooking recipes need",
          bp = 273115, drops = { { "Quartermaster Zigris", "Blackrock Spire (lower)", 4.32 } },
          mats = { { 10284, 10, "Simple Flour" }, { 159, 5, "Refreshing Spring Water" }, { 3713, 4, "Soothing Spices" } } },
    } },
    { line = 129, icon = "Spell_Holy_SealOfSacrifice", tiers = {
        { skill = 20, item = 279968, name = "First Aid Kit", buff = "up to 56 Stamina", stack = "Power Word: Fortitude",
          mats = { { 1251, 3, "Linen Bandage" }, { 159, 1, "Refreshing Spring Water" } } },
        { skill = 140, item = 279940, name = "Toxin Study", does = "holds healing potions and anti-venom",
          bp = 273105, drops = { { "Commander Springvale", "Shadowfang Keep", 7.66 } },
          mats = { { 6452, 1, "Anti-Venom" }, { 8544, 2, "Mageweave Bandage" }, { 4470, 2, "Simple Wood" } } },
        { skill = 300, item = 279951, name = "Plague Doctor's Laboratory", does = "holds healing potions and poultices",
          bp = 273118, drops = { { "Doctor Theolen Krastinov", "Scholomance", 3.72 } },
          mats = { { 4470, 2, "Simple Wood" }, { 6453, 2, "Strong Anti-Venom" }, { 14530, 5, "Heavy Runecloth Bandage" } } },
    } },
    { line = 356, icon = "Trade_Fishing", tiers = {
        { skill = 20, item = 279967, name = "Fish Bowl", buff = "+8% to all stats", stack = "Blessing of Kings",
          mats = { { 6291, 1, "Raw Brilliant Smallfish" }, { 3371, 1, "Empty Vial" } } },
        { skill = 140, item = 279965, name = "Fishing Rack", does = "uncommon fish for 1 hour, and fishing lures for everyone",
          bp = 273141, drops = { { "Gelihast", "Blackfathom Deeps", 7.18 } },
          mats = { { 4470, 2, "Simple Wood" }, { 8925, 1, "Crystal Vial" }, { 8365, 2, "Raw Mithril Head Trout" } } },
        { skill = 300, item = 279966, name = "Fishing Hut", does = "rare fish for 1 hour, and fishing lures",
          bp = 273119, drops = { { "Jammal'an the Prophet", "Sunken Temple", 3.18 } },
          mats = { { 4470, 5, "Simple Wood" }, { 14048, 2, "Bolt of Runecloth" }, { 273295, 1, "Seasonal Fish Steaks" } } },
    } },
}

-- Blueprint item names, for the links' fallback text before the game has the item cached.
function D.BlueprintName(t) return t.bpName or ("Blueprint: " .. t.name) end
