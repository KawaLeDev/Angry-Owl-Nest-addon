----------------------------------------------------------------------
-- Angry Owl Nest - Guild > Guild bank
-- Left: everything the guild owns (guild bank + banker characters), with a
-- search, in a gold card: 1 to 3 columns of icon + name + count (Kawa
-- 2026-12-14: more items without scrolling); where they are in the tooltip. Right: the open farm goals
-- compared with the stock, then where the counts come from and how old
-- they are. Nothing to type: the counts arrive on their own (Modules/Bank.lua).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local Bank = ns.Bank

local SIDE_W = 330
local ui = {}

local CELL_W = 250      -- one item: icon, name, count
local function itemInfo(id)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, quality, icon, link
    if get then
        local n, l, q, _, _, _, _, _, _, i = get(id)
        name, link, quality, icon = n, l, q, i
    end
    if not icon and C_Item and C_Item.GetItemIconByID then
        local ok, tex = pcall(C_Item.GetItemIconByID, id)
        if ok then icon = tex end
    end
    return name or ("item:" .. id), quality, icon or 134400, link
end

-- The items in rows of `cols` cells.
local function rowsOf(items, cols)
    local rows = {}
    for i, e in ipairs(items) do
        local r = math.floor((i - 1) / cols) + 1
        rows[r] = rows[r] or { cells = {} }
        rows[r].cells[#rows[r].cells + 1] = e
    end
    return rows
end
local function columns()
    local w = ui.list and ui.list:GetWidth() or 0
    return math.max(1, math.min(3, math.floor((w > 0 and w or CELL_W) / CELL_W)))
end

local function fill()
    local items = Bank.Search(ui.search:GetText())
    ui.cols = columns()
    ui.list:SetItems(rowsOf(items, ui.cols))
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
    -- The items, in one gold card (docs/UI.md 5).
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -4)
    left:SetPoint("BOTTOMRIGHT", -(SIDE_W + 20), 8)
    W.Box(left, "glass", "lineGold", "md")
    ui.gold = W.Text(left, "heading", "gold")
    ui.gold:SetPoint("TOPLEFT", 12, -14)
    ui.search = W.Input(left, L["Search an item"], 200)
    ui.search:SetPoint("TOPRIGHT", -12, -8)
    ui.search:HookScript("OnTextChanged", function() fill() end)
    local function cell(row, k)
        local c = CreateFrame("Button", nil, row)
        c.bg = W.Surface(c, "surfaceRaised", "md")
        c.bg:SetAlpha(0)
        c.icon = c:CreateTexture(nil, "ARTWORK")
        c.icon:SetSize(24, 24)
        c.icon:SetPoint("LEFT", 4, 0)
        c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        c.total = W.Text(c, "heading", "gold", "RIGHT")
        c.total:SetPoint("RIGHT", -8, 0)
        c.name = W.Text(c, "body")
        c.name:SetPoint("LEFT", c.icon, "RIGHT", 8, 0)
        c.name:SetPoint("RIGHT", c.total, "LEFT", -6, 0)
        c.name:SetJustifyH("LEFT")
        c.name:SetWordWrap(false)
        c:SetScript("OnEnter", function(self)
            if not self.e then return end
            self.bg:SetAlpha(0.5)
            if GameTooltip.SetItemByID then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetItemByID(self.e.item)
                GameTooltip:AddLine(" ")
                for _, p in ipairs(self.e.places) do
                    GameTooltip:AddDoubleLine(p.where .. "  " .. Theme.Hex("muted", W.Ago(p.at)), tostring(p.count),
                        1, 1, 1, 1, 1, 1)
                end
                GameTooltip:AddLine(Theme.Hex("muted", L["Shift-click: link in chat"]))
                GameTooltip:Show()
            end
        end)
        c:SetScript("OnLeave", function(self)
            self.bg:SetAlpha(0)
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
        -- A game link (docs: items are hyperlinks): shift-click puts it in chat.
        c:SetScript("OnClick", function(self)
            if not (self.e and IsShiftKeyDown and IsShiftKeyDown()) then return end
            local _, _, _, link = itemInfo(self.e.item)
            if link and not (ChatEdit_InsertLink and ChatEdit_InsertLink(link)) and ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
        end)
        row.cells[k] = c
        return c
    end
    ui.list = W.List(left, 34, function(row)
        row.cells = {}
        for k = 1, 3 do cell(row, k) end
    end, function(row, r)
        local n = ui.cols or 1
        local w = (row:GetWidth() or 0) > 0 and row:GetWidth() / n or CELL_W
        for k, c in ipairs(row.cells) do
            local e = k <= n and r.cells[k] or nil
            c.e = e
            if e then
                c:ClearAllPoints()
                c:SetPoint("TOPLEFT", (k - 1) * w, 0)
                c:SetSize(w - 6, 32)
                local name, quality, icon = itemInfo(e.item)
                c.icon:SetTexture(icon)
                c.name:SetText(name)
                c.name:SetTextColor(Theme.QualityColor(quality))
                c.total:SetText(tostring(e.total))
                c:Show()
            else
                c:Hide()
            end
        end
    end)
    ui.list:SetPoint("TOPLEFT", 12, -44)
    ui.list:SetPoint("BOTTOMRIGHT", -8, 10)
    ui.list:HookScript("OnSizeChanged", function()
        if ui.cols ~= columns() then ns.Coalesce("bank.cols", 0.1, fill) end
    end)
    ui.none = W.Text(left, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("CENTER", ui.list, "CENTER")
    W.FitWidth(ui.none, 400)
    ui.none:SetWordWrap(true)
    ui.none:SetText(L["Nothing seen yet. It fills itself: when anyone opens the guild bank, and from the banker characters officers name in Officers > Officer tools."])

    local panel = CreateFrame("Frame", nil, page)
    W.Box(panel, "glass", "lineGold", "md")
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
        if ns.Window.Current() == "guild/bank" then fill() end
    end)
end

ns.Window.AddPage({ section = "guild", key = "bank", title = "Bank", order = 35, group = "Craft", parked = true,  -- D87
    build = build, show = fill })
