-- Disenchanting results on WoW Forever (Encyclopedia > Disenchanting, Kawa 2026-12-15).
-- Facts, in our own table: what an item turns into depends on its QUALITY (green, blue, purple),
-- its ITEM LEVEL (not the level needed to wear it) and, for greens only, ARMOR or WEAPON.
-- Armor type (cloth, leather, mail, plate) and slot do not change the result.
-- Sources, cross-checked 2026-12-15: warcraft.wiki.gg "Disenchanting tables" (original game),
-- wow-professions.com/forever/disenchanting-guide, forevermastery.com/en/tools/disenchant (reads the
-- Forever client table ItemDisenchantLoot, build 1.60.1), forevergoldcraft.com. All agree.
-- Item ids checked in the Forever 1.60.1 item database (AllTheThings, MIT).
-- Drop chances are server-side: these are the published averages, not read from the game.
-- Nexus Crystals per purple (D165, 2027-01-02): item level 61 gives 1 on Forever, never 2. Above 61 no
-- Forever count exists: `unsure` rows keep the original game's numbers and the page says so.
-- Research notes: project file knowledge/professions/disenchanting-forever.md.
local _, ns = ...

local M = {
    STRANGE = 10940, SOUL = 11083, VISION = 11137, DREAM = 11176, ILLUSION = 16204,
    L_MAGIC = 10938, G_MAGIC = 10939, L_ASTRAL = 10998, G_ASTRAL = 11082, L_MYSTIC = 11134,
    G_MYSTIC = 11135, L_NETHER = 11174, G_NETHER = 11175, L_ETERNAL = 16202, G_ETERNAL = 16203,
    S_GLIMMER = 10978, L_GLIMMER = 11084, S_GLOW = 11138, L_GLOW = 11139, S_RADIANT = 11177,
    L_RADIANT = 11178, S_BRILL = 14343, L_BRILL = 14344, NEXUS = 20725,
}

-- name, game icon (used until the game gives the item's own icon), kind
local I = "Interface\\Icons\\INV_Enchant_"
local MATS = {
    [M.STRANGE] = { "Strange Dust", I .. "DustStrange", "dust" },
    [M.SOUL] = { "Soul Dust", I .. "DustSoul", "dust" },
    [M.VISION] = { "Vision Dust", I .. "DustVision", "dust" },
    [M.DREAM] = { "Dream Dust", I .. "DustDream", "dust" },
    [M.ILLUSION] = { "Illusion Dust", I .. "DustIllusion", "dust" },
    [M.L_MAGIC] = { "Lesser Magic Essence", I .. "EssenceMagicSmall", "essence" },
    [M.G_MAGIC] = { "Greater Magic Essence", I .. "EssenceMagicLarge", "essence" },
    [M.L_ASTRAL] = { "Lesser Astral Essence", I .. "EssenceAstralSmall", "essence" },
    [M.G_ASTRAL] = { "Greater Astral Essence", I .. "EssenceAstralLarge", "essence" },
    [M.L_MYSTIC] = { "Lesser Mystic Essence", I .. "EssenceMysticalSmall", "essence" },
    [M.G_MYSTIC] = { "Greater Mystic Essence", I .. "EssenceMysticalLarge", "essence" },
    [M.L_NETHER] = { "Lesser Nether Essence", I .. "EssenceNetherSmall", "essence" },
    [M.G_NETHER] = { "Greater Nether Essence", I .. "EssenceNetherLarge", "essence" },
    [M.L_ETERNAL] = { "Lesser Eternal Essence", I .. "EssenceEternalSmall", "essence" },
    [M.G_ETERNAL] = { "Greater Eternal Essence", I .. "EssenceEternalLarge", "essence" },
    [M.S_GLIMMER] = { "Small Glimmering Shard", I .. "ShardGlimmeringSmall", "shard" },
    [M.L_GLIMMER] = { "Large Glimmering Shard", I .. "ShardGlimmeringLarge", "shard" },
    [M.S_GLOW] = { "Small Glowing Shard", I .. "ShardGlowingSmall", "shard" },
    [M.L_GLOW] = { "Large Glowing Shard", I .. "ShardGlowingLarge", "shard" },
    [M.S_RADIANT] = { "Small Radiant Shard", I .. "ShardRadiantSmall", "shard" },
    [M.L_RADIANT] = { "Large Radiant Shard", I .. "ShardRadiantLarge", "shard" },
    [M.S_BRILL] = { "Small Brilliant Shard", I .. "ShardBrilliantSmall", "shard" },
    [M.L_BRILL] = { "Large Brilliant Shard", I .. "ShardBrilliantLarge", "shard" },
    [M.NEXUS] = { "Nexus Crystal", I .. "ShardNexusLarge", "crystal" },
}

-- Green (uncommon) items. dust / ess = { id, min, max }, shard = id (always 1).
-- armor / weapon = { dust %, essence %, shard % }.
local GREEN = {
    { lo = 5, hi = 15, req = "1-10", dust = { M.STRANGE, 1, 2 }, ess = { M.L_MAGIC, 1, 2 }, armor = { 80, 20, 0 }, weapon = { 20, 80, 0 } },
    { lo = 16, hi = 20, req = "11-15", dust = { M.STRANGE, 2, 3 }, ess = { M.G_MAGIC, 1, 2 }, shard = M.S_GLIMMER, armor = { 75, 20, 5 }, weapon = { 20, 75, 5 } },
    { lo = 21, hi = 25, req = "16-20", dust = { M.STRANGE, 4, 6 }, ess = { M.L_ASTRAL, 1, 2 }, shard = M.S_GLIMMER, armor = { 75, 15, 10 }, weapon = { 15, 75, 10 } },
    { lo = 26, hi = 30, req = "21-25", dust = { M.SOUL, 1, 2 }, ess = { M.G_ASTRAL, 1, 2 }, shard = M.L_GLIMMER, armor = { 75, 20, 5 }, weapon = { 20, 75, 5 } },
    { lo = 31, hi = 35, req = "26-30", dust = { M.SOUL, 2, 5 }, ess = { M.L_MYSTIC, 1, 2 }, shard = M.S_GLOW, armor = { 75, 20, 5 }, weapon = { 20, 75, 5 } },
    { lo = 36, hi = 40, req = "31-35", dust = { M.VISION, 1, 2 }, ess = { M.G_MYSTIC, 1, 2 }, shard = M.L_GLOW, armor = { 75, 20, 5 }, weapon = { 20, 75, 5 } },
    { lo = 41, hi = 45, req = "36-40", dust = { M.VISION, 2, 5 }, ess = { M.L_NETHER, 1, 2 }, shard = M.S_RADIANT, armor = { 75, 20, 5 }, weapon = { 20, 75, 5 } },
    { lo = 46, hi = 50, req = "41-45", dust = { M.DREAM, 1, 2 }, ess = { M.G_NETHER, 1, 2 }, shard = M.L_RADIANT, armor = { 75, 20, 5 }, weapon = { 20, 75, 5 } },
    { lo = 51, hi = 55, req = "46-50", dust = { M.DREAM, 2, 5 }, ess = { M.L_ETERNAL, 1, 2 }, shard = M.S_BRILL, armor = { 75, 20, 5 }, weapon = { 22, 75, 3 } },
    { lo = 56, hi = 60, req = "51-55", dust = { M.ILLUSION, 1, 2 }, ess = { M.G_ETERNAL, 1, 2 }, shard = M.L_BRILL, armor = { 75, 20, 5 }, weapon = { 22, 75, 3 } },
    { lo = 61, hi = 65, req = "56-60", dust = { M.ILLUSION, 2, 5 }, ess = { M.G_ETERNAL, 2, 3 }, shard = M.L_BRILL, armor = { 75, 20, 5 }, weapon = { 22, 75, 3 } },
}

-- Blue (rare) and purple (epic) items: r = { { id, %, min, max } }.
local BLUE = {
    { lo = 1, hi = 25, req = "1-20", r = { { M.S_GLIMMER, 100, 1, 1 } } },
    { lo = 26, hi = 30, req = "21-25", r = { { M.L_GLIMMER, 100, 1, 1 } } },
    { lo = 31, hi = 35, req = "26-30", r = { { M.S_GLOW, 100, 1, 1 } } },
    { lo = 36, hi = 40, req = "31-35", r = { { M.L_GLOW, 100, 1, 1 } } },
    { lo = 41, hi = 45, req = "36-40", r = { { M.S_RADIANT, 100, 1, 1 } } },
    { lo = 46, hi = 50, req = "41-45", r = { { M.L_RADIANT, 100, 1, 1 } } },
    { lo = 51, hi = 55, req = "46-50", r = { { M.S_BRILL, 100, 1, 1 } } },
    { lo = 56, hi = 65, req = "51-60", r = { { M.L_BRILL, 99.5, 1, 1 }, { M.NEXUS, 0.5, 1, 1 } } },
}

local PURPLE = {
    { lo = 40, hi = 45, r = { { M.S_RADIANT, 100, 2, 4 } } },
    { lo = 46, hi = 50, r = { { M.L_RADIANT, 100, 2, 4 } } },
    { lo = 51, hi = 55, r = { { M.S_BRILL, 100, 2, 4 } } },
    { lo = 56, hi = 60, r = { { M.NEXUS, 100, 1, 1 } } },
    { lo = 61, hi = 61, r = { { M.NEXUS, 100, 1, 1 } },
      note = "Seen on Forever: 50 Ironfeather Leggings out of 50 gave one crystal. The original game could give two." },
    { lo = 62, hi = 88, r = { { M.NEXUS, 100, 1, 2 } }, unsure = true,
      note = "Not confirmed on Forever: 1-2 is the original game's number. Item level 61 gives only one here, so count on one." },
}

ns.DisenchantData = {
    M = M, MATS = MATS, GREEN = GREEN, BLUE = BLUE, PURPLE = PURPLE,
    -- Reported by Forever players (Disenchantry add-on, from Wowhead's Forever data) and seen on
    -- Classic Era since 2019: green WEAPONS of item level 21-30 may give Greater Magic Essence
    -- instead of the Astral essences. Not confirmed by Blizzard: shown as a note, not in the table.
    WEAPON_NOTE = { lo = 21, hi = 30, id = M.G_MAGIC },
    -- Forever only (1.60.1): the Arcane Salvager camp item (Enchanting 140).
    SALVAGER = 279985,
    SPELL = 13262,               -- Disenchant
}
