----------------------------------------------------------------------
-- Angry Owl Nest - Encyclopedia > Disenchanting (Kawa 2026-12-15)
-- Drill-down (docs/UI.md 4): column 1 = what you hold (green armor, green
-- weapons, blue, purple, Good to know), column 2 = item level brackets (the
-- icon is the bracket's main material), the gold thread, then one gold card:
-- results with chance bars, the average per 10 items, and every bracket of
-- that quality at a glance (the picked one in gold). Data/Disenchant.lua.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local DE = ns.Disenchant
local D = ns.DisenchantData

local ICON = "Interface\\Icons\\"
local MODES = {
    { key = "armor", name = "Green armor", icon = ICON .. "INV_Chest_Chain_05",
      tip = "Cloth, leather, mail, plate, shields, rings, necks, cloaks: all the same." },
    { key = "weapon", name = "Green weapons", icon = ICON .. "INV_Sword_04",
      tip = "Every weapon, wands and ranged weapons included." },
    { key = "blue", name = "Blue items", icon = ICON .. "INV_Enchant_ShardGlowingLarge",
      tip = "Rare quality: always one shard." },
    { key = "purple", name = "Purple items", icon = ICON .. "INV_Enchant_ShardNexusLarge",
      tip = "Epic quality: several shards, or Nexus Crystals." },
    { key = "rules", name = "Good to know", icon = ICON .. "INV_Misc_Book_09",
      tip = "What decides the result, how to disenchant on Forever, what can't be." },
}
local TITLE = { armor = "Green armor", weapon = "Green weapons", blue = "Blue items", purple = "Purple items" }

local de = { mode = "armor", lo = {} }       -- lo[mode] = picked bracket (its low item level)

local function matIcon(id)
    if C_Item and C_Item.GetItemIconByID then
        local ok, tex = pcall(C_Item.GetItemIconByID, id)
        if ok and tex then return tex end
    end
    local _, icon = DE.Mat(id)
    return icon or (ICON .. "INV_Misc_QuestionMark")
end

local function inline(id, size)
    local tex = matIcon(id)
    return "|T" .. tostring(tex) .. ":" .. (size or 18) .. ":" .. (size or 18) .. ":0:0:64:64:5:59:5:59|t"
end

local function link(id) return W.ItemLink(id, (DE.Mat(id))) end

local bar = W.TextBar        -- a chance bar inside the text

local function count(min, max) return min == max and ("x" .. min) or ("x" .. min .. "-" .. max) end

local function pctText(p)
    local s = (p == math.floor(p)) and tostring(p) or string.format("%.1f", p)
    return s .. "%"
end

local function rowOf(mode, lo)
    for _, row in ipairs(DE.Brackets(mode)) do if row.lo == lo then return row end end
end

local function rangeText(row) return row.lo == row.hi and tostring(row.lo) or (row.lo .. "-" .. row.hi) end

-- The main material of a bracket: its icon in column 2.
local function mainMat(mode, row)
    local r = DE.Results(mode, row)
    return r[1] and r[1][1]
end

local function bracketText(mode, row)
    local lines = {}
    local title = Theme.Hex("muted", string.format(L["Item level %s"], rangeText(row)))
    if row.req then title = title .. Theme.Hex("muted", "  " .. string.format(L["(usually gear for level %s)"], row.req)) end
    lines[#lines + 1] = title
    lines[#lines + 1] = ""
    lines[#lines + 1] = Theme.Hex("gold", L["WHAT YOU GET (ONE RESULT PER ITEM)"])
    local results = DE.Results(mode, row)
    for _, r in ipairs(results) do
        lines[#lines + 1] = bar(r[2]) .. "  " .. Theme.Hex("gold", pctText(r[2])) .. "    "
            .. inline(r[1], 18) .. " " .. link(r[1]) .. "  " .. Theme.Hex("goldPale", count(r[3], r[4]))
    end
    if mode == "weapon" and row.lo >= D.WEAPON_NOTE.lo and row.hi <= D.WEAPON_NOTE.hi then
        lines[#lines + 1] = Theme.Hex("muted", string.format(L["Players report that weapons of this level may give %s instead of the Astral essence."], link(D.WEAPON_NOTE.id)))
    end
    if row.note then lines[#lines + 1] = Theme.Hex("muted", L[row.note]) end

    lines[#lines + 1] = ""
    lines[#lines + 1] = Theme.Hex("gold", L["ON AVERAGE, 10 ITEMS GIVE"])
    local parts = {}
    if row.unsure then                    -- no Forever count: a range, never a made-up average
        for _, r in ipairs(results) do
            parts[#parts + 1] = Theme.Hex("goldPale", r[3] * 10 .. "-" .. r[4] * 10) .. " " .. inline(r[1], 16) .. " " .. link(r[1])
                .. " " .. Theme.Hex("muted", L["(not confirmed)"])
        end
    end
    for _, a in ipairs(row.unsure and {} or DE.Average(results)) do
        local n = a[2] * 10
        local s = n >= 10 and string.format("%d", math.floor(n + 0.5)) or string.format("%.1f", n)
        s = s:gsub("%.0$", "")
        parts[#parts + 1] = Theme.Hex("goldPale", s) .. " " .. inline(a[1], 16) .. " " .. link(a[1])
    end
    lines[#lines + 1] = table.concat(parts, "   ")

    lines[#lines + 1] = ""
    lines[#lines + 1] = Theme.Hex("gold", string.format(L["EVERY LEVEL, %s"], L[TITLE[mode]]:upper()))
    for _, other in ipairs(DE.Brackets(mode)) do
        local res = DE.Results(mode, other)
        local bits = {}
        for _, r in ipairs(res) do
            bits[#bits + 1] = inline(r[1], 14) .. " " .. link(r[1]) .. " " .. Theme.Hex("muted", count(r[3], r[4]) .. " " .. pctText(r[2]))
        end
        if other.unsure then bits[#bits + 1] = Theme.Hex("muted", L["(not confirmed)"]) end
        local head = other == row and Theme.Hex("goldBright", rangeText(other)) or Theme.Hex("muted", rangeText(other))
        lines[#lines + 1] = head .. "   " .. table.concat(bits, "   ")
    end
    return table.concat(lines, "\n")
end

local function rulesText()
    local g, m = function(s) return Theme.Hex("gold", L[s]) end, function(s) return Theme.Hex("muted", s) end
    return table.concat({
        g("WHAT DECIDES THE RESULT"),
        L["1. The quality: green, blue or purple. White and grey items can't be disenchanted."],
        L["2. The item level, not the level needed to wear it. Item level is usually about 5 above it."],
        L["3. Greens only: armor gives mostly dust, weapons mostly essence."],
        L["Armor type (cloth, leather, mail, plate) and slot change nothing. Your Enchanting skill changes nothing either."],
        "",
        g("HOW TO DISENCHANT ON FOREVER"),
        L["1. Learn Enchanting at a trainer. Any skill level can disenchant any item."],
        string.format(L["2. Open the Professions window (K): %s is there, not in the spellbook. Drag it to a bar."], W.SpellLink(D.SPELL, "Disenchant")),
        L["3. Click it, then click the item in your bags. One item at a time."],
        "",
        g("FOREVER ONLY"),
        string.format(L["%s: an Enchanting 140 camp item (needs a campfire) that makes disenchanting give more."], W.ItemLink(D.SALVAGER, "Arcane Salvager"))
            .. " " .. L["The recipe drops from Rath'mael in the Ruins of Lordaeron. Blizzard did not publish the exact bonus."],
        "",
        g("CAN'T BE DISENCHANTED"),
        L["Shirts, tabards, bags, fishing poles and the wands that enchanters make. If an item's tooltip says it can't be disenchanted, the tooltip wins."],
        "",
        g("HOW SURE IS THIS"),
        L["Drop chances live on Blizzard's servers: these are the published averages, the same as the original game,"]
            .. " " .. L["checked against three WoW Forever sites in December 2026. Real results vary around them."],
        m(L["Sources: warcraft.wiki.gg, wow-professions.com, forevermastery.com (reads the Forever game table), forevergoldcraft.com."]),
    }, "\n")
end

local function pickedButton(col, key)
    for _, b in ipairs(col.buttons or {}) do if b:IsShown() and b.key == key then return b end end
end

local function fill()
    local modes = {}
    for _, m in ipairs(MODES) do modes[#modes + 1] = { key = m.key, name = L[m.name], icon = m.icon, tip = L[m.tip] } end
    de.col1:Fill(modes, de.mode)
    local rules = de.mode == "rules"
    de.col2:SetShown(not rules)
    de.panel:ClearAllPoints()
    de.panel:SetPoint("TOPLEFT", rules and de.col1 or de.col2, "TOPRIGHT", W.COL_GAP, 0)
    de.panel:SetPoint("BOTTOMRIGHT", -8, 8)
    if rules then
        de.icon:SetTexture(ICON .. "INV_Misc_Book_09")
        de.title:SetText(L["Good to know"])
        de.body:SetText(rulesText())
        de.thread2:Link(nil, nil)
        de.thread:Link(pickedButton(de.col1, de.mode), de.hook)
        return
    end
    local list = DE.Brackets(de.mode)
    local items = {}
    for _, row in ipairs(list) do
        items[#items + 1] = { key = row.lo, name = string.format(L["Item lvl %s"], rangeText(row)), icon = matIcon(mainMat(de.mode, row)),
            tip = row.req and string.format(L["Usually gear for level %s."], row.req) or nil }
    end
    local lo = de.lo[de.mode] or list[1].lo
    de.lo[de.mode] = lo
    de.col2:Fill(items, lo)
    local row = rowOf(de.mode, lo)
    de.icon:SetTexture(matIcon(mainMat(de.mode, row)))
    de.title:SetText(L[TITLE[de.mode]] .. ", " .. string.format(L["item level %s"], rangeText(row)))
    de.body:SetText(bracketText(de.mode, row))
    de.thread:Link(pickedButton(de.col1, de.mode), pickedButton(de.col2, lo))
    de.thread2:Link(pickedButton(de.col2, lo), de.hook)
end

local function build(page)
    de.thread = W.GoldThread(page)
    de.thread2 = W.GoldThread(page)
    de.col1 = W.IconColumn(page, function(key) de.mode = key; fill() end)
    de.col1:SetPoint("TOPLEFT", 0, 0)
    de.col1:SetPoint("BOTTOMLEFT", 0, 0)
    de.col2 = W.IconColumn(page, function(key) de.lo[de.mode] = key; fill() end)
    de.col2.inner = true                  -- linked by this page's own thread
    de.col2:SetPoint("TOPLEFT", de.col1, "TOPRIGHT", W.COL_GAP, 0)
    de.col2:SetPoint("BOTTOMLEFT", de.col1, "BOTTOMRIGHT", W.COL_GAP, 0)

    local panel = W.Card(page)
    de.panel = panel
    -- Where the thread meets the card: its left edge, level with the title.
    de.hook = CreateFrame("Frame", nil, panel)
    de.hook:SetSize(1, 1)
    de.hook:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -32)
    de.icon = panel:CreateTexture(nil, "ARTWORK")
    de.icon:SetSize(36, 36)
    de.icon:SetPoint("TOPLEFT", 16, -14)
    de.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    de.title = W.Text(panel, "display", "gold")
    de.title:SetPoint("LEFT", de.icon, "RIGHT", 10, 0)
    local hint = W.Text(panel, "small", "inkMuted", "RIGHT")
    hint:SetPoint("TOPRIGHT", -16, -16)
    hint:SetText(L["Hover a material for its tooltip. Shift-click to link it."])
    de.body = W.ScrollText(panel, "body")
    de.body:SetPoint("TOPLEFT", de.icon, "BOTTOMLEFT", 0, -12)
    de.body:SetPoint("BOTTOMRIGHT", -30, 12)
    de.body:EnableLinks()
end

ns.Window.AddPage({ section = "encyclopedia", key = "disenchant", title = "Disenchanting", order = 21, group = "Craft",
    build = build, show = fill })
