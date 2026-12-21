-- Reputation farming on WoW Forever 1.60.1 (Encyclopedia > Reputation, Kawa 2026-12-18): one general
-- rule (normal mobs stop giving reputation at a standing that depends on the faction; bosses, quests and
-- item turn-ins keep counting), how to save time with it, then the factions that differ.
-- Facts from Forever guides read 2026-12-18, in our own words: conquestcapped.com (Cenarion Circle,
-- Steamwheedle, Gelkis/Magram, Thorium Brotherhood), lfcarry.com (Argent Dawn, Timbermaw),
-- zockify.com (Timbermaw), dving.net and icy-veins.com (Cenarion Circle), wowhandbook.com (Watchers),
-- mmonster.co and forg.gg (thresholds, Diplomat). Research notes: knowledge/factions/reputation-farming.md.
local _, ns = ...

local D = {}
ns.ReputationData = D

D.rules = {
    { "THE GENERAL RULE", "1. NORMAL MOBS give reputation only up to a limit. On Forever that limit is Friendly, Honored or Revered: "
        .. "it depends on the faction (see the factions on the left).\n"
        .. "2. Past that limit, only BOSSES and named mobs still give reputation when you kill them.\n"
        .. "3. QUESTS and ITEM TURN-INS (feathers, scourgestones, totems...) have no limit: they give their full reputation "
        .. "at any standing, up to Exalted." },
    { "HOW TO SAVE TIME", "- Farm the mobs first, while they still give reputation.\n"
        .. "- Keep turn-in items in your bank until kills stop counting, then turn them in.\n"
        .. "- Keep quests that only give reputation for later too.\n"
        .. "- But do at once the quests that open the next step of a chain, give gear you need now, "
        .. "or need a standing to start.\n"
        .. "- Each faction has its own limit: check it on the left before you plan." },
    { "GOOD TO KNOW", "- Points per standing: Neutral 3,000, Friendly 6,000, Honored 12,000, Revered 21,000 "
        .. "(42,000 from Neutral to Exalted).\n"
        .. "- Diplomat (Legacy talent, Resourcefulness tree): up to 10% more reputation.\n"
        .. "- Some factions are rivals: Gelkis or Magram, Bloodsail or Steamwheedle. Gaining one costs the other." },
}

-- Factions that differ from the rule, or that players farm most. cards = { title, text }.
D.factions = {
    { key = "argent", name = "Argent Dawn", icon = "INV_Misc_Token_ArgentDawn", tip = "Kills: Honored outdoors, Revered in dungeons",
      cards = {
        { "KILLS", "- Undead outdoors (Plaguelands): until Honored.\n"
            .. "- Stratholme and Scholomance trash: 5 each, until Revered.\n"
            .. "- Dungeon bosses (Baron Rivendare, Darkmaster Gandling...): keep giving reputation up to Exalted." },
        { "NO LIMIT", "- Scourgestones (they drop only while you wear the Argent Dawn Commission trinket): "
            .. "20 Minion's, 10 Invader's or 1 Corruptor's = 25 reputation and a Valor Token, worth 25 more when you use it." },
        { "SAVE FOR LATER", "- Keep scourgestones and Valor Tokens until Revered.\n"
            .. "- Story quests pay in full at any standing: turn them in after Honored." },
      } },
    { key = "cenarion", name = "Cenarion Circle", icon = "Spell_Nature_ResistNature", tip = "Kills: Honored",
      cards = {
        { "KILLS", "- Twilight's Hammer cultists in Silithus: 1 each, until Honored.\n"
            .. "- Abyssal Council bosses, summoned at the Wind Stones: Templar 5, Duke 25, Lord 50, no limit." },
        { "NO LIMIT", "- Silithyst: 100 per delivery to your faction's camp (mounting, shapeshifting or stealth drops it).\n"
            .. "- 3 Abyssal Crests = 50, 3 Signets = 100, 3 Scepters = 150." },
        { "FOREVER CHANGE", "Encrypted Twilight Texts NO LONGER give reputation (November 2026 hotfix). "
            .. "They only serve two one-time quests and Hermit Ortell's Still Believing (gold and a chance of a recipe)." },
      } },
    { key = "timbermaw", name = "Timbermaw Hold", icon = "Ability_Hunter_Pet_Bear", tip = "Kills: Revered",
      cards = {
        { "KILLS", "- Deadwood (Felwood) and Winterfall (Winterspring) furbolgs: 5 each, until Revered.\n"
            .. "- Their chiefs (High Chief Winterfall, Overlord Ror, Chieftain Bloodmaw): keep giving reputation." },
        { "NO LIMIT", "- 5 Deadwood Headdress Feathers or 5 Winterfall Spirit Beads = 50." },
        { "SAVE FOR LATER", "Bank feathers and beads until Revered, then turn them in for the last 21,000 points." },
      } },
    { key = "steamwheedle", name = "Steamwheedle Cartel", icon = "INV_Misc_Coin_01", tip = "Kills: Friendly or Honored",
      cards = {
        { "KILLS", "- Southsea pirates (Barrens, Tanaris): 5 each, until Honored.\n"
            .. "- Bloodsail pirates (Stranglethorn) and Wastewander bandits (Tanaris): only until Friendly.\n"
            .. "- Named captains: until Honored.\n"
            .. "- Revered and Exalted come from quests only." },
        { "GOOD TO KNOW", "- Ratchet, Booty Bay, Gadgetzan and Everlook share: reputation with one gives part of it to the three others.\n"
            .. "- Powderfuse (Forever) does not share, and only quests raise it.\n"
            .. "- Killing Booty Bay goblins raises Bloodsail Buccaneers and costs Steamwheedle reputation." },
      } },
    { key = "centaur", name = "Gelkis and Magram", icon = "INV_Misc_Horn_01", tip = "Kills: Friendly (a few: Honored)",
      cards = {
        { "KILLS", "- Each centaur of the rival clan: 20 (Khans 25), and it costs reputation with that clan.\n"
            .. "- Most centaurs stop counting at Friendly. Magram Scouts, Wranglers and Windchasers count for Gelkis until Honored." },
        { "NO LIMIT", "- Quests, and the repeatable Economic Warfare: 5 Carved Centaur Totems = 750.\n"
            .. "- Totem Tote (level 30, from Neutral): 3,000 at once." },
        { "GOOD TO KNOW", "Pick ONE clan: every quest or kill for one lowers the other." },
      } },
    { key = "watchers", name = "The Watchers", icon = "Ability_Hunter_Pet_Owl", tip = "Kills: Friendly (raid trash)",
      cards = {
        { "KILLS", "- Barrow Deeps trash: 5 to 40 each, only while Neutral: it stops at Friendly.\n"
            .. "- Bosses keep giving reputation." },
        { "NO LIMIT", "- Bosses: 700 each kill, every kill.\n- Unsullied Owl Statuette quest: 1,500, but ONCE per character." },
        { "NOT CONFIRMED", "One guide only (December 2026). Check your reputation bar after a raid." },
      } },
    { key = "thorium", name = "Thorium Brotherhood", icon = "INV_Ingot_Thorium", tip = "No kills: turn-ins only",
      cards = {
        { "NO KILLS", "No mob gives Thorium Brotherhood reputation." },
        { "TURN-INS BY STANDING", "Here turn-ins stop too, each at its standing:\n"
            .. "- Neutral to Friendly: Master Smith Burninate, 25 per turn-in (Incendosaur Scales, Coal and bars, herbs or leather).\n"
            .. "- Friendly to Honored: 4 Dark Iron Residue = 25.\n"
            .. "- Honored to Exalted: Lokhtos Darkbargainer, 10 Dark Iron Ore = 50, core items 150 to 200." },
      } },
}
