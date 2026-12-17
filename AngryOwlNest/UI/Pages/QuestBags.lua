----------------------------------------------------------------------
-- Angry Owl Nest - Encyclopedia > Quest bags (Kawa 2026-12-15) and
-- Encyclopedia > Useful items (work in progress).
-- Quest bags: every quest reward bag of 12 slots or more on WoW Forever.
-- A column of bags (game icon, slot count) on the left, the picked bag in a
-- gold card: slots, level, faction, class, then the quest steps (quests and
-- items as game links, your faction first). Data/QuestBags.lua.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L

local qb = { key = nil }

local function bagIcon(id)
    local get = C_Item and C_Item.GetItemIconByID
    if get then
        local ok, t = pcall(get, id)
        if ok and t then return t end
    end
    return "Interface\\Icons\\INV_Misc_Bag_10"
end

local function className(class)
    local names = LOCALIZED_CLASS_NAMES_MALE
    return (names and names[class]) or (class:sub(1, 1) .. class:sub(2):lower())
end

local function bagOf(key)
    for _, b in ipairs(ns.QuestBagData) do if b.key == key then return b end end
end

local function myFaction()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return f == "Alliance" and "Alliance" or "Horde"
end

-- The card text: facts line, then the steps (shared ones and your faction's
-- first, the other faction's after), then the free bags that are no quest.
function qb.Text(b)
    local mine = myFaction()
    local other = mine == "Alliance" and "Horde" or "Alliance"
    local facts = { W.ItemLink(b.item, b.name), Theme.Hex("gold", string.format(L["%d slots"], b.slots)) }
    if b.kind ~= "Bag" then facts[#facts + 1] = L[b.kind] end
    facts[#facts + 1] = Theme.Hex("muted", string.format(L["level %d"], b.lvl))
    facts[#facts + 1] = b.faction and L[b.faction .. " only"] or L["Both factions"]
    if b.class then facts[#facts + 1] = Theme.ClassText(b.class, className(b.class)) end
    if b.unique then facts[#facts + 1] = Theme.Hex("muted", L["Unique"]) end
    if b.group then facts[#facts + 1] = Theme.Hex("danger", L["Group needed"]) end
    local lines = { table.concat(facts, "   ") }
    if b.unconfirmed then
        lines[#lines + 1] = ""
        lines[#lines + 1] = W.WipIcon(14) .. " " .. Theme.Hex("danger", L["Not confirmed on Forever yet: check in game before you farm for it."])
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = Theme.Hex("gold", L["HOW TO GET IT"])
    local n = 0
    local function add(st)
        n = n + 1
        lines[#lines + 1] = n .. ". " .. W.LinkText(st.text, b.lvl)
    end
    local hasOther = false
    for _, st in ipairs(b.steps) do
        if st.faction == nil or st.faction == mine then add(st) elseif st.faction == other then hasOther = true end
    end
    if hasOther and not b.faction then
        lines[#lines + 1] = ""
        lines[#lines + 1] = Theme.Hex("gold", string.format(L["%s STEPS"], other:upper()))
        n = 0
        for _, st in ipairs(b.steps) do if st.faction == other then add(st) end end
    end
    return table.concat(lines, "\n")
end

local function fill()
    local items = {}
    for _, b in ipairs(ns.QuestBagData) do
        local who = b.class and className(b.class) or (b.faction and L[b.faction .. " only"]) or L["Both factions"]
        items[#items + 1] = { key = b.key, name = b.name, icon = bagIcon(b.item), count = b.slots,
            tip = string.format(L["%d slots"], b.slots) .. ", " .. string.format(L["level %d"], b.lvl) .. ", " .. who }
    end
    qb.key = qb.key or items[1].key
    qb.col:Fill(items, qb.key)
    local b = bagOf(qb.key)
    qb.icon:SetTexture(bagIcon(b.item))
    qb.title:SetText(b.name)
    local extras = {}
    for _, e in ipairs(ns.QuestBagExtras or {}) do extras[#extras + 1] = "  " .. W.LinkText(e) end
    qb.body:SetText(qb.Text(b) .. "\n\n" .. Theme.Hex("gold", L["FREE BAGS THAT ARE NO QUEST"]) .. "\n" .. table.concat(extras, "\n"))
end

local function build(page)
    qb.col = W.IconColumn(page, function(key) qb.key = key; fill() end)
    qb.col:SetPoint("TOPLEFT", 0, 0)
    qb.col:SetPoint("BOTTOMLEFT", 0, 0)
    local panel = CreateFrame("Frame", nil, page)
    W.Box(panel, "glass", "lineGold", "md")
    panel:SetPoint("TOPLEFT", qb.col, "TOPRIGHT", W.COL_GAP, 0)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    qb.icon = panel:CreateTexture(nil, "ARTWORK")
    qb.icon:SetSize(36, 36)
    qb.icon:SetPoint("TOPLEFT", 16, -14)
    qb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    qb.title = W.Text(panel, "display", "gold")
    qb.title:SetPoint("LEFT", qb.icon, "RIGHT", 10, 0)
    local src = W.Text(panel, "small", "inkMuted", "RIGHT")
    src:SetPoint("TOPRIGHT", -16, -16)
    src:SetText(L["Hover a quest or item for its tooltip. Data: AllTheThings (MIT), Wowhead, WoW Forever."])
    qb.body = W.ScrollText(panel, "body")
    qb.body:SetPoint("TOPLEFT", qb.icon, "BOTTOMLEFT", 0, -12)
    qb.body:SetPoint("BOTTOMRIGHT", -30, 12)
    qb.body:EnableLinks()
end

ns.QuestBagsPage = qb
ns.Window.AddPage({ section = "encyclopedia", key = "bags", title = "Quest bags", order = 31, group = "Quests & items",
    build = build, show = fill })

-- Useful items (Kawa 2026-12-15): speed, mount speed, CC breakers and other
-- on-use items. Researched (knowledge/items/useful-items-forever.md), built later.
local function buildUseful(page)
    local wip = W.WorkInProgress(page, L["Useful items is coming: run speed and mount speed items (Nifty Stopwatch, Carrot on a Stick...), "
        .. "items that break roots and slows (Spider Belt...), and other handy on-use items, with how to get each one."])
    wip:SetPoint("TOPLEFT", 0, 0)
    wip:SetWidth(560)
end

ns.Window.AddPage({ section = "encyclopedia", key = "useful", title = "Useful items", order = 32, group = "Quests & items", wip = true,
    build = buildUseful })
