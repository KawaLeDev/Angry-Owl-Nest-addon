# Raid loot tables: sources and how to refresh

The soft reserve lists (and every "drops from" line) come from `AngryOwlNest/Data/Loot.lua`.
It is built by `tools/gen_loot.lua`. Last refresh: **2026-12-19**.

## Sources (the 3 Forever raids: Barrow Deeps, Hyjal Summit, Onyxia's Lair)
1. **AtlasLoot Classic Forever** v1.7.4 (Sliccer, GPL v2): the base list.
2. **Dungeon Journal** add-on 3.0.13 (Exehn): boss by boss lists, checked in game by its community.
3. **Wowhead Forever**: which boss (or boss chest, e.g. "Del'lynar's Effects") players really looted the item from.

Rule when they disagree: Wowhead drop data wins, then Dungeon Journal, then AtlasLoot.
Only item numbers are used (facts). No text, picture or description is copied.

## What changed on 2026-12-19
- Barrow Deeps: 4 bosses added (Del'lynar Songwood, Ravus and Darlissa, Sonya Darkhallow, Umbrinoth).
  Before, only 5 of the 9 bosses had loot. Parallax (the 2% haste staff) is on Del'lynar Songwood.
- Hyjal Summit: the "Boss not confirmed yet" list is gone: every item sits on its boss.
  Dreamless Sky Epaulets: Nythus the Dreambound (Wowhead), not Gharalis.
- Both raids: the 28 new recipes (Formulas, Patterns, Plans, Schematics) dropped by trash are in "Trash".
- Onyxia: Onyxia Hide Backpack, Head of Onyxia, Mature Black Dragon Sinew, Draconic for Dummies added.

## Guesses (no source names the boss yet)
| Item | Placed on | Why |
|---|---|---|
| Bracers of Unending Watch | Sonya Darkhallow | Warden theme |
| Talons of the Iron Raven | Sonya Darkhallow | item level 75, last boss |
| Drazhuul, Harvester of Empires | Umbrinoth | demon theme |
| Skullforged Pauldrons | Umbrinoth | demon theme |
| Warplate of Burden | The Wild King (Hyjal) | no data at all; last boss |

Also from one source only (Dungeon Journal, no Wowhead data yet): Umbrinoth's Demonhide Harness and Grips of
Tortured Worlds; AtlasLoot's Umbrinoth items Pit Lord Pauldrons, Felclaw Gauntlets, Doomseer Breastplate.
If a guess is wrong, change its line in `RAID_FIXES` (tools/gen_loot.lua) and rebuild.

## How to refresh (for Claude)
1. Get AtlasLoot's `AtlasLootClassic_DungeonsAndRaids/data.lua` from Kawa's PC
   (`C:/World of Warcraft/_forever_/Interface/AddOns/`), the CurseForge site blocks downloads from the cloud.
2. Same folder: Dungeon Journal's `ForeverDungeonJournal/Systems/Raids.lua` (`local LOOT = {` and `RAID_TRASH`).
3. Wowhead: open `wowhead.com/forever/item=<id>` in the desktop browser; the "Contained in" / "Dropped by" tabs
   name the boss. Go slowly (one page every 2-3 s): fast bursts get the browser blocked for a few minutes.
4. Run `lua5.1 tools/gen_loot.lua <data.lua> <AtlasLoot version>`, then compare boss by boss and update
   `RAID_FIXES`.
