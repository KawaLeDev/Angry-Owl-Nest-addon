----------------------------------------------------------------------
-- Angry Owl Nest - Guild > Calendar
-- Left: what is coming, by day, with a kind filter. Right: one event (join
-- in one click, choose a role, who comes), or the form to post one fast
-- (kind, a quick time, done). The organiser can announce it in guild chat
-- and invite people with a click each.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local E = ns.Events
local GR = ns.GuideReader

local DETAIL_W = 320
local INNER = DETAIL_W - 24          -- width inside the panel (12 px each side)
local KIND_COLOR = { dungeon = "gold", farm = "success", raid = "ember", pvp = "danger", other = "goldPale" }
local SIZES = { 5, 10, 20, 40 }
local I = "Interface\\Icons\\"
-- A game icon per event kind (filters, week strip), and per raid when the
-- title names one (Kawa 2026-12-13: an icon, not the name, in the strip).
local KIND_ICON = { all = "INV_Misc_Book_09", dungeon = "INV_Misc_Key_13", farm = "Trade_Herbalism",
    raid = "INV_Misc_Head_Dragon_01", pvp = "Ability_DualWield", other = "INV_Misc_Note_01" }
local RAID_ICON = {   -- { word in the title, icon, full name }
    { "onyxia", "INV_Misc_Head_Dragon_Black", "Onyxia's Lair" },
    { "ony", "INV_Misc_Head_Dragon_Black", "Onyxia's Lair" },
    { "barrow", "Spell_Shadow_Metamorphosis", "Barrow Deeps" },
    { "bd", "Spell_Shadow_Metamorphosis", "Barrow Deeps" },
    { "hyjal", "Spell_Fire_Burnout", "Hyjal Summit" },
}

local st = { mode = "view", selected = nil, filter = nil, form = {}, absent = {}, as = nil }

-- Officers confirm attendance once an event has started (Modules/Attendance.lua).
local function presenceMode(ev)
    return ev and ev.at <= ns.Util.Now() and not ev.cancelled and ns.Attendance.CanConfirm()
end
local ui = {}

local function kindText(k) return Theme.Hex(KIND_COLOR[k] or "goldPale", L[k]) end

-- The icon of an event: its raid's when the title names one, else its kind's.
local function eventIcon(ev)
    if ev.kind == "raid" then
        local t = " " .. ns.Util.Lower(ev.title or ""):gsub("[^%w]", " ") .. " "
        for _, r in ipairs(RAID_ICON) do
            if t:find(" " .. r[1], 1, true) then return I .. r[2], r[3] end
        end
    end
    return I .. (KIND_ICON[ev.kind] or KIND_ICON.other)
end

-- "Weekly · for Raiders" after the kind, when it applies.
local function extras(ev)
    local parts = {}
    if ev.weekly then parts[#parts + 1] = L["weekly"] end
    if ev.audience then parts[#parts + 1] = string.format(L["for %s"], ns.Characters.TagLabel(ev.audience) or ev.audience) end
    if ev.guests then parts[#parts + 1] = L["friends welcome"] end
    return #parts > 0 and Theme.Hex("muted", "  " .. table.concat(parts, " - ")) or ""
end

-- Which of my characters signs up for this event: the one already signed up,
-- else the one picked last (st.as), else the one I am playing.
local function signupChar(ev)
    local mine = E.MyChars()
    local want = (ev and ev.myChar) or st.as
    for _, c in ipairs(mine) do if c.key == want then return c, mine end end
    return mine[1], mine
end

local function dayLabel(at)
    local text = E.When(at)
    return (text:gsub(" %d%d:%d%d$", ""))
end

----------------------------------------------------------------------
-- Detail
----------------------------------------------------------------------
local function fillDetail()
    local d = ui.detail
    local ev = st.selected and E.Get(st.selected)
    d.empty:SetShown(not ev)
    d.content:SetShown(ev ~= nil)
    if not ev then return end
    d.kind:SetText(kindText(ev.kind) .. extras(ev) .. (ev.cancelled and Theme.Hex("danger", "  " .. L["(cancelled)"]) or ""))
    d.title:SetText(ev.title)
    d.when:SetText(E.When(ev.at) .. (ev.duration and string.format(L[", about %d min"], ev.duration) or ""))
    d.by:SetText(string.format(L["Posted by %s"], (ns.Players.CharInfo(ev.author) or {}).name or ev.author))
    d.note:SetText(ev.note or "")
    d.count:SetText(string.format(ev.max and "%d / %d" or "%d", #ev.going, ev.max or 0)
        .. "   " .. Theme.Hex("muted", string.format(L["T %d  H %d  D %d"], ev.roles.tank, ev.roles.heal, ev.roles.dps)))
    local who, mine = signupChar(ev)
    d.as.label:SetText(who and (L["Sign up as: "] .. Theme.ClassText(who.class, who.name)
        .. Theme.Hex("muted", string.format(L["  (level %d)"], who.level or 0))
        .. (#mine > 1 and Theme.Hex("goldPale", "  " .. L["- change"]) or "")) or "")
    d.as.tooltip = #mine > 1 and L["Click to sign up another of your characters."] or nil
    for k, b in pairs(d.answers) do b:SetBorderColor(ev.myAnswer == k and "gold" or "line") end
    for k, b in pairs(d.roles) do b:SetBorderColor(ev.myRole == k and "gold" or "line") end
    local people = {}
    for _, x in ipairs(ev.going) do people[#people + 1] = { who = x, status = "yes" } end
    for _, x in ipairs(ev.maybe) do people[#people + 1] = { who = x, status = "maybe" } end
    d.people:SetItems(people)
    d.announce:SetShown(ev.mine and not ev.cancelled)
    d.cancel:SetShown(ev.mine)
    d.cancel.label:SetText(ev.cancelled and L["Restore"] or L["Cancel event"])
    d.whisper:SetShown(not ev.mine)
    local res = ns.Reserves.On(ev)
    d.loot:SetShown(res or (ev.mine and not ev.cancelled and (ev.kind == "raid" or ev.kind == "dungeon" or ev.kind == "farm")))
    if res and (ev.reserves or 0) > 0 then
        d.loot.label:SetText(string.format(L["Loot & reserves (%d / %d)"], #ns.Reserves.Mine(ev.key), ev.reserves))
    else
        d.loot.label:SetText(res and L["Loot & reserves"] or L["Set up loot reserves"])
    end
    local presence = presenceMode(ev)
    local done = ns.Attendance.Of(ev.key)
    d.hint:SetShown(ev.mine or presence)
    d.hint:SetText(presence and L["Officer: click a name to mark them absent."] or L["Click a name to invite them."])
    d.confirm:SetShown(presence)
    if presence then
        local absent, n = st.absent[ev.key] or {}, 0
        for _, x in ipairs(ev.going) do if not absent[x.key] then n = n + 1 end end
        d.confirm.label:SetText(string.format(L["Confirm attendance (%d)"], n))
    end
    d.done:SetShown(done ~= nil)
    if done then
        d.done:SetText(Theme.Hex("success", string.format(L["Attendance confirmed: %d players"], #done.present)))
    end
    -- The buttons shown, stacked from the bottom, full width; the list of
    -- people takes the space left above them.
    local top
    for _, b in ipairs({ d.whisper, d.cancel, d.announce, d.loot, d.confirm }) do
        if b:IsShown() then
            b:ClearAllPoints()
            b:SetHeight(28)
            if top then b:SetPoint("BOTTOMLEFT", top, "TOPLEFT", 0, 6) else b:SetPoint("BOTTOMLEFT") end
            b:SetPoint("RIGHT", d.c, "RIGHT")
            top = b
        end
    end
    d.done:ClearAllPoints()
    if top then d.done:SetPoint("BOTTOMLEFT", top, "TOPLEFT", 0, 6) else d.done:SetPoint("BOTTOMLEFT") end
    d.done:SetPoint("RIGHT", d.c, "RIGHT")
    d.people:ClearAllPoints()
    d.people:SetPoint("TOPLEFT", d.hint, "BOTTOMLEFT", 0, -6)
    d.people:SetPoint("RIGHT", d.c, "RIGHT")
    if done then d.people:SetPoint("BOTTOM", d.done, "TOP", 0, 6)
    elseif top then d.people:SetPoint("BOTTOM", top, "TOP", 0, 10)
    else d.people:SetPoint("BOTTOM", d.c, "BOTTOM") end
end

----------------------------------------------------------------------
-- Form
----------------------------------------------------------------------
local function syncForm()
    local f, s = ui.form, st.form
    for k, b in pairs(f.kinds) do b:SetBorderColor(s.kind == k and "gold" or "line") end
    for n, b in pairs(f.sizes) do b:SetBorderColor(s.max == n and "gold" or "line") end
    for n, b in pairs(f.reserves) do b:SetBorderColor((s.reserves or 0) == n and "gold" or "line") end
    local pick = s.kind == "raid" or s.kind == "dungeon"
    f.inst:SetShown(pick)
    if not pick then f.instPop:Hide() end
    local inst = s.instance and ns.Loot.Get(s.instance)
    f.inst.label:SetText(inst and (inst.n .. Theme.Hex("muted", "  (" .. L["change"] .. ")"))
        or (s.kind == "raid" and L["Pick the raid"] or L["Pick the dungeon"]))
    f.inst:SetBorderColor(inst and "gold" or "line")
    f.title:ClearAllPoints()
    if pick then f.title:SetPoint("TOPLEFT", f.inst, "BOTTOMLEFT", 0, -6)
    else f.title:SetPoint("TOPLEFT", f.firstKind, "BOTTOMLEFT", 0, -8) end
    f.title:SetPoint("RIGHT")
    f.weekly:SetBorderColor(s.weekly and "gold" or "line")
    f.weekly.label:SetText((s.weekly and "[x] " or "[  ] ") .. L["Every week"])
    f.guests:SetBorderColor(s.guests and "gold" or "line")
    f.guests.label:SetText((s.guests and "[x] " or "[  ] ") .. L["Friends"])
    f.audience.label:SetText(L["For: "] .. (s.audience and ns.Characters.TagLabel(s.audience) or L["everyone"]))
    f.day.label:SetText(s.day == 0 and L["Today"] or (s.day == 1 and L["Tomorrow"]
        or (date and ns.Util.Day(ns.Util.Now() + s.day * 86400, true)
        or ("+" .. s.day))))
end

local function setMode(mode)
    st.mode = mode
    ui.detail:SetShown(mode == "view")
    ui.form:SetShown(mode == "add")
    if ui.form.instPop then ui.form.instPop:Hide() end
    if mode == "add" then
        st.form = { kind = nil, day = 0, max = nil, weekly = false, audience = nil, guests = true, reserves = 0 }
        ui.form.title:SetText("")
        ui.form.time:SetText("9:00 PM")
        ui.form.note:SetText("")
        ui.form.err:SetText("")
        syncForm()
    else
        fillDetail()
    end
end

local function quickTime(minutes)
    local at = ns.Util.Now() + minutes * 60
    st.form.day = 0
    if date then
        local now = date("*t", ns.Util.Now())
        local t = date("*t", at)
        st.form.day = (t.yday ~= now.yday) and 1 or 0
        ui.form.time:SetText(ns.Util.Clock(at))
    end
    st.form.exact = minutes == 0 and ns.Util.Now() or nil
    syncForm()
end

local function submit()
    local f, s = ui.form, st.form
    local at = s.exact or E.TimeAt(s.day, f.time:GetText())
    -- Loot reserves (D78): the instance the title names, with the officers' default hard reserves.
    -- The instance picked in the form, else the one the title names.
    local inst = s.instance or ns.Loot.Guess(f.title:GetText())
    local key, err = E.Post({ kind = s.kind, title = f.title:GetText(), at = at, max = s.max,
        note = f.note:GetText(), weekly = s.weekly, audience = s.audience, guests = s.guests,
        instance = inst, reserves = s.reserves, hr = inst and ns.Reserves.DefaultHr(inst) or nil })
    if not key then f.err:SetText(L[err or "Pick a time."]); return end
    st.selected = key
    setMode("view")
    ui.fill()
    -- Reserves on: straight to the loot list to check the instance and hard reserves.
    if (s.reserves or 0) > 0 then ns.Window.Show("raid", "loot", { event = key }) end
end

----------------------------------------------------------------------
-- List
----------------------------------------------------------------------
local function fillList()
    local items, lastDay = {}, nil
    for _, ev in ipairs(E.Shown()) do
        if not st.filter or ev.kind == st.filter then
            local day = dayLabel(ev.at)
            if day ~= lastDay then
                items[#items + 1] = { header = true, text = day }
                lastDay = day
            end
            items[#items + 1] = ev
        end
    end
    ui.list:SetItems(items)
    ui.none:SetShown(#items == 0)
    ui.strip:Fill(E.Shown(), st.filter)
    for k, b in pairs(ui.filters) do b:SetBorderColor((st.filter or "all") == k and "gold" or "line") end
    if st.mode == "view" then fillDetail() end
end
ui.fill = fillList

-- A click on a day of the strip: the list scrolls to that day.
function ui.jumpTo(dayStart)
    local items = ui.list.items or {}
    for i, it in ipairs(items) do
        if not it.header and it.at and it.at >= dayStart and it.at < dayStart + 86400 then
            ui.list.offset = math.max(0, i - 2)
            ui.list:Refresh()
            st.selected = it.key
            setMode("view")
            ui.list:Refresh()
            return
        end
    end
end

----------------------------------------------------------------------
-- Week strip: 7 day cards side by side; each day lists its events as small
-- pills (game icon, raid size, time), several a day (10 and 20-player raids
-- run several times a week). Built as rows of 7 so a month grid with
-- previous / next can reuse it later (not built: Kawa to decide).
--   strip = ns.CalendarStrip(parent, onDay); strip:Fill(events, kindFilter)
----------------------------------------------------------------------
local PILLS, CELL_H = 3, 86
function ns.CalendarStrip(parent, onDay)
    local strip = CreateFrame("Frame", nil, parent)
    strip:SetHeight(CELL_H)
    strip.cells = {}
    for i = 1, 7 do
        local c = CreateFrame("Button", nil, strip)
        c.bg = W.Box(c, "glass", "lineGold", "md")
        c.head = W.Text(c, "label", "goldPale")
        c.head:SetPoint("TOPLEFT", 6, -5)
        c.head:SetPoint("RIGHT", -4, 0)
        c.pills = {}
        for p = 1, PILLS + 1 do
            local t = W.Text(c, "small", "ink")
            t:SetPoint("TOPLEFT", 6, -6 - p * 15)
            t:SetPoint("RIGHT", -4, 0)
            t:SetJustifyH("LEFT")
            c.pills[p] = t
        end
        c:SetScript("OnClick", function(self) if self.dayStart then onDay(self.dayStart) end end)
        c:SetScript("OnEnter", function(self)
            self:SetBorderColor("gold")
            if not self.tip then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function(self)
            self:SetBorderColor(self.today and "gold" or "lineGold")
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
        strip.cells[i] = c
    end
    local function layout()
        local w = strip:GetWidth()
        if not w or w < 70 then w = 560 end
        local cw = (w - 6 * 4) / 7
        for i, c in ipairs(strip.cells) do
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", (i - 1) * (cw + 4), 0)
            c:SetSize(cw, CELL_H)
        end
    end
    strip:SetScript("OnSizeChanged", layout)
    layout()

    function strip:Fill(events, kind)
        local now = ns.Util.Now()
        local t = date and date("*t", now)
        local start = t and (now - (t.hour * 3600 + t.min * 60 + t.sec)) or now
        for i, c in ipairs(self.cells) do
            local d0 = start + (i - 1) * 86400
            c.dayStart, c.today = d0, i == 1
            c.head:SetText((i == 1 and L["Today"] or ns.Util.Day(d0 + 3600, true)):upper())
            c.head:SetTextColor(Theme.Color(i == 1 and "gold" or "goldPale"))
            c:SetBorderColor(i == 1 and "gold" or "lineGold")
            local list, tips = {}, {}
            for _, ev in ipairs(events) do
                if ev.at >= d0 and ev.at < d0 + 86400 and not ev.cancelled and (not kind or ev.kind == kind) then
                    list[#list + 1] = ev
                end
            end
            for p, txt in ipairs(c.pills) do
                local ev = list[p]
                if p > PILLS and #list > PILLS then
                    txt:SetText(Theme.Hex("muted", string.format(L["+%d more"], #list - PILLS)))
                elseif ev and p <= PILLS then
                    local icon = eventIcon(ev)
                    txt:SetText(GR.Inline(icon, 13) .. " " .. Theme.Hex(KIND_COLOR[ev.kind] or "goldPale",
                        (ev.max and (ev.max .. " - ") or "") .. ns.Util.Clock(ev.at)))
                else
                    txt:SetText("")
                end
            end
            for _, ev in ipairs(list) do
                local _, raid = eventIcon(ev)
                tips[#tips + 1] = ns.Util.Clock(ev.at) .. "  " .. ev.title .. (raid and raid ~= ev.title and (" (" .. raid .. ")") or "")
                    .. (ev.max and string.format("  %d/%d", #ev.going, ev.max) or "")
            end
            c.tip = #tips > 0 and table.concat(tips, "\n") or nil
            if #list == 0 then c.pills[1]:SetText(Theme.Hex("muted", "-")) end
        end
    end
    return strip
end

local function build(page)
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -4)
    left:SetPoint("BOTTOMRIGHT", -(DETAIL_W + 20), 8)
    -- Top line: "SHOW:" and the type filters (game icons) on the left; the
    -- main action, Post an event, on the right above the event panel.
    local create = W.Button(page, L["Post an event"], "primary", function() setMode("add") end)
    create:SetSize(DETAIL_W, 28)
    create:SetPoint("TOPRIGHT", -8, -4)
    local show = W.Text(left, "label", "goldPale")
    show:SetPoint("TOPLEFT", 0, -7)
    show:SetText(L["SHOW:"])
    local bar = CreateFrame("Frame", nil, left)
    bar:SetPoint("TOPLEFT", show, "TOPRIGHT", 8, 7)
    bar:SetPoint("RIGHT")
    bar:SetHeight(26)
    ui.filters = {}
    local order = {}
    for _, k in ipairs({ "all", "dungeon", "farm", "raid", "pvp" }) do
        local b = W.Button(bar, "", "ghost", function()
            st.filter = (k ~= "all") and k or nil
            ui.list.offset = 0
            fillList()
        end)
        b.label:SetText(GR.Inline(I .. KIND_ICON[k], 14) .. " " .. (k == "all" and L["All"] or L[k]))
        b.tooltip = k == "all" and L["Show every kind of event."] or string.format(L["Show only %s events."], L[k])
        ui.filters[k] = b
        order[#order + 1] = b
    end
    local function layout()
        local w = bar:GetWidth()
        if not w or w < 50 then w = 300 end
        W.Row(order, math.floor(math.min(w, 520)), 26, 4, function(b) b:SetPoint("TOPLEFT", bar, "TOPLEFT") end)
    end
    bar:SetScript("OnSizeChanged", layout)
    layout()

    -- The week strip ("frise", Kawa 2026-12-13): today and the next 6 days.
    ui.strip = ns.CalendarStrip(left, function(dayStart) ui.jumpTo(dayStart) end)
    ui.strip:SetPoint("TOPLEFT", 0, -34)
    ui.strip:SetPoint("RIGHT")

    ui.list = W.List(left, 40, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.head = W.Text(row, "label", "goldDeep")
        row.head:SetPoint("BOTTOMLEFT", 4, 4)
        row.kind = W.Text(row, "label")
        row.kind:SetPoint("TOPLEFT", 10, -5)
        row.kind:SetWidth(64)
        row.title = W.Text(row, "heading")
        row.title:SetPoint("TOPLEFT", 78, -4)
        row.title:SetPoint("RIGHT", -96, 0)
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", 78, 5)
        row.sub:SetPoint("RIGHT", -96, 0)
        row.n = W.Text(row, "heading", "gold", "RIGHT")
        row.n:SetPoint("TOPRIGHT", -10, -4)
        row.mine = W.Text(row, "small", "success", "RIGHT")
        row.mine:SetPoint("BOTTOMRIGHT", -10, 5)
        row:SetScript("OnEnter", function(self)
            if self.item and not self.item.header and self.item.key ~= st.selected then self.bg:SetAlpha(0.5) end
        end)
        row:SetScript("OnLeave", function(self)
            if self.item and not self.item.header and self.item.key ~= st.selected then self.bg:SetAlpha(0) end
        end)
        row:SetScript("OnClick", function(self)
            if not self.item or self.item.header then return end
            st.selected = self.item.key
            ui.list:Refresh()
            setMode("view")
        end)
    end, function(row, ev)
        local h = ev.header == true
        row.head:SetShown(h)
        for _, f in ipairs({ row.kind, row.title, row.sub, row.n, row.mine }) do f:SetShown(not h) end
        if h then
            row.head:SetText(Theme.Hex("gold", (ev.text or ""):upper()))
            row.bg:SetAlpha(0)
            return
        end
        row.kind:SetText(kindText(ev.kind) .. (ev.weekly and Theme.Hex("muted", " *") or ""))
        row.title:SetText(ev.title .. (ev.cancelled and Theme.Hex("danger", "  " .. L["(cancelled)"]) or ""))
        row.sub:SetText(E.When(ev.at) .. "  -  " .. ((ns.Players.CharInfo(ev.author) or {}).name or ev.author))
        row.n:SetText(ev.max and string.format("%d / %d", #ev.going, ev.max) or tostring(#ev.going))
        row.mine:SetText(ev.myAnswer == "yes" and L["You go"] or (ev.myAnswer == "maybe" and L["maybe"] or ""))
        row:SetAlpha(ev.cancelled and 0.55 or 1)
        row.bg:SetAlpha(ev.key == st.selected and 1 or 0)
    end)
    ui.list:SetPoint("TOPLEFT", ui.strip, "BOTTOMLEFT", 0, -10)
    ui.list:SetPoint("BOTTOMRIGHT")
    ui.none = W.Text(left, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("CENTER", ui.list, "CENTER")
    ui.none:SetWidth(380)
    ui.none:SetWordWrap(true)
    ui.none:SetText(L["Nothing planned. Post a dungeon or a farm run: everyone online with the add-on is told."])

    local panel = W.Panel(page, "surfaceRaised")
    panel:SetPoint("TOPRIGHT", create, "BOTTOMRIGHT", 0, -6)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    panel:SetWidth(DETAIL_W)

    -- Detail
    local d = CreateFrame("Frame", nil, panel)
    d:SetAllPoints()
    ui.detail = d
    d.empty = W.Text(d, "body", "inkMuted", "CENTER")
    d.empty:SetPoint("CENTER")
    d.empty:SetWidth(DETAIL_W - 40)
    d.empty:SetWordWrap(true)
    d.empty:SetText(L["Pick an event to join it, or post one."])
    local c = CreateFrame("Frame", nil, d)
    c:SetPoint("TOPLEFT", 12, -12)
    c:SetPoint("BOTTOMRIGHT", -12, 12)
    d.content = c
    d.kind = W.Text(c, "label")
    d.kind:SetPoint("TOPLEFT")
    d.title = W.Text(c, "title")
    d.title:SetPoint("TOPLEFT", d.kind, "BOTTOMLEFT", 0, -4)
    d.title:SetPoint("RIGHT")
    d.when = W.Text(c, "heading", "gold")
    d.when:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -4)
    d.by = W.Text(c, "small", "inkMuted")
    d.by:SetPoint("TOPLEFT", d.when, "BOTTOMLEFT", 0, -4)
    d.note = W.Text(c, "small", "goldPale")
    d.note:SetPoint("TOPLEFT", d.by, "BOTTOMLEFT", 0, -6)
    d.note:SetPoint("RIGHT")
    d.note:SetWordWrap(true)
    d.note:SetJustifyV("TOP")
    d.note:SetHeight(28)
    -- Which of my characters comes: one click goes to the next one. Already
    -- signed up: the answer moves to that character at once.
    d.as = W.Button(c, "", "ghost", function()
        local ev = E.Get(st.selected)
        if not ev then return end
        local who, mine = signupChar(ev)
        if #mine < 2 then return end
        local nxt = mine[1]
        for i, x in ipairs(mine) do if who and x.key == who.key then nxt = mine[i % #mine + 1] end end
        st.as = nxt.key
        if ev.myAnswer then E.Answer(ev.key, ev.myAnswer, ev.myRole, nxt.key) end
        fillDetail()
    end)
    d.as:SetHeight(24)
    d.as:SetPoint("TOPLEFT", d.note, "BOTTOMLEFT", 0, -8)
    d.as:SetPoint("RIGHT")
    d.as.label:SetJustifyH("LEFT")
    d.answers, d.roles = {}, {}
    local btns = {}
    for _, k in ipairs(E.STATUS) do
        local b = W.Button(c, L[k], "ghost", function()
            local ev = E.Get(st.selected)
            if not ev then return end
            local who = signupChar(ev)
            E.Answer(ev.key, k, ev.myRole, who and who.key)
            fillDetail()            -- the gold mark right away, not at the next redraw
        end)
        d.answers[k] = b
        btns[#btns + 1] = b
    end
    W.Row(btns, INNER, 28, 6, function(b) b:SetPoint("TOPLEFT", d.as, "BOTTOMLEFT", 0, -6) end)
    btns = {}
    for _, k in ipairs(E.ROLES) do
        local b = W.Button(c, L[k], "ghost", function()
            local ev = E.Get(st.selected)
            if not ev then return end
            local who = signupChar(ev)
            E.Answer(ev.key, ev.myAnswer or "yes", k, who and who.key)
            fillDetail()
        end)
        d.roles[k] = b
        btns[#btns + 1] = b
    end
    W.Row(btns, INNER, 24, 6, function(b) b:SetPoint("TOPLEFT", d.answers[E.STATUS[1]], "BOTTOMLEFT", 0, -6) end)
    d.count = W.Text(c, "heading", "gold")
    d.count:SetPoint("TOPLEFT", d.roles[E.ROLES[1]], "BOTTOMLEFT", 0, -12)
    d.hint = W.Text(c, "small", "inkMuted")
    d.hint:SetPoint("TOPLEFT", d.count, "BOTTOMLEFT", 0, -2)
    d.hint:SetText(L["Click a name to invite them."])
    d.announce = W.Button(c, L["Announce in guild chat"], "primary", function()
        local ev = E.Get(st.selected)
        if not ev or not SendChatMessage then return end
        local text = string.format(L["[Angry Owl] %s: %s, %s. Join with /nest (Calendar)."], L[ev.kind], ev.title, E.When(ev.at))
        pcall(SendChatMessage, text, "GUILD")
    end)
    d.confirm = W.Button(c, "", "primary", function()
        local ev = E.Get(st.selected)
        if not ev then return end
        local absent, present = st.absent[ev.key] or {}, {}
        for _, x in ipairs(ev.going) do if not absent[x.key] then present[#present + 1] = x.key end end
        local n, err = ns.Attendance.Confirm(ev.key, present)
        if not n then ns.Print(L[err]) end
    end)
    d.done = W.Text(c, "small", "success", "CENTER")
    d.cancel = W.Button(c, L["Cancel event"], "ghost", function()
        local ev = E.Get(st.selected)
        if ev then E.Cancel(ev.key, not ev.cancelled) end
    end)
    d.loot = W.Button(c, L["Loot & reserves"], "primary", function()
        local ev = E.Get(st.selected)
        if ev then ns.Window.Show("raid", "loot", { event = ev.key }) end
    end)
    d.loot.tooltip = L["The instance's loot list: reserve your items (MS or OS), see who reserved what."]
    d.whisper = W.Button(c, L["Whisper the organiser"], "ghost", function()
        local ev = E.Get(st.selected)
        if ev and ChatFrame_OpenChat then ChatFrame_OpenChat("/w " .. ns.Guild.WhisperName(ev.author) .. " ") end
    end)
    d.people = W.List(c, 22, function(row)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", 2, 0)
        row.role = W.Text(row, "small", "inkMuted", "RIGHT")
        row.role:SetPoint("RIGHT", -8, 0)
        row:SetScript("OnClick", function(self)
            local ev = E.Get(st.selected)
            local x = self.item and self.item.who
            if ev and x and presenceMode(ev) and self.item.status == "yes" then
                st.absent[ev.key] = st.absent[ev.key] or {}
                st.absent[ev.key][x.key] = not st.absent[ev.key][x.key] or nil
                fillDetail()
                return
            end
            if not (ev and ev.mine and x) or x.key == ns.Transport.MyKey() then return end
            -- One click, one invitation (the organiser's own click).
            local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or _G.InviteUnit
            local target = x.whisper or ns.Guild.WhisperName(x.key)
            if invite and target then pcall(invite, target) end
        end)
    end, function(row, p)
        local x = p.who
        local ev = E.Get(st.selected)
        local absent = ev and st.absent[ev.key] and st.absent[ev.key][x.key]
        row.name:SetText((absent and Theme.Hex("muted", x.name .. "  " .. L["(absent)"]) or Theme.ClassText(x.class, x.name))
            .. (x.guest and Theme.Hex("goldPale", "  " .. L["(friend)"])
                or (x.online and "" or Theme.Hex("muted", "  " .. L["(offline)"]))))
        row.role:SetText((x.role and L[x.role] or "") .. (p.status == "maybe" and ("  " .. L["maybe"]) or ""))
    end)
    d.c = c

    -- Form
    local f = CreateFrame("Frame", nil, panel)
    f:SetPoint("TOPLEFT", 12, -12)
    f:SetPoint("BOTTOMRIGHT", -12, 12)
    f:Hide()
    ui.form = f
    local t = W.Text(f, "title", "gold")
    t:SetPoint("TOPLEFT")
    t:SetText(L["Post an event"])
    local function label(text, anchor, y)
        local l = W.Text(f, "label", "inkMuted")
        l:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, y or -10)
        l:SetText(text)
        return l
    end
    local lk = label(L["WHAT"], t, -12)
    f.kinds = {}
    btns = {}
    for _, k in ipairs(E.KINDS) do
        local b = W.Button(f, L[k], "ghost", function()
            if st.form.kind ~= k then st.form.instance = nil end
            st.form.kind = k
            if (f.title:GetText() or "") == "" then f.title:SetText(L[k] .. " : ") end
            if f.instPop then f.instPop:Hide() end
            syncForm()
        end)
        f.kinds[k] = b
        btns[#btns + 1] = b
    end
    local firstKind = W.Row(btns, INNER, 26, 4, function(b) b:SetPoint("TOPLEFT", lk, "BOTTOMLEFT", 0, -4) end)
    f.title = W.Input(f, L["e.g. Blackrock Depths, full run"])
    f.title:SetPoint("TOPLEFT", firstKind, "BOTTOMLEFT", 0, -8)
    f.title:SetPoint("RIGHT")
    f.firstKind = firstKind
    -- Raid / Dungeon: pick the instance from the loot tables (D82, Kawa 2026-12-14).
    -- It fills the title and the group size and drives the loot reserves list.
    f.inst = W.Button(f, L["Pick instance"], "ghost", function()
        if f.instPop:IsShown() then f.instPop:Hide(); return end
        local raid = st.form.kind == "raid"
        local items = {}
        for _, inst in ipairs(ns.Loot.Instances()) do
            if (inst.r == true) == raid then items[#items + 1] = inst end
        end
        table.sort(items, function(a, b)
            if (a.f == true) ~= (b.f == true) then return a.f == true end      -- new in Forever first
            return a.n < b.n
        end)
        f.instList:SetItems(items)
        f.instPop:Show()
    end)
    -- Its own full-width row under the kinds (Kawa 2026-12-14: beside the title it overflowed the card).
    f.inst:SetHeight(26)
    f.inst:SetPoint("TOPLEFT", firstKind, "BOTTOMLEFT", 0, -8)
    f.inst:SetPoint("RIGHT")
    f.inst.tooltip = L["Pick the raid or dungeon: it fills the title and the group size, and loot reserves use its loot list."]
    f.instPop = CreateFrame("Frame", nil, f)
    f.instPop:Hide()
    f.instPop:SetFrameStrata("DIALOG")
    W.Box(f.instPop, "surfaceRaised", "lineGold", "md")
    -- The list covers the form below the button, never past the card.
    f.instPop:SetPoint("TOPLEFT", f.inst, "BOTTOMLEFT", 0, -2)
    f.instPop:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    f.instPop:EnableMouse(true)
    f.instList = W.List(f.instPop, 26, function(row)
        row.bg = W.Surface(row, "surface", "sm")
        row.bg:SetAlpha(0)
        row.text = W.Text(row, "body")
        row.text:SetPoint("LEFT", 8, 0)
        row.text:SetPoint("RIGHT", -40, 0)
        row.text:SetJustifyH("LEFT")
        row.size = W.Text(row, "small", "inkMuted")
        row.size:SetPoint("RIGHT", -6, 0)
        row:SetScript("OnEnter", function(self) self.bg:SetAlpha(1) end)
        row:SetScript("OnLeave", function(self) self.bg:SetAlpha(0) end)
        row:SetScript("OnClick", function(self)
            local inst = self.item
            if not inst then return end
            local old = st.form.instance and ns.Loot.Get(st.form.instance)
            local cur = f.title:GetText() or ""
            local prefix = L[st.form.kind] .. " : "
            if cur == "" or cur == prefix or (old and cur == prefix .. old.n) then f.title:SetText(prefix .. inst.n) end
            st.form.instance = inst.k
            if inst.s then for _, n in ipairs(SIZES) do if n == inst.s then st.form.max = n end end end
            f.instPop:Hide()
            syncForm()
        end)
    end, function(row, inst)
        row.text:SetText(inst.n .. (inst.f and Theme.Hex("goldPale", "  " .. L["new"]) or ""))
        row.size:SetText(inst.s and (inst.s .. "p") or "")
    end)
    f.instList:SetPoint("TOPLEFT", 4, -4)
    f.instList:SetPoint("BOTTOMRIGHT", -4, 4)
    if f.title.SetMaxLetters then f.title:SetMaxLetters(E.TITLE_MAX) end
    local lw = label(L["WHEN"], f.title)
    local quick = { { L["Now"], 0 }, { "+30 min", 30 }, { "+1 h", 60 }, { "+2 h", 120 } }
    btns = {}
    for _, q in ipairs(quick) do
        local b = W.Button(f, q[1], "ghost", function() quickTime(q[2]) end)
        f["q" .. q[2]] = b
        btns[#btns + 1] = b
    end
    W.Row(btns, INNER, 26, 4, function(b) b:SetPoint("TOPLEFT", lw, "BOTTOMLEFT", 0, -4) end)
    -- Day picker: up to E.PLAN_DAYS ahead (8 weeks). < and > move one day,
    -- "+1 week" jumps seven; past the last day it wraps back to today.
    local function shiftDay(n)
        local nd = st.form.day + n
        if nd > E.PLAN_DAYS then nd = 0 elseif nd < 0 then nd = E.PLAN_DAYS end
        st.form.day = nd
        st.form.exact = nil
        syncForm()
    end
    f.prev = W.Button(f, "<", "ghost", function() shiftDay(-1) end)
    f.prev.tooltip = L["One day earlier"]
    f.day = W.Button(f, "", "ghost", function() shiftDay(1) end)
    f.day.tooltip = L["Click for the next day. Events can be planned up to 8 weeks ahead."]
    f.next = W.Button(f, ">", "ghost", function() shiftDay(1) end)
    f.next.tooltip = L["One day later"]
    f.week = W.Button(f, "+7", "ghost", function() shiftDay(7) end)
    f.week.tooltip = L["One week later"]
    f.time = W.Input(f, "9:00 PM", 80)
    -- One row, same height as before: [<] [date] [>] [+7] [time]; the date gets the room.
    W.Row({ f.prev, f.day, f.next, f.week, f.time }, INNER, 26, 4, function(b) b:SetPoint("TOPLEFT", f.q0, "BOTTOMLEFT", 0, -6) end)
    f.prev:SetWidth(24); f.next:SetWidth(24); f.week:SetWidth(34); f.time:SetWidth(72)
    f.day:SetWidth(INNER - 24 - 24 - 34 - 72 - 4 * 4)
    f.time:HookScript("OnTextChanged", function(_, user) if user then st.form.exact = nil end end)
    f.weekly = W.Button(f, "", "ghost", function()
        st.form.weekly = not st.form.weekly
        syncForm()
    end)

    -- Audience: cycles through "everyone" and each tag; only those players are alerted.
    f.audience = W.Button(f, "", "ghost", function()
        local tags, cur, nxt = ns.Characters.TAGS, st.form.audience, nil
        if not cur then nxt = tags[1]
        else for i, tg in ipairs(tags) do if tg == cur then nxt = tags[i + 1] end end end
        st.form.audience = nxt
        syncForm()
    end)
    -- Friends of the guild (players outside it) may sign up with the add-on.
    f.guests = W.Button(f, "", "ghost", function()
        st.form.guests = not st.form.guests
        syncForm()
    end)
    f.guests.tooltip = L["Players outside the guild who have the add-on see this event and can sign up (Friend of the guild). On by default for every kind; untick for a guild-only event."]
    W.Row({ f.weekly, f.audience, f.guests }, INNER, 26, 6, function(b) b:SetPoint("TOPLEFT", f.prev, "BOTTOMLEFT", 0, -6) end)
    local ls = label(L["GROUP SIZE"], f.weekly)
    f.sizes = {}
    btns = {}
    for _, n in ipairs(SIZES) do
        local b = W.Button(f, tostring(n), "ghost", function()
            st.form.max = (st.form.max ~= n) and n or nil
            syncForm()
        end)
        f.sizes[n] = b
        btns[#btns + 1] = b
    end
    W.Row(btns, INNER, 24, 4, function(b) b:SetPoint("TOPLEFT", ls, "BOTTOMLEFT", 0, -4) end)
    -- Loot reserves (D78): optional; soft reserves per player. The instance comes
    -- from the title; hard reserves and the rest on the Loot & reserves page.
    local lr = label(L["SOFT RESERVES PER PLAYER"], f.sizes[SIZES[1]])
    f.reserves = {}
    btns = {}
    for n = 0, 3 do
        local b = W.Button(f, n == 0 and L["Off"] or tostring(n), "ghost", function()
            st.form.reserves = n
            syncForm()
        end)
        b.tooltip = L["Loot reserves are optional. With 1 to 3, each player reserves that many items of the instance (named in the title). Hard reserves: on the Loot & reserves page."]
        f.reserves[n] = b
        btns[#btns + 1] = b
    end
    W.Row(btns, INNER, 24, 4, function(b) b:SetPoint("TOPLEFT", lr, "BOTTOMLEFT", 0, -4) end)
    -- No "my role" here: posting an event does not sign the organiser up
    -- (Kawa, 2026-12-12); they answer from the event like everyone else.
    f.note = W.Input(f, L["A note (meeting point, level...)"])
    f.note:SetPoint("TOPLEFT", f.reserves[0], "BOTTOMLEFT", 0, -10)
    f.note:SetPoint("RIGHT")
    if f.note.SetMaxLetters then f.note:SetMaxLetters(E.NOTE_MAX) end
    f.err = W.Text(f, "small", "danger")
    f.err:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 0, -6)
    f.err:SetPoint("RIGHT")
    f.err:SetWordWrap(true)
    local cancel = W.Button(f, L["Cancel"], "ghost", function() setMode("view") end)
    local ok = W.Button(f, L["Post"], "primary", submit)
    W.Row({ cancel, ok }, INNER, 30, 8, function(b) b:SetPoint("BOTTOMLEFT") end)
end

local function show(_, args)
    if args and args.event and E.Get(args.event) then
        st.selected = args.event
        setMode("view")
    elseif args and args.post then setMode("add")
    elseif st.mode ~= "add" then setMode("view") end
    fillList()
end

ns.Window.AddPage({ section = "guild", key = "calendar", title = "Calendar", order = 3, build = build, show = show })
ns.Bus.On("Attendance.Changed", function()
    if ns.Window.Current and ns.Window.Current() == "guild/calendar" then ns.Window.Redraw() end
end)
ns.Bus.On("Events.Changed", function()
    if ns.Window.Current and ns.Window.Current() == "guild/calendar" then ns.Window.Redraw() end
end)
