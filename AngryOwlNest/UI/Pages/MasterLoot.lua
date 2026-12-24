----------------------------------------------------------------------
-- Angry Owl Nest - Guild > Master loot (D80, redrawn by D139)
--
-- The master looter works in the loot window (UI/LootWindow.lua), which opens
-- by itself on a corpse. This page is for looking back:
-- Top:    who runs the loot, the event, Lock reserves, Open the loot window.
-- Left:   tonight's drops and who got them (a click opens the loot window on it).
-- Right:  the guild's loot history (kept 8 weeks), searchable by player
--         or item; officers change how long it is kept or clear it.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local ML = ns.MasterLoot

local I = "Interface\\Icons\\"
local st = { filter = "" }
local ui = {}

local function info(id) return ns.LootList.ItemInfo(id) end
local function coloredName(id) return ns.LootWindow.ItemName(id) end

local KIND_TEXT = { hr = "HR", sr = "SR", ms = "MS", os = "OS", free = "OS" }
local function kindText(k)
    if k == "hr" then return Theme.Hex("danger", "HR") end
    if k == "sr" then return Theme.Hex("goldBright", "SR") end
    return Theme.Hex("muted", L[KIND_TEXT[k] or "Free"])
end

local function itemRow(row)
    row.bg = W.Surface(row, "surfaceRaised", "md")
    row.bg:SetAlpha(0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(26, 26)
    row.icon:SetPoint("LEFT", 6, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.name = W.Text(row, "body")
    row.name:SetPoint("TOPLEFT", 40, -3)
    row.name:SetPoint("RIGHT", -8, 0)
    row.name:SetJustifyH("LEFT")
    row.sub = W.Text(row, "small", "inkMuted")
    row.sub:SetPoint("BOTTOMLEFT", 40, 3)
    row.sub:SetPoint("RIGHT", -8, 0)
    row.sub:SetJustifyH("LEFT")
    row:SetScript("OnEnter", function(self)
        local id = self.item and (self.item.id or self.item.item)
        if not id then return end
        self.bg:SetAlpha(0.5)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetItemByID then GameTooltip:SetItemByID(id) else GameTooltip:SetText(info(id)) end
        GameTooltip:AddLine(Theme.Hex("muted", L["Shift-click: link in chat"]))
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self)
        self.bg:SetAlpha(0)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
end

local function shiftLink(id)
    local _, _, _, link = info(id)
    if link and IsShiftKeyDown and IsShiftKeyDown() then
        if not (ChatEdit_InsertLink and ChatEdit_InsertLink(link)) and ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
        return true
    end
    return false
end

----------------------------------------------------------------------
-- Fill
----------------------------------------------------------------------
local function fill()
    if not ui.drops then return end
    local can = ML.CanRun()
    ui.open:SetShown(can)
    ui.example:SetShown(not can)
    local unit = ML.LooterUnit()
    local ev = ns.Reserves.Running()
    ui.state:SetText(can and Theme.Hex("success", unit and L["You are the master looter."] or L["You lead the group."])
        or Theme.Hex("muted", unit and L["The master looter hands out the loot. When a roll starts, a card shows on your screen."]
            or L["No master loot in your group. Group leader: set Master Looter in the loot options."]))
    local others = ML.OtherTools()
    if #others > 0 then
        ui.state:SetText(ui.state:GetText() .. "  " .. Theme.Hex("goldPale", string.format(
            L["%s is on too: announce each item with one tool only."], table.concat(others, ", "))))
    end
    local locked = ev and ns.Reserves.Locked(ev)
    ui.event:SetText(ev and (string.format(L["Event: %s"], ev.title)
        .. (locked and ("  -  " .. Theme.Hex("danger", L["reserves LOCKED"])) or ("  -  " .. Theme.Hex("muted", L["reserves open"]))))
        or Theme.Hex("muted", L["No event with reserves running: every item is a free roll."]))
    ui.lock:SetShown(ns.Events.CanEdit(ev))
    ui.lock.label:SetText(locked and L["Unlock reserves"] or L["Lock reserves"])
    -- Drops.
    local rows = {}
    local drops = ML.Drops()
    for i = #drops, 1, -1 do rows[#rows + 1] = drops[i] end
    ui.drops:SetItems(rows)
    ui.dropsEmpty:SetShown(#rows == 0)
    -- History.
    local f = ns.Util.Lower(st.filter or "")
    local hist = {}
    for _, e in ipairs(ML.History()) do
        local name = info(e.item)
        if f == "" or ns.Util.Lower(e.winner):find(f, 1, true) or ns.Util.Lower(name or ""):find(f, 1, true) then
            hist[#hist + 1] = e
        end
    end
    ui.hist:SetItems(hist)
    local set = ML.Settings()
    ui.histTitle:SetText(string.format(L["LOOT HISTORY (kept %d days)"], set.keep))
    local officer = ML.IsOfficer()
    ui.keep:SetShown(officer)
    ui.clear:SetShown(officer)
    ui.histCard:SetPoint("TOPLEFT", officer and ui.keep or ui.search, "BOTTOMLEFT", officer and 0 or -6, officer and -8 or -14)
end
ML._Fill = fill

----------------------------------------------------------------------
-- Build
----------------------------------------------------------------------
local function build(page)
    -- Top card: who runs the loot.
    local top = CreateFrame("Frame", nil, page)
    W.Box(top, "glass", "lineGold", "md")
    top:SetPoint("TOPLEFT", 8, -4)
    top:SetPoint("RIGHT", -8, 0)
    top:SetHeight(76)
    local crest = top:CreateTexture(nil, "ARTWORK")
    crest:SetSize(30, 30)
    crest:SetPoint("TOPLEFT", 10, -9)
    crest:SetTexture(I .. "INV_Misc_Bag_10_Black")
    crest:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ui.state = W.Text(top, "body")
    ui.state:SetPoint("TOPLEFT", 50, -8)
    ui.state:SetPoint("RIGHT", -10, 0)
    ui.state:SetJustifyH("LEFT")
    ui.event = W.Text(top, "small", "goldPale")
    ui.event:SetPoint("TOPLEFT", 50, -27)
    ui.event:SetPoint("RIGHT", -10, 0)
    ui.open = W.Button(top, L["Open the loot window"], "primary", function() ns.LootWindow.Open() end)
    ui.open:SetSize(170, 24)
    ui.open:SetPoint("BOTTOMLEFT", 50, 6)
    ui.open.tooltip = L["It opens by itself when you open a corpse as master looter. Also: /nest loot"]
    ui.example = W.Button(top, L["See an example"], "ghost", function() ns.LootWindow.Example() end)
    ui.example:SetSize(170, 24)
    ui.example:SetPoint("BOTTOMLEFT", 50, 6)
    ui.example.tooltip = L["The loot window and the roll card with invented rolls. Nothing is sent to anyone."]
    ui.lock = W.Button(top, L["Lock reserves"], "ghost", function()
        local ev = ns.Reserves.Running()
        if not ev then return end
        local ok, err = ns.Reserves.SetLock(ev.key, not ns.Reserves.Locked(ev))
        if not ok and err then ns.Print(L[err]) end
        fill()
    end)
    ui.lock:SetSize(140, 24)
    ui.lock:SetPoint("LEFT", ui.open, "RIGHT", 8, 0)
    ui.lock.tooltip = L["Nobody can change their reserves while locked. The first boss pull locks them too."]

    -- Left: tonight's drops.
    local left = W.Card(page)
    left:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -10)
    left:SetPoint("BOTTOM", page, "BOTTOM", 0, 8)
    left:SetWidth(320)
    local function resize(_, w)
        w = tonumber(w) or 0
        if w > 0 then left:SetWidth(math.max(280, math.min(420, math.floor(w * 0.38)))) end
    end
    page:HookScript("OnSizeChanged", resize)
    resize(page, page:GetWidth())
    local lt = W.Text(left, "heading", "gold")
    lt:SetPoint("TOPLEFT", 12, -10)
    lt:SetText(L["TONIGHT'S DROPS"])
    ui.dropsEmpty = W.Text(left, "small", "inkMuted")
    ui.dropsEmpty:SetPoint("TOPLEFT", 12, -36)
    ui.dropsEmpty:SetPoint("RIGHT", -12, 0)
    ui.dropsEmpty:SetWordWrap(true)
    ui.dropsEmpty:SetText(L["Nothing yet. Drops appear here when you open a corpse as master looter."])
    ui.drops = W.List(left, 34, function(row)
        itemRow(row)
        row:SetScript("OnClick", function(self)
            if not self.item or shiftLink(self.item.id) then return end
            ns.LootWindow.Open(self.item)
        end)
    end, function(row, d)
        local _, icon = info(d.id)
        row.icon:SetTexture(icon)
        row.name:SetText(coloredName(d.id))
        row.sub:SetText(ns.LootWindow.Badge(ML.Kind(d)) .. "  " .. ns.LootWindow.StateText(d))
        row.bg:SetAlpha(0)
    end)
    ui.drops:SetPoint("TOPLEFT", 8, -32)
    ui.drops:SetPoint("BOTTOMRIGHT", -8, 8)

    -- Right: loot history.
    ui.histTitle = W.Text(page, "heading", "gold")
    ui.histTitle:SetPoint("TOPLEFT", left, "TOPRIGHT", W.COL_GAP, -8)
    ui.search = W.Input(page, L["Search a player or an item"])
    ui.search:SetWidth(240)
    ui.search:SetPoint("TOPLEFT", ui.histTitle, "BOTTOMLEFT", 6, -14)
    ui.search:SetScript("OnTextChanged", function(self)
        st.filter = self:GetText() or ""
        ns.Coalesce("ml.search", 0.3, fill)
    end)
    W.InCard(ui.search)
    ui.keep = W.Button(page, L["Keep: change"], "ghost", function()
        local steps = { 14, 28, 56, 91, 182 }
        local cur, nxt = ML.Settings().keep, steps[1]
        for i, n in ipairs(steps) do if n == cur then nxt = steps[i + 1] or steps[1] end end
        local ok, err = ML.SetKeep(nxt)
        if not ok and err then ns.Print(L[err]) end
        fill()
    end)
    ui.keep:SetSize(130, 24)
    ui.keep:SetPoint("TOPLEFT", ui.search, "BOTTOMLEFT", -6, -14)
    ui.clear = W.Button(page, L["Clear history"], "ghost", function(self)
        if self.armed then
            self.armed = nil
            local ok, err = ML.SetKeep(ML.Settings().keep, true)
            if ok then self:Confirm() elseif err then ns.Print(L[err]) end
            self.label:SetText(L["Clear history"])
            fill()
        else
            self.armed = true
            self.label:SetText(L["Click again to clear"])
            ns.After(4, function() if self.armed then self.armed = nil; self.label:SetText(L["Clear history"]) end end)
        end
    end)
    ui.clear:SetSize(150, 24)
    ui.clear:SetPoint("LEFT", ui.keep, "RIGHT", 6, 0)
    ui.clear.tooltip = L["Officers: hide everything given until now, for the whole guild."]
    local function fitSearch()
        local w = (page:GetWidth() or 0) - (left:GetWidth() or 0) - W.COL_GAP - 16
        ui.search:SetWidth(math.max(100, math.min(240, w - 20)))
    end
    page:HookScript("OnSizeChanged", fitSearch)
    fitSearch()
    ui.keep.tooltip = L["Officers: how long the history is kept (2, 4, 8, 13 or 26 weeks). Click to change."]
    local ui_histCard = W.Card(page)          -- the list sits in a card (docs/UI.md 5)
    ui.hist = W.List(ui_histCard, 34, function(row)
        itemRow(row)
        row:SetScript("OnClick", function(self) if self.item then shiftLink(self.item.item) end end)
    end, function(row, e)
        local _, icon = info(e.item)
        row.icon:SetTexture(icon)
        row.name:SetText(coloredName(e.item) .. "  " .. Theme.Hex("goldPale", e.winner) ..
            (e.roll and Theme.Hex("muted", e.bonus and string.format(L["  (rolled %d + %d early sign-up)"], e.roll, e.bonus)
                or string.format(L["  (rolled %d)"], e.roll)) or ""))
        local where = e.boss and e.instance and (e.boss .. ", " .. e.instance) or e.boss or e.instance or ""
        row.sub:SetText(kindText(e.kind) .. "  " .. Theme.Hex("muted", W.Ago(e.at) .. (where ~= "" and ("  " .. where) or "")))
        row.bg:SetAlpha(0)
    end)
    ui.histCard = ui_histCard                 -- under the officers' two buttons, or the search box (fill)
    ui_histCard:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.hist:SetPoint("TOPLEFT", 8, -8)
    ui.hist:SetPoint("BOTTOMRIGHT", -8, 8)
end

local function show(_, args)
    if args and args.item then
        for i = #ML.Drops(), 1, -1 do
            local d = ML.Drops()[i]
            if d.id == args.item then ns.LootWindow.Open(d); break end
        end
    end
    fill()
end

ns.Window.AddPage({ section = "guild", key = "masterloot", title = "Master loot", order = 21, group = "Raid leading", build = build, show = show })

local function redraw()
    if ns.Window.Current and ns.Window.Current() == "guild/masterloot" then ns.Coalesce("masterloot.page", 0.3, fill) end
end
ns.Bus.On("MasterLoot.Drops", redraw)
ns.Bus.On("MasterLoot.Changed", redraw)
ns.Bus.On("Reserves.Changed", redraw)
ns.Bus.On("GET_ITEM_INFO_RECEIVED", redraw)
