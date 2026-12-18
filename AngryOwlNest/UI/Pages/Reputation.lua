----------------------------------------------------------------------
-- Angry Owl Nest - Encyclopedia > Reputation (Kawa 2026-12-18)
-- Left: "How reputation works" (the general rule, how to save time),
-- then the factions that differ. Gold thread to the right: gold cards
-- (kills and where they stop, what has no limit, what to keep for later).
-- Data/Reputation.lua. Research: knowledge/factions/reputation-farming.md.
----------------------------------------------------------------------
local _, ns = ...
local W, L = ns.Widgets, ns.L
local GR = ns.GuideReader

local I = "Interface\\Icons\\"
local rp = { key = "rules" }

local CARD_ICON = {
    ["KILLS"] = I .. "Ability_DualWield",
    ["NO LIMIT"] = I .. "INV_Misc_Bag_10",
    ["SAVE FOR LATER"] = I .. "INV_Box_01",
    ["NO KILLS"] = I .. "Ability_DualWield",
}

local function factionOf(key)
    for _, f in ipairs(ns.ReputationData.factions) do if f.key == key then return f end end
end

local function pickedButton(col, key)
    for _, b in ipairs(col.buttons or {}) do if b:IsShown() and b.key == key then return b end end
end

local function fill()
    local D = ns.ReputationData
    local items = { { key = "rules", name = L["How reputation works"], icon = I .. "INV_Misc_Book_09" } }
    for _, f in ipairs(D.factions) do
        items[#items + 1] = { key = f.key, name = L[f.name], icon = I .. f.icon, tip = L[f.tip] }
    end
    if not factionOf(rp.key) then rp.key = "rules" end
    rp.col:Fill(items, rp.key)

    local s = rp.stack
    s:Begin()
    local cards = rp.key == "rules" and D.rules or factionOf(rp.key).cards
    for _, c in ipairs(cards) do
        local title = c[1]
        local warn = title:find("NOT CONFIRMED") or title:find("FOREVER CHANGE")
        local icon = CARD_ICON[title] or (warn and GR.CARD_ICON.warning)
            or (title == "HOW TO SAVE TIME" and GR.CARD_ICON.tips) or GR.CARD_ICON.text
        s:Card(icon, L[title], GR.Highlight(L[c[2]]), warn and "goldPale" or nil)
    end
    s:Finish()
    rp.thread:Link(pickedButton(rp.col, rp.key), rp.hook)
end

local function build(page)
    rp.thread = W.GoldThread(page)
    rp.col = W.IconColumn(page, function(key) rp.key = key; fill() end)
    rp.col:SetPoint("TOPLEFT", 0, 0)
    rp.col:SetPoint("BOTTOMLEFT", 0, 0)
    rp.stack = GR.Stack(page)
    rp.stack:SetPoint("TOPLEFT", rp.col, "TOPRIGHT", W.COL_GAP, 0)
    rp.stack:SetPoint("BOTTOMRIGHT", -30, 8)
    -- Where the thread meets the first card: its left edge, level with its title.
    rp.hook = CreateFrame("Frame", nil, page)
    rp.hook:SetSize(1, 1)
    rp.hook:SetPoint("TOPLEFT", rp.stack, "TOPLEFT", 0, -22)
end

ns.ReputationPage = rp
ns.Window.AddPage({ section = "encyclopedia", key = "reputation", title = "Reputation", order = 32, group = "Quests & items",
    build = build, show = fill })
