----------------------------------------------------------------------
-- Angry Owl Nest - Profession cooldowns on WoW: Forever
--
-- What each cooldown makes and consumes, to estimate its passive income.
-- The duration is read from the game (C_Spell.GetSpellCooldown); `hours`
-- is the published value, used only before the first reading.
--
-- Sources: Data/Recipes.lua (the client's tables, via GuildOS's catalog)
-- for crafted items and reagents; warcraft.wiki.gg and Wowhead (Nov.-Dec.
-- 2026) for the Forever durations. Marked `check = true`: deduced, to be
-- confirmed in game.
----------------------------------------------------------------------
local _, ns = ...

ns.CooldownData = {
    -- Tailoring: Mooncloth, 2 Felcloth -> 1 Mooncloth, 95 h on Forever.
    [18560] = { line = 197, hours = 95, makes = { [14342] = 1 }, uses = { [14256] = 2 } },
    -- Alchemy: Transmute Arcanite, Thorium Bar + Arcane Crystal -> Arcanite Bar, 47 h.
    [17187] = { line = 171, hours = 47, makes = { [12360] = 1 }, uses = { [12359] = 1, [12363] = 1 },
                group = "transmute" },
    -- Alchemy: Transmute Legionite (Forever only), Heavy Thorium Bar + Fel Crystal -> Legionite Bar, 47 h.
    -- Identified in the catalog by its category, skill and reagents.
    [1317279] = { line = 171, hours = 47, makes = { [251290] = 1 }, uses = { [251291] = 1, [248819] = 1 },
                  group = "transmute", check = true },
    -- Leatherworking: Salt Shaker, Deeprock Salt -> Refined Deeprock Salt, 71 h. The cooldown is the item's
    -- (15846), read with the item cooldown API; 19566 is its use spell, kept as the key.
    [19566] = { line = 165, hours = 71, makes = { [15409] = 1 }, uses = { [8150] = 1 }, item = 15846, check = true },
    -- Alchemy: essence transmutes, 23 h on Forever (an hour shorter than Classic).
    [17559] = { line = 171, hours = 23, makes = { [7078] = 1 }, uses = { [7082] = 1 }, group = "transmute", check = true },
    [17560] = { line = 171, hours = 23, makes = { [7076] = 1 }, uses = { [7078] = 1 }, group = "transmute", check = true },
    [17561] = { line = 171, hours = 23, makes = { [7080] = 1 }, uses = { [7076] = 1 }, group = "transmute", check = true },
    [17562] = { line = 171, hours = 23, makes = { [7082] = 1 }, uses = { [7080] = 1 }, group = "transmute", check = true },
    [17563] = { line = 171, hours = 23, makes = { [7080] = 1 }, uses = { [12808] = 1 }, group = "transmute", check = true },
    [17564] = { line = 171, hours = 23, makes = { [12808] = 1 }, uses = { [7080] = 1 }, group = "transmute", check = true },
    [17565] = { line = 171, hours = 23, makes = { [7076] = 1 }, uses = { [12803] = 1 }, group = "transmute", check = true },
    [17566] = { line = 171, hours = 23, makes = { [12803] = 1 }, uses = { [7076] = 1 }, group = "transmute", check = true },
}

-- The auction house cut taken from a sale.
ns.AH_CUT = 0.05
