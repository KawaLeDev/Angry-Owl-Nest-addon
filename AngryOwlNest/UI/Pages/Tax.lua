----------------------------------------------------------------------
-- Angry Owl Nest - guild tax pages (D131, Kawa 2026-12-23)
--   My hub > My guild tax    what it is for, my percentage, the last 7 days
--                            with what is due, my income and spending. Save
--                            and Pay now sit in the bar that never scrolls.
--   Officers > Guild tax     recommended percentage, which income sources
--                            count, who takes part and what they paid.
-- The counting is in Modules/Tax.lua.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local Tax, GR = ns.Tax, ns.GuideReader

local ICON = "Interface\\Icons\\"
local PAD = 12
local SOURCE = {
    loot = "Looted coins", quest = "Quest rewards", vendor = "Vendor sales (grey items too)", auction = "Auction sales",
    trade = "Player trades", mail = "Player mail", other = "Other",
}
local SPENT = {
    repair = "Repairs", buy = "Vendor purchases", train = "Training and talents", flight = "Flights",
    auction = "Auction purchases and fees", trade = "Player trades", mail = "Mail sent and postage", other = "Other",
}

local function money(copper) return ns.Economy.Money(math.floor(copper or 0)) end

-- A card of the page's own, with its icon and title (same look as Stack:Card).
local function card(parent, icon, title)
    local c = W.Card(parent)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(20, 20)
    c.icon:SetPoint("TOPLEFT", PAD, -PAD + 2)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.icon:SetTexture(ICON .. icon)
    c.title = W.Text(c, "heading", "gold")
    c.title:SetPoint("LEFT", c.icon, "RIGHT", 8, 0)
    c.title:SetText(title)
    return c
end

-- [-]  5 %  [+] : a picker, never a text box (docs/UI.md 4). step(dir) is called on a click.
local function picker(parent, step)
    local p = { minus = W.Button(parent, "-", "ghost", function() step(-1) end),
        value = W.Text(parent, "title", "goldBright", "CENTER"),
        plus = W.Button(parent, "+", "ghost", function() step(1) end) }
    p.minus:SetSize(24, 24)
    p.plus:SetSize(24, 24)
    p.value:SetWidth(70)
    p.value:SetPoint("LEFT", p.minus, "RIGHT", 2, 0)
    p.plus:SetPoint("LEFT", p.value, "RIGHT", 2, 0)
    return p
end

-- Rows of texts in columns; places = { { x as a share of the width, justify } }.
local function tableRows(parent, n, places)
    local rows = {}
    for i = 1, n do
        rows[i] = {}
        for k, pl in ipairs(places) do rows[i][k] = W.Text(parent, "body", "ink", pl[2]) end
    end
    function rows:Layout(top, rowH, width)
        local inner = width - 2 * PAD
        for i = 1, n do
            for k, pl in ipairs(places) do
                local t, y = self[i][k], top - (i - 1) * rowH
                t:ClearAllPoints()
                if pl[2] == "RIGHT" then
                    t:SetPoint("TOPRIGHT", parent, "TOPLEFT", PAD + math.floor(inner * pl[1]), y)
                else
                    t:SetPoint("TOPLEFT", PAD + math.floor(inner * pl[1]), y)
                end
            end
        end
    end
    function rows:Put(i, ...)
        for k = 1, #places do self[i][k]:SetText((select(k, ...)) or "") end
    end
    return rows
end

----------------------------------------------------------------------
-- My hub > My guild tax
----------------------------------------------------------------------
local ui = {}
local st = { days = 1 }           -- draft of my choice: rate, auto, keep (nil = as saved)
local WEEK, ROW = 7, 20

local function draft()
    local m = Tax.Mine()
    local rate = st.rate
    if rate == nil and m.answered then rate = m.rate end
    local auto, keep = st.auto, st.keep
    if auto == nil then auto = m.auto end
    if keep == nil then keep = m.keep end
    return rate, auto, keep, m                  -- rate nil: no answer yet
end
local function dirty()
    local rate, auto, keep, m = draft()
    if rate == nil then return false end
    if not m.answered or rate ~= m.rate then return true end
    return rate > 0 and (auto ~= m.auto or keep ~= m.keep)
end

-- The officers' presentation text: list lines ("- ...") get the game icon of what they talk about.
local LINE_ICON = { { "bank", "INV_Misc_Bag_10" }, { "recipe", "INV_Scroll_03" }, { "herb", "INV_Misc_Herb_07" },
    { "consumable", "INV_Misc_Herb_07" }, { "craft", "INV_Helmet_36" }, { "material", "INV_Helmet_36" } }
local function introText()
    local out = {}
    for line in (Tax.Speech() .. "\n"):gmatch("(.-)\n") do
        local point = line:match("^%s*%-%s+(.+)$")
        if point then
            local icon, low = "INV_Misc_Coin_01", point:lower()
            for _, x in ipairs(LINE_ICON) do if low:find(x[1], 1, true) then icon = x[2]; break end end
            line = GR.Inline(ICON .. icon, 16) .. "  " .. point
        end
        out[#out + 1] = (line:gsub("Lionheart Helm", function(name) return W.ItemLink(12640, name) end))
    end
    return table.concat(out, "\n")
end

local function countsText()
    local on = {}
    for _, k in ipairs(Tax.SOURCES) do if Tax.Counts(k) then on[#on + 1] = L[SOURCE[k]] end end
    return string.format(L["What counts: %s."], #on > 0 and table.concat(on, ", ") or L["nothing"]) .. " "
        .. L["Player mail, returned auction deposits and guild bank withdrawals never count."] .. "\n"
        .. L["Only you see your income and spending. Officers see your percentage and what you paid."]
end

local fill
local function syncBar(msg, color)
    local _, _, _, m = draft()
    local on = dirty()
    ui.save:SetDisabled(not on)
    ui.pay:SetDisabled(m.owed < 1)
    ui.due:SetText(string.format(L["Total due: %s"], Theme.Hex(m.owed >= 1 and "goldBright" or "success", money(m.owed))))
    if msg then
        ui.state:SetText(Theme.Hex(color or "inkMuted", msg))
    elseif on then
        ui.state:SetText(Theme.Hex("goldBright", L["Not saved yet."]))
    else
        ui.state:SetText(m.answered and "" or L["Pick your answer."])
    end
end

local function fillChoice()
    local c = ui.choice
    local rate, auto, keep = draft()
    local part = rate ~= nil and rate > 0
    c.yes:SetBorderColor(part and "gold" or "line")
    c.no:SetBorderColor(rate == 0 and "gold" or "line")
    c.rate.value:SetText((part and rate or Tax.Recommended()) .. " %")
    c.rate.value:SetTextColor(Theme.Color(part and "goldBright" or "inkMuted"))
    c.rec:SetText(string.format(L["of what I earn (officers recommend %d %%)"], Tax.Recommended()))
    c.auto.label:SetText(W.Tick(part and auto, L["Pay by itself when I open the guild bank (from 1 gold due)"]))
    c.auto:SetDisabled(not part)
    c.keepText:SetText(L["Gold always kept on me"])
    c.keep.value:SetText(math.floor(keep / 10000) .. L["g"])
    c.counts:SetText(countsText())
end

local function fillWeek()
    local c, w = ui.week, Tax.Week(WEEK)
    local rate = Tax.Mine().rate
    c.head:Put(1, Theme.Hex("muted", L["Day"]), Theme.Hex("muted", L["Income counted"]),
        Theme.Hex("muted", string.format(L["Tax (now %d %%)"], rate)), Theme.Hex("muted", L["Due"]))
    for i = 1, WEEK do
        local d = w.days[i]
        if d then
            local due = "-"
            if d.due >= 1 then due = Theme.Hex("goldBright", money(d.due))
            elseif d.tax >= 1 then due = Theme.Hex("success", L["Paid"]) end
            c.rows:Put(i, i == 1 and Theme.Hex("goldBright", L["Today"]) or ns.Util.Day(d.at, true),
                d.income > 0 and money(d.income) or "-", d.tax >= 1 and money(d.tax) or "-", due)
        else
            c.rows:Put(i)
        end
    end
    c.foot:Put(1, L["Older days not paid"], "", "", w.older > 0 and Theme.Hex("goldBright", money(w.older)) or "-")
    c.foot:Put(2, Theme.Hex("gold", L["TOTAL DUE"]), "", "", Theme.Hex(w.total > 0 and "goldBright" or "success", money(w.total)))
    local m = Tax.Mine()
    c.paid:SetText(string.format(L["You paid %s this month, %s in total."], Theme.Hex("goldPale", money(m.month)),
        Theme.Hex("goldPale", money(m.paid))) .. (m.last and "  " .. string.format(L["Last payment: %s"], W.Ago(m.last)) or ""))
end

local PERIODS = { { 1, "Today" }, { 7, "7 days" }, { 30, "30 days" } }
local function fillGold()
    local c, t = ui.gold, Tax.Totals(st.days)
    for i, p in ipairs(PERIODS) do c.period[i]:SetBorderColor(st.days == p[1] and "gold" or "line") end
    c.head:Put(1, Theme.Hex("success", L["INCOME"]), Theme.Hex("success", money(t.income)),
        Theme.Hex("goldPale", L["SPENDING"]), Theme.Hex("goldPale", money(t.spent)))
    for i = 1, #Tax.SPENT do
        local a, b = Tax.INCOME[i], Tax.SPENT[i]
        local name = a and L[SOURCE[a]] or ""
        if a and not Tax.Counts(a) then name = Theme.Hex("muted", name .. " " .. L["(not counted)"]) end
        c.rows:Put(i, name, a and (t.i[a] and money(t.i[a]) or "-") or "", L[SPENT[b]],
            (t.x[b] or 0) > 0 and money(t.x[b]) or "-")
    end
end

function fill()
    if not ui.stack then return end
    fillChoice()
    fillWeek()
    fillGold()
    local s = ui.stack
    local w = math.max(200, (s:GetWidth() or 0) - 22)
    ui.week.head:Layout(-38, ROW, w)
    ui.week.rows:Layout(-38 - ROW, ROW, w)
    ui.week.foot:Layout(-44 - (WEEK + 1) * ROW, ROW, w)
    local weekH = 44 + (WEEK + 3) * ROW + 26 + PAD
    -- A member who takes part comes back for what is due: that card first. Others read why first.
    local member = Tax.Mine().rate > 0
    s:Begin()
    if member then s:Place(ui.week, weekH) end
    s:Card(ICON .. "INV_Misc_Coin_01", L["WHY A GUILD TAX"], introText())
    ui.choice.counts:SetWidth(w - 2 * PAD)
    s:Place(ui.choice, 152 + (ui.choice.counts:GetStringHeight() or 0) + PAD)
    if not member then s:Place(ui.week, weekH) end
    ui.gold.head:Layout(-72, ROW, w)
    ui.gold.rows:Layout(-72 - ROW, ROW, w)
    s:Place(ui.gold, 72 + (#Tax.SPENT + 1) * ROW + PAD)
    s:Finish(true)
    syncBar()
end

local function save(self)
    if not dirty() then return end
    local rate, auto, keep = draft()
    local ok, err = Tax.Save(rate, auto, keep)
    if not ok then return syncBar(L[err], "danger") end
    st.rate, st.auto, st.keep = nil, nil, nil
    fill()
    self:Confirm()
    syncBar(L["Saved."], "success")
end

local function pay()
    local ok, err = Tax.Pay()
    if ok then syncBar(L["Payment sent..."]) else syncBar(L[err], "goldBright") end
end

local function buildChoice(parent)
    local c = card(parent, "INV_Scroll_08", L["MY CHOICE"])
    ui.choice = c
    c.yes = W.Button(c, L["I take part"], "ghost", function()
        local rate = draft()
        if not rate or rate == 0 then st.rate = math.max(1, Tax.Recommended()) end
        fill()
    end)
    c.no = W.Button(c, L["Not for now"], "ghost", function() st.rate = 0; fill() end)
    c.yes:SetSize(120, 26)
    c.no:SetSize(120, 26)
    c.yes:SetPoint("TOPLEFT", PAD, -38)
    c.no:SetPoint("LEFT", c.yes, "RIGHT", 8, 0)
    c.rate = picker(c, function(dir)
        local rate = draft()
        if not rate or rate == 0 then rate = Tax.Recommended() end
        st.rate = math.max(1, math.min(Tax.MAX_RATE, rate + dir))
        fill()
    end)
    c.rate.minus:SetPoint("TOPLEFT", PAD, -74)
    c.rec = W.Text(c, "body", "inkMuted")
    c.rec:SetPoint("LEFT", c.rate.plus, "RIGHT", 10, 0)
    c.rec:SetPoint("RIGHT", -PAD, 0)
    c.rec:SetWordWrap(false)
    c.keep = picker(c, function(dir)
        local _, _, keep = draft()
        local steps, at = Tax.KEEP_STEPS, 1
        for i, g in ipairs(steps) do if keep >= g * 10000 then at = i end end
        st.keep = steps[math.max(1, math.min(#steps, at + dir))] * 10000
        fill()
    end)
    c.keep.minus:SetPoint("TOPLEFT", PAD, -104)
    c.keepText = W.Text(c, "body", "inkMuted")
    c.keepText:SetPoint("LEFT", c.keep.plus, "RIGHT", 10, 0)
    c.auto = W.Button(c, "", "ghost", function()
        local _, auto = draft()
        st.auto = not auto
        fill()
    end)
    c.auto:SetHeight(24)
    c.auto:SetPoint("LEFT", c.keepText, "RIGHT", 16, 0)
    c.auto:SetPoint("RIGHT", -PAD, 0)
    c.auto.tooltip = L["Off: nothing is ever taken by itself, you click Pay now. On: opening the guild bank pays what is due."]
    c.counts = W.Text(c, "small", "inkMuted")
    c.counts:SetPoint("TOPLEFT", PAD, -140)
    c.counts:SetWordWrap(true)
    c.counts:SetJustifyV("TOP")
end

local function build(page)
    local bar = W.ActionBar(page, L["Save my choice"], save)
    bar:SetPoint("BOTTOMLEFT", 0, 8)
    bar:SetPoint("BOTTOMRIGHT", -26, 8)
    ui.save, ui.state = bar.save, bar.state
    ui.save:SetSize(140, 28)
    ui.pay = W.Button(bar, L["Pay now"], "primary", pay)
    ui.pay:SetSize(100, 28)
    ui.pay:SetPoint("RIGHT", -10, 0)
    ui.pay.tooltip = L["At the guild bank: puts what is due in it."]
    ui.due = W.Text(bar, "body", "ink", "RIGHT")
    ui.due:SetPoint("RIGHT", ui.pay, "LEFT", -12, 0)
    ui.state:ClearAllPoints()
    ui.state:SetPoint("LEFT", ui.save, "RIGHT", 12, 0)
    ui.state:SetPoint("RIGHT", ui.due, "LEFT", -10, 0)
    ui.state:SetWordWrap(true)

    local s = GR.Stack(page)
    s:SetPoint("TOPLEFT", 0, 0)
    s:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 22, 8)
    ui.stack = s
    buildChoice(s)

    ui.week = card(s, "INV_Misc_PocketWatch_01", L["LAST 7 DAYS"])
    local cols = { { 0, "LEFT" }, { 0.5, "RIGHT" }, { 0.75, "RIGHT" }, { 1, "RIGHT" } }
    ui.week.head = tableRows(ui.week, 1, cols)
    ui.week.rows = tableRows(ui.week, WEEK, cols)
    ui.week.foot = tableRows(ui.week, 2, cols)
    ui.week.paid = W.Text(ui.week, "small", "inkMuted")
    ui.week.paid:SetPoint("BOTTOMLEFT", PAD, PAD)
    ui.week.paid:SetPoint("RIGHT", -PAD, 0)

    ui.gold = card(s, "INV_Misc_Bag_10", L["MY INCOME AND SPENDING"])
    ui.gold.period = {}
    for i, p in ipairs(PERIODS) do
        local b = W.Button(ui.gold, L[p[2]], "ghost", function() st.days = p[1]; fill() end)
        b:SetSize(90, 24)
        if i == 1 then b:SetPoint("TOPLEFT", PAD, -38) else b:SetPoint("LEFT", ui.gold.period[i - 1], "RIGHT", 8, 0) end
        ui.gold.period[i] = b
    end
    local all = W.Text(ui.gold, "small", "inkMuted")
    all:SetPoint("LEFT", ui.gold.period[#PERIODS], "RIGHT", 12, 0)
    all:SetText(L["All your characters."])
    local two = { { 0, "LEFT" }, { 0.47, "RIGHT" }, { 0.53, "LEFT" }, { 1, "RIGHT" } }
    ui.gold.head = tableRows(ui.gold, 1, two)
    ui.gold.rows = tableRows(ui.gold, #Tax.SPENT, two)

    local function redraw()
        if ns.Window.Current() == "character/tax" and page:IsVisible() then ns.Coalesce("tax.page", 0.3, fill) end
    end
    s:HookScript("OnSizeChanged", redraw)
    ns.Bus.On("Tax.Changed", redraw)
end

-- Leaving with an answer picked and no Save: a gentle reminder.
local function leave()
    if dirty() and ns.Toast then
        ns.Toast.Show(L["Guild tax not saved"], L["You picked an answer but did not click Save my choice. Click to go back."],
            function() ns.Window.Show("character", "tax") end)
    end
end

ns.Window.AddPage({ section = "character", key = "tax", title = "My guild tax", order = 6, build = build,
    show = function() fill() end, leave = leave })

----------------------------------------------------------------------
-- Officers > Guild tax
----------------------------------------------------------------------
local oui, ost = {}, { on = {} }           -- draft: rate, on[source] (nil = as saved); the text sits in its box
local LIST_ROW, LIST_MIN, LIST_MAX = 26, 3, 12

local function oDraft()
    local on = {}
    for _, k in ipairs(Tax.SOURCES) do
        on[k] = ost.on[k]
        if on[k] == nil then on[k] = Tax.Counts(k) end
    end
    return ost.rate or Tax.Recommended(), on
end
local function oDirty()
    local rate, on = oDraft()
    if ost.typed or rate ~= Tax.Recommended() then return true end
    for k, v in pairs(on) do if v ~= Tax.Counts(k) then return true end end
    return false
end
local function oSync()
    local on = oDirty()
    oui.save:SetDisabled(not on)
    oui.state:SetText(on and Theme.Hex("goldBright", L["Not saved yet: click Save for the guild."]) or "")
end

local function oFill()
    if not oui.stack then return end
    local rate, on = oDraft()
    oui.rate.value:SetText(rate .. " %")
    for _, b in ipairs(oui.ticks) do b.label:SetText(W.Tick(on[b.source], L[SOURCE[b.source]])) end
    -- A redraw never wipes what an officer is typing (D64). Untouched default text follows the percentage.
    if not ost.typed then
        local text, own = Tax.Speech()
        oui.text:SetText(own and text or Tax.DefaultSpeech(rate))
    end
    local g = Tax.Guild()
    oui.sum:SetText(string.format(L["%d take part, %d said not for now. Paid: %s this month, %s in total."],
        g.part, g.no, Theme.Hex("goldBright", money(g.month)), Theme.Hex("goldBright", money(g.paid))))
    oui.none:SetShown(#g.list == 0)
    local s = oui.stack
    local w = math.max(200, (s:GetWidth() or 0) - 22)
    s:Begin()
    local lines = W.Wrap(oui.ticks, w - 2 * PAD, 8, function(f) f:SetPoint("TOPLEFT", PAD, -94) end) or 1
    s:Place(oui.rules, 94 + lines * 32 + 6)
    s:Place(oui.speech, 262)
    s:Place(oui.who, 58 + math.max(LIST_MIN, math.min(LIST_MAX, #g.list)) * LIST_ROW + 10)
    s:Finish(true)
    oui.list:SetItems(g.list)
    oSync()
end

local function oSave(self)
    if not oDirty() then return end
    local rate, on = oDraft()
    local ok, err = Tax.SetRules(rate, on, ost.typed and oui.text:GetText() or nil)
    if not ok then return oui.state:SetText(Theme.Hex("danger", L[err])) end
    ost.rate, ost.on, ost.typed = nil, {}, nil
    oFill()
    self:Confirm()
    oui.state:SetText(Theme.Hex("success", L["Saved."]))
end

local function oBuild(page)
    local bar = W.ActionBar(page, L["Save for the guild"], oSave)
    bar:SetPoint("BOTTOMLEFT", 0, 8)
    bar:SetPoint("BOTTOMRIGHT", -26, 8)
    oui.save, oui.state = bar.save, bar.state
    local s = GR.Stack(page)
    s:SetPoint("TOPLEFT", 0, 0)
    s:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 22, 8)
    oui.stack = s

    local c = card(s, "INV_Misc_Coin_01", L["RULES OF THE GUILD TAX"])
    oui.rules = c
    oui.rate = picker(c, function(dir)
        local rate = oDraft()
        ost.rate = math.max(1, math.min(Tax.MAX_RATE, rate + dir))
        oFill()
    end)
    oui.rate.minus:SetPoint("TOPLEFT", PAD, -38)
    local t = W.Text(c, "body", "inkMuted")
    t:SetPoint("LEFT", oui.rate.plus, "RIGHT", 10, 0)
    t:SetPoint("RIGHT", -PAD, 0)
    t:SetWordWrap(false)
    t:SetText(L["recommended. Each member picks their own."])
    local t2 = W.Text(c, "body", "ink")
    t2:SetPoint("TOPLEFT", PAD, -72)
    t2:SetText(L["Income that counts for the tax:"])
    oui.ticks = {}
    for i, k in ipairs(Tax.SOURCES) do
        local b = W.Button(c, "", "ghost", function()
            local _, on = oDraft()
            ost.on[k] = not on[k]
            oFill()
        end)
        b.source = k
        b:SetSize(204, 24)
        oui.ticks[i] = b
    end

    -- The presentation text of the members' page (Kawa 2026-12-23).
    local tc = card(s, "INV_Scroll_08", L["PRESENTATION TEXT"])
    oui.speech = tc
    local back = W.Button(tc, L["Back to the default text"], "ghost", function()
        oui.text:SetText(Tax.DefaultSpeech((oDraft())))
        ost.typed = select(2, Tax.Speech()) or nil        -- already the default: nothing to save
        oSync()
    end)
    back:SetSize(180, 24)
    back:SetPoint("TOPRIGHT", -PAD, -8)
    local hint = W.Text(tc, "small", "inkMuted")
    hint:SetPoint("TOPLEFT", PAD, -40)
    hint:SetPoint("RIGHT", -PAD, 0)
    hint:SetWordWrap(false)
    hint:SetText(L["What members read first on My guild tax. A line starting with \"- \" gets an icon."])
    oui.text = W.TextArea(tc, Tax.SPEECH_MAX)
    oui.text:SetPoint("TOPLEFT", PAD, -60)
    oui.text:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    oui.text.box:SetScript("OnTextChanged", function(_, user)
        if user then ost.typed = true; oSync() end
    end)

    local lc = card(s, "INV_Misc_GroupNeedMore", L["WHO TAKES PART"])
    oui.who = lc
    oui.sum = W.Text(lc, "small", "inkMuted")
    oui.sum:SetPoint("TOPLEFT", PAD, -36)
    oui.sum:SetPoint("RIGHT", -PAD, 0)
    oui.list = W.List(lc, LIST_ROW, function(row)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("LEFT", 4, 0)
        row.last = W.Text(row, "small", "inkMuted", "RIGHT")
        row.last:SetPoint("RIGHT", -10, 0)
        row.last:SetWidth(90)
        row.total = W.Text(row, "body", "ink", "RIGHT")
        row.total:SetPoint("RIGHT", row.last, "LEFT", -8, 0)
        row.total:SetWidth(130)
        row.month = W.Text(row, "body", "goldBright", "RIGHT")
        row.month:SetPoint("RIGHT", row.total, "LEFT", -8, 0)
        row.month:SetWidth(140)
        row.rate = W.Text(row, "heading", "gold", "RIGHT")
        row.rate:SetPoint("RIGHT", row.month, "LEFT", -8, 0)
        row.rate:SetWidth(90)
        row.name:SetPoint("RIGHT", row.rate, "LEFT", -8, 0)
        row.name:SetWordWrap(false)
    end, function(row, r)
        row.name:SetText(Theme.ClassText(r.class, r.name))
        row.rate:SetText(r.rate > 0 and (r.rate .. " %") or Theme.Hex("muted", L["not for now"]))
        row.month:SetText(string.format(L["%s this month"], money(r.month)))
        row.total:SetText(string.format(L["%s in total"], money(r.paid)))
        row.last:SetText(r.last and W.Ago(r.last) or "-")
    end)
    oui.list:SetPoint("TOPLEFT", PAD, -56)
    oui.list:SetPoint("BOTTOMRIGHT", -8, 8)
    oui.none = W.Text(lc, "body", "inkMuted", "CENTER")
    oui.none:SetPoint("CENTER", oui.list, "CENTER")
    W.FitWidth(oui.none, 380)
    oui.none:SetWordWrap(true)
    oui.none:SetText(L["Nobody answered yet. Members choose in My hub > My guild tax."])
    local function redraw()
        if ns.Window.Current() == "officers/tax" and page:IsVisible() then ns.Coalesce("tax.officers", 0.3, oFill) end
    end
    s:HookScript("OnSizeChanged", redraw)
    ns.Bus.On("Tax.Changed", redraw)
end

ns.Window.AddPage({ section = "officers", key = "tax", title = "Guild tax", order = 25,
    visible = function() return ns.Rules.CanEdit() end, build = oBuild, show = function() oFill() end,
    leave = function()
        if oDirty() and ns.Toast then
            ns.Toast.Show(L["Guild tax not saved"], L["You changed the rules but did not click Save for the guild. Click to go back."],
                function() ns.Window.Show("officers", "tax") end)
        end
    end })
