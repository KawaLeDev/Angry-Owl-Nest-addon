----------------------------------------------------------------------
-- Angry Owl Nest - Crafting section
--   Guild recipes  every recipe the guild knows (or nobody does), by
--                  profession, with search; a recipe's reagents and crafters
--   Crafters       a profession's members ranked by skill
--   Orders         coming
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L

local PROF_W, DETAIL_W = 190, 300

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

local function itemName(item)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name = get and get(item)
    return name or ("item:" .. tostring(item))
end

-- Opens the chat box with "/w Name " ready; nothing is sent without the player.
local function whisper(key)
    local name = ns.Guild.WhisperName(key)
    if name and ChatFrame_OpenChat then ChatFrame_OpenChat("/w " .. name .. " ") end
end

----------------------------------------------------------------------
-- The profession list on the left (shared by both pages)
----------------------------------------------------------------------
local function professionList(parent, withAll, onPick)
    local box = W.Panel(parent, "surfaceSunken")
    box:SetPoint("TOPLEFT", 0, 0)
    box:SetPoint("BOTTOMLEFT", 0, 0)
    box:SetWidth(PROF_W)
    local list = W.List(box, 38, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("TOPLEFT", 12, -5)
        row.name:SetPoint("RIGHT", -8, 0)
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", 12, 5)
        row:SetScript("OnClick", function(self) onPick(self.item.line) end)
    end, function(row, item)
        row.name:SetText(item.name)
        row.sub:SetText(item.sub)
        local selected = box.selected == item.line
        row.bg:SetAlpha(selected and 1 or 0)
        row.name:SetTextColor(Theme.Color(selected and "gold" or (item.dim and "inkMuted" or "ink")))
    end)
    list:SetPoint("TOPLEFT", 6, -8)
    list:SetPoint("BOTTOMRIGHT", -2, 8)
    function box:Fill(selected)
        self.selected = selected
        local items = {}
        if withAll then
            items[1] = { line = false, name = L["All professions"], sub = "" }
        end
        for _, l in ipairs(ns.Crafting.Lines()) do
            items[#items + 1] = {
                line = l.line, name = l.name, dim = l.crafters == 0,
                sub = l.crafters == 0 and L["nobody yet"]
                    or string.format(l.crafters > 1 and L["%d crafters - %d/%d recipes"] or L["%d crafter - %d/%d recipes"],
                        l.crafters, l.known, l.total),
            }
        end
        list:SetItems(items)
    end
    return box
end

----------------------------------------------------------------------
-- Guild recipes
----------------------------------------------------------------------
local R = { line = false, text = "", online = false, nobody = false, selected = nil }
local r = {}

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

local function fillDetail()
    local d = r.detail
    local id = R.selected
    local rec = id and ns.RecipeData.recipes[id]
    d.empty:SetShown(not rec)
    d.content:SetShown(rec ~= nil)
    if not rec then return end
    local row = { id = id, item = rec[2] }
    d.icon:SetTexture(recipeIcon(row))
    d.hover.item = row
    d.name:SetText(ns.Crafting.RecipeName(id))
    d.name:SetTextColor(Theme.QualityColor(itemQuality(rec[2])))
    local skill = rec[4] and rec[4] > 0 and string.format(L["skill %d"], rec[4]) or ""
    d.prof:SetText(ns.Professions.LineName(rec[1]) .. (skill ~= "" and ("  -  " .. skill) or ""))
    local makes = rec[2] > 0 and string.format(L["Makes %s x%d"], itemName(rec[2]), rec[3] or 1) or L["An enchant"]
    local src = ns.Sources.Text(ns.Sources.RecipeItem(id), 2)
    d.makes:SetText(src and (makes .. "\n" .. Theme.Hex("muted", L["Recipe"] .. ": " .. src)) or makes)
    d.reagents:SetItems(ns.Crafting.Reagents(id))
    d.crafters:SetItems(ns.Crafting.CraftersOf(id))
    d.order.label:SetText(L["Order"])
end

local function fillRecipes()
    local list = ns.Crafting.Search({ line = R.line or nil, text = R.text, online = R.online, nobody = R.nobody })
    r.list:SetItems(list)
    r.count:SetText(string.format(L["%d recipes"], #list))
    r.profs:Fill(R.line)
    fillDetail()
end

local function buildRecipes(page)
    r.profs = professionList(page, true, function(line)
        R.line, R.selected = line, nil
        r.list.offset = 0
        fillRecipes()
    end)

    local mid = CreateFrame("Frame", nil, page)
    mid:SetPoint("TOPLEFT", PROF_W + 12, -4)
    mid:SetPoint("BOTTOMRIGHT", -(DETAIL_W + 12), 8)

    local search = W.Input(mid, L["Search a recipe"])
    search:SetPoint("TOPLEFT", 0, 0)
    search:SetPoint("RIGHT", 0, 0)
    search:SetScript("OnTextChanged", function(self)
        R.text = self:GetText() or ""
        ns.Coalesce("crafting.search", 0.25, function() r.list.offset = 0; fillRecipes() end)
    end)

    local function filterButton(text, field, other)
        local b = W.Button(mid, text, "ghost")
        b:SetWidth(b.label:GetStringWidth() + 24)
        b:SetScript("OnClick", function(self)
            R[field] = not R[field]
            if R[field] and other then R[other] = false end
            fillRecipes()
            self:GetParent().sync()
        end)
        return b
    end
    local onlineB = filterButton(L["Someone online"], "online", "nobody")
    onlineB:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8)
    local nobodyB = filterButton(L["Nobody has it"], "nobody", "online")
    nobodyB:SetPoint("LEFT", onlineB, "RIGHT", 6, 0)
    function mid.sync()
        onlineB:SetBorderColor(R.online and "gold" or "line")
        nobodyB:SetBorderColor(R.nobody and "gold" or "line")
    end
    r.count = W.Text(mid, "label", "inkMuted", "RIGHT")
    r.count:SetPoint("RIGHT", 0, 0)
    r.count:SetPoint("TOP", onlineB, "TOP", 0, -6)

    r.list = W.List(mid, 30, function(row)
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
            R.selected = self.item.id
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
    r.list:SetPoint("TOPLEFT", onlineB, "BOTTOMLEFT", 0, -8)
    r.list:SetPoint("BOTTOMRIGHT")

    -- Detail
    local d = W.Panel(page, "surfaceRaised")
    d:SetPoint("TOPRIGHT", -8, -4)
    d:SetPoint("BOTTOMRIGHT", -8, 8)
    d:SetWidth(DETAIL_W)
    r.detail = d
    d.empty = W.Text(d, "body", "inkMuted", "CENTER")
    d.empty:SetPoint("CENTER")
    d.empty:SetText(L["Pick a recipe"])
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
    d.name:SetPoint("RIGHT")
    d.prof = W.Text(c, "small", "inkMuted")
    d.prof:SetPoint("BOTTOMLEFT", d.icon, "BOTTOMRIGHT", 10, 2)
    d.makes = W.Text(c, "small", "goldPale")
    d.makes:SetPoint("TOPLEFT", d.icon, "BOTTOMLEFT", 0, -10)
    d.makes:SetPoint("RIGHT", -96, 0)
    -- One click: order it from the guild's crafters (Crafting > Orders).
    d.order = W.Button(c, L["Order"], "primary", function(self)
        if not R.selected then return end
        local key, err = ns.Orders.Place(R.selected, 1)
        if key then
            ns.Print(string.format(L["Ordered: %s. Change the quantity in Crafting > Orders."], ns.Crafting.RecipeName(R.selected)))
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
        row.name:SetPoint("RIGHT", -60, 0)
        row.n = W.Text(row, "small", "ink", "RIGHT")
        row.n:SetPoint("RIGHT", -2, 0)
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
    end)
    d.reagents:SetPoint("TOPLEFT", h1, "BOTTOMLEFT", 0, -4)
    d.reagents:SetPoint("RIGHT")
    d.reagents:SetHeight(24 * 5)

    local h2 = W.Text(c, "label", "inkMuted")
    h2:SetPoint("TOPLEFT", d.reagents, "BOTTOMLEFT", 0, -10)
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
    mid.sync()
end

----------------------------------------------------------------------
-- Crafters
----------------------------------------------------------------------
local C = { line = nil }
local c = {}

local function fillCrafters()
    if not C.line then
        local lines = ns.Crafting.Lines()
        for _, l in ipairs(lines) do if l.crafters > 0 then C.line = l.line break end end
        C.line = C.line or (lines[1] and lines[1].line)
    end
    c.profs:Fill(C.line)
    if not C.line then return end
    c.title:SetText(ns.Professions.LineName(C.line))
    local list = ns.Crafting.Crafters(C.line)
    c.sub:SetText(#list == 0 and L["Nobody in the guild has this profession yet."]
        or string.format(#list > 1 and L["%d crafters"] or L["%d crafter"], #list))
    c.list:SetItems(list)
end

local function buildCrafters(page)
    c.profs = professionList(page, false, function(line)
        C.line = line
        c.list.offset = 0
        fillCrafters()
    end)
    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPLEFT", PROF_W + 16, -4)
    right:SetPoint("BOTTOMRIGHT", -16, 8)
    c.title = W.Text(right, "title", "gold")
    c.title:SetPoint("TOPLEFT")
    c.sub = W.Text(right, "small", "inkMuted")
    c.sub:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -4)
    c.list = W.List(right, 40, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.pos = W.Text(row, "heading", "goldDeep", "RIGHT")
        row.pos:SetPoint("LEFT", 0, 0)
        row.pos:SetWidth(28)
        row.icon = W.ClassIcon(row, 24)
        row.icon:SetPoint("LEFT", 38, 0)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 1)
        row.name:SetWidth(200)
        row.tier = W.Text(row, "small", "inkMuted")
        row.tier:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, -1)
        row.bar = W.Bar(row)
        row.bar:SetPoint("LEFT", 290, 4)
        row.bar:SetWidth(160)
        row.rank = W.Text(row, "small", "ink")
        row.rank:SetPoint("TOPLEFT", row.bar, "BOTTOMLEFT", 0, -3)
        row.count = W.Text(row, "small", "inkMuted", "RIGHT")
        row.count:SetPoint("RIGHT", -30, 0)
        row.dot = row:CreateTexture(nil, "ARTWORK")
        row.dot:SetTexture(Theme.WHITE)
        row.dot:SetSize(6, 6)
        row.dot:SetPoint("RIGHT", -12, 0)
        row:SetScript("OnEnter", function(self) self.bg:SetAlpha(0.6) end)
        row:SetScript("OnLeave", function(self) self.bg:SetAlpha(0) end)
        row:SetScript("OnClick", function(self) ns.Window.Show("guild", "roster", { char = self.item.key }) end)
    end, function(row, cr, i)
        row.pos:SetText(i)
        row.icon:SetClass(cr.class)
        row.name:SetText(Theme.ClassText(cr.class, cr.name))
        row.tier:SetText(L[cr.tier])
        row.bar:SetValue(cr.max > 0 and cr.rank / cr.max or 0)
        row.rank:SetText(string.format("%d / %d", cr.rank, cr.max))
        row.count:SetText(string.format(L["%d recipes"], cr.count))
        row.dot:SetVertexColor(Theme.Color(cr.online and "success" or "line"))
    end)
    c.list:SetPoint("TOPLEFT", c.sub, "BOTTOMLEFT", 0, -12)
    c.list:SetPoint("BOTTOMRIGHT")
end

ns.Window.AddPage({ section = "crafting", key = "recipes", title = "Guild recipes", order = 10,
    build = buildRecipes, show = function() fillRecipes() end })
ns.Window.AddPage({ section = "crafting", key = "crafters", title = "Crafters", order = 20,
    build = buildCrafters, show = function() fillCrafters() end })
