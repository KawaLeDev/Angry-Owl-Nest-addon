# Banlist, bank, orders, points: what others do

Study of 9 December 2026, for the banlist (done) and the next pages (Bank, Points, Orders). Code read, not
run. **License = what we may reuse**: MIT, we may take ideas and code with the notice; no license, "all
rights reserved" or AGPL: ideas only.

| Add-on | Topic | Client | License | For us |
|---|---|---|---|---|
| [Global Ignore List](https://github.com/IceyPop/GlobalIgnoreList) | ignore, chat filters | **Forever (16001)** + retail | none | ideas + Forever facts |
| [GuildSharedIgnore](https://github.com/avarishd/GuildSharedIgnore) | guild report list | Legion 7.3.5 | MIT | ideas (comparison) |
| [GBankClassic](https://github.com/GrumpyPlayer/GBankClassic) | "banker" characters | Classic | MIT | ideas for Bank |
| [CraftScan](https://github.com/pavenarius/CraftScanPvP) | orders spotted in chat | retail 12.0 | MIT | ideas for Orders |
| [CEPGP](https://github.com/sadsfae/CEPGP-Retail) | EP/GP points | retail | AGPL | ideas only |
| [BagSync](https://github.com/Xruptor/BagSync) | items of all your characters | all | all rights reserved | concept only, code not read |

## 1. WoW: Forever facts learnt (and applied)

Global Ignore List is the only one in the list that targets Forever explicitly; its special cases are gold:

- **`UnitName(unit)` returns "First", "Surname"**: the second value is the surname, not a realm. Our banlist
  only read the first: fixed with `Util.UnitName` (tested).
- **Right-click menus**: `contextData.name` + `contextData.server`; on a chat name there is no unit. Read with
  `Util.MenuName` (the "server" is taken as the surname if it has no digit or parenthesis). *To check in game.*
- **Secret values**: chat text and even the content of add-on messages can be secret (fights, PvP).
  CraftScan had to be forked for this. Our Transport tested the prefix before checking: fixed.
- Blizzard's ignore list "resets at every login" on Forever (per the author): one more reason to keep our
  own list.
- Global Ignore List enables its group finder tweaks **only** on MoP and retail, not on Forever: Forever's
  group finder is to be checked before touching it.

## 2. Banlist: comparison

| | GuildSharedIgnore | Global Ignore List | **Nest** |
|---|---|---|---|
| Sharing | guild, anyone can edit and delete everything | text export/import | guild, each signs their own |
| Deletion | anyone, tombstone | local | your own; an officer clears a name |
| Impersonation | possible (declared author name) | not applicable | refused (author = sender) |
| Alerts | group, filtered chat, invite declined | group, duel and invite declined | tooltip, group, invite, whisper |
| Group finder | hides and blocks "Invite" | colours red | *not yet* |

To remember:
- **Do not do as GuildSharedIgnore**: it replaces `InviteUnit` and removes lines from group finder lists. On
  a modern client, touching Blizzard's functions and data "taints" the interface and can block protected
  actions. Global Ignore List only uses `hooksecurefunc` (colouring, adding a tooltip line): the safe way.
- **Group invite**: we warn (`PARTY_INVITE_REQUEST`), we do not decline for the player. Done.
- **Alliances (later)**: Global Ignore List's text format (`GIL:TYPE:version:base64.checksum`, preview
  before import, 100 lines max) is a good model: an officer exports, the friendly guild's officer pastes and
  sees what they import. It also works through Discord.
- Side ideas: undo the last deletion; import the game's ignore list (done, D31).

## 3. Bank

- The real guild bank exists on Forever if `C_GuildBank.IsGuildBankEnabled()` (see `01-guildos.md` §5;
  GuildOS already reads it in detail).
- GBankClassic handles the other common case: **banker characters**. A banker is named by "gbank" in their
  **officer note**: only officers can write it, a free trust anchor (we read the note, never write it). It
  also records the banker's trades and mail (`TRADE_*`, `MAIL_*`) in a log: a base for "who gave what".
- It handles **requests** ("I would like 20 Mooncloth") that the banker fills by mail.
- For Nest: a banker's stock = their own record (already our trust model). Done (D28), with bankers named by
  officers in Guild › Officers.

## 4. Orders

- CraftScan spots requests in chat ("LF BS", item link) that one of our characters can craft, and alerts.
  A light Nest version is possible: in the **guild channel**, when a link to an item the guild can craft
  passes, show who can make it (like the tooltip). Always check `issecretvalue` on the text.
- A proper order = a record of the requester (item, quantity, who provides the reagents), which the crafter
  "takes" with their own record. Done (D35).

## 5. Points

- CEPGP writes points in **officer notes** (`GuildRosterSetOfficerNote`). Nest never changes the roster
  (safety rule): points are records written by officers (the "officer" authority already exists in Protocol).
- Idea kept: a **journal** readable by everyone (who gave or removed how much, why), and an optional
  "decay", decided by the guild.
