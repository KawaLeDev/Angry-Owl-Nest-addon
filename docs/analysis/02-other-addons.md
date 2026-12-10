# Other open-source Forever guild add-ons

GitHub search of 9 December 2026 ("wow forever guild addon"). Read in detail: three repositories under the
MIT license. We keep the ideas and the facts checked in game; Nest's code is written from scratch.

| Repository | License | Size | What we keep |
|---|---|---|---|
| [Friftycode/leather-gear-solid](https://github.com/Friftycode/leather-gear-solid) | MIT | 19 k lines | The best document on the Forever API and trust between clients (`docs/forever-api.md`), multi-client safety tests |
| [Harl3yVT/gfoa-guildsync](https://github.com/Harl3yVT/gfoa-guildsync) | MIT | 15 k lines | Profession cooldowns, a "data only" add-on for the Discord bridge, discretion ("nothing intrusive") |
| [LUCA5G00N/dead-tired-addon](https://github.com/LUCA5G00N/dead-tired-addon) | MIT | 22 k lines | Inventory of every `C_*` function of the Forever beta client (`reference/SPEC_forever_namespaces.md`) |

Other repositories found, not read (no license or another one): GuildKompass (gold contributions),
borjes-magasin, yeahnahmate, monster-jam-bis (add-on + companion), guildsim (Windows assistant with signed
updates), KillOnSight (GPL-3.0), greenfang-toolkit (MIT).

---

## 1. Leather Gear Solid — trust, taken all the way

### Core principle
> "The game tells you who sent a message, not who wrote the record inside it."

- **Provenance.** An officer record (assignment, announcement, raid night, poll, setting) is believed only
  if it comes **from an officer's own add-on**. A member may relay a copy for people who log in later, but
  it is kept apart, marked "unconfirmed", and counts for nothing until an officer says the same.
- **A member's word.** A vote or an answer to a raid night counts only if the member's character sent it
  themselves (or an officer who counts it). A relayed copy stays "unconfirmed" everywhere.
- **Who is an officer** is only believed from the guild master, or an officer relaying the master's setting.
- **Timestamps:** a stamp more than 15 minutes in the future is refused.
- **Whispers:** read only from a guild member, under the roster's exact name.
- **Officer channel:** considered private only if rank rights guarantee it
  (`C_GuildInfo.GuildControlGetRankFlags(rank)[3]` = reads officer chat): officers are the unbroken run of
  ranks from the top that read officer chat, and no rank below reads it.
- **Received names cleaned** of escape codes (`|c`, `|T`, `|H`, line breaks): otherwise a name can show an
  icon, a colour or a link.
- **Forward compatibility:** an unknown setting key is kept and relayed as is (24 keys max, simple values,
  160-character texts), so a future version can add some.
- **Wish lists:** commitment by salted SHA-256 hash, published only at lock time ("commit-reveal").
  Reusable idea for secret votes.

### API facts checked in game
- **Forbidden to add-ons** (even on a click): changing a rank, writing a public or officer note, kicking,
  guild invites, changing the message of the day. The commands `/gpromote`, `/ginvite`… are said not to
  exist on Forever (note: Kawa confirmed in game on 2026-12-10 that typing `/ginvite` works). → Nest never
  offers these actions; at most it opens the game's guild window (`ToggleGuildFrame()`, out of combat).
- **Allowed**: roster (`GetGuildRosterInfo`: 8th value = officer note, 17th = GUID), `C_Club` (roles, main
  professions), reading the message of the day, guild chat on a click, whisper and group invite
  (`C_PartyInfo.InviteUnit(name)`), add-on messages, opening the guild window.
- `GUILD_ROSTER_UPDATE` comes with `canRequestRosterUpdate`: when true, the held list is stale and must be
  asked again (`C_GuildInfo.GuildRoster()`), at most every 10 s.
- `GetProfessions()` returns **fixed slots** (two main professions, then first aid, fishing, cooking) with
  `nil` in an empty slot: read by position, not with `ipairs`.
- `GetNumSkillLines` / `GetSkillLineInfo` only exist under `C_SkillInfo`.
- **Item links:** quality is a number (`|cnIQ4:`), random suffixes are "bonus IDs" (13th field = number of
  bonuses, then the bonuses). The enchant is the 2nd field. Its text is read through
  `C_TooltipInfo.GetHyperlink` (line of type `ItemEnchantmentPermanent`).
- An enchant put on a worn item does not fire `PLAYER_EQUIPMENT_CHANGED`: also listen to
  `ENCHANT_SPELL_COMPLETED` and `UNIT_INVENTORY_CHANGED`.
- `C_Timer.NewTicker` passes the ticker as the callback's first argument.
- Server rate: 10 messages at once, then 1 per second.
- Add-on whispers are not guaranteed: the add-on whispers itself to test it.

### Tests
`test/mock.lua` simulates a client; `test/safety.lua` runs **several clients** in the same process (an
officer, a member, a modified add-on, an old version) and checks what each can make the others believe. We
adopt this style.

## 2. GFoA Guild Sync — discretion and Discord bridge

- **"Nothing intrusive"**: no pop-up, no chat spam, no sound; everything is a tooltip line or a window you
  open yourself. Good default rule for Nest.
- **Crafters in tooltips**: "The guild can craft: Name (Tailoring 285)" on an item, "Reagent for: …" on a
  reagent. Very useful, cheap.
- **Profession cooldowns** read in the profession window: `C_TradeSkillUI.GetRecipeCooldown(recipeID)`,
  stored as the end time. Nest adds a passive read through `C_Spell.GetSpellCooldown` (present on Forever per
  dead-tired's inventory) — to check in game.
- **Discord bridge without an executable Lua file**: a second "data only" add-on (`GFoAGuildSyncBotData`,
  no code, just `## SavedVariables`) whose saved file is rewritten by the upload tool while the game is
  closed. The game loads it at start-up; the main add-on reads it. Members without the tool get this data
  relayed by an officer (whisper, parts). → A cleaner alternative to GuildOS's `Inbox.lua`. **Nest will
  reserve an add-on `AngryOwlNest_Bridge`** for this in phase 2.
- **Opt-in** sharing of personal stats (off by default, gold separate again).

## 3. dead-tired — the API inventory

`reference/SPEC_forever_namespaces.md` lists every `C_*` namespace and its functions on beta 1.60.1-69913.
Used to check that a function exists before calling it. Confirmed examples: `C_GuildBank.IsGuildBankEnabled`,
`C_Secrets.*` (27 functions), `C_Spell.GetSpellCooldown`, `C_TradeSkillUI.GetRecipeCooldown`,
`C_TradeSkillUI.GetProfessionInfoBySkillLineID`.

---

## Summary: safety rules kept for Nest

1. **The sender is the only truth.** We know who sent; we do not know who wrote. Each record carries an
   "author" and is **confirmed** only if the sender is the author, or an officer for an officer record.
2. **Channel:** guild data on GUILD only; whispers accepted only from a roster member; OFFICER channel only
   if rank rights make it private.
3. **Bounds everywhere:** raw message size, number of parts, decompressed size, table depth and item count,
   text length, timestamp ≤ now + 15 min.
4. **Schema per message kind**: known fields, checked types, the rest ignored (or kept as is and bounded for
   forward compatibility).
5. **Texts cleaned** of escape codes before display.
6. **Never a protected action** (ranks, notes, guild invites); chat actions only on a click.
7. **Secret values** tested before any use.
