----------------------------------------------------------------------
-- Angry Owl Nest - The page a member must fill in (D166, Kawa 2027-01-02)
--
-- One thing at a time, the same page: spec, usual week, raids of the next 7
-- days (Modules/MustDo.lua says which). Window.Gate keeps the window here
-- until nothing is missing; Save goes on to the next one, then My agenda.
-- Not in the page column.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local M, E, C = ns.MustDo, ns.Events, ns.Characters
local I = "Interface\\Icons\\"
local HEAD_H, GAP, ROW_H, BAR_H = 62, 10, 104, 46

local STEPS = {
    spec = { icon = I .. "INV_Misc_Book_11", title = "YOUR SPEC", save = "Save my spec" },
    week = { icon = I .. "INV_Misc_PocketWatch_01", title = "YOUR USUAL WEEK",
        text = "The officers plan raids with it. Paint the hours you can usually play (click and drag), then click Save." },
    raids = { icon = I .. "INV_Letter_15", title = "RAIDS THAT WAIT FOR YOUR ANSWER", save = "Save my answers",
        text = "They start within 7 days. \"Can't\" is a good answer too: the officers need to know." },
}

local ui, st = {}, { spec = nil, raids = {} }       -- st: what is picked, not saved yet

----------------------------------------------------------------------
-- Spec of the character being played
----------------------------------------------------------------------
-- The draft: the tree read from the talents is picked already, one click on Save is enough.
local function specDraft()
    local me = C.Me()
    if not me then return nil end
    if not (st.spec and st.spec.key == me.key) then
        local _, class = UnitClass("player")
        local ok, sp = pcall(C.ReadSpec, class)
        st.spec = { key = me.key, name = me.name, class = class, list = ok and sp and sp.t and sp.t <= 3 and { sp.t } or {} }
    end
    return st.spec
end

local function pickSpec(t)
    local d = specDraft()
    if not d then return end
    local out, had = {}, false
    for _, x in ipairs(d.list) do if x == t then had = true else out[#out + 1] = x end end
    if not had then
        out[#out + 1] = t
        if #out > C.MAX_SPECS then table.remove(out, 1) end      -- the oldest pick drops, as on My characters
    end
    d.list = out
    ui.fill()
end

local function buildSpec(page)
    local c = W.Card(page)
    c:SetHeight(150)
    c.who = W.Text(c, "title", "ink")
    c.who:SetPoint("TOPLEFT", 16, -16)
    c.btns = {}
    for t = 1, 3 do
        local b = W.Button(c, "", "ghost", function() pickSpec(t) end)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(36, 36)
        b.icon:SetPoint("LEFT", 12, 0)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", b.icon, "RIGHT", 10, 0)
        b.label:SetPoint("RIGHT", -8, 0)
        b.label:SetJustifyH("LEFT")
        c.btns[t] = b
    end
    c:SetScript("OnSizeChanged", function(self)
        local w = math.min(260, math.floor(((self:GetWidth() or 0) - 32 - 20) / 3))
        if w > 0 then W.Row(self.btns, 3 * w + 20, 64, 10, function(b) b:SetPoint("TOPLEFT", 16, -56) end) end
    end)
    return c
end

local function fillSpec()
    local d = specDraft()
    if not d then return end
    ui.spec.who:SetText(Theme.ClassText(d.class, d.name))
    for t, b in ipairs(ui.spec.btns) do
        local s, rank = C.SpecOf(d.class, t), nil
        for i, x in ipairs(d.list) do if x == t then rank = i end end
        b.icon:SetTexture(ns.PlayerView.TreeIcon(d.class, t))
        b.label:SetText((s.n or "") .. "\n" .. Theme.Hex("muted", L[s.r] .. (rank and ("  -  " .. (rank == 1 and L["main spec"] or L["second spec"])) or "")))
        b:SetBorderColor(rank and "gold" or "line")
    end
    ui.bar.save:SetDisabled(#d.list == 0)
    ui.bar.state:SetText(#d.list > 0 and Theme.Hex("goldBright", L["Not saved yet: click Save my spec."]) or L["Pick 1 or 2 specs."])
end

----------------------------------------------------------------------
-- Raids
----------------------------------------------------------------------
local function roleOf(ch)
    local t = C.Specs(ch.key)[1]
    return t and C.SpecOf(ch.class, t).r or "dps"
end

-- Who comes by default: my main, else the one I play, if high enough.
local function raidDraft(ev)
    local id = ev.key .. "@" .. ev.at
    local d = st.raids[id]
    local chars = M.CharsFor(ev)
    if not d then
        local main = ns.Store.Account().main
        d = { char = chars[1] }
        for _, ch in ipairs(chars) do if ch.key == main then d.char = ch end end
        d.role = roleOf(d.char)
        st.raids[id] = d
    end
    return d, chars
end

local function smallBtn(row, text, fn, tip)
    local b = W.Button(row, text, "ghost", function()
        st.err = nil
        fn(row.ev, raidDraft(row.ev))
        ui.fill()
    end)
    b:SetSize(1, 24)
    b.tooltip = tip
    return b
end

local function buildRow()
    local r = W.Card(ui.child)
    r:SetHeight(ROW_H)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(36, 36)
    r.icon:SetPoint("TOPLEFT", 12, -12)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.every = smallBtn(r, "", function(_, d) d.every = not d.every end, L["The same answer for every week of this raid. You can change a week in Guild > Calendar."])
    r.every:SetSize(120, 24)
    r.every:SetPoint("TOPRIGHT", -12, -10)
    r.title = W.Text(r, "heading", "gold")
    r.title:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, 0)
    r.title:SetPoint("RIGHT", r.every, "LEFT", -10, 0)
    r.title:SetJustifyH("LEFT")
    r.title:SetWordWrap(false)
    r.text = W.Text(r, "small", "ink")
    r.text:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -6)
    r.text:SetPoint("RIGHT", r.every, "LEFT", -10, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.answers, r.roles, r.line = {}, {}, {}
    for i, k in ipairs(E.CHOICES) do
        r.answers[k] = smallBtn(r, L[k], function(_, d) d.s = k end,
            k == "bench" and L["As a reserve: you can fill in if someone is missing."] or nil)
        r.line[i] = r.answers[k]
    end
    for i, k in ipairs(E.ROLES) do
        r.roles[k] = smallBtn(r, L[k], function(_, d) d.role = k end)
        r.line[4 + i] = r.roles[k]
    end
    r.as = smallBtn(r, "", function(_, d, chars)
        for i, ch in ipairs(chars) do
            if ch.key == d.char.key then d.char = chars[i % #chars + 1]; break end
        end
        d.role = roleOf(d.char)
    end, L["Click to sign up another of your characters."])
    r.line[8] = r.as
    return r
end

-- Answers, roles, character on one line: a third, a quarter, the rest.
local function placeRow(r, width)
    local a, b = math.floor((width - 72) * 0.115), math.floor((width - 72) * 0.085)
    local x = 12
    for i, f in ipairs(r.line) do
        local w = i <= 4 and a or i <= 7 and b or (width - 12 - x)
        f:ClearAllPoints()
        f:SetPoint("BOTTOMLEFT", x, 12)
        f:SetWidth(w)
        x = x + w + ((i == 4 or i == 7) and 18 or 6)
    end
end

local function fillRaids()
    local list, picked = M.Raids(), 0
    local width = math.max(300, ui.scroll:GetWidth() or 0)
    ui.child:SetSize(width, math.max(1, #list * (ROW_H + GAP)))
    for i, ev in ipairs(list) do
        local r = ui.rows[i] or buildRow()
        ui.rows[i] = r
        local d, chars = raidDraft(ev)
        -- The characters can change (another one levelled up or left): keep a valid one.
        local still = false
        for _, ch in ipairs(chars) do if ch.key == d.char.key then still = true end end
        if not still then d.char = chars[1] end
        r.ev = ev
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -(i - 1) * (ROW_H + GAP))
        r:SetWidth(width)
        placeRow(r, width)
        r.icon:SetTexture(ns.CalendarIcon(ev))
        r.title:SetText(ev.title)
        local days = ns.EarlyBonus.DaysBefore(ns.Util.Now(), ev.at)
        local cfg = ns.EarlyBonus.Get()
        local early, color = ns.EarlyBonus.Line(cfg, ev.kind, ev.at, nil)
        r.text:SetText(Theme.Hex("goldPale", E.WhenServer(ev.at))
            .. (days > 1 and Theme.Hex("muted", "  -  " .. string.format(L["in %d days"], days)) or "")
            .. Theme.Hex("muted", string.format("  -  " .. L["%d signed up"], #ev.going))
            .. (early and ("\n" .. Theme.Hex(color, early)) or ev.note and ("\n" .. Theme.Hex("muted", ev.note)) or ""))
        r.every:SetShown(ev.weekly == true)
        r.every.label:SetText(W.Tick(d.every, L["Every week"]))
        for k, b in pairs(r.answers) do b:SetBorderColor(d.s == k and "gold" or "line") end
        for k, b in pairs(r.roles) do
            b:SetBorderColor(d.role == k and d.s ~= "no" and "gold" or "line")
            b:SetDisabled(d.s == "no")
        end
        r.as.label:SetText(Theme.ClassText(d.char.class, d.char.name) .. (#chars > 1 and Theme.Hex("goldPale", "  " .. L["- change"]) or ""))
        r.as:SetDisabled(d.s == "no" or #chars < 2)
        if d.s then picked = picked + 1 end
        r:Show()
    end
    for i = #list + 1, #ui.rows do ui.rows[i]:Hide() end
    ui.bar.save:SetDisabled(picked == 0)
    ui.bar.state:SetText(st.err and Theme.Hex("danger", st.err)
        or picked == 0 and L["Pick an answer for each raid."]
        or Theme.Hex("goldBright", string.format(L["%d of %d answered. Not saved yet: click Save my answers."], picked, #list)))
end

----------------------------------------------------------------------
-- The page
----------------------------------------------------------------------
local function save()
    st.err = nil
    if ui.step == "spec" then
        local d = specDraft()
        if not d or #d.list == 0 then return end
        C.SetSpecs(d.key, d.list)
        st.spec = nil
    elseif ui.step == "raids" then
        for _, ev in ipairs(M.Raids()) do
            local id = ev.key .. "@" .. ev.at
            local d = st.raids[id]
            if d and d.s then
                local ok, err = E.Answer(ev.key, d.s, d.role, d.char.key, ev.at, (ev.weekly and d.every) or nil)
                if ok then st.raids[id] = nil else st.err = err and (L[err] or err) or L["Not saved. Try again."] end
            end
        end
    end
    ns.Window.Next()
end

local function show()
    local list = M.List()
    local step = list[1]
    -- Filled in elsewhere (Discord, another character), or a raid group just formed: on with the rest.
    if not step or not M.Locked() then
        ns.After(0, function() if ns.Window.Current() == "character/mustdo" and not M.Locked() then ns.Window.Next() end end)
        if not step then return end
    end
    ui.step = step
    local s = STEPS[step]
    ui.head.icon:SetTexture(s.icon)
    ui.head.title:SetText(L[s.title])
    ui.head.text:SetText(s.text and L[s.text] or L["The officers build the raids with it. Pick 1 or 2 talent trees, your main one first, then click Save my spec."])
    ui.head.left:SetText(#list > 1 and string.format(L["%d things to fill in"], #list) or L["Last thing to fill in"])
    ui.spec:SetShown(step == "spec")
    ui.scroll:SetShown(step == "raids")
    ui.week:SetShown(step == "week")
    ui.bar:SetShown(step ~= "week")                 -- the week has its own Save, above the grid
    if s.save and not ui.bar.save.restLabel then ui.bar.save.label:SetText(L[s.save]) end
    ui.bar:ClearAllPoints()
    if step == "spec" then                          -- right under the specs
        ui.bar:SetPoint("TOPLEFT", ui.spec, "BOTTOMLEFT", 0, -GAP)
        ui.bar:SetPoint("RIGHT", ui.page, "RIGHT", 0, 0)
    else
        ui.bar:SetPoint("BOTTOMLEFT", 0, 0)
        ui.bar:SetPoint("BOTTOMRIGHT", 0, 0)
    end
    if step == "week" then
        local V = ns.AvailabilityView
        local card = V.Card(ui.week)
        card:SetWidth(V.Fit(ui.week:GetWidth()))
        V.Mine()
        V.Show()
    end
    ui.fill()
end

function ui.fill()
    if ui.step == "spec" then fillSpec() elseif ui.step == "raids" then fillRaids() end
end

local function build(page)
    ui.page, ui.rows = page, {}
    local h = W.Card(page)
    h:SetPoint("TOPLEFT")
    h:SetPoint("TOPRIGHT")
    h:SetHeight(HEAD_H)
    h.icon = h:CreateTexture(nil, "ARTWORK")
    h.icon:SetSize(36, 36)
    h.icon:SetPoint("LEFT", 14, 0)
    h.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    h.left = W.Text(h, "heading", "goldBright", "RIGHT")
    h.left:SetPoint("TOPRIGHT", -14, -13)
    h.title = W.Text(h, "title", "gold")
    h.title:SetPoint("TOPLEFT", h.icon, "TOPRIGHT", 12, 0)
    h.text = W.Text(h, "body", "ink")
    h.text:SetPoint("TOPLEFT", h.title, "BOTTOMLEFT", 0, -5)
    h.text:SetPoint("RIGHT", -14, 0)
    h.text:SetJustifyH("LEFT")
    h.text:SetWordWrap(false)
    ui.head = h

    ui.spec = buildSpec(page)
    ui.spec:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -GAP)
    ui.spec:SetPoint("RIGHT")

    ui.week = CreateFrame("Frame", nil, page)
    ui.week:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -GAP)
    ui.week:SetPoint("BOTTOMRIGHT")

    ui.bar = W.ActionBar(page, "", save)
    ui.bar:SetHeight(BAR_H)
    ui.scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    ui.scroll:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -GAP)
    ui.scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -26, BAR_H + GAP)
    ui.child = CreateFrame("Frame", nil, ui.scroll)
    ui.child:SetSize(10, 10)
    ui.scroll:SetScrollChild(ui.child)
    page:SetScript("OnSizeChanged", function()
        if page:IsShown() and ui.step then ns.Coalesce("mustdo.fit", 0.1, show) end
    end)
    ns.Bus.On("MustDo.Changed", function()
        if ns.Window.Current() == "character/mustdo" then ns.Coalesce("mustdo.show", 0.2, show) end
    end)
end

ns.Window.AddPage({ section = "character", key = "mustdo", title = "To fill in", order = 99, inColumn = false,
    visible = function() return M.Locked() end, build = build, show = show })
