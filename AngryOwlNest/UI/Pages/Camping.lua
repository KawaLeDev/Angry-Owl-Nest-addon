----------------------------------------------------------------------
-- Angry Owl Nest - Encyclopedia > Camping (Kawa 2026-12-17)
-- Left: How camping works, Campfires, then every profession (game icons).
-- Gold thread to the right: one gold card per tier (tier 1 from the trainer,
-- tiers 2 and 3 from a blueprint): the object, its buff, the blueprint, who
-- drops it and how often, the materials. Items are game links (hover =
-- tooltip). Data/Camping.lua. Research: knowledge/data/professions/camping-forever.md.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local GR = ns.GuideReader

local I = "Interface\\Icons\\"
local cp = { key = "rules" }

local function itemIcon(id, fallback)
    local get = C_Item and C_Item.GetItemIconByID
    if get and id then
        local ok, t = pcall(get, id)
        if ok and t then return t end
    end
    return I .. (fallback or "INV_Misc_QuestionMark")
end

local function profOf(line)
    for _, p in ipairs(ns.CampingData.profs) do if p.line == line then return p end end
end

-- "1 x [Peacebloom], 1 x [Empty Vial]"
local function matsText(list)
    local out = {}
    for _, m in ipairs(list or {}) do out[#out + 1] = m[2] .. " x {i:" .. m[1] .. ":" .. m[3] .. "}" end
    return table.concat(out, ", ")
end

-- "Rath'mael, Ruins of Lordaeron: 7.3%" (or "chance not known"), several joined by "or".
function cp.DropsText(drops)
    local out = {}
    for _, d in ipairs(drops or {}) do
        local chance = d[3] and Theme.Hex("gold", string.format("%.1f%%", d[3])) or Theme.Hex("muted", L["chance not known"])
        out[#out + 1] = Theme.Hex("goldPale", d[1]) .. ", " .. d[2] .. ": " .. chance
    end
    return table.concat(out, Theme.Hex("muted", L[" or "]))
end

local function blueprintLines(lines, t)
    if not t.bp then return end
    lines[#lines + 1] = L["Blueprint:"] .. " {i:" .. t.bp .. ":" .. ns.CampingData.BlueprintName(t) .. "}"
    lines[#lines + 1] = L["Drops from:"] .. " " .. cp.DropsText(t.drops)
end

local function matLines(lines, t)
    lines[#lines + 1] = L["Materials:"] .. " " .. matsText(t.mats)
    if t.tools then lines[#lines + 1] = L["Tool (kept):"] .. " " .. matsText(t.tools):gsub("^1 x ", "") end
end

function cp.FireText(f)
    local lines = {
        "{i:" .. f.item .. ":" .. f.name .. "}   " .. Theme.Hex("gold", string.format(L["%d camp objects"], f.slots)),
        f.learn == f.use and string.format(L["Cooking %d."], f.use)
            or string.format(L["Learn at Cooking %d, place it at Cooking %d."], f.learn, f.use),
    }
    if f.bp then blueprintLines(lines, f) else lines[#lines + 1] = L["From the Cooking trainer."] end
    matLines(lines, f)
    if f.note then lines[#lines + 1] = Theme.Hex("muted", L[f.note]) end
    return table.concat(lines, "\n")
end

function cp.TierText(p, n)
    local t = p.tiers[n]
    local lines = { "{i:" .. t.item .. ":" .. t.name .. "}   " .. Theme.Hex("muted", string.format(L["skill %d"], t.skill)) }
    if n == 1 then
        lines[#lines + 1] = L["From the trainer, or the quest Camping 101."]
        lines[#lines + 1] = L["Camp buff at level 60:"] .. " " .. Theme.Hex("success", L[t.buff])
        if t.stack then lines[#lines + 1] = Theme.Hex("muted", string.format(L["Does not stack with %s."], L[t.stack])) end
    else
        local base = p.tiers[1]
        if base.campfire then
            lines[#lines + 1] = L["Does:"] .. " " .. Theme.Hex("success", L[t.does])
        else
            lines[#lines + 1] = string.format(L["Gives the %s buff too, plus:"], base.name) .. " " .. Theme.Hex("success", L[t.does])
        end
        blueprintLines(lines, t)
    end
    matLines(lines, t)
    return table.concat(lines, "\n")
end

local function pickedButton(col, key)
    for _, b in ipairs(col.buttons or {}) do if b:IsShown() and b.key == key then return b end end
end

local function fill()
    local D = ns.CampingData
    local items = {
        { key = "rules", name = L["How camping works"], icon = I .. "INV_Misc_Book_09" },
        { key = "fires", name = L["Campfires"], icon = itemIcon(279974, "Spell_Fire_Fire"), tip = L["Basic 3, Journeyman 5, Expert 10 objects"] },
    }
    for _, p in ipairs(D.profs) do
        items[#items + 1] = { key = p.line, name = ns.Professions.LineName(p.line), icon = I .. p.icon }
    end
    cp.col:Fill(items, cp.key)

    local s = cp.stack
    s:Begin()
    if cp.key == "rules" then
        for _, box in ipairs(D.rules) do
            local icon = box[1]:find("REPORTED") and GR.CARD_ICON.warning or box[1]:find("RAID") and I .. "INV_Misc_Head_Dragon_Black"
                or box[1]:find("DROP") and GR.CARD_ICON.game or GR.CARD_ICON.text
            s:Card(icon, L[box[1]], GR.Highlight(L[box[2]]), box[1]:find("REPORTED") and "goldPale" or nil)
        end
    else
        local fires = cp.key == "fires" or profOf(cp.key).fires
        if fires then
            for _, f in ipairs(D.fires) do
                s:Card(itemIcon(f.item, "Spell_Fire_Fire"), (L[f.name]:gsub(" Kit$", "")):upper(), cp.FireText(f))
            end
        end
        if cp.key == "fires" then
            s:Card(GR.CARD_ICON.tips, L["GOOD TO KNOW"], L[D.woodNote] .. "\n"
                .. L["Each player around the fire places one object of their own profession: see the professions on the left."])
        else
            local p = profOf(cp.key)
            for n = (fires and 2 or 1), 3 do
                local t = p.tiers[n]
                s:Card(itemIcon(t.item, p.icon), string.format(L["TIER %d: %s"], n, L[t.name]:upper()), cp.TierText(p, n))
            end
        end
    end
    s:Finish()
    cp.thread:Link(pickedButton(cp.col, cp.key), cp.hook)
end

local function build(page)
    cp.thread = W.GoldThread(page)
    cp.col = W.IconColumn(page, function(key) cp.key = key; fill() end)
    cp.col:SetPoint("TOPLEFT", 0, 0)
    cp.col:SetPoint("BOTTOMLEFT", 0, 0)
    cp.stack = GR.Stack(page)
    cp.stack:SetPoint("TOPLEFT", cp.col, "TOPRIGHT", W.COL_GAP, 0)
    cp.stack:SetPoint("BOTTOMRIGHT", -30, 8)
    -- Where the thread meets the first card: its left edge, level with its title.
    cp.hook = CreateFrame("Frame", nil, page)
    cp.hook:SetSize(1, 1)
    cp.hook:SetPoint("TOPLEFT", cp.stack, "TOPLEFT", 0, -22)
end

ns.CampingPage = cp
ns.Window.AddPage({ section = "encyclopedia", key = "camping", title = "Camping", order = 22, group = "Craft",
    build = build, show = fill })
