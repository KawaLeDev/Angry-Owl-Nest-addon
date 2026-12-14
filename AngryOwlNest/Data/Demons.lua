-- Warlock demons: how to get each one on WoW Forever (1.60.1).
-- Facts from AllTheThings' WoW Forever database (MIT License, Copyright (c) 2026 AllTheThings WoW
-- Addon, https://github.com/ATTWoWAddon/AllTheThings), commit a28985d: quest ids, givers, levels,
-- objectives, Forever 1.60.1 client skill lines. Cross-checked 2026-12-14 with icy-veins.com WoW Forever
-- "Warlock class quests" (own words, nothing copied).
-- Text tokens, turned into game links by the page: {q:ID:Name} quest, {i:ID:Name} item, {s:ID:Name} spell.
-- Skills and ranks: Data/DemonSkills.lua (generated).
local _, ns = ...

ns.DemonData = {
    { key = "imp", name = "Imp", spell = 688, lvl = 1,
      how = {
          "Your first demon, from your starting zone's warlock trainer at level 1-4:",
          "Horde: {q:1485:Vile Familiars} (Valley of Trials, orcs and trolls) or {q:1470:Piercing the Veil} (Deathknell, undead).",
          "Alliance: {q:1598:The Stolen Tome} (Northshire) or {q:1599:Beginnings} (Coldridge Valley).",
      } },
    { key = "voidwalker", name = "Voidwalker", spell = 697, lvl = 10,
      how = {
          "Level 10 quest chain from your capital's warlock trainers:",
          "Orgrimmar: Gan'rul Bloodeye, {q:1501:Creature of the Void} (Tablet of Verga, Skull Rock, Durotar), then {q:1504:The Binding}.",
          "Undercity: Carendin Halgar, {q:1473:Creature of the Void} (Egalin's Grimoire, Tirisfal Glades), then {q:1471:The Binding}.",
          "Stormwind: Gakin the Darkbinder, {q:1688:Surena Caledon} (Surena's Choker, Elwynn Forest), then {q:1689:The Binding}.",
          "Each Binding: stand in the summoning circle, use the quest item, and defeat the Voidwalker.",
      } },
    { key = "succubus", name = "Succubus", spell = 712, lvl = 20,
      how = {
          "Level 20 quest chain from your capital's warlock trainers. Reward: the demon and a {i:22243:Small Soul Pouch}.",
          "Orgrimmar: {q:1507:Devourer of Souls} to Cazul, then Dogran's chain (The Barrens, Stonetalon) up to {q:1512:Love's Gift} and {q:1513:The Binding}.",
          "Undercity: {q:1476:Hearts of the Pure} (Godrick Farsan, two hearts), then {q:1474:The Binding}.",
          "Stormwind: {q:1738:Heartswood} (Takar the Seer, The Barrens; Heartswood in Ashenvale), then {q:1739:The Binding}.",
          "You can do both the Succubus and the Incubus: they share the same skills.",
      } },
    { key = "incubus", name = "Incubus", spell = 713, lvl = 20, skills = "succubus",
      how = {
          "Level 20 quest chain, the male twin of the Succubus (same skills). Reward: the demon and a {i:22243:Small Soul Pouch}.",
          "Orgrimmar: {q:65601:Love Hurts} (Cazul), {q:65610:Wish You Were Here} (Withered Scarf, Shadethicket, Stonetalon), then {q:65604:The Binding}.",
          "Undercity: {q:65593:Hearts of the Lovers} (Silverpine Forest and The Barrens), then {q:65597:The Binding}.",
          "Stormwind: {q:65602:What Is Love?} (Wooden Figurine, Ashenvale), then {q:65603:The Binding}.",
      } },
    { key = "felhunter", name = "Felhunter", spell = 691, lvl = 30,
      how = {
          "Level 30: your capital's warlock trainer sends you to Strahad Farsan in Ratchet (The Barrens).",
          "Seeking Strahad, then Tome of the Cabal 1 to 3 (Moldy Tome, Tattered Manuscript, Rods of Channeling in the Wetlands).",
          "Finish with {q:1795:The Binding (Felhunter)} in Ratchet. Reward: the demon and a {i:22244:Box of Souls} (16-slot bag).",
      } },
    { key = "infernal", name = "Infernal", spell = 1122, lvl = 50,
      how = {
          "Level 50, Felwood: Niby the Almighty, {q:7601:What Niby Commands}.",
          "{q:7602:Flawless Fel Essence}: one essence each from Azshara (Legashi satyrs), Jaedenar (Jaedenar Legionnaires) and the Blasted Lands (Felguard Sentries).",
          "{q:7603:Kroshius' Infernal Core}: put the Fel Fire on Kroshius' remains in northern Felwood and defeat him. Reward: Inferno and {i:18762:Shard of the Green Flame}.",
          "Each summon uses an {i:5565:Infernal Stone}.",
          "No skills to learn: the Infernal fights on its own. Hover Inferno for what it does.",
      } },
    { key = "doomguard", name = "Doomguard", spell = 18540, lvl = 60,
      how = {
          "Level 60, Blasted Lands: Daio the Decrepit at the Tainted Scar.",
          "{q:7581:The Prison's Bindings} (15 Satyr Blood) and {q:7582:The Prison's Casing} (5 Tears of the Hederine).",
          "{q:7583:Suppression}: trap a Doomguard Commander with the Glowing Crystal Prison. Reward: Ritual of Doom and {i:18602:Tome of Sacrifice}.",
          "Each ritual uses a {i:16583:Demonic Figurine} and needs party members to help. Hover Ritual of Doom for the details.",
          "No skills to learn: the Doomguard fights on its own.",
      } },
}

-- Where Grimoires are sold: the Demon Trainers (AllTheThings, demon trainers.lua).
ns.DemonTrainers = {
    Horde = "Kurgul (Orgrimmar), Martha Strain (Undercity), Kitha and Hraug (Durotar), Kayla Smithe and Gina Lang (Tirisfal Glades), Greshka (Swamp of Sorrows)",
    Alliance = "Spackle Thornberry (Stormwind), Jubahl Corpseseeker (Ironforge), Cylina Darkheart and Dane Winslow (Elwynn Forest), Dannie Fizzwizzle and Wren Darkspring (Dun Morogh)",
}
