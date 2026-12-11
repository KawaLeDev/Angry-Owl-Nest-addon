# Recipe drop data: where it can come from (proposal, 2026-12-11)

Status: **proposal, waiting for Kawa's choice.** No code yet.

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

## 6. Recommendation (Pareto first)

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
