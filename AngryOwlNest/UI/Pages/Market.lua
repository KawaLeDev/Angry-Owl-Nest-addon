----------------------------------------------------------------------
-- Angry Owl Nest - Guild > Market (D120, Kawa 2026-12-21)
-- Top: OFFER AN ITEM card (shift-click an item into the box, quantity,
-- short note, Save). Left: what guildmates offer (Ask / Whisper). Right:
-- my items, who asked for them (Whisper, Remove).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local M = ns.Market

local ui = {}
local st = { qty = 1 }          -- the draft of the form (docs/UI.md 8: nothing saves on a click)

local FORM_H = 104

local function getInfo(o)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get then return end
    local ok, name, link, _, _, _, _, _, _, _, icon = pcall(get, M.ItemString(o.item, o.suffix))
    if ok then return name, link, icon end
end

local function itemIcon(o)
    local _, _, icon = getInfo(o)
    if icon then return icon end
    if C_Item and C_Item.GetItemIconByID then
        local ok, tex = pcall(C_Item.GetItemIconByID, o.item)
        if ok and tex then return tex end
    end
    return 134400
end

-- The item as the game's own link (colour of its quality), with the quantity.
local function itemText(o)
    local _, link = getInfo(o)
    local text = (type(link) == "string" and link) or W.ItemLink(o.item)
    return o.qty > 1 and (text .. Theme.Hex("goldPale", "  x" .. o.qty)) or text
end

-- Hover = the item's own tooltip; shift-click = the link in chat.
local function itemTip(owner, o)
    if not (GameTooltip and o) then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    pcall(GameTooltip.SetHyperlink, GameTooltip, M.ItemString(o.item, o.suffix))
    GameTooltip:Show()
end
local function linkToChat(o)
    local _, link = getInfo(o)
    if type(link) ~= "string" then return end
    if ChatEdit_InsertLink and ChatEdit_InsertLink(link) then return end
    if ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
end

local function whisper(key)
    if key and ChatFrame_OpenChat then ChatFrame_OpenChat("/w " .. ns.Guild.WhisperName(key) .. " ") end
end

local function names(list, max)
    local out = {}
    for i, a in ipairs(list) do
        if i > max then
            out[#out + 1] = string.format(L["+%d more"], #list - max)
            break
        end
        out[#out + 1] = a.name
    end
    return table.concat(out, ", ")
end

----------------------------------------------------------------------
-- The form
----------------------------------------------------------------------
local function formState(msg, color)
    if msg then
        ui.state:SetText(Theme.Hex(color or "inkMuted", msg))
        return
    end
    if (ui.item:GetText() or "") ~= "" then
        ui.state:SetText(Theme.Hex("goldBright", L["Not saved yet: click Save."]))
    else
        ui.state:SetText(Theme.Hex("inkMuted", L["Click the box, then shift-click an item in your bags (or drop it on the box)."]))
    end
end

local function showQty()
    ui.qty:SetText(tostring(st.qty))
end

local function save()
    local key, err = M.Offer(ui.item:GetText(), st.qty, ui.note:GetText())
    if not key then
        formState(err, "danger")
        return
    end
    ui.item:SetText("")
    ui.note:SetText("")
    ui.item:ClearFocus()
    ui.note:ClearFocus()
    st.qty = 1
    showQty()
    ui.save:Confirm()
    formState(L["Saved: your item is on the market."], "success")
end

local function buildForm(page)
    local form = W.Card(page)
    form:SetPoint("TOPLEFT", 0, 0)
    form:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    form:SetHeight(FORM_H)
    local icon = form:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 12, -12)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    local title = W.Text(form, "heading", "gold")
    title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    title:SetText(L["OFFER AN ITEM"])

    ui.save = W.Button(form, L["Save"], "primary", save)
    ui.save:SetSize(96, 24)
    ui.save:SetPoint("TOPRIGHT", -12, -42)
    ui.note = W.Input(form, L["Note (optional): free, for mats, 5 gold..."])
    ui.note:SetSize(220, 24)
    ui.note:SetPoint("RIGHT", ui.save, "LEFT", -10, 0)
    ui.note:SetMaxLetters(M.NOTE_MAX)
    ui.plus = W.Button(form, "+", "ghost", function()
        st.qty = math.min(M.MAX_QTY, st.qty + 1)
        showQty()
    end)
    ui.plus:SetSize(24, 24)
    ui.plus:SetPoint("RIGHT", ui.note, "LEFT", -10, 0)
    ui.qty = W.Text(form, "heading", "ink", "CENTER")
    ui.qty:SetWidth(34)
    ui.qty:SetPoint("RIGHT", ui.plus, "LEFT", -2, 0)
    ui.minus = W.Button(form, "-", "ghost", function()
        st.qty = math.max(1, st.qty - 1)
        showQty()
    end)
    ui.minus:SetSize(24, 24)
    ui.minus:SetPoint("RIGHT", ui.qty, "LEFT", -2, 0)
    local qtyLabel = W.Text(form, "small", "inkMuted")
    qtyLabel:SetPoint("RIGHT", ui.minus, "LEFT", -6, 0)
    qtyLabel:SetText(L["How many"])
    ui.item = W.Input(form, L["Shift-click an item from your bags here"])
    ui.item:SetPoint("TOPLEFT", 12, -42)
    ui.item:SetPoint("RIGHT", qtyLabel, "LEFT", -12, 0)
    ui.item:SetScript("OnTextChanged", function() formState() end)
    -- Drop an item on the box (or click it holding an item).
    local function fromCursor(self)
        local kind, _, link = GetCursorInfo()
        if kind == "item" and link then
            self:SetText(link)
            ClearCursor()
        end
    end
    ui.item:SetScript("OnReceiveDrag", fromCursor)
    ui.item:HookScript("OnMouseDown", fromCursor)
    ui.state = W.Text(form, "small", "inkMuted")
    ui.state:SetPoint("TOPLEFT", ui.item, "BOTTOMLEFT", 0, -10)
    ui.state:SetPoint("RIGHT", -12, 0)
    ui.state:SetWordWrap(false)
    showQty()
    formState()
    return form
end

-- Shift-click on an item while the box has the focus. The game calls
-- ChatEdit_InsertLink (ChatFrameUtil.InsertLink on newer clients): hook both.
local function onInsertLink(link)
    if ui.item and ui.item:HasFocus() and type(link) == "string" and link:find("item:", 1, true) then
        ui.item:SetText(link)
    end
end
if hooksecurefunc then
    if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", onInsertLink) end
    if type(ChatFrameUtil) == "table" and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", onInsertLink) end
end

----------------------------------------------------------------------
-- The two lists
----------------------------------------------------------------------
-- A row: item icon + link (hover = tooltip, shift-click = chat), a line under it.
local function itemRow(row)
    row.bg = W.Surface(row, "surfaceRaised", "md")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(30, 30)
    row.icon:SetPoint("TOPLEFT", 8, -7)
    row.name = W.Text(row, "heading")
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
    row.name:SetPoint("RIGHT", -8, 0)
    row.name:SetWordWrap(false)
    row.sub = W.Text(row, "small", "inkMuted")
    row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
    row.sub:SetPoint("RIGHT", -180, 0)
    row.sub:SetWordWrap(true)
    row.sub:SetJustifyV("TOP")
    local hot = CreateFrame("Button", nil, row)
    hot:SetPoint("TOPLEFT", row.icon, "TOPLEFT")
    hot:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT")
    hot:SetScript("OnEnter", function(self) itemTip(self, row.item) end)
    hot:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    hot:SetScript("OnClick", function()
        if row.item and IsModifiedClick and IsModifiedClick("CHATLINK") then linkToChat(row.item) end
    end)
    row:SetScript("OnEnter", function(self) itemTip(self, row.item) end)
    row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

local function fill()
    if not ui.others then return end
    local others, mine = M.Others(), M.Mine()
    ui.others:SetItems(others)
    ui.mine:SetItems(mine)
    ui.noneOthers:SetShown(#others == 0)
    ui.noneMine:SetShown(#mine == 0)
end

local function buildLists(page, form)
    -- Left: available in the guild.
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", form, "BOTTOMLEFT", 0, -16)
    left:SetPoint("BOTTOMLEFT", 0, 0)
    left:SetPoint("RIGHT", page, "CENTER", -5, 0)
    local h1 = W.Text(left, "heading", "gold")
    h1:SetPoint("TOPLEFT")
    h1:SetText(L["Available in the guild"])
    local card1 = W.Card(left)
    card1:SetPoint("TOPLEFT", h1, "BOTTOMLEFT", 0, -8)
    card1:SetPoint("BOTTOMRIGHT")
    ui.others = W.List(card1, 60, function(row)
        itemRow(row)
        row.ask = W.Button(row, "", "primary", function()
            local o = row.item
            if o then M.Ask(o.key, not o.asked) end
        end)
        row.ask:SetSize(96, 22)
        row.ask:SetPoint("BOTTOMRIGHT", -8, 7)
        row.ws = W.Button(row, L["Whisper"], "ghost", function() if row.item then whisper(row.item.by) end end)
        row.ws:SetSize(72, 22)
        row.ws:SetPoint("RIGHT", row.ask, "LEFT", -6, 0)
    end, function(row, o)
        row.icon:SetTexture(itemIcon(o))
        row.name:SetText(itemText(o))
        local line = string.format(L["from %s, %s"], o.byName, W.Ago(o.at))
        if o.asked then line = line .. "  " .. Theme.Hex("success", L["you asked"]) end
        if o.note then line = line .. "\n" .. Theme.Hex("goldPale", o.note) end
        row.sub:SetText(line)
        row.ask.label:SetText(o.asked and L["Cancel ask"] or L["Ask"])
    end)
    ui.others:SetPoint("TOPLEFT", 8, -8)
    ui.others:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.noneOthers = W.Text(card1, "body", "inkMuted", "CENTER")
    ui.noneOthers:SetPoint("CENTER", ui.others, "CENTER")
    W.FitWidth(ui.noneOthers, 300)
    ui.noneOthers:SetWordWrap(true)
    ui.noneOthers:SetText(L["Nobody offers an item yet."])

    -- Right: my items and who asked.
    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPLEFT", form, "BOTTOM", 5, -16)
    right:SetPoint("BOTTOMRIGHT", 0, 0)
    local h2 = W.Text(right, "heading", "gold")
    h2:SetPoint("TOPLEFT")
    h2:SetText(L["My items"])
    local card2 = W.Card(right)
    card2:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -8)
    card2:SetPoint("BOTTOMRIGHT")
    ui.mine = W.List(card2, 60, function(row)
        itemRow(row)
        row.remove = W.Button(row, L["Remove"], "ghost", function()
            if row.item then M.Remove(row.item.n) end
        end)
        row.remove:SetSize(80, 22)
        row.remove:SetPoint("BOTTOMRIGHT", -8, 7)
        row.ws = W.Button(row, L["Whisper"], "ghost", function()
            local o = row.item
            if o and o.askers[1] then whisper(o.askers[1].key) end
        end)
        row.ws:SetSize(72, 22)
        row.ws:SetPoint("RIGHT", row.remove, "LEFT", -6, 0)
    end, function(row, o)
        row.icon:SetTexture(itemIcon(o))
        row.name:SetText(itemText(o))
        local line
        if #o.askers > 0 then
            line = Theme.Hex("success", string.format(L["Asked by %s"], names(o.askers, 3)))
        else
            line = Theme.Hex("inkMuted", string.format(L["nobody asked yet, %s"], W.Ago(o.at)))
        end
        if o.note then line = line .. "\n" .. Theme.Hex("goldPale", o.note) end
        row.sub:SetText(line)
        row.ws:SetShown(#o.askers > 0)
    end)
    ui.mine:SetPoint("TOPLEFT", 8, -8)
    ui.mine:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.noneMine = W.Text(card2, "body", "inkMuted", "CENTER")
    ui.noneMine:SetPoint("CENTER", ui.mine, "CENTER")
    W.FitWidth(ui.noneMine, 300)
    ui.noneMine:SetWordWrap(true)
    ui.noneMine:SetText(L["You offer nothing yet. Use the box above."])
end

local function build(page)
    local form = buildForm(page)
    buildLists(page, form)
    local function redraw() if ns.Window.Current() == "guild/market" then fill() end end
    ns.Bus.On("Market.Changed", redraw)
    ns.Bus.On("GET_ITEM_INFO_RECEIVED", function() ns.Coalesce("market.items", 0.3, redraw) end)
end

-- Leaving with an item in the box and no Save: a gentle reminder.
local function leave()
    if ui.item and (ui.item:GetText() or "") ~= "" and ns.Toast then
        ns.Toast.Show(L["Item not saved"], L["You put an item in the Market box but did not click Save. Click to go back."],
            function() ns.Window.Show("guild", "market") end)
    end
end

ns.Window.AddPage({ section = "guild", key = "market", title = "Market", order = 32.5, group = "Craft",
    build = build, show = fill, leave = leave })
