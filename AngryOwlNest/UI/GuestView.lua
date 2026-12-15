----------------------------------------------------------------------
-- Angry Owl Nest - Friend of the guild panel (redrawn 0.27.0, Kawa 2026-12-15)
--
-- What a player outside the guild sees (/nest, the minimap owl). Same look
-- as the guild window (docs/UI.md): a menu card on the left, the picked
-- page on the right, linked by the gold thread, everything in gold cards.
--
--   Events       the events the guild opened to friends: Yes / Maybe / No,
--                a role, loot reserves, who signed up (as members see it)
--   Post an event  my own events (raids only for trusted friends)
--   Recruitment  the guild's recruitment text + Apply (officers read it)
--   Guides       the raid and dungeon guides (their own window)
--   Rules        the friends' rules I accepted
--
-- Before anything else, the guild's friends of the guild rules (D67): they
-- cover the panel until "I have read and accept these rules".
-- Data and messages: Modules/Guests.lua.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local GuestView = {}
ns.GuestView = GuestView

local I = "Interface\\Icons\\"
local frame
local st = { selected = nil, page = "events", kind = "dungeon", day = 1, min = 20 * 60, weekly = false,
    inst = nil, sr = 0 }

local MENU = {
    { key = "events", name = "Events", icon = I .. "INV_Misc_Note_01" },
    { key = "post", name = "Post an event", icon = I .. "INV_Scroll_03" },
    { key = "recruit", name = "Recruitment", icon = I .. "INV_Crown_01" },
    { key = "guides", name = "Guides", icon = I .. "INV_Misc_Book_09" },
    { key = "rules", name = "Rules", icon = I .. "INV_Scroll_08" },
}

local function events() return ns.Guests.Live() end
local function find(key)
    for _, e in ipairs(events()) do if e.k == key then return e end end
end

local function statusText()
    local s, gs = ns.Guests.status, ns.Guests.State()
    if s ~= "asking" and ns.Guests.Revoked() then
        return Theme.Hex("danger", string.format(L["Access removed: the officers of %s removed your access to their events."], gs.guild or "?"))
    end
    if s == "asking" then return Theme.Hex("goldPale", L["Asking the guild..."]) end
    if s == "nobody" then return Theme.Hex("goldBright", L["Nobody answered. Your contact must be online with the add-on."]) end
    if s == "nocontact" or #gs.contacts == 0 then
        return L["Type the name of the guild member who invited you, then click Connect."]
    end
    if gs.at then return string.format(L["Updated %s"], W.Ago(gs.at)) end
    return ""
end

----------------------------------------------------------------------
-- Pages
----------------------------------------------------------------------
local function fillEvents()
    local f = frame
    local items = {}
    for _, e in ipairs(events()) do items[#items + 1] = e end
    f.list:SetItems(items)
    f.none:SetShown(#items == 0)
    local e = st.selected and find(st.selected)
    f.detail:SetShown(e ~= nil)
    local picked
    for _, row in ipairs(f.list.rows or {}) do if row:IsShown() and row.item and row.item.k == st.selected then picked = row end end
    f.thread2:Link(picked, e and f.detail or nil)
    if not e then return end
    local mine = ns.Guests.MyAnswer(e.k)
    f.dTitle:SetText(Theme.Hex("goldPale", (e.kd and L[e.kd]:upper() or "") .. "  ") .. e.t .. (e.x and Theme.Hex("muted", "  " .. L["(cancelled)"]) or ""))
    f.dWhen:SetText(ns.Events.When(e.at) .. (e.d and string.format(L[", about %d min"], e.d) or "")
        .. (e.w and Theme.Hex("muted", "  " .. L["(every week)"]) or "")
        .. (e.by and ("   " .. Theme.Hex("muted", string.format(L["Posted by %s"], e.by))) or ""))
    f.dNote:SetText(e.n or "")
    for k, b in pairs(f.answers) do
        b:SetBorderColor(mine and mine.s == k and "gold" or "line")
        b:SetDisabled(e.x == true)
    end
    for k, b in pairs(f.roles) do b:SetBorderColor(mine and mine.r == k and "gold" or "line") end
    local res = (e.sr or 0) > 0 or #(e.hr or {}) > 0
    f.loot:SetShown(res and not e.x)
    f.loot.label:SetText((e.sr or 0) > 0 and string.format(L["Reserve loot (%d / %d)"], mine and mine.sr and #mine.sr or 0, e.sr)
        or L["Loot list (hard reserves)"])
    -- Who signed up (sent by members from 0.9.0-dev95 on; older ones send counts only).
    local people, roles = e.p or {}, { tank = 0, heal = 0, dps = 0 }
    for _, x in ipairs(people) do if not x.m and x.r and roles[x.r] then roles[x.r] = roles[x.r] + 1 end end
    f.count:SetText(string.format(e.max and L["%d going / %d"] or L["%d going"], e.y, e.max or 0)
        .. (e.p and ("   " .. Theme.Hex("muted", string.format(L["T %d  H %d  D %d"], roles.tank, roles.heal, roles.dps))) or ""))
    f.people:SetItems(people)
    f.noPeople:SetShown(#people == 0)
    f.noPeople:SetText(e.p and L["Nobody yet."] or L["The list shows once a member updates the add-on."])
end

local function instances()
    local out = {}
    for _, x in ipairs(ns.Loot.Instances()) do
        if (st.kind == "raid") == (x.r == true) then out[#out + 1] = x end
    end
    return out
end

local function postWhen()
    local h, m = math.floor(st.min / 60), st.min % 60
    return ns.Events.TimeAt(st.day, string.format("%d:%02d", h, m))
end

local function fillPost()
    local f = frame
    local gs = ns.Guests.State()
    for k, b in pairs(f.kinds) do
        b:SetBorderColor(st.kind == k and "gold" or "line")
        b:SetDisabled(not ns.Guests.CanPost(k))
    end
    f.kindHint:SetText(gs.trusted and Theme.Hex("goldPale", L["You are a trusted friend: you may post raids too."])
        or Theme.Hex("muted", L["Raids: only trusted friends (an officer picks them)."]))
    local at = postWhen()
    f.dayText:SetText(at and ns.Util.Day(at) or "?")
    f.timeText:SetText(at and ns.Util.Clock(at) or "?")
    f.weekly.label:SetText(W.Tick(st.weekly, L["Every week"]))
    local list = instances()
    local lootOn = st.kind == "raid" or st.kind == "dungeon"
    f.instRow:SetShown(lootOn)
    if lootOn then
        local cur = st.inst and ns.Loot.Get(st.inst)
        if cur and (cur.r == true) ~= (st.kind == "raid") then st.inst, cur = nil, nil end
        f.instText:SetText(cur and cur.n or Theme.Hex("muted", L["No loot table"]))
        f.instPrev:SetDisabled(#list == 0)
        f.instNext:SetDisabled(#list == 0)
        for n, b in pairs(f.srBtns) do
            b:SetBorderColor(st.sr == n and "gold" or "line")
            b:SetDisabled(cur == nil and n > 0)
        end
    end
    -- My events.
    local mine = ns.Guests.MyEvents()
    local lines = {}
    for _, e in ipairs(mine) do
        local w = ns.Events.Occurrence(e, ns.Util.Now())
        lines[#lines + 1] = { e = e, text = (e.x and Theme.Hex("muted", e.t .. "  " .. L["(cancelled)"]) or e.t)
            .. "\n" .. Theme.Hex("muted", ns.Events.When(w)) }
    end
    for i, row in ipairs(f.mine) do
        local x = lines[i]
        row:SetShown(x ~= nil)
        if x then
            row.item = x.e
            row.text:SetText(x.text)
            row.cancel.label:SetText(x.e.x and L["Bring back"] or L["Cancel"])
        end
    end
    f.noMine:SetShown(#lines == 0)
    f.mineCount:SetText(string.format(L["%d / %d"], #lines, ns.Events.GUEST_EVENTS))
end

local function fillRecruit()
    local f = frame
    local gs = ns.Guests.State()
    f.ad:SetText(gs.ad or Theme.Hex("muted", L["The officers have not written a recruitment text yet. You can still apply below."]))
    local text, at, received = ns.Guests.MyApplication()
    if text and not f.applyDirty then f.applyBox:SetText(text) end
    if text then
        f.applyStatus:SetText(received and Theme.Hex("success", string.format(L["Received by the guild (%s)."], W.Ago(at)))
            or Theme.Hex("goldPale", L["Sent: the guild gets it next time a member answers."]))
    elseif not f.applyMsg then
        f.applyStatus:SetText("")
    end
end

local function fillRules()
    local text, guild = ns.Guests.Charter()
    frame.rulesPageHead:SetText(string.format(L["Rules for friends of %s"], guild or "?"))
    frame.rulesPage:SetText(text or Theme.Hex("muted", L["No rules yet: connect to the guild first."]))
end

local PAGES = { events = fillEvents, post = fillPost, recruit = fillRecruit, rules = fillRules }

local function fill()
    if not frame then return end
    local f = frame
    local gs = ns.Guests.State()
    local must = ns.Guests.MustSign() and not ns.Guests.Revoked()
    f.rules:SetShown(must)
    if must then
        local text, guild = ns.Guests.Charter()
        f.rulesHead:SetText(string.format(L["Rules for friends of %s"], guild or "?"))
        if f.rulesShown ~= text then f.rulesShown = text; f.rulesText:SetText(text or "") end
    end
    f.sub:SetText(gs.guild and string.format(L["Events of %s open to friends"], gs.guild)
        or L["Sign up for a guild's events without joining it."])
    f.status:SetText(statusText())
    local picked = {}
    for _, sp in ipairs(ns.Guests.MySpecs(f.specClass)) do picked[sp] = true end
    for _, b in ipairs(f.specs or {}) do b:SetBorderColor(picked[b.spec] and "gold" or "line") end
    local items = {}
    for _, m in ipairs(MENU) do
        items[#items + 1] = { key = m.key, name = L[m.name], icon = m.icon,
            count = m.key == "events" and #events() or (m.key == "post" and #ns.Guests.MyEvents()) or nil }
    end
    f.menu:Fill(items, st.page)
    for key, pg in pairs(f.pages) do pg:SetShown(key == st.page) end
    local pickedBtn
    for _, b in ipairs(f.menu.buttons) do if b:IsShown() and b.key == st.page then pickedBtn = b end end
    f.thread:Link(pickedBtn, f.pages[st.page] and f.pages[st.page].first or nil)
    if PAGES[st.page] then PAGES[st.page]() end
end
GuestView.Fill = fill

local function answer(status, role)
    local e = st.selected and find(st.selected)
    if not e or e.x then return end
    local mine = ns.Guests.MyAnswer(e.k)
    ns.Guests.Answer(e.k, status or (mine and mine.s) or "yes", role or (mine and mine.r))
    fill()
end

local function pick(key)
    if key == "guides" then ns.GuideReader.ShowWindow() return end
    st.page = key
    fill()
end

----------------------------------------------------------------------
-- Build
----------------------------------------------------------------------
local function card(parent)
    local c = W.Card(parent)
    return c
end

local function buildEvents(pg)
    local f = frame
    local listCard = card(pg)
    listCard:SetPoint("TOPLEFT")
    listCard:SetPoint("BOTTOMLEFT")
    listCard:SetWidth(300)
    pg.first = listCard
    f.list = W.List(listCard, 50, function(row)
        row.bg = W.Box(row, "glass", "line", "md")
        row.title = W.Text(row, "body")
        row.title:SetPoint("TOPLEFT", 10, -7)
        row.title:SetPoint("RIGHT", -8, 0)
        row.title:SetJustifyH("LEFT")
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", 10, 9)
        row.sub:SetPoint("RIGHT", -8, 0)
        row.sub:SetJustifyH("LEFT")
        row:SetScript("OnClick", function(self)
            st.selected = self.item and self.item.k
            fill()
        end)
    end, function(row, e)
        local mine = ns.Guests.MyAnswer(e.k)
        row:SetBorderColor(st.selected == e.k and "gold" or "line")
        row.title:SetText((e.x and Theme.Hex("muted", e.t) or e.t)
            .. (mine and Theme.Hex("success", "  " .. L[mine.s]) or ""))
        row.sub:SetText(ns.Events.When(e.at) .. "   "
            .. string.format(e.max and L["%d going / %d"] or L["%d going"], e.y, e.max or 0))
    end)
    f.list:SetPoint("TOPLEFT", 8, -8)
    f.list:SetPoint("BOTTOMRIGHT", -8, 8)
    f.none = W.Text(listCard, "small", "inkMuted", "CENTER")
    f.none:SetPoint("TOP", 0, -24)
    W.FitWidth(f.none, 260)
    f.none:SetWordWrap(true)
    f.none:SetText(L["No event open to friends yet."])

    local d = card(pg)
    d:SetPoint("TOPLEFT", listCard, "TOPRIGHT", W.COL_GAP, 0)
    d:SetPoint("BOTTOMRIGHT")
    f.detail = d
    local inner = CreateFrame("Frame", nil, d)
    inner:SetPoint("TOPLEFT", 14, -12)
    inner:SetPoint("BOTTOMRIGHT", -14, 12)
    f.dTitle = W.Text(inner, "heading", "gold")
    f.dTitle:SetPoint("TOPLEFT")
    f.dTitle:SetPoint("RIGHT")
    f.dTitle:SetJustifyH("LEFT")
    f.dWhen = W.Text(inner, "small", "inkMuted")
    f.dWhen:SetPoint("TOPLEFT", f.dTitle, "BOTTOMLEFT", 0, -6)
    f.dWhen:SetPoint("RIGHT")
    f.dWhen:SetJustifyH("LEFT")
    f.dNote = W.Text(inner, "body", "goldPale")
    f.dNote:SetPoint("TOPLEFT", f.dWhen, "BOTTOMLEFT", 0, -10)
    f.dNote:SetPoint("RIGHT")
    f.dNote:SetJustifyH("LEFT")
    f.dNote:SetWordWrap(true)
    f.answers, f.roles = {}, {}
    local list = {}
    for _, k in ipairs({ "yes", "maybe", "no" }) do
        f.answers[k] = W.Button(inner, L[k], "ghost", function() answer(k) end)
        list[#list + 1] = f.answers[k]
    end
    W.Row(list, 300, 28, 6, function(b) b:SetPoint("TOPLEFT", f.dNote, "BOTTOMLEFT", 0, -14) end)
    list = {}
    for _, k in ipairs(ns.Events.ROLES) do
        f.roles[k] = W.Button(inner, L[k], "ghost", function() answer(nil, k) end)
        list[#list + 1] = f.roles[k]
    end
    W.Row(list, 300, 28, 6, function(b) b:SetPoint("TOPLEFT", f.answers.yes, "BOTTOMLEFT", 0, -8) end)
    -- Loot reserves (D78): when the organiser turned them on.
    f.loot = W.Button(inner, L["Reserve loot"], "primary", function()
        local e = st.selected and find(st.selected)
        if e and ns.LootPicker then ns.LootPicker.Open(e.k) end
    end)
    f.loot:SetSize(300, 28)
    f.loot:SetPoint("TOPLEFT", f.roles[ns.Events.ROLES[1]], "BOTTOMLEFT", 0, -8)
    -- Who signed up: its own card, down to the hint.
    local hint = W.Text(inner, "small", "inkMuted")
    hint:SetPoint("BOTTOMLEFT")
    hint:SetPoint("RIGHT")
    hint:SetWordWrap(true)
    hint:SetJustifyH("LEFT")
    hint:SetText(L["The organiser sees your answer and invites you to the group at start time."])
    local who = card(inner)
    who:SetPoint("TOPLEFT", f.loot, "BOTTOMLEFT", 0, -14)
    who:SetPoint("RIGHT")
    who:SetPoint("BOTTOM", hint, "TOP", 0, 10)
    f.count = W.Text(who, "label", "goldPale")
    f.count:SetPoint("TOPLEFT", 10, -8)
    f.count:SetPoint("RIGHT", -10, 0)
    f.count:SetJustifyH("LEFT")
    f.people = W.List(who, 20, function(row)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", 2, 0)
        row.role = W.Text(row, "small", "inkMuted", "RIGHT")
        row.role:SetPoint("RIGHT", -8, 0)
    end, function(row, x)
        row.name:SetText(Theme.ClassText(x.c, x.n) .. (x.f and Theme.Hex("goldPale", "  " .. L["(friend)"]) or ""))
        row.role:SetText((x.r and L[x.r] or "") .. (x.m and ("  " .. L["maybe"]) or ""))
    end)
    f.people:SetPoint("TOPLEFT", f.count, "BOTTOMLEFT", 0, -6)
    f.people:SetPoint("BOTTOMRIGHT", -10, 8)
    f.noPeople = W.Text(who, "small", "inkMuted")
    f.noPeople:SetPoint("TOPLEFT", f.count, "BOTTOMLEFT", 0, -8)
    f.noPeople:SetPoint("RIGHT", -10, 0)
    f.noPeople:SetWordWrap(true)
    f.thread2 = W.GoldThread(pg)
end

local function stepper(parent, width, onPrev, onNext)
    local prev = W.Button(parent, "<", "ghost", onPrev)
    prev:SetSize(28, 28)
    local text = W.Text(parent, "body", "ink", "CENTER")
    text:SetWidth(width)
    text:SetPoint("LEFT", prev, "RIGHT", 6, 0)
    local nxt = W.Button(parent, ">", "ghost", onNext)
    nxt:SetSize(28, 28)
    nxt:SetPoint("LEFT", text, "RIGHT", 6, 0)
    return prev, text, nxt
end

local function buildPost(pg)
    local f = frame
    local form = card(pg)
    form:SetPoint("TOPLEFT")
    form:SetPoint("BOTTOMLEFT")
    form:SetWidth(470)
    pg.first = form
    local head = W.Text(form, "heading", "gold")
    head:SetPoint("TOPLEFT", 14, -12)
    head:SetText(L["POST AN EVENT"])
    local sub = W.Text(form, "small", "inkMuted")
    sub:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -4)
    sub:SetPoint("RIGHT", -14, 0)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(true)
    sub:SetText(L["The guild's members and friends see it in their calendar and sign up."])
    f.kinds = {}
    local list = {}
    for _, k in ipairs(ns.Events.KINDS) do
        f.kinds[k] = W.Button(form, L[k], "ghost", function() st.kind = k; fillPost() end)
        list[#list + 1] = f.kinds[k]
    end
    W.Row(list, 440, 28, 6, function(b) b:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -12) end)
    f.kindHint = W.Text(form, "small", "inkMuted")
    f.kindHint:SetPoint("TOPLEFT", list[1], "BOTTOMLEFT", 0, -6)
    f.title = W.Input(form, L["Title, e.g. Stratholme full run"], 440)
    f.title:SetPoint("TOPLEFT", f.kindHint, "BOTTOMLEFT", 0, -10)
    if f.title.SetMaxLetters then f.title:SetMaxLetters(ns.Events.TITLE_MAX) end
    -- Day and time: < > steppers (30 minutes a step).
    local dayLab = W.Text(form, "label", "goldPale")
    dayLab:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -14)
    dayLab:SetText(L["DAY"])
    local dp, dt = stepper(form, 150, function() st.day = math.max(0, st.day - 1); fillPost() end,
        function() st.day = math.min(ns.Events.PLAN_DAYS, st.day + 1); fillPost() end)
    dp:SetPoint("TOPLEFT", dayLab, "BOTTOMLEFT", 0, -4)
    f.dayText = dt
    local timeLab = W.Text(form, "label", "goldPale")
    timeLab:SetPoint("LEFT", dayLab, "LEFT", 250, 0)
    timeLab:SetText(L["TIME"])
    local tp, tt = stepper(form, 110, function() st.min = (st.min - 30) % 1440; fillPost() end,
        function() st.min = (st.min + 30) % 1440; fillPost() end)
    tp:SetPoint("TOPLEFT", timeLab, "BOTTOMLEFT", 0, -4)
    f.timeText = tt
    f.weekly = W.Button(form, "", "ghost", function() st.weekly = not st.weekly; fillPost() end)
    f.weekly:SetSize(140, 28)
    f.weekly:SetPoint("TOPLEFT", dp, "BOTTOMLEFT", 0, -10)
    f.max = W.Input(form, L["Players wanted (1-40)"], 170)
    f.max:SetPoint("LEFT", f.weekly, "RIGHT", 110, 0)
    if f.max.SetNumeric then f.max:SetNumeric(true) end
    if f.max.SetMaxLetters then f.max:SetMaxLetters(2) end
    -- Loot table and soft reserves (raids and dungeons).
    local row = CreateFrame("Frame", nil, form)
    row:SetPoint("TOPLEFT", f.weekly, "BOTTOMLEFT", 0, -14)
    row:SetSize(440, 64)
    f.instRow = row
    local instLab = W.Text(row, "label", "goldPale")
    instLab:SetPoint("TOPLEFT")
    instLab:SetText(L["LOOT TABLE AND SOFT RESERVES"])
    local function stepInst(n)
        local list2 = instances()
        if #list2 == 0 then return end
        local idx = 0
        for i, x in ipairs(list2) do if x.k == st.inst then idx = i end end
        idx = (idx + n) % (#list2 + 1)           -- 0 = no loot table
        st.inst = idx > 0 and list2[idx].k or nil
        if not st.inst then st.sr = 0 end
        fillPost()
    end
    f.instPrev, f.instText, f.instNext = stepper(row, 180, function() stepInst(-1) end, function() stepInst(1) end)
    f.instPrev:SetPoint("TOPLEFT", instLab, "BOTTOMLEFT", 0, -6)
    f.srBtns = {}
    local srList = {}
    for n = 0, ns.Events.SR_MAX do
        local b = W.Button(row, n == 0 and L["SR off"] or ("SR " .. n), "ghost", function() st.sr = n; fillPost() end)
        f.srBtns[n] = b
        srList[#srList + 1] = b
    end
    W.Row(srList, 180, 28, 4, function(b) b:SetPoint("LEFT", f.instNext, "RIGHT", 12, 0) end)
    f.note = W.Input(form, L["A note (meeting point, level...)"], 440)
    f.note:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 0, -8)
    if f.note.SetMaxLetters then f.note:SetMaxLetters(ns.Events.NOTE_MAX) end
    f.postErr = W.Text(form, "small", "danger")
    f.postErr:SetPoint("BOTTOMLEFT", 14, 18)
    f.postErr:SetPoint("RIGHT", -170, 0)
    f.postErr:SetJustifyH("LEFT")
    f.postErr:SetWordWrap(true)
    local post = W.Button(form, L["Post"], "primary", function()
        local id, err = ns.Guests.PostEvent({ kind = st.kind, title = f.title:GetText(), at = postWhen(),
            max = tonumber(f.max:GetText() or ""), weekly = st.weekly, note = f.note:GetText(),
            instance = (st.kind == "raid" or st.kind == "dungeon") and st.inst or nil, reserves = st.sr })
        if id then
            f.title:SetText(""); f.note:SetText(""); f.max:SetText("")
            f.postErr:SetText(Theme.Hex("success", L["Posted: the guild sees it next time a member answers."]))
        else
            f.postErr:SetText(L[err] or err or "?")
        end
        fillPost()
    end)
    post:SetSize(140, 30)
    post:SetPoint("BOTTOMRIGHT", -14, 12)       -- Apply-style: the action bottom-right of its card

    -- My events, in their own card.
    local mineCard = card(pg)
    mineCard:SetPoint("TOPLEFT", form, "TOPRIGHT", W.COL_GAP, 0)
    mineCard:SetPoint("RIGHT")
    mineCard:SetHeight(12 + 24 + ns.Events.GUEST_EVENTS * 62 + 12)
    local mh = W.Text(mineCard, "heading", "gold")
    mh:SetPoint("TOPLEFT", 14, -12)
    mh:SetText(L["MY EVENTS"])
    f.mineCount = W.Text(mineCard, "small", "inkMuted", "RIGHT")
    f.mineCount:SetPoint("TOPRIGHT", -14, -14)
    f.mine = {}
    for i = 1, ns.Events.GUEST_EVENTS do
        local r = CreateFrame("Frame", nil, mineCard)
        W.Box(r, "glass", "line", "md")
        r:SetPoint("TOPLEFT", 10, -36 - (i - 1) * 62)
        r:SetPoint("RIGHT", -10, 0)
        r:SetHeight(54)
        r.text = W.Text(r, "body")
        r.text:SetPoint("LEFT", 10, 0)
        r.text:SetPoint("RIGHT", -110, 0)
        r.text:SetJustifyH("LEFT")
        r.cancel = W.Button(r, L["Cancel"], "ghost", function()
            if r.item then ns.Guests.CancelEvent(r.item.id, not r.item.x) end
            fillPost()
        end)
        r.cancel:SetSize(90, 26)
        r.cancel:SetPoint("RIGHT", -10, 0)
        f.mine[i] = r
    end
    f.noMine = W.Text(mineCard, "small", "inkMuted")
    f.noMine:SetPoint("TOPLEFT", 14, -40)
    f.noMine:SetPoint("RIGHT", -14, 0)
    f.noMine:SetWordWrap(true)
    f.noMine:SetJustifyH("LEFT")
    f.noMine:SetText(string.format(L["None yet. You can have %d events at a time."], ns.Events.GUEST_EVENTS))
end

local function buildRecruit(pg)
    local f = frame
    local adCard = card(pg)
    adCard:SetPoint("TOPLEFT")
    adCard:SetPoint("RIGHT")
    adCard:SetHeight(200)
    pg.first = adCard
    local ah = W.Text(adCard, "heading", "gold")
    ah:SetPoint("TOPLEFT", 14, -12)
    ah:SetText(L["WE ARE RECRUITING"])
    f.ad = W.ScrollText(adCard, "reading")
    f.ad:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 0, -10)
    f.ad:SetPoint("BOTTOMRIGHT", -30, 12)
    local apCard = card(pg)
    apCard:SetPoint("TOPLEFT", adCard, "BOTTOMLEFT", 0, -W.COL_GAP)
    apCard:SetPoint("RIGHT")
    apCard:SetHeight(220)
    local ph = W.Text(apCard, "heading", "gold")
    ph:SetPoint("TOPLEFT", 14, -12)
    ph:SetText(L["APPLY"])
    local pl = W.Text(apCard, "body", "goldPale")
    pl:SetPoint("TOPLEFT", ph, "BOTTOMLEFT", 0, -6)
    pl:SetText(L["Tell us about yourself and why you'd like to join."])
    f.applyBox = W.TextArea(apCard, ns.Events.APPLY_MAX)
    f.applyBox:SetPoint("TOPLEFT", pl, "BOTTOMLEFT", 0, -10)
    f.applyBox:SetPoint("RIGHT", -14, 0)
    f.applyBox:SetHeight(100)
    f.applyBox.box:HookScript("OnTextChanged", function(_, user) if user then f.applyDirty = true end end)
    local send = W.Button(apCard, L["Apply"], "primary", function()
        local ok, err = ns.Guests.Apply(f.applyBox:GetText())
        f.applyDirty = false
        f.applyMsg = not ok or nil
        if not ok then f.applyStatus:SetText(Theme.Hex("danger", L[err] or err or "?")) end
        fillRecruit()
    end)
    send:SetSize(140, 30)
    send:SetPoint("BOTTOMRIGHT", -14, 12)
    f.applyStatus = W.Text(apCard, "small", "inkMuted")
    f.applyStatus:SetPoint("RIGHT", send, "LEFT", -12, 0)
    f.applyStatus:SetPoint("LEFT", 14, 0)
    f.applyStatus:SetJustifyH("LEFT")
end

local function buildRules(pg)
    local f = frame
    local c = card(pg)
    c:SetPoint("TOPLEFT")
    c:SetPoint("BOTTOMRIGHT")
    pg.first = c
    f.rulesPageHead = W.Text(c, "heading", "gold")
    f.rulesPageHead:SetPoint("TOPLEFT", 14, -12)
    f.rulesPage = W.ScrollText(c, "reading")
    f.rulesPage:SetPoint("TOPLEFT", f.rulesPageHead, "BOTTOMLEFT", 0, -12)
    f.rulesPage:SetPoint("BOTTOMRIGHT", -30, 14)
end

local function build()
    local f = CreateFrame("Frame", "AngryOwlNestGuest", UIParent)
    frame = f
    f:SetSize(1000, 640)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f:SetPoint("CENTER")
    W.Surface(f, "surface", "lg")
    W.Border(f, "goldDeep", "lg")
    table.insert(UISpecialFrames, "AngryOwlNestGuest")

    local owl = f:CreateTexture(nil, "ARTWORK")
    owl:SetTexture(ns.Brand.emblem)
    owl:SetSize(40, 40)
    owl:SetPoint("TOPLEFT", 14, -10)
    local title = W.Text(f, "display", "gold")
    title:SetPoint("TOPLEFT", owl, "TOPRIGHT", 10, -2)
    title:SetText(L["Friend of the guild"])
    f.sub = W.Text(f, "small", "inkMuted")
    f.sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    local close = W.Button(f, "X", "ghost", function() f:Hide() end)
    close:SetSize(26, 26)
    close:SetPoint("TOPRIGHT", -10, -10)
    -- The add-on's version, like the guild window's footer (Kawa 2026-12-15: a
    -- friend's screenshot did not say which version they run).
    f.version = W.Text(f, "small", "inkMuted")
    f.version:SetPoint("LEFT", f.sub, "RIGHT", 12, 0)
    f.version:SetText("v" .. tostring(ns.VERSION))

    -- My specs (D83): the 2 I play of my class's 3; the guild sees them on its friends roster.
    f.specs = {}
    local cls = UnitClass and select(2, UnitClass("player"))
    local specList = ns.Guests.SPECS[cls or ""] or {}
    local prev = close
    for i = #specList, 1, -1 do
        local spec = specList[i]
        local b = W.Button(f, L[spec], "ghost", function()
            ns.Guests.ToggleSpec(cls, spec)
            fill()
        end)
        b:SetSize(92, 24)
        b:SetPoint("RIGHT", prev, "LEFT", -6, 0)
        b.spec = spec
        b.tooltip = L["The specs you play (2 at most). The guild sees them on its friends list."]
        f.specs[#f.specs + 1] = b
        prev = b
    end
    if #specList > 0 then
        local lab = W.Text(f, "small", "inkMuted", "RIGHT")
        lab:SetPoint("TOPRIGHT", close, "BOTTOMLEFT", -6, -4)
        lab:SetText(L["My specs (pick 2)"])
    end
    f.specClass = cls

    -- Contact: the member who invited me, in a small card (docs/UI.md 5).
    f.contact = W.Input(f, L["Guild contact, e.g. Kawa Doe"], 240)
    f.contact:SetPoint("TOPLEFT", 22, -74)
    local connect = W.Button(f, L["Connect"], "primary", function()
        ns.Guests.Refresh(f.contact:GetText())
        f.contact:SetText("")
        fill()
    end)
    connect:SetSize(110, 26)
    connect:SetPoint("LEFT", f.contact, "RIGHT", 8, 0)
    local refresh = W.Button(f, L["Refresh"], "ghost", function() ns.Guests.Refresh(); fill() end)
    refresh:SetSize(90, 26)
    refresh:SetPoint("LEFT", connect, "RIGHT", 8, 0)
    W.InCard(f.contact, 8, refresh, connect)
    f.status = W.Text(f, "small", "inkMuted")
    f.status:SetPoint("LEFT", refresh, "RIGHT", 22, 0)
    f.status:SetPoint("RIGHT", -16, 0)
    f.status:SetJustifyH("LEFT")

    -- Menu card (left) and the picked page (right), linked by the gold thread.
    f.menu = W.IconColumn(f, pick)
    f.menu.inner = true
    f.menu:SetPoint("TOPLEFT", 14, -118)
    f.menu:SetPoint("BOTTOMLEFT", 14, 14)
    f.thread = W.GoldThread(f)
    f.pages = {}
    for _, m in ipairs(MENU) do
        if m.key ~= "guides" then
            local pg = CreateFrame("Frame", nil, f)
            pg:SetPoint("TOPLEFT", f.menu, "TOPRIGHT", W.COL_GAP, 0)
            pg:SetPoint("BOTTOMRIGHT", -14, 14)
            pg:Hide()
            f.pages[m.key] = pg
        end
    end
    buildEvents(f.pages.events)
    buildPost(f.pages.post)
    buildRecruit(f.pages.recruit)
    buildRules(f.pages.rules)

    -- The friends' rules, over everything under the title, until accepted.
    local rules = CreateFrame("Frame", nil, f)
    rules:SetPoint("TOPLEFT", 12, -58)
    rules:SetPoint("BOTTOMRIGHT", -12, 12)
    rules:SetFrameLevel((f:GetFrameLevel() or 1) + 40)
    rules:EnableMouse(true)
    W.Surface(rules, "surface", "md")
    f.rules = rules
    f.rulesHead = W.Text(rules, "heading", "gold", "CENTER")
    f.rulesHead:SetPoint("TOP", 0, -8)
    f.rulesHead:SetPoint("LEFT", 8, 0)
    f.rulesHead:SetPoint("RIGHT", -8, 0)
    local sub = W.Text(rules, "small", "goldPale", "CENTER")
    sub:SetPoint("TOP", f.rulesHead, "BOTTOM", 0, -4)
    sub:SetText(L["Read the rules and accept them to see the events."])
    local accept = W.Button(rules, L["I have read and accept these rules"], "primary", function()
        ns.Guests.AcceptCharter()
        fill()
    end)
    accept:SetSize(320, 32)
    accept:SetPoint("BOTTOM", 0, 8)
    local box = CreateFrame("Frame", nil, rules)
    W.Box(box, "surface", "goldDeep", "md")
    box:SetPoint("TOP", sub, "BOTTOM", 0, -10)
    box:SetPoint("LEFT", 20, 0)
    box:SetPoint("RIGHT", -20, 0)
    box:SetPoint("BOTTOM", accept, "TOP", 0, 12)
    f.rulesText = W.ScrollText(box, "reading", "CENTER", true)
    f.rulesText:SetPoint("TOPLEFT", 20, -14)
    f.rulesText:SetPoint("BOTTOMRIGHT", -36, 14)
    rules:Hide()

    f:SetScript("OnShow", fill)
    f:SetScript("OnSizeChanged", function() ns.Coalesce("guest.fit", 0.05, fill) end)
    f:Hide()
    return f
end

function GuestView.Show()
    if not frame then build() end
    frame:Show()
    fill()
    local gs = ns.Guests.State()
    if #gs.contacts > 0 and (not gs.at or ns.Util.Now() - gs.at > 60) then ns.Guests.Refresh() end
end

function GuestView.Toggle()
    if frame and frame:IsShown() then frame:Hide() else GuestView.Show() end
end

-- Tests: open a page of the panel.
function GuestView._Page(key) pick(key) end
function GuestView._Title(text) frame.title:SetText(text) end

-- New friends' rules to accept: the panel opens on them by itself, once a session (D67).
local rulesShown
ns.Bus.On("Guests.Changed", function()
    if frame and frame:IsShown() then fill() return end
    if ns.Guests.MustSign() and not rulesShown and ns.Window and ns.Window.GuestOnly() then
        rulesShown = true
        ns.OutOfCombat(GuestView.Show)
    end
end)
