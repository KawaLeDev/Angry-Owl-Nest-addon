# CurseForge page text

To paste into the project description (CurseForge accepts Markdown). Everything below the line is the page text.
Keep it true to the code: moderators check that the description matches the add-on. Last rewrite: 2026-12-11
(features through 0.9.0-dev70).

---

# Angry Owl Nest

**The guild hub for WoW: Forever.** One add-on, black and gold, for guild life: guild news and calendar,
who can craft what, raid tools and guides, a spell and macro encyclopedia, a shared banlist and kill-on-sight
list, guild bank, farming, donations and feathers.
**Members have nothing to fill in**: the add-on reads what the game shows and shares it with the guild, silently.

Made by and for the **Angry Owl** guild (Horde, RP-PvP). Free and open source (GPL v2 or later): any guild can use it.
English only.

> **Early access (version 0.10).** The add-on is used every day by its guild and still changes often.
> Some features on the newest raids are marked **UNVERIFIED** in game until the guild confirms them.

## For everyone

- **Home**: opens first. **For you**: your next event, events waiting for your answer, your loot reserves,
  your feathers. Next to it, the guild news (you also see it once at login).
- **Calendar**: a month view with each event's icon on its day (Onyxia's head for Onyxia...). Post a dungeon,
  farm run, raid or PvP event in a few clicks: pick a day, set the time with arrows. Everyone online with the add-on is
  told and reminded 15 minutes before. Sign up in one click with your role, **with any of your characters**.
  Weekly events, events for a tag only (Raiders, PvP...). The organiser and the officers can edit an event later.
- **Loot reserves**: optional per event, raids and dungeons. The organiser sets 1, 2 or 3 soft reserves per
  player and hard reserves items (gear, mats, recipes; officers keep a default list per raid). Everyone, friends
  of the guild included, reserves from the instance's loot list in main spec or off spec. When a reserved item
  drops, a gold card shows who reserved it. Lose the roll on your reserve: +1 feather. Reserves lock
  when the raid starts (the organiser's button, or the first boss pull by itself).
- **Master loot**: the master looter sees every item of the corpses they open, who reserved it, one-click rolls
  (reservers first, then main spec / off spec) and **Give to** the winner. A **loot history** (who got what, the
  roll, the boss) is shared with the guild and kept 8 weeks.
- **Friend of the guild**: right-click a player outside the guild › Invite as friend of the guild. They click
  the card and sign up for the events opened to friends (a pug for a raid), even if they are in another guild.
- **Guild recipes and crafters**: every recipe your guildmates know, searchable, crafters online first,
  reagents with what is in your bags and what they cost at the auction house now (Auctionator or TSM prices).
  Item tooltips show who in the guild can craft it. Place a crafting
  **Order** in one click; the crafter is told.
- **Item sources**: item tooltips and the Farm page show where an item comes from (dungeon, boss, zone,
  vendor, quest). No drop rates.
- **Encyclopedia**:
  - **Spells**: every class's spells and levels, read from the game by guild members.
  - **Macros**: a library of about 180 ready-made macros for the nine classes; **Make the macro** puts it in your
    macros, ready to drag to a bar.
  - **Hunter pets**: every pet skill, its ranks and the beasts that teach it.
  - **Raids** and **Dungeons**: Forever's raid and dungeon guides, boss by boss (strategy, gear, consumables). Members propose
    changes, officers approve them.
  - **Professions**: where the Horde trainers are for each rank, what WoW Forever changed, and gathering details.
  - **Game Changes**: every WoW Forever patch note and hotfix since launch in short, plus announced and
    undocumented changes. Filter by status, area or your own classes.
- **Recruitment**: which officer roles the guild is looking for, and an Apply box.
- **Menus I use** (User > My settings, or the gear button): hide the menus you never open, so the add-on stays small for you.
- **Shared banlist**: report a player with a reason, or import your ignore list in one click. Warning in their
  tooltip and when they join your group, invite you or whisper you.
- **Kill on sight**: put an enemy on the list (right-click, or `/nest kos` on your target). When anyone in the
  guild sees them: an on-screen alert, a sound, and the guild is told where.
- **PvP roster**: the guild's characters tagged PvP, online first, in one list.
- **Guild farm and bank**: officers post what to farm; everyone sees progress and who gave. The guild bank
  stock is read when someone opens it.
- **Feathers and rewards**: feathers for giving to the guild and attending events, plus **+1 feather the first
  time** you do each key thing (accept the rules, fill in your availability...). Spend them in the officers'
  rewards page.
- **Availability**: paint your usual week once; the guild sees the best time slots.
- **My characters**: characters grouped by account, tags (Raider, PvP, Crafter...), gear, profession cooldowns
  (transmutes, Mooncloth, Salt Shaker) and the gold they make per month.
- **Charter**: the guild rules, the raid roster rules and "raiding elsewhere" notices, in one place.
- **Feedback** button: send an idea or a problem to the officers.
- **Notepad**: your private notes, the same on all your characters.

## For raid leaders and officers

- **Leader panel** (raid leader, assistants, officers): out of combat, one click checks buffs, flask and food on
  everyone, even players without the add-on. Members with the add-on also send durability and item level.
- **Pre-pull briefing**: on your ready check, every member with the add-on sees the boss's key lines on screen.
  **Pull in 10** starts the countdown. Nothing goes to chat without a click.
- **Announcements**: the guild's recruitment message and other ready-made messages; any officer sends one to
  Trade, General, LookingForGroup, Say or Guild with one click.
- **Officer tools**: news, charter, feather values, event permissions, attendance, donations ledger, rewards page.
- **JSON export** of everything the guild shares, for a Discord bot or a spreadsheet.

## Commands

`/nest` opens the window · `/nest event` posts an event · `/nest friend` opens the Friend of the guild panel · `/nest check` opens the leader panel ·
`/nest ban First Surname` reports a player · `/nest kos` puts your target on kill on sight · `/nest log` shows
the diagnostic log.

## Safe and within the rules

- Data from other players is checked: a record is trusted only from its author (or an officer). Donations and
  feathers are written by officers only.
- No protected actions, no automatic target marking, nothing sent to chat without a click.
- No ads, no donation requests. Nothing leaves the game: add-ons cannot reach the internet.

## Credits

- Loot tables: [AtlasLoot Classic Forever](https://www.curseforge.com/wow/addons/atlasloot-forever) by Sliccer
  (GPL v2), a fork of [AtlasLootClassic](https://github.com/Hoizame/AtlasLootClassic) by Hoizame.
- Recipe catalogue: [GuildOS](https://github.com/danielcosta42/guildos) (MIT).
- Item sources and hunter pet skills: the WoW: Forever database of
  [AllTheThings](https://github.com/ATTWoWAddon/AllTheThings) (MIT, Copyright (c) 2026 AllTheThings WoW Addon).
- Spells are read from the game itself. Macros and guides are written by the guild.
- Built with [Claude Code](https://claude.com/claude-code) by Anthropic.

**WoW: Forever only** (interface 16001).
Source code, ideas and bug reports: https://github.com/KawaLeDev/Angry-Owl-Nest-addon
