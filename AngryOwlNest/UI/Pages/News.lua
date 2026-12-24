----------------------------------------------------------------------
-- Angry Owl Nest - Guild news on screen (D56)
--   * the login card (UI/Toast.lua): "Guild news - open the Nest";
--   * the news window: covers the whole panel when the Nest opens on an
--     unread post; "Close" marks it read. Today's guild events under it;
--   * Guild > News: the post to read again; officers write it there.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local News = ns.News
local NewsView = {}
ns.NewsView = NewsView

-- Post body as one text: title line, date and author, the lines, today's events.
local function bodyText(n)
    local info = ns.Players.CharInfo(n.by) or {}
    local parts = { Theme.Hex("muted", ns.Util.Day(n.u, true) .. "  " .. ns.Util.Clock(n.u) .. " " .. L["server time"]
        .. "  -  " .. (info.name or n.by)), "", table.concat(n.lines, "\n") }
    local today = News.TodayEvents()
    if #today > 0 then
        parts[#parts + 1] = "\n" .. Theme.Hex("gold", L["Today in the guild"] .. " (" .. L["server time"] .. ")")
        for _, e in ipairs(today) do
            parts[#parts + 1] = ns.Util.Clock(e.at) .. "   " .. e.title
        end
    end
    return table.concat(parts, "\n")
end
NewsView._BodyText = bodyText

local cover
local function buildCover(win)
    local f = W.Cover(win, L["GUILD NEWS"], function()
        News.MarkRead()
        ns.OrdersView.Check(win)              -- then the orders waiting for me (D126)
    end)
    f.text = W.ScrollText(f, "reading", "CENTER")
    f.text:SetPoint("TOP", f.rule, "BOTTOM", 0, -16)
    f.text:SetPoint("LEFT", 90, 0)
    f.text:SetPoint("RIGHT", -110, 0)
    f.text:SetPoint("BOTTOM", f.close, "TOP", 0, 18)
    return f
end

-- The window just opened (or the card was clicked): cover it if a post is unread.
function NewsView.Check(win)
    local n = News.Unread()
    if not n then
        if cover then cover:Hide() end
        return false
    end
    cover = cover or buildCover(win)
    ns.OrdersView.Hide()                      -- one cover at a time; the orders come back after this one
    cover.title:SetText(n.title or L["Guild news"])
    cover.text:SetText(bodyText(n))
    cover:Show()
    return true
end

function NewsView.Covering() return cover ~= nil and cover:IsShown() end

-- The login card. A click opens the Nest, on the news.
ns.Bus.On("News.Remind", function()
    if not ns.Toast then return end
    ns.Toast.Show(L["Guild news"], L["The officers posted news. Click here or type /nest to read it."], function()
        local win = ns.Window.CurrentFrame and ns.Window.CurrentFrame()
        if win and win:IsShown() then
            if not ns.Window.Gate() then NewsView.Check(win) end    -- never over the first-open steps (D64)
        else
            ns.Window.Toggle()
        end
    end)
end)

----------------------------------------------------------------------
-- User > My agenda (was Guild > Home, D86; moved 2026-12-14): where the window opens.
-- Guild > News: the guild news.
-- My agenda: the availability card, MY EVENTS, MY ORDERS, then TO DO cards that answer "what
-- do I do now?" (rules changed, events waiting for my answer, reserves left to pick);
-- each card opens the page that deals with it. Right: the guild news.
-- Officers: "Write the news" swaps the news for the editor.
----------------------------------------------------------------------
local ui = { cards = {}, writing = false }
local CARD_H, CARD_GAP = 66, 8
local I = "Interface\\Icons\\"

-- My trial, or the trials that wait for me as an officer (D137).
function NewsView.TrialCards()
    local out, T = {}, ns.Trial
    local n = T.Waiting()
    if n > 0 then
        out[1] = { I .. "INV_Misc_PocketWatch_02", string.format(L["%d TRIAL(S) TO DECIDE"], n),
            L["Give your opinion and decide: a second week, full member or not."],
            function() ns.Window.Show("officers", "trials") end }
    end
    local t = T.Of(ns.Transport.MyKey())
    if not t then return out end
    local head, text
    if t.state == "on" then
        head = string.format(L["YOU ARE ON TRIAL, DAY %d"], t.day)
        text = ((t.renewed or t.week == 2) and string.format(L["Until %s at the latest."], ns.Util.Day(t.ends, true))
            or string.format(L["First week until %s. The officers can add a second one."], ns.Util.Day(t.half, true)))
            .. "\n" .. L["No loot in full guild raids. With pick-up players in the raid, you can get loot."]
    elseif t.state == "no" then
        head, text = L["YOUR TRIAL"], L["The officers did not accept you as a full member. Talk to one of them."]
    elseif t.state ~= "skip" and ns.Util.Now() - (t.state == "over" and t.ends or t.u) < 7 * 86400 then
        head, text = L["YOU ARE A FULL MEMBER"], L["Your trial is over. You can get loot in every raid. Welcome!"]
    end
    if head then
        out[#out + 1] = { I .. "INV_Misc_PocketWatch_02", head, text, function() ns.Window.Show("guild", "charter") end }
    end
    return out
end

-- The cards to show now: { icon, title, text, open = function }.
function NewsView.ForYou()
    local E, now, out = ns.Events, ns.Util.Now(), {}
    local nextEv, toAnswer = nil, {}
    for _, ev in ipairs(E.Shown()) do
        if not ev.cancelled and ev.at + 3600 > now then
            if ns.Events.Signed(ev.myAnswer) and not nextEv then nextEv = ev end
            if not ev.myAnswer and ev.at < now + 14 * 86400 and (not E.ForMe or E.ForMe(ev)) then
                toAnswer[#toAnswer + 1] = ev
            end
        end
    end
    if nextEv then
        -- The next event itself is in the MY EVENTS card above (0.25.0).
        -- Only when something is left to do (Kawa 2026-12-14: the hub is not a copy of the pages).
        local res = ns.Reserves.On(nextEv) and (nextEv.reserves or 0) > 0
        local n = res and #ns.Reserves.Mine(nextEv.key) or 0
        if res and n < nextEv.reserves then
            out[#out + 1] = { I .. "INV_Misc_Bag_09", L["RESERVES TO PICK"],
                string.format(L["%d of %d items reserved for %s"], n, nextEv.reserves, nextEv.title)
                    .. "\n" .. Theme.Hex("goldBright", L["Pick your items"]),
                function() ns.Window.Show("character", "loot", { event = nextEv.key }) end }
        end
    end
    if #toAnswer > 0 then
        local names = {}
        for i = 1, math.min(2, #toAnswer) do
            names[#names + 1] = toAnswer[i].title .. Theme.Hex("muted", "  " .. ns.Util.Day(toAnswer[i].at, true))
        end
        out[#out + 1] = { I .. "INV_Letter_15", string.format(L["%d EVENT(S) WAIT FOR YOUR ANSWER"], #toAnswer),
            table.concat(names, "\n"),
            function() ns.Window.Show("guild", "calendar", { event = toAnswer[1].key }) end }
    elseif not nextEv then
        out[#out + 1] = { I .. "INV_Misc_PocketWatch_01", L["CALENDAR"],
            L["Nothing planned for you yet. Open the calendar to join an event or post one."],
            function() ns.Window.Show("guild", "calendar") end }
    end
    if ns.Guild.InGuild() and not ns.Charter.MustSign() and not ns.Charter.Accepted("g") then
        table.insert(out, 1, { I .. "INV_Scroll_03", L["THE GUILD RULES CHANGED"],
            L["The officers updated the guild rules. Read them and click I accept."],
            function() ns.Window.Show("guild", "charter") end })
    end
    for _, c in ipairs(NewsView.TrialCards()) do table.insert(out, 1, c) end
    -- No week card: the week is the first card of My agenda (Kawa 2026-12-14).
    -- No feathers card: My feathers is one click away in the same column.
    return out
end

-- My events (Kawa 2026-12-14): the coming events I said yes or maybe to, soonest first.
function NewsView.MyEvents(max)
    local now, out = ns.Util.Now(), {}
    for _, ev in ipairs(ns.Events.Shown()) do
        if not ev.cancelled and ev.at + 3600 > now and ns.Events.Signed(ev.myAnswer) then
            out[#out + 1] = ev
        end
    end
    table.sort(out, function(a, b) return a.at < b.at end)
    while #out > (max or 8) do table.remove(out) end
    return out
end

local function card(parent)
    local c = CreateFrame("Button", nil, parent)
    c:SetHeight(CARD_H)
    c.box = W.Box(c, "glass", "lineGold", "md")
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(30, 30)
    c.icon:SetPoint("TOPLEFT", 12, -12)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.title = W.Text(c, "heading", "gold")
    c.title:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 10, 0)
    c.title:SetPoint("RIGHT", -10, 0)
    c.text = W.Text(c, "small", "ink")
    c.text:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -4)
    c.text:SetPoint("RIGHT", -10, 0)
    c.text:SetJustifyH("LEFT")
    c.text:SetWordWrap(true)
    c:SetScript("OnEnter", function(self) self:SetBorderColor("gold") end)
    c:SetScript("OnLeave", function(self) self:SetBorderColor("lineGold") end)
    c:SetScript("OnClick", function(self) if self.open then W.Safe(self.open)() end end)
    return c
end

local function fillNews()
    if not ui.read then return end
    local n = News.Get()
    ui.head:SetText(n and (n.title or L["Guild news"]) or L["Guild news"])
    ui.read:SetText(n and bodyText(n) or Theme.Hex("muted", L["No news yet. Officers post it here."]))
    local officer = News.CanPost()
    if not officer then ui.writing = false end
    ui.write:SetShown(officer)
    ui.write.label:SetText(ui.writing and L["Back to the news"] or L["Write the news"])
    ui.edit:SetShown(officer and n ~= nil and not ui.writing)
    ui.postBtn.label:SetText(ui.editing and L["Save the changes"] or L["Post the news"])
    if n and n.edited then
        ui.read:SetText(bodyText(n) .. "\n\n" .. Theme.Hex("muted", string.format(L["Edited %s"], W.Ago(n.edited))))
    end
    ui.side:SetShown(ui.writing)
    ui.newsBox:SetShown(not ui.writing)
end

-- My agenda (Kawa 2026-12-14, 0.25.0), top to bottom in one scroll: the
-- availability card (my usual week / whole guild, server time), MY EVENTS
-- (what I signed up for), MY ORDERS (crafting), then the To do cards.
local HUB_ROW = 28
local function hubLayout()
    local y = 0
    ui.discord:ClearAllPoints()
    ui.discord:SetPoint("TOPLEFT", ui.hub, "TOPLEFT", 0, 0)
    if ui.discord:IsShown() then y = ui.discord:GetHeight() + 10 end
    ui.avail:ClearAllPoints()
    ui.avail:SetPoint("TOPLEFT", ui.hub, "TOPLEFT", 0, -y)
    y = y + ns.AvailabilityView.HEIGHT + 10
    ui.events:ClearAllPoints()
    ui.events:SetPoint("TOPLEFT", ui.hub, "TOPLEFT", 0, -y)
    y = y + ui.events:GetHeight() + 10
    ui.orders:ClearAllPoints()
    ui.orders:SetPoint("TOPLEFT", ui.hub, "TOPLEFT", 0, -y)
    y = y + ui.orders:GetHeight() + 10
    ui.forYouHead:ClearAllPoints()
    ui.forYouHead:SetPoint("TOPLEFT", ui.hub, "TOPLEFT", 4, -y)
    ui.forYouHead:SetShown(ui.todo > 0)
    y = y + (ui.todo > 0 and 26 or 0)
    for i = 1, ui.todo do
        local c = ui.cards[i]
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", ui.hub, "TOPLEFT", 0, -y)
        c:SetWidth(ns.AvailabilityView.WIDTH)
        y = y + CARD_H + CARD_GAP
    end
    ui.hub:SetHeight(y + 10)
end

local function fillHub()
    if not ui.hub then return end
    ns.AvailabilityView.Show()
    -- Members see both links, so they can hand the friends' one to a friend (Kawa 2026-12-17).
    ui.discord:Fill({ { label = L["Guild members (don't share)"], url = ns.Rules.Discord() },
        { label = L["Friends of the guild"], url = ns.Rules.Discord(true) } },
        L["To invite a friend to the Discord, give them the Friends of the guild link."])
    -- MY EVENTS
    local evs = NewsView.MyEvents(8)
    for i, ev in ipairs(evs) do
        local r = ui.evRows[i]
        if not r then
            r = CreateFrame("Button", nil, ui.events)
            r:SetHeight(HUB_ROW - 2)
            r:SetPoint("LEFT", 12, 0)
            r:SetPoint("RIGHT", -12, 0)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(22, 22)
            r.icon:SetPoint("LEFT", 0, 0)
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.text = W.Text(r, "body", "ink")
            r.text:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
            r.text:SetPoint("RIGHT", -8, 0)
            r.text:SetJustifyH("LEFT")
            r.text:SetWordWrap(false)
            r:SetScript("OnClick", function(self)
                if self.ev then ns.Window.Show("guild", "calendar", { event = self.ev.key }) end
            end)
            ui.evRows[i] = r
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", ui.events, "TOPLEFT", 12, -(12 + 24 + (i - 1) * HUB_ROW))
        r:SetPoint("RIGHT", ui.events, "RIGHT", -12, 0)
        r.ev = ev
        r.icon:SetTexture(ns.CalendarIcon and ns.CalendarIcon(ev) or (I .. "INV_Misc_PocketWatch_01"))
        local answer = ev.myAnswer == "maybe" and Theme.Hex("gold", L["Maybe"]) or Theme.Hex("success", L["Going"])
        if ev.myAnswer == "bench" then answer = Theme.Hex("goldPale", L["Bench"]) end
        if ev.myPick == "in" then answer = Theme.Hex("success", L["Picked"])
        elseif ev.myPick == "res" or (ev.mySeat == "res" and ev.myAnswer == "yes") then
            answer = Theme.Hex("goldPale", L["In reserve"])
        end
        r.text:SetText(ev.title .. "   " .. Theme.Hex("goldPale", ns.Events.When(ev.at))
            .. Theme.Hex("muted", string.format("   %d%s   ", #ev.going, ev.max and ("/" .. ev.max) or "")) .. answer)
        r:Show()
    end
    for i = #evs + 1, #ui.evRows do ui.evRows[i]:Hide() end
    ui.evNone:SetShown(#evs == 0)
    ui.events:SetHeight(12 + 24 + math.max(1, #evs) * HUB_ROW + 10)
    ui.orders:Fill()
    -- To do
    local list = NewsView.ForYou()
    for i, it in ipairs(list) do
        local c = ui.cards[i] or card(ui.hub)
        ui.cards[i] = c
        c.icon:SetTexture(it[1])
        c.title:SetText(it[2])
        c.text:SetText(it[3])
        c.open = it[4]
        c:Show()
    end
    for i = #list + 1, #ui.cards do ui.cards[i]:Hide() end
    ui.todo = #list
    hubLayout()
end

local function buildHub(page)
    local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", -26, 0)
    local hub = CreateFrame("Frame", nil, scroll)
    hub:SetSize(ns.AvailabilityView.WIDTH, 10)
    scroll:SetScrollChild(hub)
    ui.hub, ui.evRows, ui.todo = hub, {}, 0
    -- 1. Availability: one big card.
    -- 0. The guild's Discord link, when the officers set one (Kawa 2026-12-17).
    ui.discord = W.DiscordCard(hub, ns.AvailabilityView.WIDTH, 220)
    local avail = W.Card(hub)
    ui.avail = avail
    avail:SetPoint("TOPLEFT", 0, 0)
    avail:SetSize(ns.AvailabilityView.WIDTH, ns.AvailabilityView.HEIGHT)
    ns.AvailabilityView.Build(avail)
    -- 2. My events.
    local ev = W.Card(hub)
    ev:SetWidth(ns.AvailabilityView.WIDTH)
    ev:SetHeight(80)
    local head = W.Text(ev, "heading", "gold")
    head:SetPoint("TOPLEFT", 12, -12)
    head:SetText(string.upper(L["My events"]) .. Theme.Hex("muted", "  " .. L["server time"]))
    local all = W.Button(ev, L["Calendar"], "ghost", function() ns.Window.Show("guild", "calendar") end)
    all:SetSize(110, 22)
    all:SetPoint("TOPRIGHT", -12, -8)
    ui.evNone = W.Text(ev, "small", "inkMuted")
    ui.evNone:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -10)
    ui.evNone:SetText(L["You are not signed up to any event yet. Open the calendar to join one."])
    ui.events = ev
    -- 3. My orders (D126).
    ui.orders = ns.OrdersView.Card(hub, ns.AvailabilityView.WIDTH)
    -- Every card as wide as the room there is (nothing cut at the smallest window).
    scroll:HookScript("OnSizeChanged", function(self)
        local w = ns.AvailabilityView.Fit(self:GetWidth())
        for _, c in ipairs({ hub, avail, ev, ui.discord }) do c:SetWidth(w) end
        ui.orders:Fit(w)
        if page:IsShown() and ui.cards then fillHub() end
    end)
    -- 4. To do.
    ui.forYouHead = W.Text(hub, "title", "gold")
    ui.forYouHead:SetText(L["To do"])
    ns.Bus.On("News.Changed", function() if page:IsShown() then fillHub() end end)
    ns.Bus.On("Events.Changed", function() if page:IsShown() then fillHub() end end)
    ns.Bus.On("Rules.Changed", function() if page:IsShown() then fillHub() end end)
    ns.Bus.On("Orders.Changed", function() if page:IsShown() then fillHub() end end)
    ns.Bus.On("Trial.Changed", function() if page:IsShown() then ns.Coalesce("hub.trial", 0.5, fillHub) end end)
end

-- Guild > News: the guild news (or the officers' editor in its place).
local function build(page)
    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPLEFT", 8, -6)
    right:SetPoint("BOTTOMRIGHT", -8, 8)
    local fill = fillNews
    ui.write = W.Button(right, L["Write the news"], "ghost", function()
        ui.writing = not ui.writing
        if ui.editing then                 -- leaving the correction: the editor starts empty again
            ui.editing = false
            ui.title:SetText("")
            ui.area:SetText("")
        end
        fill()
    end)
    ui.write:SetSize(150, 24)
    ui.write:SetPoint("TOPRIGHT")
    -- Edit this news (Kawa 2026-12-21): the current post in the editor, then Save the changes.
    ui.edit = W.Button(right, L["Edit this news"], "ghost", function()
        local n = News.Get()
        if not n then return end
        ui.writing, ui.editing = true, true
        ui.title:SetText(n.title or "")
        ui.area:SetText(table.concat(n.lines, "\n"))
        ui.status:SetText(L["You are correcting the current news: members who read it are not asked again."])
        fill()
    end)
    ui.edit:SetSize(150, 24)
    ui.edit:SetPoint("RIGHT", ui.write, "LEFT", -8, 0)
    local box = CreateFrame("Frame", nil, right)
    box:SetPoint("TOPLEFT", 0, -32)
    box:SetPoint("BOTTOMRIGHT")
    W.Box(box, "glass", "lineGold", "md")
    ui.newsBox = box
    ui.head = W.Text(box, "title", "gold")
    ui.head:SetPoint("TOPLEFT", 16, -14)
    ui.head:SetPoint("RIGHT", -16, 0)
    ui.read = W.ScrollText(box, "reading")
    ui.read:SetPoint("TOPLEFT", ui.head, "BOTTOMLEFT", 0, -10)
    ui.read:SetPoint("BOTTOMRIGHT", -30, 14)
    local kicker = W.Text(right, "title", "gold")
    kicker:SetPoint("TOPLEFT")
    kicker:SetText(L["Guild news"])

    local side = W.Card(right)            -- the editor is one card (docs/UI.md 5)
    side:SetPoint("TOPLEFT", 0, -32)
    side:SetPoint("BOTTOMRIGHT")
    side:Hide()
    ui.side = side
    local hint = W.Text(side, "small", "inkMuted")
    hint:SetPoint("TOPLEFT", 12, -12)
    hint:SetPoint("RIGHT", -12, 0)
    hint:SetWordWrap(true)
    hint:SetText(L["Every member sees it once: a card at login, then over the panel when they open the Nest. A new post replaces the old one."])
    ui.title = W.Input(side, L["Title (optional)"])
    ui.title:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -10)
    ui.title:SetPoint("RIGHT", -12, 0)
    if ui.title.SetMaxLetters then ui.title:SetMaxLetters(News.TITLE_MAX) end
    ui.area = W.TextArea(side, News.TEXT_MAX)
    ui.area:SetPoint("TOPLEFT", ui.title, "BOTTOMLEFT", 0, -8)
    ui.area:SetPoint("RIGHT", -12, 0)
    ui.area:SetPoint("BOTTOM", 0, 76)
    ui.status = W.Text(side, "small", "inkMuted")
    ui.status:SetPoint("BOTTOMLEFT", 12, 52)
    ui.status:SetPoint("RIGHT", -12, 0)
    local postBtn = W.Button(side, L["Post the news"], "primary", function()
        local ok, err = News.Post(ui.title:GetText(), ui.area:GetText(), ui.editing)
        if ok then
            ui.area:SetText("")
            ui.title:SetText("")
            ui.status:SetText(Theme.Hex("success", ui.editing and L["Saved. Everyone sees the corrected news."]
                or L["Posted. Members see it next time they open the Nest."]))
            ui.writing, ui.editing = false, false
        else
            ui.status:SetText(Theme.Hex("danger", L[err] or err))
        end
        fill()
    end)
    ui.postBtn = postBtn
    postBtn:SetSize(200, 30)
    postBtn:SetPoint("BOTTOMLEFT", 12, 12)
    ns.Bus.On("News.Changed", function() if page:IsShown() then fill() end end)
end

ns.Window.AddPage({ section = "guild", key = "news", title = "News", order = 2, group = "Home", build = build, show = fillNews })
ns.Window.AddPage({ section = "character", key = "hub", title = "My agenda", order = 1, build = buildHub, show = fillHub })
