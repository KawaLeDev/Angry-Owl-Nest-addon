-- Tier 0.5 (Dungeon Set 2) on WoW Forever (Encyclopedia > Tier 0.5 sets, Kawa 2026-12-24).
-- Quest ids, class versions of each quest, items and places: AllTheThings' WoW Forever database (MIT
-- License, Copyright (c) 2026 AllTheThings WoW Addon, https://github.com/ATTWoWAddon/AllTheThings).
-- Where Tier 0 drops: Data/Loot.lua (AtlasLoot Classic Forever). Set bonuses: Wowhead Forever item sets.
-- Steps cross-checked 2026-12-24 with conquestcapped.com, kami-labs.fr, hardcorehelper.com and zockify.com
-- (facts only, own words). Research: knowledge/data/quests/tier-05-questline.md.
--
-- Slot order everywhere: bracers, belt, gloves, boots, legs, shoulders, helm, chest.
-- Text tokens: {q:}{i:} links (W.LinkText); <name> = filled in for the player's faction and class
-- (UI/Pages/Tier05.lua).
local _, ns = ...

ns.Tier05Data = {
    slots = { "Bracers", "Belt", "Gloves", "Boots", "Legs", "Shoulders", "Helm", "Chest" },

    factions = {
        Horde = { npc = "Mokvar", city = "Orgrimmar", sample = "{i:22381:Silithus Venom Sample}",
            beasts = "scorpions and spiders in Silithus", brazier = "at the Bulwark (Tirisfal Glades)",
            q_device = "{q:8923:A Supernatural Device}", q_return = "{q:8978:Return to Mokvar}",
            q_search = "{q:8930:In Search of Anthion}", q_bodley = "{q:9032:Bodley's Unfortunate Fate}",
            q_back = "{q:8998:Back to the Beginning}" },
        Alliance = { npc = "Deliana", city = "Ironforge", sample = "{i:21928:Winterspring Blood Sample}",
            beasts = "bears and frostsabers in Winterspring", brazier = "at Chillwind Camp (Western Plaguelands)",
            q_device = "{q:8922:A Supernatural Device}", q_return = "{q:8977:Return to Deliana}",
            q_search = "{q:8929:In Search of Anthion}", q_bodley = "{q:8960:Bodley's Unfortunate Fate}",
            q_back = "{q:8997:Back to the Beginning}" },
    },

    -- What Bodley asks for: two of these four, always the same two for a class.
    relics = {
        starbreeze = "{i:22227:Starbreeze Village Relic}: Frostmaul giants, Frostwhisper Gorge, Winterspring (61, 68)",
        remains = "{i:22226:Druidical Remains}: silithid of Hive'Regal, Silithus (56, 72)",
        sword = "{i:22228:Brilliant Sword of Zealotry}: Scarlet Praetorians, Tyr's Hand, Eastern Plaguelands (86, 83)",
        ashes = "{i:22229:Soul Ashes of the Banished}: undead of Purgation Isle, Hillsbrad Foothills (16, 81)",
    },
    -- The spirits to summon with Bodley's brazier.
    bosses = {
        isalien = { "Isalien", "Dire Maul East, Alzzin the Wildshaper's room" },
        mor = { "Mor Grayhoof", "Lower Blackrock Spire, War Master Voone's room" },
        jarien = { "Jarien and Sothos", "Stratholme (Scarlet side), Balnazzar's room" },
        kormok = { "Kormok", "Scholomance, Ras Frostwhisper's room" },
    },

    -- Everything to craft or buy. { id, count, name, stage }
    mats = {
        { 16006, 1, "Delicate Arcanite Converter", 2 }, { 16203, 4, "Greater Eternal Essence", 2 }, { 13423, 10, "Stonescale Oil", 2 },
        { 11371, 3, "Dark Iron Bar", 3 }, { 12810, 20, "Enchanted Leather", 3 }, { 14342, 3, "Mooncloth", 3 },
        { 15407, 4, "Cured Rugged Hide", 3 }, { 20520, 4, "Dark Rune", 3 }, { 14344, 8, "Large Brilliant Shard", 3 },
        { 13512, 1, "Flask of Supreme Power", 4 },
    },
    fees = { { 1, "20 gold", "<npc>, first quest" }, { 2, "40 gold", "Mux Manascrambler" },
        { 2, "40 gold", "Vi'el: {i:21939:Fel Elemental Rod} (some players paid 50)" },
        { 4, "120 to 135 gold", "{i:22014:Hallowed Brazier}, Argent Dawn Honored (120 <brazier>, 135 at Light's Hope Chapel)" } },
    total = "about 220 to 235 gold in fees, plus the materials",

    -- The four hand-ins. slots = the Tier 0 pieces given (and the Tier 0.5 ones received).
    stages = {
        { title = "BRACERS", who = "Alone. 20 gold.", slots = { 1 }, steps = {
            "<npc>, <city>: <q1>. Level 58.",
            "Kill <beasts> for 15 x <sample> (they drop only with the quest).",
            "Give <npc> the samples, 20 gold and <t1>.",
        } },
        { title = "BELT AND GLOVES", who = "Alone. 80 gold.", slots = { 2, 3 }, steps = {
            "<q_device>: go to Mux Manascrambler, Gadgetzan (Tanaris 52, 27).",
            "{q:8921:The Ectoplasmic Distiller}: 1 x {i:16006:Delicate Arcanite Converter}, 4 x {i:16203:Greater Eternal Essence}, "
                .. "10 x {i:13423:Stonescale Oil}, 40 gold and 25 x {i:22338:Volcanic Ash} (piles on the ground, Burning Steppes).",
            "{q:8924:Hunting for Ectoplasm}: place the {i:21946:Ectoplasmic Distiller} and kill ghosts close to it (20 yards). "
                .. "12 x {i:21937:Scorched Ectoplasm} (Tortured Druids and Sentinels, Silithus), 12 x {i:21936:Frozen Ectoplasm} "
                .. "(Suffering and Anguished Highborne, Winterspring), 12 x {i:21935:Stable Ectoplasm} (Hate Shriekers and other ghosts, Eastern "
                .. "Plaguelands). Each use burns 1 {i:9061:Goblin Rocket Fuel} for 5 minutes; Mux gives you 8.",
            "{q:8925:A Portable Power Source}: kill Magma Lord Bokk, Burning Steppes (36, 56), for the {i:21938:Magma Core}.",
            "{q:8928:A Shifty Merchant}: buy the {i:21939:Fel Elemental Rod} (40 gold) from Vi'el, cave of Darkwhisper Gorge, Winterspring (59, 78). "
                .. "Elites around.",
            "<q_return>: Mux gives the {i:22115:Extra-Dimensional Ghost Revealer}. Keep it to the end.",
            "<npc>: <q2>. Give <t2> and <t3>.",
        } },
        { title = "BOOTS, LEGS AND SHOULDERS", who = "Group of 5: Stratholme, Dire Maul, Blackrock Depths. No fee.", slots = { 4, 5, 6 }, steps = {
            "<q_search>: use the Ghost Revealer at the main gate of Stratholme, Eastern Plaguelands (26, 11). Anthion Harmon appears.",
            "{q:8945:Dead Man's Plea}: Stratholme, undead side. Kill Baron Rivendare within 45 minutes and free Ysida. "
                .. "The timer starts when the second service gate opens.",
            "{q:8946:Proof of Life}: bring {i:22139:Ysida's Locket} to Anthion.",
            "{q:8947:Anthion's Strange Request}: 3 x {i:11371:Dark Iron Bar}, 20 x {i:12810:Enchanted Leather}, 3 x {i:14342:Mooncloth}, "
                .. "4 x {i:15407:Cured Rugged Hide}.",
            "{q:8948:Anthion's Old Friend}: Falrin Treeshaper, library of Dire Maul North. One player needs the {i:18249:Crescent Key} "
                .. "(Pusillin, Dire Maul East).",
            "{q:8949:Falrin's Vendetta}: 25 x {i:21982:Ogre Warbeads} from the ogres of Dire Maul North or Blackrock Spire.",
            "{q:8950:The Instigator's Enchantment}: {i:22224:Jeering Spectre's Essence} (Eldreth ghosts, Dire Maul West), "
                .. "4 x {i:20520:Dark Rune}, 8 x {i:14344:Large Brilliant Shard}.",
            "{q:9015:The Challenge}: Blackrock Depths, Ring of Law. Plant the {i:21986:Banner of Provocation} in the middle while High Justice "
                .. "Grimstone is still talking. Too late = the normal arena starts, reset the dungeon. Kill Theldren and his team, loot the "
                .. "{i:22047:Top Piece of Lord Valthalak's Amulet}.",
            "<q3> (<q3giver>). Give <npc> your <t4>, <t5> and <t6>.",
        } },
        { title = "HELM AND CHEST", who = "Group of 5, up to 10 for the last boss. Argent Dawn Honored, 120 to 135 gold.", slots = { 7, 8 }, steps = {
            "<q_bodley>: use the Ghost Revealer in front of the entrance of Blackrock Spire. Bodley appears.",
            "{q:8961:Three Kings of Flame}: {i:21987:Incendicite of Incendius} (Lord Incendius, Blackrock Depths), {i:21988:Ember of Emberseer} "
                .. "(Pyroguard Emberseer, Upper Blackrock Spire), {i:279415:Ash of Asharell} (Executor Asharell, level 62 elite, group of 5: click the "
                .. "Forgotten Brazier in the cave, Burning Steppes 73, 69) and the {i:22014:Hallowed Brazier}. Kills made before the quest do not count.",
            "*<c1>: <relic1>.",
            "*<l>: light Bodley's brazier in <place1>. Clear the room first. Kill <boss1>, loot the {i:21984:Left Piece of Lord Valthalak's Amulet}.",
            "{q:8970:I See Alcaz Island In Your Future...}: 20 x {i:22094:Bloodkelp}, baskets and naga elites of Alcaz Island, Dustwallow Marsh "
                .. "(2 or 3 players).",
            "*<c2>: <relic2>.",
            "*<r>: same thing in <place2>. Kill <boss2>, loot the {i:22046:Right Piece of Lord Valthalak's Amulet}. "
                .. "Combine the 3 pieces into {i:22048:Lord Valthalak's Amulet}.",
            "{q:8994:Final Preparations}: 40 x {i:22138:Blackrock Bracer} (orcs of Blackrock Spire) and 1 x {i:13512:Flask of Supreme Power}.",
            "{q:8995:Mea Culpa, Lord Valthalak}: Upper Blackrock Spire. Kill The Beast, light the brazier in its room, kill Lord Valthalak. "
                .. "Use the amulet on his body before you leave, or you must summon him again. Then talk to his spirit.",
            "{q:8996:Return to Bodley}: you get the {i:22057:Brazier of Invocation}, which summons these bosses again. "
                .. "Then <q_back>: go to <npc>, <city>.",
            "<q4>. Give <t7> and <t8>. Done, with 1 Legacy point.",
        } },
    },

    tips = {
        "You can start with only your Tier 0 bracers and get the other pieces on the way.",
        "Tier 0 bracers, belt and gloves can be bought or traded. The five other pieces are soulbound: you must win them.",
        "Baron Rivendare drops your legs: the 45 minute run already takes you to him. General Drakkisath (chest) and Pyroguard Emberseer are in the same dungeon.",
        "{i:14342:Mooncloth} has a long craft cooldown: order the 3 early.",
        "Reach Honored with the Argent Dawn before the fourth part: Stratholme and Scholomance give it on the way.",
        "Different from Classic: Executor Asharell replaces the Duke of Cynders (no Silithus summoning), some classes choose a version for their "
            .. "role, and the bonuses come at 2, 3, 4, 5 and 6 pieces.",
    },

    classes = {
    DRUID = { old = "Wildheart Raiment", new = "Feralheart Raiment", set = 1667,
        quests = { Horde = { 84155, 84171, 84187, 84203 }, Alliance = { 84147, 84163, 84179, 84195 } },
        first = { relic = "starbreeze", rq = 8963, boss = "isalien", bq = 8967 }, second = { relic = "remains", rq = 8986, boss = "mor", bq = 8989 },
        pieces = {
            { 16714, "Wildheart Bracers", "trash in Scholomance or Stratholme" },
            { 16716, "Wildheart Belt", "The Ravenian, Scholomance; trash in Blackrock Spire or Scholomance" },
            { 16717, "Wildheart Gloves", "The Unforgiven, Stratholme; trash in Upper Blackrock Spire" },
            { 16715, "Wildheart Boots", "Mother Smolderweb, Lower Blackrock Spire" },
            { 16719, "Wildheart Kilt", "Baron Rivendare, Stratholme" },
            { 16718, "Wildheart Spaulders", "Gizrul the Slavener, Lower Blackrock Spire" },
            { 16720, "Wildheart Cowl", "Darkmaster Gandling, Scholomance" },
            { 16706, "Wildheart Vest", "General Drakkisath, Upper Blackrock Spire" },
        },
        versions = {
            { "Feline", "Feral damage", {
                { 226788, "Feralheart Bands" }, { 226789, "Feralheart Girdle" }, { 226793, "Feralheart Fists" }, { 226794, "Feralheart Walkers" },
                { 226791, "Feralheart Trousers" }, { 226790, "Feralheart Epaulets" }, { 226792, "Feralheart Cap" }, { 226795, "Feralheart Tunic" },
            } },
            { "Guardian's", "Feral tank", {
                { 226796, "Feralheart Wristguards" }, { 226797, "Feralheart Waistguard" }, { 226802, "Feralheart Grips" }, { 226803, "Feralheart Treads" },
                { 226799, "Feralheart Legguards" }, { 226798, "Feralheart Pauldrons" }, { 226801, "Feralheart Faceguard" }, { 226804, "Feralheart Armor" },
            } },
            { "Astral", "Balance", {
                { 226775, "Feralheart Wraps" }, { 226772, "Feralheart Sash" }, { 226777, "Feralheart Hands" }, { 226774, "Feralheart Galoshes" },
                { 226779, "Feralheart Kilt" }, { 226778, "Feralheart Spaulders" }, { 226773, "Feralheart Cowl" }, { 226776, "Feralheart Vest" },
            } },
            { "Mender's", "Restoration", {
                { 226782, "Feralheart Bindings" }, { 226780, "Feralheart Cord" }, { 226784, "Feralheart Gauntlets" }, { 226781, "Feralheart Sandals" },
                { 226787, "Feralheart Pants" }, { 226785, "Feralheart Mantle" }, { 226786, "Feralheart Headdress" }, { 226783, "Feralheart Embrace" },
            } },
        },
        bonus = {
            "+8 to all resistances",
            "8 mana every 5 seconds",
            "chance for 200 mana (spells), 20 energy (melee hits) or 10 rage (when hit)",
            "when hit: 5% chance to move 10% faster for 8 seconds",
            "+23 spell damage and healing, +40 attack power",
        } },
    HUNTER = { old = "Beaststalker Armor", new = "Beastmaster Armor", set = 1669,
        quests = { Horde = { 84156, 84172, 84188, 84204 }, Alliance = { 84148, 84164, 84180, 84196 } },
        first = { relic = "sword", rq = 8964, boss = "jarien", bq = 8968 }, second = { relic = "ashes", rq = 8988, boss = "kormok", bq = 8992 },
        pieces = {
            { 16681, "Beaststalker's Bindings", "trash in Stratholme or Upper Blackrock Spire" },
            { 16680, "Beaststalker's Belt", "trash in Blackrock Spire" },
            { 16676, "Beaststalker's Gloves", "War Master Voone, Lower Blackrock Spire" },
            { 16675, "Beaststalker's Boots", "Nerub'enkan, Stratholme" },
            { 16678, "Beaststalker's Pants", "Baron Rivendare, Stratholme" },
            { 16679, "Beaststalker's Mantle", "Overlord Wyrmthalak, Lower Blackrock Spire" },
            { 16677, "Beaststalker's Cap", "Darkmaster Gandling, Scholomance" },
            { 16674, "Beaststalker's Tunic", "General Drakkisath, Upper Blackrock Spire" },
        },
        versions = {
            { "Pursuer's", "all specs", {
                { 226885, "Beastmaster's Bindings" }, { 226888, "Beastmaster's Belt" }, { 226883, "Beastmaster's Gauntlets" }, { 226881, "Beastmaster's Treads" },
                { 226882, "Beastmaster's Pants" }, { 226884, "Beastmaster's Mantle" }, { 226887, "Beastmaster's Cap" }, { 226886, "Beastmaster's Tunic" },
            } },
        },
        bonus = {
            "+8 to all resistances",
            "8 mana every 5 seconds",
            "auto attacks and shots: 5% chance for 200 mana",
            "when hit: 8% chance to break a root",
            "+40 attack power",
        } },
    MAGE = { old = "Magister's Regalia", new = "Sorcerer's Regalia", set = 1671,
        quests = { Horde = { 84157, 84173, 84189, 84205 }, Alliance = { 84149, 84165, 84181, 84197 } },
        first = { relic = "remains", rq = 8962, boss = "mor", bq = 8966 }, second = { relic = "sword", rq = 8987, boss = "jarien", bq = 8991 },
        pieces = {
            { 16683, "Magister's Bindings", "trash in Blackrock Spire" },
            { 16685, "Magister's Belt", "trash in Blackrock Spire, Scholomance or Stratholme" },
            { 16684, "Magister's Gloves", "Doctor Theolen Krastinov, Scholomance" },
            { 16682, "Magister's Boots", "Hearthsinger Forresten, Stratholme" },
            { 16687, "Magister's Leggings", "Baron Rivendare, Stratholme" },
            { 16689, "Magister's Mantle", "Ras Frostwhisper, Scholomance" },
            { 16686, "Magister's Crown", "Darkmaster Gandling, Scholomance" },
            { 16688, "Magister's Robes", "General Drakkisath, Upper Blackrock Spire" },
        },
        versions = {
            { "", "all specs", {
                { 226929, "Sorcerer's Bindings" }, { 226934, "Sorcerer's Belt" }, { 226930, "Sorcerer's Gauntlets" }, { 226931, "Sorcerer's Sandals" },
                { 226933, "Sorcerer's Leggings" }, { 226936, "Sorcerer's Mantle" }, { 226935, "Sorcerer's Crown" }, { 226932, "Sorcerer's Robes" },
            } },
        },
        bonus = {
            "+8 to all resistances",
            "8 mana every 5 seconds",
            "spells: 5% chance for 200 mana",
            "when hit: 2% chance to freeze the attacker for 3 seconds",
            "+23 spell damage and healing",
        } },
    PALADIN = { old = "Lightforge Armor", new = "Soulforge Armor", set = 1673,
        quests = { Horde = { 97411, 97412, 97413, 97414 }, Alliance = { 84150, 84166, 84182, 84198 } },
        first = { relic = "ashes", rq = 8965, boss = "kormok", bq = 8969 }, second = { relic = "remains", rq = 8986, boss = "mor", bq = 8989 },
        pieces = {
            { 16722, "Lightforge Bracers", "Lord Alexei Barov, Scholomance; trash in Scholomance" },
            { 16723, "Lightforge Belt", "trash in Stratholme" },
            { 16724, "Lightforge Gauntlets", "Timmy the Cruel, Stratholme" },
            { 16725, "Lightforge Boots", "Balnazzar, Stratholme" },
            { 16728, "Lightforge Legplates", "Baron Rivendare, Stratholme" },
            { 16729, "Lightforge Spaulders", "The Beast, Upper Blackrock Spire" },
            { 16727, "Lightforge Helm", "Darkmaster Gandling, Scholomance" },
            { 16726, "Lightforge Breastplate", "General Drakkisath, Upper Blackrock Spire" },
        },
        versions = {
            { "Divine Will", "Protection", {
                { 226985, "Soulforge Wristguards" }, { 226986, "Soulforge Waistguard" }, { 226990, "Soulforge Handguards" }, { 226991, "Soulforge Sabatons" },
                { 226988, "Soulforge Legguards" }, { 226987, "Soulforge Pauldrons" }, { 226989, "Soulforge Faceguard" }, { 226992, "Soulforge Chestguards" },
            } },
            { "Merciful", "Holy", {
                { 226977, "Soulforge Bindings" }, { 226978, "Soulforge Cord" }, { 226982, "Soulforge Fists" }, { 226983, "Soulforge Treads" },
                { 226980, "Soulforge Leggings" }, { 226979, "Soulforge Epaulets" }, { 226981, "Soulforge Crown" }, { 226984, "Soulforge Embrace" },
            } },
            { "Radiant", "Retribution", {
                { 226970, "Soulforge Bracers" }, { 226971, "Soulforge Belt" }, { 226975, "Soulforge Gauntlets" }, { 226974, "Soulforge Warboots" },
                { 226972, "Soulforge Legplates" }, { 226969, "Soulforge Spaulders" }, { 226976, "Soulforge Greathelm" }, { 226973, "Soulforge Breastplate" },
            } },
        },
        bonus = {
            "+8 to all resistances",
            "8 mana every 5 seconds",
            "melee hits and spells: chance for +65 spell damage and healing for 10 seconds",
            "when hit by a harmful spell: 7% chance to silence the caster for 3 seconds",
            "+23 spell damage and healing",
        } },
    PRIEST = { old = "Vestments of the Devout", new = "Vestments of the Virtuous", set = 1675,
        quests = { Horde = { 84158, 84174, 84190, 84206 }, Alliance = { 84151, 84167, 84183, 84199 } },
        first = { relic = "ashes", rq = 8965, boss = "kormok", bq = 8969 }, second = { relic = "sword", rq = 8987, boss = "jarien", bq = 8991 },
        pieces = {
            { 16697, "Devout Bracers", "trash in Stratholme" },
            { 16696, "Devout Belt", "trash in Blackrock Spire" },
            { 16692, "Devout Gloves", "Archivist Galford, Stratholme" },
            { 16691, "Devout Sandals", "Maleki the Pallid, Stratholme" },
            { 16694, "Devout Skirt", "Baron Rivendare, Stratholme" },
            { 16695, "Devout Mantle", "Solakar Flamewreath, Upper Blackrock Spire" },
            { 16693, "Devout Crown", "Darkmaster Gandling, Scholomance" },
            { 16690, "Devout Robe", "General Drakkisath, Upper Blackrock Spire" },
        },
        versions = {
            { "Dawn", "healing", {
                { 226949, "Virtuous Bracers" }, { 226948, "Virtuous Belt" }, { 226950, "Virtuous Mitts" }, { 226952, "Virtuous Sandals" },
                { 226946, "Virtuous Skirt" }, { 226951, "Virtuous Mantle" }, { 226947, "Virtuous Crown" }, { 226945, "Virtuous Robe" },
            } },
            { "Twilight", "Shadow", {
                { 226953, "Virtuous Wraps" }, { 226954, "Virtuous Cord" }, { 226958, "Virtuous Hands" }, { 226959, "Virtuous Slippers" },
                { 226956, "Virtuous Leggings" }, { 226955, "Virtuous Epaulets" }, { 226957, "Virtuous Cowl" }, { 226960, "Virtuous Gown" },
            } },
        },
        bonus = {
            "+8 to all resistances",
            "8 mana every 5 seconds",
            "spells: 5% chance for 200 mana",
            "when hit: 2% chance for a shield that absorbs 488 damage",
            "+23 spell damage and healing",
        } },
    ROGUE = { old = "Shadowcraft Armor", new = "Darkmantle Armor", set = 1676,
        quests = { Horde = { 84159, 84175, 84191, 84207 }, Alliance = { 84152, 84168, 84184, 84200 } },
        first = { relic = "sword", rq = 8964, boss = "jarien", bq = 8968 }, second = { relic = "starbreeze", rq = 8985, boss = "isalien", bq = 8990 },
        pieces = {
            { 16710, "Shadowcraft Bracers", "Instructor Malicia, Scholomance; trash in Scholomance or Stratholme" },
            { 16713, "Shadowcraft Belt", "trash in Blackrock Spire" },
            { 16712, "Shadowcraft Gloves", "Shadow Hunter Vosh'gajin, Lower Blackrock Spire" },
            { 16711, "Shadowcraft Boots", "Rattlegore, Scholomance" },
            { 16709, "Shadowcraft Pants", "Baron Rivendare, Stratholme" },
            { 16708, "Shadowcraft Spaulders", "Cannon Master Willey, Stratholme" },
            { 16707, "Shadowcraft Cap", "Darkmaster Gandling, Scholomance" },
            { 16721, "Shadowcraft Tunic", "General Drakkisath, Upper Blackrock Spire" },
        },
        versions = {
            { "Thrill's", "all specs", {
                { 226830, "Darkmantle Bracers" }, { 226832, "Darkmantle Belt" }, { 226828, "Darkmantle Grips" }, { 226831, "Darkmantle Footpads" },
                { 226827, "Darkmantle Pants" }, { 226826, "Darkmantle Spaulders" }, { 226829, "Darkmantle Cap" }, { 226825, "Darkmantle Tunic" },
            } },
        },
        bonus = {
            "+8 to all resistances",
            "15 health every 5 seconds",
            "melee hits: chance for 20 energy",
            "when hit: 5% chance to break a snare",
            "+40 attack power",
        } },
    SHAMAN = { old = "The Elements", new = "The Five Thunders", set = 1679,
        quests = { Horde = { 84160, 84176, 84192, 84208 }, Alliance = { 97447, 97448, 97449, 97450 } },
        first = { relic = "ashes", rq = 8965, boss = "kormok", bq = 8969 }, second = { relic = "remains", rq = 8986, boss = "mor", bq = 8989 },
        pieces = {
            { 16671, "Bindings of Elements", "trash in Scholomance or Stratholme" },
            { 16673, "Cord of Elements", "trash in Blackrock Spire" },
            { 16672, "Gauntlets of Elements", "Pyroguard Emberseer, Upper Blackrock Spire" },
            { 16670, "Boots of Elements", "Highlord Omokk, Lower Blackrock Spire" },
            { 16668, "Kilt of Elements", "Baron Rivendare, Stratholme" },
            { 16669, "Pauldrons of Elements", "Gyth, Upper Blackrock Spire" },
            { 16667, "Coif of Elements", "Darkmaster Gandling, Scholomance" },
            { 16666, "Vest of Elements", "General Drakkisath, Upper Blackrock Spire" },
        },
        versions = {
            { "Relief's", "Restoration", {
                { 227009, "Bracers of The Five Thunders" }, { 227010, "Sash of The Five Thunders" }, { 227014, "Grasp of The Five Thunders" }, { 227015, "Greaves of The Five Thunders" },
                { 227012, "Leggings of The Five Thunders" }, { 227011, "Mantle of The Five Thunders" }, { 227013, "Crown of The Five Thunders" }, { 227016, "Tunic of The Five Thunders" },
            } },
            { "Eruption's", "Elemental", {
                { 227001, "Bindings of The Five Thunders" }, { 227008, "Cord of The Five Thunders" }, { 227006, "Gauntlets of The Five Thunders" }, { 227007, "Slippers of The Five Thunders" },
                { 227005, "Kilt of The Five Thunders" }, { 227003, "Pauldrons of The Five Thunders" }, { 227002, "Coif of The Five Thunders" }, { 227004, "Vest of The Five Thunders" },
            } },
            { "Impact's", "Enhancement", {
                { 227017, "Bands of The Five Thunders" }, { 227018, "Girdle of The Five Thunders" }, { 227022, "Fists of The Five Thunders" }, { 227023, "Treads of The Five Thunders" },
                { 227020, "Legplates of The Five Thunders" }, { 227019, "Spaulders of The Five Thunders" }, { 227021, "Face of The Five Thunders" }, { 227024, "Chain of The Five Thunders" },
            } },
        },
        bonus = {
            "+8 to all resistances",
            "8 mana every 5 seconds",
            "melee hits and spells: chance for +65 spell damage and healing for 10 seconds",
            "when hit in melee: 5% chance to disarm the attacker for 4 seconds",
            "+23 spell damage and healing",
        } },
    WARLOCK = { old = "Dreadmist Raiment", new = "Deathmist Raiment", set = 1681,
        quests = { Horde = { 84161, 84177, 84193, 84209 }, Alliance = { 84153, 84169, 84185, 84201 } },
        first = { relic = "starbreeze", rq = 8963, boss = "isalien", bq = 8967 }, second = { relic = "ashes", rq = 8988, boss = "kormok", bq = 8992 },
        pieces = {
            { 16703, "Dreadmist Bracers", "trash in Blackrock Spire" },
            { 16702, "Dreadmist Belt", "trash in Scholomance or Stratholme" },
            { 16705, "Dreadmist Wraps", "Lorekeeper Polkelt, Scholomance" },
            { 16704, "Dreadmist Sandals", "Baroness Anastari, Stratholme" },
            { 16699, "Dreadmist Leggings", "Baron Rivendare, Stratholme" },
            { 16701, "Dreadmist Mantle", "Jandice Barov, Scholomance" },
            { 16698, "Dreadmist Mask", "Darkmaster Gandling, Scholomance" },
            { 16700, "Dreadmist Robe", "General Drakkisath, Upper Blackrock Spire" },
        },
        versions = {
            { "Corrupted", "all specs", {
                { 226907, "Deathmist Bracers" }, { 226905, "Deathmist Belt" }, { 226911, "Deathmist Wraps" }, { 226908, "Deathmist Sandals" },
                { 226910, "Deathmist Leggings" }, { 226912, "Deathmist Mantle" }, { 226909, "Deathmist Mask" }, { 226906, "Deathmist Robe" },
            } },
        },
        bonus = {
            "+8 to all resistances",
            "8 mana every 5 seconds",
            "spells: 5% chance to heal you for 270 to 330",
            "when hit: 2% chance to make the attacker flee for 2 seconds",
            "+23 spell damage and healing",
        } },
    WARRIOR = { old = "Battlegear of Valor", new = "Battlegear of Heroism", set = 1778,
        quests = { Horde = { 84162, 84178, 84194, 84210 }, Alliance = { 84154, 84170, 84186, 84202 } },
        first = { relic = "remains", rq = 8962, boss = "mor", bq = 8966 }, second = { relic = "starbreeze", rq = 8985, boss = "isalien", bq = 8990 },
        pieces = {
            { 16735, "Bracers of Valor", "trash in Blackrock Spire" },
            { 16736, "Belt of Valor", "trash in Blackrock Spire or Stratholme" },
            { 16737, "Gauntlets of Valor", "Ramstein the Gorger, Stratholme" },
            { 16734, "Boots of Valor", "Kirtonos the Herald, Scholomance" },
            { 16732, "Legplates of Valor", "Baron Rivendare, Stratholme" },
            { 16733, "Spaulders of Valor", "Warchief Rend Blackhand, Upper Blackrock Spire" },
            { 16731, "Helm of Valor", "Darkmaster Gandling, Scholomance" },
            { 16730, "Breastplate of Valor", "General Drakkisath, Upper Blackrock Spire" },
        },
        versions = {
            { "Immoveable", "Protection", {
                { 226865, "Wristguards of Heroism" }, { 226866, "Waistguard of Heroism" }, { 226870, "Handguards of Heroism" }, { 226871, "Sabatons of Heroism" },
                { 226868, "Legguards of Heroism" }, { 226867, "Pauldrons of Heroism" }, { 226869, "Faceguard of Heroism" }, { 226872, "Chestguard of Heroism" },
            } },
            { "Unstoppable", "Arms, Fury", {
                { 226863, "Bracers of Heroism" }, { 226864, "Belt of Heroism" }, { 226861, "Gauntlets of Heroism" }, { 226857, "Battleboots of Heroism" },
                { 226859, "Legplates of Heroism" }, { 226858, "Spaulders of Heroism" }, { 226860, "Crown of Heroism" }, { 226862, "Breastplate of Heroism" },
            } },
        },
        bonus = {
            "+8 to all resistances",
            "15 health every 5 seconds",
            "melee hits: chance to heal you and give 10 rage",
            "when hit: 10% chance to remove a disarm",
            "+20 Strength",
        } },
    },
}
