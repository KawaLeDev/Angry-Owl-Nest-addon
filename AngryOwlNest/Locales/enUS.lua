local _, ns = ...
-- The add-on speaks English only (Kawa, 2026-12-10). English is the key
-- language; these are the few keys that are ids rather than text.
ns:AddLocale("enUS", {
    dungeon = "Dungeon", farm = "Farm", raid = "Raid", pvp = "PvP", other = "Other",
    tank = "Tank", heal = "Healer", dps = "DPS",
    yes = "I'm in", maybe = "Maybe", bench = "Bench", no = "Can't",
})
