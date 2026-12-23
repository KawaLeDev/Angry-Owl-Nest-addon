----------------------------------------------------------------------
-- Angry Owl Nest - Banlist (its own section, above Settings)
-- Left: every reported name, with search. Right: the reports on a name
-- (withdraw mine; an officer can clear the name), or the form to report
-- someone: name (or my target), a reason, a note (needed for "Other").
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local B = ns.Banlist

local DETAIL_W = 330
local st = { text = "", selected = nil, mode = "view", reason = nil }
local ui = {}

local function reasonText(k) return L[B.ReasonLabel(k)] end

local function day(t)
    if _G.date and t and t > 0 then return ns.Util.Day(t) .. ", " .. ns.Util.Date(t).year end
    return W.Ago(t)
end

----------------------------------------------------------------------
-- Right panel: reports on one name
----------------------------------------------------------------------
local function fillView()
    local v = ui.view
    local b = B.Get(st.selected)
    v.empty:SetShown(not b)
    v.content:SetShown(b ~= nil)
    if not b then return end
    v.name:SetText(b.name)
    v.sub:SetText(string.format(b.count > 1 and L["%d reports"] or L["%d report"], b.count)
        .. "  -  " .. (B.Summary(b.key)))
    v.reports:SetItems(b.reports)
    v.withdraw:SetShown(b.mine == true)
    v.clear:SetShown(B.CanClear())
end

----------------------------------------------------------------------
-- Right panel: the form
----------------------------------------------------------------------
local function syncReasons()
    for k, btn in pairs(ui.form.reasons) do btn:SetBorderColor(st.reason == k and "gold" or "line") end
    ui.form.noteLabel:SetText(st.reason == "other" and L["NOTE (REQUIRED)"] or L["NOTE (OPTIONAL)"])
end

local function setMode(mode, name)
    st.mode = mode
    ui.view:SetShown(mode == "view")
    ui.form:SetShown(mode == "add")
    if mode == "add" then
        st.reason = nil
        ui.form.name:SetText(name or "")
        ui.form.note:SetText("")
        ui.form.err:SetText("")
        syncReasons()
    else
        fillView()
    end
end

local function submit()
    local f = ui.form
    local ok, err = B.Add(f.name:GetText(), st.reason, f.note:GetText())
    if not ok then
        f.err:SetText(L[err])
        return
    end
    local _, key = B.CleanName(f.name:GetText())
    st.selected = key
    setMode("view")
    ui.fill()
end

----------------------------------------------------------------------
-- Building
----------------------------------------------------------------------
local function fillList()
    -- Officers only (new-player review 2026-12-14: one click published a whole ignore list).
    if ui.import then ui.import:SetShown(ns.Guild.IsOfficer(ns.Transport.MyKey())) end
    local list = B.List(st.text)
    ui.list:SetItems(list)
    ui.count:SetText(string.format(#list > 1 and L["%d names"] or L["%d name"], #list))
    ui.none:SetShown(#list == 0)
    if st.mode == "view" then fillView() end
end
ui.fill = fillList

local function build(page)
    -- Left: search, add button, list
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -4)
    left:SetPoint("BOTTOMRIGHT", -(DETAIL_W + 20), 8)

    local add = W.Button(left, L["Report a player"], "primary", function()
        local name = ""
        if UnitExists and UnitExists("target") and UnitIsPlayer("target") then name = ns.Util.UnitName("target") or "" end
        setMode("add", B.CleanName(name) and name or "")
    end)
    add:SetWidth(160)
    add:SetPoint("TOPRIGHT", 0, 0)
    local search = W.Input(left, L["Search a name"])
    search:SetPoint("TOPLEFT", 6, -6)
    search:SetPoint("RIGHT", add, "LEFT", -14, 0)
    search:SetScript("OnTextChanged", function(self)
        st.text = self:GetText() or ""
        ns.Coalesce("banlist.search", 0.25, function() ui.list.offset = 0; fillList() end)
    end)
    W.InCard(search)
    ui.count = W.Text(left, "label", "inkMuted")
    ui.count:SetPoint("TOPLEFT", search, "BOTTOMLEFT", -6, -14)
    -- One click: everyone on my game ignore list goes on the guild banlist.
    local import = W.Button(left, L["Import my ignore list"], "ghost", function(self)
        local added, skipped = B.ImportIgnores()
        self.result:SetText(string.format(L["%d added from your ignore list"], added)
            .. (skipped > 0 and ("  " .. string.format(L["(%d not added: list full or your characters)"], skipped)) or ""))
        fillList()
    end)
    import:SetHeight(22)
    import:SetWidth(190)
    import:SetPoint("TOPRIGHT", add, "BOTTOMRIGHT", 0, -4)
    import.tooltip = L["Adds everyone on your game ignore list to the guild banlist, signed by you (reason: Other). You can withdraw any of them later."]
    import.result = W.Text(left, "label", "goldPale", "RIGHT")
    import.result:SetPoint("RIGHT", import, "LEFT", -8, 0)
    ui.import = import

    local ui_listCard = W.Card(left)          -- the list sits in a card (docs/UI.md 5)
    ui.list = W.List(ui_listCard, 36, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.mark = row:CreateTexture(nil, "ARTWORK")
        row.mark:SetTexture(Theme.WHITE)
        row.mark:SetVertexColor(Theme.Color("ember"))
        row.mark:SetPoint("TOPLEFT")
        row.mark:SetPoint("BOTTOMLEFT")
        row.mark:SetWidth(3)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("TOPLEFT", 12, -4)
        row.name:SetPoint("RIGHT", -90, 0)
        row.why = W.Text(row, "small", "inkMuted")
        row.why:SetPoint("BOTTOMLEFT", 12, 4)
        row.why:SetPoint("RIGHT", -90, 0)
        row.n = W.Text(row, "heading", "danger", "RIGHT")
        row.n:SetPoint("TOPRIGHT", -8, -4)
        row.when = W.Text(row, "small", "inkMuted", "RIGHT")
        row.when:SetPoint("BOTTOMRIGHT", -8, 4)
        row:SetScript("OnEnter", function(self) if self.item and self.item.key ~= st.selected then self.bg:SetAlpha(0.5) end end)
        row:SetScript("OnLeave", function(self) if self.item and self.item.key ~= st.selected then self.bg:SetAlpha(0) end end)
        row:SetScript("OnClick", function(self)
            st.selected = self.item.key
            ui.list:Refresh()
            setMode("view")
        end)
    end, function(row, b)
        row.name:SetText(b.name .. (b.mine and Theme.Hex("muted", "  " .. L["(you)"]) or ""))
        row.why:SetText((B.Summary(b.key)))
        row.n:SetText(b.count)
        row.when:SetText(W.Ago(b.last))
        row.bg:SetAlpha(b.key == st.selected and 1 or 0)
    end)
    ui_listCard:SetPoint("TOPLEFT", ui.count, "BOTTOMLEFT", 0, -6)
    ui_listCard:SetPoint("BOTTOMRIGHT")
    ui.list:SetPoint("TOPLEFT", 8, -8)
    ui.list:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.none = W.Text(left, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("CENTER", ui.list, "CENTER")
    ui.none:SetText(L["Nobody on the banlist. Good news."])

    -- Right: one panel, two modes
    local panel = W.Panel(page, "surfaceRaised")
    panel:SetPoint("TOPRIGHT", -8, -4)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    panel:SetWidth(DETAIL_W)

    -- View mode
    local v = CreateFrame("Frame", nil, panel)
    v:SetAllPoints()
    ui.view = v
    v.empty = W.Text(v, "body", "inkMuted", "CENTER")
    v.empty:SetPoint("CENTER")
    W.FitWidth(v.empty, DETAIL_W - 40)
    v.empty:SetWordWrap(true)
    v.empty:SetText(L["Pick a name, or report a player. Right-click a player or type /nest ban to report them."])
    local c = CreateFrame("Frame", nil, v)
    c:SetPoint("TOPLEFT", 12, -12)
    c:SetPoint("BOTTOMRIGHT", -12, 12)
    v.content = c
    v.name = W.Text(c, "title", "danger")
    v.name:SetPoint("TOPLEFT")
    v.name:SetPoint("RIGHT")
    v.sub = W.Text(c, "small", "inkMuted")
    v.sub:SetPoint("TOPLEFT", v.name, "BOTTOMLEFT", 0, -4)
    v.sub:SetPoint("RIGHT")
    local h = W.Text(c, "label", "inkMuted")
    h:SetPoint("TOPLEFT", v.sub, "BOTTOMLEFT", 0, -14)
    h:SetText(L["REPORTS"])
    v.withdraw = W.Button(c, L["Withdraw my report"], "ghost", function()
        B.Withdraw(st.selected)
        fillList()
    end)
    v.withdraw:SetPoint("BOTTOMLEFT")
    v.withdraw:SetWidth(150)
    v.clear = W.Button(c, L["Clear (officer)"], "ghost", function()
        B.Clear(st.selected)
        st.selected = nil
        fillList()
    end)
    v.clear:SetPoint("BOTTOMRIGHT")
    v.clear:SetWidth(140)
    v.clear.tooltip = L["Hides every report on this name made until now, for the whole guild."]
    v.reports = W.List(c, 58, function(row)
        row.by = W.Text(row, "body")
        row.by:SetPoint("TOPLEFT", 0, -4)
        row.when = W.Text(row, "small", "inkMuted", "RIGHT")
        row.when:SetPoint("TOPRIGHT", 0, -5)
        row.why = W.Badge(row, "", "danger")
        row.why:SetPoint("TOPLEFT", row.by, "BOTTOMLEFT", 0, -4)
        row.note = W.Text(row, "small", "goldPale")
        row.note:SetPoint("TOPLEFT", row.why, "BOTTOMLEFT", 0, -3)
        row.note:SetPoint("RIGHT")
        row.note:SetWordWrap(true)
    end, function(row, r)
        row.by:SetText(Theme.ClassText(r.class, r.byName) .. (r.mine and Theme.Hex("muted", "  " .. L["(you)"]) or ""))
        row.when:SetText(day(r.at))
        row.why:SetText(reasonText(r.k))
        row.note:SetText(r.t and ("« " .. r.t .. " »") or "")
    end)
    v.reports:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -4)
    v.reports:SetPoint("RIGHT")
    v.reports:SetPoint("BOTTOM", v.withdraw, "TOP", 0, 8)

    -- Add mode
    local f = CreateFrame("Frame", nil, panel)
    f:SetPoint("TOPLEFT", 12, -12)
    f:SetPoint("BOTTOMRIGHT", -12, 12)
    f:Hide()
    ui.form = f
    local title = W.Text(f, "title", "gold")
    title:SetPoint("TOPLEFT")
    title:SetText(L["Report a player"])
    local l1 = W.Text(f, "label", "inkMuted")
    l1:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -14)
    l1:SetText(L["CHARACTER NAME"])
    f.name = W.Input(f, L["First Surname"])
    f.name:SetPoint("TOPLEFT", l1, "BOTTOMLEFT", 0, -4)
    f.name:SetPoint("RIGHT")
    if f.name.SetMaxLetters then f.name:SetMaxLetters(B.NAME_MAX) end

    local l2 = W.Text(f, "label", "inkMuted")
    l2:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -14)
    l2:SetText(L["REASON"])
    f.reasons = {}
    local prev
    for i, k in ipairs(B.REASONS) do
        local btn = W.Button(f, reasonText(k), "ghost", function()
            st.reason = k
            syncReasons()
        end)
        btn:SetSize((DETAIL_W - 24 - 6) / 2, 26)
        if i == 1 then btn:SetPoint("TOPLEFT", l2, "BOTTOMLEFT", 0, -4)
        elseif i % 2 == 0 then btn:SetPoint("LEFT", prev, "RIGHT", 6, 0)
        else btn:SetPoint("TOPLEFT", f.reasons[B.REASONS[i - 2]], "BOTTOMLEFT", 0, -6) end
        f.reasons[k] = btn
        prev = btn
    end

    f.noteLabel = W.Text(f, "label", "inkMuted")
    f.noteLabel:SetPoint("TOPLEFT", f.reasons[B.REASONS[#B.REASONS - 1]], "BOTTOMLEFT", 0, -14)
    f.note = W.Input(f, L["What happened (80 characters)"])
    f.note:SetPoint("TOPLEFT", f.noteLabel, "BOTTOMLEFT", 0, -4)
    f.note:SetPoint("RIGHT")
    if f.note.SetMaxLetters then f.note:SetMaxLetters(B.NOTE_MAX) end
    f.note:SetScript("OnEnterPressed", function(self) self:ClearFocus(); submit() end)

    f.err = W.Text(f, "small", "danger")
    f.err:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 0, -8)
    f.err:SetPoint("RIGHT")

    local hint = W.Text(f, "small", "inkMuted")
    hint:SetPoint("TOPLEFT", f.err, "BOTTOMLEFT", 0, -10)
    hint:SetPoint("RIGHT")
    hint:SetWordWrap(true)
    hint:SetText(L["Your report is signed with your name and shared with the guild and all your characters. You can withdraw it at any time."])

    local cancel = W.Button(f, L["Cancel"], "ghost", function() setMode("view") end)
    cancel:SetWidth(100)
    cancel:SetPoint("BOTTOMLEFT")
    local ok = W.Button(f, L["Report"], "primary", submit)
    ok:SetWidth(140)
    ok:SetPoint("BOTTOMRIGHT")
end

local function show(_, args)
    if args and args.add then
        setMode("add", args.add)
    elseif st.mode ~= "add" then
        setMode("view")
    end
    fillList()
end

-- A Guild page since D86 (it was its own menu, with a "soon" Alliances tab).
ns.Window.AddPage({ section = "guild", key = "banlist", title = "Banlist", order = 13, group = "People", build = build, show = show })
ns.Bus.On("Banlist.Changed", function()
    if ns.Window.Current and ns.Window.Current() == "guild/banlist" then ns.Window.Redraw() end
end)
