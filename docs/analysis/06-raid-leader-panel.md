# Raid leader panel: research (2026-12-11)

Kawa's ask: a panel for the raid leader that sums up who is ready (buffs, consumables) for the whole group.
Research only, nothing built yet.

## 1. What already exists in the add-on

**Raid › Pre-raid check** (`Modules/RaidCheck.lua`, `UI/Pages/Raid.lua`) already does half of it:

- Anyone clicks **Run the check** (out of combat). Each group member with the add-on answers with their own
  durability, flask yes/no, Well Fed yes/no, item level and add-on version.
- Members without the add-on show "no answer" / "not in the guild".
- **Post what is missing in group chat** posts one summary line (click = allowed by Blizzard policy).

Gaps:

- No class buffs (Fortitude, Mark of the Wild, Intellect, Spirit, Shadow Protection, Blessings).
- Flask list is the 4 classic flasks only (17626-17629). The new Forever "natural" flasks (Alchemy 300) are
  missing: their spell ids still need to be read in game.
- No elixirs, weapon oils/stones, soulstone, resistance gear.
- No role gate: anyone can run it.

## 2. What the game lets an add-on read (WoW Forever, Midnight client, Interface 16001)

| Data | Without our add-on on the member | Source |
| --- | --- | --- |
| Buffs on raid members (`C_UnitAuras` on `raidN`) | **Yes, out of combat.** Secret during combat, boss encounter or PvP | warcraft.wiki.gg "Secret aspects" (SecretWhenUnitAuraRestricted); RaidBuffStatus Forever does it today |
| Flask / elixir / food buff | Yes (they are buffs) | same |
| Durability | **No** (only your own items) | game API; RaidBuffStatus Forever also needs the member to run it |
| Item level of others | Only by inspecting each one (slow, range-limited) | our add-on already reports it |
| Leader / assistant | Yes: `UnitIsGroupLeader`, `UnitIsGroupAssistant` | standard API |
| Bags (potions, reagents, soul shards) | **No** | needs our add-on |

Rule of thumb: buffs work for everyone out of combat; anything in bags or gear needs our add-on.
In combat or during a boss, nothing on other players can be compared (secret values): the panel freezes
and refreshes after the fight. `Util.Readable` already guards this.

## 3. Existing add-ons (CurseForge, checked 2026-12-11)

- **RaidBuffStatus Forever** (updated 2026-11-24, ~5k downloads): class buffs, blessings, food, flasks,
  elixirs, weapon buffs, soulstone, durability, missing gear. Pauses in combat. Durability and soulstone
  need other members to run it. https://www.curseforge.com/wow/addons/raidbuffstatus-forever
- Many small Forever buff checkers (ForeverBuffChecker, Party Buff Tracker Forever, Druid Buffs Forever...).

So a full buff checker already exists. Our value is what they do not do: guild context (who is a member,
attendance, points), our add-on's private data (durability, bags), and one panel with the rest of the raid
tools.

## 4. Who gets the panel

Proposal: shown to the **raid leader and assistants** (read live from the group), plus **officers** at any
time. Members keep seeing their own line only. Nothing to configure (D29).

## 5. Proposal (v1, small)

1. Rename the page **Raid › Leader panel**, visible to leader/assist/officers.
2. Add a **Buffs** column read directly from each raid member (works even without our add-on): missing
   Fortitude, Mark, Intellect, Spirit, Shadow Protection, Blessings, by class present in the raid.
3. Add the Forever natural flasks to the flask list (ids to read in game first).
4. Keep durability, item level and version from our add-on's answers.
5. Auto-refresh out of combat; freeze in combat.

Later (not v1): potions/reagents count from bags (needs our add-on), soulstone, world-buff note.
