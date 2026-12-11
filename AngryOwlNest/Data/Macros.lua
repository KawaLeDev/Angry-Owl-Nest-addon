----------------------------------------------------------------------
-- Angry Owl Nest - Macro library (Encyclopedia > Macros, D54)
--
-- Our own macros, written for the guild (no site copied). A spell is written
-- {Spell Name}: the add-on swaps it for the name the player's game uses
-- (C_Spell.GetSpellName of the id below), so a macro also works on a French
-- or German client. A macro whose spell the game does not know is shown as
-- "not in this game" and cannot be made.
--
-- WoW Forever rules (client 1.60.1, Midnight client), kept in every macro:
--   * one spell on the global cooldown per press (later /cast lines do nothing);
--   * no "(Rank N)": the game casts the best rank you know;
--   * at most 255 characters.
-- Spell ids are the rank 1 ids of the original game, which WoW Forever keeps.
-- Unsure? /nest macros checks every id against the game (English client).
----------------------------------------------------------------------
local _, ns = ...

-- English name -> spell id (rank 1).
local SPELLS = {
    -- Warrior
    ["Charge"] = 100, ["Intercept"] = 20252, ["Battle Stance"] = 2457, ["Defensive Stance"] = 71,
    ["Berserker Stance"] = 2458, ["Heroic Strike"] = 78, ["Overpower"] = 7384, ["Taunt"] = 355,
    ["Shield Bash"] = 72, ["Pummel"] = 6552, ["Bloodrage"] = 2687, ["Battle Shout"] = 6673,
    ["Sunder Armor"] = 7386, ["Cleave"] = 845, ["Hamstring"] = 1715,
    -- Paladin
    ["Holy Light"] = 635, ["Flash of Light"] = 19750, ["Cleanse"] = 4987, ["Purify"] = 1152,
    ["Blessing of Protection"] = 1022, ["Hammer of Justice"] = 853, ["Judgement"] = 20271,
    ["Divine Shield"] = 642, ["Lay on Hands"] = 633, ["Redemption"] = 7328,
    -- Hunter
    ["Hunter's Mark"] = 1130, ["Call Pet"] = 883, ["Revive Pet"] = 982, ["Mend Pet"] = 136,
    ["Raptor Strike"] = 2973, ["Feign Death"] = 5384, ["Aspect of the Hawk"] = 13165,
    ["Aspect of the Cheetah"] = 5118, ["Auto Shot"] = 75, ["Arcane Shot"] = 3044, ["Wing Clip"] = 2974,
    -- Rogue
    ["Stealth"] = 1784, ["Cheap Shot"] = 1833, ["Sinister Strike"] = 1752, ["Sap"] = 6770, ["Kick"] = 1766,
    ["Vanish"] = 1856, ["Blind"] = 2094, ["Gouge"] = 1776,
    -- Priest
    ["Flash Heal"] = 2061, ["Renew"] = 139, ["Power Word: Shield"] = 17, ["Dispel Magic"] = 527,
    ["Lesser Heal"] = 2050, ["Fade"] = 586, ["Shadow Word: Pain"] = 589, ["Shoot"] = 5019,
    ["Resurrection"] = 2006, ["Power Word: Fortitude"] = 1243,
    -- Shaman
    ["Healing Wave"] = 331, ["Lesser Healing Wave"] = 8004, ["Chain Heal"] = 1064, ["Earth Shock"] = 8042,
    ["Purge"] = 370, ["Cure Poison"] = 526, ["Ancestral Spirit"] = 2008, ["Lightning Bolt"] = 403,
    -- Mage
    ["Polymorph"] = 118, ["Counterspell"] = 2139, ["Arcane Intellect"] = 1459, ["Remove Lesser Curse"] = 475,
    ["Ice Block"] = 11958, ["Blink"] = 1953, ["Frostbolt"] = 116, ["Fireball"] = 133,
    -- Warlock
    ["Fear"] = 5782, ["Banish"] = 710, ["Curse of Agony"] = 980, ["Corruption"] = 172, ["Shadow Bolt"] = 686,
    ["Health Funnel"] = 755, ["Life Tap"] = 1454,
    -- Druid
    ["Rejuvenation"] = 774, ["Healing Touch"] = 5185, ["Regrowth"] = 8936, ["Innervate"] = 29166,
    ["Rebirth"] = 20484, ["Remove Curse"] = 2782, ["Entangling Roots"] = 339, ["Cat Form"] = 768,
    ["Bear Form"] = 5487, ["Prowl"] = 5215, ["Faerie Fire"] = 770, ["Mark of the Wild"] = 1126,
}
-- Druid's Cure Poison has its own id; the name is the same, so one entry is enough.

-- Each macro: t = title, c = category, b = body, d = what it does.
-- Categories: Core, Healing, Control, Pet, Utility.
local M = function(t, c, b, d) return { t = t, c = c, b = b, d = d } end

local MACROS = {
    WARRIOR = {
        M("Charge or Intercept", "Core",
            "#showtooltip\n/cast [stance:1] {Charge}; [stance:3] {Intercept}; {Battle Stance}",
            "Charge in Battle Stance, Intercept in Berserker Stance, else go to Battle Stance."),
        M("Heroic Strike + attack", "Core", "#showtooltip\n/startattack\n/cast {Heroic Strike}",
            "Starts auto attack and queues Heroic Strike (it has no global cooldown)."),
        M("Overpower", "Core", "#showtooltip\n/cast [stance:1] {Overpower}; {Battle Stance}",
            "Overpower in Battle Stance; one press to change stance, one to strike."),
        M("Interrupt", "Control", "#showtooltip\n/cast [stance:3] {Pummel}; {Shield Bash}",
            "Pummel in Berserker Stance, Shield Bash (shield needed) in the other stances."),
        M("Taunt", "Core", "#showtooltip\n/cast [stance:2] {Taunt}; {Defensive Stance}",
            "Taunt in Defensive Stance, else go to Defensive Stance."),
        M("Rage + shout", "Utility", "#showtooltip {Battle Shout}\n/cast {Bloodrage}\n/cast {Battle Shout}",
            "Bloodrage (no global cooldown) then Battle Shout, in one press."),
    },
    PALADIN = {
        M("Holy Light (mouseover)", "Healing",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Holy Light}",
            "Heals the friend under your cursor, else your friendly target, else you."),
        M("Flash of Light (mouseover)", "Healing",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Flash of Light}",
            "Same, with Flash of Light."),
        M("Cleanse (mouseover)", "Healing", "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Cleanse}",
            "Cleanses the friend under your cursor, else your target, else you."),
        M("Blessing of Protection (mouseover)", "Healing",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Blessing of Protection}",
            "Saves a friend from physical damage."),
        M("Hammer of Justice (mouseover)", "Control",
            "#showtooltip\n/cast [@mouseover,harm,nodead][] {Hammer of Justice}",
            "Stuns the enemy under your cursor, else your target."),
        M("Judgement + attack", "Core", "#showtooltip\n/startattack\n/cast {Judgement}",
            "Starts auto attack and judges your seal."),
        M("Bubble", "Utility", "#showtooltip\n/stopcasting\n/cast {Divine Shield}",
            "Stops your cast and casts Divine Shield at once."),
    },
    HUNTER = {
        M("Pet attack + mark", "Pet", "#showtooltip\n/petattack\n/cast {Hunter's Mark}",
            "Sends the pet and marks the target."),
        M("Pet: call, revive or mend", "Pet",
            "#showtooltip\n/cast [nopet] {Call Pet}; [@pet,dead] {Revive Pet}; {Mend Pet}",
            "One button for your pet: calls it, revives it, or heals it."),
        M("Melee + attack", "Core", "#showtooltip\n/startattack\n/cast {Raptor Strike}",
            "Starts melee and queues Raptor Strike."),
        M("Feign Death + pet back", "Utility", "#showtooltip\n/petfollow\n/cast {Feign Death}",
            "Calls the pet back and feigns death."),
        M("Aspect swap", "Utility", "#showtooltip\n/cast [combat] {Aspect of the Hawk}; {Aspect of the Cheetah}",
            "Hawk in combat, Cheetah out of combat."),
        M("Wing Clip + attack", "Control", "#showtooltip\n/startattack\n/cast {Wing Clip}",
            "Slows the enemy in melee."),
    },
    ROGUE = {
        M("Opener or Sinister Strike", "Core",
            "#showtooltip\n/startattack [nostealth]\n/cast [stealth] {Cheap Shot}; {Sinister Strike}",
            "Cheap Shot from stealth, Sinister Strike otherwise."),
        M("Stealth", "Utility", "#showtooltip\n/cast [nostealth] {Stealth}", "Enters stealth, never leaves it by mistake."),
        M("Sap (mouseover)", "Control", "#showtooltip\n/cast [@mouseover,harm,nodead][] {Sap}",
            "Saps the enemy under your cursor, else your target."),
        M("Kick (mouseover)", "Control", "#showtooltip\n/cast [@mouseover,harm,nodead][] {Kick}",
            "Interrupts the enemy under your cursor, else your target."),
        M("Blind (mouseover)", "Control", "#showtooltip\n/cast [@mouseover,harm,nodead][] {Blind}",
            "Blinds the enemy under your cursor, else your target."),
        M("Vanish", "Utility", "#showtooltip\n/stopattack\n/cast {Vanish}", "Stops attacking, then vanishes."),
    },
    PRIEST = {
        M("Flash Heal (mouseover)", "Healing",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Flash Heal}",
            "Heals the friend under your cursor, else your friendly target, else you."),
        M("Renew (mouseover)", "Healing", "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Renew}",
            "Same, with Renew."),
        M("Shield (mouseover)", "Healing",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Power Word: Shield}",
            "Shields the friend under your cursor."),
        M("Dispel (mouseover)", "Healing", "#showtooltip\n/cast [@mouseover,exists,nodead][] {Dispel Magic}",
            "Cleans a friend or strips a buff from an enemy, under your cursor."),
        M("Shadow Word: Pain (mouseover)", "Core", "#showtooltip\n/cast [@mouseover,harm,nodead][] {Shadow Word: Pain}",
            "Dots the enemy under your cursor, else your target."),
        M("Wand", "Core", "#showtooltip\n/cast !{Shoot}", "Starts the wand and never stops it by a second press."),
        M("Fade", "Utility", "#showtooltip\n/stopcasting\n/cast {Fade}", "Stops your cast and fades at once."),
    },
    SHAMAN = {
        M("Healing Wave (mouseover)", "Healing",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Healing Wave}",
            "Heals the friend under your cursor, else your friendly target, else you."),
        M("Lesser Healing Wave (mouseover)", "Healing",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Lesser Healing Wave}",
            "Same, with Lesser Healing Wave."),
        M("Chain Heal (mouseover)", "Healing",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Chain Heal}",
            "Same, with Chain Heal."),
        M("Earth Shock interrupt", "Control", "#showtooltip\n/stopcasting\n/cast [@mouseover,harm,nodead][] {Earth Shock}",
            "Stops your cast and shocks the enemy under your cursor (interrupts)."),
        M("Purge (mouseover)", "Control", "#showtooltip\n/cast [@mouseover,harm,nodead][] {Purge}",
            "Strips a buff from the enemy under your cursor."),
        M("Cure Poison (mouseover)", "Healing",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Cure Poison}",
            "Cures the friend under your cursor."),
    },
    MAGE = {
        M("Polymorph (mouseover)", "Control", "#showtooltip\n/cast [@mouseover,harm,nodead][] {Polymorph}",
            "Sheeps the enemy under your cursor, else your target."),
        M("Counterspell", "Control", "#showtooltip\n/stopcasting\n/cast [@mouseover,harm,nodead][] {Counterspell}",
            "Stops your cast and counters the enemy under your cursor."),
        M("Arcane Intellect (mouseover)", "Utility",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Arcane Intellect}",
            "Buffs the friend under your cursor."),
        M("Decurse (mouseover)", "Utility",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Remove Lesser Curse}",
            "Removes a curse from the friend under your cursor."),
        M("Ice Block", "Utility", "#showtooltip\n/stopcasting\n/cast {Ice Block}", "Stops your cast and blocks at once."),
        M("Blink", "Utility", "#showtooltip\n/stopcasting\n/cast {Blink}", "Stops your cast and blinks at once."),
    },
    WARLOCK = {
        M("Fear (mouseover)", "Control", "#showtooltip\n/cast [@mouseover,harm,nodead][] {Fear}",
            "Fears the enemy under your cursor, else your target."),
        M("Banish (mouseover)", "Control", "#showtooltip\n/cast [@mouseover,harm,nodead][] {Banish}",
            "Banishes the demon or elemental under your cursor."),
        M("Curse of Agony (mouseover)", "Core", "#showtooltip\n/cast [@mouseover,harm,nodead][] {Curse of Agony}",
            "Curses the enemy under your cursor, else your target."),
        M("Corruption (mouseover)", "Core", "#showtooltip\n/cast [@mouseover,harm,nodead][] {Corruption}",
            "Dots the enemy under your cursor, else your target."),
        M("Pet attack + Shadow Bolt", "Pet", "#showtooltip\n/petattack\n/cast {Shadow Bolt}",
            "Sends the demon and casts Shadow Bolt."),
        M("Health Funnel on pet", "Pet", "#showtooltip\n/cast [@pet] {Health Funnel}",
            "Heals your demon whatever you target."),
    },
    DRUID = {
        M("Rejuvenation (mouseover)", "Healing",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Rejuvenation}",
            "Heals the friend under your cursor, else your friendly target, else you."),
        M("Healing Touch (mouseover)", "Healing",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Healing Touch}",
            "Same, with Healing Touch."),
        M("Regrowth (mouseover)", "Healing",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Regrowth}",
            "Same, with Regrowth."),
        M("Innervate (mouseover)", "Utility",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Innervate}",
            "Gives mana back to the healer under your cursor, else you."),
        M("Battle res (mouseover)", "Utility", "#showtooltip\n/cast [@mouseover,help,dead][help,dead] {Rebirth}",
            "Brings back the dead friend under your cursor, else your dead target."),
        M("Remove Curse (mouseover)", "Healing",
            "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Remove Curse}",
            "Removes a curse from the friend under your cursor."),
        M("Roots (mouseover)", "Control", "#showtooltip\n/cast [@mouseover,harm,nodead][] {Entangling Roots}",
            "Roots the enemy under your cursor, else your target."),
        M("Prowl", "Utility", "#showtooltip\n/cast [nostealth] {Prowl}",
            "Prowl in Cat Form; a second press never leaves it by mistake."),
    },
    -- For every class.
    ALL = {
        M("Focus (mouseover)", "Utility", "/focus [@mouseover,exists][]",
            "Sets your focus to the unit under your cursor, else your target."),
        M("Assist the focus", "Utility", "/assist [@focus,exists]", "Takes your focus's target (the main tank, say)."),
        M("Clear focus", "Utility", "/clearfocus", "Forgets your focus."),
    },
}

ns.MacroData = { spells = SPELLS, macros = MACROS }
