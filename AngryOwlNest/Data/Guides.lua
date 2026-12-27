----------------------------------------------------------------------
-- Angry Owl Nest - Built-in guide data (Encyclopedia > Guides)
--
-- What ships with the add-on: each instance with its facts, its bosses, and
-- the few strategies we can stand behind. The guild completes and corrects
-- it in game (Modules/Guides.lua): officers write, members propose.
--
-- The raid text was checked boss by boss on 24 December 2026 and again on 27 December, in our own
-- words: docs/raids/*.md lists the sources (Blizzard hotfixes, kill logs,
-- spell data). Boss facts adapted from Classic WoW Forever (classicwowforever.com/boss-guides/), CC BY 4.0
-- (creativecommons.org/licenses/by/4.0/). The text is marked unverified and shown with a warning until
-- officers confirm or replace it in game.
-- A boss card = DO THIS (4 lines of at most 120 letters: the ready-check briefing shows
-- them), LAST CHANGES, FIGHT DATA, TACTICS. "Not sure:" = the sources disagree.
-- Text: { en = ... } (the add-on is English only). Ids are slugs; a boss page is "instance/boss".
----------------------------------------------------------------------
local _, ns = ...

-- Boss pages: { o = text, g = gear, c = consumables }, each { en }.
-- t.dmg: what hurts (Guides.DAMAGE keys: frost, fire, arcane, nature, poison, shadow, holy, melee,
-- adds, charm, unknown), read from the ability names: shown as game icons. t.door: behind the locked door.
-- t.map: own top-view positions drawing, Media/Maps/<map>.tga (tools/make_raid_maps.py), shown in a POSITIONS card.
-- t.facts: { tanks, healers, kill time, enrage } for the tiles of the head box, false = no source gives it.
-- They repeat the text of the card (tests/run.lua checks the times).
local function boss(id, name, t) return { id = id, name = name, o = t, dmg = t.dmg, door = t.door, map = t.map, facts = t.facts } end
local function T(en) return { en = en } end
-- Text marked "unverified": shown with a warning in the page (date of the notes).
local UNVERIFIED = "2026-12-27"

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
                o = T("DO THIS\n"
                    .. "- One phase, a loop of ~50 s. Kill him fast (~2 minutes): every loop leaves one more ice field.\n"
                    .. "- Everyone 5-8 yd apart: Stalagmite Upheaval bursts on 2 players every 10 s.\n"
                    .. "- FRIGID SQUALL pulls you in: run 20+ yd out, and come back only AFTER you saw FURIOUS SMASH land.\n"
                    .. "- Tank with the back to the wall. After each Smash, walk him 20-30 yd along the wall, out of the "
                    .. "ice.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): About 14% less health and 10% less melee. Stalagmite Upheaval -10% (twice: "
                    .. "15 and 16 Dec), Blizzard -20%. Same tactics, more room for mistakes.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Health: ~533,000.\n"
                    .. "- RIME SLAM: tank, first 0:08, every 10 s, ~2.2-2.6k frost. BITTER COLD: each normal hit adds a "
                    .. "stack, +2% damage from Rime Slam per stack. It never falls off, not even with Divine Shield.\n"
                    .. "- STALAGMITE UPHEAVAL: first 0:12, every 10 s, 2 players, 5 yd, ~1.7k.\n"
                    .. "- SNOWLDER TOSS: first 0:16, every 24 s, ~3-3.5k and a knockback. He turns to the target first.\n"
                    .. "- FRIGID SQUALL: first ~0:40, every ~51 s. Pulls the raid in for 10 s, with BLIZZARD (~550 every 2 "
                    .. "s).\n"
                    .. "- FURIOUS SMASH: right after the Squall, 20 yd, ~2.5-3k. Leaves an ice field of 20 yd that stays "
                    .. "(~1.3k every 2 s).\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks, 2 healers, 6 DPS: swap at the first Smash (~10 stacks), again before 15. Under 2 "
                    .. "minutes, 1 tank is enough.\n"
                    .. "- He turns to you: walk 6 yd sideways, the snowball misses.\n"
                    .. "- Most deaths: running out of the Squall too late. Start running before the 10 s end.\n"
                    .. "- First kill the elementals along the walls, or people back into them.\n"
                    .. "- Frost Resistance Aura or Totem for the raid. Nothing to interrupt or dispel.\n"
                    .. "- Best moment for damage cooldowns: right after the first Smash, nobody has to move.\n"
                    .. "- Come back spread out, not in one clump: the next stalagmite follows at once.\n"
                    .. "- No enrage seen, even in fights of over 8 minutes."),
                g = T("1 tank if he dies in under 2 minutes, else 2. 2-3 healers."),
            }),
            boss("elder-tangleclaw", "Elder Tangleclaw", {
                dmg = { "nature", "fire", "frost", "adds" },
                map = "Barrow-elder-tangleclaw", facts = { "1", "2", false, false },
                o = T("DO THIS\n"
                    .. "- 2 random TOTEMS every ~46 s: everyone hits them at once. Fire > Wind > Water > Earth.\n"
                    .. "- Ranged and healers spread out (5 yd at least, 12 if there is room): Chain Lightning jumps.\n"
                    .. "- Someone in a water bubble: ranged break the BUBBLE at once, healers and tank first.\n"
                    .. "- Clear the second pair BEFORE 30%: at 30% all 4 totems come, old ones healed to full. Keep "
                    .. "cooldowns for it.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): Boss -10% health, -20% melee. Totems and Crushing Waters -20% health, "
                    .. "Crushing Waters -25% damage. Chain Lightning -20%, Flame Nova -9%, Raging Rumblers -20% melee. "
                    .. "Reset bug fixed (15 Dec).\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- TOTEMS: first pair 0:14, then every ~46 s, ~19,500 health each. Area damage, DoTs and bleeds do "
                    .. "nothing to them.\n"
                    .. "- Fire: FLAME NOVA on the raid every 3 s, ~510, +20% each time.\n"
                    .. "- Water: CRUSHING WATERS puts a new player in a bubble every 12 s (~500 every 1.5-2 s). The bubble "
                    .. "(~3,500 health) stays after the totem dies.\n"
                    .. "- Wind: each boss hit makes him 10% faster. Earth: 4 RAGING RUMBLERS, then 1 more every 5 s.\n"
                    .. "- CHAIN LIGHTNING: first 0:06, every 14 s, 3 s cast, ~1.6-1.95k. Can't be interrupted.\n"
                    .. "- 30%, TOTEMIC RESURGENCE: all four totems. The next pair comes about 1 minute later.\n\n"
                    .. "TACTICS\n"
                    .. "- 1 tank, 2 healers, 7 DPS with direct damage (a shadow priest or a DoT warlock is weak here). The "
                    .. "tank picks up the Rumblers and uses a cooldown while the Wind totem lives.\n"
                    .. "- Just before 30%: finish a half-dead Fire or Wind totem, but don't start on a fresh pair.\n"
                    .. "- About 7 wipes in 10 came after 30%: that is where potions and cooldowns go.\n"
                    .. "- Not sure: Wind or Water second. Two guides of three say Wind (the tank lives), Umbral says Water "
                    .. "(fewer bubbles).\n"
                    .. "- Not sure: the lightning jumps 12 yd in the logs (Umbral), 5 yd in the two other guides."),
            }),
            boss("khalith-the-dreadspinner", "Khalith the Dreadspinner", {
                dmg = { "poison", "melee" },
                map = "Barrow-khalith-the-dreadspinner", facts = { "1", "2", "2:30-3:30", "If one dies" },
                o = T("DO THIS\n"
                    .. "- Tank only the big spider, BROODWEAVER ARRAX. Keep it still, in the middle.\n"
                    .. "- KHALITH can't be tanked: slow her all fight. Chased? Run small circles around ARRAX, never along "
                    .. "the walls.\n"
                    .. "- About 60% of the damage on Arrax. Both die within 10 s of each other. If one is first: ARRAX.\n"
                    .. "- Cure the raid poison (Ruinous Blight). Tank cooldown on every DREADFUL PIERCE.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): Khalith and Arrax -10% health. Arrax -30% melee, Dreadful Pierce -30%. "
                    .. "Khalith moves slower (easier kiting). Ruinous Blight -15% first hit, -25% over time.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Health: Arrax ~463,000, Khalith ~309,000. In the logs each spider has her OWN health.\n"
                    .. "- When one dies, the other goes berserk ~10 s later: +150% speed, +500 damage per hit. Nobody "
                    .. "outruns a berserk Khalith.\n"
                    .. "- FIXATE: Khalith picks a new player every 21 s (the tank too) and chases for 20 s. Caught = "
                    .. "stunned, then wrapped in a web (COILED GALLOWS), dead in ~15 s if nobody breaks it.\n"
                    .. "- DREADFUL PIERCE: tank, first 0:11, every ~15 s, 2 s cast, ~6.6-7.8k before armor (~2.3k on a "
                    .. "tank).\n"
                    .. "- RUINOUS BLIGHT: whole raid, first 0:20, every 25 s, ~1.6-1.9k + ~250 every 3 s for 15 s "
                    .. "(poison).\n\n"
                    .. "TACTICS\n"
                    .. "- 1 tank, 2 healers, 7 DPS. Kill time ~2:30-3:30.\n"
                    .. "- Slows: one player has the job, plus a backup. Crippling Poison, Frost Shock, Earthbind Totem, "
                    .. "Hamstring. The white webs along the walls slow you by 30%.\n"
                    .. "- When a chase ends, don't stand next to her: the next one starts 1 s later.\n"
                    .. "- Watch both health bars and move damage from one to the other at the end.\n"
                    .. "- They don't share health: in one wipe Arrax died with Khalith still at 74%.\n"
                    .. "- Kill the Fungal Abominations near the cave first: their spores heal.\n"
                    .. "- Pierce and Blight can land together: biggest tank cooldown there.\n"
                    .. "- Everyone who can cure poison helps, DPS too. Others: Poison Cleansing Totem."),
                c = T("Nature Protection Potions."),
            }),
            boss("well-of-sorrow", "Well of Sorrow", {
                dmg = { "frost", "adds", "melee" },
                map = "Barrow-well-of-sorrow", facts = { "1", "2", "2-4 min", "5:00" },
                o = T("DO THIS\n"
                    .. "- Always someone in melee (the tank): if not, VIOLENT SWELL kills the raid.\n"
                    .. "- POWER OVERWHELMING on you: stay 8 yd from everyone and spam your costly spells.\n"
                    .. "- Kill the 3 TEARS one at a time, 10 yd apart. Each leaves a green pool: 1 carrier per pool clears "
                    .. "the stacks.\n"
                    .. "- Clear at 15-20 stacks (30 kills you). Under 25%, burn without clearing if healers have mana. "
                    .. "ENRAGE 5:00.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): ENRAGE at 5:00 (was 4:00). Corrupted Tears -10% health. Merciless Flood "
                    .. "-25%, Power Overwhelming -25% (and -10% on 15 Dec). 14 Dec: Clearcasting and Power Overwhelming "
                    .. "work together again.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Health: ~842,000, each Tear ~10,000. One loop, he never moves. Kill time ~2 to 4 min.\n"
                    .. "- POWER OVERWHELMING: first ~0:12, every 30 s on 3 new players. 1 stack every 3 s: free spells, +3% "
                    .. "haste, ~28 frost per stack to you and everyone within 8 yd.\n"
                    .. "- MERCILESS FLOOD: whole raid, first 0:23, every 28 s, 2 s cast, ~1.1-1.4k.\n"
                    .. "- HYDRAULIC PRESS: tank, first 0:18, every 18 s, ~2.8-3.35k.\n"
                    .. "- CORRUPTED TEARS: 3 adds, first 0:30, every 40 s.\n"
                    .. "- VIOLENT SWELL: only when nobody is in melee, ~940 to all, several times per second.\n"
                    .. "- ENRAGE: 5:00, +150% speed, +500 damage per hit.\n\n"
                    .. "TACTICS\n"
                    .. "- The green pool is the fix, not a danger: stand in it and all your stacks are gone.\n"
                    .. "- 1 tank, 2 healers, 7 DPS. One healer watches the stacks and calls who clears (\"R1 to P1\"), "
                    .. "healers first. The tank clears around 18-20 stacks.\n"
                    .. "- The tank taunts the Tears, melee stay on the Well meanwhile. One DPS who can taunt (warrior, "
                    .. "feral druid) helps. Two Tears dead on the same spot = one pool lost.\n"
                    .. "- Raid full before each Flood, tank full before each Press.\n"
                    .. "- Frost Resistance Aura or Totem: about 80% of the damage is frost.\n"
                    .. "- Kill the fungal monsters around the pool first: they join the fight and heal.\n"
                    .. "- Not sure: after a pool, two guides of three say 30 s without new stacks. Umbral saw players get "
                    .. "them again right away.\n"
                    .. "- Not sure: do rage and energy abilities become free too? The spell text says yes, ConquestCapped "
                    .. "says no. Try it on your first one."),
                g = T("1 tank, 2 healers, 7 DPS (no tank swap)."),
                c = T("Frost resistance helps everyone. Tank: Greater Frost Protection Potion, Flask of the Titans. "
                    .. "Healers: mana potions, runes. DPS: best flask and potions."),
            }),
            boss("amethrax", "Amethrax", {
                dmg = { "arcane", "melee" },
                map = "Barrow-amethrax", facts = { "2", "2", "2:15-4 min", false },
                o = T("DO THIS\n"
                    .. "- Boss at the wall, raid behind him on the INNER side. After each big crystal, walk him 25-40 yd "
                    .. "along the wall.\n"
                    .. "- TWO crystals per minute (0:30 and 1:00). They stay and burn everyone within 25 yd: never fight "
                    .. "near one.\n"
                    .. "- CRYSTAL BREAKER: only the tank in front. It wipes threat: the other tank taunts and runs to the "
                    .. "wall.\n"
                    .. "- Raid full before each GEODE PULSE. Never stand next to a purple gem.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): -20% health, -20% melee. Jagged Wounds 15 s (was 20). Crystal Breaker -20%, "
                    .. "Geode Pulse -25%, Unstable Amethyst -25% over time.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- The loop, 61 s: GEODE PULSE 0:06 and 0:18 > AMETHYST ATTUNEMENT 0:30 (crystal 1) > CRYSTAL "
                    .. "BREAKER 0:40, 0:50, 1:00 > AMETHYST EXPULSION 1:00 (crystal 2) > again.\n"
                    .. "- UNSTABLE AMETHYST (the crystals): ~480 per second within 25 yd, starts 4 s after they rise, stays "
                    .. "all fight.\n"
                    .. "- CRYSTAL BREAKER: cone, ~6.2-7.4k physical. JAGGED WOUNDS: the next Breaker hurts 50% more, 15 s.\n"
                    .. "- GEODE PULSE: ~840-1,000 + ~130 per second for 5 s.\n"
                    .. "- Around 15%: CRYSTAL REVENANTS come and can't be hurt (ConquestCapped). Ignore them, finish "
                    .. "him.\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks, 2 healers, 6 DPS. Swap on every Breaker: tank 1 takes the 1st and 3rd, tank 2 the 2nd. "
                    .. "Kill time ~2:15-4 min.\n"
                    .. "- Always walk the same way round the room (most go clockwise), so there is free wall left. Pick a "
                    .. "start with a long clean wall.\n"
                    .. "- A slow raid runs out of room: about 2 crystals per minute, each takes 25 yd.\n"
                    .. "- Clear the whole cavern first: a frost giant that joins goes for the healers.\n"
                    .. "- Damage cooldowns from 0:06 to 0:30 of each loop: he stands still and does not punch.\n"
                    .. "- More than half of the first wipes: someone else than the tank stood in the Breaker.\n"
                    .. "- Some kills had 3 Pulses and only 2 Breakers in a loop: watch his cast bar."),
                g = T("2 tanks."),
            }),
            boss("del-lynar-songwood", "Del'lynar Songwood", {
                dmg = { "arcane" }, door = true,
                map = "Barrow-del-lynar-songwood", facts = { "2", "2", false, false },
                o = T("DO THIS\n"
                    .. "- Two fixed groups of 5 (tank, healer, 3 DPS), one on each side of him: group 1 soaks orb 1, group "
                    .. "2 orb 2.\n"
                    .. "- ARCANE ORB: 3 players on the line 5 yd in front of him, the tank last, 15 yd out. Never twice in "
                    .. "30 s.\n"
                    .. "- INEXORABLE ADVANCE: run to the OPPOSITE wall and stay against it until the floor is clear (~15 "
                    .. "s).\n"
                    .. "- Stay 8 yd from his images. Everyone full health before 10%.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): -20% health, -20% melee. Runic Tempest -33% and starts 1.5 s later. Arcane "
                    .. "Orb impact -33%. More time to run after he picks a wall. Encounter-end bug fixed.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Health: ~667,000. The fight ends at 10% (TIME STOP, the raid is stunned 12 s, then it is won).\n"
                    .. "- ARCANE ORB: 0:19 and 0:41, then every minute (1:20, 1:42). 3.5 s cast, 4 charges: each player it "
                    .. "crosses takes one away (~900). Every charge left hits the WHOLE raid for ~1.5k. Nobody in it: ~6k "
                    .. "on all.\n"
                    .. "- ARCANE VULNERABILITY: +500% orb damage for 30 s after you soaked.\n"
                    .. "- ARCANE CASCADE: 4 images jump in at 0:05, 0:27, 1:05. 8 yd, ~1.2-1.4k every 2 s, 21-24 s. They "
                    .. "can't be hurt.\n"
                    .. "- INEXORABLE ADVANCE: 0:47, then every 61 s. Three waves of blasts cross the room (5, 7.5 and 10 s, "
                    .. "~2.7-3.3k, 10 yd) and stop just before the opposite wall. The mana pools stay ~12 s (~650 every 0.5 "
                    .. "s).\n"
                    .. "- RUNIC TEMPEST: a rune on one player, ~370-440 to everyone within 5 yd.\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks, one per group: the second one taunts as each orb lands. Melee group on orb 1, ranged "
                    .. "group on orb 2.\n"
                    .. "- Half of the deaths come from the orb: call the soakers by name.\n"
                    .. "- Wait for him in the middle: he picks any of the 4 walls. You have 10 s to reach the opposite "
                    .. "one.\n"
                    .. "- When the images jump, all move 8 yd the same way.\n"
                    .. "- Pull: wait just inside the door until the first images have landed, then leave them behind you.\n"
                    .. "- The soaking tank walks 15-20 yd straight out through the soakers, so the orb meets him last.\n"
                    .. "- Only one good tank? He can take both orbs with a big cooldown on the second (~5.5k).\n"
                    .. "- A raid marker on each of the 4 walls: the caller names the marker.\n"
                    .. "- Not sure: Umbral says you can ignore Runic Tempest (it pulses once), ConquestCapped says step out "
                    .. "5 yd."),
            }),
            boss("ravus-and-darlissa", "Ravus and Darlissa", {
                dmg = { "charm", "shadow", "melee" }, door = true,
                map = "Barrow-ravus-and-darlissa", facts = { "2", "2-3", "2:30-3 min", false },
                o = T("DO THIS\n"
                    .. "- Bosses 40-55 yd apart, in the two back corners. Within 15 yd they rage and hit 50% faster.\n"
                    .. "- BOMB on you (Out With a Bang): back wall, 15 yd from everyone, then straight back to your spot. "
                    .. "Pool stays.\n"
                    .. "- PRIMAL ATTRACTION charms the player farthest from each boss: one bait outside each boss, never a "
                    .. "tank.\n"
                    .. "- CHARMED player: hit them down to half health before they reach a boss (15 yd = dead). No DoTs.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): BOTH -40% health and -40% melee. Ravish -35%, Passion Nova -20%, Out With a "
                    .. "Bang -30%, charmed players' health buff -25%. Much shorter fight.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Shared health: ~583,000 (ConquestCapped). Kill time ~2:30-3 min.\n"
                    .. "- RAVISH: tank, every ~13 s, ~6-7.5k. No cast bar.\n"
                    .. "- OUT WITH A BANG: first 0:16, every 30 s, explodes after 6 s, ~1.5-1.8k within 10 yd in the logs "
                    .. "(15 in the spell text). The pool burns for ~810-860 per second.\n"
                    .. "- PASSION NOVA: first ~0:18, every 20 s, 30 yd around each boss, ~1-1.2k.\n"
                    .. "- PRIMAL ATTRACTION: first 0:25, every 40 s, one player per boss. The charmed player has ~2.5 times "
                    .. "more health and is free at about half (some logs: 40%). HEARTBREAK: within 10-15 yd of the boss, "
                    .. "dead.\n"
                    .. "- LOVE CRAZED: bosses within 15 yd of each other: +50% attack speed, +300 damage per hit.\n"
                    .. "- 1:45: bombs and charms come together. Keep a stun or two.\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks, no swap. 2 healers, 3 if you wipe. Healers in the middle, a bit toward the door: out of "
                    .. "both Novas.\n"
                    .. "- 40-50 yd apart, only one Nova can reach you.\n"
                    .. "- Each bait stands beside one boss, on the outer side: farthest from the OTHER boss, so a charmed "
                    .. "bait must cross the whole room. Slow or trap them in the middle.\n"
                    .. "- After 2:26 the charm can also take a tank (Umbral): finish before.\n"
                    .. "- The two charm paths cross in the middle: frost trap and slows there, bombs never there.\n"
                    .. "- Line the pools up along the back wall, each touching the last. Wall full: both tanks move toward "
                    .. "the door together, still 40 yd apart.\n"
                    .. "- 6 first deaths in 10 are Heartbreak: everyone switches to the charmed players at once.\n"
                    .. "- Known bug: a player who died charmed and gets a battle resurrection walks to the boss again. "
                    .. "Resurrect someone else.\n"
                    .. "- Shadow Protection (priest) or Shadow Resistance Aura. Raid full at 0:25: Ravish and the charm "
                    .. "come together."),
            }),
            boss("sonya-darkhallow", "Sonya Darkhallow", {
                dmg = { "shadow", "melee" }, door = true,
                map = "Barrow-sonya-darkhallow", facts = { "2", "2-3", "~5 min", "6:30" },
                o = T("DO THIS\n"
                    .. "- Tanks swap on EVERY Shadow Strike (-95% armor). Two tanks are needed.\n"
                    .. "- DARK PHASE at 75%, 50%, 25%: raid stacks on the outer ring. She appears: all run 15 yd the same "
                    .. "way, 3 times.\n"
                    .. "- FAN OF KNIVES: stay 10 yd apart whenever it is light, also during the Avatar.\n"
                    .. "- AVATAR (30 s after the 25% dark phase): every cooldown on it, dead in under 1 min. Then finish "
                    .. "Sonya.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): -20% health, -15% melee. Avatar of Vengeance -20% health (~230k), -25% "
                    .. "melee. Fan of Knives every 5 s later, -20% hit, -25% bleed, smaller. Deepening Shadows -50%. Shadow "
                    .. "Spheres -25% damage (22 Dec, found by players). 18 Dec: nobody stays stuck in combat after the "
                    .. "fight any more.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Health: ~800,000, Avatar of Vengeance ~230,000 (ConquestCapped). ~5 min. BERSERK at 6:30.\n"
                    .. "- SHADOW STRIKE + FORCEFUL KICK: first 0:16, every ~21 s. ~1.7-2k, a knockback, then ~1.1k every 2 "
                    .. "s for 14 s, -95% armor.\n"
                    .. "- FAN OF KNIVES: first 0:21, 10 yd, ~2.1-2.7k + ~1.1k every 3 s for 15 s.\n"
                    .. "- TRAP OF NIGHT: traps on the floor during the dark phase, 6 s root for you and your neighbours. "
                    .. "Purple rune, sometimes hidden in a pillar or a wall: look before you step.\n"
                    .. "- DARK PHASE: 22 s, ~130 shadow per second on all. 3 SHADOW BARRAGES (7, 13 and 19 s in): "
                    .. "~2.9-3.5k, 10 yd, and a pool that stays.\n"
                    .. "- MARK OF THE RAVEN: a statue's beam, every ~26 s. 1 beam after the first dark phase, 2 after the "
                    .. "second, 10-15 s, ~1.7k per second.\n"
                    .. "- AVATAR OF VENGEANCE: 30 s after the third dark phase starts, whatever her health. Sonya takes 99% "
                    .. "less. SHADOW SPHERES: ~550-890 each on the closest players, more and more of them.\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks, 2-3 healers. Tank her on the outer ring, a few steps from the wall, with clean floor "
                    .. "behind.\n"
                    .. "- Beam on you: run away from the group and don't stop, or hide behind a pillar.\n"
                    .. "- 40% of the deaths are Shadow Spheres: a slow Avatar kill is the wipe. Goblin Sapper Charges, "
                    .. "stuns, Shadow Protection.\n"
                    .. "- SPELL MANTLE on the Avatar reflects spells for 3 s: casters wait.\n"
                    .. "- Avatar dead: Sonya is stunned 10 s and takes 15% more damage.\n"
                    .. "- Resurrection often fails in her room: go down the stairs to res and buff.\n"
                    .. "- Hidden boss: resurrect her body to open the way to Umbrinoth.\n"
                    .. "- 3 or 4 markers round the ring: each dark phase starts on the next clean one, always the same way "
                    .. "round.\n"
                    .. "- Avatar: the tank without Sonya takes it and holds it next to her, so both can still swap.\n"
                    .. "- Keep damage cooldowns from 50% on for the Avatar: on Sonya they are wasted while it lives.\n"
                    .. "- Raid full before 75%, 50% and 25%: the dark costs ~3,000 health."),
            }),
            boss("umbrinoth", "Umbrinoth", {
                dmg = { "fire", "shadow", "adds" }, door = true,
                map = "Barrow-umbrinoth", facts = { "1", "3", "From 6:56", "8:34" },
                o = T("DO THIS\n"
                    .. "- INFERNAL SLASH, every ~20 s: at least 5 players in front to share it. All ten, or two groups in "
                    .. "turns.\n"
                    .. "- MARK OF DOOM (curse), mostly the tank or a melee: 5 yd from everyone, THEN a mage or druid "
                    .. "removes it.\n"
                    .. "- MARK OF CHAOS (magic): walk to the agreed wall, dispel there, then leave: an Infernal lands on "
                    .. "the spot.\n"
                    .. "- 20% = all portals again: ignore the adds, every cooldown on him. BERSERK at 8:34.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW: no change. Blizzard did not nerf him on 16 Dec: he is meant as an optional challenge.\n\n"
                    .. "HOW TO GET THERE\n"
                    .. "Hidden 9th boss, optional, not counted by the raid achievement. Kill Sonya Darkhallow, then a "
                    .. "healer resurrects her body. She talks about the Legion prisoner below and a green-lit passage "
                    .. "opens.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Health: ~2.25 million, not nerfed (Blizzard: meant as an optional challenge). 106 guilds had "
                    .. "killed him by 24 Dec, fastest 6:56.\n"
                    .. "- INFERNAL SLASH: first 0:12, every 21 s. The next Slash within 20 s hurts more: +50% if you took "
                    .. "it alone, +5% if ten shared it.\n"
                    .. "- MARKS: first 0:16, every 41 s. Doom kills after 10 s. Chaos: magic on a random player.\n"
                    .. "- RAIN OF CHAOS: first 0:31, every 32 s, whole raid, ~440 every 0.5 s for 6 s. Can't be dodged.\n"
                    .. "- NETHER TEAR: 80% 12 Fel Imps (north), 60% an Enraged Felguard (east), 40% four Felhunters (west), "
                    .. "20% all of them.\n"
                    .. "- PHASE EXPLOSION: an imp at ~5% health blinks a few yards and casts 1.5 s: ~2.6-3.1k within 10 yd. "
                    .. "Interrupt it or run. It is the first cause of wipes. Infernals burn 10 yd around them, ~1.7k every "
                    .. "3 s.\n"
                    .. "- 15%, CAVE IN: 4 s cast, 2 s stun.\n"
                    .. "- He dies: fire bursts within 15 yd of his body. Melee step back.\n\n"
                    .. "TACTICS\n"
                    .. "- 1 tank, 3 healers, 6 DPS. Druid or mage for the curse. Fire Protection Potions.\n"
                    .. "- Two ways to take the Slash. All ten in front (Umbral: the easiest call). Or group 1 = tank, "
                    .. "melee, 1 ranged, group 2 = healers and other ranged, one Slash each (Classic WoW Forever). Decide "
                    .. "before the pull.\n"
                    .. "- Felguard: stun, slow, run around, never tank it (~11.9k per hit, and each hit heals it ~7.8k). "
                    .. "One ranged player leads it. Felhunters heal him: stun all four at once.\n"
                    .. "- First imp wave: one big area burst, away from the raid.\n"
                    .. "- Pace to beat the Berserk: 80% at 1:30, 60% at 3:25, 40% at 5:10, 20% at 6:55.\n"
                    .. "- Loot seen: item level 72 epics. 770 reputation with The Watchers. Needed for the Quel'Shalla "
                    .. "quest (wear the Darkened Glaive).\n"
                    .. "- All Infernals along one wall: 8 to 10 of them in a kill. The dispeller must reach that wall (30 "
                    .. "yd).\n"
                    .. "- Hunters and warlocks: a player reported Mark of Chaos on pets (20 Dec). It happens to you? "
                    .. "Dismiss the pet before the pull.\n"
                    .. "- Fire Resistance Aura or Totem helps against the rain, not against the Slash. Potion of Demon "
                    .. "Slaying: all are demons.\n"
                    .. "- Quel'Shalla: take the quest and equip the Darkened Glaive before the pull. Nobody has reported "
                    .. "finishing it yet."),
                g = T("1 tank, 3 healers, 6 DPS."),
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
                o = T("DO THIS\n"
                    .. "- Boss at the platform edge, facing OUT: Wild Slash hits only the tank.\n"
                    .. "- Dispel the 5 ENTANGLING ROOTS at once: HEAVEN'S WRATH comes 3 s later. Marked players first.\n"
                    .. "- HEAVEN'S WRATH on you (3 players): run to the edge, alone, 10 yd from everyone. No dispel.\n"
                    .. "- Off-tank brings every Treant wave to the boss: the raid cleaves both.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): Health unchanged. -30% melee, Thorns Aura -40% (and -15% on 15 Dec), "
                    .. "Heaven's Wrath -25%, Wild Slash -25%, Treants -20% melee.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Kill time ~2:20-3 min. The loop is 61 s.\n"
                    .. "- FORCE OF NATURE: 7 treants, first 0:20.\n"
                    .. "- ENTANGLING ROOTS: 5 players, first ~0:47 (magic).\n"
                    .. "- HEAVEN'S WRATH: 3 players, first ~0:51, explodes ~6 s later, ~2.2-2.5k within 10 yd.\n"
                    .. "- WILD SLASH: first 0:13, every 21 s, 15 yd cone, ~4.5-5.4k.\n"
                    .. "- THORNS: ~75-80 back per melee hit.\n\n"
                    .. "TACTICS\n"
                    .. "- 2-3 tanks (boss + treants), 4-5 healers. Only priests and paladins can dispel the roots.\n"
                    .. "- Marked boss tank: step back 8 yd, the raid is behind the boss.\n"
                    .. "- Around 10%, all on the boss: the treants vanish when he dies.\n"
                    .. "- Nobody hits him before the tank has turned him at the edge.\n"
                    .. "- 3 or 4 markers around the edge, so marked players know where to run.\n"
                    .. "- Low on health in melee? Hit the treants for a while: no Thorns there. Thorns is the biggest "
                    .. "damage of the fight.\n"
                    .. "- Kill each treant wave before the next one: two waves together bury the healers.\n"
                    .. "- Nothing to interrupt: some guides warn of a Tranquility, no kill log shows it."),
                g = T("2-3 tanks (boss + treants), 4-5 healers. Magic dispels."),
            }),
            boss("ancient-of-decay", "Ancient of Decay", {
                dmg = { "nature", "melee" },
                map = "Hyjal-ancient-of-decay", facts = { "2", "4-6", "Under 3 min", false },
                o = T("DO THIS\n"
                    .. "- Clear the trash pack on the left first. Boss faces away from the raid.\n"
                    .. "- MYCOSIS on you: walk out to the LEFT, then get cured there. Never step on an old patch: you catch "
                    .. "it again.\n"
                    .. "- PUTREFACTION (0:27, every 51 s): the whole raid walks ~35 yd to the RIGHT and keeps moving.\n"
                    .. "- Tanks swap on every ROTTING BREATH (-25% healing, stacks). One comes right after Putrefaction.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): -35% health, -30% melee. Mycosis -40% (and -33% over time on 15 Dec). Half "
                    .. "as many exploding mushrooms, Spore Explosion -60% and can't stack (3 s cooldown).\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- One phase, under 2-3 min.\n"
                    .. "- MYCOSIS: 3 players, first 0:11, every 13 s, 165 nature per second for up to 5 min (disease). Each "
                    .. "removal: +20% nature damage taken for 5 min.\n"
                    .. "- PUTREFACTION: first 0:27, every 51 s, lasts 8 s.\n"
                    .. "- ROTTING BREATH: first 0:16, every 18 s, 15 yd in front, ~3.15k, -25% healing for 30 s.\n"
                    .. "- PUTRID STRIKE: tank, first 0:08, every 13 s, ~11k physical.\n"
                    .. "- SPORE EXPLOSION: the fungi burst after 5 s, 5 yd, ~1.95k, once every 3 s at most.\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks, 4-6 healers. Cures: priest, paladin, shaman (not druid). NO Disease Cleansing Totem: it "
                    .. "cures in the middle of the raid.\n"
                    .. "- Sick players left, raid moves right: the ground stays clean.\n"
                    .. "- Corrected 24 Dec: MARKED FOR DETONATION is not part of this fight.\n"
                    .. "- Two markers: the cure spot ~20 yd out on the left, and the next tank spot. Boss at the edge, "
                    .. "facing out.\n"
                    .. "- All walk together, tanks and boss too: whoever runs ahead stands in new mushrooms.\n"
                    .. "- Checked 27 Dec: only ONE breath here. The second one listed by ConquestCapped is in no kill log."),
            }),
            boss("time-lost-battalion", "Time-Lost Battalion", {
                dmg = { "melee", "fire", "arcane", "adds" },
                map = "Hyjal-time-lost-battalion", facts = { "2", "5", "3-4:30 min", false },
                o = T("DO THIS\n"
                    .. "- Vaelorian > Basaltus > Astraea. At ~50% the next one joins. Then they come back ONE BY ONE, same "
                    .. "order.\n"
                    .. "- Raid 8-10 yd apart all fight. Nobody in front of BASALTUS (Boulder Toss).\n"
                    .. "- Each commander who RETURNS runs at the healers (old threat). The free tank waits there and "
                    .. "taunts.\n"
                    .. "- PRISMATIC AEGIS: everyone hits the shield. Dispel FEL KINDLING, decurse CURSE OF THE MOUNTAIN.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): All three commanders -40% health, -20% melee. Prismatic Aegis absorb -40% "
                    .. "(~60k instead of 100k), -15% damage. Fel Kindling 5 targets (was 6). Boulder Toss -60%. Chaotic "
                    .. "Attack -25%, smaller splash. Phasic Rend -25%. Druids of the Claw -20% health, -50% melee.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Health: Vaelorian ~486,000, Basaltus ~529,000, Astraea ~429,000. Kill time ~3-4:30 min.\n"
                    .. "- VAELORIAN: FEL KINDLING on 5 players, first 0:14, ~340-515 fire per second (magic). CHAOS BRAND "
                    .. "on the tank. METAMORPHOSIS 0:32, then CHAOTIC ATTACKS (8 yd, ~1.1-1.35k).\n"
                    .. "- BASALTUS: BOULDER TOSS ~3.2k along his facing, can hit twice. AVALANCHE WAVE on all, ~600-1,500. "
                    .. "CURSE OF THE MOUNTAIN: remove within 5 s, tank first.\n"
                    .. "- ASTRAEA: ARCANE BLOOM: a bomb on one player, dispelled it jumps to the next (4 at most, Umbral) "
                    .. "and leaves a puddle for ~1 min. PRISMATIC AEGIS: 60k shield, missiles ~1.8-2.25k while it holds. "
                    .. "PHASIC REND: bursts on the whole raid.\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks, 5 healers. Dispels: magic (priest, paladin), curse (mage, druid), poison from the "
                    .. "dryads.\n"
                    .. "- The commander who leaves stays ~10 s more: keep hitting him, he comes back with the health he "
                    .. "left with.\n"
                    .. "- Vaelorian at the edge. The tank walks the Chaos Brand fire out to the side. BASALTUS faces the "
                    .. "wall, so his boulder rolls away.\n"
                    .. "- Arcane Bloom on you: run to an empty edge, 10 yd out, then dispel.\n"
                    .. "- Soldiers come from the west: the off-tank drags them into the raid for cleave, ranged kill the "
                    .. "archers first.\n"
                    .. "- Tank plan: tank 1 = Vaelorian, Astraea, then Basaltus when he returns. Tank 2 = soldiers, "
                    .. "Basaltus, then Vaelorian and Astraea when they return.\n"
                    .. "- Not sure: tank swap on PHASIC REND. Some swap at 2 stacks, others leave Astraea on one tank."),
            }),
            boss("sylvestris-dusksong", "Sylvestris Dusksong", {
                dmg = { "nature", "shadow", "melee" },
                map = "Hyjal-sylvestris-dusksong", facts = { "2", "4-5", false, false },
                o = T("DO THIS\n"
                    .. "- She and her bird STORMWRAITH share ONE health pool. ELUNE'S GRACE = 99% less damage: hit the "
                    .. "other one.\n"
                    .. "- RAIN OF ARROWS is the top killer (~2k per second): walk out at once. Raid 10 yd apart.\n"
                    .. "- CHARGED SHOT: tank's back to the ruin, cooldown. It clears threat: the other tank taunts during "
                    .. "the cast.\n"
                    .. "- RUINATION (curse, 5 players): mages and druids decurse within 15 s. Big cooldowns at 60%.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): Sylvestris and Stormwraith -30% health each. Ricochet and Shoot -40%, Storm "
                    .. "Leap -30%. Ruination: 5 targets (was 8), lasts 15 s (was 10), every 30-35 s.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Shared health: ~2.0 million.\n"
                    .. "- 100-80%: hit HER, the bird has Grace. 80-60%: the bird lands, hit the BIRD, she has Grace. 60%: "
                    .. "she mounts, burn.\n"
                    .. "- CHARGED SHOT: first 0:13, every 18 s, ~7.8-9.3k.\n"
                    .. "- RICOCHET: every 11 s, jumps 10 yd, ~1.1-1.35k.\n"
                    .. "- RAIN OF ARROWS: first 0:25, every 25 s, 10 yd, 20 s.\n"
                    .. "- STORM LEAP (bird): every 16 s, 10 yd, ~1.95k. RUPTURE on the bird's tank.\n"
                    .. "- RUINATION: every 34 s, ~8.7-10k shadow after 15 s.\n"
                    .. "- LIGHTNING AURA from 60%: strikes within ~10 yd of the bird, several times per second.\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks, 4-5 healers. Mages and druids decurse: give each of them one or two groups. Off-tank "
                    .. "takes the bird when it lands.\n"
                    .. "- Look at the buff (Elune's Grace), not at the health.\n"
                    .. "- After 60%: one tank on each, side by side, backs to the ruin. Only tanks and melee within 10 yd "
                    .. "of the bird, healers at 20, ranged at 25-30. Healers spend all their mana.\n"
                    .. "- Tank spot: the low round ruin with the white dead tree.\n"
                    .. "- After every move, go back to your own spot: a clump feeds Ricochet.\n"
                    .. "- Not sure: the bird lands at 80% for two guides of three (~75% for ConquestCapped). DoTs on the "
                    .. "shielded one: wasted for Umbral, useful for ConquestCapped."),
            }),
            boss("old-gloomlurker", "Old Gloomlurker", {
                dmg = { "nature", "adds", "melee" },
                map = "Hyjal-old-gloomlurker", facts = { "2", "5", "2:45-3 min", false },
                o = T("DO THIS\n"
                    .. "- The fight is IN the misty lake: leaving the water resets it.\n"
                    .. "- HORROR (every 44 s): turn round, all on it, dead in ~15 s. It never moves: the tank walks the "
                    .. "BOSS 30 yd away.\n"
                    .. "- MOURNFUL BLOW: tank with the back against a big tree. The off-tank taunts at once.\n"
                    .. "- GRUESOME WAIL hits 30 yd: raid in one group behind him, or ranged over 30 yd away.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): Health unchanged. -30% melee, Mournful Blow -40%, Gruesome Wail -25%. "
                    .. "Mist-Forgotten Horrors -30% health (~39,000 in the logs). Writhing Agony ticks every 3 s (was "
                    .. "2).\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- MIST-FORGOTTEN HORROR: ~39,000 health, first ~0:31, every 44 s. WRITHING AGONY: ~340 every 3 s on "
                    .. "the whole raid while it lives.\n"
                    .. "- RENEWING FOG: the boss heals 10% per second when an add is within 30 yd.\n"
                    .. "- MOURNFUL BLOW: first 0:35, every 35 s, ~6.5k and a very long knockback.\n"
                    .. "- GRUESOME WAIL: first 0:18, every 18 s, ~1.3-1.5k within 30 yd.\n"
                    .. "- FOGLURKER (elite add, ~1.2 million): never kill it. Kill time ~2:45-3 min.\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks, 5 healers. The off-tank grabs the Foglurker early and holds it beside the raid, close "
                    .. "enough to taunt the boss.\n"
                    .. "- UNNERVING MIST: you only see ~24 yd. Hunters: Track Elementals shows the Horrors. First to see "
                    .. "one marks it. It appears within 50 yd of the boss.\n"
                    .. "- Tank spot: a big tree in the water on the north side of the lake. 4 markers in an arc behind the "
                    .. "raid help to call a Horror.\n"
                    .. "- Known bug: some raids got \"encounter still in progress\" after the kill (10 and 13 Dec).\n"
                    .. "- Not sure: does Mournful Blow clear threat? The spell text and Classic WoW Forever say yes, "
                    .. "Umbral's logs say no. Taunt anyway."),
            }),
            boss("gharalis-the-abyssal", "Gharalis the Abyssal", {
                dmg = { "nature", "poison", "melee", "adds" },
                map = "Hyjal-gharalis-the-abyssal", facts = { "2", "5", false, false },
                o = T("DO THIS\n"
                    .. "- REEKING MIASMA on you: wash it off in the water. But the water BOILS after each Boiling Scream.\n"
                    .. "- BOILING SCREAM: get out of the water, wait 2 s after it, then wash. Boiling water kills in 2 s.\n"
                    .. "- Husk > KATHRIS' ghost 30 s (all on her) > Husk again > Kathris to 40%: won.\n"
                    .. "- Before the pull: 4 pedestals, 1 pearl placed, 3 to bring from the lake (each lasts ~1 min).\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): Health unchanged. -30% melee. Boiling Scream -30% hit and -30% over time "
                    .. "(plus -20% on 15 Dec). Reeking Miasma every 2 s (was 1.5). Vicious Bite -40% hit, -50% over time. "
                    .. "Kathris hits 25% less in this fight. 14 Dec: the lake fish hit much less hard.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Husk: ~600,000. The second time it takes 20% more damage.\n"
                    .. "- REEKING MIASMA: 3 players, first 0:14, every 18 s, 8 yd. No dispel, only water.\n"
                    .. "- BOILING SCREAM: first ~0:13, then every 20-35 s, ~960 + 160 every 2 s for 30 s. The water then "
                    .. "burns for ~3.1k every 0.5 s.\n"
                    .. "- ROTTING SPIT: first 0:08, every 18 s. Pools of ~1k per second.\n"
                    .. "- VICIOUS BITE: tank, first 0:20, every 20 s, ~7.4k + ~720 per second.\n"
                    .. "- Kathris at 40%: PIERCING WAIL stuns the WHOLE RAID 8 s, she flees, won. She starts her own fight "
                    .. "at 40%.\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks, 5 healers: walk him slowly along the edge, always the same way, and keep the MIDDLE "
                    .. "clean: Kathris appears there. Swap or cooldown on each Bite.\n"
                    .. "- Husk dead in under 50 s? Keep the cooldowns for Kathris: she can reach 40% the first time (no "
                    .. "second Husk).\n"
                    .. "- Lake fish can be killed since 14 Dec (weaker melee): pull them off the pearl runners.\n"
                    .. "- ABYSSAL SHIELD: Purge or Dispel Magic (ConquestCapped).\n"
                    .. "- Kathris out: everyone runs to the middle. The tank without a bleed takes her.\n"
                    .. "- Raid full before she reaches 40%: nobody can heal during the 8 s stun.\n"
                    .. "- Don't touch him before the 4th pearl is in, and no Feign Death or Distract: raids got stuck in "
                    .. "combat for half an hour.\n"
                    .. "- Water Breathing for the pearl runners, druids first.\n"
                    .. "- Corrected 27 Dec: this card said Kathris is stunned at 40%. It is the raid.\n"
                    .. "- Not sure: the pools last 40 s in the logs (Umbral), all fight for Classic WoW Forever. Always "
                    .. "walk on."),
            }),
            boss("kathris-the-haunted", "Kathris the Haunted", {
                dmg = { "shadow", "adds" },
                map = "Hyjal-kathris-the-haunted", facts = { "2", "4-5", "~2:50", false },
                o = T("DO THIS\n"
                    .. "- SOUL TETHER at 30%, 20%, 10%: 5, 8, then 10 players are marked and each leaves a ghost.\n"
                    .. "- MARKED: run to the BACK WALL, 50 yd from her, 6 yd from each other. Then leave your puddle.\n"
                    .. "- Kill every ghost before it reaches her. Stuns work, slows don't. Holy Wrath is the best.\n"
                    .. "- Interrupt EVERY SHRIEK (0:07, then every 21 s). Decurse TORTURED MIND at once.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): -20% health. Fragmented Soul -80% health (and -20% on 15 Dec): souls die "
                    .. "almost at once. Tortured Mind -30%, 5 targets (was 7). Haunt every 15 s later, Shriek and Shrouding "
                    .. "Bolt 5 s later; Shrouding Bolt lasts 15 s (was 25).\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- She starts at 40%. Kill time ~2:50. She stays in the middle.\n"
                    .. "- SOUL TETHER: 30 s. The ghosts stand still 5 s, then need ~20 s to walk 50 yd. Each arrival: "
                    .. "MALADY on the raid, ~625-690 per second for 5 s, stacks.\n"
                    .. "- The mark goes off after 5 s: ~1.9k within 6 yd, 2 s stun, a puddle that stays (~650 per second).\n"
                    .. "- SHRIEK: 2 s cast, ~2.3-2.8k on all + 6 s silence.\n"
                    .. "- TORTURED MIND: 5 players, first 0:16, every 65 s. After 12 s the player is mind controlled "
                    .. "(curse).\n"
                    .. "- HAUNT: first 0:21, every 51 s, ~760 per second for 5 s on all.\n"
                    .. "- SHROUDING BOLT: tank, ~5-6.6k. The next one hurts double within 15 s.\n"
                    .. "- AURA OF FEAR: only during Soul Tether, 8 yd around her.\n\n"
                    .. "TACTICS\n"
                    .. "- The whole raid leaves the middle as soon as she casts Soul Tether, and comes back only when the "
                    .. "30 s are over.\n"
                    .. "- Next set of marks: stop ~30 yd further along the wall, always the same way round. 3 markers on "
                    .. "the wall before the pull.\n"
                    .. "- After each Tether: Haunt, Bolt and Shriek within seconds. The interrupter must be back.\n"
                    .. "- 10%: kill the 10 ghosts first, unless she dies in the next 18 s.\n"
                    .. "- 2 tanks, 4-5 healers. Swap on the Bolt if it hurts. 1 tank can do it: the debuff ends before the "
                    .. "next Bolt (Umbral).\n"
                    .. "- Don't dispel the mark (Soul Rip): it hurts the dispeller and the ghost comes anyway.\n"
                    .. "- Shadow Protection (priest) and Shadow Resistance Aura. Fear Ward and Tremor Totem for the tank.\n"
                    .. "- Not sure: marked players 6 yd apart at the back wall (Umbral), or all in one pile at the wall by "
                    .. "the entrance (Classic WoW Forever). Pick ONE wall before the pull."),
            }),
            boss("anara-chillwind", "Anara Chillwind", {
                dmg = { "arcane", "shadow", "fire" },
                map = "Hyjal-anara-chillwind", facts = { "2", "4-5", false, false },
                o = T("DO THIS\n"
                    .. "- FIRE on the tank: walk 10 yd out, dispel within 4 s, other tank taunts. Until then she pulses 20 "
                    .. "yd.\n"
                    .. "- MARKED (3 players): run to the outer wall, THEN dispel. Shadow voids 20 yd apart, never touch "
                    .. "one.\n"
                    .. "- STARFALL: stand still, wait for the end of the cast, then all move 5-10 yd the same way round the "
                    .. "ring.\n"
                    .. "- Kill her before 2:20: SINGULARITY pulls everyone in. If it comes, run outward at the START.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-17 Dec hotfixes): resets when the raid leaves the area (17 Dec). -10% health, -15% melee. "
                    .. "Lunar Mark 3 targets (was 6; 4 since 15 Dec), Lunar Fire -13%. Lunar and Umbral Expulsion -20%, "
                    .. "radius 10 yd (was 20). Starfall -30%, Lunar Bombardment -25%, Umbral Mark -30%, Lunar Venting -25%. "
                    .. "Singularity ticks every 1 s (was 0.5).\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- A fixed clock, whatever her health. ~1.16 million (our sum: Umbral asks ~8,300 raid damage per "
                    .. "second to end before 2:20).\n"
                    .. "- MOON HALF: Fire 0:08 and 0:40. Marks 0:12, 0:34, 0:58. Starfall 0:18, every 18 s.\n"
                    .. "- 1:05, LUNAR CASCADE in the middle: 3 hits of ~1.2-1.5k and a knockback. Raid full before it.\n"
                    .. "- SHADOW HALF from 1:21: Marks 1:21 and 1:53 (voids last 60 s). Fire 1:31 and 2:03. SINGULARITY "
                    .. "2:20, 15 s. All again from 2:31.\n"
                    .. "- ASTRAL BULWARK: just before the Cascade, absorbs physical damage: casters go on.\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks, 4-5 healers. Name who dispels the marks and who dispels the tanks (priests, paladins). "
                    .. "One voice calls Starfall.\n"
                    .. "- The strip along the outer wall stays free for the marks.\n"
                    .. "- Never leave her platform: the fight resets (17 Dec).\n"
                    .. "- LUNAR CASCADE: look behind you for old stars before the first hit, walk back in after each one. "
                    .. "Healthstone or potion.\n"
                    .. "- Dispelled from a shadow mark: walk straight out, the void pulls from 20 yd.\n"
                    .. "- Not sure: ranged 25 yd behind her (Umbral), or all close together inside the ring (Classic WoW "
                    .. "Forever)."),
            }),
            boss("elder-minderel", "Elder Minderel", {
                dmg = { "arcane", "nature", "adds" },
                map = "Hyjal-elder-minderel", facts = { "2-3", "5", "~4:10", false },
                o = T("DO THIS\n"
                    .. "- Heal ALA'RO to 90-95%, not full: full = phase 2. First kill both HUNTRESSES, then the next Claw "
                    .. "druid.\n"
                    .. "- Huntress at 50%, LUNAR RAGE: everyone out, 15 yd. This makes 65% of the deaths.\n"
                    .. "- DRUID OF THE CLAW: never tank it. Chain stuns, everyone kills it at once.\n"
                    .. "- Phase 2: decurse ENFEEBLE, cure BLOOM. Burst when he is frozen (+25% fire damage).\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-17 Dec hotfixes): the fight starts when Ala'ro is healed (17 Dec). Minderel and Ala'ro -20% "
                    .. "health, Minderel -12% melee. Moonfire -20% hit, -35% over time. Enfeeble -35%. Wither and Bloom 4 "
                    .. "targets (was 5). Cyclones every 20 s later, Prismatic Afflictions 15 s later. Huntresses -20% "
                    .. "health and melee, Glaives jump to 2 (was 4). LUCENT BEAM: first hit +15% but -40% over time and 15 "
                    .. "s rarer. Sentinels -40% damage, Druids of the Claw -40% health. Stuck adds now teleport to "
                    .. "players.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Health: Minderel ~914,000, each Huntress ~251,000. Kill time ~4:10. It starts with the first heal "
                    .. "on Ala'ro.\n"
                    .. "- Until Ala'ro is full, Minderel takes 99% less damage and reflects: don't hit him.\n"
                    .. "- LUNAR RAGE: 5 s cast, 12 yd, ~2.4-3.2k per second for 15 s.\n"
                    .. "- DRUID OF THE CLAW: first 1:06, every 60 s. Berserk after 5 s: hits for ~38k.\n"
                    .. "- DRUIDS OF THE TALON: on both ice platforms, first 0:36, every 30 s. Ranged kill them.\n"
                    .. "- Phase 2: CRYSTALLIZE every 45 s, 10 s. CYCLONE every 43 s along his facing. MOONFIRE on 7 players "
                    .. "every 26 s, ~1-1.3k + ~800 every 3 s. ENFEEBLE ~2.2-2.4k after 10 s. BLOOM ~610-690 per second.\n\n"
                    .. "TACTICS\n"
                    .. "- 2-3 tanks: one per Huntress, a third one for the other adds if you can. 5 healers. Never pull "
                    .. "adds into the water (reset).\n"
                    .. "- Huntresses 30-50 yd apart (most start with Sylandris, on the left): first one to 50%, run out, go "
                    .. "to the second, come back.\n"
                    .. "- Fill Ala'ro right after a Druid of the Claw died: up to 45 s of peace.\n"
                    .. "- Phase 2: curse first, then Bloom, then Wither. Nobody stands in his facing: the CYCLONE goes out "
                    .. "AND comes back (6 s stun).\n"
                    .. "- Ala'ro starts at 25-30% health. Too low = he vanishes and the fight resets. No heal on him before "
                    .. "both tanks are ready.\n"
                    .. "- 2 or 3 ranged per ice platform, the same ones all fight.\n"
                    .. "- Healers: save mana for phase 2, Moonfire is the biggest damage.\n"
                    .. "- Druid of the Claw: a hunter kites, someone slows, rogues and paladins stun in turns.\n"
                    .. "- Not sure: tank swap on FAERIE FIRE (less armor, 25 s). Two guides of three swap, Umbral says no "
                    .. "need."),
            }),
            boss("tracker-stillwind", "Tracker Stillwind", {
                dmg = { "melee", "frost", "fire" },
                map = "Hyjal-tracker-stillwind", facts = { "2", "4-5", false, "4:30" },
                o = T("DO THIS\n"
                    .. "- He changes weapons every 46 s: FIRE (stay 5 yd from the tank), then FROST (traps and wind).\n"
                    .. "- MULTI-SHOT: he turns to a player. Step sideways out of the cone.\n"
                    .. "- HOWLING WIND: ONE sturdy player sets off a trap in the middle. Raid stands on that ice: far less "
                    .. "push.\n"
                    .. "- Pushed off the plateau = dead. Tanks swap at 2-3 FROSTED stacks, on PIERCE ARMOR and before "
                    .. "1:32.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): -30% health, -15% melee. NO MORE Thrash or Biting Chill. Serrated Barb 5 "
                    .. "targets (was 6), first one 5 s later, then every 15 s later. Multi-Shot -30%.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Health: ~1.6 million. ENRAGE at 15% (+15% speed): keep cooldowns for it. BERSERK at 4:30.\n"
                    .. "- Fire: MULTI-SHOT 0:11 and 0:32. BURNING BLADE ~3.6k within 5 yd of the tank.\n"
                    .. "- Frost from 0:46: FREEZING ARROW 0:53, 2 traps (one always at the tank), armed after 3-5 s, they "
                    .. "stay all fight. HOWLING WIND 0:57, then every 29 s: 6 s light push, then a throw of ~30 yd.\n"
                    .. "- SERRATED BARB: 5 players at 0:16, 1:02, 1:22, 1:48. ~1.7-2.1k + ~800 every 3 s. Heal them first.\n"
                    .. "- PIERCE ARMOR: twice per frost half, tank -75% armor for 15 s.\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks, 4-5 healers: each healer has half of the raid for SERRATED BARB. Boss in the middle, "
                    .. "raid within 15-20 yd behind him.\n"
                    .. "- The wind blows from a bird at the edge (3 possible sides): walk toward the bird.\n"
                    .. "- On ice the big push is only a third (~10 yd). A paladin is a good trap player, never the tank who "
                    .. "taunts next. After the push, get off the ice.\n"
                    .. "- Hardest part: 1:26 to 1:50. Keep healing cooldowns for it.\n"
                    .. "- The entrance is an edge too: pushed back out through it = dead.\n"
                    .. "- Frost resistance gear is not needed any more (Biting Chill was removed on 16 Dec).\n"
                    .. "- He can drop the Tome of Tranquilizing Shot: useful for the Council.\n"
                    .. "- Not sure: two guides of three stand on the ice for the wind. ConquestCapped says stay off it and "
                    .. "walk against the wind."),
            }),
            boss("council-of-thorns", "Council of Thorns", {
                dmg = { "nature", "arcane", "melee", "adds" },
                map = "Hyjal-council-of-thorns", facts = { "3-4", "5", "~4:10", false },
                o = T("DO THIS\n"
                    .. "- Pile BAELIN, SENDARIEL and MAVE on one spot. Lady STARSONG 25 yd away with her own tank and "
                    .. "healer.\n"
                    .. "- Interrupt every TRANQUILITY: MAVE WHISPERWIND casts it (0:21, then every 21 s).\n"
                    .. "- Shared health: hit what stands together. Baelin is stunned 10 s at 1:06 (every 70 s): burst him.\n"
                    .. "- Walk out of HURRICANE, even mid-cast. Cure the poison on 5 players at once. Dispel Moonfire.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-17 Dec hotfixes): resets when the raid leaves the area (17 Dec). Druids -15% health, "
                    .. "Treants -50% health. Hurricane -40%, ticks every 3 s, 15 s rarer, slow halved. Force of Nature 10 s "
                    .. "rarer. Dire Cat Form: -50% damage done. Maul and Starsurge -25%. Mass Insect Swarm -20%, 5 targets "
                    .. "(was 10). Empowering Roar +5% (was +10%). WARNING: Lady Starsong's Astral Influence, Starsurge and "
                    .. "Arcane Wrath can't be dodged by breaking line of sight any more.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Shared health: ~2.1 million. Kill time ~4:10.\n"
                    .. "- ELDER SENDARIEL: about 6 TREANTS 0:16, every 35-40 s. HURRICANE 0:33, every 49 s, 30 s, ~0.8-1.1k "
                    .. "every 3 s. BARKSKIN on himself or an ally: -75% damage, switch.\n"
                    .. "- LADY STARSONG: MASS INSECT SWARM (poison, 5 players, first 0:47), MOONFIRE (magic, on her tank), "
                    .. "STARSURGE ~3.85k (first 0:19, every 23 s). Within 20 yd of her you take 25% more arcane and nature "
                    .. "damage.\n"
                    .. "- BAELIN ASHLEAF: cat, then bear 0:36-1:06: MAUL ~10.9k before armor. TIGER'S FURY as a cat: +30%, "
                    .. "Tranquilizing Shot. EMPOWERING ROAR every 70 s: all druids +5% until the end.\n"
                    .. "- MAVE WHISPERWIND: the healer. Tranquility: 1.5 s cast, a full one heals them ~350,000. "
                    .. "Rejuvenation (magic: purge it).\n\n"
                    .. "TACTICS\n"
                    .. "- 4 tanks, or 3 and a warlock on Starsong. 5 healers. Kick order for Mave: her tank, a rogue, a "
                    .. "shaman. Cures: poison and magic.\n"
                    .. "- Most deaths (29%): Starsong's tank, right after a Starsurge. Keep that tank full.\n"
                    .. "- Hurricane on the pile: all walk to a second spot 20 yd away, agreed before the pull.\n"
                    .. "- Be done before the 4th Roar (4:33).\n"
                    .. "- Slower, calmer way: Sendariel 60 yd away on a paladin tank (Umbral), or 4 tanks with all druids "
                    .. "20+ yd apart (ConquestCapped).\n"
                    .. "- Corrected 24 Dec: this card said Baelin casts Tranquility. It is Mave (Umbral and Warcraft Tavern "
                    .. "agree).\n"
                    .. "- The price of the pile: within 20 yd of Sendariel you are healed 15% less, and druids near Mave "
                    .. "hit 15% harder. Tanks dying? Move Mave 20 yd away.\n"
                    .. "- A cooldown on every bear form. Leave a kicker on Mave while the others burst Baelin.\n"
                    .. "- A protection paladin fits Sendariel: Consecration grabs the treants.\n"
                    .. "- Never pull one out of the room: the fight resets."),
            }),
            boss("nythus-the-dreambound", "Nythus the Dreambound", {
                dmg = { "nature", "adds" },
                map = "Hyjal-nythus-the-dreambound", facts = { "2", "4-5", "~3:45", "None found" },
                o = T("DO THIS\n"
                    .. "- Raid in ONE pile. 1-2 ranged stand 20 yd behind, 15 yd from each other: EMERALD LIGHTNING goes to "
                    .. "them.\n"
                    .. "- BREATH OF DECAY every 18 s: tanks swap every time (+60% nature damage taken, 30 s).\n"
                    .. "- CRUSHING BRAMBLES (5 players): heal them at once (dead in 10 s without), all damage on the "
                    .. "brambles.\n"
                    .. "- 1:26: he is stunned 10 s and takes DOUBLE damage. Every cooldown. He gives up at 10%.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-17 Dec hotfixes): -20% health, -25% melee. Rootbound Agony and Emerald Lightning -40%. "
                    .. "Crushing Brambles -30% health, can't be stunned; their damage is back to the old value (17 Dec). "
                    .. "Crushing Embrace cast 25 s (was 20).\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Talk to him to start. He never moves. Kill time ~3:45.\n"
                    .. "- EMERALD LIGHTNING: hits the FARTHEST player, first 0:10, every 17 s, jumps ~12 yd.\n"
                    .. "- BREATH OF DECAY: first 0:13, every 18 s, 40 yd in front, ~4.45k.\n"
                    .. "- CRUSHING BRAMBLES: first 0:30, every 51 s, ~17,500 health, ~1.2k every 1.5 s on the trapped "
                    .. "player. Still trapped after 25-28 s: dead. Can't be stunned.\n"
                    .. "- UNSTABLE DREAM 0:51, once: a 10 yd knockback, then 30 s of mana regeneration, +15% haste, +15% "
                    .. "damage taken.\n"
                    .. "- ROOTBOUND AGONY: ~180 every 2 s on all.\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks in front, breath away from the raid. 4-5 healers.\n"
                    .. "- In a pile, the raid frees trapped players with area damage (Goblin Sapper Charges).\n"
                    .. "- The second brambles come at 1:23, just before the stun: free the players first, then burst.\n"
                    .. "- After the Dream's knockback the tank taunts at once.\n"
                    .. "- Healers: spend freely during the Dream.\n"
                    .. "- Corrected 24 Dec: MARKED FOR DETONATION is not part of this fight.\n"
                    .. "- Another way: groups of 2-3 players, 10-12 yd apart, instead of one pile. For raids whose bait "
                    .. "keeps dying.\n"
                    .. "- Brambles late? A fear (Psychic Scream, Intimidating Shout, Howl of Terror) or a Freezing Trap "
                    .. "stops their deadly cast. Then break them.\n"
                    .. "- Pile on his east side, ~20 yd from his middle. Everybody in place BEFORE someone talks to him.\n"
                    .. "- Nature Resistance Totem or Aspect of the Wild. Healing cooldowns for the first two bramble waves "
                    .. "and the Dream.\n"
                    .. "- No enrage found."),
            }),
            boss("the-wild-king", "The Wild King", {
                dmg = { "nature", "melee", "adds" },
                map = "Hyjal-the-wild-king", facts = { "2", "5", "4:30-6 min", false },
                o = T("DO THIS\n"
                    .. "- SPIDER: stack within 10 yd, free the 5 tombs. LIZARD: spread. RAVEN: fear, Tremor Totem.\n"
                    .. "- Tanks swap on every bleed (DIRE LACERATION, -50% healing). In Wild Form taunt right after a "
                    .. "lightning.\n"
                    .. "- 65%, SPIRITS: the chased player walks away, past the boss. All kill the spirit, it explodes in 10 "
                    .. "yd.\n"
                    .. "- 45%, WILD FORM: tank alone, 10 yd from everyone (Chain Lightning). Boss OUT of green pools. "
                    .. "Cooldowns.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-17 Dec hotfixes): -40% health (~2.4 million, confirmed by Blizzard 17 Dec), -30% melee. "
                    .. "Dreamfall -60% (and -15% on 15 Dec). Dire Laceration -35% hit, -40% over time. Silken Tombs -30% "
                    .. "health. Malignancy -20%. Wild Spirits -25% health, Detonate -50%.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Valdrus Blackthorne, the last boss. ~2.4 million health. Kill time ~4:30-6 min.\n"
                    .. "- Pull: COSMIC WRATH, 8 hits of ~6.3k on the tank: cooldown.\n"
                    .. "- 3 animal forms of 30 s, in RANDOM order, never the same twice in a row: 0:21, 0:57, 1:42, 2:18.\n"
                    .. "- Spider: SILKEN TOMBS on 5 players after 16 s, MALIGNANCY (poison) ~1.1k every 3 s. Lizard: CHAIN "
                    .. "LIGHTNING, a charge of ~3.35k + stun (15 yd). Raven: DIRE LACERATION ~7.25k + ~820 every 2 s, fear "
                    .. "on 5.\n"
                    .. "- 85%, DREAMFALL: ~120-140 every 2 s on all, to the end.\n"
                    .. "- 65%, CONVOKE THE SPIRITS: one spirit every 8 s near the edge, ~14,000 health, ~3.4k when it "
                    .. "reaches its player.\n"
                    .. "- 45%, WILD FORM: 15 s cast (about 20 quiet seconds), then a bleed every 18 s, Chain Lightning "
                    .. "every 13 s, poison every 20 s, green ASSIMILATION pools that heal him ~2% per tick.\n\n"
                    .. "TACTICS\n"
                    .. "- 2 tanks, 5 healers. Nature resistance. Shamans: Grounding Totem in the tank's group (takes a "
                    .. "lightning), Tremor, Nature Resistance.\n"
                    .. "- Chain Lightning makes 38% of the deaths: nobody within 10 yd of the tank in Wild Form.\n"
                    .. "- Use the 20 quiet seconds at 45% to heal, drink a potion and start the cooldowns.\n"
                    .. "- Tombs: Dense Dynamite, Goblin Sapper Charges.\n"
                    .. "- Before you walk on from Nythus: take the quest The Wild King Must Die from Jereman.\n"
                    .. "- Lizard: ranged and healers at ~22 yd, 5 yd apart. He leaps at someone: run 15 yd out, melee don't "
                    .. "follow.\n"
                    .. "- Spider after 65%: tombs first, a trapped player can't walk away from a spirit.\n"
                    .. "- Most wipes end at about 25%, healers out of mana: save it from 85% on.\n"
                    .. "- Keep off the edge: no walls, and the spirits come from there.\n"
                    .. "- Not sure: spirits explode in 10 yd (two guides) or 20 yd (ConquestCapped). Walk far."),
                g = T("2 tanks. Nature resistance helps."),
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
                o = T("DO THIS\n"
                    .. "- Tank at the NORTH wall, raid on her WEST side. Nobody in front, nobody behind.\n"
                    .. "- 65-40%, flying: whelps from both south caves, then 2 LAIR GUARDS: one tank each, melee out of "
                    .. "Blast Nova.\n"
                    .. "- DEEP BREATH: look where she faces, then run sideways out of that line (5 s). Spread 8 yd for "
                    .. "Fireballs.\n"
                    .. "- She lands: DPS wait. A big whelp pack comes from the caves: one tank and all area damage on it at "
                    .. "once.\n\n"
                    .. "LAST CHANGES\n"
                    .. "NOW (15-16 Dec nerfs): Onyxia -33% health (~4 million). Onyxian Lair Guards and Whelps -30% "
                    .. "health.\n\n"
                    .. "FIGHT DATA (kill logs, 22 Dec 2026)\n"
                    .. "- Health: ~4 million since 16 Dec (was ~6 million). Usual kill ~6:40. World first 7:02. She CAN be "
                    .. "taunted, no fire immunity.\n"
                    .. "- PHASE 1, 100-65%: FLAME BREATH first 0:11, every 18 s, 2 s cast, ~5-6.75k, 45 yd in front. WING "
                    .. "BUFFET ~3-4.7k + knockback (only in this phase). TAIL SWEEP behind, 30 yd. CLEAVE.\n"
                    .. "- PHASE 2, 65-40%: ~12 whelps 13 s after take-off. 2 ONYXIAN LAIR GUARDS 34 s after take-off, from "
                    .. "the south, ~330-350k each: BLAST NOVA (5 s cast, 12 yd, ~3.1-3.5k, every 41 s), IGNITE WEAPON "
                    .. "(~2.5-2.75k, 5 yd around the tank).\n"
                    .. "- FIREBALL: ~2.7-3.35k, 8 yd, 4-10 in a row, then ~9 s pause. DEEP BREATH: 5 s cast, ~5-6.7k. Often "
                    .. "none if the air phase lasts under 2 min.\n"
                    .. "- PHASE 3, 40% to death: lands ~15 s after 40%. BELLOWING ROAR every ~21 s, 4 s fear, 35 yd, then "
                    .. "LAVA from the cracks, ~3.8k. KNOCK AWAY every 30 s, ~5.9k, tank loses threat.\n"
                    .. "- BERSERK: the game files list one at 10 min, but a kill of 12:09 had none (Umbral). Don't fear "
                    .. "it.\n"
                    .. "- A 33-player raid killed her too, in over 30 min and before the nerf.\n\n"
                    .. "TACTICS\n"
                    .. "- Preparation: Drakefire Amulet in every bag. 3-5 tanks (Onyxia, whelps, Guards), 8-12 healers, "
                    .. "mostly ranged. 2 Greater Fire Protection Potions each (2 min in Forever): phase 2 and phase 3.\n"
                    .. "- Phase 1: the tank goes in alone, back to the north wall. The raid waits until she is turned, then "
                    .. "goes to the west side. Thrown into the eggs by the tail = whelps too early.\n"
                    .. "- Phase 2: off-tanks catch the whelps at the south caves, one Guard each by a side wall. Kill both "
                    .. "Guards BEFORE 40%. Biggest damage dealers stand alone: the Fireball follows threat.\n"
                    .. "- Phase 3: tank cooldown at the landing. Fear Ward, Tremor Totem, Berserker Rage for the roars, on "
                    .. "the TANK only: she goes after players who don't run. Stand between the cracks.\n"
                    .. "- Most deaths: whelps 23%, Flame Breath 22%.\n"
                    .. "- A kill gives 1 Legacy Point.\n"
                    .. "- Second tank always second on threat: Knock Away costs the first one threat.\n"
                    .. "- Quel'Serrar quest: put the Unfired Ancient Blade in front of her in phase 3, step back, take it "
                    .. "after a Flame Breath, use it on her body within 20 min.\n"
                    .. "- Not sure: at 42%, slow down so the tank is ready (Classic WoW Forever), or go on for a short air "
                    .. "phase (Umbral)."),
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
