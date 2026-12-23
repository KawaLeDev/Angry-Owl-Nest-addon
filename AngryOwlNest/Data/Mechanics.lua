-- Combat and stat rules of WoW Forever 1.60.1 at level 60 (Encyclopedia > Game mechanics, Kawa 2026-12-23).
-- Checked on Forever 2026-12-23, in our own words. Research and every source: knowledge/data/mechanics/game-mechanics.md.
--   stats       foreverdb.net (client tables, build 71542), Blizzard hotfix of Dec 1 (15 health per Stamina), swingtimer.com
--   resistance  Blizzard forum "Binary Spells Are Penalized Twice" and forever-spell-piercing.pages.dev (combat logs)
--   armor       kami-labs.fr (logs of level 60 players: 3,677 armor stops 40.1 %)
--   hit         askmrrobot.com (raid logs, Dec 9-15), Wowhead Forever; Spirit: askmrrobot.com (2,403 readings)
-- What only the original game documents is marked "old" on the page (M.OLD): never drop that mark without a Forever source.
local _, ns = ...

local M = {}
ns.Mechanics = M

M.CAP = 0.75          -- no hit loses more than 75 %, armor or resistance
M.BOSS = 63           -- a raid boss counts as level 63

-- Share of a spell stopped on average by `r` resistance, `level` = the caster's level.
-- Fitted by players on Forever logs: r / (r + K), K = 179 at level 20 and 417 at level 50, so 8 x level + 19.
function M.Resist(r, level)
    if r <= 0 then return 0 end
    return math.min(M.CAP, r / (r + 8 * (level or M.BOSS) + 19))
end
-- The original game's rule (still used by the character sheet): a straight line up to 75 %.
function M.ResistOld(r, level) return math.max(0, math.min(M.CAP, 0.75 * r / (5 * (level or M.BOSS)))) end
-- Share of a physical hit stopped by `a` armor, `level` = the attacker's level.
function M.Armor(a, level)
    if a <= 0 then return 0 end
    return math.min(M.CAP, a / (a + 400 + 85 * (level or M.BOSS)))
end
-- Chance of an attacker of `level` to land a critical hit on a level 60 with `defense`.
function M.CritTaken(defense, level) return math.max(0, 5 + 0.2 * ((level or M.BOSS) - 60) - 0.04 * (defense - 300)) end
-- Mana back per 5 seconds from Spirit, while not casting.
function M.SpiritRegen(s) return math.min(1.25 * s, 31.25 + 0.625 * s) end
-- Average extra damage of `p` Spell Piercing past the target's resistance, for a level 60 caster.
function M.Pierce(p) return p / (p + 8 * 60 + 19) end

M.ARMOR_CAP = 17265   -- 75 % against a level 63 attacker
M.BOSS_ARMOR = 3731   -- original game: most raid bosses

-- One line per class at level 60. str / agi = melee attack power per point, rap = ranged attack power per
-- Agility, crit / dodge = Agility for 1 %, int = Intellect for 1 % spell crit, block = Strength adds block value,
-- regen = share of the Spirit mana kept while casting, from talents.
M.classes = {
    DRUID   = { str = 2, agi = 0, cat = 1, crit = 20, dodge = 20, int = 60, regen = "Reflection: 50%" },
    HUNTER  = { str = 1, agi = 1, rap = 2, crit = 53, dodge = 26, int = 61, regen = "Bestial Discipline: 50%" },
    MAGE    = { str = 1, agi = 0, crit = 20, dodge = 20, int = 60, regen = "Arcane Meditation: 50%, Mage Armor: 50%" },
    PALADIN = { str = 2, agi = 0, crit = 20, dodge = 20, int = 60, block = true, regen = "Reverence: 30%" },
    PRIEST  = { str = 1, agi = 0, crit = 20, dodge = 20, int = 60, regen = "Meditation: 50%" },
    ROGUE   = { str = 1, agi = 1, rap = 2, rapUnsure = true, crit = 29, dodge = 14.5 },
    SHAMAN  = { str = 2, agi = 0, crit = 20, dodge = 20, int = 59, block = true, regen = "Mindfulness: 50%" },
    WARLOCK = { str = 1, agi = 0, crit = 20, dodge = 20, int = 61 },
    WARRIOR = { str = 2, agi = 0, rap = 2, rapUnsure = true, crit = 20, dodge = 20, block = true },
}
