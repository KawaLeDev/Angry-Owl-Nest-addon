----------------------------------------------------------------------
-- Angry Owl Nest - Economy section
--   My economy    this account's player: cooldowns and their income
--   Guild bank    UI/Pages/Bank.lua (guild points: Points > Guild points)
--   Prices        prices typed by hand (Auctionator or TSM otherwise)
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local ui = {}

-- Gold typed as "12.5" or "12,5" -> copper.
local function parseGold(text)
    text = (text or ""):gsub(",", "."):gsub("%s", "")
    local n = tonumber(text)
    if not n or n < 0 or n > 1e7 then return nil end
    return math.floor(n * 10000 + 0.5)
end

local function priceItems()
    local set, out = {}, {}
    for _, d in pairs(ns.CooldownData) do
        for id in pairs(d.makes) do set[id] = true end
        for id in pairs(d.uses) do set[id] = true end
    end
    for id in pairs(set) do out[#out + 1] = id end
    table.sort(out)
    return out
end

local SOURCE = { auctionator = "Auctionator", tsm = "TSM", manual = "manual", cache = "cache" }

local function buildPrices(page)
    -- Prices
    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPLEFT", 20, -12)
    right:SetPoint("BOTTOMRIGHT", -20, 16)
    local h4 = W.Text(right, "heading", "gold")
    h4:SetPoint("TOPLEFT")
    h4:SetText(L["Prices"])
    local p = W.Text(right, "small", "inkMuted")
    p:SetPoint("TOPLEFT", h4, "BOTTOMLEFT", 0, -6)
    p:SetPoint("RIGHT")
    p:SetWordWrap(true)
    p:SetText(L["Auctionator or TSM prices are used when installed. A price typed here (in gold) and saved takes over; save an empty box to go back."])
    local list = W.List(right, 30, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
        row.icon:SetPoint("LEFT", 0, 0)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.name:SetWidth(170)
        row.price = W.Text(row, "small", "inkMuted")
        row.price:SetPoint("LEFT", 210, 0)
        row.price:SetWidth(130)
        -- A typed price is saved by its Save button (Enter does the same), D64.
        row.input = W.Input(row, L["gold"], 80)
        local function save()
            local box = row.input
            local text = box:GetText() or ""
            local ok
            if text == "" then ok = ns.Economy.SetPrice(row.item, nil)
            else
                local copper = parseGold(text)
                ok = copper and ns.Economy.SetPrice(row.item, copper)
            end
            box:ClearFocus()
            if not ok then row.save:Confirm(L["Invalid"]); return end
            box:SetText("")
            row.save:Confirm()
            ui.prices:Refresh()
        end
        row.save = W.Button(row, L["Save"], "ghost", save)
        row.save:SetSize(64, 22)
        row.save:SetPoint("RIGHT", -4, 0)
        row.input:SetPoint("RIGHT", row.save, "LEFT", -6, 0)
        row.input:SetScript("OnEnterPressed", save)
    end, function(row, id)
        local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local name, quality, icon
        if get then
            local n, _, q, _, _, _, _, _, _, i = get(id)
            name, quality, icon = n, q, i
        end
        row.icon:SetTexture(icon or 134400)
        row.name:SetText(name or ("item:" .. id))
        row.name:SetTextColor(Theme.QualityColor(quality))
        local price, src, t = ns.Economy.Price(id)
        row.price:SetText(price and (ns.Economy.Money(price) .. "  " .. Theme.Hex("muted",
            (L[SOURCE[src] or src]) .. ", " .. W.Ago(t))) or Theme.Hex("danger", L["unknown"]))
    end)
    list:SetPoint("TOPLEFT", p, "BOTTOMLEFT", 0, -12)
    list:SetPoint("BOTTOMRIGHT")
    ui.prices = list
end

local function showPrices()
    ui.prices:SetItems(priceItems())
end

local passive
ns.Window.AddPage({ section = "character", key = "passive", title = "My economy", order = 15, parked = true,  -- D87
    build = function(f) passive = ns.PlayerView.Create(f, { mine = true, tabs = { "economy" } }) end,
    show = function(_, args) passive.Show(args) end })
ns.Window.AddPage({ section = "crafting", key = "prices", title = "Prices", order = 40, parked = true,  -- D87: price add-ons do it
    build = buildPrices, show = showPrices })
