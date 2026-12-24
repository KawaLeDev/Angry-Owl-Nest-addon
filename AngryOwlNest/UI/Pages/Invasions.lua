----------------------------------------------------------------------
-- Angry Owl Nest - Encyclopedia > Elemental invasions (Kawa 2026-12-24)
-- Left: "How invasions work", then the four zones. Gold thread to the
-- right: gold cards (where, the boss, loot, materials), items as game links.
-- Data/Invasions.lua. Research: knowledge/data/events/elemental-invasions-forever.md.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local GR = ns.GuideReader

local I = "Interface\\Icons\\"
local iv = { key = "rules" }

local RULE_ICON = {
    ["NOT CONFIRMED ON FOREVER"] = GR.CARD_ICON.warning,
    ["WHY GO"] = I .. "INV_Misc_Bag_10",
    ["WHAT TO BRING"] = GR.CARD_ICON.consumables,
}

local function zoneOf(key)
    for _, z in ipairs(ns.InvasionData.zones) do if z.key == key then return z end end
end

local function pickedButton(col, key)
    for _, b in ipairs(col.buttons or {}) do if b:IsShown() and b.key == key then return b end end
end

local function chance(n) return Theme.Hex("gold", string.format("%d%%", n)) end

function iv.WhereText(z)
    local invader = z.ilvl and string.format(L["%s, level %s"], z.invader, z.ilvl) or z.invader
    return table.concat({
        L[z.place] .. ".",
        L["Boss at:"] .. " " .. Theme.Hex("goldPale", z.where),
        L["Sign:"] .. " " .. L[z.sign],
        L["Invaders:"] .. " " .. invader,
        L["Bring:"] .. " {i:" .. z.potion[1] .. ":" .. z.potion[2] .. "}",
    }, "\n")
end

function iv.LootText(z)
    local lines = {}
    for _, it in ipairs(z.loot) do
        lines[#lines + 1] = "{i:" .. it[1] .. ":" .. it[2] .. "}  " .. chance(it[4]) .. "  " .. Theme.Hex("muted", L[it[3]])
    end
    return table.concat(lines, "\n")
end

function iv.MatsText(z)
    local lines = {}
    for _, m in ipairs(z.mats) do
        lines[#lines + 1] = m[3] .. " x {i:" .. m[1] .. ":" .. m[2] .. "}  " .. chance(m[4])
    end
    if z.farm then lines[#lines + 1] = L[z.farm] end
    return table.concat(lines, "\n")
end

local function fill()
    local D = ns.InvasionData
    local items = { { key = "rules", name = L["How invasions work"], icon = I .. "INV_Misc_Book_09" } }
    for _, z in ipairs(D.zones) do
        items[#items + 1] = { key = z.key, name = L[z.zone], icon = I .. z.icon, tip = L[z.element] .. ": " .. z.boss }
    end
    iv.col:Fill(items, iv.key)

    local s = iv.stack
    s:Begin()
    local z = zoneOf(iv.key)
    if z then
        s:Card(I .. z.icon, string.format(L["WHERE: %s INVASION"], L[z.element]:upper()), iv.WhereText(z))
        s:Card(GR.CARD_ICON.bosses, string.format(L["%s, LEVEL %d ELITE"], z.boss:upper(), z.lvl), GR.Highlight(L[z.fight]))
        s:Card(I .. "INV_Misc_Bag_10", L["BOSS LOOT (CLASSIC CHANCES)"], iv.LootText(z))
        s:Card(I .. "INV_Misc_Gem_Pearl_04", L["MATERIALS FROM THE BOSS (CLASSIC CHANCES)"], iv.MatsText(z))
        s:Card(GR.CARD_ICON.warning, L["NOT CONFIRMED ON FOREVER"],
            L["Nobody reported this invasion on Forever yet. Item stats are Forever's; the rest is old Classic data."], "goldPale")
    else
        for _, c in ipairs(D.rules) do
            local warn = c[1]:find("NOT CONFIRMED") ~= nil
            s:Card(RULE_ICON[c[1]] or GR.CARD_ICON.text, L[c[1]], GR.Highlight(L[c[2]]), warn and "goldPale" or nil)
        end
    end
    s:Finish()
    iv.thread:Link(pickedButton(iv.col, iv.key), iv.hook)
end

local function build(page)
    iv.thread = W.GoldThread(page)
    iv.col = W.IconColumn(page, function(key) iv.key = key; fill() end)
    iv.col:SetPoint("TOPLEFT", 0, 0)
    iv.col:SetPoint("BOTTOMLEFT", 0, 0)
    iv.stack = GR.Stack(page)
    iv.stack:SetPoint("TOPLEFT", iv.col, "TOPRIGHT", W.COL_GAP, 0)
    iv.stack:SetPoint("BOTTOMRIGHT", -30, 8)
    -- Where the thread meets the first card: its left edge, level with its title.
    iv.hook = CreateFrame("Frame", nil, page)
    iv.hook:SetSize(1, 1)
    iv.hook:SetPoint("TOPLEFT", iv.stack, "TOPLEFT", 0, -22)
end

ns.InvasionsPage = iv
ns.Window.AddPage({ section = "encyclopedia", key = "invasions", title = "Elemental invasions", order = 32.5, group = "Quests & items",
    build = build, show = fill })
