-- Class quest lines (Encyclopedia > Class quests): class mounts on WoW Forever (1.60.1).
-- Facts from AllTheThings' WoW Forever database (MIT License, Copyright (c) 2026 AllTheThings WoW
-- Addon, https://github.com/ATTWoWAddon/AllTheThings), commit a28985d: quest ids, givers, objectives,
-- vendor prices, races (Forever has Undead paladins, with their own lines added in 1.60.1).
-- Cross-checked 2026-12-14 with conquestcapped.com (WoW Forever paladin mount) and icy-veins.com
-- (WoW Forever warlock class quests), in our own words. Research notes: knowledge/classes/class-mounts-forever.md.
-- Text tokens, turned into game links by the page: {q:ID:Name} quest, {i:ID:Name} item, {s:ID:Name} spell.
-- steps: { faction = "Horde"/"Alliance"/nil (both), text }. mats: { item id, count, name }.
-- hspell: the Horde (Undead paladin) mount spell when it differs.
local _, ns = ...

ns.ClassQuestData = {
    { key = "felsteed", name = "Felsteed", class = "WARLOCK", lvl = 40, spell = 5784,
      steps = {
          { text = "At level 40, your capital's warlock trainer gives Summon Felsteed (1/2)." },
          { text = "Go to Strahad Farsan in Ratchet (The Barrens) and talk to him: {q:4490:Summon Felsteed (2/2)}. Nothing to collect or kill." },
          { text = "Reward: Summon Felsteed, your 60% mount." },
          { text = "No riding skill after the quest? Since the 18 Dec hotfix, Apprentice Riding is free: talk to the NPC below." },
          { faction = "Horde", text = "Zevrost, Cleft of Shadow (Orgrimmar)." },
          { faction = "Alliance", text = "Ursula Deline, The Slaughtered Lamb (Stormwind)." },
      } },
    { key = "dreadsteed", name = "Dreadsteed", class = "WARLOCK", lvl = 60, spell = 23161, gold = 406,
      steps = {
          { text = "Level 60. Your capital's Demon Trainer sends you to Mor'zul Bloodbringer, Altar of Storms (Burning Steppes): {q:7562:Mor'zul Bloodbringer}." },
          { text = "{q:7563:Rage of Blood}: 30 Raging Beast's Blood from Moontouched Owlbeasts in Winterspring (they drop only with the quest)." },
          { text = "{q:7564:Wildeyes}: bring the blood to Gorzeeki Wildeyes, next to Mor'zul. Buy {i:18802:Shadowy Potion} from him (6 gold each, bring 3)." },
          { text = "Gorzeeki's three items: {q:7626:Bell of Dethmoora}, {q:7627:Wheel of the Black March}, {q:7628:Doomsday Candle} (materials below), then {q:7630:Arcanite}." },
          { text = "Felwood, Jaedenar (drink a Shadowy Potion to see the Shadow Hold): {q:7623:Lord Banehollow}, {q:7624:Ulathek the Traitor}, {q:7625:Xorothian Stardust} (150 gold at Ur'dan)." },
          { text = "{q:7629:Imp Delivery}: take the Imp in a Jar to the alchemy lab in Scholomance." },
          { text = "Buy the ritual kit from Gorzeeki (one per group, it is kept): {i:18663:J'eevee's Jar} 150 gold, {i:18629:Black Lodestone} 50 gold, {i:18670:Xorothian Glyphs} 50 gold." },
          { text = "{q:7631:Dreadsteed of Xoroth}: Dire Maul West with a group of 5. Kill Immol'thar, open the jar, defend the circle (repair the 3 "
              .. "relics with the Lodestone, 1 Soul Shard each: bring 20), then read the Glyphs." },
          { text = "Kill Lord Hel'nurath (he comes at 50% of the Dreadsteed), then the Dreadsteed. Talk to its spirit: Summon Dreadsteed. Every warlock 60 of the group with the quest gets it." },
      },
      mats = {
          { 9264, 10, "Elixir of Shadow Power" }, { 14344, 6, "Large Brilliant Shard" }, { 11370, 25, "Dark Iron Ore" },
          { 15416, 35, "Black Dragonscale" }, { 12360, 3, "Arcanite Bar" }, { 6265, 20, "Soul Shard" },
      },
      gold_note = "about 406 gold at vendors (Stardust 150, kit 250, potions 6); about 250 less if another warlock brings the kit." },
    { key = "warhorse", name = "Warhorse", class = "PALADIN", lvl = 40, spell = 13819, hspell = 1279399, hname = "Summon Warhorse",
      steps = {
          { faction = "Alliance", text = "Level 40: your capital's paladin trainer sends you to Duthorian Rall, Cathedral of Light (Stormwind): "
              .. "{q:1661:The Tome of Nobility}. Talk to him: Summon Warhorse." },
          { faction = "Horde", text = "Undead paladins (new on Forever): Garen Largo (Undercity) gives {q:97022:Report to Danitha}." },
          { faction = "Horde", text = "Danitha Morr, Bandarion Keep (west Tirisfal Glades): {q:94971:A Paladin's Steed}. Talk to her: {s:1279399:Summon Warhorse} (undead horse)." },
          { text = "No gold to pay. The quest also teaches riding." },
          { text = "No riding skill after the quest? Since the 18 Dec hotfix, Apprentice Riding is free: talk to the NPC below." },
          { faction = "Alliance", text = "Lord Grayson Shadowbreaker, Cathedral of Light (Stormwind)." },
          { faction = "Horde", text = "Danitha Morr, Bandarion Keep (west Tirisfal Glades)." },
      } },
    { key = "charger", name = "Charger", class = "PALADIN", lvl = 60, spell = 23214, hspell = 1296534, hname = "Summon Forsaken Charger", gold = 350,
      steps = {
          { faction = "Alliance", text = "Lord Grayson Shadowbreaker, Cathedral of Light (Stormwind): {q:7637:Emphasis on Sacrifice} (150 gold)." },
          { faction = "Alliance", text = "Exorcism: {q:7639:To Show Due Judgment} (High Priest Rohan, Ironforge), then {q:7640:Exorcising Terrordale} (25 Terrordale Spirits, Eastern Plaguelands)." },
          { faction = "Alliance", text = "Barding: {q:7641:The Work of Grimand Elmore}, {q:7642:Collection of Goods} (materials below), {q:7648:Grimand's Finest Work}." },
          { faction = "Alliance", text = "{q:7643:Ancient Equine Spirit}: horse feed from Merideth Carlson (Southshore, 20 Enriched Manna Biscuits); "
              .. "free the spirit from Tendris Warpwood in Dire Maul West, then {q:7644:Blessed Arcanite Barding}." },
          { faction = "Alliance", text = "{q:7646:The Divination Scryer}, then {q:7647:Judgment and Redemption} in Scholomance: judge the spirit "
              .. "waves, kill Death Knight Darkreaver. Reward: Summon Charger." },
          { faction = "Horde", text = "Undead paladins (new on Forever), Bandarion Keep (west Tirisfal Glades): {q:97174:A Worthy Endeavor}, then Danitha Morr: {q:97175:Due Sacrifice} (150 gold)." },
          { faction = "Horde", text = "Exorcism: {q:97177:Acts of Mercy} (Zayus, Orgrimmar), then {q:97176:Exorcising Terrordale} (25 Terrordale Spirits, Eastern Plaguelands)." },
          { faction = "Horde", text = "Barding: {q:97178:Ott of Tarren Mill}, {q:97179:Collection of Goods} (materials below), {q:97180:Ott's Finest Work}." },
          { faction = "Horde", text = "{q:97182:An Offering of Vengeance}: horse feed from Nathanos Blightcaller (Eastern Plaguelands, 20 Enriched Manna "
              .. "Biscuits); free the spirit from Tendris Warpwood in Dire Maul West, then {q:97183:Blessed Arcanite Barding}." },
          { faction = "Horde", text = "{q:97184:The Divination Scryer}, then {q:97185:Justice and Retribution} in Scholomance: kill Death Knight "
              .. "Darkreaver. Reward: {s:1296534:Summon Forsaken Charger}." },
          { text = "The last quest also teaches riding. Scholomance and Dire Maul need a group." },
      },
      mats = {
          { 14047, 40, "Runecloth" }, { 12360, 6, "Arcanite Bar" }, { 8836, 10, "Arthas' Tears" },
          { 13180, 5, "Stratholme Holy Water" }, { 13724, 20, "Enriched Manna Biscuit" },
          { 12800, 1, "Azerothian Diamond" }, { 18335, 1, "Pristine Black Diamond" },
      },
      gold_note = "about 350 gold in fees (Forever guide figure)." },
}
