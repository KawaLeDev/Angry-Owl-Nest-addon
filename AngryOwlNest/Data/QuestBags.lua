-- Quest reward bags of 12 slots or more (Encyclopedia > Quest bags, Kawa 2026-12-15), WoW Forever 1.60.1.
-- Slots: Wowhead WoW Forever item pages and Metaforge's Forever containers database (both agree; Forever
-- made many quest bags bigger than in Classic). Quest ids, givers, places, levels and factions from
-- AllTheThings' WoW Forever database (MIT License, Copyright (c) 2026 AllTheThings WoW Addon,
-- https://github.com/ATTWoWAddon/AllTheThings), commit 3463a66. In our own words.
-- Research notes: knowledge/items/quest-bags-forever.md.
-- Text tokens, turned into game links by the page: {q:ID:Name} quest, {i:ID:Name} item, {s:ID:Name} spell.
-- kind: what the bag holds. faction/class: nil = everyone. steps: { faction = "Horde"/"Alliance"/nil, text }.
local _, ns = ...

ns.QuestBagData = {
    { key = "toolbox", item = 221498, name = "Old Toolbox", slots = 12, kind = "Bag", lvl = 14,
      steps = {
          { text = "Part of the Cozy Sleeping Bag chain, from level 14. It crosses both continents: plan it with other quests." },
          { faction = "Alliance", text = "Start: the Burned-Out Remains in Westfall (37.5, 50.7): {q:79008:... and that note you found}." },
          { faction = "Horde", text = "Start: the Burned-Out Remains in The Barrens (46.4, 73.8): {q:79007:... and that note you found}." },
          { text = "Then the Nailed Plank: {q:79192:Stepping Stones}. The Old Toolbox is in the Pocket Litter, Stonetalon Mountains." },
          { text = "The chain goes on to the Cozy Sleeping Bag (rested bonus). The Sturdy Lunchbox some sites show here is a drop, not this reward." },
      } },
    { key = "spidersilk", item = 276891, name = "Spidersilk Pouch", slots = 12, kind = "Bag", lvl = 23, faction = "Horde",
      steps = {
          { text = "New on Forever. Yorn Grimtotem, Skywatcher Plateau, Mulgore (32.4, 20.0): {q:96260:Stronger than Steel} (quest level 30)." },
          { text = "Bring 3 Crystalline Silk from Gloomrise Spinners." },
          { text = "Pick one: {i:276891:Spidersilk Pouch} (12-slot bag) or {i:276892:Spidersilk Sack} (10-slot reagent bag). You also get the {i:273654:Crystal Thread Cloak}." },
      } },
    { key = "thawpelt", item = 9587, name = "Thawpelt Sack", slots = 14, kind = "Bag", lvl = 40, unique = true,
      steps = {
          { text = "Uldaman. Kill Archaedas, then click the Discs of Norgannon behind him: {q:2278:The Platinum Discs}." },
          { text = "Pick up the small platinum discs in the treasure room and talk to the discs again." },
          { faction = "Alliance", text = "Turn in to High Explorer Magellas, Hall of Explorers, Ironforge: {q:2439:The Platinum Discs}." },
          { faction = "Horde", text = "Turn in to Sage Truthseeker, Thunder Bluff: {q:2440:The Platinum Discs}." },
      } },
    { key = "explorer", item = 11324, name = "Explorer's Knapsack", slots = 14, kind = "Bag", lvl = 35, unique = true,
      steps = {
          { text = "A treasure hunt, no quest giver. Click the scroll on a ship in southern Stranglethorn Vale (about 29, 89): {q:624:Cortello's Riddle}." },
          { text = "The next scroll is underwater in the Swamp of Sorrows (22.8, 48.1): {q:625:Cortello's Riddle}." },
          { text = "Then a cave in Dustwallow Marsh (31.1, 66.1): {q:626:Cortello's Riddle}." },
          { text = "The treasure is underwater in The Hinterlands (80.8, 46.8). Good XP on the way; bring a friend for the Dustwallow cave if you are under level 40." },
      } },
    { key = "demonhide", item = 10959, name = "Demon Hide Sack", slots = 16, kind = "Bag", lvl = 45, unique = true, group = true,
      steps = {
          { text = "A long chain (about 20 quests) for both factions, from the Fallen Hero of the Horde, Swamp of Sorrows (34.3, 66.2), border of the Blasted Lands." },
          { faction = "Alliance", text = "First: {q:2783:Petty Squabbles}, then {q:2801:A Tale of Sorrow}." },
          { faction = "Horde", text = "First: {q:2623:The Swamp Talker}, then {q:2801:A Tale of Sorrow}." },
          { text = "The chain sends you to Kirith (Blasted Lands), Loramus Thalipedes (Azshara) and Galvan the Ancient (Stranglethorn Vale)." },
          { text = "Last quest: {q:3628:You Are Rakh'likh, Demon}. Kill Razelikh the Defiler in the Blasted Lands (47.6, 30.0): bring a group." },
      } },
    { key = "redbag", item = 226697, name = "Red Bag", slots = 16, kind = "Bag", lvl = 55, unique = true,
      steps = {
          { text = "Click the Half-Buried Mech on the south coast of Tanaris (59.2, 91.5): {q:84135:Beach Bot}, then {q:84137:Mechanical Romance}." },
          { text = "{q:84138:Frosty Favors}: Sebastian Jurgens is on a lighthouse island: drink a swim speed potion and swim." },
          { text = "{q:84146:Red Bag Blues}: Nami in Winterspring (61.2, 37.0); the bag is handed over at a camp in the Burning Steppes." },
          { text = "Careful: while you wear it, your stealth is 2 levels worse. Rogues and druids keep it in the bank." },
      } },
    { key = "postal", item = 260307, name = "Hyjal Postal Satchel", slots = 18, kind = "Bag", lvl = 56,
      steps = {
          { text = "New on Forever. Sebelia, Mount Hyjal (70.8, 51.4): {q:93197:Mending Communications}." },
          { text = "Innkeeper Vizzie, Everlook (Winterspring): {q:93406:Unfrozen Deliveries}, then {q:93269:Top of the Post}." },
          { text = "The Missing Mail drops from Ice Thistle Yetis, east and south-east of Everlook (rare drop: a group helps)." },
          { text = "You get both the satchel and the {i:260308:Hyjal Postal Clasp} (trinket: 5% run and swim speed)." },
      } },
    { key = "supply", item = 22679, name = "Supply Bag", slots = 18, kind = "Bag", lvl = 55, unconfirmed = true,
      steps = {
          { text = "Argent Dawn reward: Quartermaster Miranda Breechlock, Light's Hope Chapel, Eastern Plaguelands (71.8, 50.2)." },
          { text = "From Friendly: {q:9221:Superior Armaments of Battle - Friend of the Dawn}"
              .. " (later ranks: Honored, Revered, Exalted, cheaper each time). Pay Insignia of the Dawn and of the Crusade; pick the Supply Bag." },
          { text = "Not sure yet on Forever: a player reports the quests are not offered in 1.60.1. Check before farming insignia." },
      } },
    { key = "soulpouch", item = 22243, name = "Small Soul Pouch", slots = 14, kind = "Soul bag", lvl = 20, class = "WARLOCK",
      steps = {
          { text = "Warlock level 20, the Succubus (or Incubus) quest line from your city's warlock trainer." },
          { faction = "Alliance", text = "Gakin the Darkbinder, Stormwind: {q:1739:The Binding} (Succubus) or {q:65603:The Binding} (Incubus)." },
          { faction = "Horde", text = "Gan'rul Bloodeye, Orgrimmar: {q:1513:The Binding} / {q:65604:The Binding}; or Carendin Halgar, Undercity: {q:1474:The Binding} / {q:65597:The Binding}." },
          { text = "Holds soul shards only. On Forever a soul bag can go in the reagent bag slot." },
      } },
    { key = "boxofsouls", item = 22244, name = "Box of Souls", slots = 16, kind = "Soul bag", lvl = 30, class = "WARLOCK",
      steps = {
          { text = "Warlock level 30, the Felhunter line (Tome of the Cabal)." },
          { text = "Strahad Farsan, Ratchet (The Barrens): {q:1795:The Binding}. Summon and kill the Felhunter." },
          { text = "Holds soul shards only." },
      } },
    { key = "nightwatch", item = 3605, name = "Quiver of the Night Watch", slots = 12, kind = "Quiver", lvl = 18, faction = "Alliance", class = "HUNTER",
      steps = {
          { text = "Commander Althea Ebonlocke, Darkshire (Duskwood): The Night Watch, 3 quests; the last is {q:58:The Night Watch}." },
          { text = "Pick one: {i:3605:Quiver of the Night Watch} (12 arrows), {i:3604:Bandolier of the Night Watch} (12 bullets) "
              .. "or {i:1729:Gunnysack of the Night Watch} (10-slot bag)." },
      } },
    { key = "matriarch", item = 274926, name = "Matriarch Quiver", slots = 14, kind = "Quiver", lvl = 36, faction = "Horde", class = "HUNTER",
      steps = {
          { text = "New on Forever. Neza Bloodsnout, Riverglades (60.4, 47.8): {q:96107:Feathers for Fletching}, then {q:96108:Poison Tips}." },
          { text = "{q:96109:A Hunter's Quiver}: 6 Prized Lion Hides from Wildplains lions." },
      } },
}

-- Not quest rewards, but free and big: one line each under the list.
ns.QuestBagExtras = {
    "{i:262801:Barkskin Satchel} (18 slots): Dala Fairmaw, Barkskin Burrow quartermaster, Mount Hyjal, at Honored, for 15 Deadwood Tribal Beads.",
    "{i:19291:Darkmoon Storage Box} (14 slots): 50 Darkmoon Prize Tickets at the Darkmoon Faire.",
}
