----------------------------------------------------------------------
-- Angry Owl Nest - Shop (its own section)
-- Left: the rewards (price in guild points, stock). Right: one reward (ask
-- for it; officers see the requests and record a delivery), or the
-- officers' form to add one. My balance is at the top.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local Shop, P = ns.Shop, ns.Points

local DETAIL_W = 320
local st = { selected = nil, mode = "view" }
local ui = {}

local function itemIcon(id)
    if id and C_Item and C_Item.GetItemIconByID then
        local ok, tex = pcall(C_Item.GetItemIconByID, id)
        if ok and tex then return tex end
    end
    return "Interface\\Icons\\INV_Misc_Bag_10"
end

local function myBalance()
    local me = ns.Transport.MyKey()
    local p = me and ns.Players.OfChar(me)
    return p and Shop.Balance(p.id) or 0
end

local function fillDetail()
    local d = ui.detail
    local o = st.selected and Shop.Get(st.selected)
    d.empty:SetShown(not o)
    d.content:SetShown(o ~= nil)
    if not o then return end
    d.icon:SetTexture(itemIcon(o.item))
    d.title:SetText(o.title .. (o.closed and Theme.Hex("muted", "  " .. L["(closed)"]) or ""))
    d.price:SetText(string.format(L["%s feathers"], P.Format(o.price))
        .. (o.left and Theme.Hex("muted", "  -  " .. string.format(L["%d left"], o.left)) or ""))
    d.note:SetText(o.note or "")
    local mine = Shop.MyAsk(o.key)
    d.ask:SetShown(not o.closed)
    d.ask.label:SetText(mine and L["Cancel my request"] or L["Ask for it"])
    d.ask:SetDisabled(not mine and myBalance() < o.price)
    local officer = Shop.IsOfficer()
    d.reqTitle:SetShown(officer)
    d.asks:SetShown(officer)
    d.asks:SetItems(officer and o.asks or {})
    d.close:SetShown(o.mine)
    d.close.label:SetText(o.closed and L["Reopen"] or L["Close"])
    d.status:SetText("")
end

local function setMode(mode)
    st.mode = mode
    ui.detail:SetShown(mode == "view")
    ui.form:SetShown(mode == "add")
    if mode == "add" then
        for _, b in ipairs({ ui.form.name, ui.form.item, ui.form.price, ui.form.stock, ui.form.note }) do b:SetText("") end
        ui.form.err:SetText("")
    else
        fillDetail()
    end
end

local function fill()
    local offers = Shop.Offers()
    ui.list:SetItems(offers)
    ui.none:SetShown(#offers == 0)
    ui.add:SetShown(Shop.IsOfficer())
    ui.balance:SetText(string.format(L["My balance: %s feathers"], P.Format(myBalance())))
    -- First steps: one point each, done or still to do.
    local cols, steps = { {}, {} }, ns.Firsts and ns.Firsts.STEPS or {}
    for i, s in ipairs(steps) do
        local done = ns.Firsts.IsDone(s.id)
        local col = cols[i <= math.ceil(#steps / 2) and 1 or 2]
        col[#col + 1] = (done and Theme.Hex("success", L["Done"] .. "   ") or Theme.Hex("gold", "+1      "))
            .. (done and Theme.Hex("muted", L[s.text]) or L[s.text])
    end
    ui.steps1:SetText(table.concat(cols[1], "\n"))
    ui.steps2:SetText(table.concat(cols[2], "\n"))
    if st.mode == "view" then fillDetail() end
end

local function build(page)
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -4)
    left:SetPoint("BOTTOMRIGHT", -(DETAIL_W + 20), 8)
    ui.balance = W.Text(left, "title", "gold")
    ui.balance:SetPoint("TOPLEFT", 0, -2)
    ui.add = W.Button(left, L["Add a reward"], "primary", function() setMode("add") end)
    ui.add:SetWidth(150)
    ui.add:SetPoint("TOPRIGHT")
    ui.list = W.List(left, 44, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(30, 30)
        row.icon:SetPoint("LEFT", 8, 0)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 0)
        row.name:SetPoint("RIGHT", -120, 0)
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 0)
        row.sub:SetPoint("RIGHT", -120, 0)
        row.price = W.Text(row, "title", "gold", "RIGHT")
        row.price:SetPoint("RIGHT", -10, 0)
        row:SetScript("OnEnter", function(self)
            if self.item.key ~= st.selected then self.bg:SetAlpha(0.5) end
            if self.item.item and GameTooltip.SetItemByID then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetItemByID(self.item.item)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function(self)
            if self.item.key ~= st.selected then self.bg:SetAlpha(0) end
            GameTooltip:Hide()
        end)
        row:SetScript("OnClick", function(self)
            if self.item.item and W.ShiftLink(self.item.item) then return end
            st.selected = self.item.key
            ui.list:Refresh()
            setMode("view")
        end)
    end, function(row, o)
        row.icon:SetTexture(itemIcon(o.item))
        row.icon:SetDesaturated(o.closed)
        row.name:SetText(o.title .. (o.closed and Theme.Hex("muted", "  " .. L["(closed)"]) or ""))
        local parts = {}
        if o.left then parts[#parts + 1] = string.format(L["%d left"], o.left) end
        if #o.asks > 0 then parts[#parts + 1] = string.format(L["%d requests"], #o.asks) end
        if Shop.MyAsk(o.key) then parts[#parts + 1] = Theme.Hex("success", L["requested"]) end
        row.sub:SetText(table.concat(parts, "  -  "))
        row.price:SetText(P.Format(o.price))
        row:SetAlpha(o.closed and 0.55 or 1)
        row.bg:SetAlpha(o.key == st.selected and 1 or 0)
    end)
    -- Under construction: what points are for, and the first ones to earn.
    local notice = CreateFrame("Frame", nil, left)
    W.Box(notice, "surface", "goldDeep", "md")
    notice:SetPoint("TOPLEFT", 0, -36)
    notice:SetPoint("RIGHT")
    notice:SetHeight(150)
    local nt = W.Text(notice, "heading", "gold")
    nt:SetPoint("TOPLEFT", 14, -12)
    nt:SetText(W.WipIcon(18) .. " " .. L["WORK IN PROGRESS"])   -- the one Work in progress icon (docs/UI.md 8)
    local nb = W.Text(notice, "body", "goldPale")
    nb:SetPoint("TOPLEFT", nt, "BOTTOMLEFT", 0, -4)
    nb:SetPoint("RIGHT", -14, 0)
    nb:SetWordWrap(true)
    nb:SetText(L["The rewards page is being built. Every feather you earn now is kept: you will spend it here later. Your first feathers:"])
    ui.steps1 = W.Text(notice, "small")
    ui.steps1:SetPoint("TOPLEFT", nb, "BOTTOMLEFT", 0, -8)
    ui.steps1:SetPoint("RIGHT", notice, "CENTER", -6, 0)
    ui.steps1:SetJustifyV("TOP")
    ui.steps1:SetWordWrap(true)
    if ui.steps1.SetSpacing then ui.steps1:SetSpacing(4) end
    ui.steps2 = W.Text(notice, "small")
    ui.steps2:SetPoint("TOPLEFT", ui.steps1, "TOPRIGHT", 12, 0)
    ui.steps2:SetPoint("RIGHT", -14, 0)
    ui.steps2:SetJustifyV("TOP")
    ui.steps2:SetWordWrap(true)
    if ui.steps2.SetSpacing then ui.steps2:SetSpacing(4) end
    ui.list:SetPoint("TOPLEFT", notice, "BOTTOMLEFT", 0, -10)
    ui.list:SetPoint("BOTTOMRIGHT")
    ui.none = W.Text(left, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("CENTER", ui.list, "CENTER")
    W.FitWidth(ui.none, 380)
    ui.none:SetWordWrap(true)
    ui.none:SetText(L["No rewards yet. Officers put them here; you spend the feathers you earned (Feathers > My feathers)."])

    local panel = W.Panel(page, "surfaceRaised")
    panel:SetPoint("TOPRIGHT", -8, -4)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    panel:SetWidth(DETAIL_W)

    local d = CreateFrame("Frame", nil, panel)
    d:SetAllPoints()
    ui.detail = d
    d.empty = W.Text(d, "body", "inkMuted", "CENTER")
    d.empty:SetPoint("CENTER")
    W.FitWidth(d.empty, DETAIL_W - 40)
    d.empty:SetWordWrap(true)
    d.empty:SetText(L["Pick a reward."])
    local c = CreateFrame("Frame", nil, d)
    c:SetPoint("TOPLEFT", 12, -12)
    c:SetPoint("BOTTOMRIGHT", -12, 12)
    d.content = c
    d.icon = c:CreateTexture(nil, "ARTWORK")
    d.icon:SetSize(40, 40)
    d.icon:SetPoint("TOPLEFT")
    d.title = W.Text(c, "title")
    d.title:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", 10, -2)
    d.title:SetPoint("RIGHT")
    d.price = W.Text(c, "heading", "gold")
    d.price:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -4)
    d.note = W.Text(c, "small", "goldPale")
    d.note:SetPoint("TOPLEFT", d.icon, "BOTTOMLEFT", 0, -10)
    d.note:SetPoint("RIGHT")
    d.note:SetWordWrap(true)
    d.note:SetJustifyV("TOP")
    d.note:SetHeight(30)
    d.ask = W.Button(c, "", "primary", function()
        local o = Shop.Get(st.selected)
        if not o then return end
        if Shop.MyAsk(o.key) then Shop.CancelAsk(o.key)
        else
            local ok, err = Shop.Ask(o.key)
            if not ok then d.status:SetText(L[err]) end
        end
    end)
    d.ask:SetSize(DETAIL_W - 24, 26)
    d.ask:SetPoint("TOPLEFT", d.note, "BOTTOMLEFT", 0, -6)
    d.status = W.Text(c, "small", "danger")
    d.status:SetPoint("TOPLEFT", d.ask, "BOTTOMLEFT", 0, -4)
    d.status:SetPoint("RIGHT")
    d.reqTitle = W.Text(c, "label", "inkMuted")
    d.reqTitle:SetPoint("TOPLEFT", d.ask, "BOTTOMLEFT", 0, -22)
    d.reqTitle:SetText(L["REQUESTS (deliver in game, then click Delivered)"])
    d.close = W.Button(c, L["Close"], "ghost", function()
        local o = Shop.Get(st.selected)
        if o then Shop.CloseOffer(o.key, not o.closed) end
    end)
    d.close:SetSize(120, 24)
    d.close:SetPoint("BOTTOMLEFT")
    d.asks = W.List(c, 30, function(row)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT")
        row.name:SetPoint("RIGHT", -96, 0)
        row.bal = W.Text(row, "small", "inkMuted")
        row.bal:SetPoint("BOTTOMLEFT", 0, -1)
        row.done = W.Button(row, L["Delivered"], "ghost", function()
            local a = row.item
            local o = Shop.Get(st.selected)
            if not (a and o) then return end
            local ok, err = Shop.Deliver(a.key, o.key)
            if not ok then d.status:SetText(L[err]) end
        end)
        row.done:SetSize(88, 22)
        row.done:SetPoint("RIGHT")
    end, function(row, a)
        row.name:SetText(Theme.ClassText(a.class, a.name) .. (a.note and Theme.Hex("muted", "  " .. a.note) or ""))
        row.bal:SetText(string.format(L["balance %s"], P.Format(Shop.Balance(a.playerId))))
    end)
    d.asks:SetPoint("TOPLEFT", d.reqTitle, "BOTTOMLEFT", 0, -4)
    d.asks:SetPoint("RIGHT")
    d.asks:SetPoint("BOTTOM", d.close, "TOP", 0, 8)

    -- Form (officers)
    local f = CreateFrame("Frame", nil, panel)
    f:SetPoint("TOPLEFT", 12, -12)
    f:SetPoint("BOTTOMRIGHT", -12, 12)
    f:Hide()
    ui.form = f
    local t = W.Text(f, "title", "gold")
    t:SetPoint("TOPLEFT")
    t:SetText(L["Add a reward"])
    local function field(label, anchor, placeholder, width)
        local l = W.Text(f, "label", "inkMuted")
        l:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -12)
        l:SetText(label)
        local box = W.Input(f, placeholder, width)
        box:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -4)
        if not width then box:SetPoint("RIGHT") end
        return box
    end
    f.name = field(L["NAME"], t, L["e.g. Flask of the Titans, a crafted epic, a roll bonus"])
    f.item = field(L["ITEM (OPTIONAL)"], f.name, L["Drop an item, shift-click it, or its ID"])
    f.item:SetScript("OnReceiveDrag", function(self)
        local kind, id = GetCursorInfo()
        if kind == "item" and id then self:SetText(tostring(id)); ClearCursor() end
    end)
    f.price = field(L["PRICE (FEATHERS)"], f.item, "50", 100)
    f.stock = field(L["STOCK (EMPTY = UNLIMITED)"], f.price, "", 100)
    f.note = field(L["NOTE"], f.stock, L["Who delivers it, conditions..."])
    f.err = W.Text(f, "small", "danger")
    f.err:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 0, -6)
    f.err:SetPoint("RIGHT")
    local cancel = W.Button(f, L["Cancel"], "ghost", function() setMode("view") end)
    cancel:SetWidth(100)
    cancel:SetPoint("BOTTOMLEFT")
    local ok = W.Button(f, L["Add"], "primary", function()
        local text = f.item:GetText() or ""
        local item = tonumber(text:match("item:(%d+)")) or tonumber(text:match("^%s*(%d+)%s*$"))
        local price = tonumber(((f.price:GetText() or ""):gsub(",", ".")))
        local key, err = Shop.AddOffer({ title = f.name:GetText(), item = item, price = price and math.floor(price * 100 + 0.5),
            stock = tonumber(f.stock:GetText()), note = f.note:GetText() })
        if not key then f.err:SetText(L[err or "Invalid value."]); return end
        st.selected = key
        setMode("view")
        fill()
    end)
    ok:SetWidth(140)
    ok:SetPoint("BOTTOMRIGHT")
end

local function show()
    if st.mode ~= "add" then setMode("view") end
    fill()
end

ns.Window.AddPage({ section = "shop", key = "shop", title = "Rewards", order = 10, parked = true,  -- D87: until rewards exist
    build = build, show = show })
for _, ev in ipairs({ "Shop.Changed", "Points.Changed" }) do
    ns.Bus.On(ev, function()
        if ns.Window.Current and ns.Window.Current() == "shop/shop" then ns.Window.Redraw() end
    end)
end
ns.Bus.On("Firsts.Earned", function()
    if ns.Window.Current and ns.Window.Current() == "shop/shop" then ns.Window.Redraw() end
end)
