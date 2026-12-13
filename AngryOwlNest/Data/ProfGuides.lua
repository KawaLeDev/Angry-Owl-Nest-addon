----------------------------------------------------------------------
-- Angry Owl Nest - Profession guides (Crafting > Guides), our own words.
--
-- WoW Forever changed recipe colours (skill-up thresholds), so Classic
-- leveling routes (wow-professions.com and others) give wrong steps here.
-- The page therefore reads "what to craft now" from the game itself
-- (Modules/ProfGuides.lua); this file only holds the Forever facts, checked
-- 2026-12-13 against two sources that agree:
--   games.gg "WoW Forever Professions Guide" (updated 12 Dec 2026)
--   senseos.gg "WoW Forever Profession Leveling Guide" (updated 28 Nov 2026,
--   client 1.60.1.71139)
-- plus Blizzard's hotfix notes (10 Nov, 11 Nov, 1 Dec 2026). Facts only,
-- rewritten; no text copied.
----------------------------------------------------------------------
local _, ns = ...

ns.ProfGuideData = {
    ranks = "- APPRENTICE: skill 1 to 75, from level 1.\n"
        .. "- JOURNEYMAN: skill 50 to 150, level 10 to craft.\n"
        .. "- EXPERT: skill 125 to 225, level 20 to craft.\n"
        .. "- ARTISAN: skill 200 to 300, level 35 to craft (Herbalism, Mining, Skinning: level 25). Cooking, First "
        .. "Aid and Fishing get Artisan from a quest at skill 225 and level 35.\n"
        .. "Your skill STOPS at 75, 150 and 225 until you visit a trainer.",
    colors = "- ORANGE: always a skill point.\n"
        .. "- YELLOW: usually one.\n"
        .. "- GREEN: rarely.\n"
        .. "- GREY: never.\n"
        .. "Forever moved the colour thresholds (Linen Bag is yellow at 30 here, at 70 in Classic): Classic "
        .. "leveling guides point to the wrong recipes. Trust the colours in your profession window, and the list "
        .. "above, which reads them.",
    perks = "- Two main professions, plus all three secondary ones (Cooking, Fishing, First Aid).\n"
        .. "- Legacy perks: WORKING OVERTIME (+10% chance of a skill point) and DEDICATED STUDY (+1 skill a day on "
        .. "your lowest profession).\n"
        .. "- Three beginner gathering books give +2 skill each, up to 15.\n"
        .. "- Every profession has three camp objects; some blueprints drop from dungeon bosses.\n"
        .. "- Craftsman's Writs are one-time quests now (Expert needs level 20, Artisan level 35).\n"
        .. "- Pairs that work: Mining + Skinning or Mining + Herbalism while leveling; Herbalism + Alchemy, "
        .. "Mining + Blacksmithing, Mining + Engineering, Skinning + Leatherworking, Tailoring + Enchanting.\n"
        .. "- Unlearn: K, then the X next to the profession.",
    -- Forever changes, by skill line id.
    lines = {
        [171] = "- Healing Potions moved to First Aid.\n- First camp object: Mana Well.\n"
            .. "- December hotfix: flasks and elixirs need fewer herbs; stat elixirs last 1 hour.",
        [164] = "- Coarse Grinding Stone gives skill points up to 90 (was 75; 10 Nov hotfix).\n"
            .. "- Armor and weapon specializations come from quests.\n"
            .. "- Camp objects: Sharpening Wheel first, then an Anvil.",
        [333] = "- First camp object: Enchanted Lute.\n"
            .. "- Disenchanting crafted raid items no longer gives a Malleable Essence of Nature.",
        [202] = "- First camp object: Reagent Bot.\n- Gnome engineers' gadgets backfire less often.",
        [165] = "- First camp object: Camp Tent.\n- The Tanning Rack needs skill 125.",
        [197] = "- First camp object: Faction Banner.\n"
            .. "- Five bags take one more bolt of cloth and hold more (11 Nov hotfix).",
        [185] = "- Campfires hold camp objects: Basic Campfire (skill 1) 3, Journeyman Campfire (skill 90) 5, "
            .. "Expert Campfire (skill 200) 10.",
        [129] = "- First camp object: First Aid Kit.\n- Healing Potions are First Aid recipes now.\n"
            .. "- Bandages and healing potions heal 25% more since 1 Dec.",
        [356] = "- First camp object: Fish Bowl (+8% to all stats at level 60).",
        [182] = "- First camp object: Incense Candle.\n- Tauren: Cultivation can double an herb they stand next to.",
        [186] = "- First camp object: Lodestone.\n- Starter areas have fewer Poor Copper Veins.",
        [393] = "- First camp object: Camp Chair.\n- A creature can be skinned only once.",
    },
    -- Gathering and fishing: boxes { icon key, title, text } (Kawa, 2026-12-13). Checked 13 Dec 2026.
    gather = {
        [186] = {
            { "MINING SKILL BY VEIN", "Same numbers as Classic (classicwowforever.com read the 1.60.1 client; "
                .. "wowgoldfarms.com agrees):\n"
                .. "- Copper 1 (also the new Poor Copper Vein, and Chunks of Amber on Teldrassil)\n"
                .. "- Tin 65, Incendicite 65 (Wetlands)\n"
                .. "- Silver 75, Lesser Bloodstone 75 (Arathi)\n"
                .. "- Iron 125, Indurium 150 (Uldaman), Gold 155\n"
                .. "- Mithril 175\n"
                .. "- Truesilver 230, Dark Iron 230\n"
                .. "- Small Thorium 245, Rich Thorium 275\n"
                .. "- Obsidian Chunks 305 (Silithus, Ahn'Qiraj): needs a bonus, e.g. Enchant Gloves - Advanced Mining." },
            { "NEW IN FOREVER", "- Scarce minerals: PYRITE, BAUXITE, PITCHBLENDE (where they spawn is not confirmed).\n"
                .. "- HEAVY THORIUM VEIN (300), on Mount Hyjal; Heavy Thorium Bar at 300, at a Molten Foundry.\n"
                .. "- Smelting also gives Mining skill until the smelt turns grey.\n"
                .. "- Camp objects: Lodestone (20), Rock Garden (140), Molten Foundry (300).\n"
                .. "- The Rockslicer opens Copper, Tin, Silver and Iron veins without Mining skill." },
            { "RARE FINDS", "Classic rates, unverified on Forever (no source has Forever's numbers yet):\n"
                .. "- Most gems drop about 1% per vein: Malachite, Tigerseye, Shadowgem on Copper; Moss Agate, "
                .. "Lesser Moonstone on Tin; Jade, Citrine on Iron; Aquamarine on Mithril; Star Ruby, Blue Sapphire, "
                .. "Large Opal, Huge Emerald, Azerothian Diamond on Thorium.\n"
                .. "- ARCANE CRYSTAL: only from Rich Thorium (about 3%), not from Small Thorium.\n"
                .. "- Stones: Rough (Copper), Coarse (Tin), Heavy (Iron), Solid (Mithril), Dense (Thorium)." },
            { "COLOURS", "A vein turns green 65 points after its skill and grey after 100 (classicwowforever.com, "
                .. "Forever build)." },
            { "WHERE TO FARM", "Zones by skill. Classic spawn areas, not yet walked in Forever by any guide: "
                .. "unverified on Forever.\n"
                .. "- 1-65, COPPER: Elwynn Forest, Dun Morogh, Darkshore (Alliance); Durotar, Mulgore, Tirisfal "
                .. "Glades (Horde).\n"
                .. "- 65-125, TIN, SILVER: Redridge Mountains (Alliance); The Barrens, Hillsbrad Foothills (Horde); "
                .. "Ashenvale.\n"
                .. "- 125-175, IRON, GOLD: Arathi Highlands, Desolace; Thousand Needles (Horde).\n"
                .. "- 175-245, MITHRIL, TRUESILVER: The Hinterlands, Tanaris.\n"
                .. "- 245-275, SMALL THORIUM: Un'Goro Crater, Felwood, Blasted Lands.\n"
                .. "- 275-300, RICH THORIUM: Un'Goro Crater, Eastern Plaguelands, Winterspring, Burning Steppes; "
                .. "Heavy Thorium on Mount Hyjal at 300." },
            { "ROUTE HINTS", "Our own short hints from Classic knowledge: unverified on Forever, and Forever has "
                .. "fewer veins, so expect gaps.\n"
                .. "- Veins sit on hillsides, cliff bases and in caves, rarely on open flat ground: follow the zone "
                .. "edges and duck into every cave.\n"
                .. "- ELWYNN: loop the hills at the zone edge; Fargodeep and Jasperlode mines are full of Copper.\n"
                .. "- DUROTAR: follow the cliffs and rocky ridges around the zone, coast side included.\n"
                .. "- ARATHI, DESOLACE, HINTERLANDS: one big loop along the outer edge, back through the middle.\n"
                .. "- TANARIS: circle along the mountains at the desert's edges; skip the open dunes.\n"
                .. "- UN'GORO: run round the crater along its cliff wall; the middle is mostly empty of ore.\n"
                .. "- Make a loop you can repeat: veins respawn while you go round." },
        },
        [182] = {
            { "HERBALISM SKILL BY HERB", "Same numbers as Classic (classicwowforever.com read the 1.60.1 client):\n"
                .. "- Peacebloom, Silverleaf 1; Earthroot 15; Mageroyal 50; Briarthorn 70; Stranglekelp 85\n"
                .. "- Bruiseweed 100; Wild Steelbloom 115; Grave Moss 120; Kingsblood 125; Liferoot 150\n"
                .. "- Fadeleaf 160; Goldthorn 170; Khadgar's Whisker 185; Wintersbite 195\n"
                .. "- Firebloom 205; Purple Lotus 210; Arthas' Tears 220; Sungrass 230; Blindweed 235\n"
                .. "- Ghost Mushroom 245; Gromsblood 250; Golden Sansam 260; Dreamfoil 270\n"
                .. "- Mountain Silversage 280; Plaguebloom 285; Icecap 290; Black Lotus 300" },
            { "NEW IN FOREVER", "- New herbs: MAREFOIL, DEMONSAGE (300), DEATH LOTUS (where they grow is not "
                .. "confirmed).\n"
                .. "- Herbs can drop SEEDS (four tiers) and Scarce materials: FRILLED LICHEN (mostly Earthroot, "
                .. "Mageroyal, Briarthorn), ROSECAP, STRANGLEVINE.\n"
                .. "- Enchant Gloves - Lotus Claw (Enchanting 295): small chance of Death Lotus from herbs picked in Hyjal.\n"
                .. "- Gardening: Incense Candle (20), Greenhouse (140), Seed Hybridizer (300).\n"
                .. "- Bigger herb bags (Cenarion Herb Bag 26, Satchel of Cenarius 32)." },
            { "COLOURS", "Classic rule, unverified on Forever: an herb turns green about 50 points after its "
                .. "skill and grey after 100." },
            { "WHERE TO FARM", "Zones by skill. Classic spawn areas, not yet walked in Forever by any guide: "
                .. "unverified on Forever.\n"
                .. "- 1-70, PEACEBLOOM, SILVERLEAF, EARTHROOT: Elwynn Forest, Dun Morogh, Teldrassil (Alliance); "
                .. "Durotar, Mulgore, Tirisfal Glades (Horde).\n"
                .. "- 70-115, MAGEROYAL, BRIARTHORN, BRUISEWEED: Loch Modan, Darkshore (Alliance); The Barrens, "
                .. "Silverpine Forest (Horde).\n"
                .. "- 115-170, WILD STEELBLOOM, KINGSBLOOD, LIFEROOT: Wetlands (Alliance); Hillsbrad Foothills, "
                .. "Stonetalon Mountains (Horde).\n"
                .. "- 170-205, GOLDTHORN, KHADGAR'S WHISKER: Arathi Highlands, Stranglethorn Vale.\n"
                .. "- 205-230, FIREBLOOM, PURPLE LOTUS: Tanaris, Searing Gorge.\n"
                .. "- 230-270, SUNGRASS, GHOST MUSHROOM, GOLDEN SANSAM: The Hinterlands.\n"
                .. "- 270-300, DREAMFOIL, MOUNTAIN SILVERSAGE, PLAGUEBLOOM: Felwood." },
            { "ROUTE HINTS", "Our own short hints from Classic knowledge: unverified on Forever.\n"
                .. "- Low herbs (Peacebloom, Silverleaf, Earthroot) grow along roads and open fields: follow the "
                .. "roads in a loop.\n"
                .. "- KINGSBLOOD, LIFEROOT, STRANGLEKELP: near water: follow rivers, lake shores and coasts.\n"
                .. "- GOLDTHORN, MOUNTAIN SILVERSAGE: on hillsides and mountain slopes.\n"
                .. "- PURPLE LOTUS: near ruins (troll ruins in The Hinterlands).\n"
                .. "- GHOST MUSHROOM: in caves (The Hinterlands' troll caves).\n"
                .. "- FELWOOD: run up and down the road, south to north and back; Plaguebloom grows in the corrupted "
                .. "parts.\n"
                .. "- Make a loop you can repeat: herbs respawn while you go round." },
        },
        [393] = {
            { "SKINNING SKILL BY CREATURE LEVEL", "Classic formula, used by Forever guides (neverff.com); not "
                .. "confirmed by Blizzard for Forever:\n"
                .. "- Creature level 1 to 10: skill 1.\n"
                .. "- Level 11 to 20: (level - 10) x 10. Example: level 15 needs 50.\n"
                .. "- Level 21 and up: level x 5. Example: level 40 needs 200, level 60 needs 300, level 63 boss needs 315.\n"
                .. "Your highest creature = your skill / 5 (once past 100)." },
            { "NEW IN FOREVER", "- A creature can be skinned ONCE only.\n"
                .. "- First camp object: Camp Chair." },
            { "RARE FINDS", "Classic, unverified on Forever: scales and hides come from the matching beasts "
                .. "(e.g. Black Dragonscale from black dragonkin, Devilsaur Leather from Devilsaurs in Un'Goro)." },
        },
        [356] = {
            { "FISHING SKILL BY ZONE", "Below the second number some casts come back empty (\"got away\"); "
                .. "from it on, every cast catches (warcrafttavern.com and wowhandbook.com agree, Forever pages):\n"
                .. "- Starter zones (Elwynn, Durotar, Dun Morogh, Mulgore, Teldrassil, Tirisfal): from 1, all at 25.\n"
                .. "- Barrens, Westfall, Darkshore, Loch Modan, Silverpine, capitals: from 1, all at 75.\n"
                .. "- Ashenvale, Duskwood, Wetlands, Redridge, Hillsbrad, Stonetalon: from ~55, all at 150.\n"
                .. "- Stranglethorn, Desolace, Dustwallow, Arathi, Alterac, Swamp of Sorrows, Thousand Needles: "
                .. "from ~130, all at 225.\n"
                .. "- Tanaris, Feralas, Azshara, Un'Goro, Felwood, Hinterlands, Western Plaguelands, Moonglade: "
                .. "from ~205, all at 300.\n"
                .. "- Winterspring, Eastern Plaguelands, Silithus, Burning Steppes: from ~330, all at 425: you need "
                .. "pole + lure + food on top of 300." },
            { "HOW IT WORKS", "- Only fish you catch give skill; higher skill needs more catches per point.\n"
                .. "- Poles, lures and food add skill for a while: lures +25 to +100 (Aquadynamic Fish Attractor "
                .. "+100, needs 100), Arcanite Fishing Pole +35, new Ravaged Fishing Pole +15 (drop, Lord Angler, "
                .. "Dustwallow Marsh). Some foods give +3 to +18.\n"
                .. "- Expert needs the book from Old Man Heming (Stranglethorn), Artisan the Nat Pagle quest (level 35).\n"
                .. "- Legacy perk LUREMASTER: 25% or 50% chance of an extra fish with a lure on.\n"
                .. "- Camp objects: Fish Bowl (20), Fishing Rack (140), Fishing Hut (300).\n"
                .. "- The exact getaway chance between the two numbers is not published for Forever." },
            { "RARE FINDS", "Catch tables follow Classic's (wowhandbook.com, matched by Forever tests so far): "
                .. "e.g. 32 Pound Catfish 0.01%, The 1 Ring 0.05% in city waters, Steelscale Crushfish at Zoram "
                .. "Strand. Some fish come only from pools: recast if the bobber misses." },
        },
    },
    sources = "games.gg (12 Dec 2026), senseos.gg (28 Nov 2026), Blizzard hotfix notes; gathering: "
        .. "classicwowforever.com (client 1.60.1, 10 Nov - 3 Dec 2026), wowgoldfarms.com (11 Dec 2026), neverff.com; "
        .. "fishing: warcrafttavern.com, wowhandbook.com, warcraft.wiki.gg (21 Nov 2026). Checked 13 Dec 2026.",
}
