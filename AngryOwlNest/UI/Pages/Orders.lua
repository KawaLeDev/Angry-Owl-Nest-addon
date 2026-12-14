----------------------------------------------------------------------
-- Angry Owl Nest - Crafting > Orders
-- Left: orders I can make (take it, whisper, done). Right: my orders
-- (quantity, status, cancel or "received"). Ordering is one click on a
-- recipe (Crafting > Guild recipes, "Order" button).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local O = ns.Orders

local ui = {}

local function itemIcon(o)
    if o.item and o.item > 0 and C_Item and C_Item.GetItemIconByID then
        local ok, tex = pcall(C_Item.GetItemIconByID, o.item)
        if ok and tex then return tex end
    end
    return 134400
end

local function statusText(o)
    if o.status == "done" then return Theme.Hex("success", string.format(L["made by %s"], o.crafterName or "?")) end
    if o.status == "taken" then return Theme.Hex("gold", string.format(L["%s is on it"], o.crafterName or "?")) end
    return Theme.Hex("muted", L["waiting for a crafter"])
end

local function fill()
    local forMe, mine = O.ForMe(), O.Mine()
    ui.forMe:SetItems(forMe)
    ui.mine:SetItems(mine)
    ui.noneForMe:SetShown(#forMe == 0)
    ui.noneMine:SetShown(#mine == 0)
end

local function whisper(key)
    if ChatFrame_OpenChat then ChatFrame_OpenChat("/w " .. ns.Guild.WhisperName(key) .. " ") end
end

local function build(page)
    local half = CreateFrame("Frame", nil, page)
    half:SetPoint("TOPLEFT", 8, -4)
    half:SetPoint("BOTTOMLEFT", 8, 8)
    half:SetPoint("RIGHT", page, "CENTER", -6, 0)
    local h1 = W.Text(half, "heading", "gold")
    h1:SetPoint("TOPLEFT")
    h1:SetText(L["Orders I can make"])
    local ui_forMeCard = W.Card(half)          -- the list sits in a card (docs/UI.md 5)
    ui.forMe = W.List(ui_forMeCard, 52, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(30, 30)
        row.icon:SetPoint("TOPLEFT", 8, -6)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
        row.name:SetPoint("RIGHT", -8, 0)
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
        row.sub:SetPoint("RIGHT", -190, 0)
        row.take = W.Button(row, "", "primary", function()
            local o = row.item
            if not o then return end
            if o.status == "taken" and o.crafter == ns.Transport.MyKey() then O.Answer(o.key, "done")
            elseif not o.status then O.Answer(o.key, "taken") end
        end)
        row.take:SetSize(100, 22)
        row.take:SetPoint("BOTTOMRIGHT", -8, 6)
        row.ws = W.Button(row, L["Whisper"], "ghost", function() if row.item then whisper(row.item.by) end end)
        row.ws:SetSize(76, 22)
        row.ws:SetPoint("RIGHT", row.take, "LEFT", -6, 0)
    end, function(row, o)
        row.icon:SetTexture(itemIcon(o))
        row.name:SetText(string.format("%s  x%d", ns.Crafting.RecipeName(o.recipe), o.qty))
        row.sub:SetText(string.format(L["for %s, %s"], o.byName, W.Ago(o.at)) .. "  " .. statusText(o)
            .. (o.note and ("\n" .. Theme.Hex("goldPale", o.note)) or ""))
        local me = ns.Transport.MyKey()
        local mineTaken = o.status == "taken" and o.crafter == me
        row.take:SetShown(not o.status or mineTaken)
        row.take.label:SetText(mineTaken and L["Done"] or L["I'll make it"])
    end)
    ui_forMeCard:SetPoint("TOPLEFT", h1, "BOTTOMLEFT", 0, -8)
    ui_forMeCard:SetPoint("BOTTOMRIGHT")
    ui.forMe:SetPoint("TOPLEFT", 8, -8)
    ui.forMe:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.noneForMe = W.Text(half, "body", "inkMuted", "CENTER")
    ui.noneForMe:SetPoint("CENTER", ui.forMe, "CENTER")
    W.FitWidth(ui.noneForMe, 300)
    ui.noneForMe:SetWordWrap(true)
    ui.noneForMe:SetText(L["No order for a recipe you know."])

    local right = W.Panel(page, "surfaceRaised")
    right:SetPoint("TOPRIGHT", -8, -4)
    right:SetPoint("BOTTOMRIGHT", -8, 8)
    right:SetPoint("LEFT", page, "CENTER", 6, 0)
    local h2 = W.Text(right, "heading", "gold")
    h2:SetPoint("TOPLEFT", 12, -12)
    h2:SetText(L["My orders"])
    local hint = W.Text(right, "small", "inkMuted")
    hint:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -4)
    hint:SetPoint("RIGHT", -12, 0)
    hint:SetWordWrap(true)
    hint:SetText(L["To order: Guild > Guild recipes, pick the item, click Order."])
    ui.mine = W.List(right, 52, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(30, 30)
        row.icon:SetPoint("TOPLEFT", 4, -6)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
        row.name:SetPoint("RIGHT", -100, 0)
        row.sub = W.Text(row, "small")
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
        row.sub:SetPoint("RIGHT", -100, 0)
        row.minus = W.Button(row, "-", "ghost", function()
            if row.item then O.SetQty(row.item.n, row.item.qty - 1) end
        end)
        row.minus:SetSize(22, 20)
        row.minus:SetPoint("TOPRIGHT", -52, -6)
        row.plus = W.Button(row, "+", "ghost", function()
            if row.item then O.SetQty(row.item.n, row.item.qty + 1) end
        end)
        row.plus:SetSize(22, 20)
        row.plus:SetPoint("LEFT", row.minus, "RIGHT", 4, 0)
        row.close = W.Button(row, "", "ghost", function()
            if row.item then O.Close(row.item.n) end
        end)
        row.close:SetSize(96, 20)
        row.close:SetPoint("BOTTOMRIGHT", -4, 4)
    end, function(row, o)
        row.icon:SetTexture(itemIcon(o))
        row.name:SetText(string.format("%s  x%d", ns.Crafting.RecipeName(o.recipe), o.qty))
        row.sub:SetText(statusText(o))
        row.minus:SetShown(not o.status)
        row.plus:SetShown(not o.status)
        row.close.label:SetText(o.status == "done" and L["Received"] or L["Cancel"])
    end)
    ui.mine:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -10)
    ui.mine:SetPoint("BOTTOMRIGHT", -12, 12)
    ui.noneMine = W.Text(right, "body", "inkMuted", "CENTER")
    ui.noneMine:SetPoint("CENTER", ui.mine, "CENTER")
    ui.noneMine:SetText(L["No order."])

    ns.Bus.On("Orders.Changed", function() if ns.Window.Current() == "guild/orders" then fill() end end)
end

ns.Window.AddPage({ section = "guild", key = "orders", title = "Orders", order = 32, group = "Craft", build = build, show = fill })
