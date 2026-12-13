----------------------------------------------------------------------
-- Angry Owl Nest - Profession guides (Crafting > Guides), our own words.
--
-- WoW Forever changed recipe colours (skill-up thresholds), so Classic
-- leveling routes (wow-professions.com and others) give wrong steps here.
-- The page therefore reads "what to craft now" from the game itself
-- (Modules/ProfGuides.lua); this file only holds the Forever facts, checked
-- 2026-12-13 against two sources that agree:
--   games.gg "WoW Forever Professions Guide" (updated 12 Dec 2026)
--   senseos.gg "WoW Forever Profession Leveling Guide" (updated 28 Nov 2026,
--   client 1.60.1.71139)
-- plus Blizzard's hotfix notes (10 Nov, 11 Nov, 1 Dec 2026). Facts only,
-- rewritten; no text copied.
----------------------------------------------------------------------
local _, ns = ...

ns.ProfGuideData = {
    ranks = "- APPRENTICE: skill 1 to 75, from level 1.\n"
        .. "- JOURNEYMAN: skill 50 to 150, level 10 to craft.\n"
        .. "- EXPERT: skill 125 to 225, level 20 to craft.\n"
        .. "- ARTISAN: skill 200 to 300, level 35 to craft (Herbalism, Mining, Skinning: level 25). Cooking, First "
        .. "Aid and Fishing get Artisan from a quest at skill 225 and level 35.\n"
        .. "Your skill STOPS at 75, 150 and 225 until you visit a trainer.",
    colors = "- ORANGE: always a skill point.\n"
        .. "- YELLOW: usually one.\n"
        .. "- GREEN: rarely.\n"
        .. "- GREY: never.\n"
        .. "Forever moved the colour thresholds (Linen Bag is yellow at 30 here, at 70 in Classic): Classic "
        .. "leveling guides point to the wrong recipes. Trust the colours in your profession window, and the list "
        .. "above, which reads them.",
    perks = "- Two main professions, plus all three secondary ones (Cooking, Fishing, First Aid).\n"
        .. "- Legacy perks: WORKING OVERTIME (+10% chance of a skill point) and DEDICATED STUDY (+1 skill a day on "
        .. "your lowest profession).\n"
        .. "- Three beginner gathering books give +2 skill each, up to 15.\n"
        .. "- Every profession has three camp objects; some blueprints drop from dungeon bosses.\n"
        .. "- Craftsman's Writs are one-time quests now (Expert needs level 20, Artisan level 35).\n"
        .. "- Pairs that work: Mining + Skinning or Mining + Herbalism while leveling; Herbalism + Alchemy, "
        .. "Mining + Blacksmithing, Mining + Engineering, Skinning + Leatherworking, Tailoring + Enchanting.\n"
        .. "- Unlearn: K, then the X next to the profession.",
    -- Forever changes, by skill line id.
    lines = {
        [171] = "- Healing Potions moved to First Aid.\n- First camp object: Mana Well.\n"
            .. "- December hotfix: flasks and elixirs need fewer herbs; stat elixirs last 1 hour.",
        [164] = "- Coarse Grinding Stone gives skill points up to 90 (was 75; 10 Nov hotfix).\n"
            .. "- Armor and weapon specializations come from quests.\n"
            .. "- Camp objects: Sharpening Wheel first, then an Anvil.",
        [333] = "- First camp object: Enchanted Lute.\n"
            .. "- Disenchanting crafted raid items no longer gives a Malleable Essence of Nature.",
        [202] = "- First camp object: Reagent Bot.\n- Gnome engineers' gadgets backfire less often.",
        [165] = "- First camp object: Camp Tent.\n- The Tanning Rack needs skill 125.",
        [197] = "- First camp object: Faction Banner.\n"
            .. "- Five bags take one more bolt of cloth and hold more (11 Nov hotfix).",
        [185] = "- Campfires hold camp objects: Basic Campfire (skill 1) 3, Journeyman Campfire (skill 90) 5, "
            .. "Expert Campfire (skill 200) 10.",
        [129] = "- First camp object: First Aid Kit.\n- Healing Potions are First Aid recipes now.\n"
            .. "- Bandages and healing potions heal 25% more since 1 Dec.",
        [356] = "- First camp object: Fish Bowl (+8% to all stats at level 60).",
        [182] = "- First camp object: Incense Candle.\n- Tauren: Cultivation can double an herb they stand next to.",
        [186] = "- First camp object: Lodestone.\n- Starter areas have fewer Poor Copper Veins.",
        [393] = "- First camp object: Camp Chair.\n- A creature can be skinned only once.",
    },
    sources = "games.gg (12 Dec 2026), senseos.gg (28 Nov 2026), Blizzard hotfix notes. Checked 13 Dec 2026.",
}
