# Angry Owl Nest — the in-game addon

The guild addon of **Angry Owl** (Horde, RP-PvP) on WoW: Forever. Free and open source (GPL v2 or later): other guilds may use and
adapt it. It also prepares its data for the guild's Discord bot (format in `contracts/`).
One addon for guild life, black and gold, that asks nothing of anyone.

**Version 0.9.0: Characters, Economy, Crafting, Banlist, Calendar, Farm, Donations, Feathers,
Availability, Officers.**

## Install (early access)

1. Download the `.zip` of the early-access release:
   https://github.com/KawaLeDev/Angry-Owl-Nest-addon/releases/tag/early-access
2. Close WoW. Delete the old `AngryOwlNest` folder if there is one.
3. Unzip into `World of Warcraft\_forever_\Interface\AddOns\`. You must get
   `AddOns\AngryOwlNest\AngryOwlNest.toc`.
4. Start the game and type `/nest`. If the addon list says "out of date", tick "Load out of date AddOns".

Once the addon is approved on **CurseForge**, search "Angry Owl Nest" there for automatic updates.
When a guild member has a newer version, a big window tells you at login: update in the CurseForge app, then
type /reload.

**Guild Discord**: officers paste the links in Officers › Officer tools (one for members, one for friends of the
guild) and click Save. The links show at the top of the window, on every page: click **Copy link**.
Friends of the guild only see their own link.

**Events on Discord too**: with the guild's bot, a member who signs up on Discord pastes the bot's line in the Discord
channel linked to the guild, and the Calendar shows it. For the other way, officers tick **Send events and sign-ups to
the linked Discord channel** in Officers › Officer tools and click **Save all changes**. Check it with `/nest discord`. Officers can
also use the optional **Windows app**, so nobody has to paste: [docs/APP.md](docs/APP.md).

**Specs**: My characters › Specs: pick 1 or 2 specs per character (first = main), click **Save my character**. The
roster's level 60 summary counts them.

**A problem?** Type `/nest log` and send the text to an officer.

## The menu

The addon is in English only.

| Menu | Pages |
|---|---|
| **My hub** (the window opens on My agenda) | My agenda (your week, your events, your crafting orders) · My characters (with Tags) · My loot & reserves · My feathers · My economy · My guild tax · *Notes & settings:* My notepad · My settings |
| **Guild** | *Home:* News · Calendar · Charter · *People:* Roster · Teams · Friends of the guild · Recruitment · Banlist · *Raid leading:* Leader panel · Master loot · *Craft:* Farm · Recipes · Orders · Market · Donations |
| **Encyclopedia** | Raids · Dungeons · Macros · Spells · Professions · Camping · Disenchanting · Companions · Class quests · Tier 0.5 sets · Quest bags · Reputation · Elemental invasions · Useful items · Changelog |
| **Officers** *(officers only)* | Inbox (applications, ideas, and the officers' conversation with each person) · Trials (new members: opinions and decision) · Class recruitment · Early sign-up · Guild tax · Officer tools · Announcements · Access · Most viewed (guild totals per page, no names) |

Simple rule: **My hub** is about you, **Guild** is what you do with the guild.
The pages of a menu are in a column next to the left menu, linked to it by a thin gold line.
The **Feedback** button at the top sends an idea to the officers.
Your **nickname** (My hub › My characters › My nickname) shows next to your characters in the roster and sign-ups.
Never use the Encyclopedia? **My hub › My settings › Menus I use** hides it. The gear button at the top right also
opens **My settings**.

Drag the window to move it; drag the bottom-right corner to make it bigger (double-click the corner: normal
size). To make it smaller: User › My settings › Window size. The window never gets bigger than your screen. The square
button left of **X** (top right) makes it full screen; click it again to go back. Window lost or too big?
Type `/nest reset`.

## What it does

- **Recipes**: every recipe known in the guild. Pick a profession with its icon button on the left.
  Search, and the filters **Someone online**, **Nobody has it**, **I know it** and **Skill** (click to change
  the range). With no recipe picked, the right side lists the profession's crafters ranked by skill: click
  one to see only their recipes. A recipe shows the skill needed, the reagents with what is in your bags, the
  crafters (online first) and a **Whisper** button that prepares the message without sending it.
- **Tooltips**: on an item the guild can craft, "Angry Owl: Ana, Bob +2".
- **Banlist**: any member reports a player with a reason (Scam, Ninja loot, Toxic behaviour, or Other with
  a required note) and an optional note.
  - Shared with the whole guild and across all your characters.
  - Warning in the player's tooltip, when they join your group, invite you or whisper you.
  - To report: right-click the player › "Report to the banlist" (not offered on enemies), or `/nest ban First Surname`
    (or `/nest ban` with the player targeted).
  - Every report is signed. You can withdraw yours; an officer can clear a name.
  - **Import my ignore list** (Banlist page): one click adds your whole in-game ignore list, signed by you.
- **Charter** (Guild › Charter): the guild rules, the raid roster rules and Raiding elsewhere. You accept the
  guild rules **once**: one click on **I have read and accept the guild rules**. When officers change them
  later, User › My agenda shows a card to read them again (nothing is locked). Officers edit them with **Edit the charter**.
- **First open**: the addon opens by itself when you log in, on the guild rules. Accept them, pick your
  spec, paint your usual week, read the tips (the **?** at the top right opens them again), and you're in.
- **To fill in**: your spec, your usual week, and an answer to every raid of the next 7 days (**Can't** is an answer too).
  Until it is done, the addon's window stays on that page and a small gold card stays on your screen. Never in a fight, in an
  instance or in a raid group. Officers switch it off in Officers › Officer tools, **Members must fill in**.
- **Saving**: a click on a choice (Yes / Maybe / No, a role, a tag, a setting, MS / OS) only picks it.
  Click the gold **Save** button next to it (**Save my answer**, **Save settings**...) to send it: the button
  reads **Saved** for 2 seconds and the line next to it says **Saved**. My notepad saves as you type.
- **Raid roster rules** (Guild › Charter): the raid roster rules; raiders click **I accept these rules**. Officers click
  **Edit the roster rules** to change the text (second box of the editor). Who accepted: Officers › Officer tools
  (officers only).
- **Raiding elsewhere** (Guild › Charter): you're free to raid outside the guild; tell an officer here at least one week
  before. Officers see the list, with **LATE** when it is less than a week.
- **Orders** (Crafting): on a recipe, click **Order**. Guild crafters who know it are told; one clicks
  **I'll make it**, then **Done**. You are told, you click **Received**. The next time a crafter opens the addon after an
  order, a big panel sums up the orders they can make (once per order; off with the order alerts in My settings). Your
  orders and those you can make are also on My hub › My agenda, card **My orders**.
- **Market** (Guild › Market): offer an item you don't need. Click the box, shift-click the item in your bags, set
  **How many** and a short note if you want, click **Save**. Guildmates see it under **Available in the guild** and
  click **Ask**; you are told in chat and see who asked under **My items**. **Whisper** them, give the item by mail or
  trade, then click **Remove**. Offers disappear after 30 days.
- **My guild tax** (My hub › My guild tax): not mandatory. Click **I take part**, pick your percentage, click
  **Save my choice**. The addon follows your income and shows the last 7 days and the **total due**. At the guild bank,
  click **Pay now** (or tick automatic payment). Officers: **Officers › Guild tax** for the recommended percentage, the
  income that counts, the presentation text and who takes part.
- **Early sign-up bonus** (Officers › Early sign-up): off until an officer ticks **Give the bonus** and clicks **Save for the
  guild**. Set the steps with - and + (at first: 7 days before = +5, 3 days before = +1), and which events and rolls count. The
  Calendar then tells each player the day to answer by, and Master loot adds the bonus to the rolls. The same page shows
  who signed up early, withdrew or did not come.
- **Who signed up, who withdrew** (Guild › Calendar, officers only): click an event. Each name has its sign-up day, and those
  who withdrew are at the end of the list with both days. Hover a name for the hours.
- **Spells** (Encyclopedia): pick a class in the left column, see its spells, levels and tooltips. Read from the game: each
  member's addon reads its own spellbook and shares what the guild lacks. Nothing to do.
- **Macros** (Encyclopedia): pick a class in the left column, pick a macro. **Make the macro** puts it in your character's macros
  (Esc › Macros), ready to drag to a bar. **Copy** shows it for Ctrl+C. Spell names follow your game's language.
- **Companions** (Encyclopedia): Beasts and Beast training (hunter pet skills, their ranks and the beasts that teach them); Demons (warlock), how to get each one, their skills and Grimoires.
- **Game mechanics** (Encyclopedia): what each stat gives your class, armor and resistance graphs, hit, tank defense, piercing.
- **Camping** (Encyclopedia): how camping works, the three campfires (3, 5 or 10 objects) and every profession's camp objects,
  tier 1 to 3: the buff, the materials, the blueprint and which boss drops it, with the drop chance.
- **Class quests** (Encyclopedia): Felsteed, Dreadsteed, Warhorse and Charger (Undead paladin lines too), step by step with materials.
- **Tier 0.5 sets** (Encyclopedia): pick a class: the set and its bonuses, materials and gold to prepare, where each Tier 0 piece
  drops, then the whole quest line step by step in four parts, with the relics and bosses of that class.
- **Reputation** (Encyclopedia): the general rule (normal mobs stop giving reputation at a standing that depends on the faction; bosses,
  quests and turn-ins never stop), how to save time with it, then each faction that differs.
- **Quest bags** (Encyclopedia): every quest reward bag of 12 slots or more on Forever (quivers and soul bags too): slots, level, faction, and the quests step by step.
- **Elemental invasions** (Encyclopedia): Winterspring, Silithus, Un'Goro Crater and Azshara: where to look, the boss, his loot and
  materials. Drop chances are Classic data.
- A wrench icon means **work in progress**: Useful items and Vanity pets (Companions) are coming.
- **Raids** and **Dungeons** (Encyclopedia): Forever's raid and dungeon guides, readable in game. Click a raid: its overview and
  bosses; click a boss: strategy, gear and consumables.
  - A member clicks **Propose a change**: an officer checks it, fixes it if needed, and approves it
    (**Proposals** button on the Raids or Dungeons page). Then the whole guild sees it.
  - An officer edits directly, adds a boss or a dungeon.
  - The notes on the new raids (opened on 9 December) are marked **UNVERIFIED** until the guild confirms them.
- **Kill on sight** (Guild > People): the list of enemies, with a reason (Killing low levels, Camping, Sneaky attack,
  or Other + a few words). Enemies on the list get a red owl stamp over their head (open world). When someone spots
  one, only guildmates in the same zone get the warning (sound can be turned off in My settings). To add one:
  right-click them › "Add to kill on sight", pick the reason, click **Add**; or
  `/nest kos` with them targeted (works in a macro).
  - When a member meets them (nameplate, mouse-over, target): a sound, an on-screen message, and the whole
    guild gets "X seen at this place".
  - One alert per name every 2 minutes. Can be turned off in Settings.
  - No automatic skull: WoW Forever forbids addons from marking targets.
- **Farm**: officers post what to farm (item, quantity, where it drops), or a crafted item with all
  its reagents. Everyone sees the item's real tooltip, links it in chat (Shift+click), opens its Wowhead page,
  and sees the progress and who gave. The item's tooltip, anywhere in the game, shows "Farm: 120 / 500".
  - **Guild farm marks**: while an item is still wanted, every member sees it in the world. A mob that drops it
    gets the owl stamp and "Guild target" over its name plate, a "Guild farm target" line in its tooltip, and a
    message the first time you target it. In the default bags and bank, the item gets a gold halo and the stamp,
    and its tooltip says "The guild wants this: 12 / 40". Mob data: AllTheThings (named mobs only; world drops
    "any mob level 40-50" and dungeon trash drops can't be marked). Off in My settings.
- **Donations**: who gave what, recorded **by officers only** (a member cannot inflate their own gifts).
  After a trade where an officer receives something from a member and gives nothing back, a small window asks
  "record as a guild donation?": one click. Service trades (enchanting, lockpicking) are never offered. Mail
  and bank gifts are added by hand. A donation recorded by mistake is undone in Feathers › Donations.
- **Calendar** (Guild): the month, with each event's icon on its day (Onyxia's head for Onyxia...). < and >
  change the month; click a day to see its events below. Filters: All, Mine, Raid, Dungeon, Farm, PvP.
  Times in AM/PM.
  - Post a dungeon, farm, raid… in a few clicks: the type, a day in the month, the time with < and > (or
    **Now**). Every online member with
    the addon is told (message and sound), then reminded 15 min before if they come.
  - Posting an event does not sign you up: open it and answer like everyone else.
  - Click a day in the month: its event opens on the right. Sign up: click **Yes** / **Maybe** / **No**, then
    **Tank** / **Healer** / **DPS**, then **Save my answer**. Any of your characters can come: click
    **Sign up as** to switch to another one (it must have been logged in once with the addon). The organiser announces in guild chat
    and invites with one click per person. `/nest event` opens the form.
  - **Friends** (in the form): players outside the guild may sign up too (see Friend of the guild).
- **Friend of the guild** (for a pug, in another guild or in none):
  1. The player installs the addon.
  2. You right-click their name (in chat, on their portrait, in your group) › **Invite as friend of the guild**
     (or `/nest invite First Surname`). They get a card on screen: one click and they are connected.
     Other way: they type your name in **Friend of the guild › Connection** and click **Connect**.
  3. First, the window shows the guild's **friends of the guild rules**: they click **I have read and accept
     these rules** (again when officers change them). Officers write these rules in Guild › Charter ›
     **Edit the charter** (third box).
  4. They get the same window as members, with two menus: **Friend of the guild** (Events, Availability, Post
     an event, Recruitment, Rules, Connection) and the whole **Encyclopedia**. In Events they see the month,
     who signed up (name, class, role, like the guild sees it), click **Yes** / **Maybe** / **No**, a role,
     then **Save my answer**. In Availability they paint their usual week (**Save**) and see the whole guild's
     week to pick a time for their own events. In Recruitment they see which class specs the guild recruits
     (green tick) and which are locked (padlock), then can apply: **Apply** shows the trial rules first,
     **I accept, send my application** sends it.
     How it works: a friend's addon asks a guild member it knows (online, with the addon) at login, every
     15 minutes, when the window opens and after each Save. If none is online, the answer waits and the
     event card says "not sent yet".
     Not in a guild: `/nest` opens it. In another guild: `/nest friend`.
  5. The guild sees them in the event list with "(friend)". The organiser clicks their name to invite them.
  - **Over 2 days** (in the form, raids): one post makes **Part 1** and **Part 2** on the day you pick. Players answer
    once for both (tick **I come to both parts**) or for one part; their reserves count for both.
  - **Pick who comes** (raids; organiser and officers): more players can sign up than there are seats. Tick who comes,
    then **Save the picks**: everyone sees if they are picked or in reserve.
  - **Teams** (Guild › Teams; officers): click **New team**, name it, choose PvE, PvP or RP, add players, then **Save the
    team**. In the event form, choose the **Team**: its players get the seats first, the others can sign up as reserves.
    Your team's events come first in the list; other teams' events are greyed.
  - **Bench**: next to I'm in, Maybe and Can't. "I can fill in if someone is missing." The raid leader sees it when picking.
  - **Minimum level** (in the form): characters under it can only answer Can't.
  - By default everyone can post; raids are for officers (Officers › Officer tools, type by type). **Weekly**: an
    event comes back every week. **For: Raiders…**: only players with that tag are told.
- **First steps**: +1 feather the first time you do each key thing (accept the rules, fill in your
  availability, open a profession window, post an event...). The list is in Feathers › Rewards.
- **Feedback** (button at the top of the window): send an idea or a problem to the officers.
- **Feathers** (Feathers › My feathers): the guild currency (nothing to do with PvP honor). Earned by
  **giving** to the guild and **attending events** (attendance confirmed by an officer in the Calendar).
  Officers set the value of each thing (Officers › Officer tools); changing the scale recalculates everything.
- **Shop**: officers offer rewards at a price in feathers, with a stock if needed. A member clicks
  "Ask"; the officer hands it over in game, then clicks "Delivered": feathers are taken at that moment.
- **Bank** (Guild › Bank): everything the guild owns, without typing anything. When a member opens the guild
  bank, the addon reads and shares it. Officers can also name **banker characters** (Officers › Officer tools):
  their bags and bank count in the stock.
- **Officers**: the feathers scale (officers edit, everyone reads) and who runs which addon version.
- **Export everything (JSON)** (Settings): all shared data as JSON, in the format the Discord bot will read
  (`contracts/export-1.schema.json`). Also written to the saved variables at logout.
- **Availability**: everyone paints their usual week, hour by hour (Available, If needed, Unavailable),
  once for all their characters, in **server time** (two clocks on the page: Server time and Your time,
  to see the difference). "Whole guild" shows how many players are there each hour.
  **Export (JSON)**: see [docs/AVAILABILITY.md](docs/AVAILABILITY.md).
- **Leader panel** (Raid, `/nest check`; raid leader, assistants and officers only): out of combat, click
  **Run the check**. Buffs, flask and food are read on everyone, even without the addon (missing
  Fortitude, Mark, Intellect, Blessing). Members with the addon also send durability and item level.
  **Ready check** and **Pull in 10** (countdown). Chat only on a click.
- **Small raid panel** (`/nest raid`, or the Leader panel's **Small raid panel** button; leader and assistants):
  Ready check, Pull in 10, Check buffs, Raid briefing, and the check's result in a few lines. It opens by itself when
  a ready check starts and you lead or assist. Drag it anywhere; it stays there.
- **Raid briefing** (Guild > Raid briefing): before a pull, between fights.
  1. Raid leader (or assistant, or officer): pick the boss with < >. The reminders start from the boss's DO THIS lines.
  2. Change the reminders as you like (one per line, 8 at most). **Add a slide** for an extra page (a title and lines, 3 at most).
  3. Click **Publish to the raid**. Everyone in your group with the addon gets the window opened on the same page:
     your reminders, the boss's positions drawing, your slides. In combat it waits until the fight is over.
  The right side shows what the raid sees. Your text is kept per boss for next time; **Back to the guide text** starts over.
- **Show to raid** (Encyclopedia > Raids > a boss; raid leader, assistants and officers): one click opens the boss's positions
  drawing on the screen of everyone in your group who has the addon (0.53.0 or newer). They can move or close it. Not in combat.
- **Tags** (User › My characters › Tags): Raider, PvP, PvE, RP, Crafter, Farmer, Leveling, Casual. The roster shows them
  and filters by tag.
- **My characters / Roster**: characters grouped by account, summary, professions, gear. On top of the Roster, the
  **level 60 summary**: how many 60s, tanks / healers / DPS, and per class its talent trees (hover a class: who).
- **My economy** (My hub › My economy): the gold of all your characters, written down by itself. Nothing to type.
  Pick a period (**Today**, **7 days**, **30 days**, **All**) and a character with the arrows, on every view:
  - **Overview**: gold now, earned, spent, a bar per day, where it comes from, where it goes, per character and per zone.
    Click a source to see its lines, a character to see only that one.
  - **History**: every sale, purchase, repair, trade, mail, quest... with the item, the person and the place. Search by name.
  - **Items**: for each item, what it cost you and what it brought in.
  - **Crafting**: what you crafted, value of the item against its materials (estimates, needs Auctionator or TradeSkillMaster),
    and your profession cooldowns.
  - **Farm runs**: click **Start** before you farm, **Stop** after: coins, loot and gold per hour. Dungeons and raids start by themselves.
  - The lines are kept 90 days, the totals per day about a year. All of it stays on your computer, the guild doesn't see it.
- Recipes are read **without opening the profession window**.
- `/nest` opens the window; also `/nest event`, `/nest check`, `/nest loot`, `/nest ban`, `/nest kos`, `/nest status`,
  `/nest log`, `/nest sync`, `/nest reset` (window back to normal size, in the middle of the screen).

## Safety

Everything that comes from other clients is treated as hostile: limits everywhere, no decompression, strict
schemas, and **a record is believed only if it comes from its author** (or an officer vouches for it).
Details: [docs/ARCHITECTURE.md §5](docs/ARCHITECTURE.md).

Follows Blizzard's addon policy: free, readable code, no donation requests, no protected actions, nothing
sent to chat without a click.

## Develop

```
lua5.1 tests/run.lua     # logic and multi-client tests
lua5.1 tests/ui.lua      # opens every page against simulated frames
lua5.1 tests/layout.lua  # main buttons on screen at the smallest window (also run by tests/ui.lua)
luacheck .               # 0 warnings
```

GitHub CI (`.github/workflows/ci.yml`) runs all three on every push, then refreshes the `dev` pre-release.

- `docs/ARCHITECTURE.md`: the technical reference. `docs/DECISIONS.md`: the choices and their reasons.
- `docs/analysis/`: GuildOS, other open addons, crafting, banlist, bank, orders and points.
- `tools/gen_recipes.py` regenerates the recipe catalogue; `tools/make_emblem.py` the emblem from
  `docs/design/angry-owl-logo.png`.

## Loot reserves (soft reserve, hard reserve)

For the organiser of a raid or dungeon, and for every officer (on any raid or dungeon, even during the raid):
1. **Guild > Calendar > Post an event**. Put the instance in the title ("Hyjal 20", "BRD full run").
2. Under **SOFT RESERVES PER PLAYER**, pick **1**, **2** or **3** (or **Off**: a normal run, no reserves).
3. **Post**. The **My hub > My loot & reserves** page opens on your event (officers: open the event in the
   Calendar, then **Loot & reserves** or **Set up loot reserves**). On the event's card, click **Loot rules**. Check the instance; click **HR** on any
   item to hard reserve it (off roll for everyone). For mats or recipes not in the list: shift-click the item
   into the **Other item** box, then **HR**.
4. Click **Save loot rules**. Nothing is sent before that.
5. Officers: **Save HR as default** keeps that list for the instance; new events for it start with it.

For everyone (members and friends of the guild):
1. **My hub > My loot & reserves > Coming events**: click the date of your raid (friends: open the event, then **Reserve loot**).
   **1 to pick** means you still have one item to choose.
2. Click **MS** (main spec) or **OS** (off spec) on the items you want (click again to take it back), then
   **Save my reserves**.
3. When a reserved item drops, a gold card shows who reserved it. Main spec reservers roll first. If you reserved an item and someone else gets it, you earn **+1 feather**
   (an officer must be in the group: their addon writes it down by itself).

**Pick-up players without the addon** reserve on a website, and you import their list:
1. Open [softres.it](https://softres.it), pick the edition **Forever**, create your raid, give its link to the players. They write
   their full character name.
2. When they are done, open that page, click **Gargul** (or **CSV**) and copy the text it shows.
3. In game: **My hub > My loot & reserves**, click your event, **Loot rules**, **Import a list**, click in the box, Ctrl+V.
4. Check the players (what to check is on top), then **Save the list**. Someone reserved later? Copy and paste again: the new
   list replaces the old one. A reserve made in the addon wins over the website.

Friends of the guild can reserve with the addon. SR+ is not built yet (shown greyed out).

## Master loot (for the loot master)

1. Group leader: right-click your portrait > **Loot method** > **Master Looter**, and pick the officer.
2. Open a boss corpse. The **Loot window** opens by itself, with every item and who reserved it.
3. Click **Roll** next to an item. Everyone who may roll gets a card with a button; the others can type `/roll` as usual.
4. The rolls come in, best first. The roll ends by itself when everyone answered or the time is up.
5. Click **Give to** *winner*. Keep the corpse open while you give.

- One reserver only: **Give to** *name* is ready at once, no roll needed.
- Nobody reserved it: **Roll** = one roll for everyone. **Main / off spec** = two choices, main spec always wins.
- The reservers don't want it: **Open roll** = one roll for everyone. A reserver who is not in the group doesn't count.
- A button is grey? The line above the buttons says why. After the raid, `/nest loot log` shows what happened: copy it and send it.
- You used **Request Roll** in the game's own window: the winner shows in our window, click **Give to** *winner*.
- Another player (disenchanter, hard reserve...): **Someone else**, click the name, then **Give to**.
- Alt + left-click an item (loot window, bags) puts it in the Loot window. Right-click a line takes it off.
- To try it alone: `/nest loot test`. To open it: `/nest loot`. Timer (10 to 60 seconds): My hub > My settings > Loot.

**Loot now, roll later:**
1. On the corpse, click **Take all** at the top of the Loot window. Move on with the raid.
2. When you have time, Alt + **right-click** an item in your bags > **Ask to roll** (or click Roll in the Loot window: `/nest loot`).
   Click Roll on several items: they roll one after another. Not during a boss fight.
3. Click **Tell** *winner* **to come**, open the trade, click **Put it in the trade**, accept. It is noted by itself.

- Never a plain right-click in your bags: the game puts the item on you, and it can't be traded any more.
- The time left to trade shows next to each item. It comes from the game. After a `/reload` the items are still there.

Everything given goes in the **loot history** (Guild > Master loot), for the whole guild, kept 8 weeks.
Officers: **Keep: change** (2 to 26 weeks), **Clear history** (click twice).

## License

GNU GPL v2 or later (`LICENSE`); versions up to 0.12.0 were MIT. Loot tables come from
[AtlasLoot Classic Forever](https://www.curseforge.com/wow/addons/atlasloot-forever) by Sliccer (GPL v2), a fork of
[AtlasLootClassic](https://github.com/Hoizame/AtlasLootClassic) by Hoizame; `tools/gen_loot.lua` rebuilds
`Data/Loot.lua` from its `AtlasLootClassic_DungeonsAndRaids/data.lua`. The numbers
of the boss faces (`Data/BossPics.lua`, rebuilt by `tools/gen_bosspics.py`) were read from AtlasLoot Classic Forever, BigWigs and
[Dungeon Journal](https://www.curseforge.com/wow/addons/dungeonjournal) by Exehn; the game draws the faces. The recipe catalogue comes from [GuildOS](https://github.com/danielcosta42/guildos) (MIT).
Where items come from (dungeon, boss, zone, mob, vendor, quest) comes from the WoW Forever database of
[AllTheThings](https://github.com/ATTWoWAddon/AllTheThings) (MIT, Copyright (c) 2026 AllTheThings WoW Addon),
and so does which mob drops what (`Data/Drops.lua`, rebuilt by `tools/gen_drops.py`).
Part of the raid boss cards (`Data/Guides.lua`) is adapted (reworded, shortened, compared with other sources) from
[Classic WoW Forever](https://classicwowforever.com/boss-guides/), licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
The guild tax's gold tracking is adapted from [Guild Coffers](https://github.com/FoobyGitHub/guild-coffers) (MIT, Copyright (c) 2026 FoobyGitHub).
The idea of My economy comes from the addon ForeverGold by WolfyAddons (none of its code is used).

Built with [Claude Code](https://claude.com/claude-code) by Anthropic.
