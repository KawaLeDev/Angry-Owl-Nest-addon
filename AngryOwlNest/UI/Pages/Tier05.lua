----------------------------------------------------------------------
-- Angry Owl Nest - Encyclopedia > Tier 0.5 sets (Kawa 2026-12-24)
-- Left: the nine classes, opened on yours. Right, linked by the gold thread,
-- the whole guide of that class in cards, top to bottom: what you get, what to
-- prepare, the Tier 0 pieces and where they drop, then the four hand-ins step
-- by step. The steps are the same for everyone (Data/Tier05.lua, written
-- once); the few that depend on the class are filled in and marked in gold.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local GR = ns.GuideReader

local I = "Interface\\Icons\\"
local tp = { class = nil }

local QUESTS = { "An Earnest Proposition", "Just Compensation", "Anthion's Parting Words", "Saving the Best for Last" }
local STAGE_ICON = { "INV_Bracer_07", "INV_Gauntlets_17", "INV_Boots_05", "INV_Helmet_24" }

local function className(class)
    local names = LOCALIZED_CLASS_NAMES_MALE
    return names and names[class] or (class:sub(1, 1) .. class:sub(2):lower())
end

local function item(p) return "{i:" .. p[1] .. ":" .. p[2] .. "}" end
local function quest(id, name) return "{q:" .. id .. ":" .. name .. "}" end

-- What each <name> of the steps stands for, for a class and a faction.
function tp.Words(class, faction)
    local D = ns.Tier05Data
    local c, f = D.classes[class], D.factions[faction]
    local w = {}
    for k, v in pairs(f) do w[k] = v end
    for n, name in ipairs(QUESTS) do w["q" .. n] = quest(c.quests[faction][n], name) end
    for n, p in ipairs(c.pieces) do w["t" .. n] = item(p) end
    -- New on Forever: these two get this quest at the city, not from Anthion.
    local city = (class == "PALADIN" and faction == "Horde") or (class == "SHAMAN" and faction == "Alliance")
    w.q3giver = city and string.format(L["from %s"], f.npc) or L["from Anthion"]
    w.c1 = quest(c.first.rq, "Components of Importance")
    w.c2 = quest(c.second.rq, "More Components of Importance")
    w.l = quest(c.first.bq, "The Left Piece of Lord Valthalak's Amulet")
    w.r = quest(c.second.bq, "The Right Piece of Lord Valthalak's Amulet")
    w.relic1, w.relic2 = D.relics[c.first.relic], D.relics[c.second.relic]
    local b1, b2 = D.bosses[c.first.boss], D.bosses[c.second.boss]
    w.boss1, w.place1, w.boss2, w.place2 = b1[1], b1[2], b2[1], b2[2]
    return w
end

function tp.Fill(text, words)
    return (text:gsub("<([%w_]+)>", function(k) return words[k] end))
end

function tp.GetText(class)
    local c = ns.Tier05Data.classes[class]
    local lines = {}
    if #c.versions > 1 then lines[#lines + 1] = L["At each hand-in, choose the version of your role:"] end
    for _, v in ipairs(c.versions) do
        local links = {}
        for _, p in ipairs(v[3]) do links[#links + 1] = item(p) end
        local name = v[1] ~= "" and (v[1] .. " (" .. v[2] .. ")") or L["One version for all specs"]
        lines[#lines + 1] = Theme.Hex("gold", name .. ": ") .. table.concat(links, ", ")
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = Theme.Hex("gold", L["Set bonuses"])
    for n, b in ipairs(c.bonus) do
        lines[#lines + 1] = Theme.Hex("goldPale", string.format(L["%d pieces:"], n + 1)) .. " " .. b
    end
    return table.concat(lines, "\n")
end

function tp.PrepareText(words)
    local D = ns.Tier05Data
    local lines = { Theme.Hex("gold", L["Materials (craft, buy or order in the guild)"]) }
    for _, m in ipairs(D.mats) do
        lines[#lines + 1] = m[2] .. " x " .. item({ m[1], m[3] }) .. Theme.Hex("muted", "  " .. string.format(L["part %d"], m[4]))
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = Theme.Hex("gold", L["Gold"]) .. "  " .. D.total
    for _, g in ipairs(D.fees) do
        lines[#lines + 1] = Theme.Hex("goldPale", g[2]) .. "  " .. tp.Fill(g[3], words) .. Theme.Hex("muted", "  " .. string.format(L["part %d"], g[1]))
    end
    return table.concat(lines, "\n")
end

function tp.PiecesText(class)
    local D, lines = ns.Tier05Data, {}
    for n, p in ipairs(D.classes[class].pieces) do
        lines[#lines + 1] = Theme.Hex("muted", L[D.slots[n]] .. ": ") .. item(p) .. "  " .. p[3]
    end
    return table.concat(lines, "\n")
end

function tp.StageText(stage, words)
    local lines = { Theme.Hex("goldPale", L[stage.who]) }
    for n, text in ipairs(stage.steps) do
        local mine = text:sub(1, 1) == "*"
        lines[#lines + 1] = n .. ". " .. (mine and Theme.Hex("gold", L["Your class:"]) .. " " or "") .. tp.Fill(mine and text:sub(2) or text, words)
    end
    return table.concat(lines, "\n")
end

local function pickedButton(col, key)
    for _, b in ipairs(col.buttons or {}) do if b:IsShown() and b.key == key then return b end end
end

local function fill()
    local D = ns.Tier05Data
    if not tp.class then
        local _, c = UnitClass("player")
        tp.class = D.classes[c] and c or "WARRIOR"
    end
    local items = {}
    for _, c in ipairs(ns.Encyclopedia.CLASSES) do
        local l, r, t, b = Theme.ClassCoords(c)
        items[#items + 1] = { key = c, name = className(c), icon = Theme.CLASS_ICONS, coords = { l, r, t, b }, tip = D.classes[c].new }
    end
    tp.col:Fill(items, tp.class)

    local c = D.classes[tp.class]
    local faction = UnitFactionGroup and UnitFactionGroup("player") == "Alliance" and "Alliance" or "Horde"
    local words = tp.Words(tp.class, faction)
    local s = tp.stack
    s:Begin()
    s:Card(GR.CARD_ICON.gear, L["WHAT YOU GET: "] .. c.new:upper(),
        string.format(L["Four hand-ins turn your 8 Tier 0 pieces (%s) into Tier 0.5. 29 quests, from level 58."], c.old) .. "\n\n" .. tp.GetText(tp.class))
    s:Card(I .. "INV_Misc_Bag_08", L["WHAT TO PREPARE"], tp.PrepareText(words))
    s:Card(GR.CARD_ICON.bosses, L["YOUR TIER 0 PIECES AND WHERE THEY DROP"], tp.PiecesText(tp.class))
    for n, stage in ipairs(D.stages) do
        s:Card(I .. STAGE_ICON[n], string.format(L["PART %d: %s"], n, L[stage.title]), tp.StageText(stage, words))
    end
    local tips = {}
    for _, t in ipairs(D.tips) do tips[#tips + 1] = "- " .. t end
    s:Card(GR.CARD_ICON.tips, L["GOOD TO KNOW"], table.concat(tips, "\n"))
    s:Finish()
    tp.thread:Link(pickedButton(tp.col, tp.class), tp.hook)
end

local function build(page)
    tp.thread = W.GoldThread(page)
    tp.col = W.IconColumn(page, function(key) tp.class = key; fill() end)
    tp.col:SetPoint("TOPLEFT", 0, 0)
    tp.col:SetPoint("BOTTOMLEFT", 0, 0)
    tp.stack = GR.Stack(page)
    tp.stack:SetPoint("TOPLEFT", tp.col, "TOPRIGHT", W.COL_GAP, 0)
    tp.stack:SetPoint("BOTTOMRIGHT", -30, 8)
    -- Where the thread meets the first card: its left edge, level with its title.
    tp.hook = CreateFrame("Frame", nil, page)
    tp.hook:SetSize(1, 1)
    tp.hook:SetPoint("TOPLEFT", tp.stack, "TOPLEFT", 0, -22)
end

ns.Tier05Page = tp
ns.Window.AddPage({ section = "encyclopedia", key = "tier05", title = "Tier 0.5 sets", order = 30.5, group = "Quests & items",
    build = build, show = fill })
