----------------------------------------------------------------------
-- Angry Owl Nest - Guild > Raid briefing (D147, Kawa 2026-12-24)
--
-- Everyone: the briefing the raid leader published (reminders, the boss's
-- positions drawing, extra slides). The page opens by itself when it comes.
-- Leader, assistants, officers: a PREPARE card on the left (boss, reminders,
-- extra slides, Publish to the raid); the right side is what the raid sees.
-- Module: Modules/Briefing.lua.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local BR, RC, GR = ns.Briefing, ns.RaidCheck, ns.GuideReader

local ui = {}
local st = { pick = nil, published = false, slides = 0 }
local PAD = 14
local EDIT_W = 400
local REM_H, SLIDE_H = 150, 96

local function isOpen() return ns.Window.Current and ns.Window.Current() == "guild/briefing" end

local function splitLines(text, max)
    local out = {}
    for line in ((text or ""):gsub("\r", "") .. "\n"):gmatch("(.-)\n") do
        line = ns.Util.CleanText(line, BR.LINE_MAX)
        if line and line ~= "" and #out < max then out[#out + 1] = line end
    end
    return out
end

-- What the leader typed: { x = lines, s = { { h, x } } }.
local function typed()
    local d = { x = splitLines(ui.rem:GetText(), BR.MAX_LINES), s = {} }
    for i = 1, st.slides do
        local sl = ui.slides[i]
        d.s[#d.s + 1] = { h = sl.title:GetText(), x = splitLines(sl.text:GetText(), BR.MAX_LINES) }
    end
    return BR.Clean(d)
end

----------------------------------------------------------------------
-- The briefing as the raid sees it (right side)
----------------------------------------------------------------------
local cards = {}
local function card(i)
    local c = cards[i]
    if not c then
        c = W.Card(ui.child)
        c.head = W.Text(c, "heading", "gold")
        c.head:SetPoint("TOPLEFT", PAD, -PAD)
        c.head:SetPoint("RIGHT", -PAD, 0)
        c.head:SetJustifyH("LEFT")
        c.body = W.Text(c, "title", "ink")
        c.body:SetPoint("TOPLEFT", c.head, "BOTTOMLEFT", 0, -10)
        c.body:SetWordWrap(true)
        c.body:SetJustifyH("LEFT")
        c.body:SetJustifyV("TOP")
        if c.body.SetSpacing then c.body:SetSpacing(6) end
        c.pic = c:CreateTexture(nil, "ARTWORK")
        c.pic:Hide()
        cards[i] = c
    end
    return c
end

local function bullets(lines)
    local out = {}
    for _, line in ipairs(lines or {}) do
        out[#out + 1] = Theme.Hex("gold", "-") .. " " .. (line:gsub("^%-%s*", ""))
    end
    return table.concat(out, "\n")
end

-- One card at (x, y): heading, text (big), optional drawing. Returns the next y.
local function place(i, x, y, w, head, text, map, style)
    local c = card(i)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", x, -y)
    c:SetWidth(w)
    c.head:SetText(head or "")
    c.body:SetFont(Theme.FONT_BODY, Theme.SIZE[style or "title"], "")
    c.body:SetWidth(w - 2 * PAD)
    c.body:SetText(text or "")
    local th = (text and text ~= "") and (c.body:GetStringHeight() or 0) or 0
    local h = PAD + 18 + (th > 0 and (10 + th) or 0)
    if map then
        local pw = math.min(GR.MAP_W, w - 2 * PAD)
        local ph = math.floor(pw * GR.MAP_H / GR.MAP_W)
        c.pic:SetTexture(GR.MAP_DIR .. map)
        c.pic:SetTexCoord(0, 1, 0, GR.MAP_H / GR.MAP_TEX)
        c.pic:ClearAllPoints()
        c.pic:SetPoint("TOPLEFT", PAD, -(h + 8))
        c.pic:SetSize(pw, ph)
        c.pic:Show()
        h = h + 8 + ph
    else
        c.pic:Hide()
    end
    c:SetHeight(h + PAD)
    c:Show()
    return y + h + PAD + W.COL_GAP / 2
end

local function fillView(x, w)
    local leader = RC.IsLeader()
    local b, d, note
    if leader and st.pick then
        b, d = st.pick, typed()
        local last = BR.Last()
        note = (st.published and last and last.b == b)
            and string.format(L["Published at %s. Change it and publish again any time."], ns.Util.Clock(last.at))
            or L["Preview: what the raid will see. Not published yet."]
    else
        local last = BR.Last()
        if last then
            b, d = last.b, { x = last.x, s = last.s or {} }
            note = string.format(L["From %s at %s."], last.by or "?", ns.Util.Clock(last.at))
        end
    end
    local n, y = 0, 0
    if not d then
        n = n + 1
        y = place(n, x, y, w, L["RAID BRIEFING"], L["No briefing yet. Before a pull, your raid leader publishes one: "
            .. "this page then opens by itself, with the reminders and the positions drawing."], nil, "body")
    else
        local page = b and ns.Guides.Get(b)
        local name = page and page.name or (BR.Last() and BR.Last().n) or "?"
        n = n + 1
        y = place(n, x, y, w, string.format(L["BEFORE THE PULL: %s"], name:upper()), Theme.Hex("muted", note or ""), nil, "body")
        if #d.x > 0 then
            n = n + 1
            y = place(n, x, y, w, L["REMEMBER"], bullets(d.x))
        end
        if page and page.map then
            n = n + 1
            y = place(n, x, y, w, L["POSITIONS"], nil, page.map)
        end
        for i, sl in ipairs(d.s or {}) do
            n = n + 1
            y = place(n, x, y, w, string.format(L["SLIDE %d: %s"], i + 1, (sl.h or ""):upper()), bullets(sl.x))
        end
    end
    for i = n + 1, #cards do cards[i]:Hide() end
    return y
end

----------------------------------------------------------------------
-- PREPARE (leader only, left side)
----------------------------------------------------------------------
local function status(text, color) ui.status:SetText(Theme.Hex(color or "muted", text or "")) end

local function loadDraft()
    local d = BR.Draft(st.pick)
    ui.rem:SetText(table.concat(d.x, "\n"))
    st.slides = #d.s
    for i, sl in ipairs(ui.slides) do
        local s = d.s[i]
        sl.title:SetText(s and s.h or "")
        sl.text:SetText(s and table.concat(s.x, "\n") or "")
    end
    st.published = false
end

local layout

local function pick(id)
    st.pick = id
    loadDraft()
    status("")
    layout()
end

local function step(dir)
    local bosses = BR.Bosses()
    if #bosses == 0 then return end
    local idx = 0
    for i, b in ipairs(bosses) do if b.id == st.pick then idx = i end end
    idx = ((idx - 1 + dir) % #bosses) + 1
    pick(bosses[idx].id)
end

local function changed()
    st.published = false
    ns.Coalesce("briefing.preview", 0.4, function() if isOpen() then layout() end end)
end

local function buildEditor(parent)
    local e = W.Card(parent)
    ui.edit = e
    local head = W.Text(e, "heading", "gold")
    head:SetPoint("TOPLEFT", PAD, -PAD)
    head:SetText(L["PREPARE"])
    local only = W.Text(e, "small", "inkMuted")
    only:SetPoint("LEFT", head, "RIGHT", 10, 0)
    only:SetText(L["Only you see this part."])

    local prev = W.Button(e, "<", "ghost", function() step(-1) end)
    prev:SetWidth(28)
    prev:SetPoint("TOPLEFT", PAD, -(PAD + 26))
    local nxt = W.Button(e, ">", "ghost", function() step(1) end)
    nxt:SetWidth(28)
    nxt:SetPoint("LEFT", prev, "RIGHT", 4, 0)
    ui.boss = W.Text(e, "heading", "ink")
    ui.boss:SetPoint("LEFT", nxt, "RIGHT", 10, 0)
    ui.boss:SetPoint("RIGHT", e, "RIGHT", -PAD, 0)
    ui.boss:SetJustifyH("LEFT")

    ui.remLabel = W.Text(e, "label", "inkMuted")
    ui.remLabel:SetText(string.format(L["REMINDERS: one per line, %d at most"], BR.MAX_LINES))
    ui.rem = W.TextArea(e, BR.MAX_LINES * (BR.LINE_MAX + 1))
    ui.rem.box:SetScript("OnTextChanged", function(_, user) if user then changed() end end)

    ui.slides = {}
    for i = 1, BR.SLIDES do
        local sl = {}
        sl.label = W.Text(e, "label", "inkMuted")
        sl.label:SetText(string.format(L["SLIDE %d"], i + 1))
        sl.remove = W.Button(e, L["Remove"], "ghost", function()
            -- Move the next slides up, then drop the last one.
            for j = i, st.slides - 1 do
                ui.slides[j].title:SetText(ui.slides[j + 1].title:GetText())
                ui.slides[j].text:SetText(ui.slides[j + 1].text:GetText())
            end
            local lastSl = ui.slides[st.slides]
            lastSl.title:SetText("")
            lastSl.text:SetText("")
            st.slides = st.slides - 1
            changed()
            layout()
        end)
        sl.remove:SetWidth(80)
        sl.title = W.Input(e, L["Title, e.g. Phase 2 positions"])
        sl.title:SetMaxLetters(BR.TITLE_MAX)
        sl.title:SetScript("OnTextChanged", function(_, user) if user then changed() end end)
        sl.text = W.TextArea(e, BR.MAX_LINES * (BR.LINE_MAX + 1))
        sl.text.box:SetScript("OnTextChanged", function(_, user) if user then changed() end end)
        ui.slides[i] = sl
    end
    ui.add = W.Button(e, L["Add a slide"], "ghost", function()
        if st.slides < BR.SLIDES then st.slides = st.slides + 1; changed(); layout() end
    end)
    ui.add:SetWidth(120)

    ui.publish = W.Button(e, L["Publish to the raid"], "primary", function()
        local ok, why = BR.Publish(st.pick, typed())
        if ok then
            st.published = true
            ui.publish:Confirm(L[why] or why)
            status(L[why] or why, "success")
        else
            status(L[why] or why, "danger")
        end
        layout()
    end)
    ui.reset = W.Button(e, L["Back to the guide text"], "ghost", function()
        BR.ResetDraft(st.pick)
        loadDraft()
        status(L["Guide text back."])
        layout()
    end)
    ui.chat = W.Button(e, L["Post the reminders in raid chat"], "ghost", function()
        local channel = (IsInRaid and IsInRaid()) and "RAID"
            or ((GetNumGroupMembers and GetNumGroupMembers() > 0) and "PARTY") or nil
        local d, page = typed(), st.pick and ns.Guides.Get(st.pick)
        if not channel then status(L["Not in a group."], "danger"); return end
        if #d.x == 0 or not page then return end
        local ok, why = ns.Chat("[Angry Owl] " .. (page.name or ""), channel)
        if not ok then status(L[why] or why, "danger"); return end
        for _, line in ipairs(d.x) do ns.Chat(line, channel) end
    end)
    ui.status = W.Text(e, "small", "inkMuted")
    ui.status:SetWordWrap(true)
    ui.status:SetJustifyH("LEFT")
end

-- The PREPARE card, top to bottom. Returns its height.
local function layoutEditor(w)
    local e, inner = ui.edit, w - 2 * PAD
    e:SetWidth(w)
    local page = st.pick and ns.Guides.Get(st.pick)
    ui.boss:SetText(page and Theme.Hex("gold", page.name) or Theme.Hex("muted", L["Pick a boss"]))
    local y = PAD + 26 + 24 + 14
    local function at(f, h, x)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", e, "TOPLEFT", x or PAD, -y)
        if h then f:SetSize(inner - ((x or PAD) - PAD), h) end
    end
    at(ui.remLabel); y = y + 16
    at(ui.rem, REM_H); y = y + REM_H + 14
    for i, sl in ipairs(ui.slides) do
        local on = i <= st.slides
        for _, f in ipairs({ sl.label, sl.remove, sl.title, sl.text }) do f:SetShown(on) end
        if on then
            at(sl.label)
            sl.remove:ClearAllPoints()
            sl.remove:SetPoint("TOPRIGHT", e, "TOPRIGHT", -PAD, -(y - 4))
            y = y + 22
            at(sl.title, 24); y = y + 30
            at(sl.text, SLIDE_H); y = y + SLIDE_H + 14
        end
    end
    ui.add:SetShown(st.slides < BR.SLIDES)
    if st.slides < BR.SLIDES then at(ui.add); ui.add:SetWidth(120); y = y + 34 end
    W.Row({ ui.publish, ui.reset }, inner, 26, 8, function(f) f:SetPoint("TOPLEFT", e, "TOPLEFT", PAD, -y) end)
    y = y + 34
    at(ui.chat); ui.chat:SetSize(inner, 24); y = y + 32
    at(ui.status); ui.status:SetWidth(inner)
    y = y + math.max(14, ui.status:GetStringHeight() or 14) + PAD
    e:SetHeight(y)
    return y
end

function layout()
    if not ui.scroll then return end
    local full = (ui.scroll:GetWidth() or 0)
    if full < 200 then full = 900 end
    ui.child:SetWidth(full)
    local leader = RC.IsLeader()
    ui.edit:SetShown(leader)
    local h1, x = 0, 0
    if leader then
        if not st.pick then
            local cur = BR.Current() or BR.Bosses()[1]
            if cur then st.pick = cur.id; loadDraft() end
        end
        h1 = layoutEditor(EDIT_W)
        x = EDIT_W + W.COL_GAP
    end
    local h2 = fillView(x, math.max(300, math.min(760, full - x)))
    ui.child:SetHeight(math.max(h1, h2) + 8)
end

local function build(page)
    ui.scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    ui.scroll:SetPoint("TOPLEFT", 0, 0)
    ui.scroll:SetPoint("BOTTOMRIGHT", -24, 0)
    ui.child = CreateFrame("Frame", nil, ui.scroll)
    ui.child:SetSize(10, 10)
    ui.scroll:SetScrollChild(ui.child)
    buildEditor(ui.child)
    ui.edit:SetPoint("TOPLEFT", 0, 0)
    -- The game sizes the scroll while the page is built: layout copes with no pick yet.
    ui.scroll:SetScript("OnSizeChanged", function() if ui.edit then layout() end end)
end

ns.Window.AddPage({ section = "guild", key = "briefing", title = "Raid briefing", order = 19, group = "Raid leading",
    build = build, show = function() layout() end })
ns.Bus.On("Briefing.Changed", function() if isOpen() then layout() end end)
