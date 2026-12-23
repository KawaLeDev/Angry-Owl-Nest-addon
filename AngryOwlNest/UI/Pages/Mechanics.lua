----------------------------------------------------------------------
-- Angry Owl Nest - Encyclopedia > Game mechanics (Kawa 2026-12-23)
-- How stats and combat work, for everyone: short lines, game icons, green
-- arrows, bars and two graphs (armor, resistance). Column 1 = the subjects;
-- Stats by class opens a second column with the classes. A number known only
-- from the original game carries the wrench and "old Classic data".
-- Numbers and formulas: Data/Mechanics.lua.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local GR, M = ns.GuideReader, ns.Mechanics

local I = "Interface\\Icons\\"
local MEDIA = "Interface\\AddOns\\AngryOwlNest\\Media\\"
local UP = "|T" .. MEDIA .. "ArrowUp:13:13|t "
local DOWN = "|T" .. MEDIA .. "ArrowDown:13:13|t "
local RED = "224:87:76"
local mp = { key = "stats", graphs = {} }

local ICON = {
    str = I .. "Spell_Nature_Strength", agi = I .. "Spell_Holy_BlessingOfAgility", sta = I .. "Spell_Holy_WordFortitude",
    int = I .. "Spell_Holy_MagicalSentry", spi = I .. "Spell_Holy_DivineSpirit", armor = I .. "INV_Shield_06",
    resist = I .. "Spell_Fire_FireArmor", hit = I .. "Ability_Marksmanship", defense = I .. "Ability_Defend",
    crush = I .. "INV_Mace_01", pierce = I .. "INV_Spear_07", crit = I .. "Ability_CriticalStrike",
    haste = I .. "Spell_Nature_Bloodlust", sword = I .. "INV_Sword_04", dual = I .. "Ability_DualWield",
    spell = I .. "Spell_Fire_FlameBolt", sunder = I .. "Ability_Warrior_Sunder", boss = I .. "INV_Misc_Head_Dragon_Black",
    you = I .. "INV_Misc_Spyglass_03", shieldblock = I .. "Ability_Defend", drink = I .. "INV_Drink_07",
}
local TOPICS = {
    { key = "stats", name = "Stats by class", icon = ICON.str, tip = "What 1 point of each stat gives your class." },
    { key = "armor", name = "Armor", icon = ICON.armor, tip = "How much physical damage armor stops." },
    { key = "resist", name = "Resistance", icon = ICON.resist, tip = "How much spell damage resistance stops." },
    { key = "hit", name = "Hit chance", icon = ICON.hit, tip = "How much hit you need to never miss." },
    { key = "defense", name = "Tank defense", icon = ICON.defense, tip = "No more critical hits, crushing blows." },
    { key = "pierce", name = "Piercing", icon = ICON.pierce, tip = "Ignore the enemy's armor or resistance." },
    { key = "crit", name = "Crit & haste", icon = ICON.crit, tip = "What a critical hit does, what haste speeds up." },
    { key = "mana", name = "Spirit & mana", icon = ICON.spi, tip = "How Spirit gives your mana back." },
}

local function gold(s) return Theme.Hex("gold", s) end
local function pale(s) return Theme.Hex("goldPale", s) end
local function muted(s) return Theme.Hex("muted", s) end
local function red(s) return Theme.Hex("danger", s) end
local function green(s) return Theme.Hex("success", s) end
local function old() return "  " .. W.WipIcon(12) .. " " .. muted(L["old Classic data"]) end
local function icon(path) return GR.Inline(path, 16) .. " " end
local function pct(share, digits) return string.format("%." .. (digits or 0) .. "f%%", share * 100) end
local function lines(...) return table.concat({ ... }, "\n") end
local function className(c)
    local names = LOCALIZED_CLASS_NAMES_MALE
    return names and names[c] or (c:sub(1, 1) .. c:sub(2):lower())
end

-- "[bar] 777 of 1,000 damage   (22% less)": what is left of a 1,000 damage hit.
local function damageRow(name, share)
    local left = 1000 * (1 - share)
    return W.TextBar(left / 10, RED) .. "  " .. gold(W.Num(left)) .. " " .. L["damage"] .. "   " .. name
        .. (share > 0 and ("   " .. DOWN .. green(string.format(L["%s less"], pct(share, share < 0.01 and 1 or 0)))) or "")
end

----------------------------------------------------------------------
-- The subjects: each one fills the stack `s`
----------------------------------------------------------------------
local function n1(x) return x == math.floor(x) and tostring(x) or string.format("%.1f", x) end

local SHOW = {}

function SHOW.stats(s)
    local c = M.classes[mp.class]
    s:Card(ICON.str, L["STRENGTH"], lines(
        UP .. string.format(L["%s attack power per point"], gold(c.str)),
        c.block and (UP .. string.format(L["%s damage blocked with a shield, for every 20 Strength"], gold(1))) or nil))
    local agi = {}
    if c.agi > 0 then agi[#agi + 1] = UP .. string.format(L["%s attack power per point"], gold(c.agi)) end
    if c.cat then agi[#agi + 1] = UP .. string.format(L["%s attack power per point, in Cat Form only"], gold(c.cat)) end
    if c.rap then
        agi[#agi + 1] = UP .. string.format(L["%s ranged attack power per point"], gold(c.rap))
            .. (c.rapUnsure and ("  " .. muted(L["(one guide says 1)"])) or "")
    end
    agi[#agi + 1] = UP .. string.format(L["%s armor per point"], gold(2))
    agi[#agi + 1] = UP .. string.format(L["%s melee and ranged critical strike for every %s Agility"], gold("1%"), gold(n1(c.crit)))
    agi[#agi + 1] = UP .. string.format(L["%s dodge for every %s Agility"], gold("1%"), gold(n1(c.dodge))) .. old()
    s:Card(ICON.agi, L["AGILITY"], table.concat(agi, "\n"))
    s:Card(ICON.sta, L["STAMINA"], UP .. string.format(L["%s health per point (it was 10 before December 1)"], gold(15)) .. "\n"
        .. muted(L["Your first 20 points give 1 each."]))
    if c.int then
        s:Card(ICON.int, L["INTELLECT"], lines(
            UP .. string.format(L["%s mana per point"], gold(15)) .. "  " .. muted(L["(your first 20 points give 1 each)"]),
            UP .. string.format(L["%s spell critical strike for every %s Intellect"], gold("1%"), gold(c.int))))
        s:Card(ICON.spi, L["SPIRIT"], lines(
            UP .. L["More mana back while you are not casting: see Spirit & mana."],
            UP .. L["More health back out of combat."],
            c.regen and (icon(ICON.int) .. L["Talents and spells that keep part of it while casting:"] .. " " .. pale(c.regen)) or nil))
    else
        s:Card(ICON.int, L["INTELLECT AND SPIRIT"], lines(
            L["No mana, so almost nothing for you."],
            UP .. L["Spirit gives more health back out of combat."],
            UP .. L["Intellect only helps weapon skills go up faster."] .. old()))
    end
    s:Card(ICON.sword, L["FOR EVERYONE"], lines(
        UP .. string.format(L["%s attack power = %s damage per second with your weapon"], gold(14), gold("+1")),
        muted(L["Numbers for level 60, before talents. Blessing of Kings adds 10% to every stat."])))
end

local function graph(s, key, def)
    local g = mp.graphs[key]
    if not g then
        g = W.Graph(s)
        mp.graphs[key] = g
        mp.defs = mp.defs or {}
        mp.defs[key] = def
    end
    s:Place(g, W.GRAPH_H)
    g:Draw(mp.defs[key])
end

-- What the player wears now; nil in combat (the game hides combat values) or when the game won't say.
local function mine(fn, ...)
    if not fn or (InCombatLockdown and InCombatLockdown()) then return nil end
    local ok, _, v = pcall(fn, "player", ...)
    if not ok or (issecretvalue and issecretvalue(v)) or type(v) ~= "number" then return nil end
    return v
end

function SHOW.armor(s)
    s:Card(ICON.armor, L["ARMOR STOPS PHYSICAL HITS"], lines(
        DOWN .. L["Swords, claws, arrows: more armor, less damage."],
        icon(ICON.spell) .. L["Armor does nothing against spells, bleeds and poisons."],
        icon(ICON.armor) .. string.format(L["The cap: %s less damage. Against a raid boss you reach it at %s armor."], gold("75%"),
            gold(W.Num(M.ARMOR_CAP))) .. old()))
    local v = mine(UnitArmor)
    if v and v > 0 then
        s:Card(ICON.you, L["YOU, RIGHT NOW"], string.format(L["%s armor. A raid boss hits you for 1,000:"], gold(W.Num(v))) .. "\n"
            .. damageRow(L["with your armor"], M.Armor(v)))
    end
    graph(s, "armor", { icon = ICON.armor, title = L["DAMAGE STOPPED BY ARMOR (RAID BOSS)"], max = 20000, step = 4000,
        top = 0.8, xName = L["Your armor"], fn = M.Armor, start = 6000,
        read = function(x)
            local share = M.Armor(x)
            return string.format(L["%s armor: a hit of 1,000 becomes %s"], gold(W.Num(x)), gold(W.Num(1000 * (1 - share))))
                .. "   " .. DOWN .. green(string.format(L["%s less"], pct(share)))
        end })
    local rows = { string.format(L["A raid boss hits for 1,000 physical damage:"]) }
    for _, a in ipairs({ 0, 2000, 4000, 6000, 8000, 12000, M.ARMOR_CAP }) do
        rows[#rows + 1] = damageRow(string.format(L["at %s armor"], W.Num(a)), M.Armor(a))
    end
    s:Card(ICON.boss, L["EXAMPLES"], table.concat(rows, "\n"))
    s:Card(GR.CARD_ICON.tips, L["NOT A STRAIGHT LINE"], lines(
        L["The first pieces of armor stop the most. The percentage then goes up more and more slowly."],
        L["Armor stays good for tanks: every 5,755 armor lets you survive as much as one more full health bar against a raid boss."]))
    s:Card(GR.CARD_ICON.text, L["THE FORMULA"], lines(
        pale(L["armor / (armor + 400 + 85 x attacker's level)"]),
        L["Checked on Forever in fight logs of level 60 players: 3,677 armor stopped 40.1% of the hits, the formula says 40.1%."],
        L["Raid bosses (level 63) follow the same formula, not measured yet."] .. old()))
end

function SHOW.resist(s)
    s:Card(ICON.resist, L["RESISTANCE STOPS SPELL DAMAGE"], lines(
        DOWN .. L["Fire, Frost, Nature, Shadow, Arcane: each has its own resistance."],
        icon(ICON.spell) .. L["Each spell loses a part, in steps of 10%: sometimes nothing, sometimes 20% or more. The numbers here are the average."],
        icon(ICON.armor) .. string.format(L["One spell never loses more than %s this way."], gold("75%")),
        icon(I .. "Spell_Holy_HolyBolt") .. L["There is no Holy resistance."]))
    local me = {}
    for _, d in ipairs({ { 2, "fire" }, { 3, "nature" }, { 4, "frost" }, { 5, "shadow" }, { 6, "arcane" } }) do
        local v = mine(UnitResistance, d[1])
        if v then
            local school = GR.DAMAGE[d[2]]
            me[#me + 1] = icon(school.icon) .. L[school.label] .. " " .. gold(W.Num(v)) .. "   " .. DOWN
                .. green(string.format(L["%s less"], pct(M.Resist(v), 1)))
        end
    end
    if #me > 0 then s:Card(ICON.you, L["YOU, RIGHT NOW (AGAINST A RAID BOSS)"], table.concat(me, "\n")) end
    graph(s, "resist", { icon = ICON.resist, title = L["DAMAGE STOPPED BY RESISTANCE (RAID BOSS)"], max = 400, step = 50,
        top = 0.8, xName = L["Your resistance"], fn = M.Resist, old = M.ResistOld, start = 100,
        legend = { L["WoW Forever"], L["Original game (cap at 315)"] },
        read = function(x)
            local share, was = M.Resist(x), M.ResistOld(x)
            return string.format(L["%s resistance: 1,000 damage becomes %s"], gold(W.Num(x)), gold(W.Num(1000 * (1 - share))))
                .. "   " .. DOWN .. green(string.format(L["%s less"], pct(share)))
                .. "   " .. muted(string.format(L["(it was %s)"], W.Num(1000 * (1 - was))))
        end })
    local rows = { L["A raid boss casts a spell of 1,000 damage. On average you take:"] }
    for _, r in ipairs({ 0, 1, 50, 100, 150, 200, 300 }) do
        rows[#rows + 1] = damageRow(string.format(L["at %s resistance"], r), M.Resist(r))
    end
    s:Card(ICON.boss, L["EXAMPLES"], table.concat(rows, "\n"))
    s:Card(GR.CARD_ICON.tips, L["NOT A STRAIGHT LINE, NO CAP TO AIM FOR"], lines(
        UP .. L["The first points are worth the most: 100 resistance stops 16%, 200 stops 28%, 300 stops 36%."],
        UP .. L["The easy way: a Paladin aura or a Shaman totem gives 60, Mark of the Wild gives 27. Together: 14% less damage."],
        L["In the original game, 315 resistance reached the 75% cap. On Forever you would need more than 1,500."]))
    s:Card(GR.CARD_ICON.warning, L["HOW SURE IS THIS"], lines(
        pale(L["resistance / (resistance + 8 x caster's level + 19)"]),
        L["Players worked it out from fight logs, from level 20 to 50. Nobody has measured level 60 raid bosses yet: here the same formula is carried on."],
        L["The character sheet still counts with the original straight line, so its number is higher than what the logs show."]), "goldPale")
end

function SHOW.hit(s)
    local function miss(ic, name, same, boss)
        return icon(ic) .. pale(name) .. "\n" .. W.TextBar(same, RED) .. "  " .. gold(same .. "%") .. " " .. L["missed on a level 60 enemy"]
            .. "\n" .. W.TextBar(boss, RED) .. "  " .. gold(boss .. "%") .. " " .. L["missed on a raid boss"]
    end
    s:Card(ICON.hit, L["HIT NEEDED TO NEVER MISS A RAID BOSS"], lines(
        icon(ICON.sword) .. string.format(L["Melee and ranged: %s hit"], gold("8%")),
        icon(ICON.spell) .. string.format(L["Spells: %s hit"], gold("17%")),
        UP .. L["Hit on gear works for everything: melee, ranged and spells."],
        L["More hit than that is wasted. Hit from talents counts too."]))
    s:Card(ICON.boss, L["HOW OFTEN YOU MISS WITHOUT ANY HIT"], lines(
        miss(ICON.sword, L["Melee and ranged"], 5, 8),
        miss(ICON.spell, L["Spells"], 4, 17),
        miss(ICON.dual, L["Auto attacks with two weapons (your abilities still miss 8%)"], 24, 27)))
    s:Card(I .. "Ability_Rogue_Ambush", L["DODGE AND PARRY: EXPERTISE"], lines(
        icon(ICON.agi) .. string.format(L["A raid boss dodges %s of your melee attacks. Expertise lowers it."], gold("6.5%")),
        icon(ICON.sword) .. string.format(L["It parries %s, only from the front."], gold("14%")) .. old(),
        UP .. L["Stand behind the boss: no parry at all."]))
    s:Card(I .. "Ability_MeleeDamage", L["GLANCING BLOWS"], lines(
        string.format(L["About %s of your melee auto attacks on a raid boss glance: they deal about %s less damage."], gold("40%"), gold("35%")),
        L["Hit does not stop them. Abilities, spells and ranged attacks never glance."],
        UP .. L["More weapon skill makes them hurt more."] .. old()))
end

function SHOW.defense(s)
    s:Card(ICON.defense, L["440 DEFENSE = NO CRITICAL HITS FROM RAID BOSSES"], lines(
        string.format(L["At level 60 you have %s Defense. You need %s more from gear, enchants and talents."], gold(300), gold(140)),
        L["A raid boss's critical hit deals double damage: this is a tank's first goal."]))
    local rows = {}
    for _, d in ipairs({ 300, 340, 380, 420, 440 }) do
        local c = M.CritTaken(d)
        if c < 0.05 then c = 0 end
        rows[#rows + 1] = W.TextBar(c * 10, RED) .. "  " .. gold(string.format("%.1f%%", c)) .. " " .. L["critical hits"] .. "   "
            .. string.format(L["at %d Defense"], d) .. (c == 0 and ("   " .. UP .. green(L["safe"])) or "")
    end
    s:Card(ICON.boss, L["HOW OFTEN A RAID BOSS CRITS YOU"], table.concat(rows, "\n"))
    s:Card(ICON.armor, L["EACH POINT OF DEFENSE"], lines(
        UP .. string.format(L["%s dodge, parry, block, and chance to be missed"], gold("0.04%")),
        DOWN .. string.format(L["%s chance to be critically hit"], gold("0.04%")),
        L["So 25 Defense = 1% of each."],
        string.format(L["In dungeons you need less: %s against level 60 enemies, %s against level 62 bosses."], gold(425), gold(435)) .. old()))
    s:Card(ICON.crush, L["CRUSHING BLOWS"], lines(
        icon(ICON.crush) .. string.format(L["A hit for %s damage. Only enemies 3 or more levels above you do it: at level 60, raid bosses."], red("150%")),
        W.TextBar(15, RED) .. "  " .. gold("15%") .. " " .. L["of a raid boss's hits"] .. old(),
        L["Defense alone does not lower this 15%. A shield does:"],
        icon(ICON.shieldblock) .. string.format(L["When miss + dodge + parry + block reach %s, there is no room left for a crushing blow."], gold("102.4%")) .. old(),
        UP .. L["Shield Block (Warrior) gives +75% block: crushing blows are gone while it is up."],
        L["Druids can't block or parry: they take crushing blows and count on armor and health."]))
end

function SHOW.pierce(s)
    s:Card(ICON.sunder, L["ARMOR PENETRATION: LOWER THE ENEMY'S ARMOR"], lines(
        L["No item gives armor penetration on Forever. It comes from talents, and from spells that lower armor for the whole raid:"],
        icon(ICON.sunder) .. DOWN .. string.format(L["Sunder Armor (Warrior), 5 times: %s armor"], gold("-2,250")),
        icon(I .. "Spell_Nature_FaerieFire") .. DOWN .. string.format(L["Faerie Fire (Druid): %s armor"], gold("-505"))))
    local bare, low = M.Armor(M.BOSS_ARMOR, 60), M.Armor(M.BOSS_ARMOR - 2250 - 505, 60)
    local function row(share, name)
        return W.TextBar(100 * (1 - share)) .. "  " .. gold(W.Num(1000 * (1 - share))) .. " " .. L["damage"] .. "   " .. name
    end
    s:Card(ICON.boss, L["YOUR 1,000 DAMAGE HIT ON A RAID BOSS"], lines(
        row(bare, L["boss with all its armor"]),
        row(low, L["with 5 Sunder Armor and Faerie Fire"]) .. "   " .. UP .. green(string.format(L["%s more"], pct((1 - low) / (1 - bare) - 1))),
        muted(string.format(L["With %s armor, the usual raid boss."], W.Num(M.BOSS_ARMOR))) .. old()))
    s:Card(ICON.pierce, L["SPELL PIERCING: NEW ON FOREVER"], lines(
        L["On caster gear: \"Your spells pierce X Magical Resistance\"."],
        DOWN .. L["It first removes the enemy's resistance."],
        UP .. L["What is left over is a bonus: some spells deal 10% or 20% extra damage."],
        L["Damage over time spells mostly get no bonus."]))
    s:Card(ICON.spell, L["WHAT THE BONUS IS WORTH"], lines(
        UP .. string.format(L["%s Spell Piercing: about %s more damage on an enemy without resistance"], gold(15), gold(pct(M.Pierce(15), 1))),
        UP .. string.format(L["%s Spell Piercing: about %s more damage"], gold(30), gold(pct(M.Pierce(30), 1))),
        L["Below 6 points, there is no bonus at level 60."],
        L["Curse of the Elements lowers resistance to 0, never below."],
        muted(L["Measured by players up to level 50, worked out for level 60."])))
end

function SHOW.crit(s)
    s:Card(ICON.crit, L["CRITICAL HITS"], lines(
        icon(ICON.sword) .. UP .. string.format(L["Melee and ranged: %s damage"], gold("200%")),
        icon(ICON.spell) .. UP .. string.format(L["Spells and heals: %s"], gold("150%")),
        L["Crit on gear works for melee, ranged, spells and heals. Some talents make critical hits bigger."],
        L["On Forever, most damage and heal over time effects can crit too."]))
    s:Card(ICON.haste, L["HASTE"], lines(
        UP .. L["Faster attacks and faster casts."],
        string.format(L["A 3 second cast with 10%% haste takes %s seconds (3 / 1.10), not 2.70."], gold("2.73")),
        L["Testers say it also shortens the global cooldown, and does not make damage over time tick faster."]))
    s:Card(ICON.sword, L["ATTACK POWER"], lines(
        UP .. string.format(L["%s attack power = %s damage per second with your weapon"], gold(14), gold("+1")),
        L["A slow weapon gets more of it in each hit: 140 attack power adds 20 damage per hit at speed 2.0, 36 at speed 3.6."]))
end

function SHOW.mana(s)
    s:Card(ICON.spi, L["SPIRIT GIVES YOUR MANA BACK"], lines(
        UP .. string.format(L["Your first 50 Spirit: %s mana every 5 seconds per point"], gold("1.25")),
        UP .. string.format(L["Each point after that: %s mana every 5 seconds"], gold("0.63")),
        L["The same for every class. Level and Intellect change nothing."]))
    local rows = {}
    for _, v in ipairs({ 50, 100, 200, 300, 400 }) do
        local r = M.SpiritRegen(v)
        rows[#rows + 1] = W.TextBar(r / 3) .. "  " .. gold(W.Num(r)) .. " " .. L["mana every 5 seconds"] .. "   " .. string.format(L["at %d Spirit"], v)
    end
    s:Card(ICON.int, L["HOW MUCH, WHILE YOU ARE NOT CASTING"], table.concat(rows, "\n"))
    s:Card(GR.CARD_ICON.tips, L["THE 5 SECOND RULE"], lines(
        L["After a spell that costs mana, Spirit stops giving mana for 5 seconds."] .. old(),
        L["Some talents and spells keep a part of it while you cast:"],
        icon(ICON.int) .. "Druid: Reflection 50%,  Priest: Meditation 50%,  Shaman: Mindfulness 50%",
        icon(ICON.int) .. "Mage: Arcane Meditation 50% + Mage Armor 50%",
        icon(ICON.int) .. "Hunter: Bestial Discipline 50%,  Paladin: Reverence 30%",
        L["Warlocks have none: they use Life Tap."]))
end
mp.SHOW = SHOW

----------------------------------------------------------------------
-- The page
----------------------------------------------------------------------
local function pickedButton(col, key)
    for _, b in ipairs(col.buttons or {}) do if b:IsShown() and b.key == key then return b end end
end

local function fill(keep)
    local items = {}
    for _, t in ipairs(TOPICS) do items[#items + 1] = { key = t.key, name = L[t.name], icon = t.icon, tip = L[t.tip] } end
    mp.col:Fill(items, mp.key)
    local stats = mp.key == "stats"
    if stats then
        if not mp.class then
            local _, c = UnitClass("player")
            mp.class = M.classes[c] and c or "WARRIOR"
        end
        local list = {}
        for _, c in ipairs(ns.Encyclopedia.CLASSES) do
            local l, r, t, b = Theme.ClassCoords(c)
            list[#list + 1] = { key = c, name = className(c), icon = Theme.CLASS_ICONS, coords = { l, r, t, b } }
        end
        mp.col2:Fill(list, mp.class)
    end
    mp.col2:SetShown(stats)
    local s = mp.stack
    s:ClearAllPoints()
    s:SetPoint("TOPLEFT", stats and mp.col2 or mp.col, "TOPRIGHT", W.COL_GAP, 0)
    s:SetPoint("BOTTOMRIGHT", -30, 8)
    for _, g in pairs(mp.graphs) do g:Hide() end
    s:Begin()
    SHOW[mp.key](s)
    s:Finish(keep == true)
    if stats then
        mp.thread:Link(pickedButton(mp.col, mp.key), pickedButton(mp.col2, mp.class))
        mp.thread2:Link(pickedButton(mp.col2, mp.class), mp.hook)
    else
        mp.thread2:Link(nil, nil)
        mp.thread:Link(pickedButton(mp.col, mp.key), mp.hook)
    end
end

local function build(page)
    mp.thread, mp.thread2 = W.GoldThread(page), W.GoldThread(page)
    mp.col = W.IconColumn(page, function(key) mp.key = key; fill() end)
    mp.col:SetPoint("TOPLEFT", 0, 0)
    mp.col:SetPoint("BOTTOMLEFT", 0, 0)
    mp.col2 = W.IconColumn(page, function(key) mp.class = key; fill() end)
    mp.col2.inner = true                  -- linked by this page's own thread
    mp.col2:SetPoint("TOPLEFT", mp.col, "TOPRIGHT", W.COL_GAP, 0)
    mp.col2:SetPoint("BOTTOMLEFT", mp.col, "BOTTOMRIGHT", W.COL_GAP, 0)
    mp.stack = GR.Stack(page)
    -- Where the thread meets the first card: its left edge, level with its title.
    mp.hook = CreateFrame("Frame", nil, page)
    mp.hook:SetSize(1, 1)
    mp.hook:SetPoint("TOPLEFT", mp.stack, "TOPLEFT", 0, -22)
    -- The cards are as wide as the page: laid out again when the window is resized.
    page:HookScript("OnSizeChanged", function(self) if self:IsShown() then fill(true) end end)
end

ns.MechanicsPage = mp
ns.Window.AddPage({ section = "encyclopedia", key = "mechanics", title = "Game mechanics", order = 1.5, group = "Changes & classes",
    build = build, show = function() fill() end })
