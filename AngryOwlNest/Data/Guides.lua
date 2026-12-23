----------------------------------------------------------------------
-- Angry Owl Nest - Built-in guide data (Encyclopedia > Guides)
--
-- What ships with the add-on: each instance with its facts, its bosses, and
-- the few strategies we can stand behind. The guild completes and corrects
-- it in game (Modules/Guides.lua): officers write, members propose.
--
-- The raid text is the guild's notes from 10 December 2026, the day after
-- the raids opened, in our own words: docs/raids/*.md lists the sources
-- (first kill logs and videos, game files). It is marked unverified and
-- shown with a warning until officers confirm or replace it in game.
-- Hotfix lines (10 Dec 2026): Blizzard post via Wowhead news 384190.
-- Text: { en = ... } (the add-on is English only). Ids are slugs; a boss page is "instance/boss".
----------------------------------------------------------------------
local _, ns = ...

-- Boss pages: { o = text, g = gear, c = consumables }, each { en }.
-- t.dmg: what hurts (Guides.DAMAGE keys: frost, fire, arcane, nature, poison, shadow, holy, melee,
-- adds, charm, unknown), read from the ability names: shown as game icons. t.door: behind the locked door.
-- t.map: own top-view positions drawing, Media/Maps/<map>.tga (tools/make_raid_maps.py), shown in a POSITIONS card.
local function boss(id, name, t) return { id = id, name = name, o = t, dmg = t.dmg, door = t.door, map = t.map } end
local function T(en) return { en = en } end
-- Text marked "unverified": shown with a warning in the page (date of the notes).
local UNVERIFIED = "2026-12-10"

ns.GuideData = {
    {
        id = "barrow-deeps", kind = "raid", size = 10, level = "60", unverified = UNVERIFIED,
        name = T("Barrow Deeps"),
        where = T("Under Mount Hyjal"),
        o = T("Illidan's old prison under Mount Hyjal. 10 players, level 60, 8 bosses + 1 hidden (Umbrinoth), no attunement.\n\n"
            .. "THE LOCKED DOOR\n"
            .. "The first 5 bosses (Chillhowl, Elder Tangleclaw, Khalith, Well of Sorrow, Amethrax) each drop a "
            .. "shard. With enough reputation with The Watchers, the 5 shards make the Brooch of the Wardens, which "
            .. "opens Vord'anaar Prison: Del'lynar Songwood, Ravus and Darlissa, Sonya Darkhallow. Expect more "
            .. "than a week.\n\n"
            .. "DOOR STEPS (Ctrl Alt Flex door guide, Wowhead, 10 Dec): 1) the 5 Corrupted Shards (84-100% drop) "
            .. "combine into the Corrupted Gemstone: quest Secret of the Barrow Deeps, Thera Duskwhisper in "
            .. "Winterspring. 2) Honored with The Watchers (9,000 rep from Neutral; trash 5-40 rep each only until "
            .. "Friendly, then bosses and quests; Unsullied Owl Statuette = 1,500, once per character). 3) At Honored buy the Intricate "
            .. "Filigree from Nelanna Keeneye, quartermaster outside the Winterspring entrance (52.8, 40.4)."),
        -- Which entrance leads where (wowforever.be layout notes, 12 Dec 2026; other guides do not map it yet).
        entrances = {
            { zone = "Winterspring", way = "51.0 47.0",
              text = "Opens into the frozen cavern in the middle: Chillhowl. Amethrax is further east, among the "
                .. "purple crystals. (11 Dec hotfix: the two enemies outside this portal are gone.)",
              bosses = { "chillhowl", "amethrax" } },
            { zone = "Azshara (Blackmaw Hold)", way = "inside the dungeon",
              text = "The portal is behind Blackmaw Hold's last boss, Varrox Bleakhoof. It leads into root tunnels "
                .. "in the south: Elder Tangleclaw waits in a side cave to the east.",
              bosses = { "elder-tangleclaw" } },
            { zone = "Mount Hyjal", way = "70.0 62.0",
              text = "Leads into a fungal hollow with bouncy mushrooms. Khalith's spider lair is on its north side.",
              bosses = { "khalith-the-dreadspinner" } },
        },
        entrancesNote = T("Not placed yet: Well of Sorrow. Behind the locked door: Del'lynar, Ravus and Darlissa, Sonya."),
        tips = T("- Starter group: 2 tanks, 3 healers, 5 DPS.\n"
            .. "- Group Finder still shows last week's kills after the reset? Blizzard (17 Dec): a display bug, "
            .. "the raid is reset; just try to enter.\n"
            .. "- Bring poison and curse removal, and DPS who switch targets fast.\n"
            .. "- Three ways in: pick the entrance next to the boss you want (see Entrances).\n"
            .. "- Before release the first boss was called Deepscar Matriarch; the game says Chillhowl."),
        hotfix = T("10 DEC 2026 (Blizzard, all easier): every enemy -25% melee damage. Chillhowl -20% health, "
            .. "Blizzard -10%, Stalagmite Upheaval no longer hits twice. Elder Tangleclaw, his 4 totems and Crushing "
            .. "Waters -20% health. Khalith and Arrax -10% health, Ruinous Blight first hit -10%. Well of Sorrow and "
            .. "Corrupted Tears -20% health, Power Overwhelming -20% per stack. Amethrax: Geode Pulse -10%. Trash: "
            .. "Deepscar Brute Cleave -40% and hits 3 (was 5), War Stomp and Execute -30%.\n"
            .. "11 DEC 2026: the two enemies standing outside the Winterspring portal were removed.\n"
            .. "15 DEC 2026: trash -15% health. Chillhowl Stalagmite Upheaval -10%. Ruinous Blight -10% hit, -15% "
            .. "over time. Tangleclaw Flame Nova -9%, reset bug fixed. Power Overwhelming -10%. Del'lynar end bug fixed.\n"
            .. "16 DEC 2026, BIG NERF (some lines repeat 15 Dec; Blizzard does not say if they stack): trash -15% "
            .. "health, -10% melee. Crystal Revenants immune to crowd control. Hungering Felhounds can't be "
            .. "Subjugated or Feared. Blackmaw Totemic Fire Nova -45%. Chillhowl -14% health, -10% melee, Blizzard "
            .. "-20%. Khalith and Arrax -10% health, Arrax -30% melee, Dreadful Pierce -30%. Amethrax -20% health "
            .. "and melee, Jagged Wounds 15 s (was 20). Tangleclaw -10% health, -20% melee, totems -20% health, "
            .. "Chain Lightning -20%. WELL OF SORROW: ENRAGE TIMER +60 s, Merciless Flood and Power Overwhelming "
            .. "-25%. RAVUS AND DARLISSA -40% health and melee, Ravish -35%. Del'lynar -20% health and melee, Runic "
            .. "Tempest -33% and starts 1.5 s later. Sonya and Avatar of Vengeance -20% health, Fan of Knives "
            .. "5 s longer recast, Deepening Shadows -50%.\n"
            .. "22 DEC 2026 (found by players, not in Blizzard's notes): Sonya's Shadow Spheres -25% damage."),
        bosses = {
            boss("chillhowl", "Chillhowl", {
                dmg = { "frost", "melee" },
                o = T("NOW (15-16 Dec nerfs): About 14% less health and 10% less melee. Stalagmite Upheaval -10% "
                    .. "(twice: 15 and 16 Dec), Blizzard -20%. Same tactics, more room for mistakes."
                    .. "\n\nA yeti, one phase, a race (3 to 5 min). Killed on opening night.\n\n"
                    .. "- RIME SLAM on the tank adds a Bitter Cold stack (+2% damage, never falls off): 2 tanks, swap "
                    .. "around 10 stacks.\n"
                    .. "- SNOWLDER TOSS: a snowball on one player (shown in advance), 5 yd knockback. Move when the "
                    .. "cast ends; everyone 5 yd apart.\n"
                    .. "- STALAGMITE UPHEAVAL: two stalagmites run underground to players and burst (5 yd). Stay apart "
                    .. "and topped up. Top killer.\n"
                    .. "- About every 50 s, BLIZZARD + FRIGID SQUALL pulls the raid in: be 20 yd or more from the boss "
                    .. "when it ends, FURIOUS SMASH hits hard within 20 yd and leaves a puddle.\n"
                    .. "- Tank against a wall, slide the boss along it to keep the middle clear."),
                g = T("2 tanks (the stacks never fall off)."),
            }),
            boss("elder-tangleclaw", "Elder Tangleclaw", {
                dmg = { "nature", "fire", "adds" },
                o = T("NOW (15-16 Dec nerfs): Boss -10% health, -20% melee. Totems and Crushing Waters -20% health, "
                    .. "Crushing Waters -25% damage. Chain Lightning -20%, Flame Nova -9%, Raging "
                    .. "Rumblers -20% melee. Reset bug fixed (15 Dec)."
                    .. "\n\nA furbolg shaman.\n\n"
                    .. "- He drops 2 RANDOM TOTEMS out of 4. Kill them one by one, right away. Suggested order: fire, "
                    .. "wind, water, earth (raid leader decides).\n"
                    .. "  Fire: raid damage that grows while it lives. Wind: each boss hit speeds him up, tank "
                    .. "defensive. Water: traps a player in a bubble, hit the bubble to free them. Earth: adds keep "
                    .. "coming, the tank picks them up, they vanish with the totem.\n"
                    .. "- CHAIN LIGHTNING: ranged 5 yd apart.\n"
                    .. "- AROUND 30%, ALL 4 TOTEMS AT ONCE: the hardest moment, keep defensives and potions for it."),
            }),
            boss("khalith-the-dreadspinner", "Khalith the Dreadspinner", {
                dmg = { "poison", "melee" },
                o = T("NOW (15-16 Dec nerfs): Khalith and Arrax -10% health. Arrax -30% melee, Dreadful Pierce -30%. "
                    .. "Khalith moves slower (easier kiting). Ruinous "
                    .. "Blight -15% first hit, -25% over time."
                    .. "\n\nTwo spiders, one shared health pool. Killed on opening night.\n\n"
                    .. "- Tank only the big one, BROODWEAVER ARRAX, in the middle, without moving it. Defensive on "
                    .. "every DREADFUL PIERCE (every 15-17 s).\n"
                    .. "- KHALITH CANNOT BE TANKED: she chases a player ~18 s (Fixate). Run circles around the big "
                    .. "spider; if caught, the player is cocooned, break the cocoon. Keep Khalith SLOWED all fight.\n"
                    .. "- Avoid the white webs (they slow).\n"
                    .. "- Both must die together (or the other enrages).\n"
                    .. "- Raid-wide poison: poison removal, Poison Cleansing Totem."),
                c = T("Nature Protection Potions."),
            }),
            boss("well-of-sorrow", "Well of Sorrow", {
                dmg = { "frost", "adds", "melee" },
                o = T("NOW (15-16 Dec nerfs): ENRAGE at 5:00 (was 4:00). Corrupted Tears -10% health. Merciless Flood "
                    .. "-25%, Power Overwhelming -25% (and -10% on 15 Dec)."
                    .. "\n\nA corrupted moonwell in a round room. It does not move, no phases: one loop until it dies. "
                    .. "It is a DPS race: enrage at 5:00 = wipe.\n\n"
                    .. "- KEEP SOMEONE IN MELEE (the tank, always): with nobody in melee, Violent Swell hits the whole "
                    .. "raid about 4 times per second.\n"
                    .. "- POWER OVERWHELMING on 3 players (new carriers about every 30 s): a stack every 3 s. Spells "
                    .. "cost no mana and +3% haste per stack, but each stack pulses Frost on the carrier and everyone "
                    .. "within 8 yd. Carriers stand 8 yd from everyone and spam their costly spells.\n"
                    .. "- CORRUPTED TEARS (3 adds, about every 40 s): the tank taunts them. Kill them ONE AT A TIME, "
                    .. "each on its own spot next to the tank (P1, P2, P3). Each dead Tear leaves a GREEN POOL: that is "
                    .. "the fix, not a danger. A carrier who steps in loses all stacks and is immune for 30 s. One "
                    .. "carrier per pool.\n"
                    .. "- HEALERS CALL who clears (\"R1 to P1\"), not a timer. Tank clears around 18-20 stacks.\n"
                    .. "- MERCILESS FLOOD (2 s cast, whole room, about every 28 s): top the raid up before it, use a "
                    .. "raid cooldown.\n"
                    .. "- HYDRAULIC PRESS (about every 19 s): big Frost hit on the tank, top the tank before it.\n"
                    .. "- BOSS UNDER 30%: nobody clears any more, every cooldown and potion, kill before 5:00."),
                g = T("1 tank, 2 healers, 7 DPS (no tank swap)."),
                c = T("Frost resistance helps everyone. Tank: Greater Frost Protection Potion, Flask of the Titans. "
                    .. "Healers: mana potions, runes. DPS: best flask and potions."),
            }),
            boss("amethrax", "Amethrax", {
                dmg = { "melee", "unknown" },
                o = T("NOW (15-16 Dec nerfs): -20% health, -20% melee. Jagged Wounds 15 s (was 20). Crystal Breaker "
                    .. "-20%, Geode Pulse -25%, Unstable Amethyst -25% over time."
                    .. "\n\nAmethyst crystals. Cycle: Geode Pulse x2, Amethyst Expulsion, Crystal Breaker x3, repeat.\n\n"
                    .. "- GEODE PULSE: circles burst around the purple gems, do not stand near a gem. Heal the raid up "
                    .. "between the two.\n"
                    .. "- AMETHYST EXPULSION: a big crystal rises where the boss stood; everyone moves one spot in the "
                    .. "agreed direction (clockwise or not).\n"
                    .. "- CRYSTAL BREAKER: hits the tank from the front and throws him far; the other tank taunts at "
                    .. "once. Tank back to the wall, raid behind the boss."),
                g = T("2 tanks."),
            }),
            boss("del-lynar-songwood", "Del'lynar Songwood", {
                dmg = { "arcane" }, door = true,
                o = T("NOW (15-16 Dec nerfs): -20% health, -20% melee. Runic Tempest -33% and starts 1.5 s later. "
                    .. "Arcane Orb impact -33%. More time to run after he picks a wall. Encounter-end bug fixed."
                    .. "\n\nBehind the locked door, left side of the prison. The easiest of the three. 1-2 tanks, 2 "
                    .. "healers. Sources: Kesslive video + Umbral Market logs via Kami Labs (16-17 Dec).\n\n"
                    .. "- ARCANE ORB flies to the tank. Every player it passes through removes a charge; the charges "
                    .. "left hit the WHOLE raid. A missed orb killed every non-tank in early wipes.\n"
                    .. "- ARCANE VULNERABILITY: anyone the orb touched takes 500% more from the next orb for 30 s.\n"
                    .. "- ARCANE CASCADE: 4 images you can't damage, hurt within 8 yd.\n"
                    .. "- INEXORABLE ADVANCE: after every 2nd orb he teleports to a wall and mana floods the room.\n"
                    .. "- RUNIC TEMPEST: a rune on one player for 12 s, hurts within 5 yd.\n"
                    .. "- TIME STOP below 10%: raid stunned 12 s, then the fight is won.\n\n"
                    .. "TACTICS\n- Two groups take turns: group 1 soaks orb 1, group 2 orb 2 (3-4 players in "
                    .. "the path). Tank stands just behind the soakers.\n- He picks a wall: everyone runs to the "
                    .. "opposite wall, waits for the images, then moves to the same side together.\n- Runic Tempest "
                    .. "carrier leaves the group (logs: the same player died to it 5 times).\n- Top everyone up "
                    .. "before 10%."),
            }),
            boss("ravus-and-darlissa", "Ravus and Darlissa", {
                dmg = { "charm", "shadow", "melee" }, door = true,
                o = T("NOW (15-16 Dec nerfs): BOTH -40% health and -40% melee. Ravish -35% (~6-6.6k instead of 9-10k), "
                    .. "Passion Nova -20%, Out With a Bang -30%, charmed players' health buff -25%. Much shorter fight."
                    .. "\n\nBehind the locked door, right side of the prison. Two demons, ONE shared health pool. 2 "
                    .. "tanks, 3 healers. ~3.5-5.5 min. Sources: Kesslive video + Umbral Market logs via Kami Labs "
                    .. "(16-17 Dec). Numbers are from before the 16 Dec nerf.\n\n"
                    .. "- RAVISH: ~6-6.6k physical on the tank every ~13 s (9-10k before 16 Dec). If a tank dies, the next one kills someone.\n"
                    .. "- PRIMAL ATTRACTION every 40 s: each boss charms the FARTHEST player, who walks to it. Freed "
                    .. "at 50% health. HEARTBREAK: a charmed player within 15 yd of the boss dies.\n"
                    .. "- OUT WITH A BANG every 30 s: a bomb on one player per boss, explodes after 6 s and leaves a "
                    .. "pool until the end.\n- PASSION NOVA: shadow damage within 30 yd of each boss.\n\n"
                    .. "TACTICS\n- Keep the bosses more than 30 yd apart (only one Nova on you) but not too far: too "
                    .. "close, they turn red and hit much harder.\n- Choose who gets charmed: one player hugs boss A, "
                    .. "another hugs boss B. Their paths cross in the middle: frost trap there, then Blessing of "
                    .. "Freedom.\n- Never let a tank be the farthest player. Re-check after each bomb.\n- Pull both "
                    .. "bosses to the back; bomb carriers drop it behind, the raid moves forward as the floor fills.\n"
                    .. "- No damage over time on charmed players."),
            }),
            boss("sonya-darkhallow", "Sonya Darkhallow", {
                dmg = { "shadow", "melee" }, door = true,
                o = T("NOW (15-16 Dec nerfs): -20% health, -15% melee. Avatar of Vengeance -20% health (~230k), -25% "
                    .. "melee. Fan of Knives every 5 s later, -20% hit (~2.1k), -25% bleed, smaller. Deepening Shadows "
                    .. "-50%. Shadow Spheres -25% damage (22 Dec, found by players)."
                    .. "\n\nLast boss, up the stairs behind the locked door. 2 tanks, 2 healers on the first logged "
                    .. "kill (~5 min). Sources: Kesslive video + Umbral Market logs via Kami Labs (16-17 Dec).\n\n"
                    .. "- SHADOW STRIKE: tank loses 95% armor and takes shadow damage, with a knockback (FORCEFUL KICK).\n"
                    .. "- FAN OF KNIVES: she teleports, ~2.1k around her (was ~2.6k) + a bleed.\n- TRAP OF NIGHT: roots the target "
                    .. "and neighbours 6 s; hard to see at first, can hide in pillars.\n- DARK PHASE (every 60-80 s "
                    .. "in logs): the raid keeps losing health; 3 SHADOW BARRAGES (~3k, knockback, a pool).\n- MARK OF "
                    .. "THE RAVEN: an owl statue beams one player for 15 s; break line of sight.\n- AVATAR OF VENGEANCE "
                    .. "at ~20%: Sonya takes 99% less damage; Shadow Spheres speed up. ~230k health to kill in about "
                    .. "a minute since 16 Dec (was ~286k).\n\nTACTICS\n- Tanks on the outer ring, away from pools. "
                    .. "Logs: one tank can hold her until the Avatar; the video swaps every Shadow Strike (safer while "
                    .. "learning).\n- Ranged spread for Fan of Knives. Stay away from walls and pillars (traps).\n"
                    .. "- Dark phase: move forward together as she comes through, 3 times; don't linger in the blast.\n"
                    .. "- Beam target: don't run through the group, hide behind an obstacle.\n- Avatar: save every "
                    .. "cooldown and Goblin Sapper Charges, 2nd tank takes it, chain stuns, Shadow Protection, "
                    .. "Concentration Aura. Then Sonya is vulnerable again.\n- Resurrection often fails in her room: "
                    .. "go down the stairs to res and buff.\n- Hidden boss: her body can be resurrected to open the way "
                    .. "to Umbrinoth (not nerfed on 16 Dec)."),
            }),
            boss("umbrinoth", "Umbrinoth", {
                dmg = { "fire", "adds" }, door = true,
                o = T("HIDDEN 9th boss, optional, not counted by the raid achievement. Blizzard: NOT nerfed on 16 Dec, "
                    .. "meant as an optional challenge. First kill 15 Dec (16 attempts, ~8 min). Sources: Umbral Market "
                    .. "+ Hotspawn via Kami Labs (16 Dec); strategy still unconfirmed.\n\n"
                    .. "HOW TO GET THERE: kill Sonya Darkhallow, then a healer resurrects her body. She talks about the "
                    .. "Legion prisoner below and a green-lit passage opens.\n\n"
                    .. "- ~2.25 million health. Enrage at ~8.5 min. Almost all big hits are fire.\n"
                    .. "- NETHER TEAR: a portal that sends Fel Imps. Late in the fight Felhunters and an Enraged "
                    .. "Felguard join.\n- INFERNAL SLASH: shared between everyone in front of the boss.\n- MARK OF "
                    .. "CHAOS: the marked player leads an Infernal away.\n- MARK OF DOOM: kills its target after 10 s "
                    .. "unless dispelled; the dispel explodes on allies within 3 yd.\n- RAIN OF CHAOS on an area.\n\n"
                    .. "TACTICS\n- Tank holds him in place; the raid stacks in front on one marker to share Infernal "
                    .. "Slash.\n- Spread before dispelling Mark of Doom.\n- Burn the late adds with Goblin Sapper "
                    .. "Charges and dynamite.\n- Fire Protection Potions.\n- Loot seen: item level 72 epics. Gives "
                    .. "770 reputation with The Watchers."),
            }),
        },
    },
    {
        id = "hyjal-summit", kind = "raid", size = 20, level = "60", unverified = UNVERIFIED,
        name = T("Hyjal Summit"),
        where = T("Peak of Mount Hyjal, near Nordrassil"),
        o = T("20 players, level 60, 13 bosses, no attunement. Weekly lockout. NOT the Burning Crusade raid: old "
            .. "TBC guides do not apply.\n\nLAYOUT\nBandalar first. His death opens three wings, in any order: "
            .. "Verdant Labyrinth (east), Undergrove (north), Southern Peaks (south), three bosses each. When all 9 "
            .. "are dead, the Rootspire opens: Council of Thorns, Nythus, then The Wild King (last "
            .. "boss).\n\nSUGGESTED ROUTE\n1. Bandalar.\n2. Verdant Labyrinth: shortest fights, all three cut 30-40%"
            .. " on 16 Dec.\n3. Undergrove: hit Kathris hard during the Gharalis fight, she keeps that health.\n4. "
            .. "Southern Peaks: most wipes in week 1 (Anara): go while the raid is fresh.\n5. Rootspire: Council "
            .. "needs 4 tanks.\nOut of time? Killed bosses stay dead until the weekly reset: come back another "
            .. "night."),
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
        tips = T("- Group: 2 main tanks + 2 who can tank (Council needs 4, Minderel 3), 5 healers, a 3-5 player kick rotation.\n"
            .. "- Resistances: Nature (Bandalar, Ancient, Council, Nythus, Wild King), Shadow (Kathris), Fire (Battalion).\n"
            .. "- Trash: Steelbark Ancients lose their bark to FIRE; Mistborn Ravager Mistrot ticks 1 min; Seeping Wretch hides players in mist; Snow Giant Frost Nova roots 8 s.\n"
            .. "- Group Finder still shows last week's kills after the reset? Blizzard (17 Dec): a display bug, "
            .. "the raid is reset; just try to enter.\n"
            .. "- Kill The Wild King with the quest \"The Wild King Must Die\": reward is a 22-slot bag.\n"
            .. "- Magic dispels everywhere (Bandalar, Kathris, Anara).\n"
            .. "- Shamans help a lot at the end: Tremor, Grounding and Nature Resistance totems for The Wild King."),
        hotfix = T("10 DEC 2026 (Blizzard, all easier): every enemy -25% melee damage. Bandalar and his treants "
            .. "-20% health, Thorns aura -15%. Ancient of Decay -20% health, Mycosis -20%. Anara Chillwind -20% "
            .. "health. Elder Minderel and Ala'ro -10% health, Moonfire -10%. Old Gloomlurker: Horrors -25% health, "
            .. "Gruesome Wail -10%. Gharalis: Boiling Scream -10% hit, -20% over time. Time-Lost Battalion attacks "
            .. "-10%. The Wild King: Dreamfall -10%, and Dreamfall/Convoke now always cast. Trash Snow Giant: "
            .. "Frost Nova -50%, Frostbolt Volley hits 10 (was 15) but +20% damage.\n"
            .. "11 DEC 2026, ANARA CHILLWIND: Singularity and Starfall -35% damage and can now be resisted; Starfall "
            .. "starts 2 s later; Lunar Mark 7 s longer cooldown, hits 5 (was 6), -4% damage; Lunar Fire 2 s shorter "
            .. "cooldown; Lunar Venting -35%.\n"
            .. "15 DEC 2026: trash -15% health. Bandalar Thorns -15%. Fragmented Soul -20% health. Mycosis -33% over "
            .. "time. Boiling Scream -20% over time. Anara Lunar Mark hits 4, -10%. Wild Spirits -25% health, Dreamfall "
            .. "-15% over time. Jereman despawn fixed. \"The Wild King Must Die\" now gives a reward: a 22-slot "
            .. "bag (Big Bauble Bag per PC Games, Blizzard didn't name it; bind on pickup, unique). Past finishers: "
            .. "Rix Xizzix, Lost and Found, Booty Bay.\n"
            .. "16 DEC 2026, BIG NERF (some lines repeat 15 Dec; Blizzard does not say if they stack): trash -15% "
            .. "health, -10% melee. Bandalar -30% melee, Thorns -40%. TIME-LOST BATTALION: all three -40% health, "
            .. "-20% melee, Prismatic Aegis absorb -40%, Fel Kindling 5 targets (was 6), Boulder Toss -60%. Old "
            .. "Gloomlurker -30% melee, Mournful Blow -40%. Kathris -20% health, Tortured Mind hits 5 (was 7), "
            .. "Fragmented Soul -80% health. Elder Minderel and Ala'ro -20% health, Wither and Bloom 4 targets, "
            .. "Huntress Glaives jumps to 2 (was 4). Council of Thorns -15% health, Treants -50%, Mass Insect Swarm "
            .. "5 targets (was 10), Lady Starsong's spells no longer dodged by line of sight. Ancient of Decay -35% "
            .. "health, half the mushrooms, Spore Explosion -60%. Sylvestris and Stormwraith -30% health, Ruination "
            .. "5 targets (was 8). Gharalis -30% melee, Vicious Bite -40/-50%. Anara -10% health, Lunar Mark 3 "
            .. "targets, Expulsions 10 yd radius (was 20). Tracker Stillwind -30% health, no more Thrash or Biting "
            .. "Chill, Serrated Barb 5 targets. Nythus -20% health, Crushing Brambles can't be stunned. THE WILD "
            .. "KING -30% melee, Dreamfall -60%, health -40% (~2.4 million).\n"
            .. "17 DEC 2026 (Blizzard): The Wild King health cut is 40%, \"60%\" was a typo. The 16 Dec Crushing "
            .. "Brambles damage change did not work (they hit harder) and is removed: bramble damage is back to the "
            .. "old value; they still can't be stunned. Elder Minderel now starts when Ala'ro is healed. Council of "
            .. "Thorns and Anara Chillwind now reset when the raid leaves their area."),
        bosses = {
            boss("bandalar", "Bandalar", {
                dmg = { "nature", "melee", "adds" },
                map = "Hyjal-bandalar",
                o = T("DO THIS\n- Boss at the platform edge, facing OUT: Wild Slash hits only the tank.\n- HEAVEN'S WRATH "
                .. "(3 players, can't be dispelled): run to the edge, each a different way, explode alone (10 yd), walk "
                .. "back.\n- Off-tank drags every Treant wave onto the boss: the raid cleaves both.\n- Dispel Entangling"
                .. " Roots first on players who also have Heaven's Wrath.\n\nLAST CHANGES\n"
                .. "NOW (15-16 Dec nerfs): Health unchanged. -30% melee, Thorns Aura -40% (and -15% on 15 Dec), "
                    .. "Heaven's Wrath -25%, Wild Slash -25%, Treants -20% melee."
                    .. "\n\nTHE FIGHT\nSummit Guardian, a centaur. Killed on opening night (3 to 6 min).\n\n"
                    .. "A 60 s cycle: FORCE OF NATURE (6 elite treants, first ~20 s after the pull), ~25 s later "
                    .. "ENTANGLING ROOTS (~5 players, magic, dispel), then HEAVEN'S WRATH.\n"
                    .. "- WILD SLASH every 20 s in front: only the tank in front.\n"
                    .. "- HEAVEN'S WRATH: 3 players, can't be dispelled; ~5 s later each explodes (~2.2k nature, 10 yd). Run "
                    .. "out, each in a different direction, let it blow, come back.\n"
                    .. "- THORNS AURA: hitting him hurts back (biggest damage source).\n"
                    .. "- Main tank at the platform's edge, boss facing out. Off-tanks gather the treants next to the "
                    .. "boss; the raid AoEs them. Around 10%, all on the boss (treants vanish when he dies).\n"
                    .. "- Dispel first the rooted players who also have Heaven's Wrath."),
                g = T("2-3 tanks (boss + treants), 4-5 healers. Magic dispels."),
            }),
            boss("ancient-of-decay", "Ancient of Decay", {
                dmg = { "nature", "melee" },
                map = "Hyjal-ancient-of-decay",
                o = T("DO THIS\n- Clear the trash pack on the left before the pull: you need free ground.\n- Boss faces "
                .. "away. Tanks swap on each BREATH OF DECAY (+60% nature damage taken 30 s).\n- MYCOSIS players run to "
                .. "ONE agreed spot and get dispelled THERE: a dispel drops a fungus patch where you stand.\n- "
                .. "PUTREFACTION: the whole raid moves to fresh ground, tanks move the boss first.\n\nLAST CHANGES\n"
                .. "NOW (15-16 Dec nerfs): -35% health, -30% melee. Mycosis -40% (and -33% over time on 15 Dec). "
                    .. "Half as many exploding mushrooms, Spore Explosion -60% and can't stack (3 s cooldown)."
                    .. "\n\nFIGHT DATA (ConquestCapped, 18-20 Dec)\nOne phase, < 3 min. Clearing before ruined steps.\n- "
                    .. "BREATH OF DECAY: 3 s cast, ~3.7k nature, +60% nature damage taken 30 s: tank swap.\n- ROTTING "
                    .. "BREATH: 15 yd frontal, -25% healing 30 s.\n- MYCOSIS: disease, 165 nature/s. A dispel drops a fungus"
                    .. " patch where the player stands.\n- SPORE EXPLOSION: fungi explode after a 5 s cast (max once per 3 s"
                    .. " per player).\n- PUTREFACTION: 3 s cast + 8 s channel: everyone leaves the spot.\n- Game files also "
                    .. "list MARKED FOR DETONATION (a marked player explodes).\n\nTACTICS\nPreparation: 2 tanks, disease "
                    .. "dispels (priest, paladin, shaman; not druid).\n- Agree on ONE Mycosis spot to the side; never dispel"
                    .. " melee at the boss.\n- Cooldowns in the last third, when the free ground is smallest."),
            }),
            boss("time-lost-battalion", "Time-Lost Battalion", {
                dmg = { "melee", "fire", "arcane", "adds" },
                map = "Hyjal-time-lost-battalion",
                o = T("DO THIS\n- Vaelorian first, Basaltus joins at ~45%, Astraea at ~40% of Basaltus, then all three "
                .. "return below half: one at a time.\n- Raid spread 8-10 yd all fight. Nobody in front of Basaltus "
                .. "(Boulder Toss).\n- PRISMATIC AEGIS: everyone hits the shield. Vaelorian comes back with his threat: "
                .. "taunt him at once.\n- Dispel Fel Kindling and Arcane Bloom (after the player ran out); decurse Curse"
                .. " of the Mountain.\n\nLAST CHANGES\n"
                .. "NOW (15-16 Dec nerfs): All three commanders -40% health, -20% melee. Prismatic Aegis absorb -40%"
                    .. " (~60k instead of 100k), -15% damage. Fel Kindling 5 targets (was 6). Boulder Toss -60%. "
                    .. "Chaotic Attack -25%, smaller splash. Phasic Rend -25%. Druids "
                    .. "of the Claw -20% health, -50% melee."
                    .. "\n\nFIGHT DATA (Ctrl Alt Flex Hyjal PDF, 12 Dec)\nThree commanders in turn (Vaelorian, Basaltus, "
                    .. "Astraea), each with soldier waves; then all three come back below half. Health unknown. ~4.5-5 "
                    .. "min.\n- VAELORIAN: FEL KINDLING (Magic burn, 515 fire/s for 20 s, splashes neighbours). CHAOS "
                    .. "BRAND (~620 fire/s for 8 s, leaves fel fire). METAMORPHOSIS (demon 20 s). CHAOTIC ATTACK "
                    .. "(~1.4k within 10 yd).\n- BASALTUS: BOULDER TOSS along his facing, can one-shot. AVALANCHE WAVE "
                    .. "(whole raid thrown up, 625-1,250). CURSE OF THE MOUNTAIN (10 s root + shadow).\n- ASTRAEA: "
                    .. "ARCANE BLOOM (Magic, then an arcane pool). PRISMATIC AEGIS: ~60k absorb shield (100k before 16 Dec), missiles on "
                    .. "the raid and slow orbs while it holds. PHASIC REND on the tank.\n- Soldier archers: TIME-LOST "
                    .. "ARROW, ~460-540 at 50 yd.\n\nTACTICS\nPreparation: 2 tanks, magic dispels, decurse.\n- Spread "
                    .. "~10 yd all fight. MT keeps Vaelorian at the edge; walk Chaos Brand fire out to the side; "
                    .. "dispel Fel Kindling.\n- Basaltus faces an empty lane: never stand or cross in front. Top "
                    .. "everyone after Avalanche Wave, decurse rooted players first.\n- Astraea: Bloom players run "
                    .. "out, then get dispelled. Everyone on the Aegis shield, dodge the orbs.\n- OT drags soldiers "
                    .. "into the raid for cleave. Vaelorian returns with his threat: taunt him. Final phase: one "
                    .. "commander at a time."),
            }),
            boss("sylvestris-dusksong", "Sylvestris Dusksong", {
                dmg = { "nature", "melee" },
                map = "Hyjal-sylvestris-dusksong",
                o = T("DO THIS\n- She and her bird STORMWRAITH share ONE health pool: damage on either counts.\n- ELUNE'S "
                .. "GRACE (she takes 99% less): everyone on the bird.\n- RUINATION (curse, 5 players): mages and druids "
                .. "decurse within 15 s.\n- Tank uses a cooldown on every CHARGED SHOT (~7.8k). Ranged spread "
                .. "(Ricochet).\n\nLAST CHANGES\n"
                .. "NOW (15-16 Dec nerfs): Sylvestris and Stormwraith -30% health each. Ricochet and Shoot -40%, "
                    .. "Storm Leap -30%. Ruination: 5 targets (was 8), lasts 15 s (was 10), every 30-35 s."
                    .. "\n\nFIGHT DATA (Ctrl Alt Flex Hyjal PDF, 12 Dec)\nSylvestris and her bird STORMWRAITH share one "
                    .. "health pool. Health unknown. ~4-4.5 min.\n- CHARGED SHOT: 4 s cast, 7.8k physical on the tank "
                    .. "(maybe a knockback). RICOCHET: arrow bouncing through up to 20 players, ~1.9k each. RAIN OF "
                    .. "ARROWS: ~1.9k/s on a spot.\n- ELUNE'S GRACE: she takes 99% less damage.\n- Phase 2 (bird "
                    .. "lands, ~75%): the bird charges players, LIGHTNING AURA and RUINATION (curse).\n- Phase 3 (she "
                    .. "mounts, ~50-60%): constant lightning on the raid.\n\nTACTICS\nPreparation: 2 tanks, "
                    .. "decurse.\n- Phase 1: all on her, DoTs on the bird. Tank uses a cooldown on every Charged "
                    .. "Shot.\n- Ranged spread out (Ricochet). Step out of Rain of Arrows.\n- Phase 2: OT takes the "
                    .. "bird. Grace up: switch to the bird (same health). Lightning Aura players move away.\n- Phase "
                    .. "3: pure damage race, healers spend all mana."),
            }),
            boss("old-gloomlurker", "Old Gloomlurker", {
                dmg = { "adds", "unknown" },
                map = "Hyjal-old-gloomlurker",
                o = T("DO THIS\n- The fight is IN the misty lake: leaving the water resets it.\n- Ranged and healers stay "
                .. "over 30 yd from the boss (GRUESOME WAIL).\n- Kill each HORROR where it spawns, before the next one. "
                .. "Never bring it near the boss (he heals 10%/s).\n- MOURNFUL BLOW knocks the tank back and wipes "
                .. "threat: off-tank taunts at once.\n\nLAST CHANGES\n"
                .. "NOW (15-16 Dec nerfs): Health unchanged. -30% melee, Mournful Blow -40%, Gruesome Wail -25%. "
                    .. "Mist-Forgotten Horrors -30% health (~52k). Writhing Agony ticks every 3 s (was 2)."
                    .. "\n\nTHE FIGHT\nKilled on opening night.\n\n"
                    .. "- The fight is in the lake: leaving the water RESETS it. Main tank walks in first.\n- GRUESOME WAIL:"
                    .. " ~1.3k to everyone within 30 yd: ranged and healers 30+ yd away.\n- MOURNFUL BLOW (~40 s): tank "
                    .. "knocked back, threat to zero: off-tank taunts.\n- FOGLURKER (elite add, ConquestCapped): off-tank "
                    .. "holds it far, ignore it.\n- UNNERVING MIST: you only see up close. Whoever sees the add first marks "
                    .. "it.\n"
                    .. "- BESEECH THE MISTS (~every 44 s): a MIST-FORGOTTEN HORROR (~52,000 HP since 16 Dec) appears away from the "
                    .. "boss and hurts the raid while it lives. Kill it before the next one.\n"
                    .. "- The boss heals 10% a second near himself (Renewing Fog): never bring the add to the boss.\n"
                    .. "- Tank: boss in the middle, not moving. 1-2 healers stay with him, the rest follow the raid."),
            }),
            boss("gharalis-the-abyssal", "Gharalis the Abyssal", {
                dmg = { "poison", "adds" },
                map = "Hyjal-gharalis-the-abyssal",
                o = T("DO THIS\n- Start: fill the 4 pedestals with pearls (1 placed, 3 in the lake, ~1 min each). Pull the "
                .. "fish packs off the runners.\n- Husk (~600k) > Kathris' ghost ~30 s (all on her) > Husk again (+20% "
                .. "damage taken) > Kathris again to ~40%: won.\n- Every hit on Kathris here shortens the next boss: she"
                .. " keeps that health.\n- REEKING MIASMA: jump in the water next to the platform to remove it.\n\nLAST CHANGES\n"
                .. "NOW (15-16 Dec nerfs): Health unchanged. -30% melee. Boiling Scream -30% hit and -30% over time "
                    .. "(plus -20% on 15 Dec). Reeking Miasma every 2 s (was 1.5). Vicious Bite -40% hit, -50% over "
                    .. "time. Kathris hits 25% less in this fight."
                    .. "\n\nTHE FIGHT\nKilled on opening night.\n\n"
                    .. "- ROTTING SPIT (~every 17 s): a purple pool, step out.\n"
                    .. "- BOILING SCREAM: damage on the whole raid for 30 s, raid healing.\n"
                    .. "- PEARLS before the pull: 4 pedestals, 1 filled, 3 pearls in the lake (each lasts ~1 min). Fish "
                    .. "packs of ~4 hit hard: pull them off the runners.\n- Phases (ConquestCapped): Husk ~600k > KATHRIS' "
                    .. "ghost ~30 s, all on her > Husk again (+20% damage taken) > Kathris again: at ~40% the fight ends. "
                    .. "She keeps that health for her own fight.\n- REEKING MIASMA (not dispellable): jump in the water to "
                    .. "remove it.\n- VICIOUS BITE: 20 s bleed, tanks swap each bite. ABYSSAL SHIELD: Purge / Dispel Magic "
                    .. "it."),
            }),
            boss("kathris-the-haunted", "Kathris the Haunted", {
                dmg = { "shadow", "adds" },
                map = "Hyjal-kathris-the-haunted",
                o = T("DO THIS\n- She starts at the health you left in the Gharalis fight (~40%): pure damage race.\n- Kick"
                .. " EVERY Shriek (3-5 player rotation, warriors count).\n- Tanks swap after every Shrouding Bolt.\n- "
                .. "SOUL RIP: marked players run to ONE side together; no soul may reach her (stun, AoE).\n\nLAST CHANGES\n"
                .. "NOW (15-16 Dec nerfs): -20% health. Fragmented Soul -80% health (and -20% on 15 Dec): souls die "
                    .. "almost at once. Tortured Mind -30%, 5 targets (was 7). Haunt every 15 s later, Shriek and "
                    .. "Shrouding Bolt 5 s later; Shrouding Bolt lasts 15 s (was 25)."
                    .. "\n\nFIGHT DATA (Ctrl Alt Flex Hyjal PDF, 12 Dec; ConquestCapped 18 Dec)\nStarts at ~40% health, what you left in the "
                    .. "Gharalis fight. < 3 min.\n- SHRIEK every 10-15 s: ~2.3k shadow to the raid, 6 s "
                    .. "spell lockout, curse.\n- SHROUDING BOLT on the tank (lasts 15 s): ~5-6k, next bolt hits that target twice "
                    .. "as hard.\n- HAUNT: raid shadow damage for 5 s. AURA OF FEAR: 3 s fear within 50 yd.\n- SOUL "
                    .. "RIP: marked players leave a puddle and a FRAGMENTED SOUL; waves grow (~5, 8, then 11-12).\n- "
                    .. "SOUL TETHER: for 30 s souls walk to her; each arrival puts MALADY on the raid (625/s, stacks "
                    .. "to 10) and buffs her.\n\nTACTICS\nPreparation: 2 tanks, a 3-5 player kick rotation, Fear Ward "
                    .. "/ Tremor Totem / Berserker Rage, stuns (paladins: Hammer of Justice, Holy Wrath).\n- Kick "
                    .. "every Shriek. Tanks swap after each Shrouding Bolt.\n- Soul Rip players run out to one side "
                    .. "together, then leave their puddle.\n- Soul Tether: stun, gather and AoE the souls; none may "
                    .. "arrive.\n- Kill her before or right at the third soul wave."),
            }),
            boss("anara-chillwind", "Anara Chillwind", {
                dmg = { "arcane", "fire" },
                map = "Hyjal-anara-chillwind",
                o = T("DO THIS\n- The raid moves slowly counterclockwise together. Never drag her off the round platform "
                .. "(reset).\n- LUNAR/UMBRAL MARK: walk to the outer edge, THEN get dispelled. Umbral voids pull and "
                .. "kill: 20 yd from everyone, never walk through old ones.\n- Tank with the fire debuff walks out "
                .. "before it explodes (10 yd); the other tank taunts.\n- SINGULARITY (late, Umbral phase): run outward "
                .. "at the START of the cast.\n\nLAST CHANGES\n"
                .. "NOW (15-17 Dec hotfixes): resets when the raid leaves the area (17 Dec). -10% health, -15% melee. Lunar Mark 3 targets (was 6; 4 since 15 Dec), "
                    .. "Lunar Fire -13%. Lunar and Umbral Expulsion -20%, radius 10 yd (was 20). Starfall -30%, Lunar "
                    .. "Bombardment -25%, Umbral Mark -30%, Lunar Venting -25%. Singularity ticks every 1 s (was 0.5)."
                    .. "\n\nTHE FIGHT\nA priestess (Southern Peaks). Lunar and Umbral phases. 2 tanks, dispels are essential.\n\n"
                    .. "- LUNAR / UMBRAL MARK: the marked player steps out, gets dispelled, comes back. A star (slows) "
                    .. "or a BLACK HOLE (death on contact, stays all fight) is left there: drop it far from the raid.\n"
                    .. "- A fire debuff on the tank (~every 31 s, 20 s) explodes at the end or when dispelled: the tank "
                    .. "steps out first. Tank swap.\n"
                    .. "- SINGULARITY (late, Umbral phase): 2 s cast then 15 s pull, falling in = death: run outward at the "
                    .. "START.\n- LUNAR CASCADE (~55%): ~1.2k to all + knockback, then the Umbral phase: top everyone "
                    .. "first.\n- ASTRAL BULWARK: absorbs physical damage up to 1 min: casters keep casting.\n- Move the "
                    .. "raid slowly counterclockwise; drop marks at the outer edge; Umbral voids pull and kill: never walk "
                    .. "through old ones."),
            }),
            boss("elder-minderel", "Elder Minderel", {
                dmg = { "arcane", "nature", "adds" },
                map = "Hyjal-elder-minderel",
                o = T("DO THIS\n- Phase 1 = healing check: heal the friendly bear Ala'ro to full. Do NOT hit Minderel (99% "
                .. "less, reflects).\n- Druids of the Claw (bears) first, chain-stunned. Then one Huntress at a time, on"
                .. " separate tanks.\n- Ranged kill the Talon druids on the ice platforms. Never pull adds into the "
                .. "water (reset).\n- Phase 2: never stand in his facing (CYCLONE). Burst during CRYSTALLIZE (+25% fire "
                .. "taken).\n\nLAST CHANGES\n"
                .. "NOW (15-17 Dec hotfixes): the fight starts when Ala'ro is healed (17 Dec). Minderel and Ala'ro -20% health, Minderel -12% melee. Moonfire -20% hit "
                    .. "(~1.6k), -35% over time. Enfeeble -35% (~2.3k). Wither and Bloom 4 targets (was 5). Cyclones "
                    .. "every 20 s later, Prismatic Afflictions 15 s later. Huntresses -20% health and melee, Glaives "
                    .. "jump to 2 (was 4). LUCENT BEAM: first hit +15% but -40% over time and 15 s rarer. Sentinels -40%"
                    .. " damage, Druids of the Claw -40% health. Stuck adds now teleport to players."
                    .. "\n\nFIGHT DATA (Ctrl Alt Flex Hyjal PDF, 12 Dec)\nHealth unknown. ~5 min, nearly 2 of them healing "
                    .. "Ala'ro.\n- Phase 1: ALA'RO starts badly hurt and is drained. Until Ala'ro is full, Minderel "
                    .. "takes 99% less damage (THORNS AURA). Add waves all fight: Sentinels, Druids of the Talon, "
                    .. "DRUIDS OF THE CLAW (bears that go Berserk), Huntresses Aelandra and Sylandris (LUNAR RAGE "
                    .. "channel).\n- Phase 2: CRYSTALLIZE: he is frozen 10 s, +25% fire damage taken. CYCLONE along "
                    .. "his facing: 6 s stun, -75% healing. MOONFIRE ~1.6k + ticks. FAERIE FIRE on the tank. ENFEEBLE "
                    .. "curse (after 10 s: ~2.3k, -25% damage). BLOOM poison (18k over 30 s). WITHER "
                    .. "disease.\n\nTACTICS\nPreparation: 3 tanks, decurse, cure poison and disease, stuns and "
                    .. "slows.\n- Phase 1 is a healing check: healers bring Ala'ro to full fast. Do not hit Minderel. "
                    .. "Bears first, always; chain stuns on them. One Huntress at a time; melee leave her during Lunar "
                    .. "Rage.\n- Phase 2: tanks swap on Faerie Fire. Decurse Enfeeble within 10 s, cure Bloom at once. "
                    .. "Never stand in his facing (Cyclone). Burst on every Crystallize (fire mages)."),
            }),
            boss("tracker-stillwind", "Tracker Stillwind", {
                dmg = { "melee", "frost" },
                map = "Hyjal-tracker-stillwind",
                o = T("DO THIS\n- Open plateau, no walls: pushed off = dead. Boss in the middle.\n- Trap under you: walk "
                .. "away (outward) before it arms in 3 s. Never step on ice.\n- HOWLING WIND: stop attacking, regroup in"
                .. " the middle, walk against the wind.\n- Stand close to him: the Multi-Shot cone is narrow up "
                .. "close.\n\nLAST CHANGES\n"
                .. "NOW (15-16 Dec nerfs): -30% health, -15% melee. NO MORE Thrash or Biting Chill. Serrated Barb 5 "
                    .. "targets (was 6), first one 5 s later, then every 15 s later; ~1.7k hit then ~0.8k ticks (scaled "
                    .. "from the notes). Multi-Shot -30%."
                    .. "\n\nFIGHT DATA (Ctrl Alt Flex Hyjal PDF, 12 Dec)\nOne phase on a plateau. Health unknown. ~3.5 "
                    .. "min.\n- MULTI-SHOT: he turns to a player, 4 s cone of ~1.5k/s.\n- FREEZING ARROW: traps under "
                    .. "several players, armed after 3 s: 6 s freeze, ~2k frost, an ice patch that stays all fight.\n- "
                    .. "HOWLING WIND (3 s cast, \"The winds call to me!\"): light push, then hard push; off the "
                    .. "plateau = dead. He is immune.\n- SERRATED BARB: ~1.7k then ~0.8k every 3 s for 15 s. PIERCE "
                    .. "ARMOR: tank -75% armor 15 s. (Biting Chill removed 16 Dec.)\n\nTACTICS\nPreparation: 2 tanks.\n- "
                    .. "Keep him in the middle. Stand close: the cone is narrow near him; step sideways out of it.\n- "
                    .. "Walk away from your trap before it arms; never step on ice. Call new traps.\n- Howling Wind: "
                    .. "regroup in the middle, walk against the wind, stop attacking.\n- Tanks swap on Pierce Armor. "
                    .. "Heal Serrated Barb first.\n- The ice slowly fills the plateau: save cooldowns for the last 20%."),
            }),
            boss("council-of-thorns", "Council of Thorns", {
                dmg = { "nature", "adds" },
                map = "Hyjal-council-of-thorns",
                o = T("DO THIS\n- 4 tanks, one per druid, all druids 20+ yd apart (they buff each other).\n- Elder "
                .. "Sendariel stays on his side with his tank, 2 healers, a few ranged. The other 3 go up the ramp, out "
                .. "of his 40 yd Hurricane.\n- Kick EVERY Tranquility (Baelin Ashleaf).\n- Shared health (~2.5M per "
                .. "ConquestCapped): skull target, DoTs on all, swap off Barkskin.\n\nLAST CHANGES\n"
                .. "NOW (15-17 Dec hotfixes): resets when the raid leaves the area (17 Dec). Druids -15% health, Treants -50% health. Hurricane -40%, ticks every 3 s,"
                    .. " 15 s rarer, slow halved. Force of Nature 10 s rarer. Dire Cat Form: -50% damage done. Maul and "
                    .. "Starsurge -25%. Mass Insect Swarm -20%, 5 targets (was 10). Empowering Roar +5% (was +10%). "
                    .. "WARNING: Lady Starsong's Astral Influence, Starsurge and Arcane Wrath can't be dodged by "
                    .. "breaking line of sight any more."
                    .. "\n\nFIGHT DATA (Ctrl Alt Flex Hyjal PDF, 12 Dec)\nFour druids, one phase, ~4-5 min. Shared health "
                    .. "pool: yes per ConquestCapped (~2.5M, 18 Dec); Naowh's early kill showed them dying one by one. "
                    .. "Sendariel stays on his side, the other 3 go up the ramp.\n- ELDER SENDARIEL: HURRICANE from 40 yd (30 s storm, ~0.8k every 3 s, 25% slow); aura: "
                    .. "-15% healing within 20 yd.\n- LADY STARSONG: aura: much lower arcane/nature resist and +25% "
                    .. "arcane/nature damage taken within 20 yd.\n- Druids within 20 yd of each other buff each other. "
                    .. "BARKSKIN: one druid -75% damage 30 s.\n- TRANQUILITY: the healer druid heals the council a "
                    .. "lot. BERSERK: the melee druid +150% attack speed.\n- ENFEEBLE curse (10 s timer), BLOOM "
                    .. "poison. Treant groups all fight.\n\nTACTICS\nPreparation: 4 tanks, a kick rotation, decurse, "
                    .. "cure poison, nature resistance.\n- Each tank holds one druid at its spot, all druids 20+ yd "
                    .. "apart.\n- Kick EVERY Tranquility. DPS on the skull target, swap off Barkskin.\n- Raid stays "
                    .. "40+ yd from Sendariel, run out of Hurricane. Stay out of Starsong's 20 yd.\n- Decurse Enfeeble "
                    .. "within 10 s, cure Bloom. Tanks collect Treants for cleave.\n- Control first, damage second."),
            }),
            boss("nythus-the-dreambound", "Nythus the Dreambound", {
                dmg = { "nature", "adds" },
                map = "Hyjal-nythus-the-dreambound",
                o = T("DO THIS\n- Talk to him to start. Tank him at the side, breath into the wall, swap every 2 stacks.\n-"
                .. " Raid in groups of 2-3 with WIDE gaps (Emerald Lightning jumps and grows).\n- Assigned players kill "
                .. "each CRUSHING BRAMBLE fast (25 s or the trapped player dies; no stuns).\n- When UNSTABLE DREAM ends "
                .. "he is stunned ~10 s and takes DOUBLE damage: every cooldown, potion, trinket.\n\nLAST CHANGES\n"
                .. "NOW (15-17 Dec hotfixes): -20% health, -25% melee. Rootbound Agony and Emerald Lightning -40%. "
                    .. "Crushing Brambles -30% health, can't be stunned; their damage is back to the old value (17 Dec: "
                    .. "Blizzard removed the 16 Dec damage change that made them hit harder). Crushing Embrace cast 25 s "
                    .. "(was 20)."
                    .. "\n\nFIGHT DATA (Ctrl Alt Flex Hyjal PDF, 12 Dec)\nFriendly until someone talks to him. ~4-5 min.\n- BREATH OF DECAY: "
                    .. "frontal on the tank, stacking debuff.\n- EMERALD LIGHTNING: chain lightning, stronger with "
                    .. "each jump.\n- CRUSHING BRAMBLES: adds that trap a player; if the cast ends, that player dies. "
                    .. "Stuns no longer work on them (16 Dec).\n- UNSTABLE DREAM at full energy: wings, heavy raid damage; players "
                    .. "get big mana regen and haste but take ~15% more damage.\n- When the Dream ends: stunned ~10 s, "
                    .. "takes DOUBLE damage. Often only one Dream per kill.\n- Game files also list MARKED FOR "
                    .. "DETONATION (a marked player explodes).\n\nTACTICS\nPreparation: 2 tanks.\n- Breath "
                    .. "toward the wall, tanks swap every 2 stacks.\n- Raid in small groups of 2-3 with wide gaps; "
                    .. "never run between groups.\n- Assigned players kill each bramble as it spawns (no stuns "
                    .. "since 16 Dec).\n- Dream: healers spend freely. When it ends: every cooldown, potion and trinket, free "
                    .. "trapped players.\n- Since 16 Dec brambles can't be stunned: kill them fast."),
            }),
            boss("the-wild-king", "The Wild King", {
                dmg = { "nature", "melee", "adds" },
                map = "Hyjal-the-wild-king",
                o = T("DO THIS\n- Two tanks swap on every Dire Laceration (-50% healing taken).\n- Spider: SILKEN TOMBS on "
                .. "~5 players: AoE them free (Dense Dynamite, sappers). Spirits: kill before they reach their "
                .. "target.\n- Phase 3 at 45%: main tank away from the raid (Chain Lightning), drag him OUT of green "
                .. "ASSIMILATION pools (they heal him).\n- Shamans: Tremor, Grounding and Nature Resistance "
                .. "totems.\n\nLAST CHANGES\n"
                .. "NOW (15-17 Dec hotfixes): -40% health (~2.4 million, confirmed by Blizzard 17 Dec), -30% melee. Dreamfall"
                    .. " -60% (and -15% on 15 Dec). Dire Laceration -35% hit, -40% over time. Silken Tombs -30% health. "
                    .. "Malignancy -20%. Wild Spirits -25% health, Detonate -50%."
                    .. "\n\nTHE FIGHT\nValdrus Blackthorne, the last boss. About 5-6 min for a trained raid since the nerfs. Source: conquestcapped.com "
                    .. "guide (updated 18 Dec 2026, after the nerfs).\n\n"
                    .. "- PHASE 1, animal forms: Spider wraps ~5 players in SILKEN TOMBS (stack, AoE them free). Thunder "
                    .. "Lizard CHARGES a random player (spread). Raven FEARS 4-5 players. DIRE LACERATION on the tank all "
                    .. "fight: 2 tanks swap. DREAMFALL (3 s cast) hits the raid.\n"
                    .. "- PHASE 2: CONVOKE THE SPIRITS summons spirits that chase a player and explode (20 yd) on contact. "
                    .. "Kill them first; chased players run through the boss so the raid cleaves them.\n"
                    .. "- PHASE 3, WILD FORM at 45%: fears and spirits go on. ASSIMILATION pools heal him: keep him out. "
                    .. "Chain Lightning on the tank, dispel the poison. Use damage cooldowns here.\n"
                    .. "- Bring shamans: Tremor Totem (fears), Grounding Totem, Nature Resistance Totem.\n"
                    .. "- Health: ~4 million at launch, ~2.4 million since 16 Dec (Wowhead logs)."),
                g = T("2 tanks. Nature resistance helps."),
            }),
        },
    },
    {
        id = "onyxias-lair", kind = "raid", size = 40, level = "60", unverified = UNVERIFIED,
        name = T("Onyxia's Lair"),
        where = T("Dustwallow Marsh (52, 77)"),
        o = T("40 players, level 60, one boss in three phases. Every raider needs the Drakefire Amulet in their bags "
            .. "(faction attunement chain, not account-wide)."),
        entrances = {
            { zone = "Dustwallow Marsh", way = "52, 77", text = "Wyrmbog, south of Theramore. Before her: four "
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
                o = T("NOW (15-16 Dec nerfs): Onyxia -33% health (~4 million). Onyxian Lair Guards and Whelps -30% "
                    .. "health (Guards ~350k)."
                    .. "\n\nFIGHT DATA (Forever, 13 Dec 2026; game files 1.60.1 + first-kill logs)\n"
                    .. "- Onyxia: about 6 MILLION health at launch (6x Classic), about 4 MILLION since the 16 Dec "
                    .. "hotfix (-33%). "
                    .. "Wowhead's 1.1 million looks wrong. Plan for a long fight. No fire immunity. She CAN be "
                    .. "taunted (not in Classic). Melee hits tanks for 5k+, wider cleave than Classic.\n"
                    .. "- BERSERK at 10 min (game files and raid leaders). Xaryu's raid passed 10 min with no Berserk "
                    .. "and the Lair Guards not coming back: Reddit calls it a bug, do not count on it. World first: "
                    .. "7:02.\n"
                    .. "- PHASE 1, 100% to 65%, ground. FLAME BREATH 2 s cast, ~5-6k fire, front cone 45 yd. WING "
                    .. "BUFFET ~3-4.7k + knockback, front 20 yd. TAIL SWEEP behind, 30 yd. CLEAVE up to 10 in front. "
                    .. "KNOCK AWAY: tank loses 25% threat.\n"
                    .. "- PHASE 2, 65% to 40%, flying. WHELPS: a big pack from both egg caves at takeoff, then small "
                    .. "packs, each lives 2 min (health unknown). NEW: ONYXIAN LAIR GUARDS, elite, "
                    .. "~350k health since 16 Dec (was ~500k): "
                    .. "BLAST NOVA (5 s cast, ~3.1k fire within 12 yd) and IGNITE WEAPON (10 s, every swing splashes "
                    .. "~2.5k fire within 5 yd of the tank). FIREBALL 3 s cast, ~2.7-3k fire, 8 yd splash, aimed at "
                    .. "red circles: a third of all damage taken in the world-first kill. DEEP BREATH 5 s cast, a fire "
                    .. "lane across the room, now about one per air phase.\n"
                    .. "- PHASE 3, 40% to death, ground. BELLOWING ROAR 1.5 s cast, 4 s fear, 35 yd, about every 15 s. "
                    .. "After each roar LAVA ERUPTS from the cracks: ~3.8k fire within 10 yd.\n"
                    .. "- A kill gives 1 Legacy Point.\n\n"
                    .. "TACTICS\n"
                    .. "Preparation: every raider has the Drakefire Amulet in their bags. Tanks stack fire resistance "
                    .. "(Amulet worn +15). 2 Greater Fire Protection Potions each (2 min in Forever): one at phase 2, "
                    .. "one at phase 3. Flasks and food (heal 25% more since the 1 Dec hotfix). Group: 3 tanks (Onyxia, "
                    .. "whelps, Lair Guards), 8-12 healers, mostly ranged DPS with AoE. A shaman in the main tank's "
                    .. "group (Tremor Totem), priests rotate Fear Ward (3 min cooldown in Forever), warriors save "
                    .. "Berserker Rage for the roar.\n\n"
                    .. "Phase 1: the main tank goes in alone, turns her to the back wall, back to the wall. The raid "
                    .. "waits, then stands on her flanks. DPS stay below the tank's threat (Knock Away).\n"
                    .. "Phase 2: off-tanks hold whelps at the cave mouths, AoE them. One tank takes each Lair Guard "
                    .. "away from the raid; melee out of the Blast Nova (12 yd) and away from the tank while Ignite "
                    .. "Weapon is up. Everyone out of red circles (Fireball) and spread. One player calls Deep Breath. "
                    .. "Stop damage at 41-44% so the tank is ready when she lands.\n"
                    .. "Phase 3: the tank picks her up with cooldowns, DPS wait a few seconds. Fear Ward before roars, "
                    .. "stand between the cracks, top everyone up between roars (every ~15 s). Finish before 10 min (Berserk).\n"
                    .. "Taunt warning: a taunt in phase 1 turns her; never taunt while the raid is in front of her.\n\n"
                    .. "Sources: Umbral Market Onyxia page (game files, kill logs), Ctrl Alt Flex Onyxia guide video "
                    .. "(11 Dec), Kami Labs article and video (10 Dec), timesaver.gg, Warcraft Tavern."),
                g = T("Tanks: fire resistance. The Drakefire Amulet, worn, gives +15 fire resistance. Others: do not "
                    .. "give up much damage or healing for resistance."),
                c = T("Greater Fire Protection Potion x2 (2 min in Forever). Usual flasks and food."),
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
