# Angry Owl Nest 0.41.0

## New: the guild Market
- **Guild › Market**, next to Orders: offer items you don't need to your guildmates.
- **Offer an item**: click the box, then **shift-click the item in your bags** (or drop it on the box). Pick
  **How many**, add a short note if you want ("free", "for mats", "5 gold"...), then click **Save**.
- **Available in the guild**: every item your guildmates offer, with its real game link (hover it for the tooltip)
  and the owner's name. Click **Ask**: the owner is told in chat. Changed your mind? **Cancel ask**.
- **My items**: what you offer and who asked for it, first come first. **Whisper** them, give the item by mail or
  trade, then click **Remove**.
- Offers disappear after 30 days. Up to 20 items per character.
- Don't want the chat line? My hub › My settings › **Alerts for crafting orders and market asks**.

## Fixes in the guides
- **Well of Sorrow** (Encyclopedia › Raids › Barrow Deeps): the boss card was wrong ("kill the adds in a corner").
  Rewritten: the adds' **green pools are the fix** (step in to lose your Power Overwhelming stacks), keep someone in
  melee, carriers 8 yd apart, enrage at 5:00, 1 tank / 2 healers / 7 DPS.
- **The Watchers**: the Unsullied Owl Statuette gives its 1,500 reputation **only once per character**.


## Renamed: My hub and My agenda
- The left menu **My panel** is now **My hub**, with the hearthstone icon.
- The page the window opens on (your week, your events, To do) is now **My agenda**, with a book icon.

## Kill on sight: reasons, red stamp, names that vanished
- **Pick a reason** instead of typing: **Killing low levels**, **Camping**, **Sneaky attack**, or **Other** (then write
  a few words). The list shows the reason under each name.
- **Red owl stamp over their head**: an enemy on the list gets the guild's owl stamp in red and "Kill on sight" above
  their name plate (open world; the game hides name plates from add-ons in dungeons and raids).
- **Only the zone hears it**: when a guildmate spots an enemy on the list, only members in the same zone get the
  warning and sound. Everyone else just sees the sighting on the Kill on sight page, silently.
- **Turn the sound off**: My hub › My settings › **Kill on sight: warning sound**, then **Save settings**.
- **Fixed: names could vanish from the list.** If a member's add-on files were deleted, the next name they added
  replaced their whole list for the guild. Now their add-on first gets their list back from the guild.

## Guild news: edit a post
- Officers: **Guild › News › Edit this news** puts the post back in the editor; fix it and click **Save the changes**.
  Everyone sees the corrected post. Members who already read it are not asked to read it again.

## New: class recruitment for officers
- **Officers › Class recruitment**: the 9 classes and their 3 specs, with their game icons. Click a spec to open it
  (green tick) or lock it (padlock). Click a class to switch its 3 specs at once. **Open all** and **Lock all** help.
  Nothing changes until you click **Save**.
- **Friends of the guild see it** on **Friend of the guild › Recruitment**, between the recruitment text and the
  Apply card: which specs the guild is looking for, which are locked. Hover a spec for its full name.

## Hyjal Summit guide updated for tonight's raids
- **Encyclopedia › Raids › Hyjal Summit**: the real layout (Bandalar, then 3 wings in any order, then the Rootspire
  once all 9 wing bosses are dead) and a **suggested route**.
- **Every Hyjal boss page** now starts with **DO THIS** (the 4 things that matter) and the last changes, with all
  hotfixes up to Dec 17.
- **New POSITIONS drawing** on each Hyjal boss page: where tanks, healers and damage dealers stand, and what to avoid.

## New Barrow Deeps loot
- **8 new epics** seen in game since Dec 18 are in **Loot & reserves** under **Umbrinoth**, so you can reserve them:
  Left Tusk of Umbrinoth, Right Tusk of Umbrinoth, Pauldrons of Shattered Summits, Drape of the Black March,
  Legion Commander Mantle, Warhide Vest, Dreadbound Sabatons, Defiance Waistcord.
- Six of them show **(To be confirmed)**: they drop in the raid, but no one has confirmed the boss yet.
- **Encyclopedia › Game Changes** updated.

# Angry Owl Nest 0.39.0

## New: officers hard reserve raid items
- **Every officer can hard reserve (HR) items on any raid or dungeon event**, not only the one who posted it.
  Open the event in **Guild > Calendar**, click **Loot & reserves** (or **Set up loot reserves**), then **HR** on
  the items. Mats and recipes too: shift-click the item into the **Other item** box, then **HR**.
- **Works during the raid**: officers can still change hard reserves after reserves are locked.
- **Save loot rules button**: HR clicks and the soft reserve count (Off / 1 / 2 / 3) only take effect when you click
  it. Items you changed show "not saved yet" until then.
- A soft reserve on an item that becomes hard reserved is freed: the player gets that reserve back.

## Fixed: deleting your add-on files no longer erases your events for the guild
- Before, if you deleted your add-on files (SavedVariables) and logged in again, your add-on sent an empty list
  of your events to the guild, and your events disappeared for everyone. Now it sends nothing until you post or
  change an event.
- If an officer is online, your own events and sign-ups come back to you within a few minutes of logging in.
- After a reinstall, the guild rules and the events arrive first; the rest (bank, recipes...) follows.

## Fixed: Calendar broken the first time you open it
- In 0.38.0 the Calendar could show an error ("attempt to index local 'month'") on first open, and the event card
  and sign-ups were missing. It now opens normally. Thanks to the guild member who found it.

# Angry Owl Nest 0.38.0

## Fixed: raid loot lists (soft reserves)
- **Barrow Deeps: all 9 bosses have their loot.** Del'lynar Songwood, Ravus and Darlissa, Sonya Darkhallow and
  Umbrinoth were missing (e.g. Parallax, the staff with 2% attack and casting speed, is on Del'lynar Songwood).
- **Hyjal Summit: no more "Boss not confirmed yet".** Every item is on its boss.
- **Trash recipes** (the new Formulas, Patterns, Plans and Schematics) are in both raids' "Trash" list.
- **Onyxia:** Onyxia Hide Backpack, Head of Onyxia, Mature Black Dragon Sinew and Draconic for Dummies added.
- Lists checked against 3 sources: AtlasLoot (1.7.4), the Dungeon Journal add-on and Wowhead. A few items no source
  places yet sit on their most likely boss (docs/LOOT-SOURCES.md).

## Changed (Blizzard hotfixes of 17 and 18 December)
- **Hyjal Summit boss cards.** The Wild King's 40% health cut is confirmed (Blizzard: "60%" was a typo). The Nythus
  Crushing Brambles damage change is removed, so their damage is back to the old value (still no stuns). Elder
  Minderel starts when Ala'ro is healed; Council of Thorns and Anara Chillwind reset when you leave their area.
- **Camping.** A camp buff now stays on you during a similar class buff: it gives nothing until the class buff ends,
  then works again. The Camp Chair does not stack with Leader of the Pack or Moonkin Aura.
- **Class quests.** Paladins and warlocks with no riding skill after their level 40 class quest get Apprentice
  Riding free: the page names the NPC to talk to.
- **Professions.** Herbalism: twice as many herbs per node, and a small bonus Black Lotus chance. Cooking: 8 recipes
  are no longer Bind on Pickup.
- **Game Changes** updated to 18 December.

# Angry Owl Nest 0.37.0

## Changed
- **Calendar: taller days.** The month takes a bit more of the page, so each day is taller.

## Fixed
- **Calendar: up to 3 events side by side in one day**, centred, never on top of each other (smaller only when 3
  do not fit); more than 3 show "+1", "+2"...
- **Calendar: event icons centred in their day at every window size.** They sat low and off-centre on a big window
  and spilled over the day's edges on a small one.
- **Calendar: one tooltip only.** Hovering a day no longer shows a second text box with the day's events (the list
  below already has them). Hover an event's icon to see its name.

# Angry Owl Nest 0.36.0

## New
- **Encyclopedia > Reputation: how to farm reputation fast.** The general rule first: normal mobs stop giving
  reputation at a standing that depends on the faction (Friendly, Honored or Revered); bosses, quests and item
  turn-ins keep counting up to Exalted. So farm the mobs first and keep your turn-ins and reputation-only quests
  for later. Then each faction that differs: Argent Dawn, Cenarion Circle, Timbermaw Hold, Steamwheedle Cartel,
  Gelkis and Magram, The Watchers, Thorium Brotherhood.

## Changed
- **Calendar: only icons in the month's days.** A name no longer hides the next event's icon. Hover an icon: its
  name (Onyxia's Lair, Barrow Deeps...). Click an icon: that event opens on the right.
- **Calendar: the event open on the right glows gold in the list below**, so you see which one it is.

# Angry Owl Nest 0.35.0

## Changed
- **Guild > Roster: new level 60 summary.** It now spans the whole page above the player list and the player card.
  One small gold card per class: its icon, name and total, then its 3 specs, each with its own spec icon, short
  name and count. Hover a class or a spec: who it is. Characters whose spec is not known yet show under "? not known".

## Fixed
- **Small window: the page column ran out of the window** (Guild has many pages). The column now scrolls with the
  mouse wheel when the window is too short for all its buttons.
- **Small window: the player card in Guild > Roster ran out on the right.** Its boxes (Summary, Talents) now shrink
  to fit, two per row.

# Angry Owl Nest 0.34.0

## New
- **Guild farm marks.** When officers put an item on the guild farm list (Guild > Farm), every member sees it in
  the world, without opening the add-on:
  - a mob that drops it shows the **owl stamp and "Guild target"** over its name plate, and a gold
    **"Guild farm target: Essence of Earth"** line in its tooltip;
  - the first time you target such a mob, a small message tells you what it drops (click it to open Guild > Farm);
  - in your bags and bank, the item gets a **gold halo and the owl stamp**, and its tooltip says
    **"The guild wants this: 12 / 40"**.
  The marks go away by themselves once the goal is reached or closed. Turn them off in **My panel > My settings >
  Guild farm marks on mobs and in bags**.
  Good to know: only mobs known by name to drop the item are marked (world drops from "any mob level 40-50" and
  dungeon trash drops can't be). Inside dungeons and raids the game hides name plates from add-ons: there, the
  tooltip and the message still work. Bag add-ons (Bagnon and others) don't show the halo; the tooltip line still
  shows.

# Angry Owl Nest 0.33.0

## New
- **My hub: one Guild Discord card with both links.** "Guild members (don't share)" and "Friends of the guild"
  (give this one to a friend you invite), each with its own **Copy the link**. Friends of the guild still see only
  their link, on their Connection page.
- **Guild > Roster: Talents tab.** Click a player, then **Talents**: each character's specs (the ones picked on
  My characters, else the talent tree the add-on reads) and the points in each tree (for example Arms 5 - Fury 46 -
  Prot 0). Points show once the player logs that character in with 0.33.0.

## Changed
- **Encyclopedia menu in four parts**, each under a gold title: **Changes & classes** (Changelog, Spells, Macros,
  Companions), **Dungeons & raids**, **Craft** (Professions, Disenchanting, Camping) and **Quests & items** (Class
  quests, Quest bags, Useful items). Encyclopedia now opens on Changelog.
- **Raid guides up to date with today's game.** Every boss card in Barrow Deeps, Hyjal Summit and Onyxia's Lair
  now starts with a **NOW** line: what the 15 and 16 December nerfs changed for that boss (health, melee, spells,
  targets, enrage timer). Numbers inside the fight notes are updated too (for example Prismatic Aegis, Mist-Forgotten
  Horror, Serrated Barb, Hurricane, Moonfire, Enfeeble, Ravish, Fan of Knives).

# Angry Owl Nest 0.32.0

## New
- **Encyclopedia > Camping.** Everything about camps on one page. **How camping works**: one campfire, one object
  per player, sit 1 minute for 1 hour of buffs, and what to place on a raid night. **Campfires**: Basic (3 objects),
  Journeyman (5) and Expert (10), with the blueprint and who drops it. Then every profession: its tier 1, 2 and 3
  objects, the buff (level 60 values), the materials, the blueprint and the boss that drops it with the drop chance.
  Hover any object, blueprint or material for the game's tooltip.
- **Out-of-date warning.** When a guild member runs a newer release of the add-on than yours, a big window opens
  at login and when you open the add-on: "Be careful: your add-on is out of date". It tells you what to do:
  1. open the CurseForge app, find Angry Owl Nest and click **Update**; 2. back in the game, type **/reload**.
  Friends of the guild get it too (the guild member who answers them sends their version). Only real
  CurseForge releases count, never test builds.
- **Guild Discord links.** Officers paste two Discord invite links in **Officers > Officer tools** (one for
  members, one for friends of the guild) and click **Save**. Members see theirs at the top of **My hub**; friends
  of the guild see theirs on their **Connection** page. **Copy the link** opens a box with the link selected:
  Ctrl+C, then paste it in your web browser or in Discord.
- **My characters > Specs.** Pick 1 or 2 specs for each of your characters (the first one is your main spec), then
  click **Save my specs**. Guild > Roster's level 60 summary counts them first; a character with no pick still uses
  the talents the add-on reads.

- **Raid guides updated for the 15 and 16 December raid nerfs.** Encyclopedia > Guides: the **Hotfixes** card of
  Barrow Deeps, Hyjal Summit and Onyxia's Lair lists every boss change. The three bosses behind
  the Barrow Deeps door (Del'lynar Songwood, Ravus and Darlissa, Sonya Darkhallow) now have real tactics.
  The Wild King lost 40% health in game, not the 60% Blizzard wrote; Nythus's brambles hit harder and can't be
  stunned. New boss card: **Umbrinoth**, the hidden 9th Barrow Deeps boss (how to open his passage, his
  spells, tips). Hyjal Summit tips: the 22-slot bag from "The Wild King Must Die", and what to do when the Group
  Finder still shows last week's raid as done. Encyclopedia > Game Changes has the Hardcore date (5 February).

## Fixed
- **Guild > Roster level 60 summary: talent trees did not update.** The add-on now reads the points in each of
  your three trees (the way Forever's talent window does) and sends the change about 10 seconds after you
  learn or reset talents. Players can also pick their specs by hand (My characters > Specs).

# Angry Owl Nest 0.31.0

## New
- **Save buttons everywhere you pick something.** A click on Yes, Maybe, No, a role (Tank, Healer, DPS), a
  character, Every week, a reserve (MS, OS), a tag, a setting or a spec only picks it now. Click the gold
  **Save** button to send it: **Save my answer** (Calendar), **Save my reserves** (My loot & reserves),
  **Save tags** (My characters), **Save settings** (My settings), **Save my specs** (friends). The line next to
  it says "Not saved yet" or "Saved".
- **Friends of the guild**: their menu now comes first, before Encyclopedia. Their **Events** page shows the
  month calendar on top (click a day: its event opens). New **Availability** page: paint your usual week
  (the guild counts you in "Whole guild"), or look at the whole guild's week to pick a good time for an event.
- **Guild > Roster: level 60 summary** on top. How many level 60 characters, how many tanks, healers and DPS,
  and for each class its icon, its count and its talent trees (Prot 2, Fury 3...). Hover a class: who it is.
  The add-on reads each character's talents by itself: a character shows once its player logs it in with 0.31.0.

## Fixed
- **Calendar: a click on a day opens that day's event** on the right (it kept the event picked before). A day
  with nothing says so.
- **Weekly events**: your answer to this week showed on every later week ("You go" everywhere). Each week now
  shows its own answer and its own sign-ups.
- **Friends of the guild whose sign-up did not reach the guild.** A friend's add-on talks to the guild only
  through a guild member it knows who is online. It now remembers up to 12 members (was 6), and a second click
  a few seconds after the first is no longer lost. The friend's event card says when the guild has the answer.

## Changed
- **The event list under the calendar** is easier to read: one small card per event with its icon, time, who
  posted it, how many go, and your answer in words ("You go", "Not answered"). Cancelled events (officers only)
  say "Cancelled" in red instead of being greyed out.
- **Encyclopedia > Changelog** is up to date with the latest Forever changes: the December 15 hotfixes
  (Holy Paladin, Priest, Restoration Shaman and Warrior changes, easier Barrow Deeps and Hyjal Summit trash
  and bosses, set bonuses that now work), the December 16 raid nerfs (Barrow Deeps, Hyjal Summit and Onyxia
  bosses with much less health) and the December 14 raid loot update.

# Angry Owl Nest 0.30.0

## New
- **Friends of the guild get the guild window**: same look, same menus card and gold thread, resizable, instead
  of their small panel. They see two menus: **Friend of the guild** (Events, Post an event, Recruitment, Rules,
  Connection) and the whole **Encyclopedia** (every raid and dungeon guide, macros, spells...).
- **My settings > Interface > Opens at**: the window opens at the last size you used, the smallest, or the
  largest (the whole screen).
- Also new in 0.29.0 (missing from its notes): **Minimum level** for events. In the Calendar form, pick
  Any, 10, 20... 60: characters under it can't answer Yes or Maybe (friends of the guild too).

## Changed
- **Sharing your gold with the guild is now off by default**, and it was turned off once for everyone.
  Turn it back on in My settings > Sharing if you want the guild to see it.
- The add-on's **Copy** window (macros, exports) is one solid black window in the middle of the screen,
  sized to its text (fixed in 0.29.0: Copy on a macro opened a huge see-through gold window).

## Fixed (in 0.29.0)
- A friend of the guild's alt showed the application written on their main: each character now has its own.
- Encyclopedia > Macros: the Make the macro, ? and Copy buttons sit in their own column of the open macro card.

# Angry Owl Nest 0.29.0

## New
- **Encyclopedia > Quest bags**: every quest reward bag of **12 slots or more** on Forever, from the 12-slot Old
  Toolbox (level 14) to the 18-slot Hyjal Postal Satchel (level 56), plus warlock soul bags and hunter quivers.
  Click a bag: its slots, level, faction, and the quests step by step (hover a quest or item for its tooltip).
  Your faction's steps come first.
- **Work in progress** icon (a wrench): shows what is coming next. **Encyclopedia > Useful items** (speed items,
  mount speed, root breakers...) and **Companions > Vanity pets** (cats, frogs, owls...) are on the way.

## Fixed
- **Finished events leave every list**: an event disappears 1 hour after it ends (its length, or 3 hours when
  none was set), for members and friends of the guild. A weekly event moves on to next week at the same time.
  Before, it stayed listed for a whole day after it started.
- The **Friend of the guild** panel shows the add-on's version next to its title, like the guild window.

## Changed
- **Kill on sight is back**: Guild > People > **Kill on sight**, right after the Banlist. Right-click an enemy
  player > **Add to kill on sight**, or type `/nest kos` (your target) or `/nest kos Name`. The alert can be
  turned off in My settings.
- **Recruitment** moved to Guild > Home, right after the Charter.
