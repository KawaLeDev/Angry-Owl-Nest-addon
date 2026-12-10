----------------------------------------------------------------------
-- Angry Owl Nest - Built-in guide data (Raid > Guides)
--
-- What ships with the add-on: each instance with its facts, its bosses, and
-- the few strategies we can stand behind. The guild completes and corrects
-- it in game (Modules/Guides.lua): officers write, members propose.
--
-- The raid text is the guild's notes from 10 December 2026, the day after
-- the raids opened, in our own words: docs/raids/*.md lists the sources
-- (first kill logs and videos, game files). It is marked unverified and
-- shown with a warning until officers confirm or replace it in game.
-- Text: { en = ..., fr = ... }. Ids are slugs; a boss page is "instance/boss".
----------------------------------------------------------------------
local _, ns = ...

-- Boss pages: { o = text, g = gear, c = consumables }, each { en, fr }.
local function boss(id, name, t) return { id = id, name = name, o = t } end
local function T(en, fr) return { en = en, fr = fr } end
-- Text marked "unverified": shown with a warning in the page (date of the notes).
local UNVERIFIED = "2026-12-10"

ns.GuideData = {
    {
        id = "barrow-deeps", kind = "raid", size = 10, level = "60", unverified = UNVERIFIED,
        name = T("Barrow Deeps", "Barrow Deeps (Profondeurs des Tertres)"),
        where = T("Under Mount Hyjal", "Sous le mont Hyjal"),
        o = T("10 players, level 60, 8 bosses, no attunement. Illidan's old prison under Mount Hyjal. Entrances: "
            .. "Mount Hyjal, Winterspring, the bottom of Blackmaw Hold (Azshara).\n\n"
            .. "THE LOCKED DOOR: the first 5 bosses (Chillhowl, Elder Tangleclaw, Khalith, Well of Sorrow, Amethrax) "
            .. "each drop a shard. With enough reputation with The Watchers, the 5 shards make the Brooch of the "
            .. "Wardens, which opens Vord'anaar Prison: Del'lynar Songwood, Ravus and Darlissa, Sonya Darkhallow.\n\n"
            .. "Starter group: 2 tanks, 3 healers, 5 DPS. Bring poison and curse removal.\n\n"
            .. "Before release the first boss was called Deepscar Matriarch; the game says Chillhowl.",
            "10 joueurs, niveau 60, 8 boss, pas d'accréditation. L'ancienne prison d'Illidan sous le mont Hyjal. "
            .. "Entrées : mont Hyjal, Berceau-de-l'Hiver, le fond de Blackmaw Hold (Azshara).\n\n"
            .. "LA PORTE VERROUILLÉE : les 5 premiers boss (Chillhowl, Elder Tangleclaw, Khalith, Well of Sorrow, "
            .. "Amethrax) donnent chacun un éclat. Avec assez de réputation The Watchers, les 5 éclats forment la "
            .. "Broche des Gardiens, qui ouvre la prison de Vord'anaar : Del'lynar Songwood, Ravus et Darlissa, "
            .. "Sonya Darkhallow.\n\nPour débuter : 2 tanks, 3 soigneurs, 5 DPS. Prendre de quoi retirer poisons "
            .. "et malédictions.\n\nAvant la sortie, le premier boss s'appelait Deepscar Matriarch ; le jeu dit "
            .. "Chillhowl."),
        bosses = {
            boss("chillhowl", "Chillhowl", {
                o = T("A yeti, one phase, a race (3 to 5 min). Killed on opening night.\n\n"
                    .. "- RIME SLAM on the tank adds a Bitter Cold stack (+2% damage, never falls off): 2 tanks, swap "
                    .. "around 10 stacks.\n"
                    .. "- SNOWLDER TOSS: a snowball on one player (shown in advance), 5 yd knockback. Move when the "
                    .. "cast ends; everyone 5 yd apart.\n"
                    .. "- STALAGMITE UPHEAVAL: two stalagmites run underground to players and burst (5 yd). Stay apart "
                    .. "and topped up. Top killer.\n"
                    .. "- About every 50 s, BLIZZARD + FRIGID SQUALL pulls the raid in: be 20 yd or more from the boss "
                    .. "when it ends, FURIOUS SMASH hits hard within 20 yd and leaves a puddle.\n"
                    .. "- Tank against a wall, slide the boss along it to keep the middle clear.",
                    "Un yéti, une phase, une course contre la montre (3 à 5 min). Tué dès le premier soir.\n\n"
                    .. "- RIME SLAM sur le tank ajoute une pile de Bitter Cold (+2 % de dégâts, ne part jamais) : "
                    .. "2 tanks, échange vers 10 piles.\n"
                    .. "- SNOWLDER TOSS : boule de neige sur un joueur (annoncée), repousse à 5 m. Se décaler à la fin "
                    .. "de l'incantation ; tout le monde à 5 m les uns des autres.\n"
                    .. "- STALAGMITE UPHEAVAL : deux stalagmites filent sous terre vers des joueurs et explosent (5 m). "
                    .. "Rester écartés et pleins de vie. Première cause de mort.\n"
                    .. "- Environ toutes les 50 s, BLIZZARD + FRIGID SQUALL attire le raid : être à 20 m ou plus du "
                    .. "boss à la fin, FURIOUS SMASH frappe fort à 20 m et laisse une flaque.\n"
                    .. "- Tanker contre un mur et faire glisser le boss le long du mur pour garder le centre propre."),
                g = T("2 tanks (the stacks never fall off).", "2 tanks (les piles ne partent jamais)."),
            }),
            boss("elder-tangleclaw", "Elder Tangleclaw", {
                o = T("A furbolg shaman.\n\n"
                    .. "- He drops 2 RANDOM TOTEMS out of 4. Kill them one by one, right away. Suggested order: fire, "
                    .. "wind, water, earth (raid leader decides).\n"
                    .. "  Fire: raid damage that grows while it lives. Wind: each boss hit speeds him up, tank "
                    .. "defensive. Water: traps a player in a bubble, hit the bubble to free them. Earth: adds keep "
                    .. "coming, the tank picks them up, they vanish with the totem.\n"
                    .. "- CHAIN LIGHTNING: ranged 5 yd apart.\n"
                    .. "- AROUND 30%, ALL 4 TOTEMS AT ONCE: the hardest moment, keep defensives and potions for it.",
                    "Un chaman furbolg.\n\n"
                    .. "- Il pose 2 TOTEMS AU HASARD parmi 4. Les tuer un par un, tout de suite. Ordre conseillé : feu, "
                    .. "vent, eau, terre (le chef de raid décide).\n"
                    .. "  Feu : dégâts de raid qui montent tant qu'il vit. Vent : chaque coup du boss l'accélère, "
                    .. "défensif du tank. Eau : enferme un joueur dans une bulle, taper la bulle pour le libérer. "
                    .. "Terre : des adds arrivent sans arrêt, le tank les prend, ils disparaissent avec le totem.\n"
                    .. "- CHAIN LIGHTNING : distants à 5 m les uns des autres.\n"
                    .. "- VERS 30 %, LES 4 TOTEMS D'UN COUP : le moment le plus dur, garder défensifs et potions."),
            }),
            boss("khalith-the-dreadspinner", "Khalith the Dreadspinner", {
                o = T("Two spiders, one shared health pool. Killed on opening night.\n\n"
                    .. "- Tank only the big one, BROODWEAVER ARRAX, in the middle, without moving it. Defensive on "
                    .. "every DREADFUL PIERCE (every 15-17 s).\n"
                    .. "- KHALITH CANNOT BE TANKED: she chases a player ~18 s (Fixate). Run circles around the big "
                    .. "spider; if caught, the player is cocooned, break the cocoon. Keep Khalith SLOWED all fight.\n"
                    .. "- Avoid the white webs (they slow).\n"
                    .. "- Both must die together (or the other enrages).\n"
                    .. "- Raid-wide poison: poison removal, Poison Cleansing Totem.",
                    "Deux araignées, une vie partagée. Tuées dès le premier soir.\n\n"
                    .. "- Tanker seulement la grosse, BROODWEAVER ARRAX, au milieu, sans la bouger. Défensif à chaque "
                    .. "DREADFUL PIERCE (toutes les 15-17 s).\n"
                    .. "- KHALITH NE SE TANKE PAS : elle poursuit un joueur ~18 s (Fixate). Tourner autour de la grosse "
                    .. "araignée ; si on est attrapé, on finit en cocon, le raid casse le cocon. Garder Khalith "
                    .. "RALENTIE tout le combat.\n"
                    .. "- Éviter les toiles blanches (elles ralentissent).\n"
                    .. "- Les deux doivent mourir ensemble (sinon l'autre s'enrage).\n"
                    .. "- Poison sur tout le raid : retraits de poison, Totem de purification du poison."),
                c = T("Nature Protection Potions.", "Potions de protection contre la Nature."),
            }),
            boss("well-of-sorrow", "Well of Sorrow", {
                o = T("A corrupted moonwell. Killed on opening night.\n\n"
                    .. "- POWER OVERWHELMING (half the damage on the first kill): the well's energy makes spells free "
                    .. "and gives haste, but every 3 s a stack deals Frost damage to you and players within 8 yd. "
                    .. "Spread out, do not let it pile up.\n"
                    .. "- MERCILESS FLOOD: Frost damage on the whole raid.\n"
                    .. "- Mid-fight, adds that leave a poison pool when they die: kill them in a corner.",
                    "Un puits de lune corrompu. Tué dès le premier soir.\n\n"
                    .. "- POWER OVERWHELMING (la moitié des dégâts du premier kill) : l'énergie du puits rend les sorts "
                    .. "gratuits et donne de la hâte, mais toutes les 3 s une pile inflige du Givre à toi et aux joueurs "
                    .. "à 8 m. S'écarter, ne pas laisser monter.\n"
                    .. "- MERCILESS FLOOD : Givre sur tout le raid.\n"
                    .. "- À mi-combat, des adds qui laissent une flaque de poison en mourant : les tuer dans un coin."),
            }),
            boss("amethrax", "Amethrax", {
                o = T("Amethyst crystals. Cycle: Geode Pulse x2, Amethyst Expulsion, Crystal Breaker x3, repeat.\n\n"
                    .. "- GEODE PULSE: circles burst around the purple gems, do not stand near a gem. Heal the raid up "
                    .. "between the two.\n"
                    .. "- AMETHYST EXPULSION: a big crystal rises where the boss stood; everyone moves one spot in the "
                    .. "agreed direction (clockwise or not).\n"
                    .. "- CRYSTAL BREAKER: hits the tank from the front and throws him far; the other tank taunts at "
                    .. "once. Tank back to the wall, raid behind the boss.",
                    "Des cristaux d'améthyste. Cycle : Geode Pulse x2, Amethyst Expulsion, Crystal Breaker x3, et on "
                    .. "recommence.\n\n"
                    .. "- GEODE PULSE : des cercles explosent autour des gemmes violettes, ne pas rester près d'une "
                    .. "gemme. Remonter la vie du raid entre les deux.\n"
                    .. "- AMETHYST EXPULSION : un gros cristal sort là où était le boss ; tout le monde se décale d'un "
                    .. "cran dans le sens choisi (horaire ou non).\n"
                    .. "- CRYSTAL BREAKER : frappe le tank de face et l'envoie loin ; l'autre tank provoque aussitôt. "
                    .. "Tank dos au mur, raid derrière le boss."),
                g = T("2 tanks.", "2 tanks."),
            }),
            boss("del-lynar-songwood", "Del'lynar Songwood", {
                o = T("Behind the locked door. Not seen yet. From the game files: arcane runes, an orb, images that "
                    .. "cannot be damaged, Time Stop.",
                    "Derrière la porte verrouillée. Pas encore vu. D'après les fichiers du jeu : runes arcaniques, "
                    .. "un orbe, des images invulnérables, Arrêt du temps (Time Stop)."),
            }),
            boss("ravus-and-darlissa", "Ravus and Darlissa", {
                o = T("Behind the locked door. Not seen yet. From the game files: shared health, they charm players and "
                    .. "enrage at seven devotees.",
                    "Derrière la porte verrouillée. Pas encore vus. D'après les fichiers du jeu : vie partagée, ils "
                    .. "charment des joueurs et s'enragent à sept dévots."),
            }),
            boss("sonya-darkhallow", "Sonya Darkhallow", {
                o = T("Last boss, behind the locked door. Not seen yet. From the game files: Fan of Knives, Shadowstep, "
                    .. "shadow pools and waves.",
                    "Dernier boss, derrière la porte verrouillée. Pas encore vue. D'après les fichiers du jeu : "
                    .. "Fan of Knives, Shadowstep, flaques et vagues d'ombre."),
            }),
        },
    },
    {
        id = "hyjal-summit", kind = "raid", size = 20, level = "60", unverified = UNVERIFIED,
        name = T("Hyjal Summit", "Sommet d'Hyjal"),
        where = T("Peak of Mount Hyjal, near Nordrassil", "Sommet du mont Hyjal, près de Nordrassil"),
        o = T("20 players, level 60, 13 bosses, no attunement. NOT the Burning Crusade raid: old TBC guides do not "
            .. "apply.\n\nLAYOUT: Bandalar (the guardian) first. Then three paths in any order (Verdant Labyrinth, "
            .. "Undergrove, Southern Peaks, per a quest); all three open the end. The last boss is probably The Wild "
            .. "King (not confirmed).\n\nGroup: 2-3 tanks, 4-5 healers.",
            "20 joueurs, niveau 60, 13 boss, pas d'accréditation. Ce n'est PAS le raid de Burning Crusade : les "
            .. "vieux guides TBC ne servent à rien.\n\nPLAN : Bandalar (le gardien) d'abord. Ensuite trois chemins, "
            .. "dans l'ordre qu'on veut (Labyrinthe verdoyant, Sous-bois, Pics du Sud, d'après une quête) ; les "
            .. "trois ouvrent la fin. Le dernier boss est probablement The Wild King (pas confirmé).\n\n"
            .. "Groupe : 2-3 tanks, 4-5 soigneurs."),
        bosses = {
            boss("bandalar", "Bandalar", {
                o = T("Summit Guardian, a centaur. Killed on opening night (3 to 6 min).\n\n"
                    .. "A 60 s cycle: FORCE OF NATURE (6 elite treants, first ~20 s after the pull), ~25 s later "
                    .. "ENTANGLING ROOTS (~5 players, magic, dispel), then HEAVEN'S WRATH.\n"
                    .. "- WILD SLASH every 20 s in front: only the tank in front.\n"
                    .. "- HEAVEN'S WRATH: 3 players with blue lightning; within 6-7 s leave the circle, each in a "
                    .. "different direction, let it blow, come back.\n"
                    .. "- THORNS AURA: hitting him hurts back (biggest damage source).\n"
                    .. "- Main tank at the platform's edge, boss facing out. Off-tanks gather the treants next to the "
                    .. "boss; the raid AoEs them. Around 10%, all on the boss (treants vanish when he dies).\n"
                    .. "- Dispel first the rooted players who also have Heaven's Wrath.",
                    "Gardien du sommet, un centaure. Tué dès le premier soir (3 à 6 min).\n\n"
                    .. "Un cycle de 60 s : FORCE OF NATURE (6 tréants élites, le premier ~20 s après le pull), ~25 s "
                    .. "plus tard ENTANGLING ROOTS (~5 joueurs, magie, à dissiper), puis HEAVEN'S WRATH.\n"
                    .. "- WILD SLASH toutes les 20 s devant lui : seul le tank devant.\n"
                    .. "- HEAVEN'S WRATH : 3 joueurs avec un éclair bleu ; en 6-7 s sortir du cercle, chacun dans une "
                    .. "direction différente, laisser exploser, revenir.\n"
                    .. "- THORNS AURA : le taper renvoie des dégâts (plus grosse source de dégâts).\n"
                    .. "- Tank principal au bord de la plateforme, boss tourné vers l'extérieur. Les off-tanks "
                    .. "ramassent les tréants à côté du boss, le raid les tue en zone. Vers 10 %, tout sur le boss "
                    .. "(les tréants disparaissent à sa mort).\n"
                    .. "- Dissiper d'abord les enracinés qui ont aussi Heaven's Wrath."),
                g = T("2-3 tanks (boss + treants), 4-5 healers. Magic dispels.",
                    "2-3 tanks (boss + tréants), 4-5 soigneurs. Dissipations de magie."),
            }),
            boss("ancient-of-decay", "Ancient of Decay", {
                o = T("Killed on opening night; no published tactic yet.\n\n- MYCOSIS: almost half the damage, kills "
                    .. "players.\n- MARKED FOR DETONATION: a marked player will explode, move away from the raid.\n"
                    .. "- Also: Rotting Breath, Putrid Strike, Spore Explosion.",
                    "Tué dès le premier soir ; pas encore de tactique publiée.\n\n- MYCOSIS : presque la moitié des "
                    .. "dégâts, tue des joueurs.\n- MARKED FOR DETONATION : un joueur marqué va exploser, s'écarter "
                    .. "du raid.\n- Aussi : Rotting Breath, Putrid Strike, Spore Explosion."),
            }),
            boss("time-lost-battalion", "Time-Lost Battalion", {
                o = T("A group of enemies. No data yet. TIME-LOST ARROW: physical shots at 50 yd, stay spread.",
                    "Un groupe d'ennemis. Pas encore de données. TIME-LOST ARROW : tirs physiques à 50 m, rester "
                    .. "écartés."),
            }),
            boss("sylvestris-dusksong", "Sylvestris Dusksong", {
                o = T("No data yet. Shares her health with \"Stormwraith\". Elune's Grace, Stormcharged.",
                    "Pas encore de données. Partage sa vie avec « Stormwraith ». Elune's Grace, Stormcharged."),
            }),
            boss("old-gloomlurker", "Old Gloomlurker", {
                o = T("Killed on opening night.\n\n"
                    .. "- UNNERVING MIST: you only see up close. Whoever sees the add first marks it.\n"
                    .. "- BESEECH THE MISTS (~every 44 s): a MIST-FORGOTTEN HORROR (~75,000 HP) appears away from the "
                    .. "boss and hurts the raid while it lives. Kill it before the next one.\n"
                    .. "- The boss heals 10% a second near himself (Renewing Fog): never bring the add to the boss.\n"
                    .. "- Tank: boss in the middle, not moving. 1-2 healers stay with him, the rest follow the raid.",
                    "Tué dès le premier soir.\n\n"
                    .. "- UNNERVING MIST : on ne voit que de près. Le premier qui voit l'add le marque.\n"
                    .. "- BESEECH THE MISTS (~toutes les 44 s) : un MIST-FORGOTTEN HORROR (~75 000 PV) apparaît loin du "
                    .. "boss et blesse le raid tant qu'il vit. Le tuer avant le suivant.\n"
                    .. "- Le boss se soigne de 10 % par seconde près de lui (Renewing Fog) : ne jamais amener l'add au "
                    .. "boss.\n"
                    .. "- Tank : boss au milieu, immobile. 1-2 soigneurs restent avec lui, les autres suivent le raid."),
            }),
            boss("gharalis-the-abyssal", "Gharalis the Abyssal", {
                o = T("Killed on opening night.\n\n"
                    .. "- ROTTING SPIT (~every 17 s): a purple pool, step out.\n"
                    .. "- BOILING SCREAM: damage on the whole raid for 30 s, raid healing.\n"
                    .. "- When Gharalis hits 0%, KATHRIS appears ~30 s (all on her), then Gharalis rises undead: kill "
                    .. "him again. Two tanks trade. Mind the water at the island's edge.",
                    "Tué dès le premier soir.\n\n"
                    .. "- ROTTING SPIT (~toutes les 17 s) : une flaque violette, en sortir.\n"
                    .. "- BOILING SCREAM : dégâts sur tout le raid pendant 30 s, soins de raid.\n"
                    .. "- Quand Gharalis tombe à 0 %, KATHRIS apparaît ~30 s (tout sur elle), puis Gharalis se relève "
                    .. "mort-vivant : le retuer. Deux tanks qui échangent. Attention à l'eau au bord de l'île."),
            }),
            boss("kathris-the-haunted", "Kathris the Haunted", {
                o = T("- SHRIEK (~every 10 s): interrupt it, rotate 3 to 5 interrupters.\n"
                    .. "- SHROUDING BOLT on the tank stacks: tank swap.\n"
                    .. "- HAUNT: channel on the whole raid, keep raid healing cooldowns.\n"
                    .. "- TORTURED MIND (magic): dispel at once. SOUL RIP: NEVER dispel (hurts and spawns a phantasm).\n"
                    .. "- At 40, 30, 20 and 10%: SOUL TETHER, souls walk to the boss; each one that arrives hurts and "
                    .. "fears the raid. Gather them in one spot, stun, AoE.",
                    "- SHRIEK (~toutes les 10 s) : à interrompre, rotation de 3 à 5 interrupteurs.\n"
                    .. "- SHROUDING BOLT sur le tank se cumule : échange de tanks.\n"
                    .. "- HAUNT : canalisé sur tout le raid, garder les gros soins de raid.\n"
                    .. "- TORTURED MIND (magie) : dissiper tout de suite. SOUL RIP : NE JAMAIS dissiper (fait mal et "
                    .. "crée un fantôme).\n"
                    .. "- À 40, 30, 20 et 10 % : SOUL TETHER, des âmes marchent vers le boss ; chaque âme qui arrive "
                    .. "blesse et terrifie le raid. Les regrouper à un endroit, étourdir, tuer en zone."),
            }),
            boss("anara-chillwind", "Anara Chillwind", {
                o = T("A priestess (Southern Peaks). Lunar and Umbral phases. 2 tanks, dispels are essential.\n\n"
                    .. "- LUNAR / UMBRAL MARK: the marked player steps out, gets dispelled, comes back. A star (slows) "
                    .. "or a BLACK HOLE (death on contact, stays all fight) is left there: drop it far from the raid.\n"
                    .. "- A fire debuff on the tank (~every 31 s, 20 s) explodes at the end or when dispelled: the tank "
                    .. "steps out first. Tank swap.\n"
                    .. "- SINGULARITY (late in the fight): the top killer, run outward.",
                    "Une prêtresse (Pics du Sud). Phases Lunaire et Ombreuse. 2 tanks, les dissipations sont "
                    .. "essentielles.\n\n"
                    .. "- LUNAR / UMBRAL MARK : le marqué s'écarte, se fait dissiper, revient. Il laisse une étoile "
                    .. "(ralentit) ou un TROU NOIR (mort au contact, reste tout le combat) : le poser loin du raid.\n"
                    .. "- Un debuff de feu sur le tank (~toutes les 31 s, 20 s) explose à la fin ou si on le dissipe : "
                    .. "le tank s'écarte d'abord. Échange de tanks.\n"
                    .. "- SINGULARITY (fin de combat) : première cause de mort, courir vers l'extérieur."),
            }),
            boss("elder-minderel", "Elder Minderel", {
                o = T("No data yet. Can be frozen in ice, then weak to fire (Crystallize).",
                    "Pas encore de données. Peut être pris dans la glace, alors faible au feu (Crystallize)."),
            }),
            boss("tracker-stillwind", "Tracker Stillwind", {
                o = T("No data yet. A hunter switching between bow and blades. Heal SERRATED BARB at once.",
                    "Pas encore de données. Un chasseur qui alterne arc et lames. Soigner SERRATED BARB tout de suite."),
            }),
            boss("council-of-thorns", "Council of Thorns", {
                o = T("Killed, no published tactic yet. Four druids at the same time.",
                    "Tué, pas encore de tactique publiée. Quatre druides en même temps."),
            }),
            boss("nythus-the-dreambound", "Nythus the Dreambound", {
                o = T("No data yet. The Emerald Dream drains him; when he wakes he takes double damage.",
                    "Pas encore de données. Le Rêve d'émeraude le draine ; quand il se réveille, il prend le double "
                    .. "de dégâts."),
            }),
            boss("the-wild-king", "The Wild King", {
                o = T("Valdrus Blackthorne, probably the last boss. No data yet. Wild god forms, wild spirits from 60%, "
                    .. "wild form from 45%.",
                    "Valdrus Blackthorne, probablement le dernier boss. Pas encore de données. Formes de dieu sauvage, "
                    .. "esprits sauvages dès 60 %, forme sauvage dès 45 %."),
            }),
        },
    },
    {
        id = "onyxias-lair", kind = "raid", size = 40, level = "60", unverified = UNVERIFIED,
        name = T("Onyxia's Lair", "Repaire d'Onyxia"),
        where = T("Dustwallow Marsh (52, 77)", "Marécage d'Âprefange (52, 77)"),
        o = T("40 players, level 60, one boss in three phases. Every raider needs the Drakefire Amulet in their bags "
            .. "(faction attunement chain, not account-wide).\n\nGroup: 2-3 tanks (one for Onyxia, one or two for the "
            .. "whelps), 8-12 healers, more ranged than melee.\n\nBefore her: four Onyxian Warders, one at a time, at "
            .. "range (their Fire Nova hits hard in Forever).",
            "40 joueurs, niveau 60, un boss en trois phases. Chacun doit avoir l'Amulette de Drakefeu dans ses sacs "
            .. "(chaîne d'accréditation de sa faction, pas partagée entre persos).\n\nGroupe : 2-3 tanks (un pour "
            .. "Onyxia, un ou deux pour les dragonnets), 8-12 soigneurs, plus de distants que de mêlée.\n\nAvant elle : "
            .. "quatre Gardiens onyxiens, un par un, à distance (leur Fire Nova frappe fort dans Forever)."),
        bosses = {
            boss("onyxia", "Onyxia", {
                o = T("Forever keeps the Classic fight with a few changes; the 65% / 40% thresholds come from Classic. "
                    .. "She is no longer immune to fire.\n\n"
                    .. "PHASE 1 (100 to 65%): the main tank goes in alone and turns her to face the back wall; the "
                    .. "others wait, then stand on her flanks. Front: Flame Breath, Cleave. Behind: Tail Sweep. Tank "
                    .. "back to the wall (Wing Buffet, Knock Away). Knock Away lowers his threat: DPS stay below him.\n\n"
                    .. "PHASE 2 (65 to 40%, flying): whelps come out of the side caves, off-tanks hold them at the "
                    .. "cave mouths, AoE. FIREBALL on random players splashes: stay spread. DEEP BREATH: she crosses "
                    .. "the room breathing fire, get out of her line when she turns.\n\n"
                    .. "PHASE 3 (40% to death): she lands, the tank picks her up fast (threat is often lost here). "
                    .. "BELLOWING ROAR fears everyone: Fear Ward on the tank before each roar (3 min cooldown in "
                    .. "Forever, rotate priests), Tremor Totem (own group only: a shaman in the tank's group), "
                    .. "Berserker Rage. Running over the cracks makes lava erupt: stand between them, top everyone "
                    .. "up between roars.",
                    "Forever garde le combat de Classic avec quelques changements ; les seuils 65 % / 40 % viennent de "
                    .. "Classic. Elle n'est plus immunisée au feu.\n\n"
                    .. "PHASE 1 (100 à 65 %) : le tank principal entre seul et la tourne face au mur du fond ; les "
                    .. "autres attendent, puis se placent sur ses flancs. Devant : Flame Breath, Cleave. Derrière : "
                    .. "Tail Sweep. Tank dos au mur (Wing Buffet, Knock Away). Knock Away baisse sa menace : les DPS "
                    .. "restent en dessous.\n\n"
                    .. "PHASE 2 (65 à 40 %, en vol) : les dragonnets sortent des grottes sur les côtés, les off-tanks "
                    .. "les tiennent à l'entrée, on les tue en zone. FIREBALL sur des joueurs au hasard éclabousse : "
                    .. "rester écartés. DEEP BREATH : elle traverse la salle en crachant du feu, sortir de sa ligne "
                    .. "quand elle se tourne.\n\n"
                    .. "PHASE 3 (40 % à la mort) : elle se pose, le tank la reprend vite (la menace est souvent perdue "
                    .. "ici). BELLOWING ROAR fait fuir tout le monde : Gardien de peur sur le tank avant chaque "
                    .. "rugissement (3 min de recharge dans Forever, plusieurs prêtres en rotation), Totem de séisme "
                    .. "(son groupe seulement : un chaman dans le groupe du tank), Rage berserker. Courir sur les "
                    .. "fissures fait jaillir la lave : rester entre elles, remonter la vie de tous entre deux "
                    .. "rugissements."),
                g = T("Tanks: fire resistance. The Drakefire Amulet, worn, gives +15 fire resistance. Others: do not "
                    .. "give up much damage or healing for resistance.",
                    "Tanks : résistance au feu. L'Amulette de Drakefeu portée donne +15 résistance au feu. Les autres : "
                    .. "ne pas sacrifier trop de dégâts ou de soins pour la résistance."),
                c = T("Greater Fire Protection Potion: only 2 minutes in Forever, drink one as phase 2 starts and one "
                    .. "in phase 3. Usual flasks and food.",
                    "Potion de protection contre le Feu supérieure : seulement 2 minutes dans Forever, en boire une au "
                    .. "début de la phase 2 et une en phase 3. Flacons et nourriture habituels."),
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
