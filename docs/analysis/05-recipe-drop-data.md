# Recipe drop data: where it can come from (proposal, 2026-12-11)

Status: **short term done (D50)**: drop locations without rates, from AllTheThings' Forever database (MIT),
in `Data/Sources.lua`. Refresh: re-run `tools/gen_sources.py` (steps in its header). Drop rates stay a
**long-term plan, low priority** (Kawa, 2026-12-11).

Kawa's direction (2026-12-11): drop the guild loot-counting idea. Long term: an AtlasLoot-like layer inside our
add-on that adds drop source, location and rate to the tooltip of **any** item link, with data refreshed by a
companion app + the Discord bot (they have internet; the add-on does not).

Goal: for every recipe the add-on can link (Farm and Crafting pages), show **which mob drops it, where, and how
often**, or which vendor sells it, and keep that up to date as WoW Forever changes.

## 1. What the add-on shows today

- `Data/Recipes.lua` (2,490 recipes, 193 KB) comes from the client's own game files (through GuildOS's catalog).
  It knows what a recipe makes and needs. It knows **nothing about drops**.
- A Farm goal shows a drop location only when an officer typed it in the goal's note.
- The drop lines Kawa sees on dungeon recipes come from **another add-on** (it reads the in-game Dungeon Journal,
  which lists boss loot only, with no rates). Open-world drops (example: Formula: Enchant Bracer - Superior
  Strength, Deadwind Warlock, Deadwind Pass) are not in the journal, so nothing shows.

## 2. A fact that shapes everything

**Drop rates are not in the game files.** Loot tables live on Blizzard's servers. Every drop rate on every site
(Wowhead, Metaforge, add-ons) is a **count made by players**: "this mob was looted N times, the recipe dropped
M times". So any source is an estimate, and it changes when Blizzard hotfixes loot.

Proof that counting works on Forever: the add-on WorldCodex (made only for Forever 1.60.1, updated 2026-12-09)
records loot in game and shares it with the guild. So the loot APIs are **not** blocked by Midnight's secret
values. (Still to test ourselves in game before building.)

## 3. Sources that cover WoW Forever (checked 2026-12-11)

| Source | Forever? | Drop mob + zone | Drop rate | Reuse rules | Verdict |
|---|---|---|---|---|---|
| **Our own guild's loot** (add-on counts it) | Yes, exact | Yes | Yes (our kills only) | Ours, no limit | Safe. Slow to fill for rare drops (0.9% = ~110 kills per drop). |
| **Metaforge** (metaforge.app/wow-forever) | Yes, Forever section | Yes (checked: Deadwind Warlock, Deadwind Pass) | Yes (0.9% on the example) | Free API for "personal, hobby and community projects"; **visible credit required wherever the data appears**. Forever API endpoints not listed publicly (only ARC Raiders ones are). Terms page did not load. | Best ready-made data. **Needs a yes from Metaforge first.** |
| WorldCodex community data | Yes | Yes | Yes, with sample size | GPL v3 | Good data, but copying it forces our add-on from MIT to GPL v3. |
| AtlasLoot Classic Forever | Yes (has world drops) | Partly | Partly | GPL v2 | Same licence problem. Recipe coverage unclear. |
| warcraft.wiki.gg Forever recipe pages | Yes | Rarely (mostly "Drop" / "Vendor") | No | CC BY-SA 4.0 (credit + share-alike) | Too thin for our goal. |
| Emulator databases (cmangos, TrinityCore) | **No** (vanilla / TBC data) | Yes | Yes | GPL | Wrong game: Forever added and moved recipes. Reject. |
| **AllTheThings** (ATTWoWAddon/AllTheThings, `.contrib/.db/forever`) | Yes, Forever folder, updated daily | Yes (dungeon, boss, zone, mob, vendor, quest) | No | **MIT**: reuse allowed with the copyright notice | **Used since D50** for locations. |
| Wowhead (wowhead.com/forever) | Yes | Yes | Yes | No public API; reusing their database is not offered. Kawa prefers to avoid. | Reject. |

## 4. Size and loading

Estimate (assumption: about 400 to 900 recipe items that drop or are sold; keep the **top 5 mobs** per recipe,
plus a "world drop" flag when many mobs drop it):

- Data file: about **120 to 250 KB** of Lua, the same order as `Recipes.lua` (193 KB) that we already ship.
- Game memory: under 1 MB. Load time: a few milliseconds. Members will not feel it.
- AtlasLoot-style add-ons split their data into **load-on-demand** sub-add-ons (separate folders that load only
  when you open that page). We only need that if the file grows past ~1 MB (for example, every item in the game).
  For recipes only: one file in the main add-on is enough.

## 5. Keeping it fresh automatically

1. `tools/gen_drops.py` downloads the data (Metaforge API, with a polite delay: free tier = 20 requests per
   minute), keeps recipes only, and writes `AngryOwlNest/Data/RecipeSources.lua` (with the source credit at the
   top and a "data date" shown in game).
2. A GitHub Action (`refresh-drops.yml`) runs it **every Monday** (and on a button). If the data changed, it
   runs the tests and opens a pull request "Drop data refresh YYYY-MM-DD" with a short summary
   (recipes added, rates changed).
3. Kawa (or a session) merges it. The dev build updates by itself; a public release still needs Kawa's go.

One-time setting for Kawa: GitHub > repo **Settings > Actions > General > "Allow GitHub Actions to create and
approve pull requests"**.

## 6. How the others do it (checked 2026-12-11)

- **Dungeon Journal**: built into the game. An add-on can read it (boss, dungeon, item), but it has only boss loot
  and **no rates**. That is what Kawa's other add-on shows. Free for us to read too, no permission needed.
- **Wowhead Looter + Wowhead Client**: the Looter add-on records what you loot, the desktop Client uploads it,
  Wowhead counts it across thousands of players and computes rates. WoW Forever supported since 2026-09-17.
  The data is Wowhead's; they offer no way to reuse it.
- **AtlasLoot (Forever forks)**: data is **bundled** in the add-on, written once from a database and updated by
  new releases. "AtlasLootClassic Continued (All Forever Loot)" updated 2026-12-11 for 1.60.1, "All Rights
  Reserved", no source named. "AtlasLoot Classic Forever" is GPL v2. Neither can be copied into our MIT add-on.
- **WorldCodex** (Forever only, GPL v3): records loot in game, players upload an export string to their website,
  the next release bundles the community data. Same model as Wowhead, at small scale.
- **Companion apps** (known pattern: WeakAuras Companion, TSM desktop app): the desktop app downloads data and
  **writes a Lua data file into the AddOns folder**; the game loads it at the next login or /reload. That is how a
  companion could refresh our drop data without a new add-on release.

## 7. What our add-on would need (long term)

1. **Tooltip lines** on every item link: already possible, `UI/Tooltips.lua` hooks item tooltips
   (TooltipDataProcessor). Add "Drops: <mob> (<zone>) <rate>" and "Sold by: <vendor>" from a data table.
2. **A data table** `Data/ItemSources.lua` (or a load-on-demand sub-add-on if we cover every item, not just
   recipes; recipes only = ~120-250 KB, every item could reach several MB).
3. **A data source we may legally reuse**. This is the real blocker, not the code. In order:
   a. Metaforge (Forever drops + rates, free API for community projects, credit required): ask permission.
   b. Dungeon Journal (in game, free): boss drops and location, no rates. Cheap first step.
   c. GPL v3 relicence to reuse WorldCodex community data: Kawa's call.
   Wowhead: no.
4. **Refresh**: first a weekly GitHub job that rebuilds the table (section 5); later the companion writes the same
   file on members' PCs, so data updates without a release.

## 8. Earlier options (2026-12-11 morning; guild counts dropped by Kawa) (Pareto first)

**Option A (recommended): Metaforge data + our own guild counts.**
- 80% of the value, fast: the bundled table from Metaforge, refreshed weekly. Shown in the recipe tooltip and
  Farm page: "Drops: Deadwind Warlock (Deadwind Pass) 0.9%", plus "Data: metaforge.app, <date>".
- Then the guild layer: the add-on silently counts what members loot (members do nothing, rule D29) and shows
  "Guild: 2 drops in 230 kills". Exact for Forever, follows hotfixes, owned by us.
- Blocker: ask Metaforge (their Discord) whether a free, open-source add-on may use their Forever data with a
  credit line, and which API endpoint serves Forever drops. If they say no: go straight to Option C.

**Option B: switch our licence to GPL v3 and reuse WorldCodex's community data.** Legal and rich, but it changes
the add-on's licence (anyone could then reuse our code only under GPL). Kawa's call.

**Option C: our own guild counts only.** 100% ours, zero permission needed, but rare recipes stay empty for
weeks, and drops from zones nobody farms never appear.

Sources: metaforge.app/wow-forever (recipe page "Formula: Enchant Bracer - Superior Strength", api-access page),
curseforge.com pages of WorldCodex, AtlasLoot Classic Forever, WhatItDrops, LootInsight Forever,
warcraft.wiki.gg (Forever alchemy recipes; Warcraft_Wiki:COPY).
