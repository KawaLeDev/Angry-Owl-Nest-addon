----------------------------------------------------------------------
-- Angry Owl Nest - Crafting > Farm and Points > Donations
--   Farm       what the guild needs: item (real tooltip, link for the chat,
--              Wowhead), how many, where it drops, progress, who gave.
--              Officers post goals (an item, or a crafted item with its
--              reagents).
--   Donations  who gave what, from the officers' ledger. Officers record a
--              gift by hand; trades to an officer are recorded by themselves.
--              Export (JSON) for a future reward system.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local F = ns.Farm

local DETAIL_W = 310

----------------------------------------------------------------------
-- Items
----------------------------------------------------------------------
local function itemInfo(id)
    if id == F.GOLD then return L["Gold"], "Interface\\Icons\\INV_Misc_Coin_01", 1 end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, link, quality, icon
    if get then
        local ok, n, l, q, _, _, _, _, _, _, tex = pcall(get, id)
        if ok then name, link, quality, icon = n, l, q, tex end
    end
    if not icon and C_Item and C_Item.GetItemIconByID then
        local ok, tex = pcall(C_Item.GetItemIconByID, id)
        if ok then icon = tex end
    end
    return name or string.format(L["Item #%d"], id), icon or "Interface\\Icons\\INV_Misc_QuestionMark", quality, link
end

local function coloredName(id)
    local name, _, quality = itemInfo(id)
    local r, g, b = Theme.QualityColor(quality)
    return string.format("|cff%02x%02x%02x%s|r", (r or 1) * 255, (g or 1) * 255, (b or 1) * 255, name)
end

local function amount(id, n)
    if id == F.GOLD then return ns.Economy.Money(n) end
    return string.format("%d x %s", n, coloredName(id))
end

-- The item's real tooltip, plus our lines.
local function itemTooltip(owner, id, extra)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if id ~= F.GOLD and GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(id)
    else
        GameTooltip:SetText(itemInfo(id))
    end
    for _, line in ipairs(extra or {}) do GameTooltip:AddLine(line, 1, 1, 1, true) end
    GameTooltip:Show()
end

-- Put the item link in the chat box.
local function linkToChat(id)
    local _, _, _, link = itemInfo(id)
    if not link then return end
    if ChatEdit_InsertLink and ChatEdit_InsertLink(link) then return end
    if ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
end

-- An item field: type an id, paste or shift-click a link, or drop an item.
local itemBoxes = {}
local function itemBox(parent, placeholder)
    local box = W.Input(parent, placeholder)
    box:SetScript("OnReceiveDrag", function(self)
        local kind, id = GetCursorInfo()
        if kind == "item" and id then
            self:SetText(tostring(id))
            ClearCursor()
        end
    end)
    box:HookScript("OnMouseDown", function(self)
        local kind, id = GetCursorInfo()
        if kind == "item" and id then self:SetText(tostring(id)); ClearCursor() end
    end)
    itemBoxes[#itemBoxes + 1] = box
    return box
end
local function parseItem(text)
    text = text or ""
    return tonumber(text:match("item:(%d+)")) or tonumber(text:match("^%s*(%d+)%s*$"))
end
-- Shift-click on an item while one of our item fields has the focus.
if hooksecurefunc and ChatEdit_InsertLink then
    hooksecurefunc("ChatEdit_InsertLink", function(link)
        for _, box in ipairs(itemBoxes) do
            if box:HasFocus() and type(link) == "string" and link:find("item:", 1, true) then
                box:SetText(link)
            end
        end
    end)
end

-- A copy box (Wowhead address): selected, ready for Ctrl+C.
local copy
local function showCopy(page, title, text)
    if not copy then
        copy = W.Panel(page, "surfaceRaised")
        copy:SetSize(460, 96)
        copy:SetPoint("CENTER")
        copy:SetFrameLevel((page:GetFrameLevel() or 1) + 30)
        copy.title = W.Text(copy, "heading", "gold")
        copy.title:SetPoint("TOPLEFT", 14, -12)
        copy.box = W.Input(copy, "")
        copy.box:SetPoint("TOPLEFT", 14, -36)
        copy.box:SetPoint("RIGHT", -14, 0)
        copy.box:SetScript("OnEscapePressed", function() copy:Hide() end)
        local hint = W.Text(copy, "small", "inkMuted")
        hint:SetPoint("BOTTOMLEFT", 14, 12)
        hint:SetText(L["Ctrl+C to copy, then paste it in your browser."])
        local close = W.Button(copy, L["Close"], "ghost", function() copy:Hide() end)
        close:SetSize(80, 22)
        close:SetPoint("BOTTOMRIGHT", -12, 8)
    end
    copy:SetParent(page)
    copy.title:SetText(title)
    copy.box:SetText(text)
    copy:Show()
    copy.box:SetFocus()
    copy.box:HighlightText()
end

local function itemRow(row)
    row.bg = W.Surface(row, "surfaceRaised", "md")
    row.bg:SetAlpha(0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(30, 30)
    row.icon:SetPoint("LEFT", 8, 0)
    row.name = W.Text(row, "heading")
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 0)
    row.name:SetPoint("RIGHT", -150, 0)
    row.sub = W.Text(row, "small", "inkMuted")
    row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 0)
    row.sub:SetPoint("RIGHT", -150, 0)
end

----------------------------------------------------------------------
-- Farm page
----------------------------------------------------------------------
local fs = { selected = nil, mode = "view" }
local fui = {}

local function fillGoal()
    local d = fui.detail
    local g = fs.selected and F.GetGoal(fs.selected)
    d.empty:SetShown(not g)
    d.content:SetShown(g ~= nil)
    if not g then return end
    local name, icon = itemInfo(g.item)
    d.icon:SetTexture(icon)
    d.name:SetText(coloredName(g.item))
    d.who:SetText(string.format(L["Posted by %s, %s"], (ns.Players.CharInfo(g.author) or {}).name or g.author, W.Ago(g.at))
        .. (g.forItem and ("\n" .. string.format(L["For: %s"], coloredName(g.forItem))) or ""))
    -- The officer's note first, then where the game data says it comes from.
    local src = ns.Sources.Text(g.item, 3) or ns.Loot.Text(g.item, 3)
    d.note:SetText((g.note and src) and (g.note .. "\n" .. Theme.Hex("muted", src)) or g.note or src or L["No note."])
    d.count:SetText(string.format("%d / %d", g.have, g.want))
    d.bar:SetValue(g.have / g.want)
    d.bar:SetColor(g.have >= g.want and "success" or "gold")
    d.donors:SetItems(g.donors)
    d.close:SetShown(g.mine)
    d.remove:SetShown(g.mine)
    d.close.label:SetText(g.closed and L["Reopen"] or L["Close goal"])
    d.item = g.item
    d.title = name
end

local function farmMode(mode)
    fs.mode = mode
    fui.detail:SetShown(mode == "view")
    fui.form:SetShown(mode == "add")
    if mode == "add" then
        fui.form.item:SetText("")
        fui.form.want:SetText("1")
        fui.form.note:SetText("")
        fui.form.err:SetText("")
        fui.form.withReagents = false
        fui.form.reagents:Sync()
    else
        fillGoal()
    end
end

local function fillFarm()
    local goals = F.Goals()
    fui.list:SetItems(goals)
    fui.none:SetShown(#goals == 0)
    fui.add:SetShown(F.IsOfficer())
    if fs.mode == "view" then fillGoal() end
end

local function buildFarm(page)
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -4)
    left:SetPoint("BOTTOMRIGHT", -(DETAIL_W + 20), 8)
    local intro = W.Text(left, "small", "inkMuted")
    intro:SetPoint("TOPLEFT", 0, -6)
    intro:SetText(L["Hover: the item's tooltip. Shift-click: link it in the chat."])
    fui.add = W.Button(left, L["Add a goal"], "primary", function() farmMode("add") end)
    fui.add:SetWidth(150)
    fui.add:SetPoint("TOPRIGHT")

    local fui_listCard = W.Card(left)          -- the list sits in a card (docs/UI.md 5)
    fui.list = W.List(fui_listCard, 46, function(row)
        itemRow(row)
        row.count = W.Text(row, "heading", "gold", "RIGHT")
        row.count:SetPoint("TOPRIGHT", -10, -6)
        row.bar = W.Bar(row)
        row.bar:SetWidth(120)
        row.bar:SetPoint("BOTTOMRIGHT", -10, 9)
        row:SetScript("OnEnter", function(self)
            if self.item.key ~= fs.selected then self.bg:SetAlpha(0.5) end
            local g = self.item
            -- The farm line (progress, where it drops) comes from the item tooltip hook.
            local lines = {}
            if not ns.Store.Settings().tooltips or g.closed then
                lines = { string.format("%d / %d", g.have, g.want), g.note and Theme.Hex("goldPale", g.note) or nil }
            end
            itemTooltip(self, g.item, lines)
        end)
        row:SetScript("OnLeave", function(self)
            if self.item.key ~= fs.selected then self.bg:SetAlpha(0) end
            GameTooltip:Hide()
        end)
        row:SetScript("OnClick", function(self)
            if IsShiftKeyDown and IsShiftKeyDown() then linkToChat(self.item.item); return end
            fs.selected = self.item.key
            fui.list:Refresh()
            farmMode("view")
        end)
    end, function(row, g)
        local _, icon = itemInfo(g.item)
        row.icon:SetTexture(icon)
        row.icon:SetDesaturated(g.closed)
        row.name:SetText(coloredName(g.item) .. (g.closed and Theme.Hex("muted", "  " .. L["(done)"]) or ""))
        row.sub:SetText(g.note or "")
        row.count:SetText(string.format("%d / %d", g.have, g.want))
        row.bar:SetValue(g.have / g.want)
        row.bar:SetColor(g.have >= g.want and "success" or "gold")
        row:SetAlpha(g.closed and 0.6 or 1)
        row.bg:SetAlpha(g.key == fs.selected and 1 or 0)
    end)
    fui_listCard:SetPoint("TOPLEFT", 0, -34)
    fui_listCard:SetPoint("BOTTOMRIGHT")
    fui.list:SetPoint("TOPLEFT", 8, -8)
    fui.list:SetPoint("BOTTOMRIGHT", -8, 8)
    fui.none = W.Text(left, "body", "inkMuted", "CENTER")
    fui.none:SetPoint("CENTER", fui.list, "CENTER")
    fui.none:SetText(L["No farm goal yet. Officers post them here."])

    local panel = W.Panel(page, "surfaceRaised")
    panel:SetPoint("TOPRIGHT", -8, -4)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    panel:SetWidth(DETAIL_W)

    -- Detail
    local d = CreateFrame("Frame", nil, panel)
    d:SetAllPoints()
    fui.detail = d
    d.empty = W.Text(d, "body", "inkMuted", "CENTER")
    d.empty:SetPoint("CENTER")
    W.FitWidth(d.empty, DETAIL_W - 40)
    d.empty:SetWordWrap(true)
    d.empty:SetText(L["Pick an item to see where it drops and who gave."])
    local c = CreateFrame("Frame", nil, d)
    c:SetPoint("TOPLEFT", 12, -12)
    c:SetPoint("BOTTOMRIGHT", -12, 12)
    d.content = c
    local iconBtn = CreateFrame("Button", nil, c)
    iconBtn:SetSize(40, 40)
    iconBtn:SetPoint("TOPLEFT")
    d.icon = iconBtn:CreateTexture(nil, "ARTWORK")
    d.icon:SetAllPoints()
    iconBtn:SetScript("OnEnter", function(self) if d.item then itemTooltip(self, d.item) end end)
    iconBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    iconBtn:SetScript("OnClick", function() if d.item then linkToChat(d.item) end end)
    d.name = W.Text(c, "title")
    d.name:SetPoint("TOPLEFT", iconBtn, "TOPRIGHT", 10, -2)
    d.name:SetPoint("RIGHT")
    d.who = W.Text(c, "small", "inkMuted")
    d.who:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -4)
    d.who:SetPoint("RIGHT")
    d.who:SetWordWrap(true)
    local hn = W.Text(c, "label", "inkMuted")
    hn:SetPoint("TOPLEFT", iconBtn, "BOTTOMLEFT", 0, -16)
    hn:SetText(L["WHERE TO GET IT"])
    d.note = W.Text(c, "body", "goldPale")
    d.note:SetPoint("TOPLEFT", hn, "BOTTOMLEFT", 0, -4)
    d.note:SetPoint("RIGHT")
    d.note:SetWordWrap(true)
    d.note:SetJustifyV("TOP")
    d.note:SetHeight(48)
    local chat = W.Button(c, L["Link in chat"], "ghost", function() if d.item then linkToChat(d.item) end end)
    chat:SetWidth(138)
    chat:SetPoint("TOPLEFT", d.note, "BOTTOMLEFT", 0, -6)
    local wh = W.Button(c, "Wowhead", "ghost", function()
        if d.item then showCopy(page, "Wowhead - " .. (d.title or ""), F.WowheadURL(d.item)) end
    end)
    wh:SetWidth(138)
    wh:SetPoint("LEFT", chat, "RIGHT", 8, 0)
    d.count = W.Text(c, "title", "gold")
    d.count:SetPoint("TOPLEFT", chat, "BOTTOMLEFT", 0, -16)
    d.bar = W.Bar(c)
    d.bar:SetPoint("TOPLEFT", d.count, "BOTTOMLEFT", 0, -6)
    d.bar:SetPoint("RIGHT")
    local hd = W.Text(c, "label", "inkMuted")
    hd:SetPoint("TOPLEFT", d.bar, "BOTTOMLEFT", 0, -14)
    hd:SetText(L["GIVEN BY"])
    d.close = W.Button(c, L["Close goal"], "ghost", function()
        local g = F.GetGoal(fs.selected)
        if g then F.CloseGoal(g.id, not g.closed) end
    end)
    d.close:SetWidth(138)
    d.close:SetPoint("BOTTOMLEFT")
    d.remove = W.Button(c, L["Delete"], "ghost", function()
        local g = F.GetGoal(fs.selected)
        if g and F.RemoveGoal(g.id) then fs.selected = nil end
    end)
    d.remove:SetWidth(138)
    d.remove:SetPoint("BOTTOMRIGHT")
    d.donors = W.List(c, 22, function(row)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT")
        row.n = W.Text(row, "body", "gold", "RIGHT")
        row.n:SetPoint("RIGHT", -8, 0)
    end, function(row, x)
        row.name:SetText(x.name)
        row.n:SetText(x.count)
    end)
    d.donors:SetPoint("TOPLEFT", hd, "BOTTOMLEFT", 0, -4)
    d.donors:SetPoint("RIGHT")
    d.donors:SetPoint("BOTTOM", d.close, "TOP", 0, 8)

    -- Add form (officers)
    local f = CreateFrame("Frame", nil, panel)
    f:SetPoint("TOPLEFT", 12, -12)
    f:SetPoint("BOTTOMRIGHT", -12, 12)
    f:Hide()
    fui.form = f
    local title = W.Text(f, "title", "gold")
    title:SetPoint("TOPLEFT")
    title:SetText(L["Add a goal"])
    local l1 = W.Text(f, "label", "inkMuted")
    l1:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -14)
    l1:SetText(L["ITEM"])
    f.item = itemBox(f, L["Drop an item, shift-click it, or its ID"])
    f.item:SetPoint("TOPLEFT", l1, "BOTTOMLEFT", 0, -4)
    f.item:SetPoint("RIGHT")
    local l2 = W.Text(f, "label", "inkMuted")
    l2:SetPoint("TOPLEFT", f.item, "BOTTOMLEFT", 0, -12)
    l2:SetText(L["HOW MANY"])
    f.want = W.Input(f, "100")
    f.want:SetPoint("TOPLEFT", l2, "BOTTOMLEFT", 0, -4)
    f.want:SetWidth(100)
    if f.want.SetNumeric then f.want:SetNumeric(true) end
    local l3 = W.Text(f, "label", "inkMuted")
    l3:SetPoint("TOPLEFT", f.want, "BOTTOMLEFT", 0, -12)
    l3:SetText(L["WHERE TO GET IT"])
    f.note = W.Input(f, L["e.g. 10% on Shadowforge Senators, Blackrock Depths"])
    f.note:SetPoint("TOPLEFT", l3, "BOTTOMLEFT", 0, -4)
    f.note:SetPoint("RIGHT")
    if f.note.SetMaxLetters then f.note:SetMaxLetters(F.NOTE_MAX) end
    f.reagents = W.Button(f, "", "ghost", function(self)
        f.withReagents = not f.withReagents
        self:Sync()
    end)
    f.reagents:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 0, -10)
    f.reagents:SetPoint("RIGHT")
    function f.reagents:Sync()
        self.label:SetText(W.Tick(f.withReagents, L["Crafted item: post its reagents instead"]))
        self:SetBorderColor(f.withReagents and "gold" or "line")
    end
    f.err = W.Text(f, "small", "danger")
    f.err:SetPoint("TOPLEFT", f.reagents, "BOTTOMLEFT", 0, -8)
    f.err:SetPoint("RIGHT")
    f.err:SetWordWrap(true)
    local cancel = W.Button(f, L["Cancel"], "ghost", function() farmMode("view") end)
    cancel:SetWidth(100)
    cancel:SetPoint("BOTTOMLEFT")
    local ok = W.Button(f, L["Post"], "primary", function()
        local id = parseItem(f.item:GetText())
        local res, err
        if f.withReagents then res, err = F.AddWithReagents(id, f.want:GetText(), f.note:GetText())
        else res, err = F.AddGoal(id, f.want:GetText(), f.note:GetText()) end
        if not res then f.err:SetText(L[err or "Pick an item."]); return end
        farmMode("view")
        fillFarm()
    end)
    ok:SetWidth(140)
    ok:SetPoint("BOTTOMRIGHT")
end

ns.Window.AddPage({ section = "guild", key = "farm", title = "Guild farm", order = 30, group = "Craft",  -- what the guild needs to progress (Kawa 2026-12-14)
    build = buildFarm, show = function() if fs.mode ~= "add" then farmMode("view") end; fillFarm() end })

----------------------------------------------------------------------
-- Donations page
----------------------------------------------------------------------
local ds = { selected = nil, mode = "view", gold = false }
local dui = {}

local function fillDonor()
    local v = dui.view
    local pl
    for _, p in ipairs(F.Donors()) do if p.id == ds.selected then pl = p end end
    v.empty:SetShown(not pl)
    v.content:SetShown(pl ~= nil)
    if not pl then return end
    v.name:SetText(Theme.ClassText(pl.class, pl.name))
    v.sub:SetText(string.format(L["%d gifts, %d items, %s"], pl.gifts, pl.items, ns.Economy.Money(pl.gold)))
    v.entries:SetItems(pl.entries)
end

local function donMode(mode, name)
    ds.mode = mode
    dui.view:SetShown(mode == "view")
    dui.form:SetShown(mode == "add")
    if mode == "add" then
        local f = dui.form
        f.name:SetText(name or "")
        f.item:SetText("")
        f.count:SetText("1")
        f.comment:SetText("")
        f.err:SetText("")
        ds.gold = false
        f.goldBtn:Sync()
    else
        fillDonor()
    end
end

local function fillDonations()
    if dui.export then dui.export:SetShown(ns.Guild.IsOfficer(ns.Transport.MyKey())) end   -- technical: officers only
    local donors = F.Donors()
    dui.list:SetItems(donors)
    dui.none:SetShown(#donors == 0)
    dui.add:SetShown(F.IsOfficer())
    dui.total:SetText(string.format(L["%d donors, %d gifts"], #donors, #F.Entries()))
    if ds.mode == "view" then fillDonor() end
end

local function showExport(page)
    W.CopyWindow(page, L["Export (JSON)"], (F.Export()))
end

local function buildDonations(page)
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -4)
    left:SetPoint("BOTTOMRIGHT", -(DETAIL_W + 20), 8)
    dui.add = W.Button(left, L["Record a donation"], "primary", function() donMode("add") end)
    dui.add:SetWidth(170)
    dui.add:SetPoint("TOPRIGHT")
    local export = W.Button(left, L["Export (JSON)"], "ghost", function() showExport(page) end)
    export:SetWidth(130)
    export:SetPoint("RIGHT", dui.add, "LEFT", -8, 0)
    dui.export = export
    dui.total = W.Text(left, "small", "inkMuted")
    dui.total:SetPoint("TOPLEFT", 0, -6)

    local dui_listCard = W.Card(left)          -- the list sits in a card (docs/UI.md 5)
    dui.list = W.List(dui_listCard, 40, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("TOPLEFT", 10, -5)
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", 10, 5)
        row.n = W.Text(row, "heading", "gold", "RIGHT")
        row.n:SetPoint("TOPRIGHT", -10, -5)
        row.when = W.Text(row, "small", "inkMuted", "RIGHT")
        row.when:SetPoint("BOTTOMRIGHT", -10, 5)
        row:SetScript("OnEnter", function(self) if self.item.id ~= ds.selected then self.bg:SetAlpha(0.5) end end)
        row:SetScript("OnLeave", function(self) if self.item.id ~= ds.selected then self.bg:SetAlpha(0) end end)
        row:SetScript("OnClick", function(self)
            ds.selected = self.item.id
            dui.list:Refresh()
            donMode("view")
        end)
    end, function(row, p)
        row.name:SetText(Theme.ClassText(p.class, p.name))
        row.sub:SetText(string.format(L["%d items, %s"], p.items, ns.Economy.Money(p.gold)))
        row.n:SetText(string.format(p.gifts > 1 and L["%d gifts"] or L["%d gift"], p.gifts))
        row.when:SetText(W.Ago(p.last))
        row.bg:SetAlpha(p.id == ds.selected and 1 or 0)
    end)
    dui_listCard:SetPoint("TOPLEFT", 0, -34)
    dui_listCard:SetPoint("BOTTOMRIGHT")
    dui.list:SetPoint("TOPLEFT", 8, -8)
    dui.list:SetPoint("BOTTOMRIGHT", -8, 8)
    dui.none = W.Text(left, "body", "inkMuted", "CENTER")
    dui.none:SetPoint("CENTER", dui.list, "CENTER")
    W.FitWidth(dui.none, 360)
    dui.none:SetWordWrap(true)
    dui.none:SetText(L["No donation recorded yet. Trades to an officer are recorded by themselves."])

    local panel = W.Panel(page, "surfaceRaised")
    panel:SetPoint("TOPRIGHT", -8, -4)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    panel:SetWidth(DETAIL_W)

    local v = CreateFrame("Frame", nil, panel)
    v:SetAllPoints()
    dui.view = v
    v.empty = W.Text(v, "body", "inkMuted", "CENTER")
    v.empty:SetPoint("CENTER")
    W.FitWidth(v.empty, DETAIL_W - 40)
    v.empty:SetWordWrap(true)
    v.empty:SetText(L["Pick a player to see their gifts."])
    local c = CreateFrame("Frame", nil, v)
    c:SetPoint("TOPLEFT", 12, -12)
    c:SetPoint("BOTTOMRIGHT", -12, 12)
    v.content = c
    v.name = W.Text(c, "title")
    v.name:SetPoint("TOPLEFT")
    v.sub = W.Text(c, "small", "inkMuted")
    v.sub:SetPoint("TOPLEFT", v.name, "BOTTOMLEFT", 0, -4)
    v.entries = W.List(c, 40, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(24, 24)
        row.icon:SetPoint("TOPLEFT", 0, -2)
        row.what = W.Text(row, "body")
        row.what:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
        row.what:SetPoint("RIGHT", -24, 0)
        row.how = W.Text(row, "small", "inkMuted")
        row.how:SetPoint("TOPLEFT", row.what, "BOTTOMLEFT", 0, -3)
        row.how:SetPoint("RIGHT", -24, 0)
        row.del = W.Button(row, "x", "ghost", function()
            local e = row.item
            if e and e.mine then F.Unrecord(e) end
        end)
        row.del:SetSize(20, 20)
        row.del:SetPoint("TOPRIGHT", 0, -2)
        row.del.tooltip = L["Remove this entry (yours)"]
        row:SetScript("OnEnter", function(self)
            if self.item and self.item.item ~= F.GOLD then itemTooltip(self, self.item.item) end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end, function(row, e)
        local _, icon = itemInfo(e.item)
        row.icon:SetTexture(icon)
        row.what:SetText(amount(e.item, e.count))
        row.how:SetText(string.format("%s  -  %s, %s%s", W.Ago(e.at), L[e.source == "trade" and "trade" or e.source],
            (ns.Players.CharInfo(e.by) or {}).name or e.by, e.comment and ("  -  " .. e.comment) or ""))
        row.del:SetShown(e.mine == true)
    end)
    v.entries:SetPoint("TOPLEFT", v.sub, "BOTTOMLEFT", 0, -12)
    v.entries:SetPoint("BOTTOMRIGHT")

    -- Record form (officers)
    local f = CreateFrame("Frame", nil, panel)
    f:SetPoint("TOPLEFT", 12, -12)
    f:SetPoint("BOTTOMRIGHT", -12, 12)
    f:Hide()
    dui.form = f
    local title = W.Text(f, "title", "gold")
    title:SetPoint("TOPLEFT")
    title:SetText(L["Record a donation"])
    local l1 = W.Text(f, "label", "inkMuted")
    l1:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -14)
    l1:SetText(L["WHO GAVE"])
    f.name = W.Input(f, L["First Surname"])
    f.name:SetPoint("TOPLEFT", l1, "BOTTOMLEFT", 0, -4)
    f.name:SetPoint("RIGHT")
    f.goldBtn = W.Button(f, "", "ghost", function(self) ds.gold = not ds.gold; self:Sync() end)
    f.goldBtn:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -10)
    f.goldBtn:SetPoint("RIGHT")
    local l2 = W.Text(f, "label", "inkMuted")
    l2:SetPoint("TOPLEFT", f.goldBtn, "BOTTOMLEFT", 0, -10)
    f.item = itemBox(f, L["Drop an item, shift-click it, or its ID"])
    f.item:SetPoint("TOPLEFT", l2, "BOTTOMLEFT", 0, -4)
    f.item:SetPoint("RIGHT")
    function f.goldBtn:Sync()
        self.label:SetText(W.Tick(ds.gold, L["Gold (amount in gold pieces)"]))
        self:SetBorderColor(ds.gold and "gold" or "line")
        l2:SetText(ds.gold and L["GOLD"] or L["ITEM"])
        f.item:SetShown(not ds.gold)
    end
    local l3 = W.Text(f, "label", "inkMuted")
    l3:SetPoint("TOPLEFT", f.item, "BOTTOMLEFT", 0, -12)
    l3:SetText(L["HOW MANY"])
    f.count = W.Input(f, "20")
    f.count:SetPoint("TOPLEFT", l3, "BOTTOMLEFT", 0, -4)
    f.count:SetWidth(100)
    local l4 = W.Text(f, "label", "inkMuted")
    l4:SetPoint("TOPLEFT", f.count, "BOTTOMLEFT", 0, -12)
    l4:SetText(L["COMMENT (OPTIONAL)"])
    f.comment = W.Input(f, L["e.g. by mail, guild bank"])
    f.comment:SetPoint("TOPLEFT", l4, "BOTTOMLEFT", 0, -4)
    f.comment:SetPoint("RIGHT")
    if f.comment.SetMaxLetters then f.comment:SetMaxLetters(F.COMMENT_MAX) end
    f.err = W.Text(f, "small", "danger")
    f.err:SetPoint("TOPLEFT", f.comment, "BOTTOMLEFT", 0, -8)
    f.err:SetPoint("RIGHT")
    local cancel = W.Button(f, L["Cancel"], "ghost", function() donMode("view") end)
    cancel:SetWidth(100)
    cancel:SetPoint("BOTTOMLEFT")
    local ok = W.Button(f, L["Record"], "primary", function()
        local id, n = parseItem(f.item:GetText()), tonumber(f.count:GetText())
        if ds.gold then id, n = F.GOLD, n and math.floor(n * 10000 + 0.5) end
        local res, err = F.Record(f.name:GetText(), id, n, "manual", f.comment:GetText())
        if not res then f.err:SetText(L[err or "Pick an item."]); return end
        donMode("view")
        fillDonations()
    end)
    ok:SetWidth(140)
    ok:SetPoint("BOTTOMRIGHT")
end

ns.Window.AddPage({ section = "guild", key = "donations", title = "Donations", order = 33, group = "Craft",
    build = buildDonations, show = function() if ds.mode ~= "add" then donMode("view") end; fillDonations() end })

ns.Bus.On("Farm.Changed", function()
    local cur = ns.Window.Current and ns.Window.Current()
    if cur == "guild/farm" or cur == "guild/donations" then ns.Window.Redraw() end
end)
ns.Bus.On("GET_ITEM_INFO_RECEIVED", function()
    local cur = ns.Window.Current and ns.Window.Current()
    if cur == "guild/farm" or cur == "guild/donations" then ns.Coalesce("farm.items", 0.5, ns.Window.Redraw) end
end)
