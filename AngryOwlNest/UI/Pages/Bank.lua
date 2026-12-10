----------------------------------------------------------------------
-- Angry Owl Nest - Economy > Guild bank
-- Left: everything the guild owns (guild bank + banker characters), with a
-- search; each row says how many and where. Right: the open farm goals
-- compared with the stock, then where the counts come from and how old
-- they are. Nothing to type: the counts arrive on their own (Modules/Bank.lua).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local Bank = ns.Bank

local SIDE_W = 330
local ui = {}

local function itemInfo(id)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, quality, icon
    if get then
        local n, _, q, _, _, _, _, _, _, i = get(id)
        name, quality, icon = n, q, i
    end
    if not icon and C_Item and C_Item.GetItemIconByID then
        local ok, tex = pcall(C_Item.GetItemIconByID, id)
        if ok then icon = tex end
    end
    return name or ("item:" .. id), quality, icon or 134400
end

local function placesText(e)
    local parts = {}
    for k, p in ipairs(e.places) do
        if k > 3 then
            parts[#parts + 1] = string.format("+%d", #e.places - 3)
            break
        end
        parts[#parts + 1] = string.format("%s %d", p.where, p.count)
    end
    return table.concat(parts, "  -  ")
end

local function fill()
    local items = Bank.Search(ui.search:GetText())
    ui.list:SetItems(items)
    local sources = Bank.Sources()
    ui.none:SetShown(#Bank.Items() == 0)
    local g = Bank.Gold()
    local money = ns.Economy.Money
    ui.gold:SetText(string.format(L["Guild bank: %s   Bankers: %s"],
        g.bank and money(g.bank) or Theme.Hex("muted", L["not seen yet"]), money(g.bankers)))
    ui.goals:SetItems(Bank.Goals())
    ui.noGoals:SetShown(#Bank.Goals() == 0)
    local lines = {}
    for _, s in ipairs(sources) do
        lines[#lines + 1] = string.format("%s  %s", s.where, Theme.Hex("muted", W.Ago(s.at) ..
            (s.kind == "gbank" and (", " .. ((ns.Players.CharInfo(s.by) or {}).name or s.by)) or "")))
    end
    if #lines == 0 then lines[1] = Theme.Hex("muted", L["None yet."]) end
    if Bank.IAmBanker() then
        lines[#lines + 1] = Theme.Hex("goldPale", L["This character is a guild banker: its bags and bank are shared."])
    end
    ui.sources:SetText(table.concat(lines, "\n"))
end

local function build(page)
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -4)
    left:SetPoint("BOTTOMRIGHT", -(SIDE_W + 20), 8)
    ui.gold = W.Text(left, "heading", "gold")
    ui.gold:SetPoint("TOPLEFT", 0, -4)
    ui.search = W.Input(left, L["Search an item"], 200)
    ui.search:SetPoint("TOPRIGHT")
    ui.search:HookScript("OnTextChanged", function() fill() end)
    ui.list = W.List(left, 40, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(28, 28)
        row.icon:SetPoint("LEFT", 6, 0)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 0)
        row.name:SetPoint("RIGHT", -80, 0)
        row.where = W.Text(row, "small", "inkMuted")
        row.where:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 0)
        row.where:SetPoint("RIGHT", -80, 0)
        row.total = W.Text(row, "title", "gold", "RIGHT")
        row.total:SetPoint("RIGHT", -10, 0)
        row:SetScript("OnEnter", function(self)
            self.bg:SetAlpha(0.5)
            if GameTooltip.SetItemByID then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetItemByID(self.item.item)
                GameTooltip:AddLine(" ")
                for _, p in ipairs(self.item.places) do
                    GameTooltip:AddDoubleLine(p.where .. "  " .. Theme.Hex("muted", W.Ago(p.at)), tostring(p.count),
                        1, 1, 1, 1, 1, 1)
                end
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function(self)
            self.bg:SetAlpha(0)
            GameTooltip:Hide()
        end)
    end, function(row, e)
        local name, quality, icon = itemInfo(e.item)
        row.icon:SetTexture(icon)
        row.name:SetText(name)
        row.name:SetTextColor(Theme.QualityColor(quality))
        row.where:SetText(placesText(e))
        row.total:SetText(tostring(e.total))
    end)
    ui.list:SetPoint("TOPLEFT", 0, -34)
    ui.list:SetPoint("BOTTOMRIGHT")
    ui.none = W.Text(left, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("CENTER", ui.list, "CENTER")
    ui.none:SetWidth(400)
    ui.none:SetWordWrap(true)
    ui.none:SetText(L["Nothing seen yet. It fills itself: when anyone opens the guild bank, and from the banker characters officers name in Guild > Officers."])

    local panel = W.Panel(page, "surfaceRaised")
    panel:SetPoint("TOPRIGHT", -8, -4)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    panel:SetWidth(SIDE_W)
    local h = W.Text(panel, "heading", "gold")
    h:SetPoint("TOPLEFT", 12, -12)
    h:SetText(L["Farm goals and stock"])
    ui.goals = W.List(panel, 30, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
        row.icon:SetPoint("LEFT")
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.name:SetPoint("RIGHT", -110, 0)
        row.n = W.Text(row, "small", "ink", "RIGHT")
        row.n:SetPoint("RIGHT")
        row.n:SetWidth(108)
    end, function(row, x)
        local name, _, icon = itemInfo(x.goal.item)
        row.icon:SetTexture(icon)
        row.name:SetText(name)
        row.n:SetText(string.format("%d / %d", x.stock, x.goal.want)
            .. (x.missing > 0 and Theme.Hex("danger", string.format("  -%d", x.missing)) or Theme.Hex("success", "  ok")))
    end)
    ui.goals:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8)
    ui.goals:SetPoint("RIGHT", -12, 0)
    ui.goals:SetHeight(230)
    ui.noGoals = W.Text(panel, "small", "inkMuted")
    ui.noGoals:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8)
    ui.noGoals:SetText(L["No open farm goal."])
    local h2 = W.Text(panel, "heading", "gold")
    h2:SetPoint("TOPLEFT", ui.goals, "BOTTOMLEFT", 0, -12)
    h2:SetText(L["Where the counts come from"])
    ui.sources = W.Text(panel, "small", "ink")
    ui.sources:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -6)
    ui.sources:SetPoint("RIGHT", -12, 0)
    ui.sources:SetWordWrap(true)
    ui.sources:SetJustifyV("TOP")

    ns.Bus.On("Bank.Changed", function()
        if ns.Window.Current() == "economy/bank" then fill() end
    end)
end

ns.Window.AddPage({ section = "economy", key = "bank", title = "Guild bank", order = 20, build = build, show = fill })
