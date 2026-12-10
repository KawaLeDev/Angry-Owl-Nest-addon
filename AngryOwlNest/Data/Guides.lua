----------------------------------------------------------------------
-- Angry Owl Nest - Built-in guide data (Raid > Guides)
--
-- What ships with the add-on: each instance with its facts, its bosses, and
-- the few strategies we can stand behind. The guild completes and corrects
-- it in game (Modules/Guides.lua): officers write, members propose.
--
-- Sources, checked December 2026 (raids opened on 9 December, so boss
-- tactics for the new raids are not written yet on purpose):
--   warcraft.wiki.gg (boss lists, sizes, entrances), Blizzard news (raid
--   dates), warcrafttavern.com (new dungeons and levels). Onyxia's tactic is
--   the Classic encounter, written in our words; Forever may have tuned it.
-- Text: { en = ..., fr = ... }. Ids are slugs; a boss page is "instance/boss".
----------------------------------------------------------------------
local _, ns = ...

local function boss(id, name, text) return { id = id, name = name, o = text } end

ns.GuideData = {
    {
        id = "barrow-deeps", kind = "raid", size = 10, level = "60",
        name = { en = "Barrow Deeps", fr = "Barrow Deeps (Profondeurs des Tertres)" },
        where = { en = "Under Mount Hyjal", fr = "Sous le mont Hyjal" },
        o = {
            en = "10 players, level 60, 8 bosses, no attunement. The old night elf prison that held Illidan, under Mount Hyjal.\n\n"
                .. "Three entrances: Mount Hyjal, Winterspring, and the deepest cavern of Blackmaw Hold (Azshara). "
                .. "One inner wing stays behind a locked door.\n\nEnd boss: Sonya Darkhallow.\n\n"
                .. "World buffs fall off when you enter a raid.",
            fr = "10 joueurs, niveau 60, 8 boss, pas d'accréditation. L'ancienne prison elfe de la nuit qui retenait "
                .. "Illidan, sous le mont Hyjal.\n\nTrois entrées : le mont Hyjal, Berceau-de-l'Hiver, et la caverne la "
                .. "plus profonde de Blackmaw Hold (Azshara). Une aile intérieure reste derrière une porte verrouillée.\n\n"
                .. "Boss de fin : Sonya Darkhallow.\n\nLes buffs mondiaux tombent en entrant dans un raid.",
        },
        bosses = {
            boss("deepscar-matriarch", "Deepscar Matriarch"),
            boss("khalith-the-dreadspinner", "Khalith the Dreadspinner"),
            boss("amethrax", "Amethrax"),
            boss("ravus-and-darlissa", "Ravus and Darlissa"),
            boss("elder-tangleclaw", "Elder Tangleclaw"),
            boss("well-of-sorrow", "Well of Sorrow"),
            boss("del-lynar-songwood", "Del'lynar Songwood"),
            boss("sonya-darkhallow", "Sonya Darkhallow"),
        },
    },
    {
        id = "hyjal-summit", kind = "raid", size = 20, level = "60",
        name = { en = "Hyjal Summit", fr = "Sommet d'Hyjal" },
        where = { en = "Peak of Mount Hyjal, near Nordrassil", fr = "Sommet du mont Hyjal, près de Nordrassil" },
        o = {
            en = "20 players, level 60, 13 bosses, no attunement. Not the Burning Crusade raid: new bosses, set after "
                .. "Archimonde's defeat, so old TBC guides do not apply.\n\n"
                .. "You start against an ancient guardian, then the raid chooses its own path across the mountain.\n\n"
                .. "End boss: Nythus the Dreambound.\n\nForever adds \"Natural\" flasks made for Mount Hyjal: Stamina plus "
                .. "a bonus that only works there (to confirm in game). World buffs fall off when you enter a raid.",
            fr = "20 joueurs, niveau 60, 13 boss, pas d'accréditation. Ce n'est PAS le raid de Burning Crusade : nouveaux "
                .. "boss, après la défaite d'Archimonde, donc les vieux guides TBC ne servent à rien.\n\n"
                .. "On commence contre un ancien gardien, puis le raid choisit son chemin à travers la montagne.\n\n"
                .. "Boss de fin : Nythus the Dreambound.\n\nForever ajoute des flacons « Natural » faits pour le mont "
                .. "Hyjal : Endurance + un bonus qui ne marche que là-bas (à confirmer en jeu). Les buffs mondiaux "
                .. "tombent en entrant dans un raid.",
        },
        bosses = {
            boss("bandalar", "Bandalar"),
            boss("time-lost-battalion", "Time-Lost Battalion"),
            boss("old-gloomlurker", "Old Gloomlurker"),
            boss("kathris-the-haunted", "Kathris the Haunted"),
            boss("elder-minderel", "Elder Minderel"),
            boss("council-of-thorns", "Council of Thorns"),
            boss("the-wild-king", "The Wild King"),
            boss("ancient-of-decay", "Ancient of Decay"),
            boss("sylvesteris-dusksong", "Sylvesteris Dusksong"),
            boss("gharalis-the-abyssal", "Gharalis the Abyssal"),
            boss("anara-chillwind", "Anara Chillwind"),
            boss("tracker-stillwind", "Tracker Stillwind"),
            boss("nythus-the-dreambound", "Nythus the Dreambound"),
        },
    },
    {
        id = "onyxias-lair", kind = "raid", size = 40, level = "60",
        name = { en = "Onyxia's Lair", fr = "Repaire d'Onyxia" },
        where = { en = "Dustwallow Marsh", fr = "Marécage d'Âprefange" },
        o = {
            en = "40 players, level 60, one boss: Onyxia, three phases, lots of fire damage.",
            fr = "40 joueurs, niveau 60, un seul boss : Onyxia, trois phases, beaucoup de dégâts de feu.",
        },
        bosses = {
            boss("onyxia", "Onyxia", {
                o = {
                    en = "Based on the Classic fight: Forever may have tuned it.\n\n"
                        .. "PHASE 1 (100 to 65 %): the tank turns her to face the back wall. Nobody in front (fire "
                        .. "breath) or behind (tail sweep). Everyone else on her sides.\n\n"
                        .. "PHASE 2 (65 to 40 %): she flies. Spread out (fireballs on random players). When she takes a "
                        .. "deep breath, get out of the line she will fly across. Whelps pour out of the side caves: "
                        .. "kill them fast, AoE.\n\n"
                        .. "PHASE 3 (below 40 %): she lands; tank picks her up at once, same placement as phase 1. She "
                        .. "fears the whole raid regularly: Fear Ward, Tremor Totem, Berserker Rage. Running in fear "
                        .. "on the cracks makes lava erupt: stay close together and away from the cracks.",
                    fr = "D'après le combat de Classic : Forever a pu le modifier.\n\n"
                        .. "PHASE 1 (100 à 65 %) : le tank la tourne face au mur du fond. Personne devant (souffle de "
                        .. "feu) ni derrière (coup de queue). Tout le monde sur ses flancs.\n\n"
                        .. "PHASE 2 (65 à 40 %) : elle s'envole. Écartez-vous (boules de feu sur des joueurs au hasard). "
                        .. "Quand elle prend une grande inspiration, sortez de la ligne qu'elle va survoler. Les "
                        .. "dragonnets sortent des grottes sur les côtés : tuez-les vite, en zone.\n\n"
                        .. "PHASE 3 (sous 40 %) : elle se pose, le tank la reprend tout de suite, même placement qu'en "
                        .. "phase 1. Elle fait fuir tout le raid régulièrement : Gardien de peur, Totem de séisme, Rage "
                        .. "berserker. Courir apeuré sur les fissures fait jaillir la lave : restez groupés, loin des "
                        .. "fissures.",
                },
                g = {
                    en = "Main tanks: fire resistance helps a lot.",
                    fr = "Tanks principaux : la résistance au feu aide beaucoup.",
                },
                c = {
                    en = "Greater Fire Protection Potion (tanks, and anyone in trouble). Usual flasks, elixirs and food.",
                    fr = "Potion de protection contre le Feu supérieure (tanks, et toute personne en difficulté). "
                        .. "Flacons, élixirs et nourriture habituels.",
                },
            }),
        },
    },
}

-- New Forever dungeons: level and place (warcrafttavern.com, Dec 2026). Bosses: to be added in game.
local NEW = {
    { "hall-of-thanes", "Hall of Thanes", "13-20", { en = "Under Ironforge", fr = "Sous Forgefer" } },
    { "ruins-of-lordaeron", "Ruins of Lordaeron", "15-22", { en = "Tirisfal Glades", fr = "Clairières de Tirisfal" } },
    { "excavation-site-wetlands", "Excavation Site: Wetlands", "26-33", { en = "Wetlands", fr = "Les Paluns" } },
    { "city-of-dalaran", "City of Dalaran", "28-35", { en = "Alterac Mountains", fr = "Montagnes d'Alterac" } },
    { "the-drowned-city", "The Drowned City", "35-42", { en = "Stranglethorn Vale", fr = "Vallée de Strangleronce" } },
    { "krol-dok-stronghold", "Krol'Dok Stronghold", "40-47", { en = "Riverglades", fr = "Riverglades" } },
    { "alcaz-island-prison", "Alcaz Island Prison", "48-55", { en = "Dustwallow Marsh", fr = "Marécage d'Âprefange" } },
    { "blackmaw-hold", "Blackmaw Hold", "55-60", { en = "Azshara", fr = "Azshara" } },
    { "shapers-terrace", "Shaper's Terrace", "58-60", { en = "Un'Goro Crater", fr = "Cratère d'Un'Goro" } },
}
for _, d in ipairs(NEW) do
    ns.GuideData[#ns.GuideData + 1] = { id = d[1], kind = "dungeon", size = 5, level = d[3],
        name = { en = d[2], fr = d[2] }, where = d[4], new = true, bosses = {} }
end

-- Classic dungeons (names only; the guild adds bosses and tips).
local CLASSIC = { "Ragefire Chasm", "Wailing Caverns", "The Deadmines", "Shadowfang Keep", "Blackfathom Deeps",
    "The Stockade", "Razorfen Kraul", "Gnomeregan", "Scarlet Monastery", "Razorfen Downs", "Uldaman",
    "Zul'Farrak", "Maraudon", "Sunken Temple", "Blackrock Depths", "Dire Maul", "Lower Blackrock Spire",
    "Upper Blackrock Spire", "Stratholme", "Scholomance" }
for _, name in ipairs(CLASSIC) do
    ns.GuideData[#ns.GuideData + 1] = { id = ns.Util.Slug(name), kind = "dungeon", size = 5,
        name = { en = name, fr = name }, bosses = {} }
end
