----------------------------------------------------------------------
-- Angry Owl Nest - Friend of the guild pages (0.29.0, Kawa 2026-12-16:
-- "friends of the guild shall have the same HUD as the guild, only the
-- friend menus"). Until 0.28.0 friends had their own small panel; now they
-- get the guild window itself (same menu card, gold thread, resizable),
-- with two menus:
--
--   Friend of the guild  Events (sign up, role, soft reserves, who comes),
--                        Post an event, Recruitment (apply), Rules, Connection
--   Encyclopedia         every guide, like members (raids, macros, spells...)
--
-- Window.lua decides who is a friend (Window.GuestOnly) and hides every other
-- menu from them. The friends' rules (D67) are the first step (Window.Gate):
-- Friend of the guild > Rules, until "I have read and accept these rules".
-- Data and messages: Modules/Guests.lua.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local GuestView = {}
ns.GuestView = GuestView

local ui = {}            -- the pages' widgets (one window, built once per page)
local st = { selected = nil, kind = "dungeon", day = 1, min = 20 * 60, weekly = false,
    inst = nil, sr = 0, lv = nil }

local function events() return ns.Guests.Live() end
local function find(key)
    for _, e in ipairs(events()) do if e.k == key then return e end end
end

local function statusText()
    local s, gs = ns.Guests.status, ns.Guests.State()
    if s ~= "asking" and ns.Guests.Revoked() then
        return Theme.Hex("danger", string.format(L["Access removed: the officers of %s removed your access to their events."], gs.guild or "?"))
    end
    if s == "asking" then
        return Theme.Hex("goldPale", ns.Guests.Receiving() and L["The guild is answering. This can take up to a minute..."]
            or L["Asking the guild..."])
    end
    local why = s == "nobody" and L["No reply yet. Your contact needs the add-on, and cannot reply during a boss fight."]
        or s == "offline" and L["Not online, or the name is misspelled."]
        or s == "partial" and L["The guild's reply stopped halfway."]
        or s == "unsent" and L["Your question could not be sent. Wait a moment."]
    if why then
        return Theme.Hex("goldBright", why .. " " .. (#gs.contacts > 0 and L["Click Refresh to try again, or type another member's name."]
            or L["Type a member's name and click Connect to try again."]))
    end
    if s == "nocontact" or #gs.contacts == 0 then
        return L["Type the name of the guild member who invited you, then click Connect."]
    end
    if gs.at then return string.format(L["Updated %s"], W.Ago(gs.at)) end
    return ""
end

----------------------------------------------------------------------
-- Pages
----------------------------------------------------------------------
-- My answer while I pick it (Kawa 2026-12-17): Yes / Maybe / No and the role
-- are only picked; "Save my answer" sends them to the guild.
local function draftFor(e)
    if st.draft and st.draft.k == e.k then return st.draft end
    local mine = ns.Guests.MyAnswer(e.k)
    st.draft = { k = e.k, s = ns.Events.Choice(mine), r = mine and mine.r }
    st.saveErr = nil
    return st.draft
end

local function fillEvents()
    local f = ui
    local items = {}
    for _, e in ipairs(events()) do items[#items + 1] = e end
    f.list:SetItems(items)
    f.none:SetShown(#items == 0)
    if f.month then f.month:Fill() end
    local e = st.selected and find(st.selected)
    f.detail:SetShown(e ~= nil)
    local picked
    for _, row in ipairs(f.list.rows or {}) do if row:IsShown() and row.item and row.item.k == st.selected then picked = row end end
    f.thread2:Link(picked, e and f.detail or nil)
    if not e then return end
    local mine = ns.Guests.MyAnswer(e.k)
    f.dTitle:SetText(Theme.Hex("goldPale", (e.kd and L[e.kd]:upper() or "") .. "  ") .. e.t .. (e.x and Theme.Hex("muted", "  " .. L["(cancelled)"]) or ""))
    f.dWhen:SetText(ns.Events.WhenServer(e.at) .. (e.d and string.format(L[", about %d min"], e.d) or "")
        .. (e.lv and ("  " .. Theme.Hex("goldPale", string.format(L["level %d+"], e.lv))) or "")
        .. (e.w and Theme.Hex("muted", "  " .. L["(every week)"]) or "")
        .. (e.by and ("   " .. Theme.Hex("muted", string.format(L["Posted by %s"], e.by))) or ""))
    f.dNote:SetText(e.n or "")
    local dr = draftFor(e)
    for k, b in pairs(f.answers) do
        b:SetBorderColor(dr.s == k and "gold" or "line")
        b:SetDisabled(e.x == true)
    end
    for k, b in pairs(f.roles) do
        b:SetBorderColor(dr.s ~= "no" and dr.r == k and "gold" or "line")
        b:SetDisabled(e.x == true or dr.s == "no")
    end
    -- Save my answer, and what happened to it: not saved, sent, received.
    local dirty = dr.s ~= ns.Events.Choice(mine) or (dr.s ~= "no" and dr.r ~= (mine and mine.r))
    -- Signed up with another of my characters: Save again to come with this one (D134).
    local other = mine and mine.s ~= "no" and mine.c and mine.c ~= ns.Transport.MyKey() and mine.c or nil
    f.save:SetDisabled(e.x == true or not ((dirty or other) and dr.s))
    local gs = ns.Guests.State()
    local status
    if st.saveErr then
        status = Theme.Hex("danger", st.saveErr)
    elseif dirty and dr.s then
        status = Theme.Hex("goldBright", L["Not saved yet: click Save my answer."])
    elseif mine then
        local what = L[ns.Events.Choice(mine)] .. (mine.s ~= "no" and mine.r and (", " .. L[mine.r]) or "")
        if ns.Guests.status == "asking" then
            status = Theme.Hex("goldPale", string.format(L["Sending to the guild: %s"], what))
        elseif gs.at and mine.t and gs.at >= mine.t and ns.Guests.status == "ok" then
            status = Theme.Hex("success", "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t "
                .. string.format(L["Saved, the guild has it: %s"], what))
        else
            status = Theme.Hex("danger", string.format(L["Saved here, not sent yet (%s): nobody from the guild answered. It is sent again by itself every 15 minutes."], what))
        end
    else
        status = Theme.Hex("muted", L["Pick your answer and your role, then Save."])
    end
    if other and not dirty and not st.saveErr then
        status = status .. "\n" .. Theme.Hex("goldPale", string.format(
            L["You come with %s. Click Save my answer to come with this character instead."], ns.Events._NameOf(other)))
    end
    -- Picked or in reserve, once the leader chose (D124).
    if e.me and mine and mine.s ~= "no" and not dirty then
        status = status .. "\n" .. (e.me == "in" and Theme.Hex("success", L["You are picked for this raid."])
            or Theme.Hex("goldPale", L["You are in reserve: you come if a seat gets free."]))
    end
    -- For a team (D127): its players come first.
    if e.tn and not e.me and not dirty then
        status = status .. "\n" .. Theme.Hex("goldPale", string.format(e.ti and L["This event is for your team, %s."]
            or L["This event is for the team %s: its players come first, the others are reserves."], e.tn))
    end
    -- The early sign-up bonus, when the officers turned it on for friends (D138).
    local eb, ebColor = ns.EarlyBonus.Line(gs.eb, e.kd, e.at, mine and mine.s == "yes" and (mine.f or mine.t) or nil)
    if eb and not e.x then status = status .. "\n" .. Theme.Hex(ebColor, eb) end
    f.answerErr:SetText(status)
    local res = (e.sr or 0) > 0 or #(e.hr or {}) > 0
    f.loot:SetShown(res and not e.x)
    f.loot.label:SetText((e.sr or 0) > 0 and string.format(L["Reserve loot (%d / %d)"], mine and mine.sr and #mine.sr or 0, e.sr)
        or L["Loot list (hard reserves)"])
    -- Who signed up (sent by members from 0.9.0-dev95 on; older ones send counts only).
    local people, roles = e.p or {}, { tank = 0, heal = 0, dps = 0 }
    for _, x in ipairs(people) do if not x.m and x.r and roles[x.r] then roles[x.r] = roles[x.r] + 1 end end
    f.count:SetText(ns.SignupCount(e.y, e.max, e.pn)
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
    local f = ui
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
    for n, b in pairs(f.levels) do b:SetBorderColor((st.lv or 0) == n and "gold" or "line") end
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
    local f = ui
    -- Apply is two steps (D137): the trial rules, then "I accept" sends it.
    for _, c in ipairs(f.recruitCards) do c:SetShown(not st.joining) end
    f.joinCard:SetShown(st.joining == true)
    if st.joining then
        if f.joinShown ~= ns.Guests.JoinRules() then
            f.joinShown = ns.Guests.JoinRules()
            f.joinText:SetText(f.joinShown)
        end
        return
    end
    local gs = ns.Guests.State()
    f.ad:SetText(gs.ad or Theme.Hex("muted", L["The officers have not written a recruitment text yet. You can still apply below."]))
    local open = ns.Guests.Recruiting()
    f.classes:Fill(open, not open and L["The officers have not picked the classes yet. You can still apply below."] or nil)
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
    local must = ns.Guests.MustSign() and not ns.Guests.Revoked()
    ui.accept:SetShown(must)
    ui.mustHint:SetShown(must)
    ui.rulesPageHead:SetText(string.format(L["Rules for friends of %s"], guild or "?"))
    ui.rulesPage:SetText(text or Theme.Hex("muted", L["No rules yet: connect to the guild first."]))
end


-- Status of the connection: asking, nobody answered, updated when.
GuestView.Status = statusText

-- A pick (not saved yet): an answer, or a role (a role means I come).
local function answer(status, role)
    local e = st.selected and find(st.selected)
    if not e or e.x then return end
    local dr = draftFor(e)
    st.saveErr = nil
    if status then dr.s = status end
    if role then
        dr.r = role
        if not dr.s or dr.s == "no" then dr.s = "yes" end
    end
    fillEvents()
end

local function saveAnswer(btn)
    local e = st.selected and find(st.selected)
    if not e or e.x then return end
    local dr = draftFor(e)
    if not dr.s then return end
    if dr.s ~= "no" and not dr.r then
        st.saveErr = L["Pick your role: Tank, Healer or DPS."]
    else
        local ok, err = ns.Guests.Answer(e.k, dr.s, dr.s ~= "no" and dr.r or nil)
        if ok then
            st.draft, st.saveErr = nil, nil
            btn:Confirm()
        else
            st.saveErr = L[err or "Could not save: try again."]
        end
    end
    fillEvents()
end

-- The month on top of the friend's events (Kawa 2026-12-17: "like us"):
-- the guild's events open to friends, a click on a day opens its event.
local function friendEventsOn(d0, d1, now)
    local out = {}
    for _, e in ipairs(events()) do
        local at = not e.x and ns.Events.OccursIn({ at = e.at, weekly = e.w }, d0, d1, now)
        if at then
            out[#out + 1] = { kind = e.kd, title = e.t, instance = e.ins, at = at, k = e.k, max = e.max, y = e.y }
        end
    end
    table.sort(out, function(a, b) return a.at < b.at end)
    return out
end
local friendMonth = {
    on = friendEventsOn,
    tip = function(x)
        local mine = ns.Guests.MyAnswer(x.k)
        local going = ns.Events.Signed(ns.Events.Choice(mine))
        return ns.Util.Clock(x.at) .. "  " .. x.title
            .. Theme.Hex("muted", "  " .. (x.max and string.format("%d/%d", x.y or 0, x.max) or tostring(x.y or 0)))
            .. (going and ("  " .. Theme.Hex("success", L["(you go)"])) or "")
    end,
    picked = function(d0) return st.fday == d0 end,
}
local function friendPickDay(d0, ev)
    st.fday = d0
    local first = ev or friendEventsOn(d0, d0 + 86400, ns.Util.Now())[1]
    if first then st.selected = first.k end
    if ui.answerErr then st.saveErr = nil end
    fillEvents()
end

-- The page on screen, filled again (data came in, a button was clicked).
local FILL = {}
local function refresh()
    local cur = ns.Window.Current and ns.Window.Current()
    local key = cur and cur:match("^friend/(.+)$")
    if key and FILL[key] then FILL[key]() end
    if ns.Window.RefreshHeader then ns.Window.RefreshHeader() end
end
GuestView.Fill = refresh

local function card(parent)
    local c = W.Card(parent)
    return c
end

local MONTH_NAMES = { "January", "February", "March", "April", "May", "June", "July", "August",
    "September", "October", "November", "December" }

local function buildEvents(pg)
    local f = ui
    -- Like the members' Calendar: the month and the events on the left, the event on the
    -- right, full height, so its buttons always fit (Kawa 2026-12-23).
    local d = card(pg)
    d:SetPoint("TOPRIGHT")
    d:SetPoint("BOTTOMRIGHT")
    d:SetWidth(328)
    f.detail = d
    local top = card(pg)
    top:SetPoint("TOPLEFT")
    top:SetPoint("RIGHT", d, "LEFT", -W.COL_GAP, 0)
    top:SetHeight(300)
    pg.first = top
    if not friendMonth.month then
        local t = ns.Util.Date(ns.Util.Now())
        friendMonth.month = t and { t.year, t.month } or { 2026, 12 }
    end
    local function shift(n)
        local y, m = friendMonth.month[1], friendMonth.month[2] + n
        if m < 1 then y, m = y - 1, 12 elseif m > 12 then y, m = y + 1, 1 end
        friendMonth.month = { y, m }
        f.month:Fill()
        f.monthTitle:SetText((L[MONTH_NAMES[m]] .. " " .. y):upper())
    end
    local prevM = W.Button(top, "<", "ghost", function() shift(-1) end)
    prevM:SetSize(28, 24)
    prevM:SetPoint("TOPLEFT", 10, -8)
    prevM.tooltip = L["Previous month"]
    f.monthTitle = W.Text(top, "heading", "gold", "CENTER")
    f.monthTitle:SetPoint("LEFT", prevM, "RIGHT", 4, 0)
    f.monthTitle:SetWidth(150)
    local nextM = W.Button(top, ">", "ghost", function() shift(1) end)
    nextM:SetSize(28, 24)
    nextM:SetPoint("LEFT", f.monthTitle, "RIGHT", 4, 0)
    nextM.tooltip = L["Next month"]
    f.month = ns.CalendarMonth(top, friendPickDay, friendMonth)
    f.month:SetPoint("TOPLEFT", prevM, "BOTTOMLEFT", 0, -6)
    f.month:SetPoint("BOTTOMRIGHT", -10, 10)
    shift(0)
    pg:SetScript("OnSizeChanged", function(_, _, h)
        top:SetHeight(math.max(240, math.floor((h or 560) * 0.58)))
    end)
    local listCard = card(pg)
    listCard:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -10)
    listCard:SetPoint("BOTTOMLEFT")
    listCard:SetPoint("RIGHT", d, "LEFT", -W.COL_GAP, 0)
    local mHint = W.Text(listCard, "small", "inkMuted")
    mHint:SetPoint("TOPLEFT", 10, -8)
    mHint:SetPoint("RIGHT", -8, 0)
    mHint:SetText(L["Click a day or an event: it opens on the right. Hours are server time."])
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
            if ui.answerErr then ui.answerErr:SetText("") end
            fillEvents()
        end)
    end, function(row, e)
        local mine = ns.Guests.MyAnswer(e.k)
        row:SetBorderColor(st.selected == e.k and "gold" or "line")
        row.title:SetText((e.x and Theme.Hex("muted", e.t) or e.t)
            .. (mine and Theme.Hex("success", "  " .. L[ns.Events.Choice(mine)]) or ""))
        row.sub:SetText(ns.Events.When(e.at) .. "   "
            .. ns.SignupCount(e.y, e.max, e.pn))
    end)
    f.list:SetPoint("TOPLEFT", 8, -28)
    f.list:SetPoint("BOTTOMRIGHT", -8, 8)
    f.none = W.Text(listCard, "small", "inkMuted", "CENTER")
    f.none:SetPoint("TOP", 0, -40)
    W.FitWidth(f.none, 260)
    f.none:SetWordWrap(true)
    f.none:SetText(L["No event open to friends yet."])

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
    for _, k in ipairs(ns.Events.CHOICES) do
        f.answers[k] = W.Button(inner, L[k], "ghost", function() answer(k) end)
        list[#list + 1] = f.answers[k]
    end
    f.answers.bench.tooltip = L["As a reserve: you can fill in if someone is missing."]
    W.Row(list, 300, 28, 6, function(b) b:SetPoint("TOPLEFT", f.dNote, "BOTTOMLEFT", 0, -14) end)
    list = {}
    for _, k in ipairs(ns.Events.ROLES) do
        f.roles[k] = W.Button(inner, L[k], "ghost", function() answer(nil, k) end)
        list[#list + 1] = f.roles[k]
    end
    W.Row(list, 300, 28, 6, function(b) b:SetPoint("TOPLEFT", f.answers.yes, "BOTTOMLEFT", 0, -8) end)
    f.save = W.Button(inner, L["Save my answer"], "primary", function(self) saveAnswer(self) end)
    f.save:SetSize(300, 30)
    f.save:SetPoint("TOPLEFT", f.roles[ns.Events.ROLES[1]], "BOTTOMLEFT", 0, -10)
    f.save.tooltip = L["Sends your answer and role to the guild."]
    f.answerErr = W.Text(inner, "small", "inkMuted")
    f.answerErr:SetPoint("TOPLEFT", f.save, "BOTTOMLEFT", 0, -6)
    f.answerErr:SetPoint("RIGHT")
    f.answerErr:SetJustifyH("LEFT")
    f.answerErr:SetWordWrap(true)
    -- Loot reserves (D78): when the organiser turned them on.
    f.loot = W.Button(inner, L["Reserve loot"], "primary", function()
        local e = st.selected and find(st.selected)
        if e and ns.LootPicker then ns.LootPicker.Open(e.k) end
    end)
    f.loot:SetSize(300, 28)
    f.loot:SetPoint("TOPLEFT", f.answerErr, "BOTTOMLEFT", 0, -10)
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
        local st0 = st.selected and find(st.selected)
        row.role:SetText((x.r and L[x.r] or "") .. (x.b and ("  " .. L["on the bench"]) or (x.m and ("  " .. L["maybe"]) or ""))
            .. ((st0 and st0.pn) and ("  " .. (x.k and Theme.Hex("success", L["picked"]) or (x.b and "" or L["reserve"]))) or ""))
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
    local f = ui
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
    sub:SetText(L["The guild's members and friends see it in their calendar and sign up. Best hours: Availability > Whole guild."])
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
    timeLab:SetText(L["TIME (server)"])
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
    -- Level requirement (Kawa 2026-12-16): characters under it can't sign up.
    local lvLab = W.Text(form, "label", "goldPale")
    lvLab:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 0, -4)
    lvLab:SetText(L["MINIMUM LEVEL"])
    f.levels = {}
    local lvList = {}
    for _, n in ipairs(ns.Events.LEVEL_STEPS) do
        local b = W.Button(form, n == 0 and L["Any"] or tostring(n), "ghost", function()
            st.lv = n > 0 and n or nil
            fillPost()
        end)
        b.tooltip = L["Characters under this level can't sign up (Yes or Maybe)."]
        f.levels[n] = b
        lvList[#lvList + 1] = b
    end
    W.Row(lvList, 440, 24, 4, function(b) b:SetPoint("TOPLEFT", lvLab, "BOTTOMLEFT", 0, -4) end)
    f.note = W.Input(form, L["A note (meeting point, level...)"], 440)
    f.note:SetPoint("TOPLEFT", lvList[1], "BOTTOMLEFT", 0, -10)
    if f.note.SetMaxLetters then f.note:SetMaxLetters(ns.Events.NOTE_MAX) end
    f.postErr = W.Text(form, "small", "danger")
    f.postErr:SetPoint("BOTTOMLEFT", 14, 18)
    f.postErr:SetPoint("RIGHT", -170, 0)
    f.postErr:SetJustifyH("LEFT")
    f.postErr:SetWordWrap(true)
    local post = W.Button(form, L["Post"], "primary", function()
        local id, err = ns.Guests.PostEvent({ kind = st.kind, title = f.title:GetText(), at = postWhen(),
            max = tonumber(f.max:GetText() or ""), weekly = st.weekly, note = f.note:GetText(),
            instance = (st.kind == "raid" or st.kind == "dungeon") and st.inst or nil, reserves = st.sr,
            minLevel = st.lv })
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
    mh:SetText(L["MY EVENTS"] .. Theme.Hex("muted", "  " .. L["server time"]))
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
    local f = ui
    local adCard = card(pg)
    adCard:SetPoint("TOPLEFT")
    adCard:SetPoint("RIGHT")
    adCard:SetHeight(108)
    pg.first = adCard
    local ah = W.Text(adCard, "heading", "gold")
    ah:SetPoint("TOPLEFT", 14, -12)
    ah:SetText(L["WE ARE RECRUITING"])
    f.ad = W.ScrollText(adCard, "reading")
    f.ad:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 0, -10)
    f.ad:SetPoint("BOTTOMRIGHT", -30, 12)
    -- The specs the guild recruits (Officers > Class recruitment, Kawa 2026-12-21).
    f.classes = ns.RecruitGrid.New(pg)
    f.classes:SetPoint("TOPLEFT", adCard, "BOTTOMLEFT", 0, -W.COL_GAP)
    f.classes:SetPoint("RIGHT")
    local apCard = card(pg)
    apCard:SetPoint("TOPLEFT", f.classes, "BOTTOMLEFT", 0, -W.COL_GAP)
    apCard:SetPoint("RIGHT")
    apCard:SetHeight(188)          -- Apply on screen at the smallest window
    local ph = W.Text(apCard, "heading", "gold")
    ph:SetPoint("TOPLEFT", 14, -12)
    ph:SetText(L["APPLY"])
    local pl = W.Text(apCard, "body", "goldPale")
    pl:SetPoint("TOPLEFT", ph, "BOTTOMLEFT", 0, -6)
    pl:SetText(L["Tell us about yourself and why you'd like to join."])
    f.applyBox = W.TextArea(apCard, ns.Events.APPLY_MAX)
    f.applyBox:SetPoint("TOPLEFT", pl, "BOTTOMLEFT", 0, -10)
    f.applyBox:SetPoint("RIGHT", -14, 0)
    f.applyBox:SetHeight(84)
    f.applyBox.box:HookScript("OnTextChanged", function(_, user) if user then f.applyDirty = true end end)
    local send = W.Button(apCard, L["Apply"], "primary", function()
        local ok, err = ns.Guests.CanApply(f.applyBox:GetText())
        f.applyMsg = not ok or nil
        st.joining = ok or nil
        if not ok then f.applyStatus:SetText(Theme.Hex("danger", L[err] or err or "?")) end
        fillRecruit()
    end)
    send:SetSize(140, 30)
    send:SetPoint("BOTTOMRIGHT", -14, 12)
    f.applyStatus = W.Text(apCard, "small", "inkMuted")
    f.applyStatus:SetPoint("RIGHT", send, "LEFT", -12, 0)
    f.applyStatus:SetPoint("LEFT", 14, 0)
    f.applyStatus:SetJustifyH("LEFT")
    f.recruitCards = { adCard, f.classes, apCard }
    -- The rules, before the application leaves (Kawa 2026-12-23).
    local jc = card(pg)
    f.joinCard = jc
    jc:SetPoint("TOPLEFT")
    jc:SetPoint("BOTTOMRIGHT")
    jc:Hide()
    local jh = W.Text(jc, "heading", "gold")
    jh:SetPoint("TOPLEFT", 14, -12)
    jh:SetText(L["BEFORE YOU APPLY: THE TRIAL PERIOD"])
    local accept = W.Button(jc, L["I accept, send my application"], "primary", function()
        local ok, err = ns.Guests.Apply(f.applyBox:GetText())
        st.joining = nil
        if ok then f.applyDirty = false end
        f.applyMsg = not ok or nil
        if not ok then f.applyStatus:SetText(Theme.Hex("danger", L[err] or err or "?")) end
        fillRecruit()
    end)
    accept:SetSize(260, 32)
    accept:SetPoint("BOTTOMRIGHT", -14, 12)
    local back = W.Button(jc, L["Back"], "ghost", function() st.joining = nil; fillRecruit() end)
    back:SetSize(100, 32)
    back:SetPoint("RIGHT", accept, "LEFT", -10, 0)
    f.joinText = W.ScrollText(jc, "reading")
    f.joinText:SetPoint("TOPLEFT", jh, "BOTTOMLEFT", 0, -12)
    f.joinText:SetPoint("BOTTOMRIGHT", -30, 56)
end

local function buildRules(pg)
    local f = ui
    local c = card(pg)
    c:SetPoint("TOPLEFT")
    c:SetPoint("BOTTOMRIGHT")
    pg.first = c
    f.rulesPageHead = W.Text(c, "heading", "gold")
    f.rulesPageHead:SetPoint("TOPLEFT", 14, -12)
    -- First step (D67): accept them, then the other pages open.
    f.accept = W.Button(c, L["I have read and accept these rules"], "primary", function()
        ns.Guests.AcceptCharter()
        ns.Window.Show("friend", "events")
    end)
    f.accept:SetSize(320, 32)
    f.accept:SetPoint("BOTTOM", 0, 14)
    f.mustHint = W.Text(c, "small", "goldPale", "CENTER")
    f.mustHint:SetPoint("BOTTOM", f.accept, "TOP", 0, 8)
    f.mustHint:SetText(L["Read the rules and accept them to see the events."])
    f.rulesPage = W.ScrollText(c, "reading")
    f.rulesPage:SetPoint("TOPLEFT", f.rulesPageHead, "BOTTOMLEFT", 0, -12)
    f.rulesPage:SetPoint("RIGHT", -30, 0)
    f.rulesPage:SetPoint("BOTTOM", f.mustHint, "TOP", 0, 10)
end


-- Connection: the member who invited me, and the specs I play (D83).
local function fillConnect()
    local f = ui
    f.status:SetText(statusText())
    local gs = ns.Guests.State()
    f.discord:Fill({ { label = L["Your link"], url = gs.dc } })
    f.specCard:ClearAllPoints()
    f.specCard:SetPoint("TOPLEFT", f.discord:IsShown() and f.discord or f.connectCard, "BOTTOMLEFT", 0, -W.COL_GAP)
    f.contacts:SetText(#gs.contacts > 0 and (L["Asked first: "] .. table.concat(gs.contacts, ", "))
        or Theme.Hex("muted", L["Nobody yet."]))
    -- The card grows with its two texts (a long status, many contacts).
    f.connectCard:SetHeight(math.max(190, 130 + (f.status:GetStringHeight() or 0) + (f.contacts:GetStringHeight() or 0)))
    local saved = ns.Guests.MySpecs(f.specClass)
    local pick = st.specDraft or saved
    local picked = {}
    for _, sp in ipairs(pick) do picked[sp] = true end
    for _, b in ipairs(f.specs or {}) do b:SetBorderColor(picked[b.spec] and "gold" or "line") end
    if f.specSave then
        local main = ns.Guests.MyMain() ~= nil and ns.Guests.MyMain() == ns.Transport.MyKey()
        if st.mainDraft == main then st.mainDraft = nil end
        if st.mainDraft ~= nil then main = st.mainDraft end
        f.mainTick.label:SetText(W.Tick(main, L["This is my main character"]))
        local dirty = st.specDraft ~= nil or st.mainDraft ~= nil
        f.specSave:SetDisabled(not dirty)
        if dirty then f.specState:SetText(Theme.Hex("goldBright", L["Not saved yet: click Save my specs."])) end
    end
end

local function buildConnect(pg)
    local f = ui
    local c = card(pg)
    c:SetPoint("TOPLEFT")
    c:SetSize(520, 190)
    pg.first = c
    local h = W.Text(c, "heading", "gold")
    h:SetPoint("TOPLEFT", 14, -12)
    h:SetText(L["CONNECT TO THE GUILD"])
    local sub = W.Text(c, "small", "inkMuted")
    sub:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -4)
    sub:SetPoint("RIGHT", -14, 0)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(true)
    sub:SetText(L["Type the name of the guild member who invited you, then click Connect. A right-click invitation connects you by itself."])
    f.contact = W.Input(c, L["Guild contact, e.g. Kawa Doe"], 240)
    f.contact:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -12)
    local connect = W.Button(c, L["Connect"], "primary", function()
        ns.Guests.Refresh(f.contact:GetText())
        f.contact:SetText("")
        fillConnect()
    end)
    connect:SetSize(110, 26)
    connect:SetPoint("LEFT", f.contact, "RIGHT", 8, 0)
    local again = W.Button(c, L["Refresh"], "ghost", function() ns.Guests.Refresh(); fillConnect() end)
    again:SetSize(90, 26)
    again:SetPoint("LEFT", connect, "RIGHT", 8, 0)
    f.status = W.Text(c, "small", "inkMuted")
    f.status:SetPoint("TOPLEFT", f.contact, "BOTTOMLEFT", 0, -12)
    f.status:SetPoint("RIGHT", -14, 0)
    f.status:SetJustifyH("LEFT")
    f.status:SetWordWrap(true)
    f.contacts = W.Text(c, "small", "goldPale")
    f.contacts:SetPoint("TOPLEFT", f.status, "BOTTOMLEFT", 0, -8)
    f.contacts:SetPoint("RIGHT", -14, 0)
    f.contacts:SetJustifyH("LEFT")
    f.contacts:SetWordWrap(true)

    -- The guild's Discord link (Kawa 2026-12-17), when its officers set one.
    f.connectCard = c
    f.discord = W.DiscordCard(pg, 520, 90)
    f.discord:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, -W.COL_GAP)

    -- My specs: the 2 I play of my class's 3; the guild sees them on its friends list.
    local sc = card(pg)
    f.specCard = sc
    sc:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, -W.COL_GAP)
    sc:SetSize(520, 96)
    local sh = W.Text(sc, "heading", "gold")
    sh:SetPoint("TOPLEFT", 14, -12)
    sh:SetText(L["MY SPECS (PICK 2)"])
    f.specs = {}
    local cls = UnitClass and select(2, UnitClass("player"))
    f.specClass = cls
    local list = {}
    for _, spec in ipairs(ns.Guests.SPECS[cls or ""] or {}) do
        local b = W.Button(sc, L[spec], "ghost", function()
            -- A pick (2 at most, the oldest drops); Save my specs sends it.
            local cur, out, had = st.specDraft or ns.Guests.MySpecs(cls), {}, false
            for _, s in ipairs(cur) do if s == spec then had = true else out[#out + 1] = s end end
            if not had then
                out[#out + 1] = spec
                while #out > ns.Guests.SPECS_MAX do table.remove(out, 1) end
            end
            st.specDraft = out
            fillConnect()
        end)
        b.spec = spec
        b.tooltip = L["The specs you play (2 at most). The guild sees them on its friends list."]
        f.specs[#f.specs + 1] = b
        list[#list + 1] = b
    end
    if #list > 0 then
        W.Row(list, 492, 28, 6, function(b) b:SetPoint("TOPLEFT", sh, "BOTTOMLEFT", 0, -10) end)
        sc:SetHeight(170)
        -- My main (D134): the name on my line of the guild's friends list.
        f.mainTick = W.Button(sc, "", "ghost", function()
            local main = st.mainDraft
            if main == nil then main = ns.Guests.MyMain() ~= nil and ns.Guests.MyMain() == ns.Transport.MyKey() end
            st.mainDraft = not main
            fillConnect()
        end)
        f.mainTick:SetSize(220, 26)
        f.mainTick:SetPoint("TOPLEFT", list[1], "BOTTOMLEFT", 0, -8)
        f.mainTick.tooltip = L["The guild sees one line for all your characters, under your main. Without a choice: your highest level."]
        f.specSave = W.Button(sc, L["Save my specs"], "primary", function(self)
            if st.specDraft then ns.Guests.SetSpecs(cls, st.specDraft) end
            if st.mainDraft ~= nil then ns.Guests.SetMain(st.mainDraft) end
            st.specDraft, st.mainDraft = nil, nil
            self:Confirm()
            f.specState:SetText(Theme.Hex("success", L["Saved."]))
            fillConnect()
        end)
        f.specSave:SetSize(150, 28)
        f.specSave:SetPoint("TOPLEFT", f.mainTick, "BOTTOMLEFT", 0, -8)
        f.specState = W.Text(sc, "small", "inkMuted")
        f.specState:SetPoint("LEFT", f.specSave, "RIGHT", 10, 0)
    end
end

----------------------------------------------------------------------
-- The pages, in the guild window
----------------------------------------------------------------------
FILL.events, FILL.post, FILL.recruit, FILL.rules, FILL.connect = fillEvents, fillPost, fillRecruit, fillRules, fillConnect

local function page(key, title, order, builder)
    ns.Window.AddPage({ section = "friend", key = key, title = title, order = order,
        build = builder,
        show = function(pg)
            FILL[key]()
            ns.Window.LinkPage(pg.first, pg.first)      -- the gold thread on to the page's first card
        end })
end
-- My availability (Kawa 2026-12-17): paint my usual week (sent to the guild
-- with my next question), or see the whole guild's week to plan an event.
local function buildAvail(pg)
    local scroll = CreateFrame("ScrollFrame", nil, pg, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", -26, 0)
    local inner = CreateFrame("Frame", nil, scroll)
    inner:SetSize(ns.AvailabilityView.WIDTH, ns.AvailabilityView.HEIGHT)
    scroll:SetScrollChild(inner)
    local c = W.Card(inner)
    c:SetPoint("TOPLEFT", 0, 0)
    c:SetSize(ns.AvailabilityView.WIDTH, ns.AvailabilityView.HEIGHT)
    ns.AvailabilityView.Build(c)
    scroll:HookScript("OnSizeChanged", function(self)
        local w = ns.AvailabilityView.Fit(self:GetWidth())
        inner:SetWidth(w)
        c:SetWidth(w)
    end)
    pg.first = c
end
FILL.availability = function() if ns.AvailabilityView then ns.AvailabilityView.Show() end end

page("events", "Events", 1, buildEvents)
page("availability", "Availability", 2, buildAvail)
page("post", "Post an event", 3, buildPost)
page("recruit", "Recruitment", 4, buildRecruit)
page("rules", "Rules", 5, buildRules)
page("connect", "Connection", 6, buildConnect)

-- Open the friend's window (the invitation card, /nest friend), asking the
-- guild again when the last answer is over a minute old.
function GuestView.Show(pageKey)
    ns.Window.Show("friend", pageKey)
    local gs = ns.Guests.State()
    if #gs.contacts > 0 and (not gs.at or ns.Util.Now() - gs.at > 60) then ns.Guests.Refresh() end
end

function GuestView.Toggle() ns.Window.Toggle() end

-- Tests: open a page, type a title.
function GuestView._Page(key) ns.Window.Show("friend", key) end
function GuestView._Title(text) ui.title:SetText(text) end

-- New friends' rules to accept: the window opens on them by itself, once a session (D67).
local rulesShown
ns.Bus.On("Guests.Changed", function()
    if ns.Window.Current and ns.Window.Current() then refresh() return end
    if ns.Guests.MustSign() and not rulesShown and ns.Window and ns.Window.GuestOnly() then
        rulesShown = true
        ns.OutOfCombat(function() ns.Window.Show("friend", "rules") end)
    end
end)
