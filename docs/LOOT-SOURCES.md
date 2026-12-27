# Loot tables: sources and how to refresh

The soft reserve lists (and every "drops from" line) come from `AngryOwlNest/Data/Loot.lua`.
It is built by `tools/gen_loot.lua`. Last refresh of the base: **2026-12-19**. Last check: **2026-12-27** (raids and dungeons).

## Sources (the 3 Forever raids: Barrow Deeps, Hyjal Summit, Onyxia's Lair)
1. **AtlasLoot Classic Forever** v1.7.4 (Sliccer, GPL v2): the base list.
2. **Dungeon Journal** add-on 3.0.13 (Exehn): boss by boss lists, checked in game by its community.
3. **Wowhead Forever**: which boss (or boss chest, e.g. "Del'lynar's Effects") players really looted the item from.

4. **softres.it** (since 2026-12-24): its Forever raid item list, boss by boss (raids only).
   Second opinions: method.gg raid loot page, wowfdb.com, Icy Veins dungeon guides.

Rule when they disagree: Wowhead drop data wins, then softres.it and Dungeon Journal, then AtlasLoot.
Only item numbers are used (facts). No text, picture or description is copied.

## What changed on 2026-12-19
- Barrow Deeps: 4 bosses added (Del'lynar Songwood, Ravus and Darlissa, Sonya Darkhallow, Umbrinoth).
  Before, only 5 of the 9 bosses had loot. Parallax (the 2% haste staff) is on Del'lynar Songwood.
- Hyjal Summit: the "Boss not confirmed yet" list is gone: every item sits on its boss.
  Dreamless Sky Epaulets: Nythus the Dreambound (Wowhead), not Gharalis.
- Both raids: the 28 new recipes (Formulas, Patterns, Plans, Schematics) dropped by trash are in "Trash".
- Onyxia: Onyxia Hide Backpack, Head of Onyxia, Mature Black Dragon Sinew, Draconic for Dummies added.

## What changed on 2026-12-21
- Barrow Deeps: 8 new epics seen in game since Dec 18 (listed by Kami Labs and ForeverChanges), all on Umbrinoth.
  Item numbers checked on Wowhead Forever. Wowhead shows Warhide Vest (278973) and Defiance Waistcord (278986)
  dropped by Umbrinoth. Fallen World Girdle (278926, the 9th item) was already in the list.
- The other six have no boss in any source yet. They sit on Umbrinoth (the tusks name it) and the add-on shows them
  **"(To be confirmed)"**: the `tbc` list in `RAID_FIXES` (tools/gen_loot.lua) writes `tbc` in Data/Loot.lua.
  Left Tusk of Umbrinoth 278990, Right Tusk of Umbrinoth 280573, Pauldrons of Shattered Summits 278915,
  Drape of the Black March 278917, Legion Commander Mantle 278922, Dreadbound Sabatons 278974.
  When a source names the boss: fix its `move` line if needed and take it out of `tbc`.
- Data/Loot.lua was edited to match the generator's output (AtlasLoot 1.7.4 was not re-read); the next full
  refresh rebuilds it the normal way.

## What changed on 2026-12-24 (Kawa: "verify all data from loot tables with wowhead + soft reserve sites")
Wowhead Forever zone pages (its named drops, all 31 zones), Wowhead's raid loot guides, softres.it, method.gg.
- **Barrow Deeps**: added Armplates of Dominion, Worldbreaker Belt (Umbrinoth), Doomwarden Spaulders (Sonya), Plans:
  Lionheart Helm and 3 class books (trash). The 5 "To be confirmed" items besides the Sabatons are confirmed on Umbrinoth.
- **Hyjal Summit**: Warplate of Burden moved from The Wild King to Nythus; Legplates of Predatory Instinct moved from Tracker
  Stillwind to the Council of Thorns; Undying Leaf added on Sylvestris, Minderel and Anara.
- **Onyxia**: added the second Head of Onyxia (18422), Scale of Onyxia, Tome of Frost Ward V, Grimoire of Shadow Ward IV.
- **Dungeons**: added the tribute chest (Dire Maul North), Lord Hel'nurath (West), Isalien (East), Theldren (Blackrock Depths),
  Mor Grayhoof and Lord Valthalak (Blackrock Spire), Jarien and Sothos (Stratholme; Band of Mending moved there from Balnazzar),
  Kormok (Scholomance), Sabella No-Eyes (Blackmaw Hold), and single drops elsewhere (see the end of `RAID_FIXES`).
- The 5 guesses of 2026-12-19 are settled: 4 were right, Warplate of Burden was wrong.

## What changed on 2026-12-27 (Kawa: "gather all data from this website")
[Classic WoW Forever](https://classicwowforever.com/raid-loot/) (CC BY 4.0): 3 raid loot tables with Wowhead's counts per kill
(22,185 kills, 22 December) and 25 dungeon pages. Item numbers and boss names compared only.
- **Raids**: 362 of its 365 lines were already on the same boss here. **Chaps of Faded Reverie** (278408) moved from the Council of Thorns to
  **Nythus**: 29 drops in 266 kills, and its Wowhead page now names Nythus's chest (Dreambound Cache). The 4 lists that said Council showed
  no drop counts for it.
- **Not added**: Schematic: Sniper Scope (10608) on Onyxia: 17 of 1,242 kills, but Wowhead shows it as a world drop (mobs, chests
  everywhere). Quel'Shalla on Umbrinoth: a quest reward.
- **Dungeons**: 872 of 978 lines (item and boss) match directly. The other 106 are the same items under another name (Guzzler, Balcony Minibosses,
  Chest of The Seven, trash, the Dire Maul librams) or things left out on purpose (class books: the 2 checked on Wowhead drop from trash mobs; keys, quest items). One conflict:
  Refractory Scaleguards also on the Mana Devourer (City of Dalaran). Wowhead names only the Unstable Sentinel: kept.
- **On Umbrinoth**: only 9 kills counted, so an item missing there proves nothing. Wowhead now names him for Drazhuul, Deepburn Mantle and
  Worldbreaker Belt.
- **Drop chances** are not in the add-on: the counts are Wowhead's, and its terms forbid copying them (D153). Don't add them without permission.

### Still open
| Item | In the add-on | State |
|---|---|---|
| Dreadbound Sabatons 278974 | Umbrinoth, "(To be confirmed)" | Wowhead's page names no source; no loot list has it |
| Legplates of Predatory Instinct 278411 | Council of Thorns | Wowhead, softres.it, method.gg: Council. wowfdb, pullplan.net, AtlasLoot: Tracker Stillwind |
| Undying Leaf 266436 | 3 bosses | method.gg lists it on every Hyjal boss |

Not added: Quel'Shalla 276786 and Bough of the World Tree 266152 (quest steps, not drops), quest items, Scourge invasion items,
world drops, and the Dire Maul class books (Wowhead does not say which wing).

### What the 2026-12-24 check covers
- Raids: every item compared with softres.it: 381 were already on the same boss, 2 differed (moved, see above). Most also have a
  Wowhead drop. Not on softres.it: Pauldrons of Shattered Summits and Mossmane Groverunner (Wowhead names their boss), Draconic for
  Dummies 21108 (Dungeon Journal only). The shared trash recipes come from the
  Dungeon Journal, wowfdb and (some) softres.it.
- Dungeons: 1202 of 2126 rows have a Wowhead boss or mob, 478 are in Wowhead's zone list without a name, 446 are not in Wowhead's zone
  list (mostly recipes shared by many dungeons, and trash greens): kept from AtlasLoot, neither confirmed nor denied.

## How to refresh (for Claude)
1. Get AtlasLoot's `AtlasLootClassic_DungeonsAndRaids/data.lua` from Kawa's PC
   (`C:/World of Warcraft/_forever_/Interface/AddOns/`), the CurseForge site blocks downloads from the cloud.
2. Same folder: Dungeon Journal's `ForeverDungeonJournal/Systems/Raids.lua` (`local LOOT = {` and `RAID_TRASH`).
3. softres.it: `https://softres.it/gear-sim/raids` (open the site in the desktop browser first) is the whole raid list as data.
   Wowhead: start with the zone page (`wowhead.com/forever/zone=16871` Barrow Deeps, `16597` Hyjal): its Drops tab names the boss
   of most items in one page. Dungeon zone numbers: Wowhead's Zones page. Item pages last: after about 40 page reads in a few minutes,
   Wowhead asked for a human check (2026-12-24). Stop there, never work around it.
   For one item, open `wowhead.com/forever/item=<id>` in the desktop browser; the "Contained in" / "Dropped by" tabs
   name the boss. Go slowly (one page every 2-3 s): fast bursts get the browser blocked for a few minutes.
4. Run `lua5.1 tools/gen_loot.lua <data.lua> <AtlasLoot version>`, then compare boss by boss and update
   `RAID_FIXES`.
