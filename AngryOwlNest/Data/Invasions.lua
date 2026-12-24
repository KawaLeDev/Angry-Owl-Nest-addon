-- Elemental invasions (Encyclopedia > Elemental invasions, Kawa 2026-12-24), WoW Forever 1.60.1.
-- NOT CONFIRMED on Forever: no Blizzard note and no player report found on 2026-12-24. What IS on Forever:
-- the bosses and items in the game data (AllTheThings' WoW Forever database, MIT License, Copyright (c) 2026
-- AllTheThings WoW Addon, https://github.com/ATTWoWAddon/AllTheThings, commit 89aaf9b), item stats read on
-- Wowhead's Forever item pages. How the event runs, abilities and drop chances come from Classic
-- (warcraft.wiki.gg, wowforever.gg, metabot.gg). In our own words.
-- Research notes: knowledge/data/events/elemental-invasions-forever.md.
-- Text tokens, turned into game links by the page: {i:ID:Name} item.
-- Zone: loot = { item id, name, Forever stats, Classic chance }, mats = { item id, name, count, Classic chance }.
local _, ns = ...

local D = {}
ns.InvasionData = D

D.rules = {
    { "NOT CONFIRMED ON FOREVER", "The four bosses and their loot are in Forever's game data, but we found no Blizzard note and no player "
        .. "who saw an invasion on Forever (checked 24 Dec 2026). Dates, abilities and drop chances here are old Classic data.\n"
        .. "You saw one? Tell the officers with the Feedback button at the top: zone, day, server time." },
    { "HOW IT WORKS", "1. Every few days, portals open in one of four zones and elementals called INVADERS come out.\n"
        .. "2. The invasion's boss shows up with a few guards. He is announced to the whole zone.\n"
        .. "3. While the boss lives, new invaders keep coming.\n"
        .. "4. Kill the boss: no new invaders. Those already there stay until killed.\n"
        .. "- To farm: kill invaders first, the boss last.\n"
        .. "- No fixed timetable is known. Classic players measured about 2 to 3 days between two invasions of the same zone." },
    { "WHY GO", "- ESSENCES: each boss gives 1 or 2 of his element about 3 times out of 4. Invaders drop them too, much less often.\n"
        .. "- {i:19268:Ace of Elementals}: a card of the Elementals deck (Darkmoon Faire).\n"
        .. "- {i:21548:Pattern: Stormshroud Gloves}: Princess Tempestria and The Windreaver only.\n"
        .. "- Each boss drops one of his two items: the green one about 3 times out of 4, the blue one about 1 time out of 4." },
    { "WHAT TO BRING", "- A group of 5 with a tank and a healer: bosses are elite, level 58 to 60, with guards.\n"
        .. "- The protection potion of the zone's element (see each zone on the left).\n"
        .. "- Fire spells do nothing to Baron Charr, frost spells do nothing to Princess Tempestria." },
}

-- where: the boss's walk, map coordinates (AllTheThings, Forever database).
D.zones = {
    { key = "winterspring", zone = "Winterspring", element = "Water", icon = "Spell_Frost_FrostNova",
      boss = "Princess Tempestria", lvl = 60, invader = "Watery Invader", ilvl = "56-58",
      place = "Lake Kel'Theril, the frozen lake west of Everlook", where = "54.6, 42.6",
      sign = "Blue portals float above the ice.",
      potion = { 13456, "Greater Frost Protection Potion" },
      fight = "- FROSTBOLT: long range, slows.\n- FROST NOVA: roots everyone near her.\n- CONE OF COLD: hits and slows everyone in front of her.\n"
          .. "- GEYSER: knocks back and slows by 50% for 5 seconds.\n"
          .. "- Immune to frost: frost mages, use fire or arcane.\n- Ranged and healers stay far; only the tank stands in front.",
      loot = { { 18678, "Tempestria's Frozen Necklace", "+8 Stamina, +5 Intellect, +15 Frost Resistance", 25 },
          { 18679, "Frigid Ring", "+10 Intellect, up to 14 Frost spell damage", 75 },
          { 21548, "Pattern: Stormshroud Gloves", "Leatherworking 290, Elemental", 20 },
          { 19268, "Ace of Elementals", "Darkmoon card", 15 } },
      mats = { { 7080, "Essence of Water", "1-2", 71 }, { 7079, "Globe of Water", "2-4", 77 }, { 7070, "Elemental Water", "3-5", 74 },
          { 22527, "Core of Elements", "2-4", 78 } },
      farm = "{i:7080:Essence of Water} about 5% per Watery Invader." },
    { key = "silithus", zone = "Silithus", element = "Air", icon = "Spell_Nature_Cyclone",
      boss = "The Windreaver", lvl = 60, invader = "Whirling Invader", ilvl = "57-58",
      place = "The Crystal Vale, north-west Silithus", where = "17.6, 27.0 > 26.6, 29.6 > 31.0, 23.6 > 32.2, 17.2",
      sign = "Pale green portals. He is announced by a message about a gale sweeping the land, not by a yell.",
      potion = { 13458, "Greater Nature Protection Potion" },
      fight = "- CHAIN LIGHTNING: jumps to 3 players. Spread out.\n- SHOCK: instant nature hit on one player.\n"
          .. "- LIGHTNING CLOUD: a storm on the ground for 15 seconds. Walk out of it.\n"
          .. "- ENVELOPING WINDS: locks one player up to 10 seconds; any damage frees them.\n"
          .. "- Invaders use WHIRLWIND: melee step back.",
      loot = { { 18676, "Sash of the Windreaver", "mail belt: 205 armor, +6 Stamina, +7 Intellect, +7 Spirit, up to 30 Nature spell damage", 25 },
          { 18677, "Zephyr Cloak", "40 armor, +15 Nature Resistance", 75 },
          { 21548, "Pattern: Stormshroud Gloves", "Leatherworking 290, Elemental", 31 },
          { 19268, "Ace of Elementals", "Darkmoon card", 13 } },
      mats = { { 7082, "Essence of Air", "1-2", 81 }, { 7081, "Breath of Wind", "2-4", 76 }, { 7069, "Elemental Air", "3-5", 73 },
          { 22527, "Core of Elements", "2-4", 80 } },
      farm = "{i:7082:Essence of Air} about 12% per Whirling Invader: the best invasion for essences." },
    { key = "ungoro", zone = "Un'Goro Crater", element = "Fire", icon = "Spell_Fire_Fire",
      boss = "Baron Charr", lvl = 58, invader = "Blazing Invader", ilvl = "54-56",
      place = "Around the foot of Fire Plume Ridge, the volcano in the middle", where = "44.6, 46.0 > 53.2, 41.8 > 56.6, 48.2 > 51.6, 57.6 > 45.4, 54.8",
      sign = "Blue-green portals at the volcano, and green-yellow fire elementals.",
      potion = { 13457, "Greater Fire Protection Potion" },
      fight = "- FIREBALL VOLLEY: fire damage to everyone near him.\n"
          .. "- FLAME BUFFET: stacks on the tank for 45 seconds, more fire damage taken each time. Kill him fast or swap tanks.\n"
          .. "- Invaders use BLAST WAVE: fire damage around them and a slow.\n"
          .. "- Immune to fire: fire mages, use frost; warlocks, use shadow.\n- He walks around the volcano: wait for him on his path.",
      loot = { { 18671, "Baron Charr's Sceptre", "main hand mace, 39.4 dps, +5 Strength, chance on hit: 90 Fire damage", 25 },
          { 18672, "Elemental Ember", "off-hand: +11 Stamina, up to 14 Fire spell damage", 75 },
          { 19268, "Ace of Elementals", "Darkmoon card", 25 } },
      mats = { { 7078, "Essence of Fire", "1-2", 75 }, { 7077, "Heart of Fire", "2-4", 70 }, { 7068, "Elemental Fire", "3-5", 70 },
          { 22527, "Core of Elements", "2-4", 74 } },
      farm = "{i:7078:Essence of Fire} about 2% per Blazing Invader: come for the boss, not for the invaders." },
    { key = "azshara", zone = "Azshara", element = "Earth", icon = "Spell_Nature_EarthQuake",
      boss = "Avalanchion", lvl = 58, invader = "Thundering Invader",
      place = "North-east Azshara, on the high ground", where = "72.6, 20.0 > 77.2, 16.6 > 82.6, 21.0 > 80.0, 24.2 > 77.0, 24.2",
      sign = "More rock elementals than usual. Careful: elite giants walk in the same place.",
      potion = { 13455, "Greater Stoneshield Potion" },
      fight = "- BOULDER: heavy physical hit at range.\n- GROUND TREMOR: stuns everyone near him for 2 seconds.\n"
          .. "- TRAMPLE: damage to everyone near him.\n- Ranged and healers stay far, so one stun never takes the whole group.",
      loot = { { 18673, "Avalanchion's Stony Hide", "shield: 2057 armor, 38 block, +16 Stamina, +12 block value", 25 },
          { 18674, "Hardened Stone Band", "+9 Strength, +9 Stamina, +3 Defense", 75 },
          { 19268, "Ace of Elementals", "Darkmoon card", 11 } },
      mats = { { 7076, "Essence of Earth", "1-2", 74 }, { 7075, "Core of Earth", "2-4", 79 }, { 7067, "Elemental Earth", "3-5", 77 },
          { 22527, "Core of Elements", "2-4", 78 } } },
}
