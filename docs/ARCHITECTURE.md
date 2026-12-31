# Angry Owl Nest — Architecture

All-in-one guild addon for **Angry Owl** (WoW: Forever, Horde, RP-PvP).
GPL-2.0-or-later license. Interface `16001`. Lua 5.1. No external library.

This document is the technical reference. Decisions and their reasons are in `docs/DECISIONS.md`, the
study of existing addons in `docs/analysis/`.

---

## 1. Principles

1. **Safe by default.** Everything that comes from the network is hostile until proven otherwise: bounded,
   validated by schema, tied to its sender. See §5.
2. **Modular.** A tiny core, independent modules that only talk through the event bus and public APIs. A
   module that fails does not stop the others.
3. **Reusable.** The core does not know Angry Owl: name, colours and texts are in `Brand/` and `Locales/`.
   Another guild can fork by changing these two folders.
4. **Blizzard-compliant.** Free, readable code, no donation requests, no protected actions, no gameplay
   automation. Chat actions only happen on a click.
5. **Quiet.** No pop-ups, sounds or spam beyond the alerts a player can turn off. A window you open,
   tooltip lines.
6. **Zero effort for members.** A member types nothing and clicks no "sync": the addon reads what the game
   already shows (professions, bags, bank, trades) and shares it on its own, unseen. Only officers make a
   few settings.
7. **Tested outside the game.** Every logic module has `lua5.1` tests with a simulated client, including
   multi-client safety tests.

## 2. Tree

```
AngryOwlNest/
  AngryOwlNest.toc
  Brand/Brand.lua          name, colours, emblem (the only Angry Owl-specific file with Locales)
  Core/
    Boot.lua               start-up (loaded last), /nest command
    Namespace.lua          private table `ns`, version, module registry, isolated start-up
    Util.lua               secret values, text cleaning, Forever names, time, tables
    Schema.lua             declarative validation of received data
    Bus.lua                internal event bus + routing of game events
    Store.lua              SavedVariables: schema version, migrations, spaces per module, caps
    Locale.lua             `ns.L`, falls back to the key (English only)
    Guild.lua              roster, ranks, who is an officer, membership
  Net/
    Codec.lua              home-made text serialization, safe and bounded (no LibSerialize)
    Transport.lua          prefix, splitting into parts, rate 10 + 1/s, queue during lockdown
    Protocol.lua           envelope, message kinds, channel/authority policy, de-duplication
    Replica.lua            generic record replication (hello / request / send)
  Data/
    Recipes.lua            recipe catalogue per profession (generated, tools/gen_recipes.py)
    Cooldowns.lua          profession cooldowns (spell, duration, products, reagents)
    Guides.lua             built-in raid and dungeon guide texts
    Macros.lua             our macro library, {Spell} names swapped for the game's (D54)
    PetSkills.lua          hunter pet skills and teaching beasts (generated, tools/gen_petskills.py)
  Modules/                 one file per feature (Characters, Professions, Economy, Players, Crafting,
                           Farm, Availability, Banlist, Kos, Events, Attendance, Points, Shop, Bank,
                           Guides, Orders, Charter, Rules, RaidCheck, Export, Encyclopedia)
  UI/
    Theme.lua              black and gold tokens, fonts, sizes
    Widgets.lua            building blocks: panel, button, tab, scrolling list, bar, badge
    Window.lua             window: sections (sidebar) and pages (tabs)
    Minimap.lua            minimap button (no library)
    Tooltips.lua           "Angry Owl: Ana, Bob +2" on craftable items; banlist line; unit menu
    Pages/                 one file per page; PlayerView.lua is a reusable player view
  Locales/enUS.lua
  Media/                   emblem and textures (TGA)
tests/                     simulated client + unit tests + multi-client tests
docs/
```

## 3. Life cycle

1. Each file registers its module: `ns:Module("Name", { deps = {...} })`.
2. `ADDON_LOADED` → `Store` opens the database, applies migrations.
3. `PLAYER_LOGIN` → modules are initialized in dependency order, each under `xpcall`. A failure is noted
   (`/nest status`) and the modules that depend on it stay off.
4. `PLAYER_ENTERING_WORLD` (first) → `OnEnable`: event subscriptions, first delayed scans.

## 4. Data

### 4.1 SavedVariables `AngryOwlNestDB` (account-wide)

```lua
AngryOwlNestDB = {
  schema = 1,                 -- format version, migrations in Store.lua
  account = {                 -- what belongs to this WoW account
    id = "k3j9...",           -- random account id (not a secret)
    chars = { [charKey] = CharRecord },   -- my characters, written by themselves
  },
  guilds = {
    [guildKey] = {            -- one database per guild (key: guild name in lower case)
      records = { [kind] = { [id] = StoredRecord } },   -- everything replicated
      prices = { ... },       -- prices typed by the guild
    },
  },
  settings = { ... },         -- interface settings
}
```

### 4.2 Stored record

```lua
StoredRecord = {
  a = "ana costa",   -- author (character key): whom the record belongs to
  r = 17,            -- revision (server time, strictly increasing for an author)
  d = { ... },       -- data validated by the kind's schema
  c = true,          -- confirmed: received from the author, or vouched for by an officer
  via = "bob",       -- who passed it to us (if relayed)
  at = 1733750000,   -- received at
}
```

### 4.3 Identity

- **Character key**: full name in lower case, "first surname" (`Util.CharKey`). The forms "First-Surname"
  (sender) and "First Surname-Server" (roster, whisper) map to it. Accented capitals are lower-cased too
  (`Util.Lower`, "Élise" → "élise"), as the bot does.
- **Slug** (`Util.Slug`): the key with hyphens, "ana-costa". It is **the same key as the Discord bot**
  (`normalizeSlug` in the bot's repository), checked by a test that runs Node.
- **Player**: one person = one WoW account = several characters. Each character publishes its account id
  and the list of the account's characters. Two characters are linked **only if each lists the other in a
  confirmed record**. So a character cannot attach itself to someone else's account. An officer can also
  set the main character.

## 5. Security model

### Threats
A guild member with a modified addon; a player outside the guild who whispers; an old version; corrupted
data in the SavedVariables; a client that floods memory or CPU.

### Defences
| Layer | Rule |
|---|---|
| Transport | Message ≤ 255 bytes; ≤ 32 parts per message; `1 ≤ i ≤ n`; ≤ 4 messages in flight per sender, 64 in total; 30 s timeout; no decompression |
| Codec | Depth ≤ 8; ≤ 2,000 items; text ≤ 4,096 (1,024 before 0.49.0); only finite numbers, strings, booleans, tables; no code execution |
| Protocol | Version, known kind, `id` de-duplicated; channel allowed per kind; sender in the roster; timestamp ≤ now + 15 min |
| Authority | `self`: the author must be the sender to be confirmed; `officer`: the sender must be an officer; relayed copy = unconfirmed |
| Schema | Each kind declares its fields, types and bounds; the rest is dropped |
| Display | Every received text goes through `Util.CleanText` (codes `|c`, `|T`, `|H`, `|K`, line breaks removed) |
| Officers | Computed from the game's roster (ranks); never believed from a message |
| Actions | No protected function; no chat action without a click |
| Secret values | `Util.Readable(...)` before any comparison or arithmetic |

## 6. Replication (Net/Replica.lua)

Each record kind (`char`, `prof`, `cd`…) is declared with: schema, authority, maximum size. Replication is
generic:

1. **Hello** (GUILD, 15 s after login, again 30 s later, then every 15 min): for each kind, a summary
   `{ count, digest }` of what we hold.
2. If the digest differs: an **inventory** `{ id → revision }` (in pages) is asked from the peer by whisper.
3. We **request** the newer records; the holder **sends** them, with rate limits per asker.
4. On each local change, the owner **publishes** its record (confirmed for every online client).

"The highest revision wins", capped at now + 15 min. A confirmed copy is never replaced by an unconfirmed
copy of the same revision.

## 7. Interface

One window, flat and modern, black and gold (colours measured on the official logo, `docs/UI.md`).

Two levels: the sidebar **sections** are fixed (`Window.SECTIONS`: Guild, User, Crafting, Raid, PvP, Shop,
then Banlist and Settings at the bottom); **pages** are tabs, declared by the files in `UI/Pages/` with
`Window.AddPage{ section, key, title, order, build, show, soon }`. A `soon` page is visible but not
clickable: everyone sees what is coming. Adding a feature = adding a page, without touching the rest.
`Window.Show(section, page, args)` opens a page (for example a crafter's profile).

A page is built the first time it opens, and redrawn (at most twice a second) when data changes.

**First-open gate** (D58, D64): `Window.Gate()` returns the step a member must finish (guild rules, then
the availability week). `Window.Show` sends every other page to it, the step's own section included, and
`Window.AutoOpen` opens the window on it once per step and session (6 s after login, out of combat, and again
when the rules change).

**Saving** (D98, Kawa 2026-12-17, replaces D64): choices (toggle, cycle, tag, sign-up answer and role,
reserve) and typed text are a draft until the page's Save-type button (Save my answer, Save settings, Save
tags, Save my reserves, Post...); the button confirms with `button:Confirm()` ("Saved" for 2 s) and a line
says "Not saved yet" / "Saved". Navigation, filters and one-off actions (delete **x**, invite) act at once. A redraw (data
arriving) must not overwrite typed, unsaved text. Only exception: the Notepad saves as you type.

## 8. Banlist

- **My reports** are in `AngryOwlNestDB.account.bans` (`{ u, e = { {n, k, t, at} } }`), so shared by all
  my characters. Each of my characters publishes them as a `ban` record (at most 60 written, 64 accepted).
- **Aggregate**: for each player (characters grouped by `Players`), only their newest record counts; one
  player = at most one report per name.
- **Reasons**: `scam`, `ninja`, `toxic`, `other` (note required). Names and notes go through `S.Text`
  (escape codes removed), 48 and 80 characters.
- **Moderation**: an officer publishes a `banmod` record `{ x = { name = date } }`; it hides the reports
  made up to that date. Counted only if its author is an officer today.
- **Alerts** (setting `banAlerts`): player tooltip, joining the group, whisper received, group invite; once
  per name per session; nothing is ever sent to the reported player.
- **Scope**: the guild (like all `Replica`). Sharing between guilds is a separate decision (D15).

## 9. Availability

- My grid is in `AngryOwlNestDB.account.avail`: `{ u, tz, g, n }`. `g` = 168 characters `0/1/2` (Monday
  0:00 … Sunday 23:00, **server time** since D68), `tz` = UTC offset of that clock in minutes
  (`Availability.ServerOffset`: C_DateAndTime.GetServerTimeLocal − GetServerTime, to the quarter hour),
  `n` = note (80).
- Published as an `avail` record; one player = their newest grid, all characters together.
- **Time zones**: the guild map shifts each grid by (server offset − theirs), so old local-time grids still
  line up. The offset is refreshed at each login (daylight saving time), without touching the hours; a grid
  saved in local time moves once to server hours (`account.availServer`).
- **Export**: `Availability.Export()` → JSON (`docs/AVAILABILITY.md`). The module only collects; the
  schedule is computed outside the game.

## 10. Guild farm and donations

- **Goals**: `farm` record per officer `{ u, g = { {id, i, w, t, p, x} } }` (item, wanted quantity, where to
  find it, for which crafted item, done). Counted only if the author is an officer.
- **Ledger**: `don` records, several pages per officer (`"ana costa#3"`, `idOk` checks the page belongs to
  its author). Entry `{ w = giver, i = item (0 = gold), n, t, s = trade|mail|bank|manual, c }`. A page is full
  at 100 entries **or** 6.8 KB (it must fit in one message); sending is batched (at most once every 2 s per
  page).
- **Trust**: only officers write; a member can neither write in an officer's page (author = sender) nor make
  their own count.
- **Trades**: on an officer's client, `TRADE_SHOW` (partner is a guild member), snapshot of the items and
  gold received at each change, confirmed on the `ERR_TRADE_COMPLETE` message, then a one-click question
  "record as a guild donation?". Nothing is offered if the officer gave something (purchase) or for service
  trades. Setting `farmTrades`.
- **Progress** of a goal = donations of that item since it was posted. The ledger only grows: the future
  rewards system will read it as is.
- *Later*: mail (`MAIL_*`) and the guild bank log.

## 11. Guild rules and points

- **Rules** (`Modules/Rules.lua`): `rules` record per officer; the guild's rules are the newest one written
  by a current officer. Today: point value of a gold coin, of an unlisted item, of specific items, the
  "farm list" multiplier, event points, posting permissions, banker characters. Tomorrow: new optional
  fields. Readable by everyone in Guild › Officers.
- **Points** (`Modules/Points.lua`): never stored, **recomputed** from the donations and attendance ledgers
  and the rules. Changing a scale applies to all history; nothing to repair. Spending (shop) is subtracted in
  the same place.
- Whole numbers: points in hundredths (250 = 2.5), bonuses in percent (150 = ×1.5).

## 11a. Calendar

- `evt`: one record per author, their events `{id, k, t, at, d, n, max, x}` (20 open at most), counted only
  if the author may post that kind (`Rules.MayPost`; `rules.perm`, default raid = officers). Removed one day
  after they start.
- `rsvp`: one record per character, their answers `{ ["author#id"] = {s = yes|maybe|no, r = tank|heal|dps, o, c, b} }`
  (`b` with `maybe` = Bench, D125; older versions drop it and show Maybe).
  `c` (optional, 0.9.0-dev44): the character who comes, one of the sender's linked characters (else the
  sender). The answers are account-wide, so per event and player the newest record wins (D45).
- `first` (D47): first steps done `{ u, f = { [step] = when } }`, one point per known step per player.
- `idea` (D47): a player's last ideas `{ u, e = { {t, at} } }`, read by officers (Settings > Feedback).
- `talk` (D132): an officer's conversation with someone from the inbox, one record per officer, person and page
  (`<officer>|<checksum of the person's key>#<page>`): `{ u, p, n, e = { {at, t, o = by the officer} } }`. **Officers only**
  (`officers = true` in `Replica.Kind`): published on the OFFICER addon channel, named only in officers' hellos, given to
  and taken from officers only, wiped when the player is no longer one. `days = 90`: dropped everywhere after that. Not exported.
- `trial` (D137): officers' word on new members `{ u, m = { [char key] = { at = joined, u = decided, s = on | renew | full | no |
  skip } }, ap = { u, t = the rules shown before applying } }`, newest entry per character. An entry made from a join has
  `u = at`, so any decision beats it. Always ask `Trial.Of` / `Trial.Blocks`, never the record: alts and dates are worked out there.
- `trop` (D137): officers' opinions `{ u, m = { [char key] = { u, v = yes | unsure | no, n } } }`, officers only, 90 days, not exported.
- `use` (D48): usage counts `{ u, w = window opens, p = { ["section/page"] = opens } }`, shared every 30 min at most.
- Alerts (setting `eventAlerts`): new event received during the session (not the backlog at login), then a
  reminder 15 min before for those coming.
- Guild announcement and invitations: only on the organiser's click, one invitation per click.
- **Weekly** (`w`): `at` is the first date; the shown occurrence is computed (`Events.Occurrence`), the
  calendar recomputes at least every minute. Answers carry the occurrence (`o`, optional: old versions omit
  it and their answer counts for the current week). Attendance is kept per occurrence (`ev` + `at`).
- Posting never signs the organiser up (D65): they answer from the event like everyone else.
- **Audience** (`aud`, a tag): only players with it are alerted; everyone sees the event.

- **Picks** (`Modules/Picks.lua`, D124): `pick`, one record per raid night (`<author>#1` to `#20`): who comes among
  those who signed up, as a list of teams.
- **Imported reserves** (`Modules/ReserveImport.lua`, D140): `sri`, one record per list (`<author>#1` to `#20`): `{ u, ev, at,
  p = { {n = name, c = class, i = items} } }`; empty `p` = removed; the newest from an officer or the organiser counts.
  `Reserves.Build` adds them (`guest`, `import` = true). `Core/Unpack.lua` reads base64, zlib and JSON.
- **Teams** (`Modules/Teams.lua`, D127): `team`, one record per team (`<officer>#1` to `#20`): `{ u, id, n = name, k = pve|pvp|rp,
  d = days, h, e = usual hours, m = { {c, r = role, b = reserve, n = name of a friend} }, x = deleted }`; the newest `u` per id
  among current officers counts. An event points to it with `tm` (optional, 0.44.0; older versions drop it). Seats are
  computed on each client (`Teams.Seat`), never sent; picks win over them.
- **Discord** (`Modules/DiscordLink.lua`, D121): `dsc`, 4 records per member (`<member>#1` to `#4`) with the changes
  their client heard first in the Discord channel linked to the guild: `{ u, e = events made on Discord, a = answers }`.
  Events are named as in the bot, `<author slug>#<id>`, or `discord#<id>` when made on Discord. `Events.Build` merges
  them; per player the newest answer counts (`t` in `rsvp`, optional, 0.42.0). Only Encode / Decode / Hear / CatchUp
  know about chat lines. The officers' Windows app (companion/, D143) is another carrier: `ReadApp` takes the lines of its file,
  `LeaveForApp` leaves ours at logout.

## 11b. Attendance

- `att`: officers' ledger (several pages, like `don`). Entry `{ ev, k, t, at, v, w }`: the event, its kind,
  its title, its start, the confirmation date, those present. Only officers write; a new confirmation of the
  same event replaces the old one (the newest counts).
- Points: each player present (once per event, characters grouped) gets `rules.pts.event[kind]`. The ledger
  outlives the events, which leave the calendar one day after they start.

## 11c. Shop

- `shop`: an officer's offers `{ id, t, i, p, s, n, x }` (price in hundredths of a point, stock, closed).
- `ask`: a character's requests `{ [offer] = { at, n } }`; a request moves no points.
- `spend`: officers' ledger (pages) `{ o, w, p, t, at, c }`; only this ledger lowers a balance.
- Balance = points earned (Points) − spent; a hand-over is refused if the balance is too low. A request is
  closed by a later hand-over; remaining stock = stock − hand-overs.

## 11e. Loot tables and reserves (D78)

- `Data/Loot.lua` (generated by `tools/gen_loot.lua` from AtlasLoot Classic Forever, GPL v2; raids cross-checked, docs/LOOT-SOURCES.md) + `Modules/Loot.lua`:
  instances, bosses, item ids; `Loot.Where(item)`, `Loot.Guess(title)`, `Loot.Current()` (GetInstanceInfo).
- Event fields (optional): `ins` instance key, `sr` soft reserves per player (0 = off, max 3), `hr` hard-reserved
  item ids (max 40 written, 48 accepted), `srp` SR+ (never written yet).
- `sr`: one record per character `{ u, r = { [eventKey] = { i = items, os = off-spec items, o, c, b (SR+ later) } } }`;
  account-wide, per event and player the newest record wins. Items in `hr` and over the event's count are dropped
  when read (`Reserves.Clean`).
- `hrd`: officers' default HR lists `{ u, m = { [instance] = items } }`; the newest by `Rules.Trusted` counts.
- `srl`: officers' ledger pages of lost rolls `{ ev, t, at, it, w, l }`; copies of the same loot (same event, item,
  winner, within 3 min) count once. Points: +1 per player in `l` (members only).
- Friends of the guild: `gq` carries `ac` (account mark) and `mn` (main), kept in `gst` as `i` / `m`; read friends through
  `Guests.FriendLines()` / `Guests.Groups()` (one per person), never `gst` character by character (D134).
- Friends of the guild: `gq` answers carry `sr` / `so`, kept in the member's `gst`; `gev` events carry `ins`, `sr`, `hr`.

## 11f. Master loot and loot history (D80, D139)

- `Modules/MasterLoot.lua` holds the rules; `UI/LootWindow.lua` the looter's window (opens on `MasterLoot.Corpse`),
  `Modules/LootRolls.lua` + `UI/RollCard.lua` the card on the raiders' screens, `UI/Pages/MasterLoot.lua` (Guild >
  Master loot) tonight's drops and the history. Runs for the master looter
  (`C_PartyInfo.GetLootMethod`/`GetLootMethod` + `UnitIsUnit`), or the group leader when there is no master loot.
- Tonight's drops: session only (not saved), filled on LOOT_OPENED from the loot slots (quality >= loot threshold,
  or reserved); one line per copy. Rolls: chat message on click, `/roll` lines read until the timer ends (setting
  `lootTimer`, 30 s) or everyone answered; one roll at a time. First roll per player; modes `sr` (main spec reservers,
  1-100), `free` (1-100), `ms` (1-100 main and 1-99 off spec together, main first). Give = `GiveMasterLoot(slot, candidate)` on
  click, while the corpse is open (unverified in game).
- Messages on the RAID / PARTY addon channel, open kinds (pick-up players hear them), believed only from the player who
  runs the loot (`ML.RunsLoot`): `lroll { n = roll id, i, l = item string, m = mode, s = seconds, w = who may roll }` (same id
  again = new time left), `lrend { n, w, r, b }`. `lpass { n }`: whisper to the looter. Nothing stored. An unknown mode shows no card.
- `Reserves.Here(w)`: only reservers in the group may roll. `d.game`: won with the game's Request Roll, still to give. `ML.Note`: local loot log, `/nest loot log` (D155).
- `d.bag`: the looter took the item to trade it (`ML.Holds`): not given yet, no history and no lost roll until **Traded to**.
- `Modules/LootBags.lua` (D157): finds the drops in my bags (`d.bag`, `d.left`, `d.where`, `d.gone`), saves them in `account.lootBags`, follows the trade
  window. `ML.RollOrQueue(d, mode)`: roll now or in line. `ML.TakeAll`, `ML.TellWinner`, `ML.Traded`.
- `lh`: officers' history pages `{ u, e = { at, i, b, it, w, r, k } }` written from the loot message by the
  master looter's addon (officers only). Own entries past the time kept are dropped when a page is rewritten.
- `lhs`: officers' settings `{ u, keep (days, default 56), since (cleared at) }`; newest by `Rules.Trusted`.
- Copies of the same loot (item, winner, within 3 min) count once. Export section `loot_history`.

### My economy (D164): local only, no messages, not in the export

- `Modules/Tax.lua` sees every coin and emits `Tax.Moved(side "i"/"x", source, copper, more)`. `Modules/Ledger.lua` writes the lines
  (`account.ledger[charKey]`) and the gold each character holds (`account.purse[charKey] = { g, t }`); totals per day stay in `account.money`.
- `Modules/FarmRuns.lua`: the run going on (`account.run`) and the past ones (`account.runs`, 100 at most).

## 11g. Early sign-up bonus (D138)

- `Modules/EarlyBonus.lua` + `UI/Pages/EarlyBonus.lua` (Officers > Early sign-up).
- Answers (`rsvp`, `gst`, `gq`) carry `f` (Going since) and `w` (taken back at), set only by `Events.Follow`. Read them as
  `from` / `out` on an event's people and `myFrom` / `myOut` on the event.
- `EarlyBonus.Withdrawn(event)` (officers) and `EarlyBonus.History(person, at)` read them for the event card of the Calendar (D156).
- `esb`: officers' settings `{ u, on, t = { { d, b } }, nr, nk, nf }`: `nr` rolls, `nk` kinds of event, `nf` friends that do NOT
  count. Newest by `Rules.Trusted`. Friends get the steps in `gev.eb`, only while it is on for them.
- `EarlyBonus.For(event, name, roll)` is the one place that gives the bonus; `MasterLoot.Best` adds it. History entry field `x`.
- `esl`: officers only, 90 days, one record per event `{ ev, at, k, t, g (from inside the group), e = { k, n, c, f, w, s, r, fr } }`,
  id `author|number of the event key@start`. Several officers' records of one event are merged when read.

## 11d. Bank

- `gbank`: one view of a guild bank tab `{ u, n, m, i }` (tab name, gold in copper, item → count), id
  "character#tab". Any member who opens the bank reads and shares it; for each tab the newest view wins.
- `bstock`: a banker character's stock, page 1 = bags (+ their gold), page 2 = bank (read at each opening).
  Counted only if the character is in `rules.bankers` (named by officers).
- At most 300 different items per page (~4 KB). Guild › Bank shows the total per item, where it is, the age
  of each source, and the farm goals compared with the stock. Export section `bank`.

## 12. The contract with the outside (bot, website)

An addon cannot reach the Internet. It gives its data in **one versioned JSON format**, described by
`contracts/export-1.schema.json` (JSON Schema) and checked by the tests on a real output.

- **Envelope**: `{ format: "angry-owl-nest/export", version: 1, addon_version, guild, exported_at,
  exported_by, sections: { players, professions, banlist, availability, farm_goals, donations, points,
  events, attendance, shop, … } }`.
- **Sections declared by modules**: `ns.Export.Section("name", fn)`. A new feature adds its section without
  touching the rest.
- **Two outputs**:
  1. copy-paste: Settings › Export everything (JSON), or a page's Export button (same sections);
  2. file: at logout, the full export is written to `AngryOwlNestDB.export.json` (SavedVariables). A small
     companion program can read it and send it to the bot.
- **Contract rules**: only what the guild already shares in game; characters identified by slug; dates ISO
  8601 UTC; fields may be **added** (the reader ignores unknown ones); changing a field's meaning = version 2.
- **Way back (bot → game)**: a line pasted on Discord (D121) or the Windows app's file (D143, app-mailbox.md),
  **validated like network data** (never taken on trust).

## 13. Compatibility between addon versions

A guild will always have members on different versions. Rules:

- **New field = optional** (`S.Opt`). Old versions ignore unknown fields.
- **Lists that may grow** (banlist reasons, donation sources): `S.Tag()`, any well-formed word is accepted;
  the interface shows an unknown word as "Other". Only known values are **written**.
- **Limits**: accept more than we write (e.g. banlist: 60 written, 64 accepted), so a future version can
  raise a limit without breaking old ones. The real bound stays the size of a message.
- **New record kind**: old versions ignore it without error. A `hello` lists at most 32 kinds in `k`
  (what versions before D56 accept); since D56 the kinds after the 32nd go in the optional field `k2`
  (up to 64 more), which older versions ignore. So new kinds can be added freely: older versions just
  don't catch up on them by hello (they still get live posts, and ignore them).
- **Protocol**: `Protocol.VERSION` changes only for a break in the envelope; a message from a newer version
  is ignored.
- **Local database**: `Store.SCHEMA` + migrations; a database newer than the addon is set aside, never
  overwritten.
- Each character publishes its addon version: Guild › Officers shows who must update.
- **Open kinds** (D58): `gq` / `gev` (+ `ginv`; optional `fv` / `fc` carry the friends' rules, D67) are the only messages heard from players outside the guild
  (`open = true`): whisper only, authority "any", the handler trusts nothing but the sender's name.
- **Inventory requests**: the limit per asker grows with the number of record kinds (2 per kind), otherwise
  each new feature would shrink what a late member can catch up on.

## 14. Names for whispers and invites

Forever names have a space; a whisper target cannot. `Guild.WhisperName` replaces spaces with hyphens
("Bob-Doe", "Bob-Doe-12"), like GuildOS (`WhisperTarget`). Used for `/w`, invitations and addon whispers.
The test simulator now refuses a target with a space: the old form broke all catch-up by whisper. A copy
received second-hand (unconfirmed) is asked again from its author if they are online.
