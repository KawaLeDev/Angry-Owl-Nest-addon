# Decisions

Each decision: the choice, why, and what it costs. Newest at the bottom.

## D1 — Rewrite rather than fork GuildOS
GuildOS (200,000 lines, 106 modules) has the right ideas, but its own notes list structural flaws it can no
longer fix (direct database access everywhere, message types scattered, no event bus). We take its knowledge
(docs/analysis/01-guildos.md) and its recipe catalogue (MIT), not its code. **Cost:** everything must be
rewritten and re-tested.

## D2 — No external library
No LibSerialize, LibDeflate, ChatThrottleLib or Ace3. A home-made text codec (`Net/Codec.lua`) bounded for
hostile input, without compression (so no decompression bomb), and an internal rate limiter set to the
server's rule (10 messages, then 1 per second per prefix). **Cost:** slightly longer messages; recipe lists
are packed by hand (base-36 gaps).

## D3 — A record is believed only from its author
The game says who sent a message, not who wrote its content (lesson from Leather Gear Solid). Every record
carries its author; it is "confirmed" if the sender is the author, or an officer who vouches for it. A
confirmed copy is never replaced by an unconfirmed one. **Cost:** a character never met online is only known
through an unconfirmed copy, until an officer relays it.

## D4 — Alts linked by mutual proof
Two characters form one player only if each lists the other in its own confirmed record, with the same
account id. **Cost:** an alt shows as linked only after logging in once with the add-on.

## D5 — Officers read from the game's permissions
Officers are the run of ranks from the top that can read officer chat (rank flag 3). Never believed from a
message. If the game does not answer: ranks 0 and 1.

## D6 — Whispers: exact name, server included
On Forever, the same first name and surname on another server is someone else. A whisper is read only if
its sender matches the roster's full name, server part included, and we answer to that name.

## D7 — Recipes through `IsPlayerSpell` on a catalogue
Method found by GuildOS (their ADR-0022): no need to open the profession window. The catalogue must be
regenerated when Blizzard adds recipes (`tools/gen_recipes.py`).

## D8 — Passive income: the method published by Kami-Labs
Gain per cooldown = product × price × 0.95 − reagents; per month = gain × 720 h ÷ cooldown length.
Transmutes share one cooldown: only the best one counts. Prices: Auctionator, then TSM, then the last price
seen, or a typed price that takes precedence.

## D9 — No "Support" button
Blizzard's policy forbids asking for donations in an add-on.

## D10 — One repository for the bot and the add-on
(Replaced on 2026-12-10: the add-on has its own public repository, see D24.) The add-on lived in `addon/`
of the bot's repository. They share the logo, the docs and, later, the exchange format (companion). The
add-on has its own MIT license; the bot keeps its own.

## D11 — Colours of the official logo
Colours come from `docs/design/angry-owl-logo.png` (`docs/UI.md`): Owl Gold `#CD9F43` as main colour. The
window and minimap emblem is the owl alone (cropped from the logo); the full seal is kept for large sizes.

## D12 — Two-level menu, declared pages
Fixed sections, pages added per file (`Window.AddPage`). Upcoming pages are shown as "soon". The
`PlayerView` component serves three pages (My characters, Passive gold, Roster) instead of being copied.

## D13 — Crafting without extra traffic
The "who can craft what" index is computed locally from the `prof` records already synced and the catalogue
(which holds the reagents). Unlike GuildForge, nothing extra travels for reagents. "Nobody has it" comes
from the catalogue, without visiting trainers.

## D14 — Salt Shaker = item cooldown
Read with `C_Container.GetItemCooldown`, then `C_Item.GetItemCooldown`, then `GetItemCooldown`, like
Ultimate Profession Master: an API that answers nothing does not mean "ready".

## D15 — Banlist: shared in the guild, signed, moderated
Any member can report (on purpose: fast). In return: each report is signed by its author, who can only speak
in their own name (same rule as other records), can withdraw it, and an officer can clear a name for the
whole guild. No sharing between guilds yet: outside the guild there is no roster and no officers to know
whom to trust, so anyone could flood or skew the list. To decide: guild alliances approved by officers (in
game or through the Discord bot). The "Alliances" page shows "soon" meanwhile. Chosen lead: an export text
with a preview before import (Global Ignore List model, `docs/analysis/04-banlist-bank-points.md`).

## D16 — Availability: collect in game, compute outside
One grid per player (local hours + UTC offset), shared like the other records. The game is for entering and
viewing; the "ideal" schedule is computed outside the game (JSON export, saved variables), with Claude or
the bot. Granularity: one hour (enough to set a raid, 168 cells).

## D17 — Rounded corners, black glass, big seal
Kawa's request (2026-12-10): black and gold everywhere, rounder corners, a little transparency, the full
logo in large. Rounded corners are small white images (`Media/Round*.tga`, `Ring*.tga`, made by
`tools/make_shapes.py`) stretched with texture slicing (`SetTextureSliceMargins`): corners keep their size.
If the client cannot do it, or the look displeases, Settings › "Rounded corners" goes back to square
corners. The window background has an adjustable opacity (100 / 90 / 80 / 70 %). The full seal (168 px) is
at the top of the sidebar; the minimap keeps the owl alone, larger.

## D18 — Donations: officers keep the ledger
The future rewards system will rely on this ledger, so nobody must be able to inflate their own gifts: only
officers write (like a treasurer). A trade to an officer is recorded with little effort; a purchase (the
officer gives gold or an item) is not a donation. Collect now, decide the scale later: the ledger keeps
everything, with date and source. Known limit: if an officer loses their rank, their entries no longer
count (only current ranks are known); to revisit with the rewards system.

## D19 — A versioned export contract, ready for the bot and the website
Architecture review of 2026-12-10 before going public. The two existing exports (availability, donations)
each had their own format and JSON code: replaced by one encoder (`Core/Json.lua`) and a shared envelope
(`Modules/Export.lua`), described by a JSON Schema (`contracts/`) the bot can validate (zod). The full export
is also written to the saved variables at logout: the base of an automatic companion. Names are lower-cased
like JavaScript does (accents included) so the slug matches the bot's; fixed before release, no migration.

## D20 — Tolerance between versions
An unknown enum value made older versions reject the whole record (e.g. a new banlist reason). Replaced by
`S.Tag()` and accepted limits wider than the written ones. See ARCHITECTURE §13.

## D21 — Officers' panel first, computed points
Rewards, farm and planning depend on "what the officers decided": one `rules` record, readable by everyone
(transparency). Points are not stored but recomputed from the donations ledger: the scale can change
without corrupting history. The known trap of donation systems (giving worthless items) is avoided: an item
is only worth what officers decide (0 by default).

## D22 — Calendar: fast and for everyone
The goal is to trigger guild outings: two clicks to post, an alert to all online members, one click to come,
one-click invite. Everyone posts dungeons and farms; raids are for officers by default, adjustable type by
type (`rules.perm`). Attendance may later earn points (same ledger, same scale).

## D23 — Whisper targets with hyphens
Found while re-reading GuildOS for the calendar: a Forever name with a space is not a valid target. Fixed
everywhere (`Guild.WhisperName`) and the simulator made as strict as the game. To confirm in game, but
GuildOS, built for Forever, does exactly this.

## D24 — A separate public repository
On 2026-12-10 the add-on moved to its own public repository (KawaLeDev/Angry-Owl-Nest-addon), with a fresh
history; the Discord bot stays private. The contract `contracts/export-1.schema.json` is the only thing the
bot reads from the add-on. Check before publishing: no password, token, key, email or IP address in the
files.

## D25 — Attendance confirmed by officers; "Points" becomes "Contribution"
Attendance earns guild points, so only officers confirm it (an organiser cannot hand points to friends).
Points left Economy for the Contribution page: Kawa took them for PvP points; they are guild points
(donations + attendance).

## D26 — Pre-raid check: everyone answers for themselves, out of combat
The modern client hides combat data, and no add-on can read another player's durability. So the check works
like a roll call between add-ons: the leader asks (guild channel, with the group list), each add-on answers
with its own state (whisper), at most once every 20 s per asker. What a player says about themselves is their
word: enough to see who forgot to repair. A new "Raid" section hosts this kind of tool.

## D27 — Shop: asking costs nothing, only the officer charges
Points move only when an officer records the hand-over (`spend` ledger, officers only), after doing it in
game: no points lost for a reward never received, no purchase without an officer. Points earned (the
ranking, the contribution) are kept apart from the balance (what is left).

## D28 — Bank: two sources, no typing
Forever does not clearly document its guild bank, and many guilds use banker characters. So the add-on reads
both: the guild bank when a member opens it (newest view per tab) and the bags/bank of characters named by
officers. Nobody types quantities: the stock is what the game shows, dated and signed by whoever saw it.

## D29 — Members do nothing; the window opens on Guild
Kawa's rule: a member has nothing to type or sync; everything is shared on its own. The window opens on the
Guild section (first in the menu); menu sections are framed buttons with rounded corners, centred text,
white at rest and gold when selected.

## D30 — Tags per character
Kawa: "this character is my PvP one, that one my crafter". Each character has its tags; an alt can be tagged
from the main (the record's `ct` field lists the tags of all the account's characters, counted only for
linked characters of the same player). A player's tags = those of all their characters (roster filter,
event audience). Old account tags (0.8) are copied once onto each character.

## D31 — Import your ignore list: one click, not automatic
Each member can add their in-game ignore list (50 names at most) to the banlist, signed by them, reason
"Other". It is a button, not an automatic import: people sometimes ignore someone for a personal reason (a
chatty friend), and a report must stay a choice. The report limit per account goes from 40 to 60 (older
versions accept 64).

## D32 — Resizable window without another add-on
A corner to drag (bottom right) makes the window bigger; it never goes below the original size the pages
are drawn for. For smaller: Settings › Window size (scale 80–130 %). No conflict with add-ons that move
windows (BlizzMove, MoveAny…): they target Blizzard's windows; if someone applies them to ours anyway, the
last setting wins, nothing breaks.

## D33 — Kill on sight
The banlist's twin for enemies: same sharing (one list per account, record `kos`, cleared by an officer
with `kosmod`). When a member sees a listed name (nameplate, mouse-over, target): sound, on-screen message
(no skull any more: see D42), and an add-on message `kosseen` to the guild with the zone. One alert per name
every 2 minutes. A `kosseen` about a name not on the list is ignored. Nothing is ever sent to chat or to the
enemy. Player names stay readable in the open world under Midnight; a secret name is simply skipped.

## D34 — Raid and dungeon guides: shipped + written by the guild
An in-game encyclopedia (Raid › Guides). The base text ships with the add-on (`Data/Guides.lua`): only
checked facts (size, level, entrances, boss list) and Onyxia's strategy. Forever's raids opened on
9 December 2026: their strategies are not invented, the guild writes them. Officers: record `guide` (the
newest officer version wins; a page can be added or removed). Members: `guidesub`, a proposal only officers
see; approving = the officer saves it (fixed if needed); refusing = `guidemod`. Export section `guides`.

## D35 — Crafting orders
One click on a recipe creates an order (quantity 1). Record `order` per character (10 open orders at most,
14 days), crafters' answers in `orderack` (taken / done, newest wins). Only crafters who know the recipe see
it and are told; the member is told when it is taken and done. Nothing is sent to chat: whispering stays a
button.

## D36 — Guild charter
Guild rules (everyone) and raid roster rules (raiders), written by officers (record `charter`, the newest
from an officer wins; starting text drafted from Kawa). Each player accepts with one click (`sign`, for their
whole account); the window opens on the charter until the guild rules are accepted, and again when they
change. Sync is never blocked. Kawa's rule: you may use your lockout outside the guild if you tell the
officers at least a week ahead (`away`); if it happens often, you are no longer counted as a guild raider. The add-on flags late notices
to officers.

## D37 — English-only add-on; charter on three pages
Kawa wants a 100 % English interface: the French translation is removed (no more `frFR.lua`, no language
choice; the built-in guide and charter text is in English). The charter is split: Guild › Charter shows only
the guild rules (the only page forced at opening); Raid › Roster rules (roster rules, and for officers who
accepted what); Raid › Raiding elsewhere (the notices). A "dev" build is republished automatically on GitHub
after each tested change (CurseForge: only on Kawa's go).

## D38 — A trade is never counted on its own; the shop gets its section
An enchanting trade was counted as donations. Now, after a trade where the officer receives without giving,
the add-on asks "record as a guild donation?" (one click); trades with the "will not be traded" slot
(services) are not offered. The shop leaves Guild and becomes its own section (Shop). The calendar filters
share the space left of the "Post an event" button (they overlapped).

## D39 — No more Economy section
Passive gold is personal: it goes to the User section. The bank belongs to the guild: Guild › Bank. Prices
go to Crafting. Tabs tighten on their own when there are too many for the width.

## D40 — Menu in six sections, one calendar, AM/PM times
Guild (Calendar, Roster, Bank, Charter, Officers) · User (Availability, My characters, Passive gold, Profile,
My schedule) · Crafting · Raid (Guides, Raid events, Leader panel, Roster rules, Raiding elsewhere) · PvP
(Kill on sight, PvP events, Sightings) · Shop (Shop, Contribution, Farm, Donations); Banlist and Settings at
the bottom. One calendar (Guild › Calendar): My schedule, Raid events and PvP events are only filters of it,
so information is not scattered. Times in 12 h (AM/PM) and dates in English ("Dec 10"); input accepts
"9pm", "9:30 PM" or "21:00".

## D41 — Version numbers
Every change is recorded (GitHub history) and every test build has its number: "version-devN" (N = number of
changes), e.g. 0.9.0-dev214. A test build sorts after the previous one and before the stable version of the
same number (0.9.0). A stable version (published on CurseForge on Kawa's go) has a plain number (0.9.0,
1.0.0); right after, the base number moves to the next one (0.9.1) so later test builds are "newer". The
in-game notice "a newer version is in the guild" therefore also works for people who install by hand.

## D42 — No automatic marking (kill on sight)
Removed on 2026-12-10, before early access: the add-on no longer puts a skull on a listed enemy.
`SetRaidTarget` is a protected function since patch 12.0 (warcraft.wiki.gg, API:SetRaidTarget), and Blizzard
announced that WoW Forever restricts add-ons that mark automatically. Keeping the call would have shown
"action blocked" at every encounter and put the CurseForge review at risk. What stays: sound, on-screen
message, message to the guild. Approved by Kawa.

## D43 — Everything in English; early-access release
Kawa (2026-12-10): every file, description and metadata is in English, docs included (French player docs
translated, files renamed: `AVAILABILITY.md`, `IDEAS.md`, analysis files). Early access: while CurseForge
reviews the project, a frozen build is published as a normal GitHub release with the tag `early-access`
(`.github/workflows/early-access.yml` fills it in: tests, zip, install steps). Kawa creates the release in
the GitHub page; nothing goes to CurseForge.

## D44 — Welcome page after the rules
Kawa (2026-12-10): right after "I have read and accept the guild rules", the window shows Guild > Welcome
once: four short tips in the charter's black and gold (`/nest` and the minimap owl; nothing to fill in, log
in each character, a profession window refreshes recipes; open the guild bank now and then; right-click a
player, `/nest log` for problems). Members who accepted before this page existed see it at their next
`/nest`. The setting `welcomeSeen` remembers it; the page stays in Guild > Welcome. Tips live in
`UI/Pages/Welcome.lua` (`Welcome.TIPS`) and must stay true to the code.

## D45 — Sign up any of my characters; picked buttons stay gold; centred sidebar
Kawa (2026-12-11): a member must be able to sign up an alt without logging it (logged on a level 25
warrior, wanted to bring the warlock). The Calendar shows **Sign up as: <name>**; one click goes to the
next character of the account in this guild (logged in once with the add-on). The answer carries the
optional `c` field; it counts only for the sender's own linked characters (Players.lua proof), otherwise
the sender comes. One answer per player and event: the newest record wins, so an old answer sent from
another character of the same account no longer shows twice. Older builds ignore `c` and show the
character who sent the answer: no forced update.
Also: a ghost button marked as chosen (gold outline) keeps it when the mouse leaves, with a bronze fill and
bright gold text, and the Calendar marks the answer at once (before, the hover reset it until the next
redraw). The sidebar's main sections are centred in the space between the seal and Banlist/Settings,
48 px apart.

## D46 — Gear rows fit the window; enchant names; bigger charter text
Kawa (2026-12-11): in a player's Gear tab the enchant column sat at a fixed spot and spilled out of the
window. Rows are now laid out from the right edge (enchant, item level), the name takes the rest. The
enchant column shows the enchant's name, read from the item's own tooltip (`C_TooltipInfo`, line
"Enchanted: ..."), else "enchanted". Hovering an item shows the game's full tooltip, enchant included (the
shared record keeps the enchant id). Charter and Roster rules: text style `reading` (16 px, 6 px between
lines).

## D47 — First-step points, feedback to officers, big window, softer roster rule
Kawa (2026-12-11), to get members exploring the add-on:
- **First steps** (`Modules/Firsts.lua`): one guild point the first time a player accepts the rules, fills in
  their availability, shares recipes (opens a profession window), tags themselves, posts an event, signs up
  to someone's event, opens the guild bank, sends an idea. A black and gold pop-up with a sound says
  "+1 guild point - GG!"; what was already done before the update is summed up in one pop-up. Record
  `first` (new kind: older builds ignore it and do not count these points). Points.lua counts known steps
  only, once per player. Values to balance later; a forged step is worth one point at most.
- **Shop**: an "Under construction" box: points earned now are kept for later; the first steps, done or not.
- **Feedback** (header button, Settings > Feedback): a member writes an idea; record `idea` (new kind);
  officers read every idea of the last 3 months. No internet in game: it travels in the guild add-on channel.
- **Window**: opens at about 80 % of the screen when no size was saved; double-click the corner to get it back.
- **Roster rules** default (rewritten 2026-12-11, Kawa): warm tone. Building a roster takes time and energy and
  organizers give their free time, so respect it; you're free to raid outside the guild but tell an officer at
  least one week before; if it happens often, you won't be counted as one of the guild's raiders. A text an
  officer saved in game wins over it.

## D48 — Usage data to balance points later
Kawa (2026-12-11): keep data on how members use the add-on and earn points, to balance the shop later.
Two export sections (in "Export everything" and in the file written at logout): `first_steps` (when each
player earned each first-step point) and `usage` (how many times each player opened the window and each
page; counts only, record `use`, shared at most every 30 minutes). Attendance and donation points were
already exported. No analysis screen in game: the export is analysed outside.

## D49 — Smaller minimap button
Kawa (2026-12-11, a member found it big): the minimap button is the standard 31 px one, with the game's
round gold border (`MiniMap-TrackingBorder`, the ring with the hole) and the owl inside, instead of the
36 px owl alone.

## D50 — Where items come from, without drop rates
Kawa (2026-12-11): show where every item comes from (dungeon + boss or trash mob, zone + mob, vendor,
quest), no drop rates for now. Data: AllTheThings' WoW Forever database (MIT, credited in the data file and
README), turned into `Data/Sources.lua` by `tools/gen_sources.py` (~12,000 items, ~700 KB, ~14 ms and ~2 MB
to load). Shown as "Source :" in item tooltips (with the tooltip setting), in Farm > "WHERE TO GET IT" under
the officer's note, and as "Recipe:" on Crafting recipes. Not copied: AtlasLoot Forever forks (All Rights
Reserved or GPL v2). Drop rates: later, maybe from Metaforge (docs/analysis/05-recipe-drop-data.md).

## D51 — Points are never lost
Kawa (2026-12-11). Points are not stored: every client computes them from records (officers' donation,
attendance and spending ledgers, the rules, first steps), and every client keeps a copy of the guild's
records in its SavedVariables. Three holes are closed:
- **Lost SavedVariables / new PC**: a copy of one of my records that comes back from a guildmate is taken
  back into my own data when newer (`Replica.OnRestore`: donations, attendance, spending, shop offers, farm
  goals, first steps, rules accepted, availability), so my next write continues it instead of overwriting
  it. An officer whose ledger is empty cannot record during the first 90 s after login (time for the guild
  to send it back).
- **An officer steps down or leaves**: their ledgers counted only while they were an officer. Officers'
  clients now remember who wrote ledgers as an officer and add them to the rules' `keep` list (optional
  field); their records keep counting for everyone (`Rules.Trusted`). They cannot write new ones.
- **A member leaves and comes back**: nothing to do: records are kept, points come back with them.
Off-game backup: the export carries the ledgers (`donations`, `attendance`), the totals (`points`, now with
`from_first_steps`) and `first_steps`. Limits: if every client holding a record is gone at once, it is gone;
the export (and later the bot) is the copy outside the game. Older builds ignore `keep`.

## D52 — Boss health, noted by whoever targets the boss
Kawa (2026-12-11): when a member targets a boss (level "??" or world boss) OUT OF COMBAT, the add-on reads
its maximum health and shares it (record `bosshp`, newest reading wins per boss name). Raid > Guides shows
it under HEALTH on the boss page; export section `boss_health`. The modern client may hide enemy health
from add-ons ("secret values": the 12.0 API marks UnitHealthMax secret for units that are not
player-controlled when restrictions are active); then nothing is recorded, and `/nest boss` tells the
player what happened (recorded / in combat / hidden). Not verified on Forever 1.60.1 yet: Kawa tests
in game. Reading the target is allowed (no automation, nothing sent to chat).

## D53 — Boss data bank (dungeons and raids)
Kawa (2026-12-11) widened D52: in any dungeon or raid, a boss targeted or moused over out of combat is noted
with what the game shows add-ons: max health, max mana, creature type and family, level, classification,
the instance, and the spells it is seen casting (UNIT_SPELLCAST_* events, kept only when the spell id is
readable). A boss = level "??", world boss, the game's boss flag (UnitIsBossMob), or a boss named in the
guides; trash is skipped to keep records small (40 bosses per record, 8 spells each; the guild merges every
member's record, spells united). Raid > Guides shows it under WHAT THE GAME SHOWS; export section
`boss_health` (new optional fields). Not available to add-ons: armor and resistances (player and pets only)
and the combat log (closed since the Midnight client). Not verified on Forever yet: Kawa tests with
`/nest boss`.

## D54 — Encyclopedia: spells, macros, hunter pets, guides
Kawa (2026-12-11): a new left-menu entry **Encyclopedia** with Spells, Macros, Hunter pets, and the Guides
(moved out of Raid). Inspired by kami-labs.fr, but nothing is copied from it: the site says "All rights
reserved" and gives no reuse licence (checked 2026-12-11). Petopia could not be read from here and states no
open licence either. Sources we may use:
- **Spells**: the game itself. Each client reads its own spellbook (C_SpellBook; learned and future spells,
  the "General" line skipped), keeps it account-wide per class, and shares it (record `book`, one per
  character: class + `id*100+level`) only when it knows a spell the guild's records lack for that class.
  Names, icons, ranks and tooltips come from the player's game. A class fills in once one guildmate of it
  logs in (2-3 min after login). Whether Forever lists not-yet-learned spells is unverified: if not, the
  list grows as members level.
- **Macros**: our own library (Data/Macros.lua), 6-8 per class + 3 for every class, written to Forever's
  macro rules (one global-cooldown spell per press, no rank, 255 characters). `{Spell}` is swapped for the
  game's name of its rank-1 id, so macros work on any client language; a spell the game does not know marks
  the macro "not in this game". **Make the macro** = CreateMacro/EditMacro for the character, out of combat
  (the player's click; not a protected action). `/nest macros` checks every id against the game.
- **Hunter pets**: AllTheThings' WoW Forever database (MIT), `character/hunter/beast training.lua`:
  skills, ranks, hunter level, up to 8 teaching beasts per rank; ranks added after 1.x skipped.
  Refresh: `tools/gen_petskills.py`.
The record kind `book` is the 32nd: the hello limit (32 kinds) is now reached (docs/ARCHITECTURE.md §13).
Kawa may ask Kami-labs for permission to reuse their macro list (draft in the project files); until a
written yes, nothing of theirs goes in.

## D55 — Leader panel and pre-pull briefing
Kawa (2026-12-11): a panel for the raid leader (research: docs/analysis/06-raid-leader-panel.md).
- Raid › **Leader panel** (was Pre-raid check, same `/nest check`): shown to the group leader, assistants
  and officers; others see a one-line note (their add-on still answers by itself).
- Buffs are read directly on every group member with C_UnitAuras, add-on or not, out of combat only
  (secret in combat, boss encounters, PvP). Class buffs are checked only when their class is in the group;
  Intellect not for warriors and rogues. Flask = classic ids or any buff named "Flask of ...". Refreshed
  every 5 s while the page is open. Spell ids are the classic ones: UNVERIFIED on Forever.
- **Briefing**: the boss = the leader's target if it is an Encyclopedia boss, else the one picked with < >.
  Lines = first 4 lines (120 letters) of the boss's Encyclopedia text; officers edit them there. No record
  kind of its own (hello limit, 32 kinds, reached by D54). On READY_CHECK started by me, my add-on sends
  the lines (message `brf`, GUILD with the group's keys); a member shows them only if the sender leads or
  assists their group. Card on screen 15 s, click to close.
- **Pull in 10** = C_PartyInfo.DoCountdown, on click. Posting to group chat only on click.
- No in-fight boss warnings: BigWigs supports Forever.

## D56 — Guild news
Kawa (2026-12-11): officers post a guild news; every member sees it once.
- Guild › **News**: the current post to read again; officers write it there (title optional, up to 1,500
  letters, line breaks kept). A new post replaces the old one. Record kind `news` (officer record, newest wins;
  lines sent as a list because the wire refuses line breaks inside a text).
- At login (20 s, once the guild's records have arrived), or when a post arrives while playing: a small card on
  screen, "Guild news", click = open the Nest. Never in chat.
- When the Nest opens on an unread post, the news covers the whole panel until **Close** is clicked (Escape
  closes the window and the news shows again next time). Under the post: today's guild events for me
  (Calendar, not cancelled). Read state is account-wide: an alt does not see the same post again.
- Hello limit lifted: kinds after the 32nd travel in `hello.k2` (ARCHITECTURE §13). `news` is the 33rd kind.
  Members on older versions don't get the news (they ignore it, nothing breaks).
- Charter fix (same day, Kawa's go): an officer's charter lost its line breaks on the wire. Line breaks now
  travel as the paragraph sign (¶) and come back as line breaks; older versions show ¶ instead. Officers
  re-save the charter once to get their layout back.

## D57 — Raids and Dungeons pages; Guild opens on News
Kawa (2026-12-11):
- Encyclopedia › Guides is split into **Raids** and **Dungeons** (same code, UI/Pages/Guides.lua makes both
  pages; each lists only its kind). Officers' proposals list stays shared (the **Proposals** button on both).
- Guild tabs in this order: Welcome, News, Calendar, Roster, Bank, Charter, Officers. The Guild section opens
  on **News** when no page was opened there yet this session (Window.lua `LANDING`); the charter and welcome
  still come first until accepted / seen (D29 rules unchanged).

## D58 — First-open steps and Friend of the guild
Kawa (2026-12-11): new members fill their availability before using the add-on; players outside the guild
can sign up for events (Onyxia pugs) without Discord.
- **First open**: 1. accept the guild rules, 2. fill User › Availability (save with at least one hour),
  3. the Welcome tips once. Until 1 and 2 are done, any page opens on the missing step (`Window.Gate`).
  Members who already accepted the rules but never saved a week get the Availability step once.
- **Friend of the guild**: a player not in any guild who opens the add-on gets only this panel
  (UI/GuestView.lua). Players in another guild open it with `/nest friend`. The guest types the name of the
  member who invited them once; after that the add-on asks by itself (login, every 15 min, on opening).
- Easiest connection (Kawa, same day: many pugs are in other guilds): a member right-clicks the player ›
  **Invite as friend of the guild** (or `/nest invite Name`). Message `ginv` (open kind, whisper); the
  player's add-on shows a card, one click adds the inviter as contact and opens the panel. One card per
  sender per 10 min. Players in another guild work the same way (their own guild's panel is untouched).
  Not chosen: a shared custom channel (add-on messages on custom channels are disabled on Classic clients,
  unverified on Forever) and auto-connect when grouped (pugs sign up before the group exists).
- Events are open to friends only when the poster ticks **Friends** in the Calendar form (event field `g`).
- Transport: add-on **whispers** only (the guild channel never reaches outsiders; whisper works between any
  two online players on Forever, which has no realms). Two new message kinds, `gq` (guest asks, with all
  their answers) and `gev` (member answers: guild name, open events, up to 6 members to ask next time).
  They are the only kinds heard from non-members (`open = true` in Protocol): whisper only, nothing
  believed beyond the guest's own answers, only for events open to friends, 8 answers per guest, answers
  rate-limited (one per guest per 10 s, 30 a minute).
- The member who answered keeps the guest's answers in record kind `gst` (one per member, 60 guests max) and
  shares it with the guild like any record. Calendar shows guests as "(friend)"; the organiser invites them
  by clicking their name. Export: `guest: true` on the person, `open_to_guests` on the event.
- The game's "No player named X is currently playing" line is hidden only for our own silent question to an
  offline contact (chat filter, 10 s window).
- Older versions: they drop the `g` field (event not shown as open) and ignore `gst` (friends not listed).
- UNVERIFIED in game: add-on whisper to a player outside the guild on Forever 1.60.1 (documented for the
  Midnight client: same or connected realm; Forever Whisper add-on relies on it).

## D59 — Gold glass panels, character cards, centred pages
Kawa (2026-12-11, no screenshots, lean pass):
- Colours (Brand.lua): side panels (W.Panel) are now gold glass (`panel` = Antique Gold at 7 %) with a fine gold
  outline (`lineGold`); the default line colour is a dim gold (#4a3b1f); `surfaceRaised` is a warm black
  instead of a cold grey-blue.
- User › My characters (and the roster sheet): characters are cards with a portrait, name in class colour,
  level, class and tags, wrapped on rows. Portrait = the live one for the character being played, the class
  crest for the others (the game draws portraits only for units it can see).
- Window resize: pages fill the window up to 1280 px wide (Window.PAGE_MAX), then stay centred. The window
  can't be smaller than its designed size, so the top-left is always visible.
- Every page keeps a margin from the header (14 px) and the sides (10 px): Window.PAGE_INSET.

## D60 — Notepad; icons in the left menu
Kawa (2026-12-11):
- User › **Notepad**: a private notepad, one text per account (all my characters), saved as you type in the
  account's saved data (`account.notepad`, 20,000 letters max). Never shared, never exported.
- Left menu: each section button has a small game icon (Interface\Icons, classic names that the modern
  client still ships). Menu stays fully visible (Kawa likes it). UNVERIFIED in game: icons and spacing.

## D61 — Announcements (recruitment and pug messages)
Kawa (2026-12-11): officers keep the guild's ready-made chat messages in the add-on (recruitment, looking for
players for an event...) and any officer sends one with one click.
- Guild › **Announcements** (last tab): up to 8 messages (name 30, text 255 letters, one chat line). Officer
  record `annc`, newest officer list wins. Members can read them, only officers edit and send.
- **Send to**: Trade, General, LookingForGroup (the joined channel whose name starts with that word, from
  GetChannelList), Say, Guild. C_ChatInfo.SendChatMessage (SendChatMessage deprecated in 11.2.0). Sent only on
  the click: CHANNEL and SAY need a hardware event (warcraft.wiki.gg API:SendChatMessage), Blizzard policy.
- Not built: filling a message from a calendar event (Kawa can paste the event's text). UNVERIFIED on Forever:
  the channel names (Trade - City, LookingForGroup) and sending from an add-on in cities.

## D62 — User pages renamed; Crafters merged into Guild recipes
Kawa (2026-12-12):
- User: **My availability** (was Availability), **My economy** (was Passive gold). The Profile page is gone:
  its tags are the **Tags** sheet of **My characters** (pick a character card, then its tags). Page keys stay
  (`availability`, `passive`, `mine`) so links and the first-open gate keep working.
- Crafting › Guild recipes: the profession column is narrower (172 px) with one icon button per profession
  (game icons, like the left menu), the crafter count on the right, details on hover; **All professions** stays.
- The Crafters page is removed (redundant, and its click sent you to Guild › Roster). Its ranking now sits on
  the right of Guild recipes while no recipe is picked; a click on a crafter filters the list to their
  recipes (a "Crafter: Name x" chip clears it). Clicking the picked recipe again, or **x**, goes back to them.
- New filters: **I know it** (one of my characters knows it) and **Skill** (cycles 0-74, 75-149, 150-224, 225+).
- Reagent names not cached yet show "..." and are asked from the game; the page redraws on
  GET_ITEM_INFO_RECEIVED. UNVERIFIED in game: icons, spacing.
- Parked idea (Kawa): an internal message system (inbox) instead of whispers. Real in-game mail can't be sent
  without the mailbox open, so it would be an add-on inbox shared through the guild channel.

## D63 — Right-click an enemy: kill list instead of banlist
Kawa (2026-12-12): on an enemy player, the right-click menu shows only **Add to kill on sight** (opens PvP ›
Kill on sight with the name filled). **Report to the banlist** and **Invite as friend of the guild** stay for
non-enemies. "Enemy" = the game opened its enemy menu, or the unit answers UnitIsEnemy, cannot cooperate, or
is of the other faction (secret answers count as no). Before, the entry only came on the enemy menu, which the
game did not always open for enemies. No marking (D42 still holds). Same day: the "me" badge on your own
characters in the User roster is removed (Kawa: useless).

## D64 — Login opens the rules; one save pattern everywhere
Kawa (2026-12-12): whoever logs in with the add-on finds it open on the guild rules (main charter) until
accepted; **I have read and accept the guild rules** opens User › My availability; nothing else opens until
the week is saved with at least one hour. Audit of the D58 gate, gaps fixed:
- The window did not open by itself at login. Now `Window.AutoOpen`: 6 s after login (guild roster known),
  out of combat, once per step and session, and again when officers change the rules. Not for guildless
  players (their Friend panel stays on /nest).
- A click on the Guild section while the rules waited landed on the News page (the gate let any page of
  its own section through). Now only the step's page opens.
- Unread guild news covered the rules on the first open. The news cover now waits for the steps.
- Save with an empty week let nothing happen without a word. Now it says "Paint at least one hour first".
- The rules text scrolled back to the top on every redraw while reading. Now it only resets when the text
  changes.

Save audit (Kawa: "click saves, or click Save, but not both"). Rule: a form you type into (or paint) has one
Save-type button and saves nothing before it; everything else saves on the click. Changes:
- Crafting › Prices: a typed price was saved by Enter only, with no button and no sign. Now each row has a
  **Save** button (Enter still works) that reads **Saved** (or **Invalid**).
- Guild › Officers: **Save the values** and **Save the attendance points** gave no sign on success; they now
  read **Saved**. Typed values were wiped by any redraw (guild data arriving) before saving; now kept.
- Guild › Announcements: typed text was wiped by redraws, and the Send buttons sent the old saved text while
  new text sat unsaved. Now typed text is kept, and Send waits (disabled, "Not saved yet: click Save before
  sending.") until **Save**.
- Settings: one line "Saved as soon as you click." (toggles and cycles save at once, as before).
- Already consistent, unchanged: My availability (paint, **Save**, "Not saved yet"), charter editor, Raiding
  elsewhere, Calendar/Farm/Shop/Banlist/Kill on sight forms, Guides editor, Feedback (all one button);
  tags, Make this my main character, sign-ups, +/- on orders, permission toggles, delete **x** (one click).
  Notepad keeps saving as you type (said on the page).
- Fixed text: the My economy note pointed to "Settings > Prices"; the page is Crafting › Prices.
UNVERIFIED in game: auto-open timing at login on Forever, button labels fit.

## D65 — Friends see the sign-up list; posting does not sign you up
Kawa (2026-12-12): friends of the guild see the same list of who signed up as members (Guild › Calendar):
name in class colour, role, "maybe", "(friend)". `gev` events carry an optional `p` list (n name, c class,
r role, m maybe, f friend), going first then maybe, at most 60 per event; nothing else (no level, online
state, absences, "no" answers). The whole answer stays under 6.5 KB encoded (a whisper message holds
~7.8 KB): the latest events lose their list first. Guests now send their class (`gq.c`), kept in the
member's `gst` record (`c`), so members see friends in class colour too. Older builds: members send counts
only (the friend panel says the list shows once a member updates); old guests ignore `p`.
Posting an event no longer signs the organiser up (the form's MY ROLE row is gone), and a weekly event's
organiser is no longer counted as going every week: officers post events they don't go to. They answer
from the event like everyone else.
UNVERIFIED in game: friend panel layout (680×560), list size over whisper with a full 40-player raid.

## D66 — PvP tabs: PvP roster, PvP events, Kill on sight (with sightings)
Kawa, 2026-12-12. PvP tabs in this order:
- **PvP roster** (new, first): the guild's characters tagged PvP by their owner (User › My characters › Tags).
  Only the tagged characters, not every alt of a tagged player (`Players.TaggedChars`). Online first, then
  level. Shows level, class, item level, "alt of" the main, zone when online. A click opens the character in
  Guild › Roster; **Tag my characters** opens User › My characters. No new data: tags are already shared.
- **PvP events**: unchanged (calendar filter, type PvP).
- **Kill on sight**: the Sightings page is merged into it, as a block "Sightings since you logged in" at the
  bottom of the left column. A click on a sighting selects that enemy. Right-click › Add to kill on sight
  still opens this page with the name filled in (page key `kos` unchanged). The `sightings` page is gone.
New file UI/Pages/PvpRoster.lua: restart the game (not only /reload) after installing.
UNVERIFIED in game: layout fits at the default window size.

## D67 — Friends of the guild rules
Kawa (2026-12-12): friends of the guild accept their own rules before using the add-on, same mechanism as
members. Officers write them in the same place as the guild charter; Kawa writes the text.
- Guild › Charter › **Edit the charter** has a third box, **FRIENDS OF THE GUILD RULES** (1500 letters max:
  it rides in the whisper answer to friends). New officer record `fchart` { u, t }, newest officer record
  wins (a new kind, so officers on older builds can't wipe it when they save the charter).
- Saving the editor now publishes only the texts that changed: members accept again only when their rules
  changed, friends only when theirs did (before, any save made every member accept again). Button renamed
  **Save (changed rules are accepted again)**.
- Wire: the friend's `gq` carries `fv` (version held); the member's `gev` carries `fc` { u, t } when the
  friend lacks that version. Members on older builds send no rules: their friends are not asked (they can't
  accept what they never got).
- Friend panel: the rules cover it (text + **I have read and accept these rules**) until accepted, per guild,
  again when the text changes; answers are refused meanwhile. The panel opens by itself on new rules once a
  session (guildless players only; players in another guild use `/nest friend`).
- Friends are NOT asked for their availability: they are not guild members and the week is shared on the
  guild channel only.
- Default text (until officers write theirs): short placeholder ("FRIENDS OF THE GUILD RULES ...").
UNVERIFIED in game (whisper size with the rules, layout of the three editor boxes).

## D68 — Availability in server time, with two clocks
Kawa (2026-12-12): "we use server time as reference". User › My availability shows the line **We use server
time as reference:** with two boxes, **Server time** and **Your time** (h:mm AM/PM, refreshed every second),
so a player living elsewhere sees the difference.
- The grid (painting, guild heat map, tooltips) is now in server hours. Before, it was the player's local
  hours, which the page did not say. Server offset = C_DateAndTime.GetServerTimeLocal() − GetServerTime()
  (both on Forever 1.60.1 per warcraft.wiki.gg), rounded to 15 min; fallback GetGameTime() vs UTC, then the
  computer's offset. The Server time box uses the same offset, so clock and grid always agree.
- A grid saved in local hours moves once to server hours (same real times); then summer time only updates
  the offset. Older builds still line everything up through `tz`. Hour labels: 12 AM … 10 PM (same day).
UNVERIFIED in game: the server offset Forever reports (EU expected +60 in winter).

## D69 — Class column on Spells and Macros
Kawa (2026-12-12): Encyclopedia › Spells and Macros pick the class like Guild recipes picks the profession:
a left column of icon buttons, one per class, with the game's class icons (UI-Classes-Circles +
CLASS_ICON_TCOORDS, as W.ClassIcon). Shared widget `W.IconColumn` (UI/Widgets.lua), also used by Guild recipes.
UNVERIFIED in game: look and spacing.

## D70 — The window always fits the screen
Kawa (2026-12-12): the window opened bigger than the screen and the resize corner was out of reach.
- Window.Fit: size never above the screen (UIParent size / window scale, minus 8 px each side), never below the
  designed 980 x 620 unless the screen is smaller. Applied when the window is built, on every show, on
  Settings › Window size, and on DISPLAY_SIZE_CHANGED / UI_SCALE_CHANGED. Resize bounds follow the screen.
  Likely cause: a saved size from before a bigger Window size (scale) setting.
- Full screen button (left of X, top right): full screen, click again = back to the previous size and place.
- `/nest reset`: scale 100 %, default size, centred.

## D71 — User tab order, per-character economy, cancelled events hidden
Kawa (2026-12-12):
- User tabs: My availability, My schedule, My characters, My economy, My notepad (was Notepad).
- My characters has no Economy sheet (it showed the whole account whatever card was picked); Summary keeps the
  picked character's gold. My economy (and the Roster's Economy sheet) opens on all characters; clicking a card
  shows that character only; **All characters** goes back.
- Crafting: Farm renamed **Guild farm**, first tab (page key `farm` unchanged).
- Cancelled events: hidden from members in Calendar, My schedule, Raid/PvP events and the friends' list
  (Events.Shown). Officers and the event's author still see them, marked cancelled.

## D72 — Raid and dungeon guides in cards; guides for friends
Kawa (2026-12-13):
- Encyclopedia > Raids / Dungeons draw a page as gold-bordered cards (UI/GuideReader.lua): an instance shows
  BOSSES (tiles: picture, name, damage icons, a key icon when behind the locked door; click = boss page),
  ENTRANCES (or PATHS: which way in leads to which boss), the text split into cards at its short CAPITAL
  headings, TIPS, HOTFIXES, GEAR, CONSUMABLES. A boss page opens with a head card (picture, damage icons with
  their words, locked door, Back to the instance), then the fight in cards and WHAT THE GAME SHOWS.
- Officers still edit the text, gear and consumables; tips, hotfixes, entrances and damage types ship with the
  add-on (Data/Guides.lua) and are not replaced by edits.
- (Replaced by D136) Boss pictures come from the game: a 3D head (PlayerModel:SetCreature) once a guildmate targeted the boss
  (BossHealth keeps the npc id), else the Dungeon Journal if the client has it, else a raid skull. No map:
  no map we may legally ship; the Entrances card describes the layout in words instead.
- Damage types are read from the ability names and marked "check in game".
- Friends of the guild open the same guides from their Friend panel (**Guides** button, own window).
- UNVERIFIED in game: Dungeon Journal content on 1.60.1, SetCreature on bosses, look and spacing.

## D73 — Friends of the guild see every kind of event
Kawa (2026-12-13): friends must see farming, PvP, dungeon events, not only raids. The Calendar's **Friends**
toggle is now ticked by default for every kind (untick for a guild-only event). An event stored without the
flag (posted before 0.12.0) counts as open; unticked events are stored `g = false`. Older member builds still
only send events with `g = true` to friends until they update.

## D74 — The add-on in Esc > Options > AddOns
Kawa (2026-12-13): UI/Options.lua registers an "Angry Owl Nest" entry (Settings.RegisterCanvasLayoutCategory +
RegisterAddOnCategory; InterfaceOptions_AddCategory as a fallback) that draws the add-on's own Settings page
(same toggles, same saves) and an **Open Angry Owl Nest** button. `/nest options` opens it.

## D75 — Crafting > Guides
Kawa (2026-12-13) asked for profession leveling guides (like wow-professions.com). That site is Classic-based
and copyrighted, and Forever moved the skill-up colours, so a copied route would be wrong. Instead:
- WHAT TO CRAFT NOW: when the player opens a profession window, Modules/ProfGuides.lua notes the recipes the
  game colours orange or yellow, with how many the bags can make now (C_TradeSkillUI; account-wide, not shared).
- Forever facts in our own words (Data/ProfGuides.lua): ranks and level requirements, colours, perks, what
  Forever changed per profession. Sources: games.gg (12 Dec 2026), senseos.gg (28 Nov 2026), Blizzard hotfixes.
- Gathering and fishing (Kawa's follow-up): skill per vein / herb (Forever = Classic numbers, read from the
  1.60.1 client by classicwowforever.com), skinning formula, fishing zone thresholds, rare finds, new Forever
  materials. Anything only known from Classic is labelled "Classic, unverified on Forever" and shown in pale gold.
- UNVERIFIED in game: GetRecipeInfo fields (relativeDifficulty, numAvailable) on 1.60.1.

## D76 — Art direction written down
Kawa (2026-12-13): docs/UI.md is the art-direction reference (black glass, gold highlights, game icons with
their words, small gold-bordered cards). Decide there once; redraws only apply it, and only on the screens
Kawa asks for.

## D77 — Batch 2026-12-13 (v0.13.0)
Kawa (2026-12-13), one batch:
- **Encyclopedia > Professions** replaces Crafting > Guides (no shortcut left in Crafting). Recipe colours and
  WHAT TO CRAFT NOW dropped ("everyone knows"); the add-on no longer reads profession windows for it and frees
  the old notes. New card TRAINERS (HORDE) per profession and rank (Data/ProfGuides.lua `trainers`), checked
  against warcrafttavern.com and wow-professions.com Forever pages. Horde only: Alliance zones removed.
- **Macros**: 55 -> 184 (Data/Macros.lua MORE). Ideas from kami-labs.fr's list (titles only; site is All rights
  reserved, nothing copied), macros written by us. Spell id 0 = new in Forever: looked up by English name in the
  player's spellbook (Enc.KnownSpellName). 16-letter macro names must stay unique per class (test).
- **Officers** section in the left menu (INV_Crown_01): page Officer tools (was Guild > Officers) and
  Recruitment (UI/Pages/Recruit.lua, fixed text from Kawa's list). The section lands on tools for officers,
  recruitment for everyone else (Window LANDING may be a function).
- **Sidebar**: Window.NavLayout (pure, tested): equal buttons, one step, seal shrinks first (168 -> 72), then
  gaps, then buttons. Cause of the old misalignment: the main stack was anchored to the seal's left edge.
- **W.IconColumn**: the dark panel ends below the last button.
- **Calendar**: SHOW: row, Post an event above the event panel, week strip (ns.CalendarStrip, rolling 7 days,
  3 pills a day + "+N more", raid icon from the title: Onyxia, Barrow Deeps, Hyjal Summit). A month grid with
  previous / next is proposed, not built.
- **Guild recipes**: Crafting.MatsCost (Economy.Price; unknown prices listed, never guessed).
- UNVERIFIED in game: all of the above (look, icons, C_Spell.GetSpellInfo by name on 1.60.1).

## D111. Raid loot tables from 3 sources (Kawa 2026-12-19, 0.38.0)
- Kawa: the soft reserve lists missed items (e.g. Parallax, the 2% haste staff). Cross AtlasLoot, Wowhead and the
  Dungeon Journal; put unconfirmed items on the boss they most likely belong to.
- Base: AtlasLoot Classic Forever v1.7.4 (Kawa's PC, 2026-12-19). Then `RAID_FIXES` in tools/gen_loot.lua moves
  items to their boss and adds trash recipes / Onyxia extras. Priority: Wowhead drop data > Dungeon Journal 3.0.13
  (Exehn) > AtlasLoot. Item ids only. 5 guesses, listed in docs/LOOT-SOURCES.md (with the refresh steps).
- Barrow Deeps now has all 9 bosses; "Umbrinoth (Bonus Boss)" renamed "Umbrinoth" (same name as the guide);
  Hyjal's "Boss not confirmed yet" list is empty, so it is gone. Reserves are stored by item id: none are lost.

## D78 — Loot tables, loot reserves (SR / HR), GPL
Kawa (2026-12-13): "go GPL", use AtlasLoot's data, our own soft reserve system in game only.
- **License**: GPL v2 or later (was MIT up to 0.12.0). Needed to reuse AtlasLoot's tables. LICENSE keeps the MIT
  notices of GuildOS and AllTheThings. Credits: README, CurseForge page, Settings.
- **Source**: "AtlasLoot Classic Forever" by Sliccer (CurseForge 1422985, GPL v2, v1.6.8 of 2026-12-13, built for
  1.60.1), read from Kawa's installed copy (CurseForge site blocks downloads from Claude's cloud).
  `tools/gen_loot.lua` runs its `AtlasLootClassic_DungeonsAndRaids/data.lua` with stand-ins and writes
  `Data/Loot.lua` (30 KB): 3 Forever raids + 9 new Forever dungeons + 25 classic dungeons (their Forever additions
  included), 346 bosses/trash lists, 2,429 items. Left out: classic raids not in Forever (MC, ZG, BWL, AQ, Naxx,
  world bosses; gamingcy.com 2026-12-11), drop rates (AtlasLoot's are Classic numbers, the server keeps Forever's).
  Barrow Deeps has 5 of 8 bosses in AtlasLoot today; re-run the tool when it updates.
- **Reserves** (Modules/Reserves.lua): optional per event (event fields ins, sr 0..3, hr, srp). Kinds `sr`
  (player's reserves, MS/OS), `hrd` (officers' default HR per instance), `srl` (officers' ledger of lost rolls).
  Friends of the guild reserve through `gq` (answer fields sr/so, kept in `gst`). Off spec: like LootReserve /
  Gargul runs, main spec reservers roll first. SR+ not built (Kawa: rules not decided): greyed button, fields
  `srp` and `b` kept for it. +1 point per lost roll on a soft reserve (Points.lua), written automatically by an
  officer's add-on from the loot message; no officer in the group = no point. Hard-reserved items never give one.
- Loot help: card on START_LOOT_ROLL / LOOT_OPENED for reserved items, one click announces in RAID/PARTY,
  /roll results of the reservers read for 45 s, highest told to the leader only (ns.Print).
- UNVERIFIED in game: everything above (loot message text and roll text on 1.60.1, GetLootRollItemLink,
  START_LOOT_ROLL with group loot on Forever, the page's look).

## D79 — Tips behind "?", Encyclopedia > Game Changes, UI rule book (v0.14.0)
Kawa (2026-12-13, batch):
- **Guild > Welcome tab removed.** The tips are a panel over the page (UI/Pages/Welcome.lua, `ns.Welcome`), opened by
  a "?" button in the header (game icon INV_Misc_QuestionMark, between full screen and Feedback). It still opens by
  itself once after the rules and the week (setting `welcomeSeen`), over Guild > News. Picking any page closes it.
  Tips are gold cards; new ones for soft reserves, week strip, Officers, Game Changes, /nest commands.
- **Encyclopedia > Game Changes** (Modules/GameChanges.lua, UI/Pages/GameChanges.lua): Data/GameChanges.lua is
  generated by `tools/gen_gamechanges.py` from the project's change log (knowledge/data/game-changes/
  forever-change-log.md, filled by the daily Forever watch). Re-run it before each release. Statuses Live /
  Announced / Undocumented / Reverted; area column (IconColumn) with My classes (classes of Characters.Mine());
  "Coming soon" card for Announced rows; NEW since last visit (account field `changesSeen`). Text = our own
  summaries, only source names in game. Same data for everyone: no Replica record, no export section.
  No spell/item hyperlinks yet (the log has no ids; Forever ids differ from retail, so none guessed).
- **docs/UI.md** rewritten as one rule book: language, colours, fonts, spacing, cards, icons, hyperlinks, behaviour.

## D80 — Master loot panel and loot history (v0.14.0)

Kawa, 2026-12-13: master loot exists on Forever; GuildOS's version was buggy; "propose a solution". Keep a loot
history for at least a few weeks. Everyone may see the gold card, only the master looter acts.
- **Raid > Master loot**: tonight's drops (from the corpses the master looter opens), HR / SR / Free, reservers,
  roll buttons (reservers only, main spec first; or MS /roll 100 then OS /roll 99, as in Gargul / LootReserve),
  live rolls, **Give to** with `GiveMasterLoot` (in Forever 1.60.1, warcraft.wiki.gg; not protected; unverified).
- Who runs it: the master looter; with no master loot, the group leader (buttons only, no Give).
- Gold card (D78) now shows for everyone but is clickable only for that player; the click opens the panel.
- History: records `lh` (pages) and `lhs` (keep days, clear), officers only, kept 8 weeks by default
  (officer: 2 / 4 / 8 / 13 / 26 weeks, or clear). Shared to all; export section `loot_history`.
- SR+ still greyed out (Kawa: not now).

## D81. Plan events 8 weeks ahead; master loot names grid (2026-12-13, 0.15.0)
- Kawa could not post an event more than 6 days ahead (the form's day button cycled 0..6). Now `Events.PLAN_DAYS`
  = 56: buttons < day > +7 in the Calendar form (same height). `Events.Post` already accepted 60 days; guests get
  events with no date limit (`Guests.OpenEvents`, 12 soonest), so friends see far events too.
- Raid > Master loot: drops panel height ~62% of the page (min 300, history keeps >= 200), width 32% (300..420);
  candidates = grid of class-coloured name buttons (UnitClass by name, out of combat), reservers + winner first.

## D82. Instance picker in the event form (2026-12-14, 0.16.0)
- Kawa: when posting a Raid or Dungeon, pick the instance from a list. Button "Pick instance" left of the title
  (only for raid/dungeon) opens a list from the loot tables (`ns.Loot.Instances()`, raids `r`, Forever-new first).
- The pick sets the event's `instance` (reserves loot list + `Reserves.DefaultHr`), the title "Raid : <name>"
  (only if the title is empty or still the default) and the group size. No pick = `Loot.Guess(title)` as before.

## D83. Friends roster, hidden pages, PvE, macros and pets as cards (2026-12-14, 0.16.0)
- Pages can carry `visible = function()`: their tab is hidden (not greyed) when false (`Window.PageVisible`).
  Officer tools uses it; Officers lands on Recruitment, which has an Apply box sent through Feedback (`idea`).
- `Window.GuestOnly()`: also true for a player connected as a friend (`Guests.State().guild`) of another guild
  while no one else of their own guild runs the add-on -> only the friend panel.
- Friends roster: `gq` carries optional `gg` (own guild), `lv`, `sp` (2 specs of `Guests.SPECS`); `gst` entries keep
  `g`, `l`, `sp`, `t` (visit, moved at most once a day) and stay 30 days without answers. `Guests.Friends()` merges
  all members' records + loot history by winner name. Gear: no API for remote gear; inspect in game only.
- Left menu "Raid" renamed "PvE" (key `raid` kept). Availability toggle "My usual week".
- Encyclopedia Macros/Hunter pets use a local CardGrid (cards per row by width, scroll by rows).
  Pet families parsed from the beast text "Name (Family, levels, Zone)"; icons Ability_Hunter_Pet_*.

## D84. Revoke access (2026-12-14, 0.16.0)
- Rules `rv` (char keys, officers' rules record) + officers' uncleared banlist reports = revoked (`Rules.Revoked`).
  `Replica.Each` filters revoked authors for every kind except rules/ban/banmod (`Replica.SetFilter`, `EachRaw`).
  Guests: no answer to a revoked friend, dropped from sign-ups and the friends roster. Officers never revoked.
- Their own add-on shows an "Access removed" notice instead of the window. A modified add-on could still read the
  guild channel: for a real removal, remove them from the guild. Page Officers > Access (officers only).

## D85. First-glance rule, drill-down Macros, centred nav-style tabs, wipe on leave (2026-12-14, 0.17.0)
- docs/UI.md rule 0: understood at first glance. Drill-down columns pattern (IconColumn x2 + gold thread +
  cards, detail opens under its card); first applied to Macros. Bottom-docked macro box removed (Kawa: mistake).
  Hunter pets cards kept as they are (Kawa likes them).
- W.TabBar: nav-style buttons, 10 px apart, centred (bar:Layout()); Window hides officer-only tabs through it.
- Rules: a character that left the guild (seen twice, 30 s apart, not in the first minute after login, not an
  officer, no other own character in that guild: `Store.Account().charGuild`) wipes that guild's data on the PC.
  A revoked player wipes once and stores nothing new except rules/ban/banmod (`Rules.StopStoring` in Replica.Put).
- Recruitment role "Raid leader" -> "Raid officer".

## D86. Simplify: 7 menus, page column, month calendar, Home (2026-12-14, 0.18.0)
- From a fresh-eyes review of 0.17.0; Kawa: "do every suggestion", favour removing. Plan: docs/analysis/08-simplify.md.
- Left menu (Window.SECTIONS): Guild, User, PvE, PvP, Crafting, Points (key `shop`), Encyclopedia, Officers
  (shown only when one of its pages is visible), Settings. `core` menus cannot be hidden; the others can, in
  Settings > Menus I use (`settings.hiddenMenus[key]`). The Banlist menu is gone (Guild > Banlist, key `banlist`).
- Pages moved (keys changed): banlist/list -> guild/banlist, officers/recruit -> guild/recruit,
  crafting/farm -> shop/farm, guild/announce -> officers/announce (officers only). Removed: character/schedule,
  raid/events, pvp/events (UI/Pages/EventViews.lua), raid/roster and raid/away (now views of guild/charter,
  `Window.Show("guild", "charter", { view = "roster" | "away" })`).
- Cascading navigation step 2 (docs/analysis/07): the tab bar is replaced by a page column (`Window.PAGE_COL`,
  icon per page in `Window.PAGE_ICON`), gold thread from the picked menu button (`W.GoldThread`, moved from
  Encyclopedia.lua). `compact = true` (Encyclopedia) = icons only, name in the tooltip. No column during the
  first-open steps. Window min width 980 -> 1120, default 88 % of the screen.
- Guild > News is now **Home** (key `news` kept): For you cards (`NewsView.ForYou`) + the news; officers write
  through "Write the news".
- Calendar: month grid (`ns.CalendarMonth`, Monday first, 6 weeks, up to 4 icons a day, instance icon from
  `ev.instance` then the title), filters All/Mine/kinds, list from the picked day. Form: day from the month or
  < > (clamped 0..PLAN_DAYS, no wrap), time `st.form.min` with < > 15 min / mouse wheel, Now = exact.
- First open (Kawa 2026-12-14): the only gate is the guild rules, signed **once** (`Charter.MustSign` = never
  signed any version). Changed rules: Home card "THE GUILD RULES CHANGED" + gold dot, not blocking. The week is
  no longer a gate: Home card + gold dot on User / My availability (`Window.DOTS`).
- `ns.Chat(text, channel)`: the one way to say something in chat (C_ChatInfo.SendChatMessage, else the
  global), returns nil + reason. MasterLoot.StartRoll refuses to start a roll when it fails.
- Leader panel `visible = RC.IsLeader`; Settings Sync now / Export only for officers.
- Not done (left for later): a "what this page is for" line on every page; card redraw of Bank, Officer tools.
- 0.19.0: Encyclopedia's compact (icons-only) page column dropped after Kawa's in-game look: every menu shows
  icon + name. `compact` stays supported in Window.lua but no menu uses it.
- 0.19.0 (Kawa 2026-12-14): Guild points page no longer shows the point values (Kawa never chose "1 gold = 1
  point"); a Work in progress card asks members for ideas on rewarding help (button -> Settings > Feedback).
  Officers can still set values in Officer tools; defaults unchanged (changing them would move everyone's points).
- 0.19.0 (Kawa 2026-12-14): Guild farm back in Guild (`guild/farm`), not Points. PlayerView (My characters,
  My economy, Roster): the player sits in one gold card, top-left, max 1000 px (`SHEET_MAX`); its tab bar is
  left-aligned (`W.TabBar(..., "left")`). "Make this my main character" kept (it names the player for the
  guild: roster, sign-ups, "alt of") with a one-line hint.
- 0.19.0: nickname. `char.nick` (optional, Text 24, account-wide `acct.nick`, `Characters.SetNick`), `p.nick` in
  Players (mine first, else the main's, else any character's). Shown on My characters (box + Save), roster rows,
  PlayerView title and Calendar sign-up rows. Not in the export yet.
- 0.19.0: `W.FitWidth(fs, maxW)` for every wrapped text that had a fixed width (29 places); `Window.PAGE_MAX`
  1200, pages packed left. Rule written in docs/UI.md 4.
- 0.19.0: Calendar day cells place events from the cell size (`placeEvents`): 1 event = centred icon (16-40 px)
  + short name (instance name, else title without "Kind : "); several = icon + name lines, then "+N".
- 0.19.0 soft reserves (Kawa 2026-12-14): the MS/OS re-click bug was `cur == spec and nil or spec` (always spec
  in Lua); fixed in Loot.lua. Reserve buttons and "Other items" only on the event's own instance; event bar lists
  My reserves. Leaving the page (new page `leave` call in Window.Show / window OnHide) with reserves left shows a
  Toast once per event, never a block.
- 0.19.0 reserve lock: event field `lk` = the locked occurrence's start (optional; older builds ignore it and keep
  reserves open). Reserves.Set/SetSpec/Toggle refuse while `Reserves.Locked(ev)`. Locked by the organiser or an
  officer (Loot event bar, Master loot), or at ENCOUNTER_START during the running event: the organiser's/officer's
  client writes `lk`; every member's client also locks its own reserves locally (`g.srPulled`). Guests get `lk`
  in the guest event list. ENCOUNTER_START on Forever 1.60.1: modern client, unverified in game.
- 0.19.0 event editing (Kawa 2026-12-14): `Events.Edit(key, o)`; the author rewrites the event (`eu` stamp); an
  officer publishes `ed` entries in their own evt record (key, u, changed fields, `clr` for cleared ones). Build
  applies the newest officer edit when newer than the author's `eu`; the author's next edit bakes it in. Only
  officers' `ed` entries count. Calendar detail: Edit event (prefilled form, Save). Group size still follows the
  picked instance (Data/Loot.lua: Onyxia 40, Hyjal 20, Barrow Deeps 10, dungeons 5).
- 0.19.0: weekly events show on every week in the month grid and list (`Events.OccursIn`); sign-ups stay per
  occurrence (the current week).
- 0.19.0: Recruitment roles PvE, PvP, Craft, Roleplay officer (singular); Apply card in the scroll flow.
  `Window.SEAL` 168 -> 150.
- 0.19.0 Feathers (Kawa 2026-12-14): the guild currency is called "feathers" in every player text; menu "Points"
  -> "Feathers" (section key `shop` kept), pages My feathers (`contribution`), Rewards (`shop`), Donations. Code
  names (ns.Points, "Points.Changed", export section "points") unchanged. No sub-categories (Kawa).
- 0.19.0 (Kawa 2026-12-14): the Settings section is gone from the left menu; pages are `character/settings`
  ("My settings", order 40) and `character/feedback` (order 50); header gear button (left of ?) opens My settings.
  PvE/PvP menu structure unchanged: Kawa is still thinking about fewer menus.
- Next batch (Kawa 2026-12-14, NOT built, wait for Kawa's go): apply the two new docs/UI.md rules (the whole
  picked path linked by the gold thread, column after column, no break; every group of information in a card). Guild > Bank items in a card,
  compacted into 2-3 columns of icon + item name (hyperlinked), not hover-only squares: names readable at a glance.
- 0.20.0 security (dev review v0.19.0 #1-#3, /mnt/project-files/reviews/fresh-review-v0.19.0-dev.md): Replica.Put
  refuses an unconfirmed copy of MY record (only my own or an officer's vouch, for D51 restore); onGet never sends
  an unconfirmed copy of my record; `Replica.CONFIRMED_ONLY` kinds (rules, banmod, spend, lh, lhs, srl, hrd, news,
  annc, att, don, charter, fchart, guide, guidemod, kosmod, shop, farm) are read from confirmed copies only
  (Each and EachRaw); revoke reads only confirmed officer `ban` records; officer event edits (`ed`) only from
  confirmed records; a record whose `u` is in the future (Util.StampOk) is refused on receipt, at load and in
  TakeBack. Tests: run.lua "forgery" section (fails on the old code). Other review items (#4-#10) left for later.
- 0.20.0 UI: page column -> page's first W.IconColumn linked by `Window.LinkPage` (frame.pageThread; columns with
  `inner = true` are linked by their page). Encyclopedia Raids/Dungeons = instance IconColumn + boss IconColumn +
  guide card. Bank items in a card, 1-3 columns (CELL_W 250). Guild > Home split: User > My hub (`character/hub`,
  window landing) + Guild > News. Calendar form strip `f.avail` (Availability.Heat in server time, mapped to local
  hours). `Reserves.CARRY_WEEKLY = true` (set false to make players reserve again each week).

## D87. Three menus: Me, Guild, Encyclopedia (Kawa 2026-12-14, 0.21.0)
- Rule a player gets at first glance: **Me** = about you (section key `character`), **Guild** = with the guild
  (key `guild`). Officers stays (officers only). PvE, PvP, Crafting and Feathers menus are gone.
- Me: My hub, My loot & reserves (`character/loot`), My characters, My availability, My feathers
  (`character/contribution`), then "Other": My notepad, My settings. Feedback page (`character/feedback`) has no
  column button (`inColumn = false`): the header Feedback button opens it.
- Guild page column in gold-labelled groups (`def.group`, `Window.GROUPS`): Home (News, Calendar, Charter), People
  (Roster, Friends of the guild, Recruitment, Banlist), Raid leading (Leader panel, Master loot: every member sees
  them, buttons work when you lead or loot), Craft (Guild farm, Guild recipes, Orders, Donations).
- Parked (`def.parked = true`, code kept, one line brings a page back): PvP roster, Kill on sight (incl. right-click
  entry and /nest kos), Guild bank, Prices (Auctionator/TSM already feed costs), My economy, Rewards (until the
  shop exists). `Window.MOVED` maps old page ids (raid/loot...) to the new ones; a parked or hidden page opens My hub.
- Raid events: everyone may post every kind by default (`Rules.DEFAULTS.perm = {}`): a raid officer whose rank
  lacks the in-game officer box was blocked. Officers can still set a kind to "officers" in Officer tools.
- Officers > Inbox (UI/Pages/Inbox.lua): applications (Recruitment, text "Application (role): ...") and ideas in
  two cards, gold dot while unread (`Settings().inboxSeen`).
- Calendar right card sizes to its content (measured after layout, `fitPanel`), buttons stacked under the answers;
  who comes is a separate scrolling card below; after Post/Save the title shows a green tick "Online" and a toast.
- Replica fix found by the tests: my own records after a reinstall came back only if an officer answered my hello
  first (the pull lock skipped the officer's hello, and a non-officer's copy is refused since 0.20.0). Now a
  refused own record re-asks the skipped officer (`officerHello`).

## D88. Design rules pass, checked by the tests (Kawa 2026-12-14, 0.22.0)
- docs/UI.md 0b: 7 menu/navigation rules from design research (non-overlapping menus, flat + grouped, specific
  names, most used first, info where it is used, instant answer, one meaning per colour/icon/word).
- tests/ui.lua "design audit": opens every page and fails on a `W.List` outside a card (unless its rows are cards
  or a grid of small cards) or a card anchored only at the bottom. It found 14 lists on the bare page, all now in
  `W.Card` (Loot, Officer tools, My feathers, Banlist, Charter, Leader panel, Guild farm, Donations, Master loot
  history, Orders, Guild recipes, Spells, Access, Announcements).
- My settings: one card per group (Sharing, Interface, Menus I use, About); "Diagnostic" became About: version and
  credits for all, message counts and Sync/Export for officers only; the parked Kill on sight toggle is gone.
- Me group "Other" renamed "Notes & settings". "[x]" texts replaced by the game's check box (`W.Tick`).
  Guild recipes no longer points to the parked My economy.
- Kawa: gold thread 1 px like the borders (`W.THREAD_W`) with rounded turns (quarter of Ring8.tga); left menu buttons in a black card with the thin gold
  line (`f.navCard`); equal space above and below the seal (`Window.SEAL_GAP` 12). Macros: thread goes on from the
  category to the open macro card.
- Not checkable by the stub: real widths of wrapped texts (too many false alarms), so that rule stays manual.

## D89. Encyclopedia > Pets: Warlock demons (Kawa 2026-12-14, 0.22.0)
Kawa: "the warlock is not only the quest, it's about all the summoning, the same menu as the hunter".
- Pets page modes: Hunter pets, Hunter pet skills, **Warlock demons**. Same layout: demon buttons left, a card right.
- Demon card: summon spell link + level, HOW TO GET IT (quest/item links via `W.LinkText` tokens
  `{q:ID:Name}` `{i:ID:Name}` `{s:ID:Name}`), SKILLS (every rank a spell link, warlock level, Grimoire item link or
  "comes with the demon"), Demon Trainers of the player's faction.
- Data: `Data/DemonSkills.lua` generated by `tools/gen_demons.py` from AllTheThings' MIT Forever db (demon
  trainers.lua: Grimoire -> spell; ItemDB.lua: Grimoire required level; the Forever 1.60.1 client's
  SkillLineAbility table: which demon, rank 1 learned with the demon). `Data/Demons.lua` hand-written from the same
  db (quest ids, givers, objectives), checked against icy-veins' WoW Forever warlock quests page, own words.
- Forever facts found: the Incubus exists (same skills as the Succubus, own quest lines). Infernal (Felwood, 50) and
  Doomguard (Blasted Lands, 60) have no skills to learn.
- New widgets: `W.ItemLink`, `W.QuestLink`, `W.LinkText`.
- Next: Encyclopedia "Class quests" (Felsteed, Dreadsteed, Warhorse, Charger incl. the Forever-only Forsaken
  paladin lines: A Paladin's Steed and the Danitha Morr Charger chain in Tirisfal).

## D90. Encyclopedia > Class quests (Kawa 2026-12-14, 0.23.0)
- New page `encyclopedia/classquests` (order 62, after Pets): IconColumn of quest lines (mount spell icon, level),
  gold card on the right: reward spell link(s), steps with your faction first then the other faction, materials
  (item links x count), gold. Data/ClassQuests.lua (hand-written from AllTheThings' MIT Forever db, cross-checked
  with conquestcapped + icy-veins Forever guides). `hspell`/`hname` = the Undead paladin mount spell.
- Lines: Felsteed (4490), Dreadsteed (7562-7631, ritual kit), Warhorse (1661; Undead 97022 -> 94971, spell 1279399),
  Charger (7637-7647; Undead 97174-97185, Summon Forsaken Charger 1296534).
- Kept by topic (Kawa: guides listed by topic, any class browsable from any character). Mage scrolls can join later.

## D91. Kawa's v0.23.0 feedback (Kawa 2026-12-14, 0.24.0)
- Liked: thin rounded gold thread, compact left menu, Guild groups.
- Left menu card ends 8 px after the last button (`NavLayout().cardH`), not at the window bottom.
- "Me" renamed **My panel** (key `character` unchanged). Order: My hub, My availability, My characters, My loot &
  reserves, My feathers, My notepad, My settings. Group "Notes & settings" kept (Kawa: Notepad stays there).
- Charter > Raid roster rules framed like the guild rules (same margins, same card width).
- Macros detail card: height measured from its texts (`detailHeight`, min 130) instead of a fixed 178, scrolls into
  view when opened, thread2 goes to the detail card (full width, left edge on the column gap) so it never runs
  under a macro card (the thread is drawn on the page, under child frames). Other drill-downs checked: their
  threads only cross the gap between two columns (Raids/Dungeons, Companions, page column).
- My hub = **To do**: rules changed, events to answer, next event, reserves left to pick (only while some are
  left), week to fill in. No feathers card (it copied My feathers in the same column).
- Encyclopedia > Pets renamed **Companions** (key `pets` kept); column 1 = Beasts, Beast training, Demons (Kawa's
  names). Class quests tab kept (shaman totems, druid quests to come there). Drill-down: Column 1 = W.IconColumn (Hunter pets, Hunter pet skills, Warlock demons, linked
  to the page column), column 2 = one scrolling column of nav-size buttons in a dark panel (search above it for
  skills), gold thread col 1 -> picked row while in view, gold card. The 2-column CardGrid is gone.
- One column gap `W.COL_GAP` = 20 everywhere (menu card -> page column -> page -> columns -> card);
  `Window.THREAD_GAP` = 16 (+4 px menu-card inset), `PAGE_INSET.x` = 20, first page columns at x = 0. Was 24/10/
  12-26 mixed (Kawa).
- Search boxes and filter rows in small cards (`W.InCard`): Guild recipes (search + filters card above the list,
  Kawa), Spells, Companions, Raids/Dungeons, Friends of the guild, Banlist, Master loot, Loot "other item" row;
  My availability brushes/note/Save bar and the News editor are cards. Audit fails on a text box outside a card
  (Officer tools exempt for now) and on a column gap other than W.COL_GAP.
- Not built: Spells split by talent tree. The shared spell record (`book`) has no tree; adding one changes the
  shared format (schema field + migration), about 1-2 h. Kawa declined ("too much work for something useless").

## D92. My availability merged into My hub (Kawa 2026-12-14, 0.25.0)

- Kawa: "my availability and my hub should be the same thing", availability first, then the events I signed up for.
- My hub = one scroll: availability card (UI/Pages/Availability.lua now exposes `ns.AvailabilityView`
  {Build, Show, WIDTH, HEIGHT} and registers no page), MY EVENTS card (`NewsView.MyEvents`, yes/maybe, upcoming,
  max 8, icon = Calendar's `ns.CalendarIcon`), then To do cards. NEXT EVENT and FILL IN YOUR WEEK cards dropped
  (both are now on the same page).
- `Window.MOVED["character/availability"] = "character/hub"`; the gold "fill your week" dot moved to My hub.

## D93. Encyclopedia > Disenchanting (Kawa 2026-12-15, 0.26.0)

- Kawa: "gather stats about disenchantment drops by level, armor type, slot, green, blue... the most accurate and
  up-to-date data in a nice menu with the new graphical rules, maybe in guide".
- Facts (research 2026-12-15, project file knowledge/professions/disenchanting-forever.md): the result depends on
  quality, ITEM level (not required level) and, for greens, armor vs weapon. Armor type and slot change nothing;
  any Enchanting skill can disenchant. Tables = original game, confirmed for Forever by forevermastery.com (reads
  the 1.60.1 ItemDisenchantLoot table), wow-professions.com and forevergoldcraft.com. Item ids checked in the
  ATT Forever item db. Chances are server-side averages (not read from the game).
- Page: Encyclopedia > Disenchanting (UI/Pages/Disenchant.lua), drill-down: column 1 Green armor / Green weapons /
  Blue items / Purple items / Good to know, column 2 item level brackets (icon = main material), gold thread to one
  gold card: chance bars (inline WHITE8X8 textures, fixed total width), item links, average per 10 items, every
  bracket of the quality with the picked one in gold. Data/Disenchant.lua, Modules/Disenchant.lua
  (`DE.ForItem(quality, classID, itemLevel)` ready for a tooltip line later; not built).
- Forever notes shown: Disenchant lives in the Professions window (K); Arcane Salvager (Enchanting 140 camp item,
  bonus not published); green weapons ilvl 21-30 may give Greater Magic Essence (player reports, shown as a note,
  not in the table).


## D94. v0.27.0: friends of the guild, weekly events, loot (Kawa 2026-12-15)
- **Home guild lock**: `Guild.IsHome(name)` compares with `ns.Brand.guild` ("Angry Owl"). In any other guild
  the add-on behaves as guildless (`Guild.other`): friend panel only, no sync, no invites (`ginv` only from a
  member of the home guild, only received outside it).
- **Events per character**: `g.evc[charKey]` instead of the account-wide `g.events` (that list was published by
  every character of the account = double events). Build dedupes same player + same id, newest record wins;
  answers/reserves to the other copy count via `Events._alias`.
- **Weekly answers**: rsvp entries `key#weekStart` for one week; `a = true` = every week (standing). Default =
  this week only. Reserves the same (`key#weekStart`, else the carried base list).
- **Friends' events**: in the member's `gst` record (`e`, max 3 per friend, `u` = last change, newest copy wins);
  raids only when the officers list the friend in Rules `tf` (Guild > Friends of the guild > Trusted friend).
  Friends' applications in `gst.ap` (300 chars) -> Officers > Inbox. Recruitment text = Announcements message
  whose name contains "recruit" (sent as `gev.ra`).
- **Master loot**: `ML.Announce(d)` = one click: SR -> reservers roll; nobody -> "free" OS roll /roll 100 for
  everyone; HR -> announce only. `ML.OtherTools()` lists Gargul/RCLootCouncil/... to warn (never acts by itself).
- **Main** is an optional tag (Store.Account().main, nil allowed).
- "Raid leading" group name/place unchanged (Kawa still deciding).

## D95. Encyclopedia > Quest bags + one Work in progress icon (Kawa 2026-12-15, 0.29.0)
- **Quest bags** (key `bags`): every quest reward bag of 12+ slots on Forever (Data/QuestBags.lua, 12 entries:
  general bags, warlock soul bags, hunter quivers). Slots from Wowhead Forever + Metaforge (Forever made many
  quest bags bigger than Classic); quests from ATT's Forever db. Column of bags (count = slots) + gold card,
  your faction's steps first. Supply Bag flagged unconfirmed on Forever. Notes: knowledge/items/quest-bags-forever.md.
- **Work in progress**: one wrench icon `W.WIP_ICON` everywhere (docs/UI.md 8): `AddPage{ wip = true }`,
  IconColumn item `wip = true`, `W.WorkInProgress(parent, text)` card, `W.WipIcon(size)` inline.
  Used by Encyclopedia > Useful items and Companions > Vanity pets (researched, built later:
  knowledge/items/useful-items-forever.md, vanity-pets-forever.md), My feathers and Rewards cards.
- Kawa released v0.28.0 on the 0.27.0 code; this work is released as v0.29.0 by Claude (Kawa's go, asleep).

## D96. Kill on sight back, Recruitment in Home (Kawa 2026-12-15, 0.29.0)
- Kill on sight un-parked (was D87): page `guild/kos` in Guild > People after Banlist (`pvp/kos` maps to it),
  enemy right-click entry, `/nest kos [Name]`, alert toggle in My settings.
- Recruitment moved to Guild > Home after Charter.

## D97. v0.29.0-0.30.0 batch (Kawa 2026-12-16)
- Events: optional minimum level (`lv` in evt / edits / friends' events / gev, Events.MAX_LEVEL 60). Too-low
  characters can't answer Yes/Maybe; a too-low answer from an older version is listed with the no's.
- Friend application per character (Guests.State().aps[charKey]); the old account-wide `ap` is dropped.
- Friends of the guild use the main window: section `friend` (UI/GuestView.lua pages), Window.GUEST_SECTIONS =
  friend + encyclopedia; Window.Gate = friend/rules while the friends' rules wait. The old separate panel is gone.
- W.CopyWindow: one solid DIALOG window on UIParent, sized to the text.
- Settings window.open = last | min | max. share.gold default false, reset once (share.goldOptIn).
- Paused by Kawa: Warning list (see project memory). Parked research: distance to guildmates, guild tax
  (project file knowledge/management/addon/research-distance-and-guild-tax.md).
- No dev builds unless Kawa asks: ci.yml dev-build runs on workflow_dispatch only.

## D98. Save buttons, calendar day click, friends' calendar and week (Kawa 2026-12-17, 0.31.0)
- Replaces the D64 saving rule: NOTHING saves on a click. Picks (answer, role, character, every week, MS/OS,
  tags, settings, friend specs) are a draft; one gold Save button sends them, with a "Not saved yet" / "Saved"
  line. Drafts survive redraws. Typed forms keep their Save/Post button. Exception kept: My notepad.
- Calendar: a day click selects that day's first event (not cancelled first); list and month use
  Events.Week copies (own answers per week). ns.CalendarMonth(parent, onDay, src) takes a data source
  (friends use it with their gev events).
- Friends: section order friend before encyclopedia. Availability: gq.av (grid) -> gst v (newest u) ->
  Availability.All() adds friends (name "(friend)", not exported); gev.av = guild counts per hour (base 36).
- Friend sync stays pull-only (login +20 s, every 15 min, window open, after each Save). Members answer a
  question that came within HOST_GAP later instead of dropping it; friends wait instead of asking twice within
  11 s; friends keep 12 contacts (Guests.KNOWN_MAX); members name online add-on users after officers.
- Guild > Roster: level-60 summary card above the player card (PlayerView.Recap, Players.Recap). char record
  field `sp` = { t tree 1-3, n name, r role } read by Characters.ReadSpec (classic GetTalentTabInfo, both
  return shapes, else GetSpecialization + GetSpecializationInfo name/role). Checked 2026-12-17 on warcraft.wiki.gg's
  Forever API list (Module:Wowapi/data/patch/forever/function): 1.60.1 has GetSpecialization,
  GetSpecializationInfo, GetSpecializationRole, and NOT GetTalentTabInfo/GetNumTalentTabs, so the
  GetSpecialization path is the one used; not yet seen working in game). Tree -> role: Characters.TREE_ROLE
  (Feral = tank). Characters without `sp` count as "not known yet".

## D99. Out-of-date warning window (Kawa 2026-12-17, 0.32.0)
- Kawa: members must know their add-on is not up to date: a big window at login and when opening the add-on,
  "go to CurseForge, then /reload".
- `Players.NewerVersion()` compares my version with the versions in confirmed members' `char` records, and for
  friends with `gev.vr` (version of the member who answered; optional field, old clients ignore it).
- Only releases count (`Players.IsRelease`: no `-devN`/`-betaN` suffix), so a test build never asks anyone to update.
- The window (`Window.ShowOutdated`) opens once per newer version at login (out of combat) and on each window
  open while still out of date. Chat line stays too. Nothing is sent to chat.

## D100. Encyclopedia > Camping (Kawa 2026-12-17, 0.32.0)
- Kawa: a campfire guide, "very important"; a raid-manager camp tool may come later (not built).
- Page key `camping`, order 52 (after Professions). Column: How camping works, Campfires, then the 12 professions
  (same order and icons as Professions). Gold thread to a GuideReader.Stack of gold cards, one per tier.
- Data/Camping.lua: item ids and blueprint sources from ATT Forever (MIT, commit a34aafe); drop chances from Wowhead
  Forever item pages (player-reported, 2026-12-17); buffs at level 60 and materials cross-checked with 4 Forever guides.
  Research: project file knowledge/data/professions/camping-forever.md.
- Not confirmed and shown as such: Rock Garden buff bug, Arcane Salvager bonus, Cookie's Feast value, whether Camp
  Benefits survive zoning into a raid. Visuals unverified in game.

## D101. Guild Discord links (Kawa 2026-12-17, 0.32.0)
- Officers set two Discord invite links in Officers > Officer tools, one Save button: `dc` (members) and `df`
  (friends of the guild; Kawa: the links are not the same). Stored in the `rules` record (optional fields).
- Members: card at the top of My hub. Friends: card on their Connection page; the link travels in `gev.dc`,
  filled from `df` only, so friends never see the members' link. A 0.32.0+ answer without it removes it.
- Only Discord invite links are accepted (discord.gg / discord.com/invite), stored as https://discord.gg/code.
- An add-on cannot open a web page: "Copy the link" opens the copy box with the link selected.
- Officers on 0.31.0 or older who edit Officer tools drop the links (their client does not know the fields):
  officers should update first.

## D102. Specs picked by hand on My characters (Kawa 2026-12-17, 0.32.0)
- Kawa: "people can simply choose 1 or 2 spec for every character... manual, 2 seconds, no communication".
- My characters > Specs card: 3 tree buttons, 1 or 2 picks (first = main spec, oldest pick drops), Save my specs.
- Stored per account in `charSpecs[key]`, shared in the `char` record as `cs` (key -> trees) for every character
  of the account, like tags (`ct`). Players.ManualSpecs reads the newest linked record.
- Roster summary: hand-picked main spec first (role from Characters.TREE_ROLE), else the read talents (`sp`, D98).
  A small exception to D29 (members do almost nothing): Kawa asked for it, and it is optional.


## D103. Encyclopedia menu in four labelled parts (Kawa 2026-12-17, 0.33.0)
- The Encyclopedia page column uses the gold group labels (D87), in this order:
  1. **Changes & classes**: Changelog, Spells, Macros, Companions.
  2. **Dungeons & raids**: Dungeons, Raids.
  3. **Craft**: Professions, Disenchanting, Camping.
  4. **Quests & items**: Class quests, Quest bags, Useful items (still paused, WIP icon).
- Encyclopedia now opens on Changelog (first page).

## D104. Talents tab in the player view (Kawa 2026-12-17, 0.33.0)
- Kawa: a 5th button "Talents" next to Summary / Professions / Economy / Gear; for now it shows the (dual) specs,
  more later.
- Shows Specs (hand-picked, D102, else read talents) and Talent points per tree from `char.sp.p` ("5/46/0",
  optional field, 0.33.0 on), with short tree names (Characters.TREE_SHORT).

## D105. One Discord card with both links on My hub (Kawa 2026-12-17, 0.33.0)
- Replaces the members-only card of D101 on My hub: one "GUILD DISCORD" card, a sentence under the title "To invite a
  friend to the Discord, give them the Friends of the guild link.", line 1 "Guild members (don't share)", line 2 "Friends of the guild", each line
  with its own Copy the link; a line without a link says "Not set yet". Friends still get only `df`.

## D106. Guild farm marks on mobs and in bags (Kawa 2026-12-18, 0.34.0)
- Kawa: a guild member looking at a mob that drops an item from the guild farm list sees a symbol and a phrase;
  a wanted item in the bags gets a golden halo.
- Wanted = an open Farm goal (not closed, `have < want`). `Modules/FarmMarks.lua` builds item -> goal and
  npc -> wanted items on `Farm.Changed`; read only, nothing shared, nothing to chat.
- Mob -> item data: `Data/Drops.lua` (item -> NPC ids, ~5,000 items, ~170 KB) from AllTheThings' Forever database
  (MIT) by `tools/gen_drops.py`: `cr`/`crs`/`creatureID` fields and items inside `n(npc)` / `e(boss)` headers,
  minus sold, quest, chest and vendor items. Items with more than 40 named mobs are dropped as too vague.
- Symbol (Kawa): the stamp's inner disc, owl + 2 inner gold rings, no lettering (`Media/Mark.tga`, 128 px, cut from
  `Seal.tga`). Kawa then suggested ring text "GUILD TARGET" around it: unreadable at 28 px on a name plate, so the
  words are a gold font string next to the stamp instead.
- Where: mob tooltip line (TooltipDataProcessor Unit, GUID from tooltip data), stamp + "Guild target" on the name
  plate (skipped when the plate is forbidden: dungeons and raids), one toast per mob kind per session on target,
  gold halo (`UI-ActionButton-Border`, ADD) + stamp on default bag and bank slots (classic `ContainerFrame_Update`
  and retail `UpdateItems` both hooked, plus BAG_UPDATE_DELAYED); item tooltip "The guild wants this: x / y".
- Setting `farmMarks` (default on) in My settings > Interface. Unverified in game.

## D107. Roster summary redraw and small-window fixes (Kawa 2026-12-18, 0.35.0)
- Level 60 summary: full page width above the list and the player card (9 class cards need the room; it was only
  as wide as the player card). Each class = a small gold card: class icon, name, total; then 3 rows: spec icon
  (C_SpecializationInfo icon for that class when the game gives one, else a fixed spell icon per tree), short
  name (hidden under 84 px), count. Counts by tree index (`Players.Recap` `trees`), tooltips list the players.
  Kawa decided against a class -> spec drill-down column.
- Page column (Window): a ScrollFrame, mouse wheel, when the buttons are taller than the window; the gold thread
  is redrawn after a scroll (Window.Relink) and stops at the menu button when the picked page is scrolled away.
- Player card: pairsGrid boxes are at most 290 px and shrink with the card (2 per row).
- Not done: sizing the player card to its content (it fills the height under the summary).

## D108. Encyclopedia > Reputation (Kawa 2026-12-18, 0.36.0)
- Kawa's ask: a general reputation farming guide, "one general rule, then the exceptions".
- Kawa's rule of thumb was "mobs give reputation up to Revered". Checked on Forever guides: the limit depends on the
  faction (Watchers trash and Bloodsail pirates Friendly, Cenarion cultists and outdoor Argent Dawn undead Honored,
  Timbermaw furbolgs and Stratholme/Scholomance trash Revered). The page says so and lists the factions.
- Page = Camping pattern: IconColumn (How reputation works + 7 factions, tip = their kill limit) + gold thread +
  GuideReader cards. Data/Reputation.lua. Group "Quests & items", before Useful items (WIP).
- Research notes: project knowledge/factions/reputation-farming.md. Unverified in game.

## D109. Calendar month: icons only, gold aura on the open event (Kawa 2026-12-18, 0.36.0)
- Day cells show only event icons (14-34 px, side by side, wrapping, "+N" past what fits, 8 at most); names hid
  the next icon. Each icon is a button: hover = a small tooltip at the cursor with the event's short name
  (instance name, else the title); click = that event opens (ui.pickDay(day, ev); friends: friendPickDay(day, ev)).
- The list row of the event open on the right has a gold aura (bronze fill, bright gold border).

## D110. Calendar day cells: sizes and one tooltip (Kawa 2026-12-19, 0.37.0)
- Month height 68 % of the left side (was 60 %): taller days. Icons keep their size (up to 34 px, Kawa liked it).
- At most 3 icons per day, side by side on one line, centred, never overlapping; smaller only when 3 do not fit
  the day's width; a 4th and more: "+N" at the bottom right (Kawa: 3 at most).
- Placement fix: icons are placed from the cell's real size (GetWidth/GetHeight, not the size computed before the
  window settled), anchored to the cell's centre, and placed again on each cell OnSizeChanged. They are centred in
  the whole day, pushed down only to clear the day number (they sat low and spilled over at the minimum height).
- The day cell has no tooltip any more (it repeated the list below); only the event icons have one (the name).
- Checked: an event on a next-month day shown in the grid opens on a click (icon or day), test in tests/ui.lua.

## D112. Officers hard reserve raid items (Kawa 2026-12-19, 0.39.0)
- Kawa: "an officer can HR items inside a raid". Before, only the event's organiser saw the HR buttons.
- Now the organiser **and every officer** (`Events.CanEdit`) get the HR buttons, the soft reserve count and the
  Other item HR box on My panel > My loot & reserves, for any raid, dungeon or farm event. An officer's change is
  an officer edit (`Events.Edit`, record `ed`, fields `ins`/`sr`/`hr`; newest wins), so old clients see it too.
- HR stays editable while reserves are locked (the lock stops members' reserves; officers decide HR during the raid).
- Save rule (Kawa 2026-12-17): HR clicks and Off/1/2/3 fill a draft per event; **Save loot rules** sends them;
  rows show "not saved yet"; leaving the page with a draft shows a card. Save HR as default waits for the save.
- Calendar shows **Set up loot reserves** to officers on any raid/dungeon/farm event.
- A soft reserve on an item that becomes HR is dropped (Reserves.Clean): the player gets the slot back (while
  locked they cannot pick another).
- Tests: run.lua (officer HR on a member's raid, refused for members, while locked), ui.lua (HR click not sent
  before Save loot rules).

## D113. Wiped files never erase my events for the guild (bug, Kawa 2026-12-19, 0.39.0)
- Kawa deleted the add-on's files; at the next login `guildData()` treated the missing per-character list as the
  "old account list" migration (D101-era, 2026-12-15) and published an EMPTY `evt` record 5 s after login. Its
  revision is the server time, so every guildmate replaced the GM's events with nothing (and later logins synced it).
- Fix (Modules/Events.lua): the migration publish only happens for a real non-empty old list; a new local list
  (u = 0) first takes back the copy of my own `evt` / `rsvp` record when Replica holds one (only from me or an
  officer who vouches, 0.20.0 security rule), also later through `Replica.OnRestore`.
- Limit: with no other officer online, the GM's own events are not given back (members' copies are refused for my
  own records by design), but they stay intact for the guild until the GM posts or edits an event.
- Availability was already safe (no publish while u = 0); reserves have OnRestore since D51.
- Test: run.lua "files wiped" (fails on the old code: 3 checks).
- Same day: `Replica.FIRST` orders the inventory requests after a hello (rules, evt, rsvp, gst, char, sr, hrd, avail,
  news, charter first): each peer answers in the order asked at ~1 frame / 1.1 s, so a full resync (several
  minutes with a big guild) shows events early instead of last.

## D114. Class recruitment: officers open or lock each spec (Kawa 2026-12-21, 0.40.0)
- Kawa: officers get a panel with every class and each spec; clicking a spec's icon activates it for recruitment;
  friends of the guild see on their application page what the guild recruits and what is locked.
- Officers › Class recruitment (UI/Pages/RecruitClasses.lua, officers only): 9 small gold class cards (same look as
  the roster's class summary), 3 talent trees each (icon, short name, green tick = open / padlock = locked). Click a
  tree, or a class for its 3 trees; Open all / Lock all; explicit **Save** (Kawa's Save rule, 2026-12-17).
- Data (Modules/Recruitment.lua): officer record `rcls` = { u, o = open specs "WARRIOR1".."DRUID3" } (class token +
  classic tree 1-3, Characters.TREE_NAMES order); newest officer record wins; CONFIRMED_ONLY. Unknown codes dropped
  (40 accepted, 27 written). Export section `recruitment` (open class/spec list, saved_at, saved_by).
- Friends: optional `gev.rc` = { u, o } sent only once an officer saved; the friend keeps the last one (cleared on a
  guild change). Friend of the guild › Recruitment shows it with the shared widget UI/RecruitGrid.lua (read only);
  before any officer saves, the card says the officers have not picked the classes yet.
- Classes: the 9 classic classes and talent trees (Forever 1.60.1 talents per tree via C_SpecializationInfo, see
  Characters.ReadSpec). Members' Guild › Recruitment (officer roles) is unchanged.

## D115. Hyjal Summit guide refresh + positions drawings (Kawa 2026-12-21, 0.40.0)
- Kawa raids Hyjal (20) on Dec 21 and asked for more accurate info on the whole raid, a boss route, and small
  schematics in raid guides.
- Data/Guides.lua Hyjal: instance text = verified layout (3 wings + Rootspire after all 9) and a suggested route;
  WINGS card lists each wing's bosses; tips = group (4 tank-capable players, 5 healers, kick rotation),
  resistances, dangerous trash. Each boss text now opens with DO THIS (4 Pareto lines) and LAST CHANGES (the
  NOW line), then the old FIGHT DATA / TACTICS, corrected with ConquestCapped (18-20 Dec): Heaven's Wrath,
  Ancient of Decay data, Gloomlurker lake reset + 30 yd Wail, Gharalis pearls/phases/water, Kathris starts ~40%,
  Anara Cascade/Bulwark/Singularity, Council shared health (CC), Nythus talk to start.
- Positions drawings: boss field `map` (Guides.Build copies it) -> GuideReader POSITIONS card under the head box
  with the texture Media/Maps/<map>.tga (512x512, 24-bit uncompressed, drawing in the top 512x356, cropped by
  SetTexCoord; shown at most 512 px wide). Source SVGs docs/raids/maps/, made by tools/make_raid_maps.py (Node +
  Playwright render, PIL). Our own drawings (no Blizzard map art). 13 textures ~10 MB on disk (zip compresses).
  Tests: every `map` has its file, all 13 Hyjal bosses have one; UI test opens Bandalar and finds the texture.
- Unverified in game: the texture shows (24-bit TGA; existing add-on textures are 32-bit).

## D116. Kill on sight: reasons, red stamp, wiped list fix (Kawa 2026-12-21, 0.40.0)
- Reasons: entry field `k` (S.Tag, optional) = lowkill / camp / sneak / other (Kos.REASONS); "other" needs the note.
  The page asks for a reason (4 buttons, the note box only for Other); `/nest kos` still adds without one. Old
  versions ignore `k` and show the note only. Export `kos.added[].reason`.
- Red stamp: UI/FarmMarks.lua draws Media/Mark desaturated + red + "Kill on sight" over the name plate of a player on
  the list (Kos.EntryOfUnit); forbidden plates (instances) untouched; follows the alert setting.
- Vanished name (Kawa's report): the list is per account; after a SavedVariables wipe the next Add published a list
  without the old names, which replaced the member's record for everyone. Now `Replica.OnRestore("kos")` takes my own
  list back first (test fails on the old code). Other possible causes, not bugs: the adder withdrew it, an officer
  cleared it, or (rare) a player with 2 game accounts whose newer record lacks the name.

## D117. Menu "My panel" -> "My hub", page "My hub" -> "My agenda" (Kawa 2026-12-21, 0.40.0)
- Left menu: title My hub, icon INV_Misc_Rune_01 (hearthstone). Page key `hub` unchanged, title My agenda, icon
  INV_Misc_Book_08 (exists: warcraft.wiki.gg file page). Every text and doc reference renamed.

## D118. Edit the guild news (Kawa 2026-12-21, 0.40.0)
- Guild > News > Edit this news (officers, when a post exists): editor filled, button Save the changes.
  `News.Post(title, text, true)` keeps the post's `u` (so nobody gets it as unread again) and sets `e` = edited at;
  News.Get picks the newest u, then the newest e. "Edited ... ago" under the post.

## D119. Kill on sight warning: same zone only, sound toggle (Kawa 2026-12-21, 0.40.0)
- Kawa: everyone on the map heard the warning. `kosseen` still goes to the whole guild (the page lists sightings),
  but the receiver prints and plays the sound only when `Kos.SameZone(z)`: the zone part of the sender's place
  ("Zone, Subzone") equals my GetZoneText(). Unknown place: silent. The spotter keeps the full alert.
- Setting `kosSound` (default on): My settings > Interface > "Kill on sight: warning sound" (Save settings).

## D120. Guild > Market (Kawa 2026-12-21, 0.41.0)
- Kawa: a page next to Orders where members offer items; shift-click the item into the box, Save, it shows in a
  list of available items, others ask the owner. Guild tax (Guild Coffers features) parked.
- Modules/Market.lua + UI/Pages/Market.lua (group Craft, order 32.5). Records: `mkt` (my offers, per character,
  20 open, 30 days: item id `i`, random suffix `s` so "of the Bear" survives, qty `q`, note `t`) and `mktask`
  (my asks: map "owner#n" -> at). Both restore after lost SavedVariables (D51). Ask = a record + a chat-frame line
  for the owner (setting `orderAlerts`); nothing goes to chat by itself, Whisper is a button. The hand-over is in
  game (mail/trade); the owner clicks Remove. Export section `market` (contract updated).
- Shift-click: hooks ChatEdit_InsertLink AND ChatFrameUtil.InsertLink (newer clients may call only the latter);
  drop on the box works too. Unverified in game.

## D121. Events and sign-ups between the game and Discord (Kawa 2026-12-22, 0.42.0)
- Kawa: members sign up in game or on Discord, both lists the same. No Windows app now (a companion may come later):
  after a Discord sign-up the bot shows the member one line to paste in the Discord channel linked to the guild.
- Discord to game: every add-on reads the line (`CHAT_MSG_GUILD_DISCORD`), waits 1 to 10 s, and the first one shares it
  (record `dsc`). Lines written while nobody was in game: the channel's history (C_Club stream type Discord) at login.
- Game to Discord: a click on Save my answer, Post, Save the changes, Cancel or Restore also writes a line in the channel.
  Off until an officer ticks it in Officer tools (rules field `dl`): useless before the guild's bot runs.
- Trust: the game hides who wrote a Discord message, so a line can name another player. Accepted: answers show
  "on Discord", a newer answer in game replaces them, and a line never changes an event posted in game.
- The add-on hides the lines from the chat window. `/nest discord` tells what was read, `/nest discord <words>` writes there.
- Verified by Kawa on Forever (2026-12-22, /run lines): an add-on reads Discord messages live and in the channel's
  history, and writes in the channel on a click (shown on Discord under the player's Discord name).
- Unverified: messages sent while no guild member was in game, players without a linked Battle.net account.

## D122. A raid over 2 days: Part 1 and Part 2 (Kawa 2026-12-23, 0.43.0)
- Kawa: Hyjal Summit takes 6 to 8 hours at first, so 2 days; posting the raid twice confused members.
- Calendar form, raids only: tick **Over 2 days**, pick Part 2's day (1 to 6 days later, same hour). One Post makes two
  linked events of the same author: fields `pr` (part 1 / 2) and `pk` (the other part's id), titles ending in
  " - Part 1" / " - Part 2". The organiser can also tick it in Edit event; sign-ups already given stay on Part 1.
- Two events, not one with two dates: each part has its own sign-up list and attendance, older versions and the Discord
  bot show both without any change (their titles say the part; there, each part is answered on its own).
- Event card: a Part 1 / Part 2 row and the tick **I come to both parts: same answer** (on by default, sent by Save my
  answer). Edit and Cancel act on the part shown. When Part 1 is over, Part 2 stands alone.
- Shared by both parts: instance, soft and hard reserves, the lock (first pull of Part 1), and a player's reserves
  (`Reserves.Set` writes both, except to a part they don't come to). Friends of the guild answer and reserve per part.
- Weekly: `Events.OtherPart(ev, at)` pairs the parts of the same week.
- The form is now in a scroll area (mouse wheel) for the smallest window.
- Unverified in game: the look of the new rows, the scroll.

## D123. Craft cooldowns wrong after a computer restart (Kawa 2026-12-23, 0.43.0)
- The game gives a cooldown's start on the computer's uptime clock (`GetTime`). A 2 to 4 day craft cooldown started
  before a restart is older than that clock; its 32-bit milliseconds wrap, so the start reads about 49.7 days ahead (or
  negative). We then showed about 49 days too much, or Ready. TOG Profession Master handles the same case.
- `Professions.lua` leftOf takes the wrap off; `CooldownsOf` also corrects times shared by older versions.
- Likely cause of Kawa's report, not confirmed: what the screen showed is not known yet.

## D124. More sign-ups than seats, the raid leader picks (Kawa 2026-12-23, 0.43.0)
- Kawa: 15 players may apply for a raid of 10; the leader chooses at the end. Signing up was never refused when full, but
  nobody could tell who comes.
- Raids: button **Pick who comes** (organiser, officers) on the event card opens a list of those who signed up (Maybe
  too), by role; click = tick, at most the group size; **Save the picks** sends. Nothing is sent before.
- Everyone sees it: "You are picked" / "In reserve" (event card, list, My agenda, one alert per change), names marked in
  the sign-up list, "10 / 10 picked". Friends of the guild too (`gev`: `pn`, `me`, `p[].k`).
- After the picks: a new sign-up is in reserve, a picked player who answers Can't leaves a free seat. No automatic
  replacement: the leader chooses.
- Players in reserve: their soft reserves do not count (no roll, no feather for a lost one) until they are picked.
  Attendance starts with them marked absent.
- Record `pick` (Modules/Picks.lua), one per raid night, `CONFIRMED_ONLY`; 2-day raids have picks per part (tick **Same
  players for Part 2**), weekly raids per week.
- It holds a **list of teams** (one unnamed team written today), so several rosters on one raid can come later without a
  new format. Rosters themselves: not decided, not built.
- Not on Discord: the bot does not know the picks; sign-up lines are unchanged. Unverified in game: the look.

## D125. Sign up as Bench (Kawa 2026-12-23, 0.43.0)
- Kawa: next to I'm in, Maybe and Can't, a player can apply "as a reserve". Word on screen: **Bench** ("reserve" already
  means soft reserves, and "In reserve" = not picked). For members and friends of the guild.
- Not counted as going; listed after the Maybes, "on the bench", also in Pick who comes. Not picked automatically.
- Sent as `maybe` + the optional mark `b` (`Events.Choice`, `Events.CHOICES`): a new status word would make the player
  disappear for older versions, which show Maybe instead. Discord also shows Maybe (its format has three answers).

## D126. Crafting orders: a big panel at opening, and My orders on My agenda (Kawa 2026-12-23, 0.43.0)
- Kawa: crafters see a panel like the guild news the first time they open the add-on after an order they can make; one
  panel sums up all waiting orders. After the news (one cover at a time), never over the first-open steps or for friends.
- Opens when at least one waiting order is new to this account (`ordersSeen`, `<order key>@<time>`); lists every waiting
  one: who, item link, quantity, note, **Whisper**, **I'll make it**. Close marks them seen. Off with "orderAlerts".
- Taken, closed and one's own orders (any character) do not count.
- My agenda: card MY ORDERS, two short lists: I ORDERED (with status) and I CAN MAKE (waiting, or taken by me).

## D127. Teams made by the officers (Kawa 2026-12-23, 0.44.0)
- Kawa: soon 2 or 3 groups of 10 for the same raid, and the same need in PvP and RP. Officers build teams with a free name
  and a type (PvE, PvP, RP), optional usual days and hours, players and a few reserves. **Guild > Teams**, one **Save the
  team** button; deleting needs two clicks.
- A character is in one team of each type at most.
- Event form: **Team** = Everyone or one team. The team's players who sign up get the seats first, in the team's order;
  the others can still sign up and are in reserve. **Pick who comes** starts with these seats ticked, and saved picks
  always win.
- My team's events come first. Another team's events are greyed, never hidden: a player can offer to fill in.
- Tags stay separate: they only sort the candidates when building a team.
- Record `team` (Modules/Teams.lua), `CONFIRMED_ONLY`; event field `tm` (optional). If an officer steps down, another
  officer's client republishes their teams. The bot export has `teams` and `team_id`; the Discord lines do not change.
- Members on 0.43.0 see and answer the event as one open to everyone; the leader's picks reach them.
- An older version passes an event on without `tm`, and the hello digest only compares revisions. So an event that came
  through someone else is read once more from its author when they are online (`Replica.FIRST_HAND`), and unconfirmed
  copies of officers' records are confirmed when their author or an officer says hello.
- Unverified in game: the look of the page and of the greyed events.

## D128. The main button is always visible (Kawa 2026-12-23, 0.45.0)
- Kawa: "The save button is hidden. We have to scroll inside the card." Members must never look for Save. Rule for every
  page, at every window size: docs/UI.md §4b rule 8.
- Calendar: **Post** and **Cancel** sit in a bar at the bottom of the form; the fields scroll above it. The organiser's
  buttons on the event card go two by two.
- My characters: one **Save my character** for tags, specs and nickname, in a bar under the cards (was three buttons).
  Officer tools: one **Save all changes**, same bar; "who may post" now waits for it too (was applied on click).
- My agenda and the friends' Availability: Save is above the week. Recruitment: the Apply card comes right after the
  first card. Friends' Events: month and list on the left, the event on the right, full height, like the Calendar.
- `tests/layout.lua` opens every page and form as an officer, a member and a friend, at 1120 x 620 and 1690 x 885, and
  fails when a gold button is cut, covered or outside its card. Text widths are estimated: the real game stays the judge.

## D129. Most viewed pages (Kawa 2026-12-23, 0.45.0)
- Kawa: see what people look at, without making the add-on heavy. **Officers > Most viewed**: one row per page, most viewed
  first, with views and number of players. Guild totals only, never a name. Pages nobody opened are listed last.
- Uses the counts of D48 (record `use`); nothing new is counted or sent. Each Encyclopedia topic is its own page, so guides
  are told apart by topic (Raids, Macros...), not by boss: that would make every player's record much longer.
- 41 pages today, all in one record; the limit is 64. Friends of the guild are not counted.
- Opening the page already on screen again does not count. My agenda opens first, so it has many views by itself.

## D130. Encyclopedia > Game mechanics (Kawa 2026-12-23, 0.45.0)
- Kawa: one page on how stats and combat work (stats per class, armor, resistance with a graph, hit, defense cap, crushing
  blows, piercing), visual and easy to read, placed before Spells. Old Classic numbers are fine when labelled as old.
- Page key `mechanics`, order 1.5 (the Encyclopedia still opens on Changelog). Column 1 = 8 subjects; Stats by class adds a
  class column, opened on the player's class. Data/Mechanics.lua (formulas), UI/Pages/Mechanics.lua, `W.Graph` (UI/Graph.lua).
- **Resistance is not linear on Forever**: players' logs fit r / (r + 8 x level + 19), levels 20 to 50; level 60 is worked out.
  The client's character sheet still uses the original line (75 % at 5 x level). The graph shows both. When someone measures
  level 60 raid bosses, update `M.Resist` and the "How sure is this" card.
- A number without a Forever source ends with the wrench and "old Classic data" (`old()`): remove it only with a source.
- "You, right now" reads UnitArmor and UnitResistance out of combat only; the card is absent when the game gives nothing.
- Research and sources: project file knowledge/data/mechanics/game-mechanics.md. Unverified in game: the look of the graphs.

## D131. My guild tax (Kawa 2026-12-23, 0.46.0)
- Kawa: a voluntary guild tax to pay for guild bank pages, missing recipes, herbs for consumables, later big crafts. 5 % to
  start. Members pick their percentage; officers tick which income sources count (all on by default) and can rewrite the text.
- **My hub > My guild tax**: the presentation, my choice, the last 7 days (income counted, tax, due), total due, income and
  spending. **Officers > Guild tax**: recommended percentage, sources, presentation text, who takes part and what they paid.
- Sources: looted coins, quest rewards, vendor sales, auction sales, player trades. **Never counted**: player mail (Kawa), auction
  deposits given back, outbid refunds, guild bank withdrawals, gold of unknown origin (shown as Other).
- An auction sale is told by the invoice of its mail (`GetInboxInvoiceInfo`, "seller"; else the subject). Counted: the gold
  received less the returned deposit, so the price less the auction cut. Every money mail is listed before it is opened and
  counted once, when its gold arrives: take-all add-ons are safe, even when several mails arrive as one sum.
- A payment settles the oldest day first; days older than 7 stay in the total as one line. A new percentage only counts for
  later income. "Not for now" clears what is due. One bill for all the characters of the account in the guild.
- Paying: **Pay now** at the guild bank (`DepositGuildBankMoney`). Automatic payment is a tick, off by default, from 1 gold due.
  "Gold always kept on me" is never touched. A deposit by hand counts too. A refused deposit gives no error, so it only counts
  when the gold leaves.
- Shared (record `gtax`, one per character): percentage, paid per month and in total, last payment. Income and spending never
  leave the player's PC. The paid amounts are what each add-on reports; the guild bank's own log is the proof.
- Rules field `tx`. An officer on an older version who saves Officer tools removes it: back to the defaults.
- Known limits: a trade with one's own second account counts as a trade; a deposit above what is due is a gift, not a credit.
- Gold tracking adapted from Guild Coffers (MIT, notice in LICENSE). Never hook a guild bank function: its author found that
  the game then ignores add-on deposits.
- Unverified in game: the payment, the sale invoice, the look of both pages.

## D132. Officers > Inbox with conversations (Kawa 2026-12-23, 0.46.0)
- Kawa: make the inbox up to date graphically, "click and have the private message thread with that person"; all officers
  see it. Left: one row per person (class, what they sent, "Answered by", gold dot). Right: what they sent and the
  conversation in bubbles, the answer box and Send always visible.
- Checked in Blizzard's API documentation of the Forever client (1.60.1.71619, Gethe/wow-ui-source branch `forever`):
  `CHAT_MSG_WHISPER` and `CHAT_MSG_WHISPER_INFORM` are readable, but secret in dungeons, raids, boss fights and PvP matches
  (`SecretInChatMessagingLockdown`). `SendChatMessage` "WHISPER" is open to add-ons. No whisper reaches an offline player, and
  the game keeps no history to read. So: an answer is a real whisper, sent on the Send click only; whispers received inside
  an instance are missing from the thread; when the person is offline nothing leaves and the text stays in the box.
- A line is kept only when the game confirms it (INFORM), never when Send is clicked.
- **Privacy**: only conversations started from the inbox are kept. The first message is preceded by a whisper telling the
  person that all the officers can read it (`Talks.NOTICE`). Keeping ends 3 days after the officer's last message from the
  inbox, or with **Stop sharing**; the next message tells the person again. Each officer's other whispers are never touched.
- Records `talk` go to officers only, 90 days, never exported (ARCHITECTURE §11a). First kind with `officers` and `days` in
  Replica.Kind: use them for any later officers-only data.
- A conversation is pages of 30 lines, as a page is sent whole at each message.
- Read marks are per person (`Settings().inboxRead`); `inboxSeen` of older versions still counts.
- Unverified in game: the look, the OFFICER add-on channel, and the exact name format of the two whisper events.

## D133. Every date and hour is server time (Kawa 2026-12-23, 0.46.0)
- Kawa: "server time must be the reference for anything". Before, events were shown in each player's local time: a 9 PM raid
  read 10 PM for a member one time zone east.
- Shown and typed hours, the calendar's days, "today" and "tomorrow", tax days: all server time (`Util.Date`, `Util.TimeOf`).
  Never `date("*t")` or `time({...})` for a shown date. The only local clock left is "Your time" on My usual week.
- `Events.WhenServer` adds "server time" to the hour; lists say it once in their title.
- Stored and sent times do not change (UTC seconds): events already posted and older versions keep working, but an older
  version still shows and types local time until the player updates.
- Hour change: Europe's rule in the EU region; elsewhere the computer's clock when it is on the server's time zone.
- Known limit, not new: a weekly event repeats every 7 x 24 h, so it moves one hour when the clocks change.
- Unverified in game: the server clock functions exist on Forever 1.60.1 (warcraft.wiki.gg), used since D68.

## D134. One line per friend of the guild (Kawa 2026-12-23, 0.47.0)
- Kawa: "when they have the add-on, we see all the alts"; a player can have 10 bank characters, and several level 60s, so alts are
  never blocked: one compact line per person.
- **Guild > Friends of the guild**: one line per friend: the main, the other level 60s by name, "N other characters"; a click
  unfolds them. **Level 60 only** (off by default, remembered) keeps a friend with any level 60, main or not.
- Also once per person: event sign-ups, soft reserves, picks, the friend's own events, Whole guild's week. Teams offer the main and
  the level 60s; a search finds the other characters. Before, an alt that only logged in was signed up beside the main, because a
  friend's answers are account-wide and every character sent them.
- A sign-up shows the character who gave it (answer field `c`); a friend can switch to another character by saving again with it.
- **Who is the same person**: `gq` carries `ac` (first 8 letters of the account id) and `mn` (main character), kept in `gst` as
  `i` and `m`. Older versions send neither: linked only when they saved the same week at the same second. No other guess, so a
  stranger is never folded into someone else.
- **Main**: the friend ticks **This is my main character** (Friend of the guild > Connection), else the highest level.
- **Trusted friend** is one tick per person: it covers the main and the other level 60s.
- Applications (Officers > Inbox) stay per character. Nothing is deleted. A leveling event planner was set aside by Kawa.
- An alt links to its friend the first time it logs in with 0.47.0. Members on older versions still see every character.
- Unverified in game: the look of the page.

## D135. Encyclopedia > Elemental invasions (Kawa 2026-12-24, 0.47.0)
- Page key `invasions`, group Quests & items, after Reputation. Reputation pattern: IconColumn (How invasions work, 4 zones) +
  gold thread + GuideReader.Stack cards. Data/Invasions.lua. Kawa named three zones; Azshara is the fourth of the same event.
- **Confirmed in game by Kawa** (2026-12-24): invasions happen on Forever, no difference seen from Classic. Seen in
  Winterspring only; the other zones say "not yet seen in this zone" (field `seen` in Data/Invasions.lua). Bosses,
  items and coordinates are in AllTheThings' Forever database; item stats come from Wowhead's Forever pages. Drop chances, timing
  and abilities are Classic's, not measured on Forever: keep them labelled.
- Left out because sources disagree: Pattern: Truefaith Gloves on Princess Tempestria.
- Boss abilities are plain words, not spell links: which spell each boss uses is only known from Classic.
- Unverified in game: the look of the page.

## D136. Boss faces in the raid guides (Kawa 2026-12-24, 0.47.0)
- Replaces the picture rule of D72. It waited for Modules/BossHealth.lua to note the boss, and that needs its health: Kawa's saved
  data (v0.46.0) has an empty boss bank; the 10 tries it logged (city leaders) all say "health hidden", and no raid boss was ever logged.
  The boss list also had a crown written in the code, whatever was known.
- Now Data/BossPics.lua (tools/gen_bosspics.py) gives each boss its creature id and display id, and the game draws the face:
  `GuideReader.PaintBoss(texture, name)` (SetPortraitTextureFromCreatureDisplayID, in the 1.60.1 function list of warcraft.wiki.gg;
  the Dungeon Journal add-on uses it on Forever). Boss list (IconColumn item `paint`), tiles, boss page.
- All 23 raid bosses have one; creature ids agree between BigWigs and Dungeon Journal, except Sonya Darkhallow and The Wild King:
  their picture is the one of the fight's other creature (PICTURE_OF in the tool). Fights with several bosses show one of them.
- Display ids of the Forever creatures come from one source (Dungeon Journal): check each face in game.
- Loot & reserves: boss headers show the face too, one texture per boss that moves with the rows while scrolling (no blink);
  crown when no face is known, skull for trash. New dungeons have no boss list in the guides yet; a boss an
  officer adds under its exact game name gets its face.
- WHAT THE GAME SHOWS is hidden when nothing is noted. Unverified in game: the look of the faces.

## D137. Trial period of new members (Kawa 2026-12-23, 0.47.0)
- Kawa: a new member is on trial 1 week, renewable once, 2 weeks at most; officers give their opinion; no loot in full guild
  raids meanwhile, loot as usual when pick-up players are in the raid; the conditions are shown when a friend of the guild applies.
- **Who**: only people who join from this version on. Not members already there, officers, or characters of a player who has a
  member outside the trial. An alt is recognised once both characters have logged in with the add-on after it joined; until
  then an officer can pick **No trial needed**.
- **How a join is seen**: officers' add-ons read the game's "has joined the guild" line and the guild's log
  (`QueryGuildEventLog`, `GetGuildEventInfo`, used by Blizzard's own Communities window in the `forever` branch of
  Gethe/wow-ui-source). By hand: Officers > Trials > Start trial.
- **Officers > Trials**: opinions (yes, not sure, no, a few words), and the decision: Second week, Full member (not before 1 week),
  Not accepted, No trial needed. A gold dot and a card on My agenda when a week ends without a decision.
- **Claude's choices**, easy to change: nobody decides after week 1 = the second week starts by itself; nobody decides after
  week 2 = full member. "Full guild raid" = everyone in the raid group is in the guild; one player from outside, a friend of the
  guild included, makes it a pick-up raid. Dungeons are not concerned.
- **Loot** (`Trial.Blocks`): rolls not counted, left out of the reservers who roll, **Give to** refused, no feather for a lost roll.
  The add-on only rules its own loot tools: group loot rolls and the game's loot window are not blocked.
- **Applying**: Friend of the guild > Recruitment > Apply shows the rules, **I accept, send my application** sends it. Officers can
  rewrite the text (Officers > Trials > Rules shown before applying).
- The add-on cannot remove anyone from the guild: **Not accepted** keeps the loot rule until an officer removes them in the game.
- Data: records `trial` (all members) and `trop` (opinions, officers only, 90 days); `gq.jv` / `gev.jr` carry the text to friends;
  export section `trials`. The master looter needs 0.47.0 for the loot rule.
- Unverified in game: the guild log on Forever, the join line, the look of the page.

## D138. Early sign-up bonus (Kawa 2026-12-23 and 24, 0.47.0)
- Kawa: people sign up late and planning is a mess. "Give the officer a panel where they can setup parameters for the bonus";
  "we will activate it when needed": **off by default**. Kawa's numbers are the first steps: 7 days before +5, 3 days before +1.
- **Officers > Early sign-up**: on / off, up to 5 steps (days, bonus), which events (raids, dungeons, farm runs), which rolls
  (soft reserve, main spec, off spec and free), friends of the guild or not. One Save. Record `esb`, not a field of the
  rules: an officer on an older version who saves Officer tools would have erased it.
- **It is added to the roll** in Master loot, for reserved items too. It is not SR+ (a bonus per lost roll), which stays unbuilt.
  A main spec roll still comes before an off spec one: they are separate rolls. Tie: the first to roll.
- Only **I'm in** counts. Changing role or character keeps the first day; Can't, Maybe or Bench loses it; answering I'm in
  again starts from that day. "Every week" counts from the day it was ticked.
- Days are the server's calendar days: 7 days before Tuesday the 5th is any hour of Tuesday the 29th.
- An event posted 3 days ahead can give nobody the 7-day step: the page says so.
- **Record** (Kawa: withdrawals and no-shows are "registered as well", no sanction decided): written by an officer's add-on 30
  minutes after the start from inside the group (at least 2 other players who signed up in it), 45 minutes without a group. Officers only,
  90 days, never exported. "Did not come" needs an officer in the group or a confirmed attendance, which wins; else "not checked".
- Known limits: the first day is what each player's add-on reports. Players on older versions: the day of their last change
  stands in. No officer online during the event: nothing recorded. Rolls made outside Master loot get no bonus.
- Unverified in game: the look of the page, names in the group (`UnitName`) for "did not come".

## D139. Loot window and roll cards (Kawa 2026-12-24, 0.48.0)
- Kawa: "a more modern and usable interface. ML shall not have to open addon to start dice roll timers". The way of working follows
  Gargul and RCLootCouncil (a window by itself on the corpse, a pop-up with buttons for the raiders, ranked rolls). **No code copied**:
  Gargul is All Rights Reserved.
- **Loot window** (looter): opens by itself on a corpse for the game's master looter; for a group leader without master loot only
  during an event with reserves (else every dungeon would open it). Items, picked item, one bar that never scrolls: gold = the next thing to do.
- **Roll card** (raiders): the item, the time left, Roll (or Main spec / Off spec) and Pass. The button is the game's `/roll`, so
  players without the add-on count the same. Reserved: only the reservers get it. On trial in a full guild raid: no card.
- **Pass** lets the roll end early, once everyone answered. **+10 s**, **End the roll**. Timer 10 to 60 s in My settings.
- **One roll at a time**: the chat line of a roll does not say for which item it is.
- Kept from D94: nobody reserved = one roll for everyone. **Main / off spec** replaces the two separate MS and OS rolls.
- No countdown in chat (5, 4, 3...): nothing goes to chat without a click (Blizzard policy). The winner is said on the **Give to** click.
- "Someone else" picks a name, the gold button gives: a wrong click on a name no longer gives the item away.
- Given only when the game's loot line says so; no line in 4 s = the looter is told (bags full, too far).
- Names: the full name decides. Two players with the same first name are never mixed up; in doubt the add-on refuses.
- Item taken by the looter in their own bags (rare or better, reserved or rolled): stays on the list until **Traded to**.
- Guild > Master loot is now for looking back (drops, history). **See an example** and `/nest loot test` show both windows alone.
- Checked in the Forever client's own code (1.60.1.71619, Gethe/wow-ui-source `forever`): Blizzard's window calls
  `GetMasterLootCandidate(slot, i)` (name, class, class file) and `GiveMasterLoot(slot, i)`; `C_PartyInfo.GetLootMethod`,
  `RandomRoll` and `HandleModifiedItemClick` exist there.
- Unverified in game: the look, giving an item, the card in a real raid, Alt-click.

## D140. Soft reserves imported from a website (Kawa 2026-12-24, 0.48.0)
- Kawa: "import soft reservation from any famous website [...] for the case when we have pu without our addon". Replaces the D78
  rule "no add-on, no reserve".
- **softres.it** (checked on the site, 2026-12-24): edition Forever with Barrow Deeps (10), Hyjal Summit (20) and Onyxia's Lair
  (40). Its banner says new items are still being added. An add-on cannot open a web page or download: copy and paste is the only way.
- **Read by itself, no format to pick**: the **Gargul** text (base64, zlib, JSON; also exported by other Forever sites) and **CSV**
  with the columns the site writes today ("Item ID", "Raider Name", "Raider Class") or the older ones (ItemId, Name, Class).
  Our own reader (Core/Unpack.lua), no code copied from Gargul (All Rights Reserved). WeakAura and LootReserve texts are not read.
- **My hub > My loot & reserves > Import a list**: organiser and officers, also while reserves are locked. What to check comes
  first; one Save. A new list replaces the old one; **Remove the list**.
- **Names**: full name against the group, then the guild. A first name alone counts only when one player of the group has it.
  An unknown name is kept and shown in red once in a group, never guessed.
- **Rules**: a reserve made in the add-on wins over the same player's line. The event's number of reserves applies to all; when
  it is off, saving turns it on. The website's hard reserves join the event's. Websites have no off spec: all count as main spec.
- Pick-up players earn no feather for a lost roll; guild members in the list do.
- Everybody who should see the imported reserves needs 0.48.0, the master looter first.
- Unverified: a text copied from a real Forever raid page (the formats come from the site's own code and Gargul's reader, tests use
  a real zlib text), and the look in game.

## D141. Friends' connection waits for long answers; texts over 1,024 bytes travel (GitHub issue 1, Kawa 2026-12-24, 0.49.0)
- Reported by eggntoast on GitHub, checked in the simulator: a friend waited 8 s per contact, but an answer of 4.7 KB (two
  raids with 40 names) needs about 13 s and one of 6.5 KB about 20 s (9 parts at once, then one per 1.1 s).
- **Wait**: `Guests.WAIT` 20 s for the first part once the question left, then as long as parts keep coming, `ANSWER_MAX` 60 s
  per contact. No new contact after `ROUND_MAX` 120 s. An offline contact ("No player named...") is skipped at once.
- A slow contact's answer counts while the next one is asked. A change saved while an answer is on its way is sent right after
  it; a second click on Connect does nothing. What the friend already had stays when nobody answers.
- **Messages**: arriving, no reply yet, not online or misspelled, stopped halfway, could not be sent.
- **Texts**: `Codec.LIMITS.str` 1,024 -> 4,096. The schemas allowed 3,500, so longer guild rules, raid rules, friends' rules and
  trial texts were saved but never read by anyone else. Already saved ones reach updated members by the normal sync.
- **Older versions** (before 0.49.0) still refuse a text over 1,024 bytes until they update. A friend's question now carries
  `lt` (reads long texts): without it, the answer leaves the long text out, so an older friend still gets the events.
- Not done: a separate "I got your question" message (the parts already show it); names with accents or a suffix (needs two
  players in game).

## D142. My loot & reserves: Coming events / Loot tables (Kawa 2026-12-24, 0.49.0)
- Kawa: the page confused people; coming events must be clearer to grasp and use. One page mixed two jobs (reserve for an event,
  browse all loot), and the other events hid behind < > arrows.
- **Column 1**: Coming events (opens first) / Loot tables. **Column 2**: the events by raid name, then by date (raids, then
  dungeons, then other events), or the raids and dungeons as before. A click on a date opens the event's card, its loot under it.
- **The list**: every raid and dungeon to come, with or without reserves; farm events for their organiser and officers. One state per date:
  to pick, all picked, no reserves, hard reserves, locked, not coming, not saved yet. A weekly event with reserves has two rows
  (this week, next week): they replace the week buttons.
- **The card**: one line per reserve, the free ones too. For the organiser and officers, two sides: **My reserves** / **Loot
  rules** (soft reserves, import, lock, Save HR as default, Save loot rules). HR buttons show only on the Loot rules side, MS / OS only on
  the other. The page opens on Loot rules after posting an event, or when the event has no soft reserve.
- **Loot tables** is read only: no MS / OS / HR there. An event without a raid or dungeon gets its table with **Pick the loot
  table** (Loot rules side), then Save loot rules.
- **Drafts**: one per event and week, kept when another event is opened; leaving the page with any of them shows the card.
- Friends of the guild: unchanged. Their page already starts from one event, then its loot.
- Tests: tests/ui.lua "my loot", tests/layout.lua (both sides, both entries). The look is unverified in game.

## D143. The officers' Windows app (Kawa 2026-12-24, 0.50.0)
- Kawa: "develop the companion app for officers and eventually all volunteer". Optional, never imposed: the add-on must never need it.
  One officer with it is enough, `dsc` records spread what it brings. Replaces "no Windows app now" of D121; pasting still works.
- **No server port, no website**: the bot and the app exchange two small files through a private Discord channel, one webhook per
  officer (contracts/app-mailbox.md). Revoked with `/app disconnect`, or by itself when somebody is no longer an officer.
  At most 15 apps per channel (Discord's limit): opening it to every volunteer needs more channels and a check per member.
- **Same lines as the chat** (D121), so the add-on checks them the same way. `Link.ReadApp` at login, `Link.LeaveForApp` at logout.
  Without the app's folder nothing is read or written. Another guild's file is left alone.
- **Its own folder** `AngryOwlNest_App`, so updates of the add-on never erase it. The game sees new add-on folders at /reload
  (warcraft.wiki.gg, TOC format).
- **It does not update the add-on**: the CurseForge app does it for free (Settings > Addons > Updates > Auto Install Updates,
  support.curseforge.com "Getting started"). Our app only says when the installed version is old.
- **Go, one file, no installer, no administrator rights.** Not signed: Windows warns at the first start. Microsoft's paid signing is
  open to individuals in the USA and Canada only; SignPath signs open source projects for free, on request.
- Weekly events: only the week shown is sent to Discord. The app itself never updates by itself, it says when a new one is out.
- Unverified: the real bot, a real game login with the app's folder, and what Blizzard says of such apps (no statement found;
  WeakAuras Companion and the TSM app work the same way).

## D144. Loot tables checked with Wowhead and softres.it (Kawa 2026-12-24, 0.50.0)
- Kawa: "verify all data from loot tables with wowhead + soft reserve sites if you can, update if necessary". Completes D111.
- Order when sources disagree: Wowhead drop data > softres.it and Dungeon Journal > AtlasLoot. Details, open points and what could not be
  verified: docs/LOOT-SOURCES.md.
- `RAID_FIXES` (tools/gen_loot.lua) now also covers dungeons: `add` (an item on several bosses) and `bosses` (missing bosses, chests).
- A quest reward is not a drop: Quel'Shalla and Bough of the World Tree stay out of the tables.

## D145. Encyclopedia > Tier 0.5 sets (Kawa 2026-12-24, 0.50.0)
- Kawa: "add data for each class tier 0.5. quest steps, mats, etc". Page `encyclopedia/tier05`, group Quests & items, after Class quests.
- **One column of classes** (opens on the player's), then cards: what you get, what to prepare, Tier 0 pieces and where they drop, the
  four hand-ins, good to know. The steps are written once in Data/Tier05.lua; `<words>` are filled in per class and faction, and the
  lines that depend on the class start with a gold "Your class:". Only the player's own faction is shown.
- **The quest line is live on Forever.** Every quest and item id comes from AllTheThings' Forever database; which relics and bosses a
  class gets comes from the class tags of its quests (three guides agree; one French guide reports a random draw, not kept).
- **Different from Classic**: Executor Asharell instead of the Duke of Cynders, a version per role for five classes, Horde paladins and
  Alliance shamans have their own quests, bonuses at 2, 3, 4, 5 and 6 pieces.
- Hallowed Brazier: sites give 120 to 150 gold depending on the seller and discounts; the page says 120 to 135.
- Tests: tests/ui.lua "tier 0.5 sets" (all classes, both factions). The look is unverified in game.

## D146. Raid guides checked boss by boss (Kawa 2026-12-24, 0.50.0)
- Kawa: "same for guides of raids". All 23 cards, entrances, hotfix lists and 11 Hyjal drawings (docs/raids/*.md, "Update 24 Dec 2026").
- One format for every card: DO THIS (4 lines of at most 120 letters, what the ready-check briefing sends), LAST CHANGES, FIGHT DATA,
  TACTICS. tests/run.lua checks it.
- Order when sources disagree: Blizzard > kill logs (Umbral Market) > spell data (Wowhead, ConquestCapped). A tactic that stays open is
  written "Not sure:" with both versions, never hidden.
- Not checked in game by the guild: the warning card stays.

## D147. Raid briefing page (Kawa 2026-12-21 / 2026-12-24, 0.51.0)
- Kawa: the leader picks the boss, clicks Publish, and the add-on opens on everyone's screen with the strategy: positions
  drawing + a few sentences to remember ("30% HP: adds spawn"). Some players listen, some read, some look. No live drawing.
  Number of lines varies per boss and group, plus "supplementary slides" when needed.
- Checked first (2026-12-24): Joardee Raid Assignments and Raid Guides Forever do this, but as one more add-on to install.
  Kawa chose our light version: no placing players one by one on the map.
- Guild > Raid briefing (UI/Pages/Briefing.lua, group Raid leading). Leader/assistant/officer: PREPARE card (boss < >, reminders
  up to 8 lines of 120 letters, up to 3 extra slides with a title, Publish to the raid, Back to the guide text, Post the
  reminders in raid chat on click). Right side = what the raid sees (REMEMBER, POSITIONS drawing, SLIDE cards), live preview.
- Drafts per boss in the leader's own saved variables (account.briefing), never shared until published.
- Message `brf2` (open kind, RAID/PARTY): pugs and friends in the group with the add-on hear it too; believed only from the
  leader or an assistant of the receiver's group. The window opens with ns.OutOfCombat (after the fight if in combat).
  Publish refused in combat or during an encounter: the Midnight client (Forever) can refuse add-on messages then
  (SendAddonMessage result AddOnMessageLockdown, 12.0.0, warcraft.wiki.gg).
- Versions before 0.51.0: Publish also sends the old `brf` (first 4 lines, GUILD) with w = true; new clients ignore it, old
  ones show their small card. The ready check no longer sends the briefing by itself (Publish replaces it); an old leader's
  ready check still shows the small card on new clients.
- Unverified in game: page layout, window opening on members' screens, drawing size.

## D148. Loot history: blue and better only (Kawa 2026-12-24, 0.51.0)
- Kawa saw greens from random dungeons in the guild's loot history. Cause: an officer leading a group (no master looter =
  the leader runs the loot) read every corpse at the group's loot threshold (uncommon by default), and each green a player
  looted was written as "given".
- Now ML.MIN_QUALITY = 3 (rare): corpses list blue and better (never below the group threshold); ML.Record refuses
  greens; History() hides them for everyone; an officer's next record drops old greens from their own pages, so they are
  no longer shared. Reserved items (SR/HR) always count, whatever their quality.

## D149. Small raid panel + buff check at every ready check (Kawa 2026-12-24, 0.51.0)
- Kawa: "I really need buff check" and "a small raid management panel with ready check and what not that does not
  require full add-on open". The check existed (Leader panel, D55) but hidden in the big window.
- UI/RaidBar.lua: small movable window (place kept in settings.raidBar): Ready check, Pull in 10, Check buffs, Raid
  briefing, then a few lines: "No Fortitude: ...", "No flask: ...", "Not fed: ...", "Repair: ...", and "Not checked
  (too far, or no add-on): ...". Reads buffs again every 5 s while open (out of combat). /nest raid, Leader panel button.
- A ready check (started by anyone) while I lead or assist: the check runs by itself and the panel opens. Officers who
  neither lead nor assist are not disturbed.
- ScanUnit: a member out of sight (UnitIsVisible false) is "not checked", no longer "missing everything".
- Reuses RaidCheck and Briefing; no new message.

## D150. No roll card for items my class cannot use (Kawa 2026-12-24, 0.51.0)
- Idea seen in XNRT (GPL-3.0, own code written here, nothing copied). Kawa: "obviously nice too".
- LootRolls.CanUse(id): armor above my class's type (cloth < leather < mail < plate; cloaks always), shields, librams,
  idols, totems for the classes that use them; weapons by the Classic proficiency lists (Forever keeps them); a
  "Classes:" line in the tooltip (tier pieces, class books) must name my class. Tokens, recipes, materials, misc and
  anything unknown: always a card.
- Not usable: no card, an automatic pass whispered to the looter (lpass), so the looter's answer count stays right.
- My settings > Loot > "Pass by itself on items my class cannot use" (on by default).
- Flask/buff ids (D55 "unverified"): Metaforge's Forever list shows all 9 flasks named "Flask of ...", incl. the 4 new
  Natural flasks, so the name prefix catches them; class buffs match by id or English name.


## D151. European server time is a fixed rule (Kawa 2026-12-26, 0.52.0)
- Report: one event read 7 PM for Kawa and 8 PM for a member. The member's version is not known yet: before 0.46.0 the add-on
  shows local time without the words "server time", which gives exactly this for a player one time zone east.
- Found while checking: `GetServerTime` follows the computer's clock when it is changed while the game runs
  (Stanzilla/WoWUIBugs issue 533). Our offset (`GetServerTimeLocal` - `GetServerTime`) then moved every hour shown.
- Now, in the EU region (`GetCurrentRegion() == 3`), the offset is Paris time: UTC+1, UTC+2 in summer. Kawa's server clock is
  the same as Paris. Other regions keep the measured offset.

## D152. Boss cards compared with a third source (Kawa 2026-12-27, 0.52.0)
- Kawa: "you can gather all data from this website and use it to update our guides" (classicwowforever.com). All 23 boss guides and
  the 3 raid pages read on 27 Dec; pages of 22 Dec, with the 10 to 18 Dec hotfixes. No raid hotfix after 18 Dec in its blue tracker.
- Licence: its texts are CC BY 4.0: reuse is allowed with name, link, licence and "adapted". Credit in README, CurseForge page, Settings,
  Barrow Deeps and Hyjal overviews, head of Data/Guides.lua. Facts are reworded, no text, picture or map copied. Its `/api/` and
  `/forever-db/` paths are closed to robots: not used.
- Source order unchanged: Blizzard > kill logs (Umbral Market) > spell data. The third source settles a "Not sure" when it agrees with
  one side and that side fits the logs; otherwise the card says how many guides say what.
- Conflicts re-read on Umbral Market the same day. Real errors of ours: Gharalis (Piercing Wail stuns the raid), Gloomlurker (Foglurker held
  too far to taunt), Umbrinoth (imp explosion is a cast).
- Cost: cards are about a third longer. DO THIS stays 4 short lines, the new facts are in TACTICS.
- Loot tables compared with the same site (same ask): one item moved (Chaps of Faded Reverie to Nythus). Details: docs/LOOT-SOURCES.md.

## D153. One look for every raid guide; no drop chances (Kawa 2026-12-27, 0.52.0)
- Kawa: "you can eventually modernize and make graphics uniforms in the most right card of each raid guide". Every raid boss now has the
  same card, top to bottom: face, damage icons and four tiles (tanks, healers, kill time, enrage), DO THIS as big numbered steps in a
  bright gold box, POSITIONS, then LAST CHANGES, FIGHT DATA (a table: ability, what it does), TACTICS. A "?" marks what the sources disagree on.
- All 23 bosses have a positions drawing in one style (docs/UI.md 5b): the 13 of Hyjal redrawn, 9 of Barrow Deeps and Onyxia new. Made by
  `tools/draw_raid_maps.py`, from the text of the cards only. A click opens the drawing in big.
- "Not checked in game" is one line of the head box, no longer a red box above everything (kept as a box when the card is narrow).
- Fixed on the way: DO THIS was shown as a line of a box called THE FIGHT; at the smallest window two officer buttons were outside the card.
- **Drop chances: Kawa said yes, not built.** The counts are Wowhead's. Its terms (corp.fanbyte.com/legal/terms, section 4, read 27 Dec)
  forbid copying or distributing its data. Classic WoW Forever's CC BY 4.0 does not cover other people's material. Ways left: Wowhead's written
  permission, or counts made by others under an open licence (WorldCodex is GPL v3: our whole add-on would have to become GPL v3).

## D154. A redraw never moves the reader (Kawa 2026-12-29, 0.53.0)

Kawa: the right-most card of the guides jumps back to the top as soon as the scroll bar is released.
Cause: guild data that arrives redraws the open page (`Window.Redraw`), and 11 pages put their scroll back to 0 there. In a
raid, data arrives all the time.
- `W.KeepScroll(scroll, height, keep)`: a redraw of the same content keeps the position, new content starts at the top.
  `Window.redrawing` is true while a page is redrawn by data and not by a click.
- `tests/layout.lua` (`staysPut`) scrolls every area of every page, sends a redraw and fails if one moves.

## D155. Loot window after the first real raid (Kawa 2026-12-29, 0.53.0)
- Report: Roll was sometimes grey (once after being resurrected, then opening the boss); the game's own menu (Assign Loot / Request Roll) was used
  instead; most raiders showed as passing there; the winner received nothing.
- Dead or resurrected: no line of our code reads it. The cause of that case is NOT proven. `/nest loot log` (kept on the computer, 80 lines)
  records the buttons and their reasons for the next raid.
- Found in the code: (1) Roll is grey for up to 30 s while another item rolls, and a disabled button never showed its tooltip, so no reason was given;
  (2) reservers who are not in the group still counted: one absent reserver left only "Give to <absent>", no Roll; now `Reserves.Rollers` keeps
  only who is in the group (any of their characters; nobody is dropped when a name is unknown); (3) one reserver who does not want it left no roll:
  "Open roll"; (4) "X won: item" (Request Roll) was read as "X received it": item marked given, history written.
- Request Roll is Blizzard's (`DoMasterLootRoll`, GroupLootFrame.lua, branch `forever`). Our add-on never rolls or passes in it. Players say the game
  passes by itself for classes that cannot equip the item (forum, not Blizzard).
- With master loot, winning gives nothing by itself: kept, Kawa likes being able to correct a mistake.

## D156. Who signed up and who withdrew, on the event (Kawa 2026-12-29, 0.53.0)
- Kawa: "is it possible for me to see when someone subscribed to event and unsubscribe later?", yes to showing it on the event for officers.
- The officers' record (D138) could not do it alone: it is written 30 to 45 minutes after the start, and its page showed no withdrawal
  date. The event card reads the dates in the players' own answers (`from`, `out`), so it is right **before** the raid too.
- Calendar, card of who comes, officers only: sign-up day after each role; a line "2 withdrew"; at the end of the list WITHDREW (n)
  with "in Dec 22, out Dec 27". Someone now Maybe or Bench stays in their place, marked "out Dec 27". Hover: day, hour, server time,
  how many days before. A click on a withdrawn name does nothing (no invitation). Officers > Early sign-up: same dates on hover.
- Limits: signing up again after a withdrawal starts over, the earlier withdrawal is not kept. Players on a version before 0.47.0 have no
  withdrawal date, so they are not listed. Members don't see the dates, but the answers that hold them are shared with everyone's add-on.
  In the smallest window, on an event with many buttons, the whole card of who comes has no room (as before).

## D157. Loot now, roll later: items in the looter's bags (Kawa 2026-12-29, 0.53.0)
- Kawa: "I will most likely take the items on me ... then I have more time to ask people to roll"; "an action from the bag could be nice.
  Right-click, roll ... just asking people to roll, not rolling dice for them".
- A plain right-click in the bags wears or uses the item (and ends its trade time), so: Alt + right-click = small menu (Ask to roll), Alt +
  left-click = the item in the Loot window. The game does nothing else on those clicks (ContainerFrame.lua, branch `forever`).
- **Take all** = `GiveMasterLoot` to myself for each listed item, on one click.
- Time to trade: no Blizzard text for Forever found. Two player guides say 2 hours, only for players at the kill; Kawa remembers 3 or 4. So the
  window shows the game's own tooltip line (`TradeTimeRemaining`), never a time of ours.
- Rolls wait in line (6 s between two). The message of each roll comes from the looter's click on that item. Stops during a boss fight:
  the game hides system chat lines (`/roll` results) then. If lines are hidden at another moment, the window says so and `/nest loot log` keeps it.
- Finished trade (`ERR_TRADE_COMPLETE`): the item is noted as given to the partner, nothing said in chat. Kept through a /reload on this computer.
- Replaces the idea of linking our window to the game's loot window: with Take all the game's window is hardly used.
- UNVERIFIED in game: Take all, the tooltip line, Put it in the trade, the bag menu.

## D158. One clear card for all 23 raid bosses, the standard from now on (Kawa 2026-12-29, 0.53.0)
- Kawa: descriptions messy, abilities mixed with the strategy, only 2 or 3 of the 4 Council druids' effects shown. Mock-up shown first; Kawa: "insanely
  nice", the same standard for everything from now on, one page that scrolls (no left / right split).
- Order and rules: docs/UI.md 5b. Replaces the text format of D146, D152 and D153 (FIGHT DATA / TACTICS). Texts in Data/RaidCards.lua, about 200 abilities,
  191 of 201 with their spell id (icon, tooltip and link come from the game), the others with the icon of their damage type.
- Recheck of all 23 bosses on 29 December with three sources: corrections in docs/raids/*.md. No Blizzard raid change since 18 December.
- Health of Bandalar, Ancient of Decay, Kathris, Elder Tangleclaw, Amethrax and Nythus: no source gives it, the tile says "Not known yet".
- `Guides.TEXT_MAX` 1500 -> 2000: an officer's Edit no longer cuts a card. Older versions already accept 2000.

## D159. "Show to raid": the positions drawing on everyone's screen (Kawa 2026-12-29, 0.53.0)
- Kawa: for the briefing before the pull, one click opens the drawing for everyone, without opening the add-on; slightly see-through but clear.
- Who: raid leader, assistants, guild officers. Not in combat. Group only (raid or party); alone, it opens only on your screen.
- Message `bmap` { b = boss page id } (open kind, RAID/PARTY): the picture is already in each add-on, only the boss's name travels. Believed from the
  leader or an assistant of my group, or an officer of my guild who is in my group. A player in combat ignores it. Versions before 0.53.0 ignore it.
- Window `AngryOwlNestSharedMap`: 90% opaque, half the screen high, drag to move, X or Escape to close, closes by itself when a fight starts.
- Unseen in game.

## D160. Discord links in the window's header, on every page (Kawa 2026-12-31, 0.54.0)
- Kawa: "move the Discord link, copy link, to the top of the window, so anyone opening the addon on any page would see the links".
- Moved, not copied: the cards on My agenda (D105) and on the friends' Connection page (D101) are gone.
- `W.DiscordLinks` in `Window.lua`'s header, left of Feedback, 400 px: "Discord, members" and "Discord, friends", each with the link and
  **Copy link** (same copy box). What to share with whom is in the button's tooltip. A link not set is left out; none set: nothing shows.
- Friends of the guild still get only their own link (`gev.dc`); the header is redrawn at once when the player leaves the guild.
- The guild line under the title is cut before the links instead of running under them.
- tests/layout.lua checks it on every page, at 1120 x 620 and 1690 x 885. Unseen in game.

## D161. "Addon" in one word (Kawa 2026-12-29, 0.54.0)
- Every displayed text, README, player docs, CurseForge page and the Windows app's texts. Code comments, `docs/analysis/`, the export contract
  and older decisions keep the old spelling. The Windows app shows it from its next release.

## D162. PvP gear and Rank 14, War Horn, Ursius warning (Kawa 2026-12-31, 0.54.0)
- PvP gear is in the log as Undocumented, not in Coming soon: Blizzard announced it on 15 December, its hotfix notes never listed it, but Wowhead,
  ForeverChanges and Endgame Tools all show the new numbers (High Warlord's Blade 272452: 65 -> 68). Nobody of the guild has looked in game yet.
- Rank 14 in Europe since the 30 December reset: from datamined weekly caps. Blizzard only said "after Week 8 or 9".
- War Horn (item 286014, quest 92545): the quest has two sources (Icy Veins, Endgame Tools), the numbers come from players (Icy Veins, Wowhead comment).
- Warnings on a pet skill rank: `Enc.PET_WARNINGS` by spell id in Modules/Encyclopedia.lua, because Data/PetSkills.lua is generated. Shown under the
  rank in Beasts and in Beast training. Remove the Ursius one when Blizzard fixes the bug.

## D163. Shift-click = link in chat, everywhere (Kawa 2026-12-31, 0.54.0)
- Kawa: an item in the craft list shows its tooltip but shift-click doesn't link it. Cause: those rows had a hover and no link click.
- One place talks to the chat box (UI/Widgets.lua): `W.ShiftLink(item, spell, name)` in a click handler, `W.GameLink(row, get)` for a row with
  nothing else on it, `W.LinkBox(box)` for an item field, `W.OpenChat(text)` for whispers. Never call the game's chat functions from a page.
- Forever client (Blizzard's UI code, 1.60.1.71619): `ChatFrameUtil.InsertLink / OpenChat`. `ChatEdit_InsertLink / ChatFrame_OpenChat` are only copies,
  loaded when the CVar `loadDeprecationFallbacks` is on, and the game never calls them: a hook on the old name misses the bags.
- The link sent is always the game's own (GetItemInfo, GetSpellLink, GetQuestLink): in a clicked text the link has lost its colour.
- No chat box open: ours opens with the link (Blizzard's own windows do nothing there). Nothing is sent without Enter. Unseen in game.

## D164. My economy: the gold of all my characters (Kawa 2026-12-31, 0.54.0)
- Kawa: "my economy panel in my hub, a compilation of the whole economy of all characters, filter system and whatnot", after the addon
  ForeverGold (WolfyAddons, CurseForge 1721260). Only its description page was read; its licence is not shown, so no code opened or reused.
- Replaces the My economy page parked in D87. Page `character/economy`, five views: Overview, History, Items, Crafting, Farm runs.
- One counter only: `Tax.lua` (D131) already sees every coin; it now emits `Tax.Moved` (side, source, copper, what it knows). `Ledger.lua` turns
  that into lines. Still NO hook on the auction, vendor or guild bank functions: D131's bug (the game then refuses other addons) must not come back.
- Where a name comes from: sale = the auction house's mail; purchase = the game's `ITEM_PURCHASED` / `COMMODITY_PURCHASED` events, else the
  buyer's mail; vendor = bags compared before and after; mail and trade = the other player. Not known: the line stays, without a name.
- Same thing again within 30 minutes = one line that grows. 90 days, 1500 lines per character; totals per day 400 days (`Tax.MONEY_DAYS`).
- The guild bank is shown apart, never as earned or spent. Crafts and loot are estimates (Auctionator / TradeSkillMaster price that day), never
  added to the gold.
- Farm run: one at a time for the account, dungeons and raids start by themselves and end 10 minutes after leaving.
- `account.ledger`, `account.purse`, `account.run(s)`: on this computer only, not shared with the guild, not in the export.
- Left out, to ask Kawa: gold goal, small on-screen counter, gold per enemy, figures in item tooltips.
- UNVERIFIED in game: the two purchase events on Forever, vendor names, whole page.

## D165. One Nexus Crystal at item level 61 (Kawa 2027-01-02, 0.55.0)
- Kawa asked for the real rate of 1 or 2 Nexus Crystals per purple. Every Forever count found at item level 61 gives 1: Ironfeather Leggings 50 of 50
  and Mark of the Dragon Lord 5 of 5 (Wowhead Forever, as quoted by brilliance-git/auctionhouse PR 35 and Havokzz/Auctionator_VendorSniper
  da77a46; the Wowhead tab itself could not be opened), two Warbear Helms in game. 0 doubles in 50 = a double is under 6% (95% confidence).
- The 1-2 (D93) was the original game's table (warcraft.wiki.gg). No Forever count above item level 61: that row is `unsure`, shown "(not confirmed)",
  with a range instead of an average. When raid purples are counted, fix the row and drop the flag.
- Disagreeing: the addon AuctionSuite (85% crystals, 15% Large Brilliant Shards, no sample size). Not used.
- Research: project file knowledge/professions/disenchanting-forever.md. UNVERIFIED in game.

## D166. Members must fill in their spec, their week and the raids of the next 7 days (Kawa 2027-01-02, 0.55.0)
- Kawa: "people are mandatory to fill in the schedule availability plus spec", a warning one week before an event, "force to arrive on the page
  and they cannot leave until they fill in". Replaces the "week is not forced" part of D86.
- `Modules/MustDo.lua` says what is missing, in this order: spec (the character played, level 10 or more), usual week (at least one hour), an
  answer to each raid within 7 calendar days. `Window.Gate` then keeps the window on `character/mustdo` (UI/Pages/MustDo.lua), one thing at a time.
- **The addon's window is held, never the game.** It can still be closed: a small gold card (UI/MustDoCard.lua) then stays on the screen until all
  is filled in. Nothing in combat, in an instance or in a raid group, so a raid leader always reaches the loot and raid pages.
- At login the window opens by itself on the page. Later in the session: only the warning (chat, screen, sound; `eventAlerts` setting) and the card.
- Raids only, not dungeons or farm runs: any member can post those. "Can't" counts as an answer. Not asked: the one who posted the raid, a team or
  tag the player is not in, a raid above the level of all their characters. "Every week" answers a weekly raid once for all.
- Little work: the spec read from the talents is picked already; role and character (the main first) are picked already for a raid.
- Officers: Officer tools > **Members must fill in**, two switches, both on by default (Rules field `mu`: nw, nr = switched off). An officer on a
  version before 0.55.0 who saves Officer tools puts both back on.
- Friends of the guild are not held. Rewards for answering early and the balance of feathers: part 2, not decided.
- UNVERIFIED in game.
