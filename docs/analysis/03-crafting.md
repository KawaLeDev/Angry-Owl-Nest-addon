# Crafting: how existing add-ons do it

Study of 9 December 2026, before coding Nest's Crafting section.
Repositories read: GuildOS (MIT), GuildForge (public domain), Ultimate Profession Master (MIT).
Read for ideas only: Terynas's ProfessionMaster (all rights reserved, nothing is taken).

| Add-on | License | Size | Approach |
|---|---|---|---|
| [GuildOS](https://github.com/danielcosta42/guildos) | MIT | 200 k lines (whole add-on) | Static catalogue + `IsPlayerSpell`, no click needed |
| [GuildForge](https://github.com/TheFrosty02/GuildForge) | Public domain (Unlicense) | 4,200 lines, one file + Python Discord bot | Reads the profession window; lists per profession, deltas, shared reagents |
| [Ultimate Profession Master](https://github.com/Pimptasty/TOGProfessionMaster) | MIT | 70 k lines, Ace3 | "Hash then fetch" sync by leaves, tabs Browser / Guild / Cooldowns / Missing recipes / AH profit |
| [ProfessionMaster](https://github.com/Terynas/ProfessionMaster) | All rights reserved | 8.5 k lines | Browser of your own alts' professions; no guild |

## 1. Reading a character's recipes

| Method | Who | Advantage | Limit |
|---|---|---|---|
| `IsPlayerSpell(recipeID)` on a catalogue of every Forever recipe | GuildOS, **Nest** | Nothing to open: everything is read at login | The catalogue must be regenerated when Blizzard adds recipes |
| Profession window (`C_TradeSkillUI.GetAllRecipeIDs` + `GetRecipeInfo`) | GuildForge, UPM | Also gives reagents and icon | The player must open each profession once |

**Nest's choice:** catalogue + `IsPlayerSpell` (already in place), and in addition, when the window is open,
recipes missing from the catalogue are added (new ones). GuildOS's catalogue also holds each recipe's
**reagents** and **required skill**: we keep them, so Nest does not need to send reagents between players
like GuildForge.

## 2. Syncing

- **GuildForge**: one short presence message per player; recipe lists (`L|`/`M|`) are only sent when they
  changed (hash); learning a recipe sends just the delta (`U|old~new~+id`); a recipe's reagents are sent
  once for the whole guild. Two prefixes: a fast one for presence, a slow one for lists.
- **UPM**: a hash tree (one leaf per profession and per character, aggregates per guild), exchanging hashes
  then asking only for the different leaves. Their note: never re-stamp data that did not change, or a stale
  relay "wins" against the owner.
- **Nest**: one `prof` record per character, revision = server time, `{count, digest}` summary per kind in
  the `hello`, inventory then request of only the newer records. Same principle, already tested. The
  revision only changes when the content changes (comparison of the encoded text): UPM's lesson is respected.

**Weakness seen in GuildForge:** `senderMatches` accepts any message when the sender's name is "secret"
(chat lockdown). Nest instead refuses any message whose sender is unreadable.

## 3. Cooldowns

- UPM reads `GetSpellCooldown` at login and on `BAG_UPDATE_COOLDOWN`. Transmutes form their own group
  (shared cooldown).
- **Salt Shaker:** this is an **item** cooldown (15846), not a spell. UPM reads it with
  `C_Container.GetItemCooldown`, then `C_Item.GetItemCooldown`, and only treats an empty answer as "ready"
  after trying both. **Nest fixes its reading accordingly** (it read spell 19566).

## 4. Interface: what works

- **GuildForge, home**: guild news (skill milestones, first recipe learnt in the guild), who is online with
  the add-on, ready cooldowns.
- **GuildForge, per profession**: crafters ranked by skill with a bar coloured by tier (Apprentice,
  Journeyman, Expert, Artisan), green dot if online, last login otherwise. Click a crafter = only their
  recipes.
- **Expanded recipe**: reagents with "what I have / what is needed", an "Ask a crafter" button (whisper
  prepared to the best online crafter), Shift-click link in chat.
- **Tooltips**: "Craftable by" on the item, "Used for" on the reagent, at most three names (online first)
  then "+N".
- **Recipes nobody has**: GuildForge learns them by visiting trainers; Nest has them directly from its
  catalogue.
- **Requests board** (GuildForge) and **orders** (GuildOS): later.
- **Everything by id**: names shown in each player's language.

## 5. What Nest does for v0.2 (Crafting)

1. **Guild recipes**: filter by profession (with the number of crafters), search, "online" and "nobody has
   it" filters; a recipe = its name, quality, crafters. Detail: required skill, reagents with what I carry,
   crafters (online first), a "Whisper" button that prepares the message without sending it.
2. **Crafters**: per profession, members ranked by skill, bar and tier, online, number of recipes; click =
   their profile.
3. **Item tooltip**: "Angry Owl: Ana, Bob +2" (online first), can be turned on or off in Settings.
4. **Salt Shaker** read as an item cooldown.

Later: orders, requests, guild news, AH profit per recipe.
