# GuildOS analysis — what we keep, what we fix

Study of the repository `danielcosta42/guildos`, commit `6f17065` (8 December 2026), MIT license.
Size: ~200,000 lines of Lua without libraries (Core 13 k, Modules 75 k, UI 54 k, Locales 53 k), 106 modules,
68 interface files, 298 test scripts under `tools/`.

This document is the project's memory of Angry Owl Nest's study. We do not copy the code: we note the
mechanisms, the traps they found in game, and what we do better.

---

## 1. Facts about WoW: Forever learnt by GuildOS (the most valuable)

Source: `docs/forever/README.md`, ADRs in `.memory/decisions.md`, and the code.

| Fact | Consequence for us |
|---|---|
| The client is the retail client (Midnight engine) with the game type `camelot`. Neither `classic` nor `mainline`. | We code against the retail API. No Classic shim loads (`UnitBuff`, `GetTalentInfo` missing). |
| `## Interface: 16001` (`GetBuildInfo` rule for 1.60.1). | TOC: `## Interface: 16001`. |
| No realms. A name is "First Surname". The sender of an add-on message is written "First-Surname" (hyphen). | Our character key is never "Name-Realm". We normalize space ↔ hyphen in one function. |
| `GetRealmName()` can return nil or "". | Never concatenate a realm. |
| ~4,000 API entries have "secret" values (Secret Values). Comparing, concatenating, indexing or computing on a secret raises an error. `UnitName`, `UnitClass`, `UnitGUID`, `UnitStat`… can be secret. | Every unit or chat read goes through an `IsSecret` guard (via `issecretvalue`/`canaccessvalue` when they exist). |
| `CHAT_MSG_GUILD`, `WHISPER`, `SYSTEM`… arrive secret during a "chat lockdown" (boss encounter, M+, PvP match). `CHAT_MSG_ADDON` is not marked secret. | We never read chat for logic. Add-on messages stay reliable. |
| `SendAddonMessage` refuses a secret argument and returns `Enum.SendAddonMessageResult` (11 = `AddOnMessageLockdown`). | Our transport reads the return code and queues again. |
| `SendChatMessage` (guild channel), invitations and `/who` need a player click; from a timer: "Interface action failed because of an AddOn". | No action that writes to chat or invites is started by a timer. Always a button. |
| Classic profession API gone (`GetNumTradeSkills`, `GetTradeSkillInfo`, `GetCraftInfo`…). Forever has `C_TradeSkillUI`. | See §4. |
| Tooltips: `OnTooltipSetItem` no longer exists. Use `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, fn)`. | Same for us. |
| Global `InviteUnit`, `GetItemQualityColor`, `GetItemCount` removed → `C_PartyInfo.InviteUnit`, `C_Item.*`. | Minimal compatibility layer from the start. |
| Talents: one trait tree per class (`C_ClassTalents`, `C_Traits`), the three classic trees side by side (columns more than 2200 apart in `PosX`). | For the shown "spec", count points per position band. Later. |
| The guild is a "club": `C_Club.GetGuildClubId()`, guild chat history readable through `C_Club` outside lockdown. | Future option (news feed). |
| Guild bank: present if `C_GuildBank.IsGuildBankEnabled()` answers true. Log limited to 25 lines per tab. | Our bank module tests this function and sleeps otherwise. |
| SavedVariables did not reload on an old beta (fixed). `ReloadUI()` is protected. | A "Save" button does the `/reload` on the player's click. |
| The player can choose a "classic" or "modern" interface (`C_GameRules`). | Our window does not depend on Blizzard's atlases. |
| Maximum level: 60. | Constant read from one place. |
| Trial and veteran accounts: cannot send add-on messages (patch 12.1.7, 1 Dec 2026). | "Read only" mode shown, without error. |

## 2. GuildOS architecture

- **One global** `GuildOS`, sub-tables per module (`GuildOS.CommSystem`, `GuildOS.GuildBank`…). Loaded in
  `.toc` order. Each module has `Initialize()`, called by `Core:_InitModules()` under `pcall` (a failing
  module does not stop the others from starting — ADR-0012). Good idea, kept.
- **Database per guild**: `GuildOSDB["GuildName-Realm"]`, plus a `_noguild` database when the character has
  no guild. Defaults copied on resolve. Migrations case by case, scattered across modules.
- **Session state** in `GuildOS.State` (not saved).
- **Localization**: `GuildOS.L["English key"]` with a metatable fallback. 10 languages.
- **Compat**: 4,200 lines wrapping every version-sensitive call (Anniversary, Forever, Retail).
- **UI**: one window, tabs ("rooms"), theme by colour tokens + textures generated in Python
  (`tools/salao_art.py`) for rounded corners and gradients. Two skins.
- **Tests**: `luajit` with a simulated client (stubs of `CreateFrame`, `C_Timer`…), one script per topic
  (`tools/*.lua`), including "mutation" tests to check the guards matter.

Their own notes (`.local-memory/current-architecture.md`) list the flaws they could not fix because of the
size: direct database access everywhere, "magic" message-type strings, a Core with 6 responsibilities, no
event bus, no cap on SavedVariables growth.

**Lesson:** a project that grows without boundaries becomes impossible to refactor. We set the boundaries
on day 1: event bus, data store per module, versioned protocol, validation schemas.

## 3. Synchronization (CommSystem + SyncService)

### Transport
- One add-on prefix. Libraries: `LibSerialize` (binary serialization), `LibDeflate` (compression +
  `EncodeForWoWAddonChannel`), `ChatThrottleLib` (rate), `AceComm-3.0`.
- Short message: `"S:" .. encoded`. Long: `"M:<id>:<i>:<n>:<part>"`, reassembled on receipt, expired after
  N seconds without a part.

### Envelope v2 (`SyncService`)
`{ v, id, av, dom, act, ts, rev, pv, src, data }` — protocol version, message id, add-on version, domain,
action, timestamp, revision, payload version, origin.

- De-duplication by `id` (set of the last 500).
- Revision per entity: "the highest wins". For concurrent officer writes, revision =
  `max(server time, last + 1)`, ties broken deterministically (`Wins`).
- **Officer domains**: accepted only from an officer AND on the GUILD channel (a same-name player from
  another realm could whisper pretending to be the officer — bugs #78, #81).
- **Member actions allowed per domain** (allow-list): a global action word had let a member promote
  themselves to officer everywhere (bug #108).
- **OFFICER channel domains**: private notes sent only on the officer channel, never to a member.
- **"GUILD only" domains**: never by whisper.
- Optional ACK + one retry for critical messages.
- Paced send queue (0.15 s) to avoid stutter at login; deferred processing queue for heavy domains
  (professions), out of combat.

### What is weak (we fix)
1. **Unbounded parts.** `total` and `idx` are neither capped nor checked (`idx` can exceed `total`). A
   malicious peer can grow memory. → Cap on parts, `1 ≤ idx ≤ total`, cap on pending messages per sender.
2. **Unbounded decompression.** `DecompressDeflate` without a max size: a small payload can decompress into
   something huge (decompression bomb). → Compressed and decompressed sizes capped.
3. **Deserialization without schema.** `StoreReceivedData` merges any received key into the member's record
   (`existing[k] = v`). → Each domain validates its payload with a schema (types, lengths, bounds) and copies
   only known fields.
4. **Member record accepted by whisper.** The "broadcast" of character data is accepted on any channel
   (tied to the sender's name, but a non-member can whisper). → Member data: GUILD only, and the sender must
   be in the roster.
5. **Donation points computed from a ledger fed by members.** Bank log reads shared by any member enter the
   ledger; an officer then awards points from it. So a member can forge a "deposit" line and get credited.
   → Each line keeps its source; only lines **read by an officer themselves** (or relayed by an officer)
   give points.
6. **"Highest revision wins" without a cap.** A huge revision sent by a compromised officer blocks the
   entity forever. → Revision capped at `server time + margin`.

## 4. Professions (the best part of GuildOS)

ADR-0022, `Modules/Professions.lua`, `Data/ProfCatalogForever.lua` (generated by `tools/prof_catalog.py`
from the client's DB2 tables through wago.tools).

- `GetProfessions()` + `GetProfessionInfo(i)` give professions and ranks **without opening a window**.
- `IsPlayerSpell(recipeID)` says whether a recipe is known, and matches the profession window's list exactly
  (while `C_SpellBook.IsSpellInSpellBook` does not).
- So: a **static catalogue** of every Forever recipe (per skill line) + an `IsPlayerSpell` loop = all known
  recipes, without a player click.
- Keys: profession by **skill line id** (171 = Alchemy, 197 = Tailoring…), recipe by **spell id**. Never by
  name (names depend on the language).
- Sync: one summary per profession with an **Adler-32 hash** of the sorted recipe list; the full list is
  only sent when the hash changes. Very thrifty.
- The catalogue must be regenerated at every build; learnt recipes missing from the catalogue are added as
  "extra" when the window is opened.
- Members without the add-on: main professions visible through the Communities roster (without rank).

**We take this approach as is** (and the MIT catalogue, credited), or regenerate ours on the same principle.

**What GuildOS does not do** and Horadrim Codex does: **cooldowns** (Mooncloth, Arcanite transmute, Salt
Shaker). We add it: `C_Spell.GetSpellCooldown(spellID)` read out of combat, at login and after each craft,
stored as the server end time.

## 5. Guild bank

- Reading tabs (`QueryGuildBankTab`, `GetGuildBankItemInfo`), gold and logs (`QueryGuildBankLog`,
  `GetGuildBankTransaction`, `GetGuildBankMoneyTransaction`).
- The game's log has no id and no absolute time ("N hours ago"), and keeps only 25 lines per tab. GuildOS
  rebuilds a **ledger** without duplicates: aligning the new read with the end of what is known, then
  matching equal lines less than N hours apart, and a deterministic line id (`lid`)
  ("tab:type:item:count:gold:hour#n"). Two identical deposits in the same hour stay two lines. A line without
  a name (not yet resolved by the game) merges with its named twin.
- Features: inventory viewable from anywhere, needs set by officers, item requests, tab sorting (a move =
  a withdrawal for the game), bank tax, points for donations.

**We take the ledger algorithm** (the hardest part to get right), with the source of lines added (see §3,
point 5).

## 6. Points (DKP/EPGP)

`Modules/Points.lua` (3,000 lines). **Event journal**: each gain/spend is an entry with a unique `opId`,
applied once everywhere (idempotent), published as a "delta"; officer snapshot for late members. Weekly
caps per reason, decay, etc.

**We keep the "idempotent operation journal" model** for our contribution points. Not EPGP (loot stays with
Raid Night Forever + Gargul).

## 7. Companion and website

- **Export**: a string `"GOSCOMP1:" .. EncodeForPrint(CompressDeflate(json))` to copy-paste (versioned,
  17 documented versions).
- **Import**: `"GOSROST1:"` the other way.
- **Inbox.lua**: a Lua file **in the add-on folder** that the companion rewrites (`GuildOSInbox = {...}`)
  and the game loads on `/reload`. Same principle as TSM's AppHelper. Risk: it is code run by the game; the
  companion must write data only, with strict escaping.

**We plan now**: a `Bridge` module that reads `AngryOwlNestInbox` (external data, schema-validated like
everything from the network) and a versioned export. The companion comes later.

## 8. Interface

Theme by colour tokens, skins, generated textures. One window, tabs. Too much: exactly the user's complaint
("too much stuff, ugly").

**For Nest:** few sections, flat modern black and gold design, readable type, a "Players" section centred on
the person and their characters.

## 9. Good practices to copy

- Each module starts under `pcall`; a failure is listed (`/nest status`) without blocking the rest.
- Coalesced UI refreshes (at most once every N seconds) — avoids stutter.
- Deferred work queues out of combat for heavy processing.
- Tests outside the game with `luajit` and a simulated client, including "secret values" that raise on
  every use.
- "Trust" tests (`tools/comm-trust.lua`): check a member cannot send an officer message.
- Strict `.luacheckrc`.
- CurseForge publishing with `BigWigsMods/packager` (flavour `forever`, alias `camelot`).
