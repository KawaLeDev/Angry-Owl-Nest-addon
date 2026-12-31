----------------------------------------------------------------------
-- Angry Owl Nest - The cards of the 23 raid bosses (Encyclopedia > Raids, D158)
--
-- One card per boss, in our own words, checked on 29 December 2026: Umbral Market (kill logs), Classic WoW Forever
-- (classicwowforever.com/boss-guides/, CC BY 4.0, adapted), ConquestCapped, Blizzard's hotfixes. Sources: docs/raids/*.md.
-- docs/UI.md 5b has the standard: an ability has ONE row and is explained only there; tactics never repeat it.
--
--   hp         health, on the first tile (left out = no source gives it)
--   text       DO THIS (4 lines of at most 120 letters: the raid briefing starts from them), THE FIGHT ("- when: what"),
--              YOUR ROLE (Tanks / Healers / Damage, points under each), GOOD TO KNOW. At most 2000 letters: officers can
--              edit it in game (Modules/Guides.lua TEXT_MAX). "Not sure:" = the sources disagree.
--   abilities  one line each, read by Guides.Abilities:
--                = Boss or part of the fight | its role in one line | spell id of its icon
--                @ aura | what to do about it         (! instead of @: the dangerous one, in red)
--                * Name | spell id | damage type | tags | who, when | what it does | what to do
--              damage type = a GuideReader.DAMAGE key: the icon when the game does not know the spell.
--              tags: I interrupt, M magic, P poison, C curse, D disease, T Tranquilizing Shot, G purge, S tank swap, B burst
--   changes    the last hotfixes, at the bottom of the card
----------------------------------------------------------------------
local _, ns = ...
local C = {}
ns.RaidCards = C

----------------------------------------------------------------------
-- Hyjal Summit
----------------------------------------------------------------------
C["bandalar"] = {
text = [[
DO THIS
- Boss at the platform edge, facing OUT: Wild Slash hits only the tank.
- Dispel the 5 ENTANGLING ROOTS at once: HEAVEN'S WRATH comes 3 s later. Marked players first.
- HEAVEN'S WRATH on you (3 players): run to the edge, alone, 10 yd from everyone. No dispel.
- Off-tank brings every Treant wave to the boss: the raid cleaves both.

THE FIGHT
- Before: 3 or 4 markers around the edge, so marked players know where to run. Name the dispellers.
- 0:00: The tank turns him at the edge. Nobody hits him before that.
- 0:20: Seven Treants, then every 61 s. Kill each wave before the next one: two together bury the healers.
- 0:47: Roots, then Heaven's Wrath 3 s later. Same loop every 61 s.
- 10%: All on the boss: the Treants vanish when he dies.

YOUR ROLE
Tanks (2-3)
- One on the boss, one or two on the Treants.
- Boss tank marked by Heaven's Wrath: stay, and step back 8 yd.
Healers (4-5)
- Only priests and paladins can dispel the roots.
- Group heals on the melee all fight: Thorns is the biggest damage here.
Damage
- Area damage on the Treants when they stand at the boss.
- Melee low on health: hit the Treants for a while, they have no Thorns.

GOOD TO KNOW
- Bring 2 or 3 magic dispels, Goblin Sapper Charges, a Nature Resistance Totem or Aspect of the Wild.
- Nothing to interrupt. Some guides warn of a Tranquility: no kill log shows it.]],
abilities = [[
* Wild Slash | 1250494 | nature | | tank, first 0:13, every 21 s | 1 s cast, 15 yd cone, ~4,500-5,400. | Only the tank stands in front. Keep the tank full.
* Force of Nature | 1250316 | adds | | 7 Treants, first 0:20, every 61 s | They wake up around the platform and run at healers and ranged. | Off-tank brings them to the boss, area damage there.
* Entangling Roots | 1250381 | nature | M | 5 players, first 0:47, every 61 s | 3 s cast, rooted for 9 s. | Dispel all five before Heaven's Wrath lands.
* Heaven's Wrath | 1250387 | nature | | 3 players, first 0:51, every 61 s | Explodes after ~6 s: ~2,200-2,500 to everyone within 10 yd. | Run to the edge, away from the two others, then come back.
* Thorns Aura | 1250462 | nature | | melee, all fight | Every hit on him sends back ~75-80. | Healers keep the melee topped up.]],
changes = "15-16 Dec: health unchanged. -30% melee, Thorns Aura -40% (and -15% on 15 Dec), Heaven's Wrath -25%, Wild Slash -25%, Treants -20% melee.",
}

C["ancient-of-decay"] = {
text = [[
DO THIS
- Clear the trash pack on the left first. Boss faces away from the raid.
- MYCOSIS on you: walk out to the LEFT, then get cured there. Never step on an old patch: you catch it again.
- PUTREFACTION (0:27, every 51 s): the whole raid walks ~35 yd to the RIGHT and keeps moving.
- Tanks swap on every ROTTING BREATH (-25% healing, stacks). One comes right after Putrefaction.

THE FIGHT
- Before: Two markers: the cure spot ~20 yd out on the left, and the next tank spot. Boss at the edge, facing out.
- 0:11: First Mycosis: sick players go left. The raid only ever moves right, so its ground stays clean.
- 0:27: First Putrefaction. All walk together, tanks and boss too: whoever runs ahead stands in new mushrooms.
- After: One loop of 51 s until the kill, under 3 min. Raid damage grows with every cure: don't drag it out.

YOUR ROLE
Tanks (2)
- Swap after each Rotting Breath.
- Move with the raid during Putrefaction.
Healers (4-6)
- Cure Mycosis only once the player is out on the left.
- Tank full before each Putrid Strike. Players with many Spore-Scarred stacks first.
Damage
- Walk with the raid, never stop next to a mushroom.
- Melee: off the fungus patches.

GOOD TO KNOW
- Bring 2 or 3 disease cures: priest, paladin, shaman (a druid can't). NO Disease Cleansing Totem: it cures in the middle of the raid.
- Greater Nature Protection Potion at Putrefaction. Nature Resistance Totem or Aspect of the Wild.
- Only ONE breath here. The second one listed by a guide is in no kill log.]],
abilities = [[
* Mycosis | 1258971 | nature | D | 3 players, first 0:11, every 13 s | 165 per second for up to 5 min. Once cured, it leaves a patch of fungus that infects whoever steps on it. | Walk out to the left, then get cured.
* Spore-Scarred | 1258753 | nature | | cured players | +20% nature damage taken per stack, 5 min. Nothing removes it. | Stay off the fungus: no extra stacks.
* Putrefaction | 1258974 | nature | | whole raid, first 0:27, every 51 s | 3 s cast, then 8 s: mushrooms grow under changing players. | Walk ~35 yd to the right together, keep moving.
* Spore Explosion | 1315458 | nature | | next to a mushroom | Bursts 5 s after it appears: ~1,950 within 5 yd, once every 3 s at most. | Stay 5 yd from every mushroom.
* Rotting Breath | 1258572 | nature | S | tank, first 0:16, every 18 s | 15 yd in front, ~3,150 and -25% healing received for 30 s. It stacks. | Face him outward. The other tank taunts after each one.
* Putrid Strike | 1258277 | melee | | tank, first 0:08, every 13 s | ~11,000 before armor. | Keep the tank full, above all with the healing debuff.]],
changes = "15-16 Dec: -35% health, -30% melee. Mycosis -40% (and -33% over time on 15 Dec). Half as many exploding mushrooms, Spore Explosion -60% and once every 3 s at most.",
}

C["time-lost-battalion"] = {
hp = "429-529k each",
text = [[
DO THIS
- Vaelorian > Basaltus > Astraea. At ~50% the next one joins. Then they come back ONE BY ONE, same order.
- Raid 8-10 yd apart all fight. Nobody in front of BASALTUS (Boulder Toss).
- Each commander who RETURNS runs at the healers (old threat). The free tank waits there and taunts.
- PRISMATIC AEGIS: everyone hits the shield. Dispel FEL KINDLING, decurse CURSE OF THE MOUNTAIN.

THE FIGHT
- 0:00: Vaelorian at the edge. The tank walks the Chaos Brand fire out to the side.
- 0:21: First soldiers, from the west, then every minute. Off-tank drags them into the raid, ranged kill the archers first.
- ~50%: The commander leaves after ~10 s: keep hitting, he comes back with the health he left with.
- Then: Basaltus faces the wall, so his boulder rolls away. Then Astraea.
- Return: One by one, same order. The next one joins when the current one is almost dead.

YOUR ROLE
Tanks (2)
- Tank 1: Vaelorian, Astraea, then Basaltus when he returns.
- Tank 2: soldiers, Basaltus, then Vaelorian and Astraea when they return.
Healers (5)
- Name who removes magic, curses and the dryad's poison.
- Raid full before each Avalanche Wave.
Damage
- Area damage on the soldiers while you hit the commander.
- Keep cooldowns for the Prismatic Aegis.

GOOD TO KNOW
- Bring 2 or 3 magic dispels (priest, paladin) and a curse removal (mage, druid) on Basaltus' tank.
- Greater Arcane Protection Potion when Astraea arrives.
- Vaelorian at 50% before 0:25? He leaves before his first Chaotic Attack.
- Not sure: the tank swap on Phasic Rend. Some swap at 2 stacks, others leave Astraea on one tank.]],
abilities = [[
= Vaelorian | First, ~486,000 health. Fire and a demon form. | 1291019
* Fel Kindling | 1290729 | fire | M | 5 players, first 0:14 | ~340-515 per second for 20 s, also to the players next to them. | Dispel all five at once. Step away from the others.
* Chaos Brand | 1290793 | fire | | tank, first 0:08, every 18 s | ~690 per second for 8 s. Fire drops where the tank walks. | Walk backward in one direction until it is over.
* Fel Fire | 1313148 | fire | | on the floor | The patches Chaos Brand leaves: ~1,000 per second. | Get out at once.
* Metamorphosis | 1291019 | fire | | himself, first 0:32 | A demon for 20 s. He throws Chaotic Attacks at random players: ~1,100-1,350 within 8 yd. | Stay 8 yd apart. Tank cooldown.
= Basaltus | Second, ~529,000 health. A giant: rocks. | 1291088
* Boulder Toss | 1291088 | melee | | in front of him, every 21 s | 2 s cast, ~3,200. It rolls where he faces and can hit twice. | Never stand in front. Step sideways when he turns.
* Avalanche Wave | 1291138 | melee | | whole raid, every 27 s | 4 s cast, ~600-1,500, all are thrown into the air. The second one is stronger. | Raid full when the cast ends.
* Curse of the Mountain | 1313152 | nature | C | his tank, every 16 s | After 5 s it roots everyone within 10 yd of the tank for 10 s, ~260 every 2 s. | Remove it within 5 s.
= Astraea | Third, ~429,000 health. Arcane, the hardest one. | 1291383
* Arcane Bloom | 1291383 | arcane | M | one player, every 16 s | Explodes after 5 s: ~3,000 within 10 yd, and a patch for ~1 min. Dispelled, it jumps to the next player (4 at most). | Run to an empty edge, 10 yd out, then dispel.
* Prismatic Aegis | 1291152 | arcane | B | herself | A shield of 60,000. While it holds: missiles, ~1,800-2,250 each. | Everyone breaks the shield. Shield Slam or Dispel Magic also stops the missiles.
* Phasic Rend | 1291146 | arcane | S | her tank, every 7 s | A mark for 10 s. When it runs out the whole raid is hit for ~600, more per stack. | The other tank taunts at 2 stacks. Heal the raid when it runs out.
= Soldiers | 2 to 4 night elves every minute: archers, a huntress, a dryad, sometimes a Druid of the Claw. | 1291629
* Summon Troops | 1291629 | adds | | first 0:21, every 60 s | Archers shoot players up to 50 yd away. | Off-tank brings them to the commander, all cleave them.
* Poison Spear | 1294189 | poison | P | one player and neighbours, every 15 s | From the dryad: ~1,100, then ~170 per second and a slow. | Cure it, kill the dryad.]],
changes = "15-16 Dec: all three commanders -40% health, -20% melee. Prismatic Aegis absorbs 60,000 (was 100,000) and hits 15% less. Fel Kindling on 5 players (was 6). Boulder Toss -60%. Chaotic Attack -25%, smaller splash. Phasic Rend -25%. Druids of the Claw -20% health, -50% melee.",
}

C["sylvestris-dusksong"] = {
hp = "~2.0M, shared",
text = [[
DO THIS
- She and her bird STORMWRAITH share ONE health pool. ELUNE'S GRACE = 99% less damage: hit the other one.
- RAIN OF ARROWS is the top killer (~2k per second): walk out at once. Raid 10 yd apart.
- CHARGED SHOT: tank's back to the ruin, cooldown. It clears threat: the other tank taunts as soon as it hits.
- RUINATION (curse, 5 players): mages and druids decurse within 15 s. Big cooldowns at 60%.

THE FIGHT
- 100-80%: Hit HER, the bird has Elune's Grace. Tank spot: the low round ruin with the white dead tree.
- 80-60%: The bird lands, the off-tank takes it. Hit the BIRD, she has Elune's Grace.
- 60%: She mounts the bird, nobody is shielded. Burn, all cooldowns.
- After 60%: One tank on each, side by side, backs to the ruin. Only tanks and melee within 10 yd of the bird.
- Always: After every move, go back to your own spot: a clump feeds Ricochet.

YOUR ROLE
Tanks (2)
- Stay in melee range of her, also after a leap: Shoot goes to the player with the most threat near her.
- Follow the bird when it leaps.
Healers (4-5)
- Give each mage and druid one or two groups for Ruination.
- After 60%: stand at 20 yd and spend all your mana.
Damage
- Look at the buff (Elune's Grace), not at the health.
- After 60%: ranged at 25-30 yd.

GOOD TO KNOW
- Bring 3 curse removals, a Nature Resistance Totem or Aspect of the Wild. Melee: Greater Nature Protection Potion at 60%.
- Not sure: the bird lands at 80% for two guides of three, ~75% for the third.
- Not sure: damage over time on the shielded one is wasted (Umbral) or useful (ConquestCapped).]],
abilities = [[
= Sylvestris Dusksong | The archer. She and the bird share their health (Everlasting Bond). | 1272771
* Charged Shot | 1272771 | melee | S | her tank, first 0:13, every 18 s | 4 s cast, ~7,800-9,300, a knockback, threat cleared. | Back to the ruin and a cooldown. The other tank taunts as soon as it hits.
* Ricochet | 1272758 | melee | | players, first 0:11, every 11 s | ~1,100-1,350, jumps to everyone within 10 yd. | Ranged and healers 10 yd apart.
* Rain of Arrows | 1272606 | melee | | one player's spot, first 0:25, every 25 s | ~2,000 per second, 10 yd, stays 20 s. | Leave on the first arrow, then spread again.
* Ruination | 1272973 | shadow | C | 5 players, first 0:53, every 34 s | Nothing for 15 s, then ~8,700-10,000 at once. | Mages and druids remove it before the 15 s end.
* Shoot | 1272941 | melee | | most threat near her | Her normal attack, ~1,450. | A tank always in melee range.
* Elune's Grace | 1272794 | holy | | the bird 100-80%, her 80-60% | 99% less damage taken. | Hit the other one: the health is shared.
= Stormwraith | The bird. Lands at 80%, carries her from 60%. | 1272959
* Storm Leap | 1272959 | nature | | random player, first 0:52, every 16 s | ~1,950 within 10 yd and a 30% slow for 10 s. | Stay spread. Tanks follow the bird, melee follow the tanks.
* Rupture | 1272982 | melee | | the bird's tank, every 11 s | ~1,500, then a bleed of ~620 per second for 10 s. | Heal through it.
* Lightning Aura | 1307007 | nature | | within 10 yd, from 60% | ~190 every 2.5 s, from many strikes. | Only tanks and melee stay close. Group heals on them.]],
changes = "15-16 Dec: -30% health each. Ricochet and Shoot -40%, Storm Leap -30%. Ruination: 5 targets (was 8), lasts 15 s (was 10), every 30-35 s.",
}

C["old-gloomlurker"] = {
text = [[
DO THIS
- The fight is IN the misty lake: leaving the water resets it.
- HORROR (every 44 s): turn round, all on it, dead in ~15 s. It never moves: the tank walks the BOSS 30 yd away.
- MOURNFUL BLOW: tank with the back against a big tree. The off-tank taunts at once.
- Raid in ONE group behind him. You only see ~24 yd: heal through GRUESOME WAIL, don't try to stand out of it.

THE FIGHT
- Before: 4 markers in an arc behind the raid help to call a Horror. Tank spot: a big tree in the water, north side.
- 0:00: The tank goes in first. The off-tank grabs the Foglurker and holds it beside the raid.
- 0:18: First Gruesome Wail, then every 18 s: group heals right after.
- 0:31: First Horror. The first to see it marks it, everyone turns round and kills it.
- 0:35: First Mournful Blow. Then the same loop until the kill.

YOUR ROLE
Tanks (2)
- Boss tank: walk him 25-35 yd away from each Horror.
- Off-tank: Foglurker, close enough to taunt the boss.
Healers (5)
- Heal the raid while a Horror lives and after each Wail.
- One healer watches the off-tank.
Damage
- Horror first, always. Then back to the boss.
- Never hit the Foglurker.

GOOD TO KNOW
- Hunters: Track Elementals shows the Horrors, Hunter's Mark calls them.
- One Horror more than doubles the raid damage, two make it four times as much.
- Known bug: some raids got "encounter still in progress" after the kill (10 and 13 Dec).
- Not sure: does Mournful Blow clear threat? The spell text and two guides say yes, Umbral's logs say no. Taunt anyway.]],
abilities = [[
= Old Gloomlurker | The boss, in the mist: you only see ~24 yd (Unnerving Mist). | 1271848
* Beseech the Mists | 1315307 | adds | | first 0:31, every 44 s | 3 s cast: a Mist-Forgotten Horror appears within 50 yd of him. | Look around during the cast and mark it.
* Mournful Blow | 1306438 | melee | S | tank, first 0:35, every 35 s | ~6,500 and a very long knockback. | Back against a big tree. The off-tank taunts at once.
* Gruesome Wail | 1271848 | melee | | whole raid, first 0:18, every 18 s | ~1,300-1,500 within 30 yd. | Stay in the group, group heals after it.
* Renewing Fog | 1289927 | nature | | adds within 30 yd of him | He heals them 10% of their health per second. | Keep him 30 yd away from every add.
= Mist-Forgotten Horror | The add that matters: ~39,000 health. It never moves, nobody tanks it. | 1271867
* Writhing Agony | 1271867 | nature | | whole raid, as long as it lives | ~340 every 3 s. Two Horrors hit twice. | Kill it in ~15 s.
= Foglurker | A beast like the boss, ~1.2 million health. Some raids get two, some none. | 1289927
* Heavy hits | | melee | | off-tank | It only hits hard. | Tank it apart, never kill it.]],
changes = "15-16 Dec: health unchanged. -30% melee, Mournful Blow -40%, Gruesome Wail -25%. Horrors -30% health. Writhing Agony every 3 s (was 2).",
}

C["gharalis-the-abyssal"] = {
hp = "~600k, twice",
text = [[
DO THIS
- REEKING MIASMA on you: wash it off in the water. But the water BOILS after each Boiling Scream.
- BOILING SCREAM: get out of the water, wait 2 s after it, then wash. Boiling water kills in 2 s.
- Husk > KATHRIS' ghost 30 s (all on her) > Husk again > Kathris to 40%: won.
- Before the pull: 4 pedestals, 1 pearl placed, 3 to bring from the lake (each lasts ~1 min).

THE FIGHT
- Before: Bring the 3 pearls. Don't touch him before the 4th pearl is in, and no Feign Death or Distract: raids got stuck in combat for half an hour.
- Husk: Walk him slowly along the edge, always the same way. Keep the MIDDLE clean: Kathris appears there.
- Ghost: 30 s. Everyone runs to the middle, the tank without a bleed takes her.
- Husk 2: Full health again, but he takes 20% more damage: cooldowns and potions you still have.
- 40%: Kathris at 40% stuns everyone and flees. Won. Raid full before it.

YOUR ROLE
Tanks (2)
- Swap or cooldown on each Vicious Bite.
- Move him on before melee stand in the pools.
Healers (5)
- Group heals on every Boiling Scream.
- Nobody can heal during the 8 s stun at 40%.
Damage
- Husk dead in under 50 s? Keep cooldowns for Kathris: she can reach 40% the first time, no second Husk.

GOOD TO KNOW
- Lake fish can be killed since 14 Dec: pull them off the pearl runners. Water Breathing for the runners, druids first.
- Bring Greater Nature Protection Potions and health potions.
- Not sure: the pools last 40 s in the logs (Umbral), all fight for Classic WoW Forever. Always walk on.]],
abilities = [[
= Gharalis' husk | The body, ~600,000 health each time. | 1263733
* Reeking Miasma | 1298627 | nature | | 3 players, first 0:14, every 18 s | A 30% slow, ~340 every 2 s to them and everyone within 8 yd. | No dispel: touch the water, then come straight back.
* Boiling Scream | 1263086 | melee | | whole raid, first 0:13, then every 20-35 s | 2 s cast, ~960, then ~160 every 2 s for 30 s. | Out of the water during the cast. Group heals.
* Boiling Water | 1328846 | fire | | in the lake, 2 s after each Scream | ~3,100 every 0.5 s. | Stay on the platform until the bubbles stop.
* Rotting Spit | 1263733 | nature | | 3 players, first 0:08, every 18 s | Slow globs, ~1,850. They leave pools of ~1,000 per second. | Move before they land, walk out of the pool.
* Vicious Bite | 1263129 | melee | S | tank, first 0:20, every 20 s | ~7,400, then a bleed of ~720 per second for 20 s. | Swap, or a cooldown.
* Abyssal Shield | | shadow | G | himself | No damage for a short time. | Try Purge or Dispel Magic.
* Unstable Possession | 1287664 | shadow | B | second Husk | Kathris is back in the body: he takes 20% more damage and deals 5% more. | Burst him now.
= Kathris' ghost | Out for 30 s when the Husk dies. She then starts her own fight at 40%. | 1287735
* Piercing Wail | 1287735 | shadow | | whole raid, at 40% | An 8 s stun, she flees: the fight is won. | Raid full before 40%.]],
changes = "15-16 Dec: health unchanged. -30% melee. Boiling Scream -30% (and -20% on 15 Dec). Reeking Miasma every 2 s (was 1.5). Vicious Bite -40% hit, -50% bleed. Kathris hits 25% less here. 14 Dec: the lake fish hit much less hard.",
}

C["kathris-the-haunted"] = {
text = [[
DO THIS
- SOUL TETHER at 30%, 20%, 10%: 5, 8, then 10 players are marked and each leaves a ghost.
- MARKED: run to the BACK WALL, 50 yd from her, 6 yd from each other. Then leave your puddle.
- Kill every ghost before it reaches her. Stuns work, slows don't. Holy Wrath is the best.
- Interrupt EVERY SHRIEK (0:07, then every 21 s). Decurse TORTURED MIND at once.

THE FIGHT
- Before: Pick ONE wall and put 3 markers on it, ~30 yd apart. Two interrupters in a fixed order.
- 40%: She starts at 40% health and stays in the middle.
- 30%: First Soul Tether. The whole raid leaves the middle as she casts it, and comes back when the 30 s are over.
- 20%: Same, 8 players, at the next marker along the wall.
- 10%: 10 players. Ghosts first, unless she dies in the next 18 s.
- After each: Haunt, Bolt and Shriek come within seconds: the interrupter must be back.

YOUR ROLE
Tanks (2)
- Swap on Shrouding Bolt if it hurts. One tank can do it.
- Fear Ward or Tremor Totem before each Soul Tether.
Healers (4-5)
- Don't dispel the mark (Soul Rip): it hurts you and the ghost comes anyway.
- Group heals on Haunt and Malady.
Damage
- Area damage and stuns on the ghosts, all together.
- Mages, druids: Tortured Mind first.

GOOD TO KNOW
- Bring 2 or 3 curse removals, Shadow Protection, Shadow Resistance Aura. Greater Shadow Protection Potion at 10%.
- Not sure: marked players 6 yd apart at the back wall (Umbral), or all in one pile at the wall by the entrance (Classic WoW Forever).]],
abilities = [[
= Kathris | All fight, in the middle of the room. | 1269872
* Shriek | 1269546 | shadow | I | whole raid, first 0:07, every 21 s | 2 s cast, ~2,300-2,800 and a 6 s silence. | Interrupt every one.
* Tortured Mind | 1289435 | shadow | C | 5 players, first 0:16, every 65 s | ~1,750. After 12 s the player is mind controlled. | Remove the curse at once.
* Haunt | 1269872 | shadow | | whole raid, first 0:21, every 51 s | ~760 per second for 5 s. | Group heals. It can't be avoided.
* Shrouding Bolt | 1269404 | shadow | | tank, first 0:05, every 45 s | ~5,000-6,600. The next one within 15 s hurts double. | Tank full.
= The ghosts | At 30%, 20% and 10%, for 30 s each time. | 1270498
* Soul Tether | 1270498 | shadow | | at 30%, 20%, 10% | For 30 s she only channels, and the ghosts walk to her. | All leave the middle. Every ghost dead before the end.
* Soul Rip | 1269555 | shadow | | 5, 8, then 10 players | The mark. After 5 s: ~1,900 within 6 yd (Fractured Soul), a 2 s stun, a puddle and a ghost. | Back wall, 6 yd from the next marked player.
* Fragmented Souls | | adds | | one per mark | They stand still 5 s, then need ~20 s to walk 50 yd. Each arrival: Malady, ~625-690 per second on the raid for 5 s, stacks, and +2% shadow damage for her. | Stun the front ones, kill them together.
* Shadow Vent | 1289433 | shadow | | where the mark went off | Burns 3 s later: ~650 per second, 10 yd, stays all fight. | Leave as soon as the stun ends.
* Aura of Fear | 1294620 | shadow | | within 8 yd, during Soul Tether | Fear for 3 s and ~650 per second. | Step back when she starts the cast.]],
changes = "15-16 Dec: -20% health. Ghosts -80% health (and -20% on 15 Dec). Tortured Mind -30%, 5 targets (was 7). Haunt every 15 s later, Shriek and Shrouding Bolt 5 s later; the Bolt's debuff lasts 15 s (was 25).",
}

C["anara-chillwind"] = {
hp = "~1.16M (sum)",
text = [[
DO THIS
- FIRE on the tank: walk 10 yd out, dispel within 4 s, other tank taunts. Until then she pulses 20 yd.
- MARKED (3 players): run to the outer wall, THEN dispel. Shadow voids 20 yd apart, never touch one.
- STARFALL: stand still, wait for the end of the cast, then all move 5-10 yd the same way round the ring.
- Kill her before 2:20: SINGULARITY pulls everyone in. If it comes, run outward at the START.

THE FIGHT
- 0:00: Moon half. A fixed clock, whatever her health. The strip along the outer wall stays free for the marks.
- 0:08: Fire on the tank, again at 0:40. Marks at 0:12, 0:34 and 0:58. Starfall from 0:18, every 18 s.
- 1:05: Lunar Cascade in the middle. Raid full, look behind you for old stars before the first hit.
- 1:21: Shadow half. Marks at 1:21 and 1:53, Fire at 1:31 and 2:03. No more Starfall.
- 2:20: Singularity, 15 s. Everything starts again at 2:31.

YOUR ROLE
Tanks (2)
- Fire on the other tank: taunt at once.
- Fire on you: 10 yd away from everyone, wait for the dispel, walk back in.
Healers (4-5)
- Name who dispels the marks and who dispels the tanks (priests, paladins).
- Raid full before 1:05.
Damage
- One voice calls Starfall.
- Physical damage: keep cooldowns for 1:16. Casters go on during Astral Bulwark.

GOOD TO KNOW
- To end before 2:20 the raid needs ~8,300 damage per second.
- Bring 3 or 4 magic dispels, healthstones and healing potions for the Cascade.
- Never leave her platform: the fight resets (17 Dec).
- The stone bridge behind her blocks the Cascade (2 guides).
- Not sure: ranged 25 yd behind her (Umbral), or all close together inside the ring (Classic WoW Forever).]],
abilities = [[
= Moon half | 0:00 to 1:16, arcane damage. | 1286114
* Lunar Fire | 1270650 | arcane | M,S | tank, 0:08 and 0:40 | ~2,000-2,400, then she pulses every 4 s: ~1,100-1,300 within 20 yd. Dispelled, it explodes ~2,500 within 10 yd. | Tank 10 yd out, dispel before the first pulse, the other tank taunts.
* Lunar Mark | 1271351 | arcane | M | 3 players, 0:12, 0:34, 0:58 | ~620-700 per second until dispelled. Leaves a Collapsing Star: ~470 every 2 s and a slow. | Outer wall first, then dispel, then step out of the star.
* Starfall | 1286114 | arcane | | players' spots, first 0:18, every 18 s | A star falls 3 s after the cast: ~2,100-2,500 within 3 yd. Three on one spot kill. | Wait for the end of the cast, then all move the same way.
* Astral Bulwark | 1271632 | arcane | | herself, 1:01 | Absorbs physical damage for ~12 s. | Casters go on, melee wait.
* Lunar Cascade | 1288388 | arcane | | whole raid, 1:05 | 3 hits of ~1,200-1,500, 3 s apart, each a knockback. | Raid full before. Walk back in after each hit. Healthstone.
= Shadow half | 1:21 to 2:31, shadow damage. | 1270651
* Umbral Fire | 1270651 | shadow | M,S | tank, 1:31 and 2:03 | ~2,600-3,200, pulses of ~2,300-2,800: twice as hard as the moon one. | Same as Lunar Fire, even faster.
* Umbral Mark | 1271352 | shadow | M | 3 players, 1:21 and 1:53 | ~1,100-1,200 every 3 s. Leaves an Umbral Void for 60 s: it pulls you in and its core can kill. | Outer wall, 20 yd from other voids. Dispel, then walk straight out.
* Singularity | 1293989 | shadow | | whole raid, 2:20 | Pulls everyone to the middle for 15 s. The danger is to be pulled into her or a void. | Run outward from the start of the cast, around the voids.]],
changes = "15-17 Dec: resets when the raid leaves the area. -10% health, -15% melee. Lunar Mark 3 targets (was 6), Lunar Fire -13%, explosions -20% and 10 yd (was 20). Starfall -30%, Umbral Mark -30%. Singularity ticks every 1 s (was 0.5).",
}

C["elder-minderel"] = {
hp = "~914,000",
text = [[
DO THIS
- Heal ALA'RO to 90-95%, not full: full = phase 2. First kill both HUNTRESSES, then the next Claw druid.
- Huntress at 50%, LUNAR RAGE: everyone out, 15 yd. This makes 65% of the deaths.
- DRUID OF THE CLAW: never tank it. Chain stuns, everyone kills it at once.
- Phase 2: decurse ENFEEBLE, cure BLOOM. Burst when he is frozen (+25% fire damage).

THE FIGHT
- Before: No heal on Ala'ro (25-30% health) before both tanks are ready: the first one starts the fight.
- Part 1: Huntresses 30-50 yd apart, first Sylandris (left). At 50% run out, go to the second, come back.
- 0:36: Druids on the ice platforms, every 30 s: 2 or 3 ranged per platform, the same ones all fight.
- 1:06: First Druid of the Claw, then every 60 s.
- Part 2: Fill Ala'ro right after a Claw druid died: up to 45 s of peace. Then all on Minderel.

YOUR ROLE
Tanks (2-3)
- One per Huntress, a third one collects the Sentinels.
- Never pull adds into the water: reset.
Healers (5)
- Ala'ro too low = he vanishes and the fight resets.
- Save mana for part 2: Moonfire is the biggest damage.
- Part 2: curse first, then Bloom, then Wither.
Damage
- Don't hit Minderel in part 1.
- Claw druid: a hunter kites it slowed, rogues and paladins stun in turns.

GOOD TO KNOW
- Bring stuns, fire damage for Crystallize, and cures for curse, poison and disease.
- Not sure: tank swap on Faerie Fire. Two guides of three swap, Umbral says no need.]],
abilities = [[
= Part 1: heal Ala'ro | Minderel is shielded. Two Huntresses (~251,000 health each) and waves of adds. | 1288471
* Lunar Rage | 1306794 | arcane | | each Huntress once, at 50% | 5 s cast, then ~2,400-3,200 per second within 12 yd for 15 s. | Everyone out, her tank too. Go to the other Huntress.
* Glaive | 1288471 | melee | | Huntress' tank, every 2 s | ~1,440, jumps to 2 players close by. | Ranged and healers stay well away from them.
* Lucent Beam | 1288490 | arcane | M | random players, first 0:16 | The spot burns after 3 s, for ~15 s: ~930. | Step off the spot at once.
* Berserk | 1331089 | melee | | Druid of the Claw, first 1:06, every 60 s | 5 s after it appears it hits for ~38,000. | Stun it until it is dead.
* Debilitate | 1293874 | nature | | Ala'ro, first 0:36, every 30 s | A Druid of the Talon on each ice platform drains him. | Ranged kill both as soon as they land.
* Strength of the Moon | 1307848 | arcane | | 2 Sentinels, first 0:24, every 20 s | They give each other and the rest +15% damage. | A tank collects them, area damage.
* Thorns Aura | 1288548 | nature | | Minderel, until Ala'ro is full | 99% less damage taken, and each hit hurts you. | Leave him alone.
= Part 2: kill Minderel | Starts when Ala'ro is full. The adds keep coming. | 1293889
* Crystallize | 1293889 | frost | B | Minderel, every 45 s | Ala'ro freezes him: stunned 10 s, +25% fire damage taken. | Burst, fire damage above all.
* Cyclone | 1289916 | nature | | in front of him, every 43 s | Flies out AND comes back: 6 s stun, 75% less healing received. | Nobody in front of him.
* Moonfire | 1280468 | arcane | | 7 players, every 26 s | ~1,000-1,300, then ~800 every 3 s for 12 s. | Heal it: it can't be dispelled.
* Enfeeble | 1286043 | shadow | C | 4 players | After 10 s: ~2,200-2,400 and 25% less damage dealt. | Remove the curse first of all.
* Bloom | 1286043 | poison | P | 4 players | ~610-690 per second for 30 s. | Cure it at once.
* Wither | 1286043 | nature | D | 4 players | 30% slower movement, attacks and casts for 10 s. | Cure it last, tanks first.
* Faerie Fire | 1288561 | nature | | tank, every 31 s | Less armor for 25 s. | A bit more healing on the tank.]],
changes = "15-17 Dec: the fight starts when Ala'ro is healed. Minderel and Ala'ro -20% health, Minderel -12% melee. Moonfire -20% hit, -35% over time. Enfeeble -35%. Bloom and Wither on 4 players (was 5). Huntresses -20% health and melee, Glaive jumps to 2 (was 4). Claw druids -40% health, Sentinels -40% damage.",
}

C["tracker-stillwind"] = {
hp = "~1.6 million",
text = [[
DO THIS
- He changes weapons every 46 s: FIRE (stay 5 yd from the tank), then FROST (traps and wind).
- MULTI-SHOT: he turns to a player. Step sideways out of the cone.
- HOWLING WIND: ONE sturdy player sets off a trap in the middle. Raid stands on that ice: far less push.
- Pushed off the plateau = dead. Tanks swap at 2-3 FROSTED stacks, on PIERCE ARMOR and before 1:32.

THE FIGHT
- 0:00: Fire half. Boss in the middle, raid within 15-20 yd behind him.
- 0:46: Frost half. Traps at 0:53, wind at 0:57. Walk toward the bird at the edge: the wind blows from there.
- 1:26: The hardest part, until 1:50. Healing cooldowns here. Tank swap before 1:32: fire comes back.
- 15%: Enrage: damage and tank cooldowns.
- 4:30: Berserk: he must be dead.

YOUR ROLE
Tanks (2)
- Move off your trap together with the boss.
- One tank only: a cooldown for 1:32.
Healers (4-5)
- Each healer has half of the raid for Serrated Barb: heal those first.
Damage
- Stay close to him: two steps take you out of Multi-Shot.
- The trap player: a paladin is good (Divine Shield), never the tank who taunts next.

GOOD TO KNOW
- On ice the big push is only a third (~10 yd). After it, get off the ice.
- The entrance is an edge too: pushed back out through it = dead.
- Bring Frost Resistance Aura or Totem, healthstones. No frost resistance gear needed any more.
- He can drop the Tome of Tranquilizing Shot: useful for the Council.
- Not sure: two guides of three stand on the ice for the wind. ConquestCapped says stay off it.]],
abilities = [[
= Both halves | He changes weapons every 46 s, fire first. | 1287976
* Serrated Barb | 1287976 | melee | | 5 players, 0:16, 1:02, 1:22, 1:48 | ~1,700-2,100, then ~800 every 3 s for 15 s. | Heal them first. Divine Shield removes it.
* Enrage | 1288972 | melee | B | himself, at 15% | 15% faster attacks until he dies. | All cooldowns.
= Fire half | 0:00 to 0:46. | 1294270
* Fiery Armaments | 1294270 | fire | | around the tank | His hits burst (Burning Blade): ~3,600 within 5 yd of the tank. | Only the tank in front, melee 5 yd from the tank.
* Multi-Shot | 1288961 | melee | | a random player, 0:11 and 0:32 | A narrow cone for 4 s, ~1,100-1,300 per second. | Step out to the side.
= Frost half | 0:46 to 1:32. | 1294274
* Frosted Armaments | 1294274 | frost | S | tank | Each hit adds a stack (Chilling Blade): ~420 every 2 s, more per stack, and a slow. | Swap at 2-3 stacks.
* Pierce Armor | 1288908 | melee | S | tank, first 1:02, every 24 s | ~1,100-1,300 and -75% armor for 15 s. | Shield Block, or swap.
* Freezing Arrow | 1288847 | frost | | tank and one player, first 0:53 | Each arrow leaves a trap, armed after 3-5 s. | Move off the spot at once.
* Freezing Trap | 1294353 | frost | | within 3 yd | ~2,000, frozen for 6 s, then a patch of slowing ice. Unused traps stay all fight. | Avoid them, except the one in the middle for the wind.
* Howling Wind | 1285990 | nature | | whole raid, first 0:57, every 29 s | 6 s of light push, then a throw of ~30 yd. | On the ice in the middle, walk toward the bird.]],
changes = "15-16 Dec: -30% health, -15% melee. NO MORE Thrash or Biting Chill. Serrated Barb 5 targets (was 6), 15 s rarer. Multi-Shot -30%.",
}

C["council-of-thorns"] = {
hp = "~2.1M, shared",
text = [[
DO THIS
- Pile BAELIN, SENDARIEL and MAVE on one spot. Lady STARSONG 25 yd away with her own tank and healer.
- Interrupt every TRANQUILITY: MAVE WHISPERWIND casts it (0:21, then every 21 s).
- Shared health: hit what stands together. Baelin is stunned 10 s at 1:06 (every 70 s): burst him.
- Walk out of HURRICANE, even mid-cast. Cure the poison on 5 players at once. Dispel MOONFIRE.

THE FIGHT
- Before: Two spots for the pile, 20 yd apart, both 25 yd from Starsong. Name the kicks.
- 0:00: One tank per druid. Three druids to the first spot, Starsong stays where she is.
- 0:16: First Treants, then every 35-40 s: gather them, then area damage.
- 0:33: First Hurricane. If it falls on the pile, all walk to the second spot.
- 0:36: Baelin is a bear: biggest heals on his tank.
- 1:06: Baelin is stunned: burst. Then the same loop until the kill.

YOUR ROLE
Tanks (3-4)
- One per druid. A strong tank can hold two of the pile.
- Sendariel: paladin (Consecration). Mave: warrior (Shield Bash).
- Starsong: a warlock can do it from 20-30 yd.
Healers (5)
- One stays with Starsong's tank: 29% of the deaths, right after a Starsurge.
- One stays on Baelin's tank, above all in bear form.
- Name who dispels Moonfire and who cures the poison.
Damage
- Area damage on the pile, no damage on Starsong.
- Count to 3 before you hit new Treants.
- Hunter: Tranquilizing Shot at 0:22, then every 70 s.

GOOD TO KNOW
- Slower, calmer way: Sendariel 60 yd away on a paladin tank, or all druids 20+ yd apart with 4 tanks.
- Never pull a druid out of the room: the fight resets.
- Bring 2-3 interrupts, poison cures, magic dispels, Goblin Sapper Charges.]],
abilities = [[
= Lady Starsong | Caster. The worst aura: she stays 25 yd away from the pile. | 1280472
! Within 20 yd of her you take 25% more arcane and nature damage and lose 75% of your resistance to both. | Only her tank stands there.
* Arcane Wrath | 1280471 | arcane | | her tank, all the time | 1.5 s cast, ~1,000. | Steady heals on her tank.
* Starsurge | 1280472 | arcane | | her tank, first 0:19, every 23 s | 3 s cast, ~3,850. A pillar does not stop it. | Tank full before the end of the cast.
* Moonfire | 1280468 | arcane | M | her tank, first 0:07, every 16 s | ~1,850, then ~1,700 every 3 s for 21 s. When it ends it leaves a patch: +25% arcane damage taken. | Dispel at once, then the tank steps off the patch.
* Mass Insect Swarm | 1289133 | nature | P | 5 players, first 0:47, every 46 s | ~1,150 every 3 s for 21 s. | Cure all five at once. Poison Cleansing Totem helps.
= Elder Sendariel | Treants, storms and shields. | 1289129
@ Within 20 yd of him you receive 15% less healing. | Ranged and healers stay further away.
* Force of Nature | 1281765 | adds | | ~6 Treants, first 0:16, every 35-40 s | A green circle. The Treants come out 5-7 s later and run at healers. | His tank gathers them, then area damage. One on you? Run to the tank.
* Hurricane | 1289129 | nature | | within 40 yd, first 0:33, every 49 s | 30 s, 10 yd: ~800-1,100 every 3 s and a slow. | Walk out at once. On the pile: all go to the second spot.
* Barkskin | 1289128 | nature | | one druid or Treant, first 0:11, every 21 s | 75% less damage taken for 30 s. | Your target has it? Hit the druid next to it.
= Mave Whisperwind | The healer. | 1280634
@ Druids and Treants within 20 yd of her deal 15% more damage. | Tanks dying? Hold her 20 yd away from the others.
* Tranquility | 1280634 | nature | I | all druids, first 0:21, every 21 s | 1.5 s cast, then a 10 s heal: ~350,000 health back. | Kick every one: her tank, then a rogue, then a shaman.
* Sunfire | | fire | | her tank, every 6-7 s | ~780. | Heal through it. Keep the kick for Tranquility.
* Rejuvenation | | nature | G | one druid or Treant, every ~21 s | A heal over 15 s. | Purge or Dispel Magic when free.
= Baelin Ashleaf | The fighter: a cat, then a bear, in a loop of 70 s. | 1289144
@ Druids within 20 yd of him take 5% less damage. | Small: nothing to do.
* Cat form | | melee | | his tank, from the pull, 30 s | Bleeds: Rake, Rip, Ferocious Bite. | Keep heals on his tank.
* Tiger's Fury | 1289238 | melee | T | himself, first 0:22, every 70 s | +30% physical damage for 30 s, also as a bear. | A hunter removes it.
* Maul | 1289144 | melee | | his tank, 0:36 to 1:06, every 70 s | Bear form, one every 6 s: ~10,900 before armor, ~2,800 on a tank. | Tank cooldowns here.
* Empowering Roar | 1289145 | melee | | all druids, first 1:02, every 70 s | +5% damage until the end, it adds up. A pillar in between blocks it. | Finish before the 4th one (4:33).
* Stun | 1289143 | melee | B | himself, first 1:06, every 70 s | Stunned for 10 s, takes 25% more damage. | Everyone on him, one kicker stays on Mave.]],
changes = "15-17 Dec: resets when the raid leaves the area. Druids -15% health, Treants -50%. Hurricane -40%, 15 s rarer. Treants 10 s rarer. Cat form deals 50% less. Maul and Starsurge -25%. Swarm -20%, on 5 players (was 10). Roar +5% (was +10%). A pillar no longer stops Starsong's spells.",
}

C["nythus-the-dreambound"] = {
text = [[
DO THIS
- Raid in ONE pile. 1-2 ranged stand 20 yd behind, 15 yd from each other: EMERALD LIGHTNING goes to them.
- BREATH OF DECAY every 18 s: tanks swap every time (+60% nature damage taken, 30 s).
- CRUSHING BRAMBLES (5 players): heal them at once (dead in 10 s without), all damage on the brambles.
- 1:26: he is stunned 10 s and takes DOUBLE damage. Every cooldown. He gives up at 10%.

THE FIGHT
- Before: Pile on his east side, ~20 yd from his middle. Everybody in place BEFORE someone talks to him: that starts it.
- 0:30: First brambles, then every 51 s.
- 0:51: Unstable Dream: a knockback, the tank taunts at once. Then 30 s of free mana.
- 1:23: Second brambles: free the players first.
- 1:26: He is stunned: everything on him.
- 10%: He gives up. Won.

YOUR ROLE
Tanks (2)
- Both in front of him, breath away from the raid.
- Swap after every breath, after the second at the latest.
Healers (4-5)
- The five in the brambles first. Healing cooldowns on the first two waves and the Dream.
- Spend mana freely during the Dream.
Damage
- Area damage on the brambles in the pile: Goblin Sapper Charges.
- Baits: name a replacement in case one dies.

GOOD TO KNOW
- Bring Greater Nature Protection Potions for the baits, a Nature Resistance Totem or Aspect of the Wild, healthstones (usable in the brambles).
- He never moves.
- Another way: groups of 2-3 players, 10-12 yd apart. For raids whose bait keeps dying.
- No enrage found.]],
abilities = [[
* Emerald Lightning | 1270262 | nature | | the FARTHEST player, first 0:10, every 17 s | ~1,900, jumps ~12 yd and hits harder with every jump. | 1-2 baits, 20 yd behind the pile, nobody near them.
* Breath of Decay | 1315237 | nature | S | tank, first 0:13, every 18 s | 3 s cast, 40 yd in front, ~4,450 and +60% nature damage taken for 30 s. It stacks. | Only tanks in front. Swap every time.
* Crushing Brambles | 1334278 | nature | | 5 players, first 0:30, every 51 s | ~17,500 health each. ~1,200 every 1.5 s, and Crushing Embrace kills after 25-28 s. They can't be stunned. | Heal the five, break all five. Late? A fear or a Freezing Trap stops the deadly cast.
* Unstable Dream | 1270643 | nature | | whole raid, 0:51, once | A 10 yd knockback, then 30 s: huge mana regeneration, +15% haste, +15% damage taken. | Tank taunts first. Cast without saving mana.
* Dreamless Waking | 1270648 | nature | B | himself, 1:26, once | Stunned for 10 s, takes double damage. | Every cooldown.
* Rootbound Agony | 1270257 | nature | | whole raid, all fight | ~180 every 2 s. | Group heals. Nature resistance lowers it.]],
changes = "15-17 Dec: -20% health, -25% melee. Rootbound Agony and Emerald Lightning -40%. Brambles -30% health, can't be stunned; their damage is back to the old value (17 Dec). Crushing Embrace after 25 s (was 20).",
}

C["the-wild-king"] = {
hp = "~2.4 million",
text = [[
DO THIS
- SPIDER: stack within 10 yd, free the 5 tombs. LIZARD: spread. RAVEN: fear, Tremor Totem.
- Tanks swap on every bleed (DIRE LACERATION, -50% healing). In Wild Form taunt right after a lightning.
- 65%, SPIRITS: the chased player walks away, past the boss. All kill the spirit, it explodes in 10 yd.
- 45%, WILD FORM: tank alone, 10 yd from everyone (Chain Lightning). Boss OUT of green pools. Cooldowns.

THE FIGHT
- 0:00: Cosmic Wrath, 8 hits on the tank: cooldown.
- 0:21: First animal form, 30 s each, in RANDOM order, never the same twice in a row. Then 0:57, 1:42, 2:18.
- 85%: Dreamfall on the raid, until the end. Save healer mana from here on.
- 65%: A spirit every 8 s, from the edge: nobody stands there.
- 45%: Wild Form: ~20 quiet seconds. Heal, drink a potion, start the cooldowns, go to your spot.

YOUR ROLE
Tanks (2)
- Never take a second Dire Laceration.
- Keep off the edge: no walls.
Healers (5)
- Most wipes end at about 25%, out of mana.
- Cure Malignancy at once.
Damage
- Spider: tombs first, above all after 65%: a trapped player can't walk away from a spirit.
- Lizard: ranged at ~22 yd, 5 yd apart.

GOOD TO KNOW
- The boss is Valdrus Blackthorne, the last one of Hyjal.
- Shaman in the tank's group: Grounding Totem takes a lightning, Tremor Totem, Nature Resistance Totem.
- Bring Dense Dynamite and Goblin Sapper Charges for the tombs, mana potions and runes.
- Before you walk on from Nythus: take the quest The Wild King Must Die from Jereman.
- Not sure: spirits explode in 10 yd (two guides) or 20 yd (ConquestCapped). Walk far.]],
abilities = [[
= Between the forms | Also at the pull. | 1270178
* Cosmic Wrath | 1270178 | nature | | tank, 8 at the pull, later 1 to 4 | 2 s cast, ~6,300 each. | Tank cooldown at the pull. Grounding Totem takes one.
* Dreamfall | 1269045 | nature | | whole raid, from 85% | ~120-140 every 2 s, to the end. | Group heals. It can't be removed.
* Convoke the Spirits | 1269047 | adds | | one player, from 65%, every 8 s | A Wild Spirit (~14,000 health) walks to its player: ~3,400 and an explosion within 10 yd. | Walk away, past the boss. All kill it on the way.
= Spider form | 30 s. Stack within 10 yd. | 1269632
* Silken Tomb | 1269632 | nature | | 5 players, 16 s in | Webbed until the tomb breaks (~10,500-11,000 health). | Area damage on all five.
* Malignancy | 1269624 | poison | P | 5 players, every 20 s | ~1,100 every 3 s for 30 s. Also in Wild Form. | Cure it at once. Poison Cleansing Totem.
= Thunder lizard form | 30 s. Spread. | 1269904
* Chain Lightning | 1269904 | nature | | tank, every 13 s | ~3,500, jumps within 10 yd and hits harder each time. Also in Wild Form: 38% of the deaths. | Nobody within 10 yd of the tank.
* Savage Slam | 1269868 | melee | | random player, twice | He leaps, then after 3 s ~3,350 and a 4 s stun within 15 yd. | Run 15 yd out. Melee don't follow.
= Raven form | 30 s. Fear. | 1269585
* Dire Laceration | 1269603 | melee | S | tank, every 18 s | ~7,250, then ~820 every 2 s for 30 s and 50% less healing received. Also in Wild Form. | Swap after every one.
* Dreadful Screech | 1269585 | shadow | M | 5 players, once per form | Fear for up to 10 s. Also at the start of Wild Form. | Tremor Totem before it, Fear Ward on the tank, dispel the rest.
= Wild Form | From 45% to the end: bleed, lightning, poison and pools together. | 1269150
* Wild Form | 1269150 | nature | B | himself, at 45% | 15 s cast, he does not attack meanwhile. | Cooldowns now, everyone on their spot at the end.
* Assimilation | 1269532 | nature | | on the floor | Green pools: ~2,000 every 2 s, and each tick heals him ~2%. | Leave at once. Keep the boss out too.]],
changes = "15-17 Dec: -40% health (confirmed by Blizzard on 17 Dec), -30% melee. Dreamfall -60%. Dire Laceration -35% hit, -40% bleed. Tombs -30% health. Malignancy -20%. Spirits -25% health, explosion -50%.",
}

----------------------------------------------------------------------
-- Barrow Deeps
----------------------------------------------------------------------
C["chillhowl"] = {
hp = "~533,000",
text = [[
DO THIS
- One phase, a loop of ~50 s. Kill him fast (~2 minutes): every loop leaves one more ice field.
- Everyone 5-8 yd apart: Stalagmite Upheaval bursts on 2 players every 10 s.
- FRIGID SQUALL pulls you in: run 20+ yd out, and come back only AFTER you saw FURIOUS SMASH land.
- Tank with the back to the wall. After each Smash, walk him 20-30 yd along the wall, out of the ice.

THE FIGHT
- Before: Kill the elementals along the walls, or people back into them.
- 0:00: Boss at the wall, raid spread behind him.
- 0:40: Frigid Squall: start running before the 10 s end. Most deaths: running too late.
- 0:50: Furious Smash. Come back spread out, not in one clump: the next stalagmite follows at once.
- After: Best moment for damage cooldowns: nobody has to move. Then the loop starts again.

YOUR ROLE
Tanks (1-2)
- Swap at the first Smash (~10 stacks of Bitter Cold), again before 15.
- One tank is enough if he dies in under 2 minutes.
Healers (2-3)
- Raid full before the Squall.
- Cooldowns on the tank late in a turn: Rime Slam grows.
Damage
- He turns to you: walk 6 yd sideways, the snowball misses.
- Melee also 5 yd apart.

GOOD TO KNOW
- Bring Frost Resistance Aura or Totem, Greater Frost Protection Potions.
- Nothing to interrupt or dispel.
- No enrage seen, even in fights of over 8 minutes.]],
abilities = [[
* Rime Slam | 1302623 | frost | | tank, first 0:08, every 10 s | 1 s cast, ~2,200-2,600. | Normal heals early, cooldowns late.
* Bitter Cold | 1302609 | frost | S | tank, every hit | A stack: +2% frost damage taken. Only death removes it, not even Divine Shield does. | Swap at ~10 stacks.
* Stalagmite Upheaval | 1302987 | frost | | 2 players, first 0:12, every 10 s | ~1,700 to them and everyone within 5 yd. | 5-8 yd apart, melee too.
* Snowlder Toss | 1302766 | frost | | one ranged or healer, first 0:16, every 24 s | He turns to the target, then ~3,000-3,500 within 5 yd and a knockback. | Walk 6 yd away as soon as he turns to you.
* Frigid Squall | 1302882 | frost | | whole raid, first 0:40, every 51 s | Pulls you in for 10 s, with a Blizzard: ~550 every 2 s. | Run away from him against the pull, tanks too.
* Furious Smash | 1304936 | frost | | within 20 yd, right after the Squall | ~2,500-3,000. | Be 20+ yd away until you saw it land.
* Snowdrift | 1305338 | frost | | where he landed | An ice field of 20 yd that stays: ~1,300 every 2 s. | Tank walks him on to clean floor.]],
changes = "15-16 Dec: about -14% health, -10% melee. Stalagmite Upheaval -10% twice, Blizzard -20%.",
}

C["elder-tangleclaw"] = {
text = [[
DO THIS
- 2 random TOTEMS every ~46 s: everyone hits them at once. Fire > Wind > Water > Earth.
- Ranged and healers spread out (5 yd at least, 12 if there is room): Chain Lightning jumps.
- Someone in a water bubble: ranged break the BUBBLE at once, healers and tank first.
- Clear the second pair BEFORE 30%: at 30% all 4 totems come, old ones healed to full. Keep cooldowns for it.

THE FIGHT
- 0:14: First pair of totems. Leave him and hit them.
- 1:00: Second pair. Clear it before 30%.
- Before 30%: Finish a half-dead Fire or Wind totem, but don't start on a fresh pair.
- 30%: All four totems: potions and every cooldown. About 7 wipes in 10 came after this point.
- After: The next pair comes about 1 minute later.

YOUR ROLE
Tanks (1)
- Pick up the Rumblers.
- A cooldown while the Wind totem lives.
Healers (2)
- Save mana for 30%.
- Group heals while the Fire totem lives.
Damage
- Direct hits only on the totems: area damage, damage over time and bleeds do nothing to them.
- One ranged player watches for bubbles.
- Don't waste damage on the Rumblers.

GOOD TO KNOW
- 7 DPS with direct damage: a shadow priest or a damage-over-time warlock is weak here.
- Greater Fire Protection Potion at 30%. Mana potions and runes for the healers.
- Not sure: Wind or Water second. Two guides of three say Wind (the tank lives), Umbral says Water (fewer bubbles).
- Not sure: the lightning jumps 12 yd in the logs (Umbral), 5 yd in the two other guides.]],
abilities = [[
= Elder Tangleclaw | The boss. | 1298801
* Summon Totem | 1298801 | nature | | first 0:14, every 46 s | Two random totems, ~19,500 health each. | All on the totems at once.
* Chain Lightning | 1302131 | nature | | ranged and healers, first 0:06, every 14 s | 3 s cast, ~1,600-1,950, jumps to 5 players. It can't be interrupted. | Spread out.
* Totemic Resurgence | 1302496 | nature | B | once, at 30% | All four totems at once, standing ones healed to full. | Every cooldown and potion.
= The four totems | Kill order: Fire, Wind, Water, Earth. | 1298920
* Flame Nova | 1298920 | fire | | Fire totem: whole raid, every 3 s | ~510, +20% each time. | Always first.
* Furious Assault | 1299004 | melee | | Wind totem: the boss | Each of his hits makes him 10% faster, until the totem dies. | Second. Tank cooldown while it stands.
* Crushing Waters | 1301177 | frost | | Water totem: one player, every 12 s | A bubble: you can't act, ~500 every 1.5-2 s. It stays when the totem dies. | Ranged break the bubble (~3,500 health), melee kill the totem.
* Call of the Earth | 1299020 | adds | | Earth totem | 4 Raging Rumblers, then 1 more every 5 s. They vanish with the totem. | Last. The tank holds them.]],
changes = "15-16 Dec: -10% health, -20% melee. Totems and bubbles -20% health, Crushing Waters -25% damage. Chain Lightning -20%, Flame Nova -9%, Rumblers -20% melee. Reset bug fixed.",
}

C["khalith-the-dreadspinner"] = {
hp = "463k + 309k",
text = [[
DO THIS
- Tank only the big spider, BROODWEAVER ARRAX. Keep it still, in the middle.
- KHALITH can't be tanked: slow her all fight. Chased? Run small circles around ARRAX, never along the walls.
- About 60% of the damage on Arrax. Both die within 10 s of each other. If one is first: ARRAX.
- RUINOUS BLIGHT: cure the poison FIRST, then heal. Tank cooldown on every DREADFUL PIERCE.

THE FIGHT
- Before: Kill the Fungal Abominations near the cave: their spores heal.
- 0:00: The tank takes Arrax to the middle. Khalith picks somebody right away.
- 0:11: First Pierce, then every 15 s.
- 0:20: First Blight, then every 25 s. It can land together with a Pierce: biggest tank cooldown there.
- 50%: Watch both health bars, move damage from one to the other.
- End: Both dead within 10 s.

YOUR ROLE
Tanks (1)
- You can be chased too: run your circles around Arrax.
Healers (2)
- Raid full before each Blight. Cure first: one cure saves more than one heal.
Damage
- One player keeps Khalith slowed, plus a backup: Crippling Poison, Frost Shock, Earthbind Totem, Hamstring.
- Everyone who can cure poison helps.
- When a chase ends, don't stand next to her: the next one starts 1 s later.

GOOD TO KNOW
- They do NOT share health: in one wipe Arrax died with Khalith still at 74%.
- Bring Greater Nature Protection Potions, Poison Cleansing Totem.
- Not sure: cure first (Umbral, corrected on 28 Dec) or heal first (Classic WoW Forever). Nearly dead players: heal first.]],
abilities = [[
= Broodweaver Arrax | The big black one, tanked in the middle. ~463,000 health. | 1292327
* Dreadful Pierce | 1292327 | melee | | tank, first 0:11, every 15 s | 2 s cast, ~6,600-7,800 before armor, ~2,300 on a tank. | A cooldown or a shield for every one.
* Ruinous Blight | 1292328 | poison | P | whole raid, first 0:20, every 25 s | ~1,600-1,900, then ~250 every 3 s for 15 s. | Raid full before it. Cure the poison, then heal.
= Khalith | The small orange one, she can't be tanked. ~309,000 health. | 1308207
* Fixate | 1308207 | melee | | one player, every 21 s | Chases the player for 20 s, the tank too. | Slow her, run tight circles around Arrax.
* Coiled Gallows | 1292267 | nature | | a caught player | Stunned, then wrapped in a web: dead in ~15 s. | Everyone nearby breaks the web at once.
* Binding Webs | | nature | | along the walls | The white webs slow you by 30%. | Stay near the middle.
= Both | | 1308290
* Life Mate | 1308290 | melee | | when one dies | ~10 s later the other goes berserk: 150% faster, +500 damage per hit. Nobody outruns a berserk Khalith. | Bring both down within 10 s. If one is first: Arrax.]],
changes = "15-16 Dec: both -10% health. Arrax -30% melee, Dreadful Pierce -30%. Khalith moves slower. Ruinous Blight -15% hit, -25% over time.",
}

C["well-of-sorrow"] = {
hp = "~842,000",
text = [[
DO THIS
- Always someone in melee (the tank): if not, VIOLENT SWELL kills the raid.
- POWER OVERWHELMING on you: stay 8 yd from everyone and spam your costly spells.
- Kill the 3 TEARS one at a time, 10 yd apart. Each leaves a green pool: 1 carrier per pool clears the stacks.
- Clear at 15-20 stacks (30 kills you). Under 25%, burn without clearing if healers have mana. ENRAGE 5:00.

THE FIGHT
- Before: Kill the fungal monsters around the pool: they join the fight and heal.
- 0:12: Power Overwhelming on 3 players, then every 30 s on 3 new ones.
- 0:30: Three Tears, then every 40 s. The tank taunts them, melee stay on the Well.
- Pools: A healer watches the stacks and calls who clears ("R1 to P1"), healers first.
- 25%: Burn.
- 5:00: Enrage.

YOUR ROLE
Tanks (1)
- Stand on the rim on the raid's side.
- Clear your own stacks around 18-20.
Healers (2)
- Raid full before each Flood, tank full before each Press.
Damage
- Two Tears dead on the same spot = one pool lost.
- One who can taunt (warrior, feral druid) helps with the Tears.
- Ranged on one side, 20-35 yd out, 5 yd apart.

GOOD TO KNOW
- The green pool is the fix, not a danger.
- Frost Resistance Aura or Totem: about 80% of the damage is frost. Greater Frost Protection Potion for the tank.
- Not sure: after a pool, two guides of three say 30 s without new stacks. Umbral saw players get them again right away.
- Not sure: are rage and energy abilities free too? The spell text says yes. Try it.]],
abilities = [[
* Power Overwhelming | 1293537 | frost | | 3 players, first 0:12, every 30 s | Free spells, +3% haste per stack, one stack every 3 s. ~28 per stack to you and everyone within 8 yd. | 8 yd from everyone, cast your strongest spells, clear at 15-20.
* Corrupted Tears | 1293401 | adds | | 3 adds, first 0:30, every 40 s | ~10,000 health each, they run at healers and ranged. | The tank gathers them. Kill one by one, 10 yd apart.
* Fel Drenched | 1311670 | nature | | where a Tear died | The green pool: it takes all stacks off ONE player and is gone. | One player per pool, healers first.
* Merciless Flood | 1293569 | frost | | whole raid, first 0:23, every 28 s | 2 s cast, ~1,100-1,400. | Raid full before it, players with stacks first.
* Hydraulic Press | 1293599 | frost | | tank, first 0:18, every 18 s | ~2,800-3,350, no cast bar. | Keep the tank topped up.
* Violent Swell | 1293604 | frost | | whole raid, if nobody is in melee | ~940, several times per second. | Somebody in melee range at all times.
* Berserk | | melee | | 5:00 | 150% faster, +500 damage per hit. | Kill it before. Usual kill: 2 to 4 min.]],
changes = "15-16 Dec: enrage at 5:00 (was 4:00). Tears -10% health. Merciless Flood -25%, Power Overwhelming -25% (and -10% on 15 Dec). 14 Dec: Clearcasting works with it again.",
}

C["amethrax"] = {
text = [[
DO THIS
- Boss at the wall, raid behind him on the INNER side. After each big crystal, walk him 25-40 yd along the wall.
- TWO crystals per minute (0:30 and 1:00). They stay and burn everyone within 25 yd: never fight near one.
- CRYSTAL BREAKER: only the tank in front. It wipes threat: the other tank taunts and runs to the wall.
- Raid full before each GEODE PULSE. Never stand next to a purple gem.

THE FIGHT
- Before: Clear the whole cavern: a frost giant that joins goes for the healers. Start with a long clean wall ahead.
- 0:06: Geode Pulse, again at 0:18. He stands still until 0:30: damage cooldowns.
- 0:30: First crystal: walk on along the wall, always the same way round (most go clockwise).
- 0:40: Three Breakers: 0:40, 0:50, 1:00.
- 1:00: Second crystal: taunt first, then walk on. The loop of 61 s starts again.
- 15%: Crystal Revenants come and can't be hurt (one guide). Ignore them, finish him.

YOUR ROLE
Tanks (2)
- Swap on every Breaker: tank 1 takes the 1st and 3rd, tank 2 the 2nd.
- Watch his cast bar: some loops have 3 Pulses and only 2 Breakers.
Healers (2)
- Half of the raid's damage is the Pulses: full before each.
Damage
- Never in front of him: more than half of the first wipes.
- Stop for 2 seconds after a Breaker: threat is wiped.

GOOD TO KNOW
- A slow raid runs out of room: 2 crystals per minute, each takes 25 yd. Usual kill 2:15-4 min.
- Greater Arcane Protection Potion before the Pulses at 1:10.]],
abilities = [[
* Geode Pulse | 1305867 | arcane | | whole raid, 0:06 and 0:18 of each loop | ~840-1,000, then ~130 per second for 5 s. The small crystals burst. | Raid full before it. Not next to a small crystal.
* Amethyst Attunement | 1304518 | arcane | | his spot, 0:30 of each loop | 3 s cast: the small crystals fly to him and a giant one grows there. | Walk 25-30 yd along the wall, raid behind.
* Crystal Breaker | 1322304 | melee | S | tank, 0:40, 0:50, 1:00 | 1 s cast, a cone: ~6,200-7,400, a knockback, threat wiped. Jagged Wounds: the next one hurts 50% more for 15 s. | Back to the wall. The other tank taunts after each one.
* Amethyst Expulsion | 1305127 | arcane | | his spot, 1:00 of each loop | 3 s cast: small crystals on the floor and a second giant one. | Taunt first, then walk on 30-40 yd the same way.
* Unstable Amethyst | 1306262 | arcane | | within 25 yd of a giant crystal | ~480 per second, starts after 4 s, stays all fight. | Keep away, never walk back through old crystals.]],
changes = "15-16 Dec: -20% health, -20% melee. Jagged Wounds 15 s (was 20). Crystal Breaker -20%, Geode Pulse -25%, Unstable Amethyst -25%.",
}

C["del-lynar-songwood"] = {
hp = "~667,000",
text = [[
DO THIS
- Two fixed groups of 5 (tank, healer, 3 DPS), one on each side of him: group 1 soaks orb 1, group 2 orb 2.
- ARCANE ORB: 3 players on the line 5 yd in front of him, the tank last, 15 yd out. Never twice in 30 s.
- INEXORABLE ADVANCE: run to the OPPOSITE wall and stay against it until the floor is clear (~15 s).
- Stay 8 yd from his images. Everyone full health before 10%.

THE FIGHT
- Before: A raid marker on each of the 4 walls: the caller names the marker. Wait just inside the door until the first images have landed.
- 0:05: Images jump in, again at 0:27 and 1:05: all move 8 yd the same way.
- 0:19: Orb 1 for group 1. Orb 2 at 0:41 for group 2. Then every minute (1:20, 1:42).
- 0:47: He lines up at a wall: 10 s to reach the opposite one. Then every 61 s.
- 10%: Time Stop: won.

YOUR ROLE
Tanks (2)
- The second one taunts as each orb lands.
- Walk 15-20 yd straight out through the soakers, so the orb meets you last.
Healers (2)
- One per group. Raid full after each orb and before 10%.
Damage
- Melee group on orb 1, ranged group on orb 2. Call the soakers by name: half of the deaths come from the orb.
- Wait for the Advance in the middle: he picks any wall.

GOOD TO KNOW
- Only one good tank? One can take both orbs with a big cooldown on the second (~5,500).
- Greater Arcane Protection Potion before your first soak.
- Not sure: Umbral says you can ignore Runic Tempest, two guides say step out 5 yd.]],
abilities = [[
* Arcane Orb | 1295764 | arcane | S | his tank, 0:19 and 0:41, then every minute | 3.5 s cast, 4 charges. Each player on its way takes ~900 and one charge off, one always stays. Every charge left hits the WHOLE raid for ~1,500: ~6,000 if nobody soaks. | 3 soakers on the line, the tank behind them.
* Arcane Vulnerability | 1298674 | arcane | | whoever touched the orb | +500% orb damage for 30 s. | Two groups and two tanks take turns.
* Arcane Cascade | 1295641 | arcane | | 4 players, 0:05, 0:27, 1:05 | His images jump on them: ~1,200-1,400 every 2 s within 8 yd, for 21-24 s. They can't be hurt. | All move 8 yd the same way at once.
* Inexorable Advance | 1297898 | arcane | | whole room, 0:47, every 61 s | He and his images blast their way across: ~2,700-3,300 within 10 yd. It stops just before the opposite wall. | Run to the opposite wall and stay against it.
* Overflowing Mana | 1297904 | arcane | | where a blast hit | Pools for a few seconds: ~650-750 every 0.5 s. | Stay at the wall until they fade.
* Runic Tempest | 1295651 | arcane | | one player, first 0:27, every 60 s | ~370-440 within 5 yd. | One heal. Step out if there is time.
* Time Stop | 1297966 | arcane | | whole raid, at 10% | A 12 s stun, he opens a portal: the fight is won. | Raid full before 10%.]],
changes = "15-16 Dec: -20% health, -20% melee. Runic Tempest -33% and 1.5 s later. Arcane Orb impact -33%. More time to run after he picks a wall. Encounter-end bug fixed.",
}

C["ravus-and-darlissa"] = {
hp = "~583k, shared",
text = [[
DO THIS
- Bosses 40-55 yd apart, in the two back corners. Within 15 yd they rage and hit 50% faster.
- BOMB on you (Out With a Bang): back wall, 15 yd from everyone, then straight back to your spot. Pool stays.
- PRIMAL ATTRACTION charms the player farthest from each boss: one bait outside each boss, never a tank.
- CHARMED player: hit them down to half health before they reach a boss (15 yd = dead). No DoTs.

THE FIGHT
- Before: Baits beside one boss, on the outer side: farthest from the OTHER boss, so a charmed bait crosses the whole room.
- 0:16: First bombs, then every 30 s. Line the pools up along the back wall, each touching the last.
- 0:25: First charm, then every 40 s. Raid full: Ravish comes at the same time.
- 1:45: Bombs and charms together. Keep a stun or two.
- 2:26: From here the charm can also take a tank (Umbral): finish before.

YOUR ROLE
Tanks (2)
- No swap. Stay 40 yd apart.
- Wall full of pools: both move toward the door together.
Healers (2-3)
- In the middle, a bit toward the door: out of both Novas.
Damage
- Hit the boss closer to you: the health is shared.
- Everyone switches to the charmed players at once: 6 first deaths in 10 are Heartbreak.
- Frost trap and slows in the middle, where the two charm paths cross. Bombs never there.

GOOD TO KNOW
- Shadow Protection or Shadow Resistance Aura. Greater Shadow Protection Potions.
- Known bug: a player who died charmed and gets a battle resurrection walks to the boss again. Resurrect someone else.]],
abilities = [[
* Eternal Bondage | 1292353 | shadow | | both bosses | One health pool: they die together. | Hit whichever is closer.
* Love Crazed | 1292383 | charm | | within 15 yd of each other | +50% attack speed, +300 damage per hit. | Keep them 40+ yd apart.
* Ravish | 1292465 | melee | | each tank, first 0:12, every 13 s | ~6,000-7,500 before armor, no cast bar. | Tanks always full.
* Out With a Bang | 1292397 | shadow | | 2 players, first 0:16, every 30 s | Explodes after 6 s: ~1,500-1,800 within 10-15 yd, and leaves a pool. | Back wall, 15 yd from everyone, then leave.
* Wicked Discharge | 1292412 | shadow | | the pool | ~810-860 per second, stays all fight. | Step out at once. Next pool beside it.
* Passion Nova | 1293180 | shadow | | within 30 yd of each boss, first 0:18, every 20 s | 2 s cast, ~1,000-1,200. | Never within 30 yd of both.
* Primal Attraction | 1292375 | charm | | one player per boss, first 0:25, every 40 s | Charmed, ~2.5 times more health, walks to the boss. Free at about half health (some logs: 40%). | Slow, root, stun and hit them within 5 s.
* Heartbreak | 1308991 | shadow | | a charmed player 10-15 yd from the boss | Dead at once. | Free them before that.]],
changes = "15-16 Dec: both -40% health and -40% melee. Ravish -35%, Passion Nova -20%, Out With a Bang -30%, charmed players' health buff -25%.",
}

C["sonya-darkhallow"] = {
hp = "~800,000",
text = [[
DO THIS
- Tanks swap on EVERY Shadow Strike (-95% armor). Two tanks are needed.
- DARK PHASE at 75%, 50%, 25%: raid stacks on the outer ring. She appears: all run 15 yd the same way, 3 times.
- FAN OF KNIVES: stay 10 yd apart whenever it is light, also during the Avatar.
- AVATAR (30 s after the 25% dark phase): every cooldown on it, dead in under 1 min. Then finish Sonya.

THE FIGHT
- Before: 3 or 4 markers round the ring: each dark phase starts on the next clean one, always the same way round.
- Light: Tank her on the outer ring, clean floor behind you. Raid 10 yd apart.
- 75%: Dark phase, 22 s. Raid full: it costs ~3,000 health. Again at 50% and 25%.
- Avatar: The free tank holds it next to Sonya, so both can still swap. Stuns and all cooldowns.
- After: Sonya is stunned 10 s: all on her.
- 6:30: Berserk.

YOUR ROLE
Tanks (2)
- Taunt at the kick. Old tank: stay off her until the debuff is gone.
Healers (2-3)
- A healing cooldown in each dark phase.
- Paladin: Blessing of Protection stops the Fan of Knives bleed, Blessing of Freedom frees from the traps.
Damage
- Keep cooldowns from 50% on for the Avatar: on Sonya they are wasted while it lives.
- Casters stop during Spell Mantle.

GOOD TO KNOW
- 40% of the deaths are Shadow Spheres: a slow Avatar kill is the wipe.
- Bring Shadow Protection or Aura, Goblin Sapper Charges, stuns, healthstones.
- Resurrection often fails in her room: go down the stairs to res and buff.
- Hidden boss: resurrect her body to open the way to Umbrinoth.]],
abilities = [[
= In the light | Raid 10 yd apart. | 1292387
* Forceful Kick | 1292753 | melee | S | tank, first 0:16, every 21 s | ~1,350 and a knockback, 1 s before the Strike. | The signal: the other tank taunts.
* Shadow Strike | 1292387 | shadow | | the same tank | ~1,700-2,000, then ~1,100 every 2 s for 14 s, -95% armor. | Heal the old tank.
* Fan of Knives | 1292396 | melee | | a ranged or healer, first 0:21 | She jumps there: ~2,100-2,700 within 10 yd, then ~1,100 every 3 s for 15 s. | 10 yd apart: only one player bleeds.
* Mark of the Raven | 1310753 | arcane | | one player, every ~26 s, after the first dark phase | A statue's beam, 10-15 s, ~1,700 per second to anyone it touches. Two beams after the second dark phase. | Run away from the group, or behind a pillar.
= Dark phase | At 75%, 50% and 25%, 22 s. Raid stacked on the outer ring. | 1292989
* Enveloping Shadows | 1292989 | shadow | | whole raid | 3 s cast, then ~130 per second for 22 s (Deepening Shadows). | Raid full before it. Group heals.
* Shadow Barrage | 1305053 | shadow | | 3 times: 7, 13 and 19 s in | She lands on a player. After 3 s: ~2,900-3,500 within 10 yd. | All run 15 yd the same way as soon as she appears.
* Shadow Pool | 1305327 | shadow | | after each Barrage | ~500 per second, 6 yd, stays all fight. | A new part of the ring for each dark phase.
* Trap of Night | 1305350 | shadow | | on the floor | A purple rune, sometimes hidden in a pillar or a wall: a 6 s root for you and your neighbours. | Look before you step. Druids shift, mages blink.
= Avatar of Vengeance | ~230,000 health. Sonya takes 99% less damage while it lives. | 1295565
* Avatar of Vengeance | 1295565 | shadow | B | 30 s after the third dark phase starts | It comes whatever her health is. It hits the tank for ~1,800. | All cooldowns, dead in under 1 min.
* Shadow Sphere | 1292604 | shadow | | the closest players | Spirits that can't be hurt: ~550-890 each, more and more of them. | Tanks and healthy melee stand closest. Kill the Avatar.
* Spell Mantle | | arcane | | the Avatar | Reflects spells for 3 s. | Casters wait.
* Assimilate | 1292828 | shadow | B | Sonya, when it dies | Stunned for 10 s, takes 15% more damage. | Turn on her at once.]],
changes = "15-16 Dec: -20% health, -15% melee. Avatar -20% health, -25% melee. Fan of Knives rarer, -20% hit, -25% bleed, smaller. Deepening Shadows -50%. 18 Dec: nobody stays stuck in combat after the fight. 22 Dec: Shadow Spheres -25% (found by players).",
}

C["umbrinoth"] = {
hp = "~2.25 million",
text = [[
DO THIS
- INFERNAL SLASH, every ~20 s: at least 5 players in front to share it. All ten, or two groups in turns.
- MARK OF DOOM (curse), mostly the tank or a melee: 5 yd from everyone, THEN a mage or druid removes it.
- MARK OF CHAOS (magic): walk to the agreed wall, dispel there, then leave: an Infernal lands on the spot.
- 20% = all portals again: leave the imps ALIVE, stun the Felhunters, every cooldown on him. BERSERK at 8:34.

THE FIGHT
- Before: Decide how you share the Slash, and one wall for all Infernals (8 to 10 in a kill).
- 80%: 12 imps from the north, by 1:30. One big area burst, away from the raid.
- 60%: The Felguard from the east, by 3:25. One ranged player leads it around.
- 40%: Four Felhunters from the west, by 5:10. Stun all four at once.
- 20%: All of them again, by 6:55. Imps explode only when they die: leave them. Burn him.
- 15%: Cave In: raid full.

YOUR ROLE
Tanks (1)
- Never two Slashes in a row alone. Defensives from 20% on.
Healers (3)
- Raid full before each Rain of Chaos: it is most of the damage.
- The one who dispels Chaos must reach the wall (30 yd).
Damage
- Back in front of him for each Slash.
- Interrupt an imp that casts Phase Explosion, or run 10 yd.

GOOD TO KNOW
- Hidden 9th boss, optional. Kill Sonya, then a healer resurrects her body: a green-lit passage opens.
- 192 guilds had killed him by 29 Dec, fastest 6:51. He gives 770 reputation with The Watchers and item level 72 epics.
- Bring Fire Protection Potions, Fire Resistance Aura or Totem, Potion of Demon Slaying, Sapper Charges, stuns.
- Mark of Chaos on a pet (reported 20 Dec)? Dismiss it before the pull.
- {i:286014:Ravenlock's War Horn} (trinket) calls Loren Ravenlock: ~200 damage per second on the boss, 10% haste nearby for 15 s, about once a minute. Do his six Tier 1 quests (Mount Hyjal), then {q:92545:Ravenlock's Quest}. Numbers from players.
- Quel'Shalla quest: equip the Darkened Glaive before the pull.]],
abilities = [[
= Umbrinoth | All fight. | 1295687
* Infernal Slash | 1295687 | fire | | in front of him, first 0:12, every 21 s | ~8,400-10,000, shared by everyone in front. The next one within 20 s hurts more: +50% if you took it alone, +5% if ten shared it. | At least 5 players in front.
* Mark of Doom | 1295704 | shadow | C | the player closest to him, first 0:16, every 41 s | Kills after 10 s. Removed, it bursts on players right next to them. | 5 yd from everyone, then remove it.
* Mark of Chaos | 1295767 | shadow | M | a random player, with Doom | ~340 per second. When it ends an Infernal lands on the spot 3 s later. | To the wall, dispel there, leave.
* Hellfire | 1295874 | fire | | within 10 yd of an Infernal | ~1,700 every 3 s. Infernals stay all fight. | All along one wall.
* Rain of Chaos | 1295719 | fire | | whole raid, first 0:31, every 32 s | ~440 every 0.5 s for 6 s. It can't be dodged. | Raid full before it, group heals.
* Might of the Legion | 1295981 | melee | | himself, from 20% | 15% faster attacks until the end. | Tank cooldowns.
* Cave In | 1295983 | melee | | whole raid, at 15% | 4 s cast, a 2 s stun. | Raid full when it ends.
* Fiery Remains | | fire | | when he dies | Fire within 15 yd of his body. | Melee step back.
= The portals (Nether Tear) | At 80%, 60% and 40% one kind of demon, at 20% all three. | 1295984
* Phase Explosion | 1296425 | fire | I | an imp at ~5% health | It blinks a few yards and casts 1.5 s: ~2,600-3,100 within 10 yd. First cause of wipes. | Interrupt it or run 10 yd.
* Fel Blast | 1296422 | fire | | every imp | ~270 each, twelve of them add up. | First wave: kill them fast. Last wave: heal through it.
* Leeching Strike | 1296665 | melee | | the Felguard | ~11,900 per hit, and each hit heals it ~7,800. | Never tank it: stun, slow, run around.
* Fel Infusion | 1296695 | shadow | | four Felhunters | They heal him about as fast as you hurt him. | Stun all four within 2-3 s: they don't start again.]],
changes = "No change. Blizzard did not nerf him on 16 Dec: he is meant as an optional challenge.",
}

----------------------------------------------------------------------
-- Onyxia's Lair
----------------------------------------------------------------------
C["onyxia"] = {
hp = "~4 million",
text = [[
DO THIS
- Tank at the NORTH wall, raid on her WEST side. Nobody in front, nobody behind.
- 65-40%, flying: whelps from both south caves, then 2 LAIR GUARDS: one tank each, melee out of Blast Nova.
- DEEP BREATH: look where she faces, then run sideways out of that line (5 s). Spread 8 yd for Fireballs.
- She lands: DPS wait. A big whelp pack comes from the caves: one tank and all area damage on it at once.

THE FIGHT
- 0:00: The tank goes in alone, back to the north wall. The raid waits until she is turned.
- 65%: She flies. ~12 whelps after 13 s, 2 Guards after 34 s. Both Guards dead BEFORE 40%.
- 40%: She lands ~15 s later. Tank cooldown.
- After: Stand between the cracks: lava after every roar.

YOUR ROLE
Tanks (3-5)
- Whelp tanks at the south caves, one Guard each by a side wall.
- Second tank second on threat: Knock Away costs the first one threat.
- Fear Ward, Tremor Totem, Berserker Rage for the TANK: she goes after players who don't run.
Healers (8-12)
- Most deaths: whelps 23%, Flame Breath 22%.
Damage
- Biggest damage dealers stand alone in the air: Fireball follows threat.
- Never behind her: thrown into the eggs = whelps too early.

GOOD TO KNOW
- Drakefire Amulet in every bag. Worn, it gives +15 fire resistance.
- 2 Greater Fire Protection Potions each (2 min in Forever): air phase and landing.
- She CAN be taunted. A kill gives 1 Legacy Point.
- Quel'Serrar: put the Unfired Ancient Blade in front of her after 40%, take it after a Flame Breath, use it on her body within 20 min.
- The game files list a Berserk at 10 min, but a kill of 12:09 had none.
- Not sure: at 42%, slow down so the tank is ready (Classic WoW Forever), or go on (Umbral).]],
abilities = [[
= On the ground | 100-65%, and again from 40%. | 18435
* Flame Breath | 18435 | fire | | in front, first 0:11, every 18 s | 2 s cast, ~5,000-6,750, 45 yd. | Only the tank in front.
* Cleave | 19983 | melee | | in front | Hits the players next to the tank. | Only the tank in front.
* Tail Sweep | 15847 | melee | | behind her, 30 yd | Throws you away, into the eggs. | Stand at her side.
* Wing Buffet | 18500 | melee | | in front, only before 65% | ~3,000-4,700 and a knockback. | Tank with the back to the wall.
* Knock Away | 19633 | melee | S | tank, every 30 s | ~5,900, the tank loses threat. | The second tank is ready.
= In the air | 65-40%. | 17086
* Fireball | 18392 | fire | | players high on threat | ~2,700-3,350 within 8 yd, 4-10 in a row, then a pause of ~9 s. | 8 yd apart.
* Deep Breath | 17086 | fire | | the line she faces | 5 s cast, ~5,000-6,700. Often none in a short air phase. | Run sideways out of the line.
* Whelps | 17646 | adds | | ~12, 13 s after take-off | From both south caves. A bigger pack at the landing. | A tank and area damage at once.
= Onyxian Lair Guards | Two, 34 s after take-off, ~330,000-350,000 health each. | 1298427
* Blast Nova | 1298428 | fire | | within 12 yd, every 41 s | 5 s cast, ~3,100-3,500. | Melee run out.
* Ignite Weapon | 1298437 | fire | | 5 yd around its tank | ~2,500-2,750. | Only the tank stays close.
= After the landing | From 40% to the end. | 22686
* Bellowing Roar | 22686 | shadow | | within 35 yd, every 21 s | A 4 s fear. | Fear Ward, Tremor Totem, Berserker Rage on the tank.
* Lava Eruption | 1297431 | fire | | from the cracks, after each roar | ~3,800. | Stand between the cracks.]],
changes = "15-16 Dec: Onyxia -33% health (was ~6 million). Lair Guards and Whelps -30% health.",
}
