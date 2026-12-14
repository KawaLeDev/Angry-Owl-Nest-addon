----------------------------------------------------------------------
-- Angry Owl Nest - PvP > PvP roster (Kawa, 2026-12-12)
-- The guild's characters tagged PvP by their owner (User > My characters >
-- Tags). Only the tagged characters, not every alt of the player. Online
-- first. Click a character: it opens in Guild > Roster.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L

local ui = {}

local function className(class)
    return (LOCALIZED_CLASS_NAMES_MALE and class and LOCALIZED_CLASS_NAMES_MALE[class]) or class or "?"
end

local function fill()
    local list = ns.Players.TaggedChars("pvp")
    local online = 0
    for _, c in ipairs(list) do if c.online then online = online + 1 end end
    ui.list:SetItems(list)
    ui.count:SetText(string.format(L["%d characters, %d online"], #list, online))
    ui.none:SetShown(#list == 0)
end

local function build(page)
    local head = W.Text(page, "heading", "gold")
    head:SetPoint("TOPLEFT", 16, -8)
    head:SetText(L["The guild's characters tagged PvP. Click one to open it in the roster."])
    local tag = W.Button(page, L["Tag my characters"], "ghost", function()
        ns.Window.Show("character", "mine")
    end)
    tag:SetSize(160, 26)
    tag:SetPoint("TOPRIGHT", -16, -4)
    ui.count = W.Text(page, "label", "inkMuted")
    ui.count:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -6)

    ui.list = W.List(page, 40, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0.6)
        row.icon = W.ClassIcon(row, 24)
        row.icon:SetPoint("LEFT", 10, 0)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 2)
        row.name:SetPoint("RIGHT", -220, 0)
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, -2)
        row.sub:SetPoint("RIGHT", -220, 0)
        row.where = W.Text(row, "small", "inkMuted", "RIGHT")
        row.where:SetPoint("RIGHT", -28, 0)
        row.where:SetWidth(190)
        row.dot = row:CreateTexture(nil, "ARTWORK")
        row.dot:SetTexture(Theme.WHITE)
        row.dot:SetSize(6, 6)
        row.dot:SetPoint("RIGHT", -12, 0)
        row:SetScript("OnEnter", function(self) self.bg:SetAlpha(1) end)
        row:SetScript("OnLeave", function(self) self.bg:SetAlpha(0.6) end)
        row:SetScript("OnClick", function(self)
            if self.item then ns.Window.Show("guild", "roster", { char = self.item.key }) end
        end)
    end, function(row, c)
        row.icon:SetClass(c.class)
        row.name:SetText(Theme.ClassText(c.class, c.name or c.key))
        local sub = string.format(L["Level %d %s"], c.level or 0, className(c.class))
        if c.il then sub = sub .. "  -  " .. string.format(L["item level %d"], c.il) end
        if c.alt then sub = sub .. "  -  " .. string.format(L["alt of %s"], c.alt) end
        row.sub:SetText(sub)
        row.where:SetText(c.online and (c.zone or L["online"]) or "")
        row.dot:SetVertexColor(Theme.Color(c.online and "success" or "line"))
    end)
    ui.list:SetPoint("TOPLEFT", 16, -52)
    ui.list:SetPoint("BOTTOMRIGHT", -16, 12)
    ui.none = W.Text(page, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("CENTER")
    W.FitWidth(ui.none, 420)
    ui.none:SetWordWrap(true)
    ui.none:SetText(L["No PvP character yet. Tag yours in User > My characters > Tags (PvP), and they show up here for the whole guild."])
    ns.Bus.On("Players.Changed", function() if ns.Window.Current() == "pvp/roster" then fill() end end)
end

ns.Window.AddPage({ section = "pvp", key = "roster", title = "PvP roster", order = 10, parked = true,  -- D87
    build = build, show = fill })
