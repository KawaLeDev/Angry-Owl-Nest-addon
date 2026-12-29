----------------------------------------------------------------------
-- Angry Owl Nest - Guild > Calendar (month grid, D86)
-- Left: the month, black day cells with the icon of each event (Onyxia's
-- head for Onyxia...), < and > for other months, filters (All, Mine, kinds);
-- under it, the events of the picked day and after. Right: one event (join in
-- one click, choose a role, who comes), or the form to post one: click a day
-- in the month, set the time with < and >, done. The organiser can announce
-- it in guild chat and invite people with a click each.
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
local T = ns.Teams

local function kindText(k) return Theme.Hex(KIND_COLOR[k] or "goldPale", L[k]) end

-- The icon of an event: its raid's when the title names one, else its kind's.
local function eventIcon(ev)
    if ev.kind == "raid" then
        local inst = ev.instance and ns.Loot.Get(ev.instance)
        local t = " " .. ns.Util.Lower((inst and inst.n or "") .. " " .. (ev.title or "")):gsub("[^%w]", " ") .. " "
        for _, r in ipairs(RAID_ICON) do
            if t:find(" " .. r[1], 1, true) then return I .. r[2], r[3] end
        end
    end
    return I .. (KIND_ICON[ev.kind] or KIND_ICON.other)
end
-- How many signed up, against the seats (Kawa 2026-12-23: more may sign up than
-- there are seats): "8 / 10 going", "15 signed up, 10 seats", "10 / 10 picked".
function ns.SignupCount(going, max, picked)
    if picked then return string.format(max and L["%d / %d picked"] or L["%d picked"], picked, max or 0) end
    if max and going > max then return string.format(L["%d signed up, %d seats"], going, max) end
    return string.format(max and L["%d / %d going"] or L["%d going"], going, max or 0)
end
-- The same for an event: until the leader picks, a team's event counts the team's players.
-- `short`: without the others (the narrow lists).
local function eventCount(ev, short)
    if ev.team and not ev.picks then
        local others = #ev.going - ev.seated
        return string.format(ev.max and L["%d / %d from the team"] or L["%d from the team"], ev.seated, ev.max or 0)
            .. ((others > 0 and not short) and string.format(L[", +%d"], others) or "")
    end
    return ns.SignupCount(#ev.going, ev.max, ev.picks and ev.picked)
end
-- Lists: my team's events first, then those for everyone, then the other teams' (greyed), by time.
local function teamFirst(a, b)
    local ra, rb = T.Rank(a), T.Rank(b)
    if ra ~= rb then return ra < rb end
    return a.at < b.at
end
ns.CalendarIcon = eventIcon -- My agenda > MY EVENTS uses the same icons

-- "Weekly · for Raiders" after the kind, when it applies.
local function extras(ev)
    local parts = {}
    if ev.weekly then parts[#parts + 1] = L["weekly"] end
    if ev.team then parts[#parts + 1] = string.format(L["for %s"], ev.team.name)
    elseif ev.audience then parts[#parts + 1] = string.format(L["for %s"], ns.Characters.TagLabel(ev.audience) or ev.audience) end
    if ev.guests then parts[#parts + 1] = L["friends welcome"] end
    if ev.minLevel then parts[#parts + 1] = string.format(L["level %d+"], ev.minLevel) end
    return #parts > 0 and Theme.Hex("muted", "  " .. table.concat(parts, " - ")) or ""
end

-- Which of my characters signs up for this event: the one already signed up,
-- else the one in the event's team, else the one picked last (st.as), else the one I am playing.
local function signupChar(ev)
    local mine = E.MyChars()
    local want = (ev and ev.myChar) or (ev and ev.team and T.MyChar(ev.team)) or st.as
    for _, c in ipairs(mine) do if c.key == want then return c, mine end end
    return mine[1], mine
end

-- My answer while I pick it (Kawa 2026-12-17: "people need a Save button").
-- Yes / Maybe / No, the role, the character and "Every week" are only picked
-- here; one "Save my answer" click sends them together. The draft belongs to
-- one week of one event and survives redraws (data coming in).
local function savedChar(wev)
    local who = signupChar(wev)
    return who and who.key
end
-- The other part of a raid over 2 days, when it can still be answered.
local function otherPart(wev)
    local o = E.OtherPart(wev, wev.at)
    return o and not o.cancelled and o or nil
end
local function draftFor(ev, wev)
    local id = ev.key .. "@" .. tostring(st.detailAt)
    if st.draft and st.draft.id == id then return st.draft end
    st.saveErr = nil
    st.draft = { id = id, s = wev.myAnswer or nil, r = wev.myRole or nil, c = savedChar(wev),
        every = ev.weekly and E.EveryWeek(ev.key) or false }
    -- A raid over 2 days: one answer for both parts, unless I already answered them differently.
    local other = otherPart(wev)
    st.draft.both = other ~= nil and (other.myAnswer or nil) == (wev.myAnswer or nil)
        and (other.myRole or nil) == (wev.myRole or nil) and (other.myChar or nil) == (wev.myChar or nil)
    return st.draft
end
local function draftDirty(ev, wev, dr)
    if dr.s ~= (wev.myAnswer or nil) then return true end
    if dr.s and dr.s ~= "no" and dr.r ~= (wev.myRole or nil) then return true end
    if dr.s and dr.c ~= savedChar(wev) then return true end
    local other = dr.both and dr.s and otherPart(wev)
    if other and (dr.s ~= (other.myAnswer or nil)
        or (dr.s ~= "no" and (dr.r ~= (other.myRole or nil) or dr.c ~= (other.myChar or nil)))) then return true end
    return ev.weekly and dr.every ~= E.EveryWeek(ev.key) or false
end
local function draftChar(dr)
    for _, c in ipairs(E.MyChars()) do if c.key == dr.c then return c end end
    return E.MyChars()[1]
end

-- The start of the week shown on the right: the one picked, else the event's own.
local function shownAt(ev)
    return (ev and st.selAt and ev.weekly and st.selAt > ev.at) and st.selAt or (ev and ev.at)
end

local function dayLabel(at)
    local text = E.When(at)
    return (text:gsub(" %d%d:%d%d$", ""))
end

-- Who may be marked present: those going, and a Maybe the leader picked.
local function comers(ev)
    local out = {}
    for _, x in ipairs(ev.going) do out[#out + 1] = x end
    for _, x in ipairs(ev.maybe) do if x.picked then out[#out + 1] = x end end
    return out
end
-- Players marked absent on this event; those left in reserve are, until clicked.
local function absentOf(ev)
    if not st.absent[ev.key] then
        local t = {}
        for _, x in ipairs(ev.going) do if ev.picks and not x.picked then t[x.key] = true end end
        st.absent[ev.key] = t
    end
    return st.absent[ev.key]
end

----------------------------------------------------------------------
-- Detail
----------------------------------------------------------------------
-- The right card sizes to what it shows (Kawa 2026-12-14: it was stretched to
-- the window bottom, Post and the buttons pinned there). `last` = its lowest
-- shown element. The sign-up card takes the room left under it.
-- The form fits by itself (fitForm): its buttons stay out of the scroll.
local function fitPanel(last, withPeople)
    local panel, people = ui.panel, ui.peopleCard
    panel:ClearAllPoints()
    panel:SetPoint("TOPRIGHT", ui.create, "BOTTOMRIGHT", 0, -6)
    panel:SetPoint("BOTTOMRIGHT", ui.page, "BOTTOMRIGHT", -8, 8)
    panel:SetWidth(DETAIL_W)
    people:SetShown(false)
    ui.fitToken = (ui.fitToken or 0) + 1
    local token = ui.fitToken
    ns.After(0, function()          -- positions are known once the frame is laid out
        if token ~= ui.fitToken then return end
        local top, bottom, floor = panel:GetTop(), last and last:GetBottom(), ui.page:GetBottom()
        if not (top and bottom and floor and top > bottom) then return end
        local room = top - floor - 8
        local h = math.min(room, top - bottom + 14)
        panel:ClearAllPoints()
        panel:SetPoint("TOPRIGHT", ui.create, "BOTTOMRIGHT", 0, -6)
        panel:SetSize(DETAIL_W, h)
        people:SetShown(withPeople and room - h > 90)
    end)
end

-- The form's card: as tall as its fields plus the bar with Cancel and Post, never
-- taller than the room left; then the fields scroll and the bar stays (Kawa
-- 2026-12-23: Post was hidden under the scroll). Run after every change: picking
-- Raid adds lines.
local BAR_H = 30
local function fitForm()
    local f, bar, panel = ui.form, ui.formBar, ui.panel
    ui.fitToken = (ui.fitToken or 0) + 1
    local token = ui.fitToken
    ui.peopleCard:Hide()
    local errH = (f.err.text:GetText() or "") ~= "" and (f.err.text:GetStringHeight() or 0) + 6 or 0
    bar:SetHeight(BAR_H + errH)
    ns.After(0, function()
        if token ~= ui.fitToken or st.mode ~= "add" then return end
        local fTop, fBottom = f:GetTop(), f.note:GetBottom()
        local top, floor = ui.create:GetBottom(), ui.page:GetBottom()
        if not (fTop and fBottom and top and floor and fTop > fBottom) then return end
        local fields = fTop - fBottom + 4
        f:SetHeight(fields)
        local room = top - 6 - floor - 8
        panel:ClearAllPoints()
        panel:SetPoint("TOPRIGHT", ui.create, "BOTTOMRIGHT", 0, -6)
        panel:SetSize(DETAIL_W, math.min(room, 12 + fields + 10 + bar:GetHeight() + 12))
        ui.formRoom()
    end)
end

local function fillDetail()
    local d = ui.detail
    local ev = st.selected and E.Get(st.selected)
    d.empty:SetShown(not ev)
    d.empty:SetText(st.emptyDay and string.format(L["Nothing planned on %s. Click Post an event to plan one."],
        ns.Util.Day(st.emptyDay + 3600, true)) or L["Pick an event to join it, or post one."])
    d.content:SetShown(ev ~= nil)
    if not ev then ui.peopleCard:Hide(); return end
    d.kind:SetText(kindText(ev.kind) .. extras(ev) .. (ev.cancelled and Theme.Hex("danger", "  " .. L["(cancelled)"]) or ""))
    -- Just posted by me: a green tick, so the organiser knows it is live.
    d.title:SetText(ev.title .. ((st.published == ev.key and not ev.cancelled)
        and ("  " .. Theme.Hex("success", "|TInterface\\RaidFrame\\ReadyCheck-Ready:16|t " .. L["Online"])) or ""))
    -- A later week of a weekly event, picked in the list: its own date.
    local at = shownAt(ev)
    st.detailAt = at
    d.when:SetText(E.WhenServer(at) .. (ev.duration and string.format(L[", about %d min"], ev.duration) or "")
        .. (ev.weekly and ("  " .. Theme.Hex("muted", L["(every week)"])) or ""))
    -- That week's own sign-ups (Kawa 2026-12-15: one answer per week).
    local wev = E.Week(ev.key, at) or ev
    d.by:SetText(ev.fromDiscord and L["Posted on Discord"] or string.format(L["Posted by %s"], ev.authorName and (ev.authorName .. " " .. L["(friend of the guild)"])
        or (ns.Players.CharInfo(ev.author) or {}).name or ev.author))
    d.note:SetText(ev.note or "")
    d.count:SetText(eventCount(wev)
        .. "   " .. Theme.Hex("muted", string.format(L["T %d  H %d  D %d"], wev.roles.tank, wev.roles.heal, wev.roles.dps)))
    local dr = draftFor(ev, wev)
    -- A raid over 2 days: both parts with their day, the one shown in gold.
    local other = otherPart(wev)
    for n, b in ipairs(d.parts) do
        b:SetShown(other ~= nil)
        if other then
            local p = ev.part == n and wev or other
            b.part = p
            b.label:SetText(string.format(L["Part %d"], n) .. Theme.Hex("muted", "  " .. ns.Util.Day(p.at, true)))
            b:SetBorderColor(ev.part == n and "gold" or "line")
            b.tooltip = string.format(L["Part %d of this 2-day raid: %s. Click to see who comes."], n, E.WhenServer(p.at))
        end
    end
    d.as:ClearAllPoints()
    d.as:SetPoint("TOPLEFT", other and d.parts[1] or d.note, "BOTTOMLEFT", 0, other and -6 or -8)
    d.as:SetPoint("RIGHT")
    d.both:SetShown(other ~= nil and not ev.cancelled)
    d.both.label:SetText(W.Tick(dr.both, L["I come to both parts: same answer"]))
    local who, mine = draftChar(dr), E.MyChars()
    d.as.label:SetText(who and (L["Sign up as: "] .. Theme.ClassText(who.class, who.name)
        .. Theme.Hex("muted", string.format(L["  (level %d)"], who.level or 0))
        .. (#mine > 1 and Theme.Hex("goldPale", "  " .. L["- change"]) or "")) or "")
    d.as.tooltip = #mine > 1 and L["Click to sign up another of your characters."] or nil
    for k, b in pairs(d.answers) do b:SetBorderColor(dr.s == k and "gold" or "line") end
    -- Level requirement (Kawa 2026-12-16): too low = Yes and Maybe greyed, with the reason.
    local low = who and E.TooLow(ev, E.CharLevel(who.key) or who.level)
    for _, k in ipairs({ "yes", "maybe", "bench" }) do
        if d.answers[k] then
            d.answers[k]:SetDisabled(low and true or false)
            d.answers[k].tooltip = low and string.format(L["Level %d at least for this event."], ev.minLevel)
                or (k == "bench" and L["As a reserve: you can fill in if someone is missing."]) or nil
        end
    end
    for k, b in pairs(d.roles) do
        b:SetBorderColor(dr.r == k and dr.s ~= "no" and "gold" or "line")
        b:SetDisabled(dr.s == "no")
    end
    d.every:SetShown(ev.weekly and not ev.cancelled)
    d.every.label:SetText(W.Tick(dr.every, L["Every week"]))
    -- Save my answer: lit only when something changed; the line under it
    -- says what is saved, or that the picks are not saved yet.
    local dirty = draftDirty(ev, wev, dr)
    d.save:SetShown(not ev.cancelled)
    d.save:SetDisabled(not (dirty and dr.s))
    if st.saveErr then
        d.saved:SetText(Theme.Hex("danger", st.saveErr))
    elseif dirty and dr.s then
        d.saved:SetText(Theme.Hex("goldBright", L["Not saved yet: click Save my answer."]))
    elseif wev.myAnswer then
        local c = draftChar(dr)
        d.saved:SetText(Theme.Hex("success", "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t " .. string.format(L["Saved: %s"],
            L[wev.myAnswer] .. (wev.myAnswer ~= "no" and wev.myRole and (", " .. L[wev.myRole]) or "")
            .. (c and (", " .. c.name) or "")
            .. (other and ("  -  " .. (dr.both and L["both parts"] or string.format(L["Part %d"], ev.part))) or ""))))
    else
        d.saved:SetText(Theme.Hex("muted", L["Pick your answer and your role, then Save."]))
    end
    -- What the raid leader decided for me, or that they will choose (D124).
    if not dirty and not st.saveErr and E.Signed(wev.myAnswer) then
        local line = (wev.myPick == "in" and Theme.Hex("success", L["You are picked for this raid."]))
            or (wev.myPick == "res" and Theme.Hex("goldPale", L["You are in reserve: you come if a seat gets free."]))
            or (wev.mySeat == "in" and Theme.Hex("success", string.format(L["You have a seat with your team, %s."], wev.team.name)))
            or (wev.mySeat and wev.myAnswer == "yes" and Theme.Hex("goldPale",
                string.format(L["You are in reserve: the players of %s come first."], wev.team.name)))
            or (wev.myAnswer == "bench" and Theme.Hex("goldPale", L["You are on the bench: you come if someone is missing."]))
            or (ev.max and #wev.going > ev.max and Theme.Hex("goldPale", L["More players than seats: the raid leader will pick who comes."]))
        if line then d.saved:SetText((d.saved:GetText() or "") .. "\n" .. line) end
    elseif not st.saveErr and wev.team and not wev.picks and T.Standing(wev.team, dr.c) ~= "main" and not E.Signed(wev.myAnswer) then
        d.saved:SetText((d.saved:GetText() or "") .. "\n" .. Theme.Hex("goldPale",
            string.format(L["This event is for %s. You can sign up as a reserve."], wev.team.name)))
    end
    -- The early sign-up bonus (D138): what I have, what I lose, or the day to sign up by. Nothing while it is off.
    if not st.saveErr then
        local EB, from = ns.EarlyBonus, wev.myAnswer == "yes" and wev.myFrom or nil
        local cfg = EB.Get()
        local b = from and EB.Points(cfg.t, from, wev.at) or 0
        local line, color = EB.Line(cfg, ev.kind, wev.at, from)
        if line and b > 0 and dirty and dr.s ~= "yes" then
            line, color = string.format(L["You lose your early sign-up bonus (+%d)."], b), "goldBright"
        end
        if line then d.saved:SetText((d.saved:GetText() or "") .. "\n" .. Theme.Hex(color, line)) end
    end
    d.saved:SetShown(not ev.cancelled)
    local signed = #wev.going + #wev.maybe
    d.pick:SetShown((ev.kind == "raid" or ev.team) and not ev.cancelled and signed > 0 and E.CanEdit(ev))
    d.pick.label:SetText(wev.picks and string.format(L["Change who comes (%d picked)"], wev.picked)
        or string.format(L["Pick who comes (%d signed up)"], signed))
    local people = {}
    for _, x in ipairs(wev.going) do people[#people + 1] = { who = x, status = "yes" } end
    for _, x in ipairs(wev.maybe) do people[#people + 1] = { who = x, status = "maybe" } end
    -- Officers: who signed up and withdrew, at the end of the list (D156).
    local gone = ns.EarlyBonus.Withdrawn(wev)
    if #gone > 0 then people[#people + 1] = { header = string.format(L["WITHDREW (%d)"], #gone) } end
    for _, x in ipairs(gone) do people[#people + 1] = { who = x, status = "out" } end
    d.people:SetItems(people)
    d.announce:SetShown(ev.mine and not ev.cancelled)
    d.cancel:SetShown(E.CanEdit(ev))
    d.edit:SetShown(E.CanEdit(ev) and not ev.cancelled)
    d.cancel.label:SetText(ev.cancelled and L["Restore"] or (ev.part and string.format(L["Cancel Part %d"], ev.part)) or L["Cancel event"])
    d.edit.label:SetText(ev.part and string.format(L["Edit Part %d"], ev.part) or L["Edit event"])
    d.whisper:SetShown(not ev.mine and not ev.fromDiscord)
    local res = ns.Reserves.On(ev)
    d.loot:SetShown(res or (E.CanEdit(ev) and not ev.cancelled and (ev.kind == "raid" or ev.kind == "dungeon" or ev.kind == "farm")))
    if res and (ev.reserves or 0) > 0 then
        d.loot.label:SetText(string.format(L["Loot & reserves (%d / %d)"], #ns.Reserves.Mine(ev.key, st.detailAt), ev.reserves))
    else
        d.loot.label:SetText(res and L["Loot & reserves"] or L["Set up loot reserves"])
    end
    local presence = presenceMode(ev)
    local done = ns.Attendance.Of(ev.key)
    local hint = (presence and L["Officer: click a name to mark them absent."]) or (ev.mine and L["Click a name to invite them."]) or nil
    if #gone > 0 then
        local line = Theme.Hex("goldBright", string.format(L["%d withdrew: see the end of the list."], #gone))
        hint = hint and (line .. "\n" .. hint) or line
    end
    d.hint:SetShown(hint ~= nil)
    d.hint:SetText(hint or " ")
    d.confirm:SetShown(presence)
    if presence then
        local absent, n = absentOf(ev), 0
        for _, x in ipairs(comers(ev)) do if not absent[x.key] then n = n + 1 end end
        d.confirm.label:SetText(string.format(L["Confirm attendance (%d)"], n))
    end
    d.done:SetShown(done ~= nil)
    if done then
        d.done:SetText(Theme.Hex("success", string.format(L["Attendance confirmed: %d players"], #done.present)))
    end
    -- The buttons shown, stacked under the answers; the card ends with them. Who
    -- comes is in its own card below (scrolls, 40 fit). The answer's buttons take the
    -- full width; the others go two by two, lower in a short window, so that all of
    -- them stay on the card at the smallest size (Kawa 2026-12-23).
    local short = (ui.page:GetHeight() or 0) < 640
    local H, GAP = short and 24 or 28, short and 4 or 6
    d.note:SetHeight(ev.note and 28 or 1)
    local firstRole = d.roles[E.ROLES[1]]
    local last = firstRole
    local function under(b, h)
        b:ClearAllPoints()
        if h then b:SetHeight(h) end
        b:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, (last == firstRole or last == d.saved) and -(GAP + 4) or -GAP)
    end
    for _, b in ipairs({ d.both, d.every, d.save, d.saved, d.confirm, d.pick }) do
        if b:IsShown() then
            under(b, b ~= d.saved and H + (b == d.save and 2 or 0) or nil)
            b:SetPoint("RIGHT", d.c, "RIGHT")
            last = b
        end
    end
    local pairs2 = {}
    for _, b in ipairs({ d.loot, d.announce, d.edit, d.cancel, d.whisper }) do
        if b:IsShown() then pairs2[#pairs2 + 1] = b end
    end
    for i = 1, #pairs2, 2 do
        local a, b = pairs2[i], pairs2[i + 1]
        under(a, H)
        if b then
            a:SetWidth((INNER - 6) / 2)
            b:ClearAllPoints()
            b:SetSize((INNER - 6) / 2, H)
            b:SetPoint("LEFT", a, "RIGHT", 6, 0)
        else a:SetPoint("RIGHT", d.c, "RIGHT") end
        last = a
    end
    d.done:ClearAllPoints()
    if done then
        d.done:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -6)
        d.done:SetPoint("RIGHT", d.c, "RIGHT")
        last = d.done
    end
    fitPanel(last, true)
end

----------------------------------------------------------------------
-- Pick who comes (D124): the raid leader ticks players among those who signed
-- up; nothing is sent before Save the picks.
----------------------------------------------------------------------
local ROLE_RANK = { tank = 1, heal = 2, dps = 3 }
local TEAM_RANK = { main = 1, res = 2 }
local function pickEvent()
    local ev = st.pick and E.Get(st.pick.key)
    return ev and (E.Week(ev.key, st.pick.at) or ev)
end
local function fillPick()
    local p, wev = ui.pick, pickEvent()
    if not wev then return end
    local people = {}
    for _, x in ipairs(wev.going) do people[#people + 1] = { who = x } end
    for _, x in ipairs(wev.maybe) do people[#people + 1] = { who = x, maybe = true } end
    table.sort(people, function(a, b)
        local ra, rb = ROLE_RANK[a.who.role] or 4, ROLE_RANK[b.who.role] or 4
        if ra ~= rb then return ra < rb end
        if a.who.team ~= b.who.team then return (TEAM_RANK[a.who.team] or 3) < (TEAM_RANK[b.who.team] or 3) end
        if (a.who.bench or false) ~= (b.who.bench or false) then return b.who.bench == true end    -- bench last
        return a.who.name < b.who.name
    end)
    local n, roles = 0, { tank = 0, heal = 0, dps = 0 }
    for _, x in ipairs(people) do
        if st.pick.on[x.who.player] then
            n = n + 1
            if x.who.role then roles[x.who.role] = roles[x.who.role] + 1 end
        end
    end
    st.pick.n = n
    p.title:SetText(wev.title)
    p.when:SetText(E.WhenServer(wev.at))
    p.count:SetText(ns.SignupCount(#wev.going, wev.max, n) .. "   "
        .. Theme.Hex("muted", string.format(L["T %d  H %d  D %d"], roles.tank, roles.heal, roles.dps)))
    p.hint:SetText(st.pick.err and Theme.Hex("danger", st.pick.err)
        or L["Click the players who come. The others stay in reserve. Then Save the picks."])
    local other = otherPart(wev)
    p.both:SetShown(other ~= nil)
    p.both.label:SetText(W.Tick(st.pick.both, string.format(L["Same players for Part %d"], other and other.part or 2)))
    p.listTop(other ~= nil and p.both or p.cancel)
    p.people:SetItems(people)
end
local function openPick()
    local ev = st.selected and E.Get(st.selected)
    if not ev then return end
    local wev = E.Week(ev.key, st.detailAt) or ev
    local other = otherPart(wev)
    st.pick = { key = ev.key, at = wev.at, on = {}, both = other ~= nil and not other.picks }
    for _, bucket in ipairs({ wev.going, wev.maybe }) do
        for _, x in ipairs(bucket) do -- (an event for a team: its players are ticked, the leader changes what is needed)
            if x.picked or x.seat then st.pick.on[x.player] = true end end
    end
    ui.showMode("pick")
end
-- Save: the picked players of this part (and the same ones, of those who signed up, on the other).
local function savePick()
    local wev = pickEvent()
    if not wev then return end
    local function keysOf(ev)
        local keys = {}
        for _, bucket in ipairs({ ev.going, ev.maybe }) do
            for _, x in ipairs(bucket) do if st.pick.on[x.player] then keys[#keys + 1] = x.key end end
        end
        return keys
    end
    local other = st.pick.both and otherPart(wev)
    local ok, err = ns.Picks.Set(wev.key, wev.at, keysOf(wev))
    if ok and other then ok, err = ns.Picks.Set(other.key, other.at, keysOf(other)) end
    if not ok then st.pick.err = L[err or "Could not save: try again."]; fillPick(); return end
    ui.showMode("view")
    ui.fill()
end

----------------------------------------------------------------------
-- Form
----------------------------------------------------------------------
local function syncForm()
    local f, s = ui.form, st.form
    local me = ns.Transport.MyKey()
    for k, b in pairs(f.kinds) do
        b:SetBorderColor(s.kind == k and "gold" or "line")
        -- A kind the officers closed: greyed with the reason, not refused at Post (review 2026-12-14).
        local may = not me or ns.Rules.MayPost(k, me)
        b:SetDisabled(not may)
        b.tooltip = (not may) and L["Only officers can post this kind of event."] or nil
    end
    for n, b in pairs(f.sizes) do b:SetBorderColor(s.max == n and "gold" or "line") end
    for n, b in pairs(f.levels) do b:SetBorderColor((s.minLevel or 0) == n and "gold" or "line") end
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
    f.weekly.label:SetText(W.Tick(s.weekly, L["Every week"]))
    f.guests:SetBorderColor(s.guests and "gold" or "line")
    f.guests.label:SetText(W.Tick(s.guests, L["Friends"]))
    -- The team it is for (D127): shown once the officers made one. Its players are the ones told.
    local team = T.Get(s.team)
    local teams = #T.All() > 0
    f.team:SetShown(teams)
    if not teams then f.teamPop:Hide() end
    f.team.label:SetText(L["Team: "] .. (team and team.name or L["everyone"]) .. Theme.Hex("muted", "  (" .. L["change"] .. ")"))
    f.team:SetBorderColor(team and "gold" or "line")
    f.whenLabel:ClearAllPoints()
    f.whenLabel:SetPoint("TOPLEFT", teams and f.team or f.title, "BOTTOMLEFT", 0, -10)
    f.audience:SetDisabled(team ~= nil)
    f.audience.label:SetText(L["For: "] .. (team and L["the team"] or s.audience and ns.Characters.TagLabel(s.audience) or L["everyone"]))
    f.day.label:SetText(s.day == 0 and L["Today"] or (s.day == 1 and L["Tomorrow"]
        or (date and ns.Util.Day(ns.Util.Now() + s.day * 86400, true)
        or ("+" .. s.day))))
    f.prev:SetDisabled(s.day <= 0)
    f.next:SetDisabled(s.day >= E.PLAN_DAYS)
    f.clock.label:SetText(s.exact and L["Now"] or ns.Util.HourText(math.floor(s.min / 60), s.min % 60))
    f.now:SetBorderColor(s.exact and "gold" or "line")
    -- Over 2 days (Kawa 2026-12-23): raids only; Part 2's day, 1 to 6 days later, same hour.
    -- An event already in 2 parts is edited part by part; only its organiser can add one.
    local canSplit = s.kind == "raid" and not s.hasPart
    f.two:SetShown(canSplit)
    f.two:SetBorderColor(s.two and "gold" or "line")
    f.two.label:SetText(W.Tick(s.two, L["Over 2 days"]))
    for _, b in ipairs({ f.gapLess, f.day2, f.gapMore }) do b:SetShown(canSplit and s.two == true) end
    f.gapLess:SetDisabled((s.gap or 1) <= 1)
    f.gapMore:SetDisabled((s.gap or 1) >= E.PART_DAYS)
    f.day2.label:SetText(L["Part 2: "] .. ns.Util.Day(ns.Util.Now() + (s.day + (s.gap or 1)) * 86400, true))
    f.weekly:ClearAllPoints()
    f.weekly:SetPoint("TOPLEFT", canSplit and f.two or f.avail, "BOTTOMLEFT", 0, canSplit and -6 or -8)
    if ui.month then ui.month:Fill() end        -- the form's day shows in the month
    ui.fillAvail()
    fitForm()
end

-- The availability strip of the form's day: each server hour, the guild's
-- usual week at that hour (Availability.Heat is in server time too).
function ui.fillAvail()
    local f, s = ui.form, st.form
    if not (f and f.avail) then return end
    local A = ns.Availability
    local heat, players = A.Heat()
    local t = ns.Util.Date(ns.Util.Now() + (s.day or 0) * 86400)
    local best, counts = 0, {}
    for h = 0, 23 do
        local c = t and heat[A.Cell((t.wday + 5) % 7 + 1, h)]
        counts[h + 1] = c or { yes = {}, maybe = {} }
        best = math.max(best, #counts[h + 1].yes + #counts[h + 1].maybe * 0.5)
    end
    local cur = s.exact and -1 or math.floor((s.min or 0) / 60)
    for h = 0, 23 do
        local cell, c = f.avail.cells[h + 1], counts[h + 1]
        local score = best > 0 and (#c.yes + #c.maybe * 0.5) / best or 0
        cell.yes, cell.maybe = c.yes, c.maybe
        cell.fill:SetVertexColor(Theme.Color(h == cur and "goldBright" or (score > 0 and "gold" or "surfaceSunken")))
        cell.fill:SetAlpha(h == cur and 1 or (score > 0 and (0.15 + 0.85 * score) or 1))
    end
    f.avail.label:SetText(players > 0 and string.format(L["Who can play (%d filled in)"], players) or L["Nobody filled in their week yet"])
end

local function setMode(mode)
    st.mode = mode
    if mode ~= "pick" then st.pick = nil end
    ui.pick:SetShown(mode == "pick")
    ui.panel:SetShown(mode ~= "pick")
    if mode == "pick" then
        ui.fitToken = (ui.fitToken or 0) + 1        -- the event card must not come back
        ui.peopleCard:Hide()
        fillPick()
        return
    end
    ui.detail:SetShown(mode == "view")
    ui.form:SetShown(mode == "add")
    ui.formScroll:SetShown(mode == "add")
    ui.formBar:SetShown(mode == "add")
    ui.formScroll:SetVerticalScroll(0)
    if ui.form.instPop then ui.form.instPop:Hide() end
    if ui.form.teamPop then ui.form.teamPop:Hide() end
    if mode == "add" then
        -- The day picked in the month (when it can be planned), 9 PM.
        local day = 0
        if st.day then day = math.floor((st.day - ns.Util.DayStart(ns.Util.Now())) / 86400 + 0.5) end
        if day < 0 or day > E.PLAN_DAYS then day = 0 end
        st.form = { kind = nil, day = day, min = 21 * 60, max = nil, weekly = false, audience = nil, guests = true, reserves = 0,
            dayPicked = st.day ~= nil }
        if ui.form.ok then ui.form.ok.label:SetText(L["Post"]) end
        ui.form.title:SetText("")
        ui.form.note:SetText("")
        ui.form.err:SetText("")
        syncForm()
    else
        fillDetail()
        if not (st.selected and E.Get(st.selected)) then fitPanel(nil, false) end
    end
end

ui.showMode = setMode

-- The form's time: < and > move 15 minutes (it wraps around midnight);
-- Now = right now (a group that starts at once).
local function stepTime(n)
    local s = st.form
    s.exact = nil
    s.min = (s.min + n * 15) % (24 * 60)
    syncForm()
end

-- The form's team (nil = everyone). A new event takes the team's usual hour, and
-- its next usual day unless a day is picked already.
function ui.setTeam(id)
    local s, team = st.form, T.Get(id)
    s.team = team and team.id or nil
    if ui.form.teamPop then ui.form.teamPop:Hide() end
    local at = not s.editing and T.Next(team)
    local t = at and ns.Util.Date(at)
    if t then
        s.exact, s.min = nil, t.hour * 60 + t.min
        if not s.dayPicked then
            s.day = math.max(0, math.floor((ns.Util.DayStart(at) - ns.Util.DayStart(ns.Util.Now())) / 86400 + 0.5))
        end
    end
    syncForm()
end

-- Edit an event (Kawa 2026-12-14): the posting form, filled with the event; Save changes it.
function ui.editEvent(ev)
    setMode("add")
    local s = st.form
    local now = ns.Util.Now()
    local t = ns.Util.Date(ev.at)
    s.kind, s.editing = ev.kind, ev.key
    s.day = math.max(0, math.floor((ns.Util.DayStart(ev.at) - ns.Util.DayStart(now)) / 86400 + 0.5))
    s.min = t and (t.hour * 60 + t.min) or s.min
    s.max, s.weekly, s.audience, s.guests = ev.max, ev.weekly, ev.audience, ev.guests
    s.instance, s.reserves = ev.instance, ev.reserves or 0
    s.minLevel = ev.minLevel
    s.hasPart = ev.part ~= nil or not ev.mine
    s.team = ev.teamId
    ui.form.title:SetText(ev.title)
    ui.form.note:SetText(ev.note or "")
    ui.form.ok.label:SetText(L["Save"])
    syncForm()
end

local function submit()
    local f, s = ui.form, st.form
    local at = s.exact or E.TimeAt(s.day, string.format("%d:%02d", math.floor(s.min / 60), s.min % 60))
    -- Over 2 days: Part 2 at the same hour, some days later.
    local at2
    if s.two and s.kind == "raid" then
        local t = ns.Util.Date(at)
        at2 = t and E.TimeAt(s.day + (s.gap or 1), string.format("%d:%02d", t.hour, t.min)) or at + (s.gap or 1) * 86400
    end
    if s.editing then
        local ev = E.Get(s.editing)
        if not ev then setMode("view"); return end
        local inst = s.instance or ns.Loot.Guess(f.title:GetText())
        local hr = ev.hr
        if inst ~= ev.instance then hr = inst and ns.Reserves.DefaultHr(inst) or {} end
        local ok, err = E.Edit(ev.key, { title = f.title:GetText(), at = at, max = s.max or false, note = f.note:GetText(),
            weekly = s.weekly, audience = not s.team and s.audience or false, guests = s.guests, minLevel = s.minLevel or 0,
            team = s.team or false,
            instance = inst or false, reserves = s.reserves or 0, hr = hr })
        if not ok then f.err:SetText(L[err or "Pick a time."]); return end
        if at2 and not s.hasPart then
            local key2, err2 = E.AddPart(ev.key, at2)
            if not key2 then f.err:SetText(L[err2 or "Pick a time."]); return end
            ns.DiscordLink.TellEvent(key2)
        end
        ns.DiscordLink.TellEvent(ev.key)
        st.selected, st.day, st.published, st.selAt = ev.key, ns.Util.DayStart(at), ev.key, nil
        setMode("view")
        ui.fill()
        return
    end
    -- Loot reserves (D78): the instance the title names, with the officers' default hard reserves.
    -- The instance picked in the form, else the one the title names.
    local inst = s.instance or ns.Loot.Guess(f.title:GetText())
    local key, err = E.Post({ kind = s.kind, title = f.title:GetText(), at = at, at2 = at2, max = s.max,
        note = f.note:GetText(), weekly = s.weekly, audience = s.audience, guests = s.guests, minLevel = s.minLevel, team = s.team,
        instance = inst, reserves = s.reserves, hr = inst and ns.Reserves.DefaultHr(inst) or nil })
    if not key then f.err:SetText(L[err or "Pick a time."]); return end
    ns.DiscordLink.TellEvent(key)
    local second = E.OtherPart(E.Get(key))
    if second then ns.DiscordLink.TellEvent(second.key) end
    st.selected, st.selAt = key, nil
    st.published = key           -- the detail shows "Online" in green (Kawa: was it posted?)
    setMode("view")
    ui.fill()
    if ns.Toast and ns.Toast.Show then
        ns.Toast.Show(L["Event online"], string.format(L["%s is posted: the guild sees it now."], f.title:GetText()),
            function() ns.Window.Show("guild", "calendar", { event = key }) end)
    end
    -- Reserves on: straight to the loot list to check the instance and hard reserves.
    if (s.reserves or 0) > 0 then ns.Window.Show("character", "loot", { event = key, side = "rules" }) end
end

----------------------------------------------------------------------
-- List: the events of the picked day, then the next ones.
----------------------------------------------------------------------
local function passes(ev)
    if st.filter == "mine" then
        return E.Signed(ev.myAnswer) or (ev.team and ev.myAnswer ~= "no" and T.MyChar(ev.team) ~= nil) or false
    end
    return not st.filter or ev.kind == st.filter
end

local function fillList()
    local items, lastDay = {}, nil
    local from = st.day or ns.Util.DayStart(ns.Util.Now())
    -- A weekly event shows at its next week from that day (a copy with that date:
    -- sign-ups open for one week at a time, the current one).
    local shown = {}
    for _, ev in ipairs(E.Shown()) do
        local t = passes(ev) and E.OccursIn(ev, from, math.huge)
        -- A later week: its own sign-ups and my own answer for that week (bug
        -- Kawa 2026-12-17: every week showed this week's "You go").
        if t then shown[#shown + 1] = E.Week(ev.key, t) or ev end
    end
    table.sort(shown, function(x, y)
        local dx, dy = ns.Util.DayStart(x.at), ns.Util.DayStart(y.at)
        if dx ~= dy then return dx < dy end
        return teamFirst(x, y)
    end)
    for _, ev in ipairs(shown) do
        local day = dayLabel(ev.at)
        if day ~= lastDay then
            items[#items + 1] = { header = true, text = day }
            lastDay = day
        end
        items[#items + 1] = ev
    end
    ui.list:SetItems(items)
    ui.none:SetShown(#items == 0)
    ui.listHead:SetText(string.format(L["EVENTS FROM %s (SERVER TIME)"], ns.Util.Day(from + 3600, true):upper()))
    ui.month:Fill()
    for k, b in pairs(ui.filters) do b:SetBorderColor((st.filter or "all") == k and "gold" or "line") end
    if st.mode == "view" then fillDetail() elseif st.mode == "pick" then
        if pickEvent() then fillPick() else setMode("view") end      -- the raid was removed meanwhile
    end
end
ui.fill = fillList

-- A click on a day of the month: the list starts there; with the form open,
-- that day becomes the event's day.
-- In view mode the day's first event opens on the right at once (bug Kawa
-- 2026-12-17: the card kept the event picked before); a day with nothing
-- clears it ("Nothing planned on ...").
local function firstOn(dayStart)
    local best
    for _, ev in ipairs(E.Shown()) do
        local at = passes(ev) and E.OccursIn(ev, dayStart, dayStart + 86400)
        if at then
            local x = { ev = ev, at = at }
            local rank = T.Rank(ev)
            x.rank = rank
            -- Not cancelled first, then my team's, then the earliest.
            if not best or (best.ev.cancelled and not ev.cancelled)
                or ((best.ev.cancelled or false) == (ev.cancelled or false)
                    and (rank < best.rank or (rank == best.rank and at < best.at))) then best = x end
        end
    end
    return best
end
ui.firstOn = firstOn
ns._CalendarPicked = function() return st.selected, st.selAt end     -- tests
ns._CalendarSelect = function(k) st.selected, st.selAt = k, nil end    -- tests

-- `ev`: an icon of that day was clicked: that event opens (Kawa 2026-12-18).
function ui.pickDay(dayStart, ev)
    st.day = dayStart
    if st.mode == "pick" then setMode("view") end
    if ev and ev.key and st.mode ~= "add" then
        st.selected, st.selAt, st.emptyDay = ev.key, ev.at, nil
        setMode("view")
    elseif st.mode == "view" then
        local first = firstOn(dayStart)
        st.selected, st.selAt = first and first.ev.key or nil, first and first.at or nil
        st.emptyDay = not first and dayStart or nil
    end
    if st.mode == "add" then
        local n = math.floor((dayStart - ns.Util.DayStart(ns.Util.Now())) / 86400 + 0.5)
        if n < 0 or n > E.PLAN_DAYS then
            ui.form.err:SetText(L["Pick a day from today to 8 weeks ahead."])
        else
            st.form.day, st.form.exact, st.form.dayPicked = n, nil, true
            ui.form.err:SetText("")
            syncForm()
        end
    end
    ui.list.offset = 0
    fillList()
end

----------------------------------------------------------------------
-- The month: 7 columns (Monday first), 6 weeks; each day a black glass
-- cell with its number and the icons of its events (the raid's own icon).
--   m = ns.CalendarMonth(parent, onDay, src); m:Fill()
-- src (optional, friends of the guild use it): { month = { y, m },
-- on = function(d0, d1, now) -> event-like list (kind, title, instance, at),
-- tip = function(ev) -> one tooltip line, picked = function(d0) -> bool }.
-- Without src: the guild's calendar (reads st.month, st.day).
----------------------------------------------------------------------
local MONTH_NAMES = { "January", "February", "March", "April", "May", "June", "July", "August",
    "September", "October", "November", "December" }
local WEEK = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" }
local ICONS, HEAD_H = 3, 16

-- Midnight of the 1st of a month (y, m), and the Monday on or before it.
local function monthStart(y, m)
    if not date then
        local d = ns.Util.DayStart(ns.Util.Now())
        return d, d
    end
    local first = ns.Util.TimeOf({ year = y, month = m, day = 1 })
    local wday = ns.Util.Date(first).wday            -- 1 = Sunday
    local back = (wday + 5) % 7                     -- days since Monday
    return first, ns.Util.TimeOf({ year = y, month = m, day = 1 - back })
end
ui.monthStart = monthStart

-- "Raid : Onyxia's Lair" -> "Onyxia's Lair": the instance's name, else the title without its kind.
local function shortName(ev)
    local inst = ev.instance and ns.Loot.Get(ev.instance)
    if inst and inst.n then return inst.n .. (ev.part and (" - " .. string.format(L["Part %d"], ev.part)) or "") end
    return ((ev.title or ""):gsub("^[^:]-%s*:%s*", ""))
end

-- Lay a day's events out in its cell (Kawa 2026-12-18/19): icons only, at most 3,
-- side by side on ONE line, centred, never on top of each other; more than 3: "+N".
-- Up to 34 px; smaller only when 3 do not fit the day. Placed from the cell's real
-- size, anchored to its centre, again each time the cell changes size.
-- A name would hide the next icon; hover an icon for its name.
local NUM_H = 18                     -- the day number's line
local MAX_SHOWN, GAP, MORE_W = 3, 3, 16
local function placeEvents(c, list)
    c.list = list
    local cw = (c.GetWidth and c:GetWidth() or 0)
    local ch = (c.GetHeight and c:GetHeight() or 0)
    if cw < 20 then cw = c.cw or 60 end
    if ch < 20 then ch = c.ch or 60 end
    for k = 1, ICONS do c.icons[k]:Hide(); c.icons[k].ev = nil end
    c.more:SetText("")
    local n = math.min(#list, MAX_SHOWN)
    if n == 0 then return end
    local extra = #list > n
    local w = cw - 8 - (extra and MORE_W or 0)
    local h = ch - NUM_H - 4
    local size = math.floor(math.min(34, h, (w - (n - 1) * GAP) / n))
    size = math.max(8, size)
    local rowW = n * size + (n - 1) * GAP
    -- Centred in the whole day; pushed down only as far as needed to clear the number.
    local top = math.max(NUM_H, math.floor((ch - size) / 2))
    if top + size > ch - 2 then top = math.max(NUM_H - 2, ch - 2 - size) end
    local shift = extra and -MORE_W / 2 or 0
    for k = 1, n do
        local ic = c.icons[k]
        local x = shift - rowW / 2 + (k - 1) * (size + GAP) + size / 2
        ic.tex:SetTexture((eventIcon(list[k])))
        local grey = T.Other(list[k])          -- another team's event
        ic.tex:SetDesaturated(grey)
        ic.tex:SetAlpha(grey and 0.45 or 1)
        ic:SetSize(size, size)
        ic:ClearAllPoints()
        ic:SetPoint("CENTER", c, "TOP", math.floor(x + 0.5), -math.floor(top + size / 2 + 0.5))
        ic.ev = list[k]
        ic:Show()
    end
    if extra then c.more:SetText("+" .. (#list - n)) end
end

-- The guild's own source: members' events, filters, my answers.
local guildSource = {
    on = function(d0, d1, now)
        local list = {}
        for _, ev in ipairs(E.Shown()) do
            local at = not ev.cancelled and passes(ev) and E.OccursIn(ev, d0, d1, now)
            if at then list[#list + 1] = E.Week(ev.key, at) or ev end
        end
        table.sort(list, teamFirst)
        return list
    end,
    tip = function(ev)
        local _, raid = eventIcon(ev)
        -- One line per event, the same on every day (Kawa 2026-12-15): time, name
        -- once, sign-ups. A later week of a weekly event has its own sign-ups.
        local named = raid and ns.Util.Lower(ev.title):find(ns.Util.Lower(raid), 1, true)
        local going = #ev.going
        local mine = E.Signed(ev.myAnswer)
        return ns.Util.Clock(ev.at) .. "  " .. ev.title .. ((raid and not named) and (" - " .. raid) or "")
            .. Theme.Hex("muted", "  " .. (ev.max and string.format("%d/%d", going, ev.max) or tostring(going)))
            .. (mine and ("  " .. Theme.Hex("success", L["(you go)"])) or "")
    end,
    picked = function(d0)
        local today = ns.Util.DayStart(ns.Util.Now())
        local formDay = st.mode == "add" and st.form.day and not st.form.exact and (today + st.form.day * 86400) or nil
        local sel = st.mode == "view" and st.selected and E.Get(st.selected)
        local shownDay = sel and ns.Util.DayStart(shownAt(sel))
        local day2 = formDay and st.form.two and st.form.kind == "raid"
            and ns.Util.DayStart(formDay + (st.form.gap or 1) * 86400 + 43200)
        return (formDay and d0 == formDay) or (day2 and d0 == day2) or (not formDay and (st.day == d0 or shownDay == d0))
    end,
}

function ns.CalendarMonth(parent, onDay, src)
    local m = CreateFrame("Frame", nil, parent)
    m.src = src or guildSource
    m.cells, m.heads = {}, {}
    for i = 1, 7 do
        local h = W.Text(m, "label", "goldPale", "CENTER")
        h:SetText(L[WEEK[i]]:upper())
        m.heads[i] = h
    end
    for i = 1, 42 do
        local c = CreateFrame("Button", nil, m)
        c.bg = W.Box(c, "glass", "lineGold", "md")
        c.num = W.Text(c, "label", "ink")
        c.num:SetPoint("TOPLEFT", 5, -4)
        -- Each event: its icon only (placeEvents). Hover: its name in a small
        -- tooltip; click: that event opens (Kawa 2026-12-18).
        c.icons = {}
        for k = 1, ICONS do
            local b = CreateFrame("Button", nil, c)
            b.tex = b:CreateTexture(nil, "ARTWORK")
            b.tex:SetAllPoints()
            b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            b:SetScript("OnEnter", function(self)
                c:SetBorderColor("goldBright")
                if not (self.ev and GameTooltip) then return end
                GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
                GameTooltip:SetText(shortName(self.ev), 1, 0.82, 0.3)
                if self.ev.team then GameTooltip:AddLine(string.format(L["for %s"], self.ev.team.name), 1, 1, 1) end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function(self)
                c:SetBorderColor(c.rest or "lineGold")
                if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
            end)
            b:SetScript("OnClick", function(self) if c.dayStart then onDay(c.dayStart, self.ev) end end)
            b:Hide()
            c.icons[k] = b
        end
        c.more = W.Text(c, "label", "goldPale")
        c.more:SetPoint("BOTTOMRIGHT", -4, 4)
        c:SetScript("OnClick", function(self) if self.dayStart then onDay(self.dayStart) end end)
        c:SetScript("OnSizeChanged", function(self) if self.list then placeEvents(self, self.list) end end)
        -- No day tooltip (Kawa 2026-12-19: it repeated the list); only the icons have one.
        c:SetScript("OnEnter", function(self) self:SetBorderColor("goldBright") end)
        c:SetScript("OnLeave", function(self) self:SetBorderColor(self.rest or "lineGold") end)
        m.cells[i] = c
    end
    local function layout()
        local w, h = m:GetWidth(), m:GetHeight()
        if not w or w < 140 then w = 420 end
        if not h or h < 120 then h = 300 end
        local cw = (w - 6 * 4) / 7
        local ch = math.max(30, (h - HEAD_H - 4 - 5 * 4) / 6)
        for i, hd in ipairs(m.heads) do
            hd:ClearAllPoints()
            hd:SetPoint("TOPLEFT", (i - 1) * (cw + 4), 0)
            hd:SetWidth(cw)
        end
        for i, c in ipairs(m.cells) do
            local col, row = (i - 1) % 7, math.floor((i - 1) / 7)
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", col * (cw + 4), -(HEAD_H + 4) - row * (ch + 4))
            c:SetSize(cw, ch)
            c.cw, c.ch = cw, ch
        end
    end
    m:SetScript("OnSizeChanged", function() layout(); m:Fill() end)
    layout()

    function m:Fill()
        local now = ns.Util.Now()
        local today = ns.Util.DayStart(now)
        local month = self.src.month or st.month
        -- The game fires OnSizeChanged while build() runs, before show() picks the month (v0.38.0 crash).
        if not month then return end
        local y, mo = month[1], month[2]
        local _, start = monthStart(y, mo)
        local s0 = ns.Util.Date(start)
        for i, c in ipairs(self.cells) do
            -- Midnight of each day (server time; TimeOf also handles the hour change).
            local d0 = s0 and ns.Util.TimeOf({ year = s0.year, month = s0.month, day = s0.day + i - 1 }) or (start + (i - 1) * 86400)
            local t = ns.Util.Date(d0 + 3600)
            local inMonth = t and t.month == mo
            c.dayStart = d0
            c.num:SetText(t and tostring(t.day) or "")
            c.num:SetTextColor(Theme.Color((d0 == today and "gold") or (inMonth and "ink") or "inkMuted"))
            local list, tips = self.src.on(d0, d0 + 86400, now), {}
            placeEvents(c, list)
            for _, ev in ipairs(list) do tips[#tips + 1] = self.src.tip(ev) end
            c.tip = (t and ns.Util.Day(d0 + 3600, true) or "") .. (#tips > 0 and ("\n" .. table.concat(tips, "\n")) or "")
            local picked = self.src.picked(d0)
            c.rest = picked and "goldBright" or (d0 == today and "gold") or "lineGold"
            c:SetBorderColor(c.rest)
            c:SetAlpha((inMonth and 1 or 0.45) * ((d0 < today) and 0.6 or 1))
        end
        if self.title then self.title:SetText((L[MONTH_NAMES[mo]] .. " " .. y):upper()) end
    end
    return m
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
    -- Month line: < DECEMBER 2026 >  Today.
    local function shiftMonth(n)
        local y, m = st.month[1], st.month[2] + n
        if m < 1 then y, m = y - 1, 12 elseif m > 12 then y, m = y + 1, 1 end
        st.month = { y, m }
        ui.month:Fill()
    end
    local prevM = W.Button(left, "<", "ghost", function() shiftMonth(-1) end)
    prevM:SetSize(28, 26)
    prevM:SetPoint("TOPLEFT", 0, -2)
    prevM.tooltip = L["Previous month"]
    local mTitle = W.Text(left, "title", "gold", "CENTER")
    mTitle:SetPoint("LEFT", prevM, "RIGHT", 4, 0)
    mTitle:SetWidth(170)
    local nextM = W.Button(left, ">", "ghost", function() shiftMonth(1) end)
    nextM:SetSize(28, 26)
    nextM:SetPoint("LEFT", mTitle, "RIGHT", 4, 0)
    nextM.tooltip = L["Next month"]
    local todayB = W.Button(left, L["Today"], "ghost", function()
        local t = ns.Util.Date(ns.Util.Now())
        if t then st.month = { t.year, t.month } end
        ui.pickDay(ns.Util.DayStart(ns.Util.Now()))
    end)
    todayB:SetSize(70, 26)
    todayB:SetPoint("LEFT", nextM, "RIGHT", 8, 0)

    -- Filters: game icon + word. Mine = the events I go to (or maybe).
    local bar = CreateFrame("Frame", nil, left)
    bar:SetPoint("TOPLEFT", prevM, "BOTTOMLEFT", 0, -8)
    bar:SetPoint("RIGHT")
    bar:SetHeight(26)
    ui.filters = {}
    local order = {}
    local FILTER_ICON = { all = KIND_ICON.all, mine = "INV_Misc_Head_Human_01", raid = KIND_ICON.raid,
        dungeon = KIND_ICON.dungeon, farm = KIND_ICON.farm, pvp = KIND_ICON.pvp }
    for _, k in ipairs({ "all", "mine", "raid", "dungeon", "farm", "pvp" }) do
        local b = W.Button(bar, "", "ghost", function()
            st.filter = (k ~= "all") and k or nil
            ui.list.offset = 0
            fillList()
        end)
        b.label:SetText(GR.Inline(I .. FILTER_ICON[k], 14) .. " " .. (k == "all" and L["All"] or (k == "mine" and L["Mine"] or L[k])))
        b.tooltip = (k == "all" and L["Show every kind of event."]) or (k == "mine" and L["Only the events you go to (or maybe), and those of your team."])
            or string.format(L["Show only %s events."], L[k])
        ui.filters[k] = b
        order[#order + 1] = b
    end
    local function layout()
        local w = bar:GetWidth()
        if not w or w < 50 then w = 300 end
        W.Row(order, math.floor(math.min(w, 560)), 26, 4, function(b) b:SetPoint("TOPLEFT", bar, "TOPLEFT") end)
    end
    bar:SetScript("OnSizeChanged", layout)
    layout()

    -- The month (about 68 % of the height: taller days, Kawa 2026-12-19), then the list card.
    ui.month = ns.CalendarMonth(left, function(dayStart, ev) ui.pickDay(dayStart, ev) end)
    ui.month.title = mTitle
    ui.month:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -10)
    ui.month:SetPoint("RIGHT")
    ui.month:SetHeight(300)
    left:SetScript("OnSizeChanged", function(_, _, h)
        ui.month:SetHeight(math.max(220, math.floor(((h or 500) - 70) * 0.68)))
    end)
    local listCard = CreateFrame("Frame", nil, left)
    listCard:SetPoint("TOPLEFT", ui.month, "BOTTOMLEFT", 0, -10)
    listCard:SetPoint("BOTTOMRIGHT")
    W.Box(listCard, "glass", "lineGold", "md")
    ui.listHead = W.Text(listCard, "heading", "gold")
    ui.listHead:SetPoint("TOPLEFT", 12, -8)
    ui.listHint = W.Text(listCard, "small", "inkMuted")
    ui.listHint:SetPoint("TOPLEFT", ui.listHead, "BOTTOMLEFT", 0, -3)
    ui.listHint:SetText(L["Click an event: it opens on the right, where you answer and Save."])

    -- The events from the picked day (Kawa 2026-12-17: the old rows were
    -- hard to read). Each event is a small card: its icon, title, time and
    -- organiser; on the right how many come and MY answer in words. The one
    -- shown on the right has a gold border. Cancelled ones (officers and the
    -- organiser only) say "Cancelled" in red instead of being greyed.
    local function picked(ev)
        return ev.key == st.selected and (not ev.weekly or ev.at == shownAt(E.Get(st.selected)))
    end
    ui.list = W.List(listCard, 46, function(row)
        -- The gold aura (Kawa 2026-12-18): the event open on the right, picked in the
        -- month or here, glows so the match is plain.
        row.glow = CreateFrame("Frame", nil, row)
        row.glow:SetPoint("TOPLEFT", -2, 0)
        row.glow:SetPoint("BOTTOMRIGHT", -4, 0)
        W.Box(row.glow, "bronze", "goldBright", "md")
        row.glow:Hide()
        row.box = CreateFrame("Frame", nil, row)
        row.box:SetPoint("TOPLEFT", 0, -2)
        row.box:SetPoint("BOTTOMRIGHT", -6, 2)
        row.bg = W.Box(row.box, "glass", "line", "md")
        row.head = W.Text(row, "heading", "gold")
        row.head:SetPoint("BOTTOMLEFT", 4, 6)
        row.icon = row.box:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(30, 30)
        row.icon:SetPoint("LEFT", 8, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.title = W.Text(row.box, "heading")
        row.title:SetPoint("TOPLEFT", 46, -6)
        row.title:SetPoint("RIGHT", -130, 0)
        row.title:SetWordWrap(false)
        row.sub = W.Text(row.box, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", 46, 7)
        row.sub:SetPoint("RIGHT", -130, 0)
        row.sub:SetWordWrap(false)
        row.n = W.Text(row.box, "body", "gold", "RIGHT")
        row.n:SetPoint("TOPRIGHT", -10, -6)
        row.mine = W.Text(row.box, "small", "inkMuted", "RIGHT")
        row.mine:SetPoint("BOTTOMRIGHT", -10, 7)
        row:SetScript("OnEnter", function(self)
            if self.item and not self.item.header and not picked(self.item) then self.box:SetBorderColor("goldDeep") end
        end)
        row:SetScript("OnLeave", function(self)
            if self.item and not self.item.header and not picked(self.item) then self.box:SetBorderColor("line") end
        end)
        row:SetScript("OnClick", function(self)
            if not self.item or self.item.header then return end
            st.selected = self.item.key
            st.selAt = self.item.at
            st.emptyDay = nil
            setMode("view")
            ui.list:Refresh()
            ui.month:Fill()
        end)
    end, function(row, ev)
        local h = ev.header == true
        row.head:SetShown(h)
        row.box:SetShown(not h)
        row.glow:SetShown(not h and picked(ev))
        if h then
            row.head:SetText((ev.text or ""):upper())
            return
        end
        row.icon:SetTexture((eventIcon(ev)))
        local other = T.Other(ev)              -- another team's event: greyed, still open to reserves
        row.icon:SetDesaturated((ev.cancelled or other) and true or false)
        row.box:SetAlpha((other and not picked(ev)) and 0.55 or 1)
        row.title:SetText((ev.cancelled or other) and Theme.Hex("muted", ev.title) or ev.title)
        local by = ev.authorName or (ns.Players.CharInfo(ev.author) or {}).name or ev.author
        row.sub:SetText(ns.Util.Clock(ev.at) .. "  -  " .. L[ev.kind]
            .. (ev.team and Theme.Hex("goldPale", "  -  " .. string.format(L["for %s"], ev.team.name)) or "")
            .. (ev.weekly and ("  -  " .. L["every week"]) or "") .. "  -  " .. string.format(L["by %s"], by or "?"))
        row.n:SetText(eventCount(ev, true))
        local a = ev.myAnswer
        row.mine:SetText(ev.cancelled and Theme.Hex("danger", L["Cancelled"])
            or (ev.myPick == "in" and Theme.Hex("success", L["You are picked"]))
            or (ev.myPick == "res" and Theme.Hex("goldPale", L["In reserve"]))
            or (ev.mySeat == "res" and a == "yes" and Theme.Hex("goldPale", L["In reserve"]))
            or (a == "yes" and Theme.Hex("success", L["You go"]))
            or (a == "maybe" and Theme.Hex("goldPale", L["You: maybe"]))
            or (a == "bench" and Theme.Hex("goldPale", L["You: bench"]))
            or (a == "no" and Theme.Hex("muted", L["You: no"]))
            or Theme.Hex("goldBright", L["Not answered"]))
        row.box:SetBorderColor(picked(ev) and "goldBright" or "line")
        row.bg:SetAlpha(picked(ev) and 1 or 0.8)
    end)
    ui.list:SetPoint("TOPLEFT", 6, -46)
    ui.list:SetPoint("BOTTOMRIGHT", -6, 6)
    ui.none = W.Text(listCard, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("CENTER", ui.list, "CENTER")
    W.FitWidth(ui.none, 380)
    ui.none:SetWordWrap(true)
    ui.none:SetText(L["Nothing planned from this day. Post an event: everyone online with the add-on is told."])

    local panel = W.Panel(page, "surfaceRaised")
    panel:SetPoint("TOPRIGHT", create, "BOTTOMRIGHT", 0, -6)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    panel:SetWidth(DETAIL_W)
    ui.panel, ui.create, ui.page = panel, create, page
    -- Who comes: a small card under the event card, its list scrolls (40 fit).
    local pc = W.Panel(page, "surfaceRaised")
    pc:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 0, -8)
    pc:SetPoint("BOTTOMRIGHT", -8, 8)
    pc:Hide()
    ui.peopleCard = pc

    -- Detail
    local d = CreateFrame("Frame", nil, panel)
    d:SetAllPoints()
    ui.detail = d
    d.empty = W.Text(d, "body", "inkMuted", "CENTER")
    d.empty:SetPoint("CENTER")
    W.FitWidth(d.empty, DETAIL_W - 40)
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
    -- A raid over 2 days: one button per part (shown by fillDetail).
    d.parts = {}
    for n = 1, 2 do
        d.parts[n] = W.Button(c, "", "ghost", function(self)
            local p = self.part
            if not p then return end
            st.selected, st.selAt, st.emptyDay = p.key, p.at, nil
            st.day = ns.Util.DayStart(p.at)
            fillList()
        end)
    end
    W.Row(d.parts, INNER, 26, 6, function(b) b:SetPoint("TOPLEFT", d.note, "BOTTOMLEFT", 0, -8) end)
    -- Which of my characters comes: one click goes to the next one (saved
    -- with Save my answer, like the rest).
    local function draft()
        local ev = E.Get(st.selected)
        if not ev then return end
        local wev = E.Week(ev.key, st.detailAt) or ev
        st.saveErr = nil
        return draftFor(ev, wev), ev, wev
    end
    d.as = W.Button(c, "", "ghost", function()
        local dr = draft()
        if not dr then return end
        local mine = E.MyChars()
        if #mine < 2 then return end
        local who, nxt = draftChar(dr), mine[1]
        for i, x in ipairs(mine) do if who and x.key == who.key then nxt = mine[i % #mine + 1] end end
        dr.c = nxt.key
        fillDetail()
    end)
    d.as:SetHeight(24)
    d.as:SetPoint("TOPLEFT", d.note, "BOTTOMLEFT", 0, -8)
    d.as:SetPoint("RIGHT")
    d.as.label:SetJustifyH("LEFT")
    d.answers, d.roles = {}, {}
    local btns = {}
    for _, k in ipairs(E.CHOICES) do
        local b = W.Button(c, L[k], "ghost", function()
            local dr = draft()
            if not dr then return end
            dr.s = k
            fillDetail()            -- the gold mark right away; saved with Save my answer
        end)
        d.answers[k] = b
        btns[#btns + 1] = b
    end
    W.Row(btns, INNER, 28, 6, function(b) b:SetPoint("TOPLEFT", d.as, "BOTTOMLEFT", 0, -6) end)
    btns = {}
    for _, k in ipairs(E.ROLES) do
        local b = W.Button(c, L[k], "ghost", function()
            local dr = draft()
            if not dr then return end
            dr.r = k
            if not dr.s or dr.s == "no" then dr.s = "yes" end      -- a role = I come
            fillDetail()
        end)
        d.roles[k] = b
        btns[#btns + 1] = b
    end
    W.Row(btns, INNER, 24, 6, function(b) b:SetPoint("TOPLEFT", d.answers[E.CHOICES[1]], "BOTTOMLEFT", 0, -6) end)
    d.both = W.Button(c, "", "ghost", function()
        local dr = draft()
        if not dr then return end
        dr.both = not dr.both
        fillDetail()
    end)
    d.both.label:SetJustifyH("LEFT")
    d.both.tooltip = L["Ticked: one answer for both days. Untick to answer only for the part shown here, then pick the other part above."]
    -- Weekly events: the same answer every week, until untick (each week can still differ).
    d.every = W.Button(c, "", "ghost", function()
        local dr, ev = draft()
        if not (dr and ev.weekly) then return end
        dr.every = not dr.every
        fillDetail()
    end)
    d.every.label:SetJustifyH("LEFT")
    d.every.tooltip = L["Ticked: you answer the same for every week of this event. You can still change one week: pick it in the calendar and answer."]
    -- The one button that sends my answer (Kawa 2026-12-17).
    d.save = W.Button(c, L["Save my answer"], "primary", function(self)
        local dr, ev = draft()
        if not dr or not dr.s then return end
        if dr.s ~= "no" and not dr.r then
            st.saveErr = L["Pick your role: Tank, Healer or DPS."]
            fillDetail()
            return
        end
        local every
        if ev.weekly and dr.every ~= E.EveryWeek(ev.key) then every = dr.every end
        local wev = E.Week(ev.key, st.detailAt) or ev
        local other = dr.both and otherPart(wev)
        local ok, err = (other and E.AnswerBoth or E.Answer)(ev.key, dr.s, dr.s ~= "no" and dr.r or nil, dr.c, st.detailAt, every)
        if not ok then
            st.saveErr = L[err or "Could not save: try again."]
        else
            st.as, st.draft, st.saveErr = dr.c, nil, nil
            ns.DiscordLink.TellAnswer(ev.key, st.detailAt, every)
            if other then ns.DiscordLink.TellAnswer(other.key, other.at, every) end
            self:Confirm()
        end
        fillDetail()
    end)
    d.save.tooltip = L["Sends your answer, role and character to the guild."]
    d.saved = W.Text(c, "small", "inkMuted")
    d.saved:SetWordWrap(true)
    d.saved:SetJustifyH("LEFT")
    d.count = W.Text(pc, "heading", "gold")
    d.count:SetPoint("TOPLEFT", 12, -10)
    d.hint = W.Text(pc, "small", "inkMuted")
    d.hint:SetPoint("TOPLEFT", d.count, "BOTTOMLEFT", 0, -2)
    d.hint:SetText(L["Click a name to invite them."])
    d.announce = W.Button(c, L["Announce in guild chat"], "primary", function()
        local ev = E.Get(st.selected)
        if not ev then return end
        local text = string.format(L["[Angry Owl] %s: %s, %s. Join with /nest (Calendar)."], L[ev.kind], ev.title, E.WhenServer(ev.at))
        local ok, why = ns.Chat(text, "GUILD")
        if not ok then ns.Print(L[why]) end
    end)
    d.confirm = W.Button(c, "", "primary", function()
        local ev = E.Get(st.selected)
        if not ev then return end
        local absent, present = absentOf(ev), {}
        for _, x in ipairs(comers(ev)) do if not absent[x.key] then present[#present + 1] = x.key end end
        local n, err = ns.Attendance.Confirm(ev.key, present)
        if not n then ns.Print(L[err]) end
    end)
    d.done = W.Text(c, "small", "success", "CENTER")
    d.cancel = W.Button(c, L["Cancel event"], "ghost", function()
        local ev = E.Get(st.selected)
        if ev and E.Cancel(ev.key, not ev.cancelled) then ns.DiscordLink.TellEvent(ev.key) end
    end)
    d.edit = W.Button(c, L["Edit event"], "ghost", function()
        local ev = E.Get(st.selected)
        if ev then ui.editEvent(ev) end
    end)
    d.edit.tooltip = L["Change the day, time, size, instance or text. The organiser and the officers can."]
    d.pick = W.Button(c, "", "primary", openPick)
    d.pick.tooltip = L["More players can sign up than there are seats (a team's players are ticked first). Choose who comes: everyone sees if they are picked or in reserve."]
    d.loot = W.Button(c, L["Loot & reserves"], "primary", function()
        local ev = E.Get(st.selected)
        if ev then ns.Window.Show("character", "loot", { event = ev.key, at = st.detailAt }) end
    end)
    d.loot.tooltip = L["The instance's loot list: reserve your items (MS or OS), see who reserved what."]
    d.whisper = W.Button(c, L["Whisper the organiser"], "ghost", function()
        local ev = E.Get(st.selected)
        if ev and ChatFrame_OpenChat then ChatFrame_OpenChat("/w " .. (ev.authorName and ev.authorName:gsub(" ", "-") or ns.Guild.WhisperName(ev.author)) .. " ") end
    end)
    d.people = W.List(pc, 22, function(row)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", 2, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.role = W.Text(row, "small", "inkMuted", "RIGHT")
        row.role:SetPoint("RIGHT", -8, 0)
        row.name:SetPoint("RIGHT", row.role, "LEFT", -6, 0)
        -- Officers: when they signed up, when they withdrew.
        row:SetScript("OnEnter", function(self)
            local x, ev = self.item and self.item.who, E.Get(st.selected)
            if not (x and ev and ns.EarlyBonus.CanEdit()) then return end
            local lines = ns.EarlyBonus.History(x, st.detailAt or ev.at)
            if #lines == 0 then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(x.name)
            for _, line in ipairs(lines) do GameTooltip:AddLine(line) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnClick", function(self)
            local ev = E.Get(st.selected)
            local x = self.item and self.item.who
            if self.item and self.item.status == "out" then return end      -- withdrew: no invitation, no attendance
            if ev and x and presenceMode(ev) and (self.item.status == "yes" or x.picked) then
                local t = absentOf(ev)
                t[x.key] = not t[x.key] or nil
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
        if p.header then
            row.name:SetText(Theme.Hex("goldPale", p.header))
            row.role:SetText("")
            return
        end
        local x = p.who
        if p.status == "out" then
            row.name:SetText(Theme.ClassText(x.class, x.name) .. (x.guest and Theme.Hex("goldPale", "  " .. L["(friend)"]) or ""))
            row.role:SetText((x.from and string.format(L["in %s, "], ns.Util.Day(x.from)) or "")
                .. Theme.Hex("goldBright", string.format(L["out %s"], ns.Util.Day(x.out))))
            return
        end
        local ev = E.Get(st.selected)
        local absent = ev and presenceMode(ev) and absentOf(ev)[x.key]
        local pl = not x.guest and ns.Players.OfChar(x.key)
        local nick = pl and pl.nick and Theme.Hex("goldPale", "  " .. pl.nick) or ""
        row.name:SetText((absent and Theme.Hex("muted", x.name .. "  " .. L["(absent)"]) or (Theme.ClassText(x.class, x.name) .. nick))
            .. (x.guest and Theme.Hex("goldPale", "  " .. L["(friend)"])
                or (x.online and "" or Theme.Hex("muted", "  " .. L["(offline)"])))
            .. (x.discord and Theme.Hex("muted", "  " .. L["on Discord"]) or ""))
        row.role:SetText((x.role and L[x.role] or "") .. (x.bench and ("  " .. L["on the bench"]) or (p.status == "maybe" and ("  " .. L["maybe"]) or ""))
            .. (x.picked and ("  " .. Theme.Hex("success", L["picked"])) or (((x.picked == false or (x.seat == false and p.status == "yes")) and not x.bench) and ("  " .. L["reserve"]) or ""))
            -- Officers: the day they signed up, or left the seats for Maybe or Bench.
            .. (ns.EarlyBonus.CanEdit() and ((x.out and "  " .. Theme.Hex("goldBright", string.format(L["out %s"], ns.Util.Day(x.out))))
                or (x.from and "  " .. Theme.Hex("muted", ns.Util.Day(x.from)))) or ""))
    end)
    d.people:SetPoint("TOPLEFT", d.hint, "BOTTOMLEFT", 0, -6)
    d.people:SetPoint("BOTTOMRIGHT", -12, 10)
    d.c = c

    -- Pick who comes: takes the whole right column, buttons on top, the list scrolls.
    local p = W.Panel(page, "surfaceRaised")
    p:SetPoint("TOPRIGHT", create, "BOTTOMRIGHT", 0, -6)
    p:SetPoint("BOTTOMRIGHT", -8, 8)
    p:SetWidth(DETAIL_W)
    p:Hide()
    ui.pick = p
    p.kicker = W.Text(p, "label", "goldPale")
    p.kicker:SetPoint("TOPLEFT", 12, -12)
    p.kicker:SetText(L["PICK WHO COMES"])
    p.title = W.Text(p, "title")
    p.title:SetPoint("TOPLEFT", p.kicker, "BOTTOMLEFT", 0, -4)
    p.title:SetPoint("RIGHT", -12, 0)
    p.title:SetWordWrap(false)
    p.when = W.Text(p, "heading", "gold")
    p.when:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -4)
    p.count = W.Text(p, "heading", "gold")
    p.count:SetPoint("TOPLEFT", p.when, "BOTTOMLEFT", 0, -10)
    p.hint = W.Text(p, "small", "inkMuted")
    p.hint:SetPoint("TOPLEFT", p.count, "BOTTOMLEFT", 0, -4)
    p.hint:SetPoint("RIGHT", -12, 0)
    p.hint:SetWordWrap(true)
    p.hint:SetJustifyH("LEFT")
    p.hint:SetJustifyV("TOP")
    p.hint:SetHeight(28)
    p.cancel = W.Button(p, L["Back"], "ghost", function() setMode("view") end)
    p.cancel.tooltip = L["Back to the event, nothing changes."]
    p.save = W.Button(p, L["Save the picks"], "primary", savePick)
    p.save.tooltip = L["Everyone sees who is picked and who is in reserve. You can change it until the raid. Nobody ticked: no picks any more."]
    W.Row({ p.cancel, p.save }, INNER, 30, 8, function(b) b:SetPoint("TOPLEFT", p.hint, "BOTTOMLEFT", 0, -6) end)
    p.both = W.Button(p, "", "ghost", function()
        st.pick.both = not st.pick.both
        fillPick()
    end)
    p.both:SetHeight(26)
    p.both:SetPoint("TOPLEFT", p.cancel, "BOTTOMLEFT", 0, -6)
    p.both:SetPoint("RIGHT", -12, 0)
    p.both.label:SetJustifyH("LEFT")
    p.both.tooltip = L["Ticked: the other day gets the same players, those who signed up for it."]
    p.people = W.List(p, 26, function(row)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", 2, 0)
        row.name:SetPoint("RIGHT", -90, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.role = W.Text(row, "small", "inkMuted", "RIGHT")
        row.role:SetPoint("RIGHT", -8, 0)
        row:SetScript("OnClick", function(self)
            local x, wev = self.item and self.item.who, pickEvent()
            if not (x and wev and st.pick) then return end
            st.pick.err = nil
            if st.pick.on[x.player] then st.pick.on[x.player] = nil
            elseif wev.max and st.pick.n >= wev.max then
                st.pick.err = string.format(L["All %d seats are taken: click a picked player first to free one."], wev.max)
            else st.pick.on[x.player] = true end
            fillPick()
        end)
    end, function(row, it)
        local x = it.who
        row.name:SetText(W.Tick(st.pick and st.pick.on[x.player], Theme.ClassText(x.class, x.name))
            .. (x.guest and Theme.Hex("goldPale", "  " .. L["(friend)"]) or "")
            .. (x.team and Theme.Hex("muted", "  " .. (x.team == "main" and L["team"] or L["team reserve"])) or ""))
        row.role:SetText((x.role and L[x.role] or "") .. (x.bench and ("  " .. L["on the bench"]) or (it.maybe and ("  " .. L["maybe"]) or "")))
    end)
    p.listTop = function(above)
        p.people:ClearAllPoints()
        p.people:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -8)
        p.people:SetPoint("BOTTOMRIGHT", -12, 10)
    end
    p.listTop(p.cancel)

    -- Form
    -- Cancel and Post sit in a bar at the bottom of the card, always visible; on the
    -- smallest window the fields above it scroll (mouse wheel, thin bar on the right).
    local foot = CreateFrame("Frame", nil, panel)
    foot:SetPoint("BOTTOMLEFT", 12, 12)
    foot:SetPoint("BOTTOMRIGHT", -12, 12)
    foot:SetHeight(BAR_H)
    foot:Hide()
    ui.formBar = foot
    local fs = CreateFrame("ScrollFrame", nil, panel)
    fs:SetPoint("TOPLEFT", 12, -12)
    fs:SetPoint("BOTTOMRIGHT", foot, "TOPRIGHT", 0, 10)
    fs:Hide()
    ui.formScroll = fs
    local f = CreateFrame("Frame", nil, fs)
    f:SetSize(INNER, 600)
    fs:SetScrollChild(f)
    fs:EnableMouseWheel(true)
    local thumb = panel:CreateTexture(nil, "ARTWORK")
    thumb:SetTexture(Theme.WHITE)
    thumb:SetVertexColor(Theme.Color("goldDeep"))
    thumb:SetWidth(3)
    -- How far the fields can scroll; keeps the place in range and draws the thin bar.
    function ui.formRoom(want)
        local view, all = fs:GetHeight() or 0, f:GetHeight() or 0
        local room = math.max(0, all - view)
        local at = math.max(0, math.min(room, want or fs:GetVerticalScroll() or 0))
        fs:SetVerticalScroll(at)
        thumb:SetShown(st.mode == "add" and room > 1)
        if room > 1 then
            local h = math.max(16, view * view / all)
            thumb:SetHeight(h)
            thumb:ClearAllPoints()
            thumb:SetPoint("TOPLEFT", fs, "TOPRIGHT", 5, -(view - h) * at / room)
        end
    end
    fs:SetScript("OnMouseWheel", function(self, delta) ui.formRoom((self:GetVerticalScroll() or 0) - delta * 40) end)
    fs:SetScript("OnSizeChanged", function() if st.mode == "add" then ui.formRoom() end end)
    fs:SetScript("OnHide", function() thumb:Hide() end)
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
        f.teamPop:Hide()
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
    f.instPop:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 0, 0)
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
    -- WHEN (D86): the day = a click in the month or < >; the time with < >
    -- (15 minutes a step) or Now. Nothing to type.
    -- The team it is for (D127): a list like the instances'; the team's usual hour (and day) follow.
    f.team = W.Button(f, "", "ghost", function()
        if f.teamPop:IsShown() then f.teamPop:Hide(); return end
        f.instPop:Hide()
        local want = T.KIND_TYPE[st.form.kind or "raid"]
        local items = {}
        for _, team in ipairs(T.All()) do items[#items + 1] = team end
        table.sort(items, function(a, b)
            if (a.type == want) ~= (b.type == want) then return a.type == want end
            if a.type ~= b.type then return a.type < b.type end
            return ns.Util.Lower(a.name) < ns.Util.Lower(b.name)
        end)
        table.insert(items, 1, { everyone = true, name = L["everyone"] })
        f.teamList:SetItems(items)
        f.teamPop:Show()
    end)
    f.team:SetHeight(26)
    f.team:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
    f.team:SetPoint("RIGHT")
    f.team.tooltip = L["A team the officers made (Guild > Teams): its players get the first seats and the message. Everyone else can still sign up, as a reserve."]
    f.teamPop = CreateFrame("Frame", nil, f)
    f.teamPop:Hide()
    f.teamPop:SetFrameStrata("DIALOG")
    W.Box(f.teamPop, "surfaceRaised", "lineGold", "md")
    f.teamPop:SetPoint("TOPLEFT", f.team, "BOTTOMLEFT", 0, -2)
    f.teamPop:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 0, 0)
    f.teamPop:EnableMouse(true)
    f.teamList = W.List(f.teamPop, 26, function(row)
        row.bg = W.Surface(row, "surface", "sm")
        row.bg:SetAlpha(0)
        row.text = W.Text(row, "body")
        row.text:SetPoint("LEFT", 8, 0)
        row.text:SetPoint("RIGHT", -80, 0)
        row.text:SetJustifyH("LEFT")
        row.text:SetWordWrap(false)
        row.size = W.Text(row, "small", "inkMuted")
        row.size:SetPoint("RIGHT", -6, 0)
        row:SetScript("OnEnter", function(self) self.bg:SetAlpha(1) end)
        row:SetScript("OnLeave", function(self) self.bg:SetAlpha(0) end)
        row:SetScript("OnClick", function(self)
            if self.item then ui.setTeam(self.item.id) end
        end)
    end, function(row, team)
        row.text:SetText(team.name)
        row.size:SetText(team.everyone and "" or (T.LABEL[team.type] .. ", " .. T.Count(team.players).n .. "p"))
    end)
    f.teamList:SetPoint("TOPLEFT", 4, -4)
    f.teamList:SetPoint("BOTTOMRIGHT", -4, 4)
    local lw = label(L["WHEN, SERVER TIME (or click a day in the month)"], f.title)
    f.whenLabel = lw
    local function shiftDay(n)
        st.form.dayPicked = true
        st.form.day = math.max(0, math.min(E.PLAN_DAYS, st.form.day + n))
        st.form.exact = nil
        f.err:SetText("")
        syncForm()
    end
    f.prev = W.Button(f, "<", "ghost", function() shiftDay(-1) end)
    f.prev.tooltip = L["One day earlier"]
    f.day = W.Button(f, "", "ghost", function() end)
    f.day.tooltip = L["Click a day in the month, or use < and >. Up to 8 weeks ahead."]
    f.next = W.Button(f, ">", "ghost", function() shiftDay(1) end)
    f.next.tooltip = L["One day later"]
    W.Row({ f.prev, f.day, f.next }, INNER, 26, 4, function(b) b:SetPoint("TOPLEFT", lw, "BOTTOMLEFT", 0, -4) end)
    f.prev:SetWidth(30); f.next:SetWidth(30)
    f.day:SetWidth(INNER - 60 - 8)
    f.earlier = W.Button(f, "<", "ghost", function() stepTime(-1) end)
    f.earlier.tooltip = L["15 minutes earlier"]
    f.clock = W.Button(f, "", "ghost", function() end)
    f.clock.tooltip = L["Use < and > (15 minutes a step), or the mouse wheel."]
    if f.clock.EnableMouseWheel then
        f.clock:EnableMouseWheel(true)
        f.clock:SetScript("OnMouseWheel", function(_, delta) stepTime(delta > 0 and 1 or -1) end)
    end
    f.later = W.Button(f, ">", "ghost", function() stepTime(1) end)
    f.later.tooltip = L["15 minutes later"]
    f.now = W.Button(f, L["Now"], "ghost", function()
        local tn = ns.Util.Date(ns.Util.Now())
        st.form.day, st.form.exact = 0, ns.Util.Now()
        if tn then st.form.min = tn.hour * 60 + tn.min - tn.min % 15 end
        syncForm()
    end)
    f.now.tooltip = L["The group starts right now."]
    W.Row({ f.earlier, f.clock, f.later, f.now }, INNER, 26, 4, function(b) b:SetPoint("TOPLEFT", f.prev, "BOTTOMLEFT", 0, -6) end)
    f.earlier:SetWidth(30); f.later:SetWidth(30); f.now:SetWidth(64)
    f.clock:SetWidth(INNER - 30 - 30 - 64 - 12)
    -- Who can play that day (Kawa 2026-12-14): the guild's usual week (User >
    -- My availability, Whole guild) for the picked day, one bar per hour of
    -- the server. Brighter = more players; a click sets the time.
    f.avail = CreateFrame("Frame", nil, f)
    f.avail:SetSize(INNER, 30)
    f.avail:SetPoint("TOPLEFT", f.earlier, "BOTTOMLEFT", 0, -6)
    f.avail.cells = {}
    local cw = math.floor(INNER / 24)
    for h = 0, 23 do
        local hc = CreateFrame("Button", nil, f.avail)
        hc:SetSize(cw - 1, 18)
        hc:SetPoint("TOPLEFT", h * cw, 0)
        hc.fill = hc:CreateTexture(nil, "ARTWORK")
        hc.fill:SetAllPoints()
        hc.fill:SetTexture(Theme.WHITE)
        hc.hour = h
        hc:SetScript("OnClick", function(self)
            st.form.exact = nil
            st.form.min = self.hour * 60
            syncForm()
        end)
        hc:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(ns.Util.HourText(self.hour, 0), 1, 1, 1)
            local yes, maybe = self.yes or {}, self.maybe or {}
            if #yes > 0 then GameTooltip:AddLine(Theme.Hex("success", L["Available"] .. " : ") .. table.concat(yes, ", "), 1, 1, 1, true) end
            if #maybe > 0 then GameTooltip:AddLine(Theme.Hex("gold", L["If needed"] .. " : ") .. table.concat(maybe, ", "), 1, 1, 1, true) end
            if #yes + #maybe == 0 then GameTooltip:AddLine(L["Nobody"], 0.6, 0.6, 0.6) end
            GameTooltip:AddLine(Theme.Hex("muted", L["Click: start at this hour."]))
            GameTooltip:Show()
        end)
        hc:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
        f.avail.cells[h + 1] = hc
    end
    for _, h in ipairs({ 0, 6, 12, 18 }) do
        local lb = W.Text(f.avail, "small", "inkMuted")
        lb:SetPoint("TOPLEFT", h * cw, -19)
        lb:SetText(ns.Util.Hour12(h))
    end
    f.avail.label = W.Text(f.avail, "small", "goldPale", "RIGHT")
    f.avail.label:SetPoint("TOPRIGHT", 0, -19)
    -- A raid over 2 days (Kawa 2026-12-23): Hyjal Summit takes 6 to 8 hours at first.
    f.two = W.Button(f, "", "ghost", function()
        st.form.two = not st.form.two
        st.form.gap = st.form.gap or 1
        syncForm()
    end)
    f.two.tooltip = L["The raid is played on 2 days: the calendar shows Part 1 and Part 2, players answer once for both or for one part, and their reserves count for both."]
    f.gapLess = W.Button(f, "<", "ghost", function() st.form.gap = math.max(1, (st.form.gap or 1) - 1); syncForm() end)
    f.gapLess.tooltip = L["Part 2 one day earlier"]
    f.day2 = W.Button(f, "", "ghost", function() end)
    f.day2.tooltip = L["The day of Part 2, at the same hour. Another hour: open Part 2 once posted, then Edit Part 2."]
    f.gapMore = W.Button(f, ">", "ghost", function() st.form.gap = math.min(E.PART_DAYS, (st.form.gap or 1) + 1); syncForm() end)
    f.gapMore.tooltip = L["Part 2 one day later"]
    W.Row({ f.two, f.gapLess, f.day2, f.gapMore }, INNER, 26, 4, function(b) b:SetPoint("TOPLEFT", f.avail, "BOTTOMLEFT", 0, -8) end)
    f.two:SetWidth(108); f.gapLess:SetWidth(24); f.gapMore:SetWidth(24)
    f.day2:SetWidth(INNER - 108 - 48 - 12)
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
    W.Row({ f.weekly, f.audience, f.guests }, INNER, 26, 6, function(b) b:SetPoint("TOPLEFT", f.avail, "BOTTOMLEFT", 0, -8) end)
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
    -- Level requirement (Kawa 2026-12-16): characters under it can't sign up.
    local ll = label(L["MINIMUM LEVEL"], f.sizes[SIZES[1]])
    f.levels = {}
    btns = {}
    for _, n in ipairs(E.LEVEL_STEPS) do
        local b = W.Button(f, n == 0 and L["Any"] or tostring(n), "ghost", function()
            st.form.minLevel = n > 0 and n or nil
            syncForm()
        end)
        b.tooltip = L["Characters under this level can't sign up (Yes or Maybe)."]
        f.levels[n] = b
        btns[#btns + 1] = b
    end
    W.Row(btns, INNER, 24, 4, function(b) b:SetPoint("TOPLEFT", ll, "BOTTOMLEFT", 0, -4) end)
    -- Loot reserves (D78): optional; soft reserves per player. The instance comes
    -- from the title; hard reserves and the rest on the Loot & reserves page.
    local lr = label(L["SOFT RESERVES PER PLAYER"], f.levels[0])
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
    -- What is wrong, right above the buttons.
    local errText = W.Text(foot, "small", "danger")
    errText:SetPoint("TOPLEFT")
    errText:SetWidth(INNER)
    errText:SetWordWrap(true)
    errText:SetJustifyV("TOP")
    f.err = { text = errText, SetText = function(self, text)
        if (self.text:GetText() or "") == (text or "") then return end
        self.text:SetText(text or "")
        if st.mode == "add" then fitForm() end
    end }
    local cancel = W.Button(foot, L["Cancel"], "ghost", function() setMode("view") end)
    local ok = W.Button(foot, L["Post"], "primary", submit)
    f.ok = ok
    W.Row({ cancel, ok }, INNER, BAR_H, 8, function(b) b:SetPoint("BOTTOMLEFT") end)
end

local function show(_, args)
    if not st.month then
        local t = ns.Util.Date(ns.Util.Now())
        st.month = t and { t.year, t.month } or { 2026, 12 }
    end
    if args and args.event and E.Get(args.event) then
        -- The month and the day of that event.
        local ev = E.Get(args.event)
        local t = ns.Util.Date(ev.at)
        if t then st.month = { t.year, t.month } end
        st.day = ns.Util.DayStart(ev.at)
        st.selected, st.selAt = args.event, args.at
        setMode("view")
    elseif args and args.post then
        setMode("add")
        if args.team then ui.setTeam(args.team) end
    elseif st.mode ~= "add" and not (st.mode == "pick" and pickEvent()) then setMode("view") end
    fillList()
end

ns.Window.AddPage({ section = "guild", key = "calendar", title = "Calendar", order = 3, group = "Home", build = build, show = show })
ns.Bus.On("Attendance.Changed", function()
    if ns.Window.Current and ns.Window.Current() == "guild/calendar" then ns.Window.Redraw() end
end)
ns.Bus.On("Events.Changed", function()
    if ns.Window.Current and ns.Window.Current() == "guild/calendar" then ns.Window.Redraw() end
end)
