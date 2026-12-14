----------------------------------------------------------------------
-- Angry Owl Nest - Officers > Access (D84, Kawa 2026-12-14), officers only.
-- Revoke a player's access: every guild add-on then ignores them (records,
-- sign-ups, friend requests) and their own add-on shows "Access removed".
-- Players an officer put on the banlist are revoked too, until the report
-- is cleared. Restore gives access back. For a real removal, remove them
-- from the guild: the add-on cannot stop a modified copy from reading.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local R = ns.Rules

local ui = {}

local function fill()
    if not ui.list then return end
    ui.list:SetItems(R.RevokedList())
    ui.none:SetShown(#R.RevokedList() == 0)
end

local function build(page)
    local card = CreateFrame("Frame", nil, page)
    W.Box(card, "glass", "lineGold", "md")
    card:SetPoint("TOPLEFT", 16, -8)
    card:SetPoint("RIGHT", -16, 0)
    card:SetHeight(118)
    local h = W.Text(card, "heading", "gold")
    h:SetPoint("TOPLEFT", 12, -10)
    h:SetText(L["REVOKE ACCESS"])
    local t = W.Text(card, "small", "ink")
    t:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6)
    t:SetPoint("RIGHT", -12, 0)
    t:SetJustifyH("LEFT")
    t:SetWordWrap(true)
    t:SetText(L["Every guild add-on ignores a revoked player: no sync, no events, no sign-ups. Their add-on shows "
        .. "\"Access removed\". Players an officer put on the banlist are revoked too, until the report is cleared. "
        .. "Officers cannot be revoked. To remove someone for good, remove them from the guild."])
    ui.name = W.Input(card, L["Character name, e.g. Bob Doe"], 260)
    ui.name:SetPoint("BOTTOMLEFT", 12, 12)
    ui.go = W.Button(card, L["Revoke access"], "primary", function()
        local ok, err = R.Revoke(ui.name:GetText(), true)
        if ok then ui.name:SetText(""); ui.status:SetText(Theme.Hex("success", L["Access revoked."]))
        else ui.status:SetText(Theme.Hex("danger", L[err or "Invalid value."])) end
        fill()
    end)
    ui.go:SetSize(150, 26)
    ui.go:SetPoint("LEFT", ui.name, "RIGHT", 8, 0)
    ui.status = W.Text(card, "small")
    ui.status:SetPoint("LEFT", ui.go, "RIGHT", 10, 0)

    local lh = W.Text(page, "heading", "gold")
    lh:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 2, -14)
    lh:SetText(L["REVOKED PLAYERS"])
    local ui_listCard = W.Card(page)          -- the list sits in a card (docs/UI.md 5)
    ui.list = W.List(ui_listCard, 34, function(row)
        row.bg = W.Box(row, "glass", "line", "md")
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", 12, 0)
        row.why = W.Text(row, "small", "inkMuted")
        row.why:SetPoint("LEFT", row.name, "RIGHT", 12, 0)
        row.restore = W.Button(row, L["Restore"], "ghost", function()
            local it = row.item
            if not it then return end
            local ok, err = R.Revoke(it.key, false)
            if not ok and err then ns.Print(L[err]) end
            fill()
        end)
        row.restore:SetSize(110, 24)
        row.restore:SetPoint("RIGHT", -8, 0)
    end, function(row, it)
        local info = ns.Players.CharInfo(it.key)
        row.name:SetText(Theme.ClassText(info and info.class, (info and info.name) or it.key))
        row.why:SetText(it.why == "banlist" and L["on the banlist (clear the report to restore)"] or L["revoked by an officer"])
        row.restore:SetShown(it.why ~= "banlist")
    end)
    ui_listCard:SetPoint("TOPLEFT", lh, "BOTTOMLEFT", -2, -8)
    ui_listCard:SetPoint("BOTTOMRIGHT", -16, 8)
    ui.list:SetPoint("TOPLEFT", 8, -8)
    ui.list:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.none = W.Text(page, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("CENTER", ui.list, "CENTER")
    ui.none:SetText(L["Nobody is revoked."])
    ns.Bus.On("Replica.Changed", function(_, kind)
        if (kind == "rules" or kind == "ban" or kind == "banmod") and ns.Window.Current() == "officers/access" then fill() end
    end)
end

ns.Window.AddPage({ section = "officers", key = "access", title = "Access", order = 40,
    visible = function() return R.CanEdit() end, build = build, show = fill })
