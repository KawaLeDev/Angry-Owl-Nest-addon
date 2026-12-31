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
local OrdersView = {}
ns.OrdersView = OrdersView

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
    W.OpenChat("/w " .. ns.Guild.WhisperName(key) .. " ")
end

-- What an order row names: the crafted item, or the enchant's spell.
local function ordered(row)
    local o = row.item
    if o then return (o.item or 0) > 0 and o.item or nil, o.recipe, ns.Crafting.RecipeName(o.recipe) end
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
        W.GameLink(row, ordered)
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
        W.GameLink(row, ordered)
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

----------------------------------------------------------------------
-- "Your craft is needed" (D126, Kawa 2026-12-23): over the whole window, like the
-- guild news, the first time the Nest opens after an order I can make.
----------------------------------------------------------------------
-- What is ordered, as an in-game link (an enchant has no item: its spell).
local function link(o)
    local name = ns.Crafting.RecipeName(o.recipe)
    return (o.item or 0) > 0 and W.ItemLink(o.item, name) or W.SpellLink(o.recipe, name)
end
local function count(o) return o.qty > 1 and ("  x" .. o.qty) or "" end

local cover
local function fillCover()
    -- The orders it opened with: one I take stays, one that was closed goes.
    local items = {}
    for _, o0 in ipairs(cover.orders) do
        local o = O.Get(o0.key)
        if o and o.at == o0.at then items[#items + 1] = o end
    end
    cover.list:SetItems(items)
    if #items == 0 then cover:Hide() end
end
local function buildCover(win)
    local f = W.Cover(win, L["CRAFTING ORDERS"], function() O.MarkSeen(cover.orders) end)
    f.title:SetText(L["Your craft is needed"])
    f.intro = W.Text(f, "reading", "ink", "CENTER")
    f.intro:SetPoint("TOP", f.rule, "BOTTOM", 0, -14)
    f.intro:SetPoint("LEFT", 60, 0)
    f.intro:SetPoint("RIGHT", -60, 0)
    f.intro:SetWordWrap(true)
    local c = W.Card(f)
    c:SetPoint("TOP", f.intro, "BOTTOM", 0, -14)
    c:SetPoint("BOTTOM", f.close, "TOP", 0, 16)
    c:SetWidth(640)
    f.list = W.List(c, 56, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(36, 36)
        row.icon:SetPoint("LEFT", 6, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -1)
        row.name:SetPoint("RIGHT", -210, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
        row.sub:SetPoint("RIGHT", -210, 0)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        row.take = W.Button(row, L["I'll make it"], "primary", function()
            if row.item and not row.item.status then O.Answer(row.item.key, "taken") end
        end)
        row.take:SetSize(100, 24)
        row.take:SetPoint("RIGHT", -8, 0)
        row.ws = W.Button(row, L["Whisper"], "ghost", function() if row.item then whisper(row.item.by) end end)
        row.ws:SetSize(80, 24)
        row.ws:SetPoint("RIGHT", row.take, "LEFT", -6, 0)
        row.ws.tooltip = L["Opens a whisper to them. Nothing is sent until you write it."]
        W.EnableLinks(row)
    end, function(row, o)
        row.icon:SetTexture(itemIcon(o))
        row.name:SetText(Theme.Hex("goldPale", o.byName) .. "  " .. link(o) .. count(o))
        row.sub:SetText(W.Ago(o.at) .. (o.status and ("  " .. statusText(o)) or "")
            .. (o.note and (Theme.Hex("goldPale", "  " .. o.note)) or ""))
        row.take:SetShown(not o.status)
    end)
    f.list:SetPoint("TOPLEFT", 8, -8)
    f.list:SetPoint("BOTTOMRIGHT", -8, 8)
    ns.Bus.On("Orders.Changed", function() if cover and cover:IsShown() then fillCover() end end)
    return f
end

-- The window just opened, or the guild news was closed.
function OrdersView.Check(win)
    local list = O.News()
    if not list then
        if cover then cover:Hide() end
        return false
    end
    cover = cover or buildCover(win)
    cover.orders = list
    cover.intro:SetText(#list == 1 and L["A guildmate needs something you can make. Get in touch with them."]
        or string.format(L["%d orders wait for something you can make. Get in touch with them."], #list))
    cover:Show()
    fillCover()
    return true
end
function OrdersView.Hide() if cover then cover:Hide() end end
function OrdersView.Covering() return cover ~= nil and cover:IsShown() end

----------------------------------------------------------------------
-- My agenda > MY ORDERS (D126): what I ordered and what I can make, side by side.
----------------------------------------------------------------------
local CARD_ROW, CARD_MAX = 24, 4
function OrdersView.Card(parent, width)
    local c = W.Card(parent)
    c:SetSize(width, 100)
    local head = W.Text(c, "heading", "gold")
    head:SetPoint("TOPLEFT", 12, -12)
    head:SetText(string.upper(L["My orders"]))
    local open = function() ns.Window.Show("guild", "orders") end
    local all = W.Button(c, L["Orders"], "ghost", open)
    all:SetSize(110, 22)
    all:SetPoint("TOPRIGHT", -12, -8)
    local half = math.floor((width - 36) / 2)
    local function column(x, title, none)
        local col = { rows = {} }
        local t = W.Text(c, "label", "goldPale")
        t:SetPoint("TOPLEFT", x, -38)
        t:SetText(title)
        col.none = W.Text(c, "small", "inkMuted")
        col.none:SetPoint("TOPLEFT", x, -58)
        col.none:SetWidth(half)
        col.none:SetJustifyH("LEFT")
        col.none:SetText(none)
        function col.fit(x2, w)
            t:SetPoint("TOPLEFT", x2, -38)
            col.none:SetPoint("TOPLEFT", x2, -58)
            col.none:SetWidth(w)
            for i, r in ipairs(col.rows) do
                r:SetWidth(w)
                r:SetPoint("TOPLEFT", x2, -(54 + (i - 1) * CARD_ROW))
            end
        end
        for i = 1, CARD_MAX do
            local r = CreateFrame("Button", nil, c)
            r:SetSize(half, CARD_ROW - 2)
            r:SetPoint("TOPLEFT", x, -(54 + (i - 1) * CARD_ROW))
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(18, 18)
            r.icon:SetPoint("LEFT", 0, 0)
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.text = W.Text(r, "body", "ink")
            r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
            r.text:SetPoint("RIGHT", -4, 0)
            r.text:SetJustifyH("LEFT")
            r.text:SetWordWrap(false)
            r:SetScript("OnClick", W.Safe(open))
            W.EnableLinks(r)
            col.rows[i] = r
        end
        -- Returns how many lines it takes.
        function col.fill(list, side)
            col.none:SetShown(#list == 0)
            for i, r in ipairs(col.rows) do
                local o = list[i]
                r:SetShown(o ~= nil)
                if o then
                    local more = i == CARD_MAX and #list > CARD_MAX
                    r.icon:SetShown(not more)
                    if more then r.text:SetText(Theme.Hex("muted", string.format(L["and %d more"], #list - CARD_MAX + 1)))
                    else
                        r.icon:SetTexture(itemIcon(o))
                        r.text:SetText(link(o) .. count(o) .. "  " .. side(o))
                    end
                end
            end
            return math.max(1, math.min(CARD_MAX, #list))
        end
        return col
    end
    local mine = column(12, L["I ORDERED"], L["Nothing. Order an item in Guild recipes."])
    local make = column(24 + half, L["I CAN MAKE"], L["No order for a recipe you know."])
    function c:Fit(w)
        self:SetWidth(w)
        local h = math.floor((w - 36) / 2)
        mine.fit(12, h)
        make.fit(24 + h, h)
    end
    function c:Fill()
        -- What still needs me: waiting for a crafter, or taken by me.
        local todo, me = {}, ns.Transport.MyKey()
        for _, o in ipairs(O.ForMe()) do
            if not o.status or (o.status == "taken" and o.crafter == me) then todo[#todo + 1] = o end
        end
        local n = math.max(mine.fill(O.Mine(), statusText), make.fill(todo, function(o)
            return Theme.Hex("muted", string.format(L["for %s"], o.byName)) .. (o.status and ("  " .. Theme.Hex("gold", L["you make it"])) or "")
        end))
        c:SetHeight(54 + n * CARD_ROW + 10)
    end
    return c
end

ns.Window.AddPage({ section = "guild", key = "orders", title = "Orders", order = 32, group = "Craft", build = build, show = fill })
