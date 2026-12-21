----------------------------------------------------------------------
-- Angry Owl Nest - Guild > Kill on sight (People group; back in 0.29.0)
-- Left, top: every enemy on the list, last sightings first. Left, bottom:
-- the sightings since I logged in (was its own page until D66). Right: add
-- one (name or my target, a ready-made reason; "Other" + a few words), then the selected name: who added
-- it, when it was last seen; withdraw mine, or clear it (officer).
-- Clicking a sighting selects that enemy.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local K = ns.Kos

local DETAIL_W = 330
local SIGHT_H = 196      -- the sightings block at the bottom of the left column
local INNER = DETAIL_W - 24
local st = { selected = nil, text = "", reason = nil }
local ui = {}
local syncReasons            -- defined below

local function seenText(key)
    local s = K.Seen(key)
    if not s then return "" end
    return string.format(L["seen %s"], W.Ago(s.at)) .. (s.zone and (", " .. s.zone) or "")
end

local function fillDetail()
    local d = ui.detail
    local k = K.Get(st.selected)
    d:SetShown(k ~= nil)
    if not k then return end
    d.name:SetText(k.name)
    d.seen:SetText(seenText(k.key) ~= "" and seenText(k.key) or Theme.Hex("muted", L["Not seen yet."]))
    local lines = {}
    for _, b in ipairs(k.by) do
        lines[#lines + 1] = string.format(L["Added by %s, %s"], b.byName, W.Ago(b.at))
            .. (K.Why(b.k, b.t) and ("\n   " .. Theme.Hex("goldPale", K.Why(b.k, b.t))) or "")
    end
    d.by:SetText(table.concat(lines, "\n"))
    d.withdraw:SetShown(k.mine == true)
    d.clear:SetShown(K.CanClear())
end

local function fill()
    local list = K.List(st.text)
    ui.list:SetItems(list)
    ui.none:SetShown(#list == 0)
    local seen = K.Sightings()
    ui.sight:SetItems(seen)
    ui.sightNone:SetShown(#seen == 0)
    fillDetail()
end

-- The picked reason in gold; the description box only for "Other".
syncReasons = function()
    for _, b in ipairs(ui.reasons or {}) do
        b:SetBorderColor(b.reason == st.reason and "gold" or "line")
    end
    if ui.note then ui.note:SetShown(st.reason == "other") end
end

local function targetName()
    if UnitExists and UnitExists("target") and UnitIsPlayer and UnitIsPlayer("target") then
        local name = ns.Util.UnitName("target")
        if ns.Banlist.CleanName(name) then return name end
    end
    return ""
end

local function build(page)
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -4)
    left:SetPoint("BOTTOMRIGHT", -(DETAIL_W + 20), 8)
    local search = W.Input(left, L["Search a name"], 260)
    search:SetPoint("TOPLEFT", 6, -6)
    search:HookScript("OnTextChanged", function(self)
        st.text = self:GetText() or ""
        fill()
    end)
    W.InCard(search)
    -- The list in a card (docs/UI.md 5), the sightings card under it.
    local listCard = W.Card(left)
    listCard:SetPoint("TOPLEFT", 0, -44)
    listCard:SetPoint("BOTTOMRIGHT", 0, SIGHT_H + 10)
    ui.list = W.List(listCard, 36, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.skull = row:CreateTexture(nil, "ARTWORK")
        row.skull:SetSize(18, 18)
        row.skull:SetPoint("LEFT", 6, 0)
        row.skull:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
        row.name = W.Text(row, "heading", "danger")
        row.name:SetPoint("TOPLEFT", 32, -4)
        row.name:SetPoint("RIGHT", -170, 0)
        row.note = W.Text(row, "small", "goldPale")
        row.note:SetPoint("BOTTOMLEFT", 32, 4)
        row.note:SetPoint("RIGHT", -170, 0)
        row.seen = W.Text(row, "small", "inkMuted", "RIGHT")
        row.seen:SetPoint("RIGHT", -8, 0)
        row.seen:SetWidth(160)
        row:SetScript("OnEnter", function(self) self.bg:SetAlpha(0.5) end)
        row:SetScript("OnLeave", function(self) self.bg:SetAlpha(self.item and self.item.key == st.selected and 1 or 0) end)
        row:SetScript("OnClick", function(self)
            st.selected = self.item and self.item.key
            ui.list:Refresh()
            fillDetail()
        end)
    end, function(row, k)
        row.name:SetText(k.name)
        row.note:SetText((k.by[1] and K.Why(k.by[1].k, k.by[1].t)) or "")
        row.seen:SetText(seenText(k.key))
        row.bg:SetAlpha(k.key == st.selected and 1 or 0)
    end)
    ui.list:SetPoint("TOPLEFT", 8, -8)
    ui.list:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.none = W.Text(left, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("CENTER", ui.list, "CENTER")
    W.FitWidth(ui.none, 400)
    ui.none:SetWordWrap(true)
    ui.none:SetText(L["No one yet. Add an enemy: when anyone in the guild sees them, they get an alert, a sound, and the guild is told where."])

    -- Sightings since I logged in (bottom of the left column).
    local sight = W.Card(left)
    sight:SetPoint("TOPLEFT", listCard, "BOTTOMLEFT", 0, -10)
    sight:SetPoint("RIGHT", listCard, "RIGHT")
    sight:SetHeight(SIGHT_H)
    local sh = W.Text(sight, "heading", "gold")
    sh:SetPoint("TOPLEFT", 12, -10)
    sh:SetText(L["Sightings since you logged in"])
    ui.sight = W.List(sight, 36, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.name = W.Text(row, "heading", "danger")
        row.name:SetPoint("TOPLEFT", 8, -4)
        row.name:SetPoint("RIGHT", -110, 0)
        row.where = W.Text(row, "small", "goldPale")
        row.where:SetPoint("BOTTOMLEFT", 8, 4)
        row.where:SetPoint("RIGHT", -110, 0)
        row.ago = W.Text(row, "small", "inkMuted", "RIGHT")
        row.ago:SetPoint("RIGHT", -8, 0)
        row.ago:SetWidth(100)
        row:SetScript("OnEnter", function(self) self.bg:SetAlpha(0.5) end)
        row:SetScript("OnLeave", function(self) self.bg:SetAlpha(0) end)
        row:SetScript("OnClick", function(self)
            if not (self.item and self.item.listed) then return end
            st.selected = self.item.key
            ui.list:Refresh()
            fillDetail()
        end)
    end, function(row, s)
        row.name:SetText(s.name)
        row.where:SetText((s.zone or L["somewhere"]) .. "  -  " .. string.format(L["seen by %s"], s.byName or "?"))
        row.ago:SetText(W.Ago(s.at))
    end)
    ui.sight:SetPoint("TOPLEFT", sh, "BOTTOMLEFT", -4, -6)
    ui.sight:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.sightNone = W.Text(sight, "small", "inkMuted", "CENTER")
    ui.sightNone:SetPoint("CENTER", ui.sight, "CENTER")
    W.FitWidth(ui.sightNone, 380)
    ui.sightNone:SetWordWrap(true)
    ui.sightNone:SetText(L["No sighting yet. When anyone in the guild comes across an enemy on the list, it shows up here."])

    local panel = W.Panel(page, "surfaceRaised")
    panel:SetPoint("TOPRIGHT", -8, -4)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    panel:SetWidth(DETAIL_W)
    local t = W.Text(panel, "title", "gold")
    t:SetPoint("TOPLEFT", 12, -12)
    t:SetText(L["Add an enemy"])
    ui.name = W.Input(panel, L["First Surname"])
    ui.name:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -10)
    ui.name:SetWidth(INNER)
    -- Why: 4 ready-made reasons (Kawa 2026-12-21); "Other" opens a box for a few words.
    local why = W.Text(panel, "small", "goldPale")
    why:SetPoint("TOPLEFT", ui.name, "BOTTOMLEFT", 0, -10)
    why:SetText(L["Why?"])
    ui.reasons = {}
    for i, r in ipairs(K.REASONS) do
        local b = W.Button(panel, L[r.label], "ghost", function() st.reason = r.key; syncReasons() end)
        b.reason = r.key
        ui.reasons[i] = b
    end
    W.Row({ ui.reasons[1], ui.reasons[2] }, INNER, 26, 8, function(b) b:SetPoint("TOPLEFT", why, "BOTTOMLEFT", 0, -6) end)
    W.Row({ ui.reasons[3], ui.reasons[4] }, INNER, 26, 8, function(b) b:SetPoint("TOPLEFT", ui.reasons[1], "BOTTOMLEFT", 0, -6) end)
    ui.note = W.Input(panel, L["Describe it (a few words)"])
    ui.note:SetPoint("TOPLEFT", ui.reasons[3], "BOTTOMLEFT", 0, -8)
    ui.note:SetWidth(INNER)
    if ui.note.SetMaxLetters then ui.note:SetMaxLetters(K.NOTE_MAX) end
    syncReasons()
    ui.err = W.Text(panel, "small", "danger")
    ui.err:SetPoint("TOPLEFT", ui.note, "BOTTOMLEFT", 0, -4)
    local target = W.Button(panel, L["My target"], "ghost", function() ui.name:SetText(targetName()) end)
    local add = W.Button(panel, L["Add"], "primary", function()
        if not st.reason then ui.err:SetText(L["Pick a reason."]); return end
        local ok, err = K.Add(ui.name:GetText(), st.reason == "other" and ui.note:GetText() or nil, st.reason)
        if not ok then ui.err:SetText(L[err]); return end
        local _, key = ns.Banlist.CleanName(ui.name:GetText())
        st.selected = key
        ui.name:SetText("")
        ui.note:SetText("")
        ui.err:SetText("")
        st.reason = nil
        syncReasons()
        fill()
    end)
    W.Row({ target, add }, INNER, 28, 8, function(b) b:SetPoint("TOPLEFT", ui.note, "BOTTOMLEFT", 0, -20) end)

    local d = CreateFrame("Frame", nil, panel)
    d:SetPoint("TOPLEFT", target, "BOTTOMLEFT", 0, -18)
    d:SetPoint("BOTTOMRIGHT", -12, 12)
    ui.detail = d
    d.name = W.Text(d, "title", "danger")
    d.name:SetPoint("TOPLEFT")
    d.seen = W.Text(d, "small", "goldPale")
    d.seen:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -4)
    d.seen:SetWidth(INNER)
    d.by = W.Text(d, "small", "ink")
    d.by:SetPoint("TOPLEFT", d.seen, "BOTTOMLEFT", 0, -10)
    W.FitWidth(d.by, INNER)
    d.by:SetWordWrap(true)
    d.by:SetJustifyV("TOP")
    d.withdraw = W.Button(d, L["Withdraw mine"], "ghost", function()
        if K.Withdraw(st.selected) then fill() end
    end)
    d.clear = W.Button(d, L["Clear (officer)"], "ghost", function()
        if K.Clear(st.selected) then fill() end
    end)
    W.Row({ d.withdraw, d.clear }, INNER, 26, 8, function(b) b:SetPoint("BOTTOMLEFT") end)

    ns.Bus.On("Kos.Changed", function() if ns.Window.Current() == "guild/kos" then fill() end end)
end

local function show(_, args)
    if args and args.add then ui.name:SetText(args.add) end
    fill()
end

-- Back (Kawa 2026-12-15, 0.29.0): Guild > People, after the Banlist.
ns.Window.AddPage({ section = "guild", key = "kos", title = "Kill on sight", order = 14, group = "People",
    build = build, show = show })
