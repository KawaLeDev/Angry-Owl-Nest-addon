----------------------------------------------------------------------
-- Angry Owl Nest - Built-in guide data (Encyclopedia > Guides)
--
-- What ships with the add-on: each instance with its facts, its bosses, and
-- the few strategies we can stand behind. The guild completes and corrects
-- it in game (Modules/Guides.lua): officers write, members propose.
--
-- The text of the raid bosses is in Data/RaidCards.lua (checked boss by boss on 24, 27 and 29 December 2026, in our own
-- words: docs/raids/*.md lists the sources: Blizzard hotfixes, kill logs,
-- spell data). Boss facts adapted from Classic WoW Forever (classicwowforever.com/boss-guides/), CC BY 4.0
-- (creativecommons.org/licenses/by/4.0/). The text is marked unverified and shown with a warning until
-- officers confirm or replace it in game.
-- Text: { en = ... } (the add-on is English only). Ids are slugs; a boss page is "instance/boss".
----------------------------------------------------------------------
local _, ns = ...

-- Boss pages: { o = text, g = gear, c = consumables }, each { en }.
-- t.dmg: what hurts (Guides.DAMAGE keys: frost, fire, arcane, nature, poison, shadow, holy, melee,
-- adds, charm, unknown), read from the ability names: shown as game icons. t.door: behind the locked door.
-- t.map: own top-view positions drawing, Media/Maps/<map>.tga (tools/make_raid_maps.py), shown in a POSITIONS card.
-- t.facts: { tanks, healers, kill time, enrage } for the tiles of the head box, false = no source gives it.
-- (Health, the first tile, comes from Data/RaidCards.lua.) They repeat the text of the card (tests/run.lua checks the times).
local function boss(id, name, t) return { id = id, name = name, o = t, dmg = t.dmg, door = t.door, map = t.map, facts = t.facts } end
local function T(en) return { en = en } end
-- Text marked "unverified": shown with a warning in the page (date of the notes).
local UNVERIFIED = "2026-12-29"

ns.GuideData = {
    {
        id = "barrow-deeps", kind = "raid", size = 10, level = "60", unverified = UNVERIFIED,
        name = T("Barrow Deeps"),
        where = T("Under Mount Hyjal"),
        o = T("Illidan's old prison under Mount Hyjal. 10 players, level 60, 8 bosses + 1 hidden (Umbrinoth), no "
            .. "attunement. Weekly reset.\n\n"
            .. "THE LOCKED DOOR\n"
            .. "The first 5 bosses (Chillhowl, Elder Tangleclaw, Khalith, Well of Sorrow, Amethrax) each drop a "
            .. "shard. The shards make the Brooch of the Wardens, which opens Vord'anaar Prison: Del'lynar "
            .. "Songwood, Ravus and Darlissa, Sonya Darkhallow. ONE brooch opens the door for the whole raid: only "
            .. "the player who makes it needs the reputation.\n\n"
            .. "DOOR STEPS\n"
            .. "1) The 5 Corrupted Shards combine into the Corrupted Gemstone: quest Secret of the Barrow Deeps, "
            .. "Thera Duskwhisper in Winterspring.\n"
            .. "2) Honored with The Watchers (9,000 rep from Neutral). The first five bosses give 700 each "
            .. "(Wowhead). Trash 5-40 each, only until Friendly. Unsullied Owl Statuette = 1,500, once per "
            .. "character.\n"
            .. "3) At Honored, buy the Intricate Filigree from Nelanna Keeneye, outside the Winterspring entrance "
            .. "(52.8, 40.4).\n"
            .. "4) The brooch also needs 2 Arcanite Bars and 1 Greater Eternal Essence.\n\n"
            .. "NUMBERS ON THE BOSS CARDS\n"
            .. "Damage and timers come from kill logs after the last hotfix (Umbral Market, 22 Dec), compared with "
            .. "the spell data (ConquestCapped, Wowhead) and with Classic WoW Forever (classicwowforever.com, CC BY "
            .. "4.0, adapted, 27 Dec). They change with armor and resistance. \"Not sure\" = the "
            .. "sources disagree. We have not checked them in game."),
        -- Which entrance leads where (wowforever.be layout notes, 12 Dec; Wowhead, Umbral Market, ConquestCapped, 24 Dec 2026).
        entrances = {
            { zone = "Winterspring", way = "49.7 47.2",
              text = "Opens into the frozen cavern in the middle: Chillhowl. Amethrax is further east, among the "
                .. "purple crystals. (11 Dec hotfix: the two enemies outside this portal are gone.)",
              bosses = { "chillhowl", "amethrax" } },
            { zone = "Azshara (Blackmaw Hold)", way = "38.7 33.4",
              text = "Inside the dungeon, next to its last boss, Varrox Bleakhoof (short way: jump into the "
                .. "sparkling hole south of the Blackmaw Behemoth). It leads into root tunnels in the south: Elder "
                .. "Tangleclaw waits in a side cave to the east.",
              bosses = { "elder-tangleclaw" } },
            { zone = "Mount Hyjal", way = "70.0 62.0",
              text = "Leads into a fungal hollow with bouncy mushrooms. Well of Sorrow comes first (ConquestCapped), "
                .. "Khalith's spider lair is on the north side. Nearest flight path: Tainted Foothills.",
              bosses = { "well-of-sorrow", "khalith-the-dreadspinner" } },
        },
        entrancesNote = T("Every boss can be reached from any entrance. Behind the locked door: Del'lynar, Ravus and Darlissa, "
            .. "Sonya."),
        tips = T("- Starter group: 2 tanks, 3 healers, 5 DPS. Many bosses need only 1 tank: see each card.\n"
            .. "- Dead? Since 17 Dec a ghostly Fallen Warden near the Winterspring entrance can send your spirit to "
            .. "the Mount Hyjal entrance.\n"
            .. "- Group Finder still shows last week's kills after the reset? Blizzard (17 Dec): a display bug, the "
            .. "raid is reset; just try to enter.\n"
            .. "- Bring poison and curse removal, and DPS who switch targets fast.\n"
            .. "- Three ways in: pick the entrance next to the boss you want (see Entrances).\n"
            .. "- Before release the first boss was called Deepscar Matriarch; the game says Chillhowl."),
        hotfix = T("10 DEC 2026 (Blizzard, all easier): every enemy -25% melee damage. Chillhowl -20% health, Blizzard "
            .. "-10%, Stalagmite Upheaval no longer hits twice. Elder Tangleclaw, his 4 totems and Crushing Waters "
            .. "-20% health. Khalith and Arrax -10% health, Ruinous Blight first hit -10%. Well of Sorrow and "
            .. "Corrupted Tears -20% health, Power Overwhelming -20% per stack. Amethrax: Geode Pulse -10%. Trash: "
            .. "Deepscar Brute Cleave -40% and hits 3 (was 5), War Stomp and Execute -30%.\n"
            .. "11 DEC 2026: the two enemies standing outside the Winterspring portal were removed.\n"
            .. "14 DEC 2026: Clearcasting and Power Overwhelming (Well of Sorrow) work together again. Better loot "
            .. "from the bosses.\n"
            .. "15 DEC 2026: trash -15% health. Chillhowl Stalagmite Upheaval -10%. Ruinous Blight -10% hit, -15% "
            .. "over time. Tangleclaw Flame Nova -9%, reset bug fixed. Power Overwhelming -10%. Del'lynar end bug "
            .. "fixed.\n"
            .. "16 DEC 2026, BIG NERF (some lines repeat 15 Dec; Blizzard does not say if they stack): trash -15% "
            .. "health, -10% melee. Crystal Revenants immune to crowd control. Hungering Felhounds can't be "
            .. "Subjugated or Feared. Blackmaw Totemic Fire Nova -45%. Chillhowl -14% health, -10% melee, Blizzard "
            .. "-20%. Khalith and Arrax -10% health, Arrax -30% melee, Dreadful Pierce -30%, Ruinous Blight -15% "
            .. "hit and -25% over time. Amethrax -20% health and melee, Jagged Wounds 15 s (was 20), Geode Pulse "
            .. "and Unstable Amethyst -25%, Crystal Breaker -20%. Tangleclaw -10% health, -20% melee, totems -20% "
            .. "health, Chain Lightning -20%. WELL OF SORROW: ENRAGE TIMER +60 s, Merciless Flood and Power "
            .. "Overwhelming -25%. RAVUS AND DARLISSA -40% health and melee, Ravish -35%. Del'lynar -20% health and "
            .. "melee, Runic Tempest -33% and starts 1.5 s later. Sonya and Avatar of Vengeance -20% health, Fan of "
            .. "Knives 5 s longer recast, Deepening Shadows -50%.\n"
            .. "17 DEC 2026: dead players can go from the Winterspring entrance to the Mount Hyjal one (ghostly "
            .. "Fallen Warden). Conqueror of the Deeps now counts Del'lynar and Sonya: the Legacy Point comes with "
            .. "your next full clear.\n"
            .. "18 DEC 2026: nobody stays stuck in combat after Sonya. Everyone can loot the Cache of the Wardens.\n"
            .. "22 DEC 2026 (found by players, not in Blizzard's notes): Sonya's Shadow Spheres -25% damage."),
        bosses = {
            boss("chillhowl", "Chillhowl", {
                dmg = { "frost", "melee" },
                map = "Barrow-chillhowl", facts = { "1-2", "2-3", "~2 min", "None seen" },
            }),
            boss("elder-tangleclaw", "Elder Tangleclaw", {
                dmg = { "nature", "fire", "frost", "adds" },
                map = "Barrow-elder-tangleclaw", facts = { "1", "2", false, false },
            }),
            boss("khalith-the-dreadspinner", "Khalith the Dreadspinner", {
                dmg = { "poison", "melee" },
                map = "Barrow-khalith-the-dreadspinner", facts = { "1", "2", "2:30-3:30", "If one dies" },
            }),
            boss("well-of-sorrow", "Well of Sorrow", {
                dmg = { "frost", "adds", "melee" },
                map = "Barrow-well-of-sorrow", facts = { "1", "2", "2-4 min", "5:00" },
            }),
            boss("amethrax", "Amethrax", {
                dmg = { "arcane", "melee" },
                map = "Barrow-amethrax", facts = { "2", "2", "2:15-4 min", false },
            }),
            boss("del-lynar-songwood", "Del'lynar Songwood", {
                dmg = { "arcane" }, door = true,
                map = "Barrow-del-lynar-songwood", facts = { "2", "2", false, false },
            }),
            boss("ravus-and-darlissa", "Ravus and Darlissa", {
                dmg = { "charm", "shadow", "melee" }, door = true,
                map = "Barrow-ravus-and-darlissa", facts = { "2", "2-3", "2:30-3 min", false },
            }),
            boss("sonya-darkhallow", "Sonya Darkhallow", {
                dmg = { "shadow", "melee" }, door = true,
                map = "Barrow-sonya-darkhallow", facts = { "2", "2-3", "~5 min", "6:30" },
            }),
            boss("umbrinoth", "Umbrinoth", {
                dmg = { "fire", "shadow", "adds" }, door = true,
                map = "Barrow-umbrinoth", facts = { "1", "3", "From 6:51", "8:34" },
            }),
        },
    },
    {
        id = "hyjal-summit", kind = "raid", size = 20, level = "60", unverified = UNVERIFIED,
        name = T("Hyjal Summit"),
        where = T("Peak of Mount Hyjal, near Nordrassil"),
        o = T("20 players, level 60, 13 bosses, no attunement. Weekly lockout. Entrance: Mount Hyjal, /way 89.0 "
            .. "32.0, flight path Summit of Eternity. NOT the Burning Crusade raid: old TBC guides do not apply.\n\n"
            .. "LAYOUT\n"
            .. "Bandalar first. His death opens three wings, in any order: Verdant Labyrinth (east), Undergrove "
            .. "(north), Southern Peaks (south), three bosses each. When all 9 are dead, the Rootspire opens: "
            .. "Council of Thorns, Nythus, then The Wild King (last boss).\n\n"
            .. "SUGGESTED ROUTE\n"
            .. "1. Bandalar.\n"
            .. "2. Verdant Labyrinth: shortest fights, all three cut 30-40% on 16 Dec.\n"
            .. "3. Undergrove: hit Kathris hard during the Gharalis fight, she keeps that health.\n"
            .. "4. Southern Peaks: most wipes in week 1 (Anara): go while the raid is fresh.\n"
            .. "5. Rootspire: Council needs 3-4 tanks.\n"
            .. "Out of time? Killed bosses stay dead until the weekly reset: come back another night.\n\n"
            .. "NUMBERS ON THE BOSS CARDS\n"
            .. "Damage and timers come from kill logs after the last hotfix (Umbral Market, 22 Dec), compared with "
            .. "the spell data (ConquestCapped, Wowhead) and with Classic WoW Forever (classicwowforever.com, CC BY "
            .. "4.0, adapted, 27 Dec). They change with armor and resistance. \"Not sure\" = the "
            .. "sources disagree. We have not checked them in game."),
        entrancesTitle = "WINGS",
        entrances = {
            { zone = "The summit", text = "Everyone starts here. His death opens the three wings.", bosses = { "bandalar" } },
            { zone = "Verdant Labyrinth (east)", text = "Suggested first: short fights, big nerfs.",
              bosses = { "ancient-of-decay", "time-lost-battalion", "sylvestris-dusksong" } },
            { zone = "Undergrove (north)", text = "Misty lake, sunken monolith, burial chamber.",
              bosses = { "old-gloomlurker", "gharalis-the-abyssal", "kathris-the-haunted" } },
            { zone = "Southern Peaks (south)", text = "Snow, ice platforms, open plateau. Most wipes in week 1.",
              bosses = { "anara-chillwind", "elder-minderel", "tracker-stillwind" } },
            { zone = "Rootspire", text = "Opens when all 9 wing bosses are dead.",
              bosses = { "council-of-thorns", "nythus-the-dreambound", "the-wild-king" } },
        },
        tips = T("- Group: 2 main tanks + 2 who can tank (Council needs 3-4, Minderel 3), 5 healers, a 3-5 player "
            .. "kick rotation.\n"
            .. "- Resistances: Nature (Bandalar, Ancient, Council, Nythus, Wild King), Shadow (Kathris), Fire "
            .. "(Battalion).\n"
            .. "- Trash: Steelbark Ancients lose their bark to FIRE; Mistborn Ravager Mistrot ticks 1 min; Seeping "
            .. "Wretch hides players in mist; Snow Giant Frost Nova roots 8 s.\n"
            .. "- Group Finder still shows last week's kills after the reset? Blizzard (17 Dec): a display bug, the "
            .. "raid is reset; just try to enter.\n"
            .. "- Kill The Wild King with the quest \"The Wild King Must Die\": reward is a 22-slot bag.\n"
            .. "- Magic dispels everywhere (Bandalar, Kathris, Anara).\n"
            .. "- Shamans help a lot at the end: Tremor, Grounding and Nature Resistance totems for The Wild King."),
        hotfix = T("10 DEC 2026 (Blizzard, all easier): every enemy -25% melee damage. Bandalar and his treants -20% "
            .. "health, Thorns aura -15%. Ancient of Decay -20% health, Mycosis -20%. Anara Chillwind -20% health, "
            .. "Lunar Cascade and Singularity -20%. Elder Minderel and Ala'ro -10% health, Moonfire -10%. Old "
            .. "Gloomlurker: Horrors -25% health, Gruesome Wail -10%. Gharalis: Boiling Scream -10% hit, -20% over "
            .. "time. Time-Lost Battalion attacks -10%. The Wild King: Dreamfall -10%, and Dreamfall/Convoke now "
            .. "always cast. Trash Snow Giant: Frost Nova -50%, Frostbolt Volley hits 10 (was 15) but +20% damage.\n"
            .. "11 DEC 2026, ANARA CHILLWIND: Singularity and Starfall -35% damage and can now be resisted; "
            .. "Starfall starts 2 s later; Lunar Mark 7 s longer cooldown, hits 5 (was 6), -4% damage; Lunar Fire 2 "
            .. "s shorter cooldown; Lunar Venting -35%.\n"
            .. "14 DEC 2026: the Underdusk Frenzies (fish of the lake) hit much less hard.\n"
            .. "15 DEC 2026: trash -15% health. Bandalar Thorns -15%. Fragmented Soul -20% health. Mycosis -33% "
            .. "over time. Boiling Scream -20% over time. Anara Lunar Mark hits 4, -10%, Lunar Bombardment -15%. "
            .. "Wild Spirits -25% health, Dreamfall -15% over time. Jereman despawn fixed. \"The Wild King Must "
            .. "Die\" now gives a reward: a 22-slot bag (Big Bauble Bag per PC Games, Blizzard didn't name it; bind "
            .. "on pickup, unique). Past finishers: Rix Xizzix, Lost and Found, Booty Bay.\n"
            .. "16 DEC 2026, BIG NERF (some lines repeat 15 Dec; Blizzard does not say if they stack): trash -15% "
            .. "health, -10% melee. Bandalar -30% melee, Thorns -40%, Heaven's Wrath and Wild Slash -25%, treants "
            .. "-20% melee. TIME-LOST BATTALION: all three -40% health, -20% melee, Prismatic Aegis absorb -40%, "
            .. "Fel Kindling 5 targets (was 6), Boulder Toss -60%. Old Gloomlurker -30% melee, Mournful Blow -40%. "
            .. "Kathris -20% health, Tortured Mind hits 5 (was 7), Fragmented Soul -80% health. Elder Minderel and "
            .. "Ala'ro -20% health, Wither and Bloom 4 targets, Huntress Glaives jumps to 2 (was 4). Council of "
            .. "Thorns -15% health, Treants -50%, Mass Insect Swarm 5 targets (was 10), Lady Starsong's spells no "
            .. "longer dodged by line of sight. Ancient of Decay -35% health, half the mushrooms, Spore Explosion "
            .. "-60%. Sylvestris and Stormwraith -30% health, Ruination 5 targets (was 8). Gharalis -30% melee, "
            .. "Vicious Bite -40/-50%. Anara -10% health, Lunar Mark 3 targets, Expulsions 10 yd radius (was 20). "
            .. "Tracker Stillwind -30% health, no more Thrash or Biting Chill, Serrated Barb 5 targets. Nythus -20% "
            .. "health, Crushing Brambles can't be stunned. THE WILD KING -30% melee, Dreamfall -60%, health -40% "
            .. "(~2.4 million).\n"
            .. "17 DEC 2026 (Blizzard): The Wild King health cut is 40%, \"60%\" was a typo. The 16 Dec Crushing "
            .. "Brambles damage change did not work (they hit harder) and is removed: bramble damage is back to the "
            .. "old value; they still can't be stunned. Elder Minderel now starts when Ala'ro is healed. Council of "
            .. "Thorns and Anara Chillwind now reset when the raid leaves their area."),
        bosses = {
            boss("bandalar", "Bandalar", {
                dmg = { "nature", "melee", "adds" },
                map = "Hyjal-bandalar", facts = { "2-3", "4-5", "2:20-3 min", false },
            }),
            boss("ancient-of-decay", "Ancient of Decay", {
                dmg = { "nature", "melee" },
                map = "Hyjal-ancient-of-decay", facts = { "2", "4-6", "Under 3 min", false },
            }),
            boss("time-lost-battalion", "Time-Lost Battalion", {
                dmg = { "melee", "fire", "arcane", "adds" },
                map = "Hyjal-time-lost-battalion", facts = { "2", "5", "3-4:30 min", false },
            }),
            boss("sylvestris-dusksong", "Sylvestris Dusksong", {
                dmg = { "nature", "shadow", "melee" },
                map = "Hyjal-sylvestris-dusksong", facts = { "2", "4-5", false, false },
            }),
            boss("old-gloomlurker", "Old Gloomlurker", {
                dmg = { "nature", "adds", "melee" },
                map = "Hyjal-old-gloomlurker", facts = { "2", "5", "2:45-3 min", false },
            }),
            boss("gharalis-the-abyssal", "Gharalis the Abyssal", {
                dmg = { "nature", "poison", "melee", "adds" },
                map = "Hyjal-gharalis-the-abyssal", facts = { "2", "5", false, false },
            }),
            boss("kathris-the-haunted", "Kathris the Haunted", {
                dmg = { "shadow", "adds" },
                map = "Hyjal-kathris-the-haunted", facts = { "2", "4-5", "~2:50", false },
            }),
            boss("anara-chillwind", "Anara Chillwind", {
                dmg = { "arcane", "shadow", "fire" },
                map = "Hyjal-anara-chillwind", facts = { "2", "4-5", false, false },
            }),
            boss("elder-minderel", "Elder Minderel", {
                dmg = { "arcane", "nature", "adds" },
                map = "Hyjal-elder-minderel", facts = { "2-3", "5", "~4:10", false },
            }),
            boss("tracker-stillwind", "Tracker Stillwind", {
                dmg = { "melee", "frost", "fire" },
                map = "Hyjal-tracker-stillwind", facts = { "2", "4-5", false, "4:30" },
            }),
            boss("council-of-thorns", "Council of Thorns", {
                dmg = { "nature", "arcane", "melee", "adds" },
                map = "Hyjal-council-of-thorns", facts = { "3-4", "5", "~4:10", false },
            }),
            boss("nythus-the-dreambound", "Nythus the Dreambound", {
                dmg = { "nature", "adds" },
                map = "Hyjal-nythus-the-dreambound", facts = { "2", "4-5", "~3:45", "None found" },
            }),
            boss("the-wild-king", "The Wild King", {
                dmg = { "nature", "melee", "adds" },
                map = "Hyjal-the-wild-king", facts = { "2", "5", "4:30-6 min", false },
            }),
        },
    },
    {
        id = "onyxias-lair", kind = "raid", size = 40, level = "60", unverified = UNVERIFIED,
        name = T("Onyxia's Lair"),
        where = T("Dustwallow Marsh (56, 71)"),
        o = T("40 players, level 60, one boss in three phases. Every raider needs the Drakefire Amulet in their bags "
            .. "(faction attunement chain, not account-wide)."),
        entrances = {
            { zone = "Dustwallow Marsh", way = "56, 71", text = "Wyrmbog, south of Theramore. Before her: four "
                .. "Onyxian Warders.", bosses = { "onyxia" } },
        },
        tips = T("- Group: 2-3 tanks (one for Onyxia, one or two for the whelps), 8-12 healers, more ranged than "
            .. "melee.\n"
            .. "- The four Onyxian Warders: one at a time, at range (their Fire Nova hits hard in Forever)."),
        hotfix = T("16 DEC 2026 (Blizzard): Onyxia -33% health (about 4 million now, was about 6). Onyxian Lair "
            .. "Guards and Onyxian Whelps -30% health."),
        bosses = {
            boss("onyxia", "Onyxia", {
                dmg = { "fire", "melee", "adds" },
                map = "Onyxia-onyxia", facts = { "3-5", "8-12", "~6:40", "None seen" },
            }),
        },
    },
}

-- New Forever dungeons: level and place (warcrafttavern.com, Dec 2026). Bosses: to be added in game.
local NEW = {
    { "hall-of-thanes", "Hall of Thanes", "13-20", { en = "Under Ironforge" } },
    { "ruins-of-lordaeron", "Ruins of Lordaeron", "15-22", { en = "Tirisfal Glades" } },
    { "excavation-site-wetlands", "Excavation Site: Wetlands", "26-33", { en = "Wetlands" } },
    { "city-of-dalaran", "City of Dalaran", "28-35", { en = "Alterac Mountains" } },
    { "the-drowned-city", "The Drowned City", "35-42", { en = "Stranglethorn Vale" } },
    { "krol-dok-stronghold", "Krol'Dok Stronghold", "40-47", { en = "Riverglades" } },
    { "alcaz-island-prison", "Alcaz Island Prison", "48-55", { en = "Dustwallow Marsh" } },
    { "blackmaw-hold", "Blackmaw Hold", "55-60", { en = "Azshara" } },
    { "shapers-terrace", "Shaper's Terrace", "58-60", { en = "Un'Goro Crater" } },
}
for _, d in ipairs(NEW) do
    ns.GuideData[#ns.GuideData + 1] = { id = d[1], kind = "dungeon", size = 5, level = d[3],
        name = { en = d[2] }, where = d[4], new = true, bosses = {} }
end

-- Classic dungeons (names only; the guild adds bosses and tips).
local CLASSIC = { "Ragefire Chasm", "Wailing Caverns", "The Deadmines", "Shadowfang Keep", "Blackfathom Deeps",
    "The Stockade", "Razorfen Kraul", "Gnomeregan", "Scarlet Monastery", "Razorfen Downs", "Uldaman",
    "Zul'Farrak", "Maraudon", "Sunken Temple", "Blackrock Depths", "Dire Maul", "Lower Blackrock Spire",
    "Upper Blackrock Spire", "Stratholme", "Scholomance" }
for _, name in ipairs(CLASSIC) do
    ns.GuideData[#ns.GuideData + 1] = { id = ns.Util.Slug(name), kind = "dungeon", size = 5,
        name = { en = name }, bosses = {} }
end
