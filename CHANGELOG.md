# Angry Owl Nest 0.27.0

## Fixed
- **Events created twice**: an event posted from one of your characters showed up a second time under your
  other character's name (with its own sign-up count). One post is now one event, on every character.
- **Weekly events**: sign up for **this week only** (the default), tick **Every week** to come every week, and
  still answer **No** for one week. The Calendar shows each week's own sign-ups.
- **Weekly raid reserves**: your soft reserves carry over from week to week and can be changed for any week.
- **Loot & reserves**: the buttons at the top right no longer overlap. The "Use ... for this event" button is gone
  (picking the raid in the event form does it).
- **Gear**: enchant names now show on every enchanted item (some showed "enchanted" only).
- **Boss data** is collected from more places (name plates, boss frames, group targets) and the add-on keeps a
  short list of why a boss was skipped.
- **Links** (items, spells, quests): hover shows the game's tooltip and shift-click puts the link in chat, in
  every guide card and text box.

## Security
- A **friend of the guild** can no longer invite other players as friends of the guild.
- The add-on works only for **Angry Owl**: players in another guild only get the friend panel, never a full
  window for their own guild, and see none of our data beyond what friends see.

## New
- **Friend panel** redrawn like the guild window: menu card on the left, gold thread, cards. Pages: **Events**,
  **Post an event**, **Recruitment**, **Guides**, **Rules**.
- **Friends post events** (3 at a time). Raids only for **trusted friends**: officers tick **Trusted friend** in
  Guild > Friends of the guild. Friends turn on soft reserves on their own raids and dungeons.
- **Recruitment** for friends: the officers' message named **Recruitment** (Officers > Announcements) and an
  **Apply** card. Applications arrive in **Officers > Inbox**.
- **Master loot**: one card per item. One click on **Roll** announces it in the raid and starts the roll: its
  soft reservers roll, or everyone rolls OS when nobody reserved it. A note warns when Gargul, RCLootCouncil or
  another loot add-on is on too.
- **My characters** redrawn: your characters in a column, the picked one in cards (who it is, tags, gear in two
  columns with enchants, professions with icons, nickname). **Main** is now a tag (one character at most,
  optional) instead of a button.

## Changed
- Bosses use a **crown** icon (not Onyxia's head).
- **Loot & reserves**: bigger reserve card, smaller item list, raids / new Forever dungeons / dungeons grouped in
  the instance column.
- Calendar hover: the time, the title and the sign-ups, the same way on every day.
- Renamed **Guild recipes** to **Recipes** and **Guild farm** to **Farm**.
- **Guild > Recruitment**: one inviting line, a bigger text box, **Apply** at the bottom right.
- Notepad and the roster's summary in gold cards.

# Angry Owl Nest 0.26.0

## New
- **Encyclopedia > Disenchanting**: what your items turn into. Pick **Green armor**, **Green weapons**, **Blue items**
  or **Purple items**, then the item level: chance bars, the materials (hover for the tooltip), how many 10 items
  give on average, and every level at a glance. **Good to know** explains what decides the result (armor type and
  slot don't matter) and how to disenchant on Forever.

## Fixed
- A **friend of the guild** who is in another guild now gets the **Friend of the guild** panel, not the full guild
  window. (Their own guild's members were counted as add-on users even without the add-on.)

# Angry Owl Nest 0.25.0

## Changed
- **My hub** now holds your week: one big card with **My usual week**, **Whole guild** and the server time,
  right where the window opens. The separate My availability page is gone.
- **My events** card under it: the events you said Going or Maybe to, soonest first. Click one to open it in the
  Calendar.
- The **To do** cards come last and only show what needs you (rules changed, events to answer, reserves to pick).

# Angry Owl Nest 0.24.0

## Changed
- **My panel** replaces "Me". Its pages in order: My hub, My availability, My characters, My loot & reserves,
  My feathers, My notepad, My settings.
- The raid roster rules card is now the same size as the guild rules card.
- **Same spacing everywhere**: the gap between columns is now the same on every page, from the left menu to
  the last card.
- **Guild recipes**: the search and filters sit in their own small card above the recipe list. Search boxes on
  other pages got their small card too.
- **Macros**: the open macro card grows with its text (no more overlap on the cards below), scrolls into view
  when you open one low in the list, and the gold thread now goes to it without passing under other cards.
- **My hub** is now a short **To do** list: only what needs you (rules changed, events to answer, next event,
  reserves left to pick, your week to fill in).
- **Left menu**: its card now ends right after the last button.
- **Encyclopedia > Companions** (was Pets): columns like the rest of the add-on. Pick **Beasts**, **Beast training**
  or **Demons**, then one item in a single column, linked by the gold thread; its skills open in the gold card.

# Angry Owl Nest 0.23.0

## New
- **Encyclopedia > Class quests**: the class mount quest lines, step by step. **Felsteed** and **Dreadsteed**
  (warlock), **Warhorse** and **Charger** (paladin), including the Undead paladin lines that are new on Forever
  (Danitha Morr in Tirisfal, Forsaken Charger). Your faction's steps come first. Every quest, item and reward is a
  game link: hover it for the tooltip. Materials and gold are listed.

# Angry Owl Nest 0.22.0

## New
- **Encyclopedia > Pets > Warlock demons**: Imp, Voidwalker, Succubus, Incubus, Felhunter, Infernal and Doomguard.
  Click a demon: how to get it (the quests are game links, Horde and Alliance), then every skill and every rank,
  the warlock level, and the Grimoire that teaches it (game links: hover for the tooltip, shift-click for chat).

## Changed
- **Cleaner screens**: every list now sits in its own small gold-bordered card (14 pages tidied).
- **Left menu**: the buttons sit in a black card with a thin gold border; the guild seal has the same space above
  and below it.
- **Thinner gold thread** between columns, as thin as the card borders, with rounded turns. In Macros it now also reaches the open
  macro.
- **My settings** in cards: Sharing, Interface, Menus I use, About. Technical numbers are for officers only.
- Real tick boxes instead of "[x]"; "Other" menu group renamed "Notes & settings".

# Angry Owl Nest 0.21.0

## Changed
- **3 menus instead of 7**: **Me** (everything about you) and **Guild** (everything you do with the guild),
  plus the Encyclopedia. The window opens on **Me > My hub**.
  - **Me**: My hub, My loot & reserves, My characters, My availability, My feathers, My notepad, My settings.
  - **Guild**, in small gold groups: **Home** (News, Calendar, Charter), **People** (Roster, Friends of the guild,
    Recruitment, Banlist), **Raid leading** (Leader panel, Master loot), **Craft** (Guild farm, Guild recipes,
    Orders, Donations).
- **Every member can post raid events** now (it was officers only). Officers can close a kind of event again in
  Officers > Officer tools.
- **Leader panel and Master loot are for every member**: they work as soon as you lead the group or the loot.
- **Calendar**: the event card is only as tall as what it shows, the buttons sit right under the answers, and the
  list of who comes has its own small card below that scrolls (40 players fit). After **Post**, the event shows a
  green tick **Online** and a message confirms the guild sees it.
- **Encyclopedia > Pets**: families and skills are small buttons, two per row. Every skill and every rank is a
  real game link: hover it to see what it does, shift-click to put it in chat.

## New
- **Officers > Inbox**: officer applications (from Guild > Recruitment) and ideas (the Feedback button), in two
  cards. A gold dot shows when something new arrives.

## Removed for now
- PvP roster and Kill on sight (nobody plays PvP in the guild yet), Guild bank, Prices (price add-ons like
  Auctionator already do it), My economy and Rewards (until the shop opens). They can come back later.

## Fixed (new-player review)
- Calendar: a kind of event the officers closed is greyed with the reason, instead of refusing it at Post.
- Guild > Banlist: "Import my ignore list" is for officers only (one click published a whole ignore list).
- "Export (JSON)" buttons (My availability, Donations) are for officers only.
- The unfinished "Contribution" tab is gone from character sheets; the starting guild rules no longer end with a
  note for officers.
- Tips and messages name the new menus (Me, Guild).
- After a reinstall, your own data (first steps, accepted rules) sometimes did not come back from the guild.

# Angry Owl Nest 0.20.0

## Fixed
- **Security**: a member with a modified add-on could send data in an officer's name (rules, access removal,
  feathers, attendance, donations) and other add-ons accepted it. Now officer data only counts when it really
  comes from an officer, a copy of your own data sent back by someone else is never kept, and data dated in the
  future is refused.

## Changed
- **User > My hub** (was Guild > Home): your next event, events waiting for your answer, your reserves and your
  feathers. The window now opens here. **Guild > News** shows the guild news.
- **The gold thread** now links the whole path you clicked: left menu, page, then every column of the page
  (for example Encyclopedia > Macros > Warlock > Core).
- **Encyclopedia > Raids and Dungeons**: pick a raid in the first column, its bosses appear in a second column,
  and the guide opens in a gold card on the right.
- **Guild > Bank**: the items sit in a gold card, in 1 to 3 columns (icon, name, count) depending on the window
  width. Hover an item to see where it is; shift-click to link it in chat.
- **Calendar > Post an event**: a bar shows who can play on the chosen day, hour by hour (the guild's usual
  weeks). Brighter = more players. Click an hour to start the event then.
- **Weekly events**: your soft reserves carry over to the next week. You can still change them each week until
  the reserves are locked.
- **Encyclopedia > Changelog**: Feast of Winter Veil (Dec 15 - Jan 2) added.

# Angry Owl Nest 0.19.0

## New
- **Edit an event** (Calendar > an event > **Edit event**): change the day, time, group size, raid, reserves or
  text after posting. The organiser and every officer can; everyone sees the change.
- **Lock reserves** (PvE > Loot & reserves, or Master loot): the organiser or an officer locks the reserves
  when the raid starts, and nobody can change them any more. The **first boss pull locks them by itself**.
  **Unlock reserves** opens them again.
- **Reserves left**: leave the reserve page with reserves still free and a small card reminds you
  ("Click to reserve now, or later"). It never blocks you.

## Changed
- **Feathers**: the guild currency is now called **feathers** (it was "guild points"). The **Points** menu is
  now **Feathers**: **My feathers** (was Guild points), **Rewards** (was Reward shop) and **Donations**.
  Nothing is lost: your balance is the same, only the name changes.
- **Settings** moves into **User**: **User > My settings** and **User > Feedback**. The left menu no longer has a
  Settings button; a **gear** button at the top right (next to Feedback and ?) opens My settings.
- **Guild > Recruitment**: **PvE officer** first, then PvP, Craft and Roleplay officer. The Apply card now
  comes after the cards and scrolls with them: on a small window it no longer covers "What we ask".
- **Loot & reserves**: the event bar lists **My reserves**. Browsing another raid or dungeon shows its loot
  only, without your reserves or the MS / OS buttons (you reserve on the event's own raid).
- The guild seal at the top left is about 10% smaller.
- **Feathers > My feathers**: the feather values (gold, items, events) are no longer shown. A **Work in progress**
  card says the guild wants to reward everyone who helps it (farming, helping members, crafting,
  attunements...) and asks for ideas: **Suggest an idea** sends yours to the officers.

- **Guild farm** moves to the **Guild** menu: it is what the guild needs to progress, not only a reward.
- **User > My characters and My economy**: everything sits in one gold card again, anchored on the left;
  on a wide window the tabs (Summary, Tags, Professions, Gear) and buttons no longer drift to the right.
- **My nickname** (User > My characters): type what the guild should call you and click **Save**. It shows
  next to your characters in the roster and in event sign-ups, on every member's add-on.
- **Make this my main character** now says what it does: the guild sees all your characters under your
  main's name (roster, sign-ups, "alt of").

## Fixed
- **Soft reserves**: clicking your **MS** or **OS** again now takes the reserve back, so you can pick another
  item. Before, the second click kept it.
- **Calendar**: a weekly event now shows on every week of the month (up to 8 weeks ahead), not only once.
- **Encyclopedia**: its page column now shows full buttons (icon and name: Raids, Dungeons, Macros...) like
  every other menu, instead of icons only.
- **Texts stay inside their cards** when you resize the window (Kill on sight, Bank, Calendar, Shop and the
  other empty-page messages): they wrap to the card's width instead of a fixed width.
- **Calendar month**: each event shows its icon and its name in the day card. One event: a big icon in the
  middle with the name under it. Several: one line each (icon + name), then "+2" when they don't all fit.
  Sizes follow the card's size.
- **Guild > Charter > Raiding elsewhere**: the form card keeps its place and size when the window gets taller.
- **Full screen**: pages stay right next to their column of page buttons; no more gap in the middle when the
  window is very wide.

# Angry Owl Nest 0.18.0

A simpler add-on: fewer menus, every page one click away, a real calendar.

## Changed
- **Fewer menus**: Guild, User, PvE, PvP, Crafting, Points, Encyclopedia and Settings (officers also get
  Officers). Nothing was lost:
  - **Guild > Home** (was News) opens first: **For you** shows your next event, the events waiting for your
    answer, your reserves, your week and your points. Click a card to go there. The guild news is next to it.
  - **Banlist** and **Recruitment** are now Guild pages.
  - **Guild > Charter** holds every rule: Guild rules, Raid roster rules, Raiding elsewhere.
  - **Points** (was Shop): Guild points, Reward shop, Guild farm, Donations.
  - My schedule, Raid events and PvP events are gone: use the Calendar's **Mine**, **Raid** and **PvP** filters.
- **Pages in a column**: the pages of a menu are now buttons in a column next to the left menu (icon and
  name), linked to it by a thin gold line, instead of tabs at the top. The window is a little wider to fit them.
- **Calendar = a month**: black day cells with each event's icon (Onyxia's head for Onyxia...), < and > for
  other months, **Today**. Click a day to see its events in the card below. New **Mine** filter.
- **Post an event, simpler**: click a day in the month (or < >), set the time with < and > (15 minutes a
  step, or the mouse wheel) or **Now**. Nothing to type. Past 8 weeks it says so instead of jumping back to today.
- **Settings > Menus I use**: hide the menus you never open (Guild, User and Settings always stay).
- **Only what is yours**: members no longer see the Leader panel (leaders, assistants and officers do),
  Announcements (officers send them), **Sync now** and **Export** in Settings.
- **First open, lighter**: you accept the guild rules **once**. When officers change them later, Home shows a
  card to read them again; nothing is locked. Your usual week is no longer forced: a card on Home and a gold
  dot on **User** remind you until you fill it (+1 guild point).

## Fixed
- Texts that pointed to "Guild > Officers" (gone) now point to **Officers > Officer tools**.
- Chat buttons (announce, master loot rolls, briefing, reserves) say so when the game refuses the message.
  **Master loot** no longer starts a roll whose message did not reach the group.
- **Post an event, Raid or Dungeon**: the **Pick the raid / Pick the dungeon** button has its own row above
  the title, and its list stays inside the card. Long grey hints in text boxes no longer spill out.

# Angry Owl Nest 0.17.0

## Changed
- **Encyclopedia > Macros, clearer**: pick a class, then a category in the second column (a gold thread links
  them), then a macro card. The macro opens right under its card with **Make the macro** and **Copy**
  (click the card again to close it). Nothing is stuck to the bottom of the window any more.
- **Tabs at the top of each menu** now look like the left menu buttons, more spaced and centred.
- **Encyclopedia tabs** in a new order with short names: Raids, Dungeons, Macros, Spells, Professions, Pets,
  Changelog ("Hunter pets" is now **Pets**, "Game Changes" is now **Changelog**).
- **One size for every menu button**: the left menu is a little narrower, and its buttons, the tabs and the
  columns (classes, categories, professions) now all have the same size.
- **Calmer resizing**: the left menu buttons stay at the top (they no longer drift to the middle), and the
  macro cards keep their place, at most 3 per row.
- Officers > Recruitment: **Raid leader** is now **Raid officer**.
- **Leaving the guild**: if a character leaves the guild (or is removed), or the officers revoke your access,
  the add-on deletes the guild's data on that PC (officers keep theirs). It stays if another of your
  characters is still in the guild.

# Angry Owl Nest 0.16.0

## New
- **Pick the raid or dungeon when you post an event**: choose **Raid** or **Dungeon**, then click
  **Pick instance** next to the title. A list shows the instances (new WoW Forever ones first). Your pick fills
  the title and the group size, and **loot reserves** use that instance's loot list and the officers'
  default hard reserves. Typing the name in the title still works.
- **Guild > Friends of the guild**: every friend of the guild who came by in the last 30 days, with their own
  guild, level, class, the 2 specs they play, and what they got in our raids (hover a row for the list).
  Their gear: inspect them in the game when they are near you (the add-on has no armory for them).
- **Friend panel: My specs**: friends of the guild pick the 2 specs they play (top right of their panel).
- **Officers > Recruitment** comes first, with an **Apply** box: pick a role, write a few lines, click
  **Apply**. Officers read it in Settings > Feedback.
- **Encyclopedia > Macros, new look**: category cards on top (Core, Control...), the macros as cards, and the
  picked macro docked at the bottom with **Make the macro** and **Copy**. The macro rules are behind the **?**.
- **Encyclopedia > Hunter pets, new look**: every pet family as a card with its icon. Click one: the skills it
  can learn (with their icons), each rank and which beasts teach it. **Pet skills** shows the old list by skill.

- **Officers > Access** (officers only): **Revoke access** for a player. Every guild add-on then ignores them
  (no sync, no events, no sign-ups) and their add-on shows "Access removed". A player an officer puts on the
  banlist is revoked too, until the report is cleared. **Restore** gives access back. Works for guild members
  and for friends of the guild (their friend panel says "Access removed").

## Changed
- The **Raid** menu is now called **PvE**.
- **Officer tools** is hidden for players who are not officers (it was shown greyed).
- A friend of the guild who is in another guild (where nobody uses the add-on) now only gets the friend
  panel: events, sign-up lists and guides. No more greyed pages.
- User > My availability: **My week** is now **My usual week**.

# Angry Owl Nest 0.15.0

## Fixed
- **Plan events weeks ahead**: when you post an event, the day can now be up to **8 weeks** away (it stopped at
  6 days). Next to the day: **<** and **>** move one day, **+7** jumps one week, clicking the day moves one day.
  Guild members and friends of the guild see and sign up to these events like any other.

## Changed
- **Raid > Master loot** is bigger and follows the window size: the drops and the selected item take more room.
  While a corpse is open, the players are shown as **name buttons in class colours**, in several columns, sorted
  A to Z, with the reservers and the roll winner first (gold border). Click a name to give the item.
- Encyclopedia > Game Changes updated with the latest WoW Forever changes.

# Angry Owl Nest 0.14.0

## New
- **Encyclopedia > Game Changes**: what Blizzard changed in WoW Forever since launch, newest first, as short
  cards with their source. Status buttons on top: **Live**, **Announced** (coming soon, with the date),
  **Undocumented** (found by players), **Reverted**. Left column: all changes, **My classes** (only the classes
  of your characters), classes, raids, dungeons, professions, PvP, items, world, system, economy. Changes since
  your last visit say **NEW**. Updated with each version of the add-on.
- **Tips behind the ? button**: a question mark at the top right of the window (next to Feedback) opens the
  add-on tips, as gold cards. New tips: soft reserves, the calendar week strip, Officers, Game Changes and the
  /nest commands. They still open by themselves once, after the guild rules and your week.
- **Raid > Master loot**, for the master looter: every item from the corpses you open (tonight's drops), with
  **HR**, **SR** or **Free** and who reserved it. One click posts the roll in the group: **Start roll** (only
  the reservers, main spec first), or **MS roll** (/roll 100) then **OS roll** (/roll 99) for a free item. The
  add-on reads the rolls for 30 seconds and shows the best one. **Give to** hands the item to the winner from
  the open corpse, or click a name in the list (hard reserves).
- **Loot history**: everything handed out (item, who got it, the roll, SR / HR / MS / OS, boss, raid), shared
  with the whole guild and kept **8 weeks**. Search by player or item at the bottom of **Raid > Master loot**.
  Officers can keep it 2 to 26 weeks, or clear it.

## Changed
- The **Guild > Welcome** tab is gone (its tips moved behind the ? button).
- The gold card for a reserved item is shown to everyone, but only the master looter (or the leader when
  there is no master looter) can click it: it opens **Raid > Master loot** on that item.

# Angry Owl Nest 0.13.0

## New
- **Loot reserves (soft reserve and hard reserve)**, optional per event, for raids and dungeons:
  - When you post an event, pick **1, 2 or 3 soft reserves** per player (or **Off** for a normal run).
  - New page **Raid > Loot & reserves**: every Forever raid (Barrow Deeps, Hyjal Summit, Onyxia's Lair) and
    every dungeon, loot by boss with the game's tooltips. Click **MS** or **OS** (main or off spec) to reserve.
  - The organiser hard reserves items (**HR**: off roll), mats and recipes too. Officers save a **default HR
    list** per raid; new events for that raid start with it.
  - **Friends of the guild** reserve from their panel (**Reserve loot**). Pugs need the add-on to reserve.
  - When a reserved item drops, a card shows who reserved it; click to announce it in the group. Main spec
    reservers roll first; the add-on tells the leader the highest roll.
  - **Lose the roll on an item you reserved: +1 guild point** (written by an officer's add-on in the group).
  - Item tooltips show who reserved the item during the event. SR+ is planned, shown greyed out.
- **Where items drop**: item tooltips, Crafting recipes and the guild farm show the boss and dungeon or raid
  that drops them (loot tables of AtlasLoot Classic Forever).
- **Encyclopedia > Professions** (moved from Crafting > Guides): for each profession, where the **Horde
  trainers** are for each rank (Orgrimmar first, map coordinates), your next trainer step, what WoW Forever
  changed, and the gathering and fishing details. Recipe colours and the "what to craft now" list are gone.
- **Encyclopedia > Macros**: 184 macros instead of 55 (new groups: Leveling, Tank, PvP, Totems, Forms), drawn
  as gold cards with spell icons. Spells new in WoW Forever (Victory Rush, Penance, Riptide, Wild Growth) work
  when your character knows them.
- **Officers** in the left menu (crown): officers get their tools; everyone else sees the officer roles the
  guild is looking for (PvP, roleplay, craft officers, raid leaders).
- **Guild > Calendar**: a week strip at the top (today and the next 6 days), each day with its events as small
  icons with raid size and time (dragon head for Onyxia, own icons for Barrow Deeps and Hyjal Summit); click a
  day to jump to it. Clear **SHOW:** filters with icons; **Post an event** on the right.
- **Crafting > Guild recipes**: what all the reagents cost at the auction house now (Auctionator, TSM or typed
  prices), and which reagents have no known price.

## Changed
- The add-on is now under the **GNU GPL v2 or later** (was MIT), so it can use AtlasLoot's loot tables.
- Left menu: every button the same size and centred; the guild seal shrinks on small windows, nothing overlaps.
- Profession, class and recipe columns end after their last button.

# Angry Owl Nest 0.12.0

## New
- **Raid and dungeon guides** redrawn as gold cards: boss tiles with pictures and damage icons (frost, fire,
  arcane, heavy melee...), which entrance leads to which boss (Barrow Deeps: Winterspring, Azshara, Mount Hyjal),
  tips, hotfixes (11 December Anara Chillwind changes added). Click a boss to open its page.
- **Friends of the guild** can read the raid and dungeon guides (Guides button on their panel).
- **Crafting > Guides**: for each profession, what to craft now (read from your profession window: orange and
  yellow recipes), your next trainer step, and what WoW Forever changed. Mining, Herbalism, Skinning and
  Fishing show the skill needed per vein, herb, creature level and zone, plus rare finds; Mining and Herbalism
  list the zones to farm for each skill range.
- **Esc > Options > AddOns > Angry Owl Nest**: the add-on's settings in the game's options. `/nest options`.

## Changed
- Friends of the guild see every kind of event (raids, dungeons, farming, PvP...). The **Friends** box is ticked
  by default when you post an event; untick it for a guild-only event.

# Angry Owl Nest 0.11.0

## Fixed
- No more chat spam "No player named ... is currently playing". The add-on no longer sends its hidden
  messages to guildmates who are offline, stops at once when the game says a player left, and hides that line.

# Angry Owl Nest 0.10.0

## New
- **Window**: always fits your screen; a **full screen** button; `/nest reset` puts it back in the middle.
- **Encyclopedia**: Spells and Macros pick the class from a column of class icons.
- **My economy**: gold per character.
- Members no longer see cancelled events.
- User tabs reordered (My schedule second, My notepad); Guild farm comes first.

## Also in 0.10.0 (first published as 0.9.0-beta4)
- **PvP**: a PvP roster (characters tagged PvP), PvP events, and Kill on sight with the sightings on the same page.
- **Friends of the guild**: they accept their own rules (third box of the charter), then see the event sign-up list.
- **My availability**: server time is the reference, with a Server time and a Your time clock; hours read 12 AM ... 10 PM.
- **Guild recipes**: profession icon buttons, crafters on the right, "I know it" and Skill filters.
- **Spells** and **Macros**: pick the class in a left column of buttons with the game's class icons.

## Changed
- User tabs: My availability, My schedule, My characters, My economy, My notepad. My economy shows all your characters, or the one you click; My characters no longer has an Economy tab.
- Crafting: **Guild farm** (was Farm) is now the first tab.
- Cancelled events are hidden from members (officers and the organiser still see them).
- User pages renamed: My availability, My economy; tags are now in My characters. The Crafters page is gone (crafters show in Guild recipes).
- Login opens the guild rules, then My availability, until done.
- Right-click an enemy player: Add to kill on sight (no more banlist entry there).
- Posting an event no longer signs the organiser up.

## Fixed
- The window could open bigger than the screen. It now always fits your screen; new full-screen button (top right) and `/nest reset`.
- The character you play now shows its portrait on its card.

---

# Angry Owl Nest 0.9.0-beta3 and before

Big update since 0.7.0. Everything is in English.

## New
- **First open**: the add-on opens by itself at login on the guild rules; accept them, then fill your
  availability and click **Save**. The rest stays locked until then.
- **Saving is the same everywhere**: a page with a **Save** button saves only when you click it (it then
  reads **Saved**); without one, a click saves at once.
- **Friend of the guild**: players outside the guild can install the add-on and sign up for events the
  organiser opened to friends (tick **Friends** when you post). Invite them with a right-click on their name
  › **Invite as friend of the guild**. Works for players in other guilds too. No Discord needed.
  Friends see the same sign-up list as the guild (name, class, role).
  Friends first accept the guild's **friends of the guild rules**, written by officers in Guild › Charter.
- **Calendar**: posting an event no longer signs you up; answer from the event if you go.
- **Guild news**: officers post news; you see it once at login, with today's events.
- **Encyclopedia** (left menu): Spells, Macros (one click makes the macro), Hunter pets, Raids, Dungeons (boss guides).
- **Raid > Leader panel** (leader, assistants, officers): buffs, flask and food on everyone, out of combat.
  Pre-pull briefing on your ready check, **Pull in 10** button.
- **Item sources**: tooltips and the Farm page show where an item comes from (no drop rates).
- **Calendar**: sign up with any of your characters.
- **Crafting orders**: order a craft in one click; the crafter is told.
- **Guild recipes**: hover a recipe to see the game's tooltip (the item, or what an enchant does).
- **Guild charter and roster rules**: read and accept in one click. Officers see who accepted (Guild > Officers).
- **Welcome page** and **+1 point** the first time you do each key thing.
- **Feedback** button: send an idea or a problem to the officers.
- **Guild > Announcements** (officers): the recruitment message and other ready-made messages, sent to Trade, General, LookingForGroup, Say or Guild in one click.
- **User > Notepad**: your private notes, the same on all your characters.

## Changed
- Menu in sections: Guild, User, Crafting, Raid, PvP, Shop, Encyclopedia.
- Guild tabs: Welcome, News, Calendar, Roster, Bank, Charter, Officers. The add-on opens on News.
- PvP tabs: **PvP roster** (new: the guild's characters tagged PvP), PvP events, Kill on sight (sightings now on the same page).
- Bigger window, standard minimap button, 12-hour times.
- New look: gold-glass side panels with fine gold borders; your characters shown as cards with portraits.
- A big window keeps pages centred.
- Your points are never lost: if your saved data is deleted, the guild gives them back.
- User pages renamed: **My availability**, **My economy**. Character tags moved into **My characters › Tags**.
- **Guild recipes**: professions are icon buttons; new filters **I know it** and **Skill**; the crafters of a
  profession (ranked by skill) show on the right, click one to see only their recipes. The Crafters page is gone.

## Fixed
- Reagents not loaded yet showed a number instead of their name.
- Your played character's card could be missing in My characters.
- `/ginvite` was blocked by the add-on.
- Kill on sight no longer marks targets by itself (not allowed on WoW: Forever).
- Charter line breaks are kept.
- Right-click on an enemy player now offers **Add to kill on sight** (instead of the banlist).
- Right-click on a creature no longer offers "Report to the banlist" (players only).
