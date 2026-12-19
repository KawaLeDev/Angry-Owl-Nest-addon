----------------------------------------------------------------------
-- Angry Owl Nest - Profession guides (Encyclopedia > Professions), our own words.
--
-- Horde only (Kawa's guild is Horde, 2026-12-13): Alliance trainers and
-- Alliance-only zones are left out. Forever facts checked 2026-12-13
-- against two sources that agree:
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
    perks = "- Two main professions, plus all three secondary ones (Cooking, Fishing, First Aid).\n"
        .. "- Legacy perks: WORKING OVERTIME (+10% chance of a skill point) and DEDICATED STUDY (+1 skill a day on "
        .. "your lowest profession).\n"
        .. "- Three beginner gathering books give +2 skill each, up to 15.\n"
        .. "- Every profession has three camp objects; some blueprints drop from dungeon bosses.\n"
        .. "- Craftsman's Writs are one-time quests now (Expert needs level 20, Artisan level 35).\n"
        .. "- Pairs that work: Mining + Skinning or Mining + Herbalism while leveling; Herbalism + Alchemy, "
        .. "Mining + Blacksmithing, Mining + Engineering, Skinning + Leatherworking, Tailoring + Enchanting.\n"
        .. "- Unlearn: K, then the X next to the profession.",
    -- Horde trainers, by skill line (Kawa, 2026-12-13). Orgrimmar first, then
    -- Thunder Bluff and Undercity; map coordinates in brackets. Checked
    -- 13 Dec 2026: warcrafttavern.com "Profession Trainer Locations" (Forever)
    -- and wow-professions.com Forever trainer pages agree on names and places.
    trainers = {
        [171] = "- APPRENTICE and JOURNEYMAN (to 150): Whuut and Yelmak, Orgrimmar, The Drag (55, 33); "
            .. "Kray and Bena Winterhoof, Thunder Bluff, Middle Rise; Doctor Martin Felben and Doctor Marsh, "
            .. "Undercity, The Apothecarium.\n"
            .. "- EXPERT (to 225): DOCTOR HERBERT HALSEY, Undercity, The Apothecarium (48, 72).\n"
            .. "- ARTISAN (to 300): ROGVAR, Stonard, Swamp of Sorrows (48, 55); or MASTER MYCOLOGIST SHUROME, "
            .. "Emerald Sanctuary, Felwood (51, 82), open to both factions.",
        [164] = "- APPRENTICE: Ug'thok; JOURNEYMAN: Snarl. Both in Orgrimmar, Valley of Honor (80, 24).\n"
            .. "- Also Thrag and Karn Stonehoof (Thunder Bluff), Basil Frye and James Van Brunt (Undercity, "
            .. "War Quarter).\n"
            .. "- EXPERT (to 225): SARU STEELFURY, Orgrimmar, Valley of Honor, inside the Burning Anvil (82, 24).\n"
            .. "- ARTISAN (to 300): BRIKK KEENCRAFT, Booty Bay, Stranglethorn Vale (29, 76), both factions.\n"
            .. "- Armorsmith: Okothos Ironrager; Weaponsmith: Borgosh Corebender (both Orgrimmar, Valley of Honor).",
        [333] = "- APPRENTICE: Jhag; JOURNEYMAN: Godan. Both in Orgrimmar, The Drag (54, 38).\n"
            .. "- Also Mot and Teg Dawnstrider (Thunder Bluff), Malcomb Wynn and Lavinia Crowe (Undercity, "
            .. "The Apothecarium).\n"
            .. "- EXPERT (to 225): HGARTH, Sun Rock Retreat, Stonetalon Mountains (49, 57): the only Horde one.\n"
            .. "- ARTISAN (to 300): ANNORA, inside Uldaman (south of the Temple Hall), both factions.",
        [202] = "- APPRENTICE: Thund; JOURNEYMAN: Nogg. Both in Orgrimmar, Valley of Honor (75, 25).\n"
            .. "- Also Graham Van Talen and Franklin Lloyd (Undercity, Rogues' Quarter).\n"
            .. "- EXPERT (to 225): ROXXIK, Orgrimmar, Valley of Honor (76, 25).\n"
            .. "- ARTISAN (to 300): BUZZEK BRACKETSWING, Gadgetzan, Tanaris (52, 28).\n"
            .. "- NEW: KAYLAENA SPRINGWHISPER, Mount Hyjal (60, 61), teaches every rank, both factions.\n"
            .. "- Goblin Engineering: Nixx Sprocketspring, Gadgetzan.",
        [165] = "- APPRENTICE: Kamari; JOURNEYMAN: Karolek. Both in Orgrimmar, The Drag (63, 45).\n"
            .. "- Also Mak and Tarn (Thunder Bluff), Dan Golthas and Arthur Moore (Undercity, Rogues' Quarter).\n"
            .. "- EXPERT (to 225): UNA, Thunder Bluff, Middle Rise (42, 43).\n"
            .. "- ARTISAN (to 300): HAHRANA IRONHIDE, Camp Mojache, Feralas (74, 43).",
        [197] = "- APPRENTICE: Snang; JOURNEYMAN: Magar. Both in Orgrimmar, The Drag (63, 50).\n"
            .. "- Also Vhan and Tepa (Thunder Bluff), Victor Ward and Rhiannon Davis (Undercity, Magic Quarter).\n"
            .. "- EXPERT (to 225): JOSEF GREGORIAN, Undercity, Magic Quarter (71, 31).\n"
            .. "- ARTISAN (to 300): DARYL STACK, Tarren Mill, Hillsbrad Foothills, in the church east of the inn (64, 21).",
        [182] = "- Every trainer outside the starting areas teaches ALL RANKS.\n"
            .. "- JANDI, Orgrimmar, The Drag (56, 40); Komin Winterhoof, Thunder Bluff (50, 40); Martha Alliestar, "
            .. "Undercity, The Apothecarium (55, 50).\n"
            .. "- On the road: Faruza (Brill), Mishiki (Sen'jin Village), Aranae Venomblood (Tarren Mill), "
            .. "Angrun (Grom'gol), Ruw (Camp Mojache), Malvor (Moonglade).",
        [186] = "- Every trainer outside the starting areas teaches ALL RANKS.\n"
            .. "- MAKARU, Orgrimmar, Valley of Honor (73, 27); Brek Stonehoof, Thunder Bluff (35, 58); Brom Killian, "
            .. "Undercity, War Quarter (56, 36).\n"
            .. "- On the road: Krunn (Razor Hill), Johan Focht (The Sepulcher), Pikkle (Gadgetzan).",
        [393] = "- Every trainer outside the starting areas teaches ALL RANKS.\n"
            .. "- THUWD, Orgrimmar, The Drag (63, 45); Mooranta, Thunder Bluff (45, 43); Killian Hagey, Undercity, "
            .. "Rogues' Quarter (71, 60).\n"
            .. "- On the road: Dranh (Camp Taurajo), Malux (Shadowprey Village), Kulleg Stonehorn (Camp Mojache).",
        [185] = "- APPRENTICE and JOURNEYMAN (to 150): ZAMJA, Orgrimmar, The Drag (57, 54); Aska Mistrunner, Thunder "
            .. "Bluff (51, 52); Eunice Burch, Undercity, Trade Quarter (63, 45); Cook Torka, Razor Hill.\n"
            .. "- EXPERT (to 225): a book, from WULAN, Shadowprey Village, Desolace (26, 70).\n"
            .. "- ARTISAN (to 300): quest \"Clamlette Surprise\" from DIRGE QUIKCLEAVE, Gadgetzan, Tanaris (53, 28).",
        [129] = "- APPRENTICE and JOURNEYMAN (to 150): ARNOK, Orgrimmar, Valley of Spirits (34, 84); Pand Stonebinder, "
            .. "Thunder Bluff, Spirit Rise (29, 22); Mary Edras, Undercity, Rogues' Quarter (74, 56); Rawrk, Razor Hill.\n"
            .. "- EXPERT (to 225): a book, from BALAI LOK'WEIN, Brackenwall Village, Dustwallow Marsh (37, 31).\n"
            .. "- ARTISAN (to 300): quest \"Triage\" from DOCTOR GREGORY VICTOR, Hammerfall, Arathi Highlands (74, 37).",
        [356] = "- APPRENTICE and JOURNEYMAN (to 150): LUMAK, Orgrimmar, Valley of Honor (70, 29); Kah Mistrunner, "
            .. "Thunder Bluff (56, 48); Armand Cromwell, Undercity, Magic Quarter (81, 30); Lau'Tiki, Sen'jin Village.\n"
            .. "- EXPERT (to 225): a book, from OLD MAN HEMING, Booty Bay, Stranglethorn Vale (28, 77).\n"
            .. "- ARTISAN (to 300): quest \"Nat Pagle, Angler Extreme\", Nat Pagle, Dustwallow Marsh (59, 60).",
    },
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
            .. "Expert Campfire (skill 200) 10.\n"
            .. "- Since 17 Dec, 8 recipes are no longer Bind on Pickup and sell for 5 silver (tradeable): Soaring Pamplona, "
            .. "Bat Hachee, Savory Turtle Stew, Flank au Poivre, Bear Bruscitti, Swiftstrike Steak, Prehistoric Pulled "
            .. "Raptor, Clam Linguine.",
        [129] = "- First camp object: First Aid Kit.\n- Healing Potions are First Aid recipes now.\n"
            .. "- Bandages and healing potions heal 25% more since 1 Dec.",
        [356] = "- First camp object: Fish Bowl (+8% to all stats at level 60).",
        [182] = "- First camp object: Incense Candle.\n- Tauren: Cultivation can double an herb they stand next to.\n"
            .. "- Since 17 Dec: twice as many herbs per node (not rare or quest herbs), and high-level herbs have a 1-3% "
            .. "chance of a bonus Black Lotus.",
        [186] = "- First camp object: Lodestone.\n- Starter areas have fewer Poor Copper Veins.",
        [393] = "- First camp object: Camp Chair.\n- A creature can be skinned only once.",
    },
    -- Gathering and fishing: boxes { icon key, title, text } (Kawa, 2026-12-13). Checked 13 Dec 2026.
    gather = {
        [186] = {
            { "MINING SKILL BY VEIN", "Same numbers as Classic (classicwowforever.com read the 1.60.1 client; "
                .. "wowgoldfarms.com agrees):\n"
                .. "- Copper 1 (also the new Poor Copper Vein)\n"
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
                .. "- 1-65, COPPER: Durotar, Mulgore, Tirisfal Glades.\n"
                .. "- 65-125, TIN, SILVER: The Barrens, Hillsbrad Foothills, Ashenvale.\n"
                .. "- 125-175, IRON, GOLD: Arathi Highlands, Desolace; Thousand Needles (Horde).\n"
                .. "- 175-245, MITHRIL, TRUESILVER: The Hinterlands, Tanaris.\n"
                .. "- 245-275, SMALL THORIUM: Un'Goro Crater, Felwood, Blasted Lands.\n"
                .. "- 275-300, RICH THORIUM: Un'Goro Crater, Eastern Plaguelands, Winterspring, Burning Steppes; "
                .. "Heavy Thorium on Mount Hyjal at 300." },
            { "ROUTE HINTS", "Our own short hints from Classic knowledge: unverified on Forever, and Forever has "
                .. "fewer veins, so expect gaps.\n"
                .. "- Veins sit on hillsides, cliff bases and in caves, rarely on open flat ground: follow the zone "
                .. "edges and duck into every cave.\n"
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
                .. "- 1-70, PEACEBLOOM, SILVERLEAF, EARTHROOT: Durotar, Mulgore, Tirisfal Glades.\n"
                .. "- 70-115, MAGEROYAL, BRIARTHORN, BRUISEWEED: The Barrens, Silverpine Forest.\n"
                .. "- 115-170, WILD STEELBLOOM, KINGSBLOOD, LIFEROOT: Hillsbrad Foothills, Stonetalon Mountains.\n"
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
                .. "- Starter zones (Durotar, Mulgore, Tirisfal): from 1, all at 25.\n"
                .. "- Barrens, Silverpine, capitals: from 1, all at 75.\n"
                .. "- Ashenvale, Hillsbrad, Stonetalon: from ~55, all at 150.\n"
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
    sources = "Trainers: warcrafttavern.com and wow-professions.com (Forever pages, 13 Dec 2026). "
        .. "Facts: games.gg (12 Dec 2026), senseos.gg (28 Nov 2026), Blizzard hotfix notes; gathering: "
        .. "classicwowforever.com (client 1.60.1, 10 Nov - 3 Dec 2026), wowgoldfarms.com (11 Dec 2026), neverff.com; "
        .. "fishing: warcrafttavern.com, wowhandbook.com, warcraft.wiki.gg (21 Nov 2026). Checked 13 Dec 2026.",
}
