# Hyjal Summit (20 players)

## Update 29 Dec 2026: full recheck, new card format (this wins over the notes below)
Sources: Umbral Market (kill logs, up to 28 Dec), Classic WoW Forever (22 Dec), ConquestCapped (29 Dec), Blizzard's hotfix list (nothing on raids since 18 Dec).
- **Old Gloomlurker**: standing 30 yd away for Gruesome Wail is impossible, the mist hides everything beyond ~24 yd.
- **Council**: the 4 auras, Sunfire, the cat's bleeds, the patch after Moonfire (+25% arcane), 25% more damage on Baelin while stunned.
- **Anara**: damage of both Fires and both Marks, Collapsing Star. Her health (~1.16M) is our own sum. **Minderel**: Lucent Beam, Glaive, Sentinels, Wither, Cyclone.
- **Stillwind**: Chilling Blade stacks. **Kathris**: Soul Vigor. **Battalion**: Fel Fire, Poison Spear. **Gharalis**: Miasma. **Sylvestris**: Shoot.
- Health: Council ~2.1M shared, Wild King ~2.4M, Sylvestris ~2.0M shared, Stillwind ~1.6M, Battalion 486k / 529k / 429k, Minderel ~914k,
  Gharalis ~600k twice. Bandalar, Ancient of Decay, Kathris and Nythus: published nowhere.

## Update 27 Dec 2026: compared with a third source
Source added: [Classic WoW Forever](https://classicwowforever.com/boss-guides/) (CC BY 4.0, adapted). No raid hotfix after 18 Dec.
- **Gharalis**: Piercing Wail at 40% stuns the RAID, not Kathris (Umbral says the same). Pools: 40 s (Umbral) or all fight. No pull before the
  4th pearl, no Feign Death or Distract: stuck in combat.
- **Old Gloomlurker**: Foglurker held beside the raid, in taunt range. Drawing changed. Threat after Mournful Blow: spell text and
  Classic WoW Forever say cleared, Umbral says not.
- **Ancient of Decay**: one breath only (settled). **Battalion**: a commander leaves ~10 s after the next one joins (settled); boulder into the wall.
- **Sylvestris**: tank's back to the ruin; lightning only within 10 yd of the bird, not on the whole raid. Bird at 80% in 2 of 3 guides.
- **Kathris**: which wall and how close the marked players stand: 2 ways. **Anara**: ranged far or close: 2 ways.
- **Minderel**: Ala'ro at 90-95%, 2-3 tanks; Faerie Fire swap in 2 of 3 guides. **Stillwind**: ice trick now in 2 of 3 guides.
- **Council**: 4 tanks, or 3 + a warlock on Starsong; price of the pile (auras). **Nythus**: fear or Freezing Trap on late brambles.
- **Wild King**: never the same form twice in a row; spirits 10 yd in 2 of 3 guides. **Bandalar**: dispel marked players first.

## Update 24 Dec 2026: all 13 bosses checked
Sources: Blizzard thread 2403040 (last Hyjal hotfix: 17 Dec), Umbral Market (kill logs, 22 Dec), ConquestCapped (18-23 Dec),
Wowhead spell data. Entrance: /way 89.0 32.0. 11 position drawings redrawn.
- **Bandalar**: 7 treants. Roots 3 s before Heaven's Wrath: dispel all five at once.
- **Ancient of Decay**: no Marked for Detonation. Sick players left, raid right. One breath in the logs, two per ConquestCapped.
- **Time-Lost Battalion**: health 486k / 529k / 429k; next commander at 50%; they come back one by one, not together.
- **Sylvestris**: bird lands at 80%, she mounts at 60% (ConquestCapped: ~75%). Shared ~2.0M.
- **Old Gloomlurker**: Horror ~39k health (we said ~52k). It never moves: move the boss. Mournful Blow clears threat per the
  spell text (Wowhead 1306438), not per Umbral.
- **Gharalis**: the water boils after each Boiling Scream (3,093 every 0.5 s, Wowhead 1328846): wait 2 s before washing.
- **Kathris**: marks at 30/20/10% (5, 8, 10 players), back wall 50 yd away, 6 yd apart. Slows do nothing on the ghosts.
- **Anara**: a fixed clock; dispel the tank's Fire within 4 s; Singularity at 2:20.
- **Minderel**: ~914k. Stop short of full on Ala'ro until both Huntresses are dead. Never tank the Druid of the Claw.
- **Tracker Stillwind**: ~1.6M. Fire and frost weapons swap every 46 s. Ice in the middle against the wind (Umbral only).
- **Council**: Mave casts Tranquility, not Baelin. ~2.1M shared (we said ~2.5M). Pile of three, Starsong aside.
- **Nythus**: one pile + 1-2 baits; ends at 10%; double damage once, at 1:26. No Marked for Detonation.
- **The Wild King**: Dreamfall 85%, spirits 65%, Wild Form 45%. Forms in random order.

## Update 2026-12-21 (verified, after the 10-17 Dec hotfixes)
- **Layout** (Warcraft Tavern, ConquestCapped, Talents Forever, MMOnster agree): Bandalar first; three wings in any
  order: **Verdant Labyrinth** (east: Ancient of Decay, Time-Lost Battalion, Sylvestris Dusksong), **Undergrove**
  (north: Old Gloomlurker, Gharalis, Kathris), **Southern Peaks** (south: Anara Chillwind, Elder Minderel, Tracker
  Stillwind). The **Rootspire** (Council of Thorns, Nythus, The Wild King) opens when all 9 wing bosses are dead.
  The Wild King is the last boss (warcraft.wiki.gg).
- **Suggested route** (ours): Bandalar > Verdant Labyrinth (short, cut 30-40% on 16 Dec) > Undergrove > Southern
  Peaks (most wipes in week 1) > Rootspire.
- Boss pages in game (Data/Guides.lua) start with **DO THIS** (4 lines) and **LAST CHANGES**; each has a
  **POSITIONS** drawing (own work: docs/raids/maps/*.svg, tools/make_raid_maps.py).
- Sources: ConquestCapped boss guides (updated 18-20 Dec), Blizzard hotfix thread 2403040 (10-18 Dec; no Hyjal
  change on 18 Dec), Kami Labs (16 Dec notes vs game). Full player guide with the same drawings: project file
  knowledge/raids/hyjal-summit/hyjal-summit.md.
- The notes below are the original 2026-12-10 notes (some superseded above).

# Original notes — UNVERIFIED (2026-12-10)

At the top of Mount Hyjal, near Nordrassil. 20 players, level 60, 13 bosses, no attunement. This is **not**
the Burning Crusade raid: old TBC guides do not apply.

**Layout.** Start with **Bandalar** (the guardian). Then three paths (the Verdant Labyrinth, the Undergrove,
the Southern Peaks, per a quest), in any order; all three open the end. The last boss is probably
**The Wild King** (not confirmed yet).

Suggested group: 2 to 3 tanks, 4 to 5 healers.

## 1. Bandalar, Summit Guardian (centaur) — killed on opening night
- A 60 s cycle that repeats: **Force of Nature** (6 elite treants, the first ~20 s after the pull), then
  ~25 s later **Entangling Roots** (~5 players, magic, dispel), then **Heaven's Wrath**.
- **Wild Slash** every 20 s in front of him: only the tank in front.
- **Heaven's Wrath**: 3 players with blue lightning; within 6-7 s leave the circle, each in a different
  direction, let it blow, come back.
- **Thorns Aura**: hitting the boss hurts back (the raid's biggest damage source).
- Main tank at the platform's edge, boss facing out. Off-tanks gather the treants next to the boss; the raid
  AoEs them. Around 10 %, all on the boss (the treants vanish).
- Dispel first the rooted players who also have Heaven's Wrath.

## 2. Ancient of Decay — killed on opening night
- **Mycosis**: almost half the damage, kills players.
- **Marked for Detonation**: a marked player will explode (move away).
- Also: Rotting Breath, Putrid Strike, Spore Explosion.

## 3. Time-Lost Battalion — no data yet
- A group of enemies. **Time-Lost Arrow**: physical shots at 50 yd, stay spread.

## 4. Sylvestris Dusksong — no data yet
- Shares her health with "Stormwraith". Elune's Grace, Stormcharged.

## 5. Old Gloomlurker — killed on opening night
- Mist (**Unnerving Mist**): you only see up close. Whoever sees the add first marks it.
- **Beseech the Mists** (~every 44 s): a **Mist-Forgotten Horror** (~75,000 HP) appears away from the boss
  and hurts the raid while it lives. Kill it before the next one.
- The boss heals 10 % a second near himself (Renewing Fog): never bring the add to the boss.
- Tank: boss in the middle, not moving. 1-2 healers stay with him, the rest follow the raid to the add.

## 6. Gharalis the Abyssal — killed on opening night
- **Rotting Spit** (~every 17 s): purple pool, step out.
- **Boiling Scream**: damage on the whole raid for 30 s; raid healing.
- When Gharalis hits 0 %, **Kathris** appears ~30 s (all on her), then Gharalis rises undead; kill him again.
  Two tanks trade. Mind the water at the island's edge.

## 7. Kathris the Haunted
- **Shriek** (~every 10 s): interrupt it, rotate 3 to 5 interrupters.
- **Shrouding Bolt** on the tank stacks: tank swap.
- **Haunt**: channel on the whole raid, keep the big raid heals.
- **Tortured Mind** (magic): dispel at once. **Soul Rip: NEVER dispel** (hurts and spawns a phantasm).
- At 40, 30, 20 and 10 %: **Soul Tether**, souls walk to the boss; each soul that arrives hurts and fears the
  raid. Gather them in one spot, stun, AoE.

## 8. Anara Chillwind (priestess, Southern Peaks)
- Switches between a Lunar and an Umbral phase. 2 tanks, dispels are essential.
- **Lunar Mark / Umbral Mark**: the marked player steps out, gets dispelled, comes back. A star (slows) or a
  **black hole** (death on contact, stays all fight) is left there: drop it far from the raid.
- On the tank, a fire debuff (~every 31 s, 20 s) explodes at the end or when dispelled: the tank steps out
  first, tank swap.
- **Singularity** (late in the fight): the top killer; run outward.

## 9. Elder Minderel — no data yet
- Can be frozen in ice, then weak to fire (Crystallize).

## 10. Tracker Stillwind — no data yet
- A hunter switching between bow and blades. Heal **Serrated Barb** at once.

## 11. Council of Thorns — killed, no published tactic
- Four druids at the same time.

## 12. Nythus the Dreambound — no data yet
- The Emerald Dream drains him; when he wakes he takes double damage.

## 13. The Wild King (Valdrus Blackthorne) — no data yet, probably the last
- Wild god forms, wild spirits from 60 %, wild form from 45 %.

## Update 13 Dec 2026 (Ctrl Alt Flex)
- Ctrl Alt Flex Hyjal full guide youtube.com/watch?v=4BrHsKipUDY: tips on screen only (no transcript), source = umbralmarket.com/forever/guides/hyjal-summit; PDF positioning guide on Google Drive (not readable as text here).
- Umbral (13 Dec): still no health values or first-kill tactics for Battalion, Sylvestris, Minderel, Stillwind, Council, Nythus, Kathris. Added Battalion arrow numbers and Nythus spell list.
- 13 Dec: Kawa uploaded Ctrl Alt Flex "WoW_Forever_Hyjal_Summit_Positioning_Guide.pdf" (updated 12 Dec, after hotfixes; cites Warcraft Tavern, Conquest Capped, timesaver.gg, first-kill footage). Pages for Battalion, Sylvestris, Kathris, Minderel, Stillwind, Council, Nythus rewritten from it (own words, facts only). Still no boss health values anywhere.
