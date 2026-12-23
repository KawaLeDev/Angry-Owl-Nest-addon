----------------------------------------------------------------------
-- Angry Owl Nest - Crafting > Guild recipes
--   every recipe the guild knows (or nobody does), with search and filters.
--   Left: one icon button per profession (and All professions).
--   Right: a picked recipe (reagents, crafters, Order), or with no recipe
--   picked, the profession's crafters ranked by skill: a click shows only
--   that crafter's recipes. This replaced the Crafters page (D62).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L

local PROF_W, DETAIL_W = W.ICON_COLUMN_W, 300
----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function itemIcon(item)
    if item and item > 0 and C_Item and C_Item.GetItemIconByID then
        local ok, icon = pcall(C_Item.GetItemIconByID, item)
        if ok and icon then return icon end
    end
    return 134400   -- question mark
end

local function recipeIcon(r)
    if r.item and r.item > 0 then return itemIcon(r.item) end
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, icon = pcall(C_Spell.GetSpellTexture, r.id)
        if ok and icon then return icon end
    end
    return 134400
end

local function itemQuality(item)
    if not (item and item > 0) then return nil end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get then return nil end
    local _, _, q = get(item)
    return q
end

-- Not cached yet: ask the game for it and show "..." until it arrives
-- (GET_ITEM_INFO_RECEIVED below redraws the page).
local function itemName(item)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name = get and get(item)
    if name then return name end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, item) end
    return "..."
end

-- Opens the chat box with "/w Name " ready; nothing is sent without the player.
local function whisper(key)
    local name = ns.Guild.WhisperName(key)
    if name and ChatFrame_OpenChat then ChatFrame_OpenChat("/w " .. name .. " ") end
end

----------------------------------------------------------------------
-- The profession buttons on the left: game icon, name, crafter count
----------------------------------------------------------------------
-- Profession icons (Interface\\Icons), by skill line id.
local LINE_ICONS = {
    [129] = "Spell_Holy_SealOfSacrifice",   -- First Aid
    [164] = "Trade_BlackSmithing",
    [165] = "INV_Misc_ArmorKit_17",         -- Leatherworking
    [171] = "Trade_Alchemy",
    [185] = "INV_Misc_Food_15",             -- Cooking
    [186] = "Trade_Mining",
    [197] = "Trade_Tailoring",
    [202] = "Trade_Engineering",
    [333] = "Trade_Engraving",              -- Enchanting
}
local ALL_ICON = "INV_Misc_Book_11"

-- The profession column: All professions, then each crafting line (W.IconColumn).
local function professionList(parent, onPick)
    local col = W.IconColumn(parent, onPick, PROF_W)
    col:SetPoint("TOPLEFT", 0, 0)
    col:SetPoint("BOTTOMLEFT", 0, 0)
    local fill = col.Fill
    function col:Fill(selected)
        local items = { { key = false, name = L["All professions"], icon = "Interface\\Icons\\" .. ALL_ICON } }
        for _, l in ipairs(ns.Crafting.Lines()) do
            items[#items + 1] = {
                key = l.line, name = l.name, dim = l.crafters == 0, count = l.crafters,
                icon = "Interface\\Icons\\" .. (LINE_ICONS[l.line] or "INV_Misc_QuestionMark"),
                tip = l.crafters == 0 and L["nobody yet"]
                    or string.format(l.crafters > 1 and L["%d crafters - %d/%d recipes"] or L["%d crafter - %d/%d recipes"],
                        l.crafters, l.known, l.total),
            }
        end
        fill(self, items, selected)
    end
    return col
end

----------------------------------------------------------------------
-- Guild recipes
----------------------------------------------------------------------
-- skill: index in SKILLS (1 = any). crafter: a character key or nil.
local R = { line = false, text = "", online = false, nobody = false, mine = false, skill = 1,
    crafter = nil, selected = nil }
local r = {}

local SKILLS = {
    { label = "Skill: any" },
    { label = "Skill 0-74", min = 0, max = 74 },
    { label = "Skill 75-149", min = 75, max = 149 },
    { label = "Skill 150-224", min = 150, max = 224 },
    { label = "Skill 225+", min = 225 },
}

-- The game's own tooltip for a recipe { id = spell, item = crafted item or 0 }:
-- the item, or for an enchant the recipe spell, whose text says what it does.
local function recipeTip(owner, it)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local ok
    if (it.item or 0) > 0 then ok = pcall(GameTooltip.SetItemByID, GameTooltip, it.item)
    elseif GameTooltip.SetSpellByID then ok = pcall(GameTooltip.SetSpellByID, GameTooltip, it.id)
    else ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "spell:" .. it.id) end
    if ok then GameTooltip:Show() else GameTooltip:Hide() end
end

-- No recipe picked: the profession's crafters, ranked by skill.
local function fillCrew()
    local d = r.detail
    if not R.line then
        d.crewTitle:SetText(L["Crafters"])
        d.crewSub:SetText(L["Pick a profession to see its crafters, ranked by skill. Or pick a recipe."])
        d.crew:SetItems({})
        return
    end
    local list = ns.Crafting.Crafters(R.line)
    d.crewTitle:SetText(string.format(L["%s crafters"], ns.Professions.LineName(R.line)))
    d.crewSub:SetText(#list == 0 and L["Nobody in the guild has this profession yet."]
        or L["Click a crafter to see only their recipes."])
    d.crew:SetItems(list)
end

local costText   -- below
local function fillDetail()
    local d = r.detail
    local id = R.selected
    local rec = id and ns.RecipeData.recipes[id]
    d.crewBox:SetShown(not rec)
    d.content:SetShown(rec ~= nil)
    if not rec then fillCrew() return end
    local row = { id = id, item = rec[2] }
    d.icon:SetTexture(recipeIcon(row))
    d.hover.item = row
    d.name:SetText(ns.Crafting.RecipeName(id))
    d.name:SetTextColor(Theme.QualityColor(itemQuality(rec[2])))
    local skill = rec[4] and rec[4] > 0 and string.format(L["skill %d"], rec[4]) or ""
    d.prof:SetText(ns.Professions.LineName(rec[1]) .. (skill ~= "" and ("  -  " .. skill) or ""))
    local makes = rec[2] > 0 and string.format(L["Makes %s x%d"], itemName(rec[2]), rec[3] or 1) or L["An enchant"]
    local recipeItem = ns.Sources.RecipeItem(id)
    local src = ns.Sources.Text(recipeItem, 2)
    -- Where the recipe drops in a dungeon or raid (loot tables, D78).
    local drop = recipeItem and ns.Loot.Text(recipeItem, 2)
    if drop and src and src:find((ns.Loot.Where(recipeItem)[1].inst.n), 1, true) then drop = nil end
    local lines = { makes }
    if src then lines[#lines + 1] = Theme.Hex("muted", L["Recipe"] .. ": " .. src) end
    if drop then lines[#lines + 1] = Theme.Hex("muted", L["Drops"] .. ": " .. drop) end
    d.makes:SetText(table.concat(lines, "\n"))
    d.reagents:SetItems(ns.Crafting.Reagents(id))
    d.cost:SetText(costText(id))
    d.crafters:SetItems(ns.Crafting.CraftersOf(id))
    d.order.label:SetText(L["Order"])
end

-- "Buy all the reagents at the auction house now": a total from known prices,
-- and the reagents with no price, named rather than guessed.
costText = function(id)
    local c = ns.Crafting.MatsCost(id)
    local money = ns.Economy.Money
    local n = #ns.Crafting.Reagents(id)
    if n == 0 then return "" end
    local parts = {}
    if #c.unknown < n then
        parts[1] = Theme.Hex("gold", L["AH cost of all reagents: "]) .. money(c.all)
            .. (c.missing < c.all and Theme.Hex("muted", "   " .. string.format(L["(what your bags lack: %s)"], money(c.missing))) or "")
    end
    if #c.unknown > 0 then
        local names = {}
        for _, item in ipairs(c.unknown) do names[#names + 1] = itemName(item) end
        parts[#parts + 1] = Theme.Hex("muted", (#c.unknown < n and L["Not counted, no price known: "] or L["No AH price known for these reagents yet: "])
            .. table.concat(names, ", "))
    end
    parts[#parts + 1] = Theme.Hex("muted", L["Prices: Auctionator or TSM scans."])
    return table.concat(parts, "\n")
end

local function fillRecipes()
    local sk = SKILLS[R.skill] or SKILLS[1]
    local list = ns.Crafting.Search({ line = R.line or nil, text = R.text, online = R.online, nobody = R.nobody,
        mine = R.mine, crafter = R.crafter, minSkill = sk.min, maxSkill = sk.max })
    r.list:SetItems(list)
    r.count:SetText(string.format(L["%d recipes"], #list))
    r.profs:Fill(R.line)
    r.sync()
    fillDetail()
end

local function buildRecipes(page)
    r.profs = professionList(page, function(line)
        R.line, R.selected, R.crafter = line, nil, nil
        r.list.offset = 0
        fillRecipes()
    end)

    local mid = CreateFrame("Frame", nil, page)
    mid:SetPoint("TOPLEFT", PROF_W + W.COL_GAP, -4)            -- one gap between columns (docs/UI.md 4)
    mid:SetPoint("BOTTOMRIGHT", -(DETAIL_W + 8 + W.COL_GAP), 8)

    -- Search and filters in a small card above the list (Kawa 2026-12-14).
    local fc = W.Card(mid)
    fc:SetPoint("TOPLEFT", 0, 0)
    fc:SetPoint("TOPRIGHT", 0, 0)
    fc:SetHeight(10 + 24 + 8 + 24 + 6 + 24 + 10)
    local search = W.Input(fc, L["Search a recipe"])
    search:SetPoint("TOPLEFT", 10, -10)
    search:SetPoint("RIGHT", -10, 0)
    search:SetScript("OnTextChanged", function(self)
        R.text = self:GetText() or ""
        ns.Coalesce("crafting.search", 0.25, function() r.list.offset = 0; fillRecipes() end)
    end)

    local function filterButton(text, onClick)
        local b = W.Button(fc, text, "ghost", function()
            onClick()
            r.list.offset = 0
            fillRecipes()
        end)
        b:SetWidth(b.label:GetStringWidth() + 24)
        return b
    end
    local onlineB = filterButton(L["Someone online"], function()
        R.online = not R.online
        if R.online then R.nobody = false end
    end)
    local nobodyB = filterButton(L["Nobody has it"], function()
        R.nobody = not R.nobody
        if R.nobody then R.online, R.mine, R.crafter = false, false, nil end
    end)
    local mineB = filterButton(L["I know it"], function()
        R.mine = not R.mine
        if R.mine then R.nobody = false end
    end)
    mineB.tooltip = L["Recipes one of my characters knows"]
    -- One button cycles through the skill ranges.
    local skillB = filterButton(L["Skill: any"], function() R.skill = R.skill % #SKILLS + 1 end)
    skillB:SetWidth(120)
    skillB.tooltip = L["The skill a recipe is learnt at. Click to change the range."]
    -- The crafter picked on the right, with a click to drop it.
    local crafterB = filterButton("", function() R.crafter = nil end)
    crafterB.tooltip = L["Click to show every crafter's recipes again"]
    -- The filters go on 2 lines or more in a narrow window: never over the recipe's Order button.
    local function wrap()
        local lines = W.Wrap({ onlineB, nobodyB, mineB, skillB }, (fc:GetWidth() or 0) - 20, 6,
            function(b) b:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8) end)
        crafterB:ClearAllPoints()
        crafterB:SetPoint("TOPLEFT", onlineB, "BOTTOMLEFT", 0, -6 - (lines - 1) * 30)
        fc:SetHeight(10 + 24 + 8 + lines * 30 + 24 + 10)
    end
    fc:HookScript("OnSizeChanged", wrap)
    wrap()
    r.count = W.Text(fc, "label", "inkMuted", "RIGHT")
    r.count:SetPoint("RIGHT", -10, 0)
    r.count:SetPoint("TOP", crafterB, "TOP", 0, -6)
    function r.sync()
        onlineB:SetBorderColor(R.online and "gold" or "line")
        nobodyB:SetBorderColor(R.nobody and "gold" or "line")
        mineB:SetBorderColor(R.mine and "gold" or "line")
        skillB.label:SetText(L[SKILLS[R.skill].label])
        skillB:SetBorderColor(R.skill > 1 and "gold" or "line")
        if R.crafter then
            local info = ns.Players.CharInfo(R.crafter)
            crafterB.label:SetText(string.format(L["Crafter: %s  x"], info.name or R.crafter))
            crafterB:SetWidth(crafterB.label:GetStringWidth() + 24)
            crafterB:SetBorderColor("gold")
            crafterB:Show()
        else
            crafterB:Hide()
        end
    end

    local r_listCard = W.Card(mid)          -- the list sits in a card (docs/UI.md 5)
    r.list = W.List(r_listCard, 30, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetPoint("LEFT", 4, 0)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.name:SetPoint("RIGHT", -120, 0)
        row.who = W.Text(row, "small", "inkMuted", "RIGHT")
        row.who:SetPoint("RIGHT", -6, 0)
        row.who:SetWidth(112)
        -- Hover: the game's own tooltip, AtlasLoot style (Kawa 2026-12-12): the crafted item, or for an
        -- enchant (no item) the recipe spell, whose text says what it does.
        row:SetScript("OnEnter", function(self)
            if not self.item then return end
            if self.item.id ~= R.selected then self.bg:SetAlpha(0.5) end
            recipeTip(self, self.item)
        end)
        row:SetScript("OnLeave", function(self)
            GameTooltip:Hide()
            if self.item and self.item.id ~= R.selected then self.bg:SetAlpha(0) end
        end)
        row:SetScript("OnClick", function(self)
            R.selected = (R.selected ~= self.item.id) and self.item.id or nil
            r.list:Refresh()
            fillDetail()
        end)
    end, function(row, it)
        row.icon:SetTexture(recipeIcon(it))
        row.name:SetText(it.name)
        row.name:SetTextColor(Theme.QualityColor(itemQuality(it.item)))
        if it.crafters == 0 then
            row.who:SetText(Theme.Hex("muted", L["nobody"]))
        elseif it.online > 0 then
            row.who:SetText(string.format(L["%d - %s online"], it.crafters, Theme.Hex("success", it.online)))
        else
            row.who:SetText(string.format(it.crafters > 1 and L["%d crafters"] or L["%d crafter"], it.crafters))
        end
        row.bg:SetAlpha(it.id == R.selected and 1 or 0)
    end)
    r_listCard:SetPoint("TOPLEFT", fc, "BOTTOMLEFT", 0, -10)
    r_listCard:SetPoint("BOTTOMRIGHT")
    r.list:SetPoint("TOPLEFT", 8, -8)
    r.list:SetPoint("BOTTOMRIGHT", -8, 8)

    -- Detail
    local d = W.Panel(page, "surfaceRaised")
    d:SetPoint("TOPRIGHT", -8, -4)
    d:SetPoint("BOTTOMRIGHT", -8, 8)
    -- Narrower in a small window, so the recipe names keep some room.
    local function fit()
        local w = math.max(236, math.min(DETAIL_W, math.floor(((page:GetWidth() or 0) - PROF_W - 2 * W.COL_GAP - 8) / 2)))
        d:SetWidth(w)
        mid:SetPoint("BOTTOMRIGHT", -(w + 8 + W.COL_GAP), 8)
    end
    page:HookScript("OnSizeChanged", fit)
    fit()
    r.detail = d
    -- No recipe picked: the profession's crafters, ranked by skill (was the
    -- Crafters page). A click shows only that crafter's recipes.
    local crewBox = CreateFrame("Frame", nil, d)
    crewBox:SetPoint("TOPLEFT", 12, -12)
    crewBox:SetPoint("BOTTOMRIGHT", -12, 12)
    d.crewBox = crewBox
    d.crewTitle = W.Text(crewBox, "heading", "gold")
    d.crewTitle:SetPoint("TOPLEFT")
    d.crewTitle:SetPoint("RIGHT")
    d.crewSub = W.Text(crewBox, "small", "inkMuted")
    d.crewSub:SetPoint("TOPLEFT", d.crewTitle, "BOTTOMLEFT", 0, -4)
    d.crewSub:SetPoint("RIGHT")
    d.crewSub:SetWordWrap(true)
    d.crew = W.List(crewBox, 38, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.icon = W.ClassIcon(row, 22)
        row.icon:SetPoint("LEFT", 4, 0)
        row.name = W.Text(row, "body")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 2)
        row.name:SetPoint("RIGHT", -70, 0)
        row.tier = W.Text(row, "small", "inkMuted")
        row.tier:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, -2)
        row.rank = W.Text(row, "small", "ink", "RIGHT")
        row.rank:SetPoint("TOPRIGHT", -16, -5)
        row.count = W.Text(row, "small", "inkMuted", "RIGHT")
        row.count:SetPoint("BOTTOMRIGHT", -16, 5)
        row.dot = row:CreateTexture(nil, "ARTWORK")
        row.dot:SetTexture(Theme.WHITE)
        row.dot:SetSize(6, 6)
        row.dot:SetPoint("RIGHT", -4, 0)
        row:SetScript("OnEnter", function(self) if self.item and self.item.key ~= R.crafter then self.bg:SetAlpha(0.5) end end)
        row:SetScript("OnLeave", function(self) if self.item and self.item.key ~= R.crafter then self.bg:SetAlpha(0) end end)
        row:SetScript("OnClick", function(self)
            R.crafter = (R.crafter ~= self.item.key) and self.item.key or nil
            if R.crafter then R.nobody = false end
            r.list.offset = 0
            fillRecipes()
        end)
    end, function(row, cr)
        row.icon:SetClass(cr.class)
        row.name:SetText(Theme.ClassText(cr.class, cr.name))
        row.tier:SetText(L[cr.tier])
        row.rank:SetText(string.format("%d / %d", cr.rank, cr.max))
        row.count:SetText(string.format(L["%d recipes"], cr.count or 0))
        row.dot:SetVertexColor(Theme.Color(cr.online and "success" or "line"))
        row.bg:SetAlpha(cr.key == R.crafter and 1 or 0)
    end)
    d.crew:SetPoint("TOPLEFT", d.crewSub, "BOTTOMLEFT", 0, -10)
    d.crew:SetPoint("BOTTOMRIGHT")
    local c = CreateFrame("Frame", nil, d)
    c:SetPoint("TOPLEFT", 12, -12)
    c:SetPoint("BOTTOMRIGHT", -12, 12)
    d.content = c
    d.icon = c:CreateTexture(nil, "ARTWORK")
    d.icon:SetSize(36, 36)
    d.icon:SetPoint("TOPLEFT")
    -- Hovering the big icon shows the same tooltip as the list.
    d.hover = CreateFrame("Frame", nil, c)
    d.hover:SetAllPoints(d.icon)
    d.hover:EnableMouse(true)
    d.hover:SetScript("OnEnter", function(self) if self.item then recipeTip(self, self.item) end end)
    d.hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    d.name = W.Text(c, "heading")
    d.name:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", 10, -2)
    d.name:SetPoint("RIGHT", -28, 0)
    -- Back to the crafters (clicking the picked recipe again does the same).
    d.close = W.Button(c, "x", "ghost", function()
        R.selected = nil
        r.list:Refresh()
        fillDetail()
    end)
    d.close:SetSize(22, 22)
    d.close:SetPoint("TOPRIGHT")
    d.close.tooltip = L["Back to the crafters"]
    d.prof = W.Text(c, "small", "inkMuted")
    d.prof:SetPoint("BOTTOMLEFT", d.icon, "BOTTOMRIGHT", 10, 2)
    d.makes = W.Text(c, "small", "goldPale")
    d.makes:SetPoint("TOPLEFT", d.icon, "BOTTOMLEFT", 0, -10)
    d.makes:SetPoint("RIGHT", -96, 0)
    -- One click: order it from the guild's crafters (Guild > Orders).
    d.order = W.Button(c, L["Order"], "primary", function(self)
        if not R.selected then return end
        local key, err = ns.Orders.Place(R.selected, 1)
        if key then
            ns.Print(string.format(L["Ordered: %s. Change the quantity in Guild > Orders."], ns.Crafting.RecipeName(R.selected)))
            self.label:SetText(L["Ordered"])
        else
            ns.Print(L[err])
        end
    end)
    d.order:SetSize(90, 22)
    d.order:SetPoint("TOP", d.makes, "TOP", 0, 5)
    d.order:SetPoint("RIGHT")

    local h1 = W.Text(c, "label", "inkMuted")
    h1:SetPoint("TOPLEFT", d.makes, "BOTTOMLEFT", 0, -14)
    h1:SetText(L["REAGENTS (IN YOUR BAGS)"])
    d.reagents = W.List(c, 24, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(18, 18)
        row.icon:SetPoint("LEFT")
        row.name = W.Text(row, "small")
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.name:SetPoint("RIGHT", -150, 0)
        row.n = W.Text(row, "small", "ink", "RIGHT")
        row.n:SetPoint("RIGHT", -2, 0)
        row.price = W.Text(row, "small", "goldPale", "RIGHT")
        row.price:SetPoint("RIGHT", -60, 0)
        row:SetScript("OnEnter", function(self)
            if not self.item then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetItemByID(self.item.item)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end, function(row, g)
        row.icon:SetTexture(itemIcon(g.item))
        row.name:SetText(itemName(g.item))
        row.n:SetText(Theme.Hex(g.have >= g.need and "success" or "muted", string.format("%d / %d", g.have, g.need)))
        local p = ns.Economy.Price(g.item)
        row.price:SetText(p and ns.Economy.Money(p * g.need) or Theme.Hex("muted", "?"))
    end)
    d.reagents:SetPoint("TOPLEFT", h1, "BOTTOMLEFT", 0, -4)
    d.reagents:SetPoint("RIGHT")
    d.reagents:SetHeight(24 * 5)

    d.cost = W.Text(c, "small", "ink")
    d.cost:SetPoint("TOPLEFT", d.reagents, "BOTTOMLEFT", 0, -6)
    d.cost:SetPoint("RIGHT")
    d.cost:SetWordWrap(true)
    d.cost:SetJustifyH("LEFT")
    local h2 = W.Text(c, "label", "inkMuted")
    h2:SetPoint("TOPLEFT", d.cost, "BOTTOMLEFT", 0, -10)
    h2:SetText(L["CRAFTERS"])
    d.crafters = W.List(c, 26, function(row)
        row.dot = row:CreateTexture(nil, "ARTWORK")
        row.dot:SetTexture(Theme.WHITE)
        row.dot:SetSize(6, 6)
        row.dot:SetPoint("LEFT", 2, 0)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", row.dot, "RIGHT", 8, 0)
        row.name:SetPoint("RIGHT", -90, 0)
        row.ask = W.Button(row, L["Whisper"], "ghost", function() if row.item then whisper(row.item.key) end end)
        row.ask:SetSize(80, 20)
        row.ask:SetPoint("RIGHT", -2, 0)
    end, function(row, cr)
        row.dot:SetVertexColor(Theme.Color(cr.online and "success" or "line"))
        row.name:SetText(Theme.ClassText(cr.class, cr.name) .. "  " .. Theme.Hex("muted", cr.rank))
        row.ask:SetShown(cr.online)
    end)
    d.crafters:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -4)
    d.crafters:SetPoint("BOTTOMRIGHT")
end

ns.Window.AddPage({ section = "guild", key = "recipes", title = "Recipes", order = 31, group = "Craft",
    build = buildRecipes, show = function() fillRecipes() end })

-- Reagent and item names the game had not loaded yet: redraw when they arrive.
ns.Bus.On("GET_ITEM_INFO_RECEIVED", function()
    if r.detail and r.detail:IsVisible() then
        ns.Coalesce("crafting.items", 0.5, function() fillDetail(); r.list:Refresh() end)
    end
end)
