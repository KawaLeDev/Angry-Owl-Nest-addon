----------------------------------------------------------------------
-- Angry Owl Nest - Officers > Inbox (D87, redrawn D132 for Kawa 2026-12-23)
-- Officers only. Left: the people who wrote to the officers (an application
-- from Guild > Recruitment, a friend's application, an idea from Feedback),
-- the newest first. Click one: on the right, what they sent and the private
-- conversation the officers have with them, with a box to answer.
-- A gold dot on Officers, Inbox and the person while something is unread.
-- The conversations: Modules/Talks.lua.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local F, T = ns.Feedback, ns.Talks
local Inbox = {}
ns.Inbox = Inbox
local APPLY = "^Application %((.-)%): ?"     -- Recruit.lua's prefix
local I = "Interface\\Icons\\"
local LIST_W, ROW_H, SEND_H = 250, 64, 100
local ui = { filter = "all", drafts = {} }

----------------------------------------------------------------------
-- Data
----------------------------------------------------------------------
-- Applications and ideas, newest first, and the newest time.
function Inbox.Split()
    local apps, ideas, newest = {}, {}, 0
    for _, e in ipairs(F.All()) do
        if e.text:find(APPLY) then apps[#apps + 1] = e else ideas[#ideas + 1] = e end
        if e.at > newest then newest = e.at end
    end
    -- Friends of the guild apply from their own panel (0.27.0): same list.
    for _, x in ipairs(ns.Guests and ns.Guests.Applications() or {}) do
        apps[#apps + 1] = { who = x.key, name = x.name, class = x.class, guild = x.guild, text = x.text, at = x.at, friend = true }
        if x.at > newest then newest = x.at end
    end
    table.sort(apps, function(a, b) return a.at > b.at end)
    return apps, ideas, newest
end

-- One entry per person, the newest activity first:
-- { key, who = character, name, class, friend, guild, me, items, lines,
--   app = true when they applied, last = their newest word, at = the newest of all, by = officer who answered last }
function Inbox.People()
    local apps, ideas = Inbox.Split()
    local talks, by, out = T.All(), {}, {}
    local my = ns.Transport.MyKey()
    local mine = my and T.Group(my)
    local function add(e, kind)
        local key = T.Group(e.who)
        local p = by[key]
        if not p then
            p = { key = key, who = e.who, name = e.name, class = e.class, friend = e.friend, guild = e.guild,
                me = key == mine, items = {}, lines = talks[key] or {}, last = 0, at = 0 }
            by[key] = p
            out[#out + 1] = p
        end
        local role = kind == "app" and e.text:match(APPLY) or nil
        p.items[#p.items + 1] = { kind = kind, role = role, friend = e.friend, at = e.at, name = e.name,
            text = kind == "app" and (e.text:gsub(APPLY, "")) or e.text }
        if kind == "app" then p.app = true end
        if e.at > p.last then p.last, p.who, p.name, p.class, p.kind, p.role = e.at, e.who, e.name, e.class, kind, role end
    end
    for _, e in ipairs(apps) do add(e, "app") end
    for _, e in ipairs(ideas) do add(e, "idea") end
    for _, p in ipairs(out) do
        p.at = p.last
        for _, x in ipairs(p.lines) do
            if x.at > p.at then p.at = x.at end
            if x.out then p.by = x.by elseif x.at > p.last then p.last = x.at end
        end
    end
    table.sort(out, function(a, b)
        if a.at ~= b.at then return a.at > b.at end
        return a.key < b.key
    end)
    return out
end

-- Read marks, per person. `inboxSeen` is the mark of the versions before 0.46.0.
local function unread(p)
    local s = ns.Store.Settings()
    local seen = type(s.inboxRead) == "table" and s.inboxRead[p.key] or 0
    return not p.me and p.last > math.max(seen, tonumber(s.inboxSeen) or 0)
end
local function markRead(p)
    local s = ns.Store.Settings()
    if type(s.inboxRead) ~= "table" then s.inboxRead = {} end
    local old = ns.Util.Now() - 2 * T.DAYS * 86400
    for k, at in pairs(s.inboxRead) do if type(at) ~= "number" or at < old then s.inboxRead[k] = nil end end
    if unread(p) then
        s.inboxRead[p.key] = p.last
        if ns.Window.RefreshNav then ns.Window.RefreshNav() end
    end
end

-- Something the officer has not opened yet?
function Inbox.Unread()
    if not F.CanRead() then return false end
    for _, p in ipairs(Inbox.People()) do if unread(p) then return true end end
    return false
end

----------------------------------------------------------------------
-- The conversation: cards and bubbles, oldest on top
----------------------------------------------------------------------
local function officerName(key) return ns.Players.CharInfo(key).name or key end

local function kindText(p)
    if p.kind == "idea" then return L["Idea or problem"] end
    if p.friend then return L["Wants to join"] end
    return p.role and p.role ~= "" and string.format(L["Applies: %s"], p.role) or L["Application"]
end

local function bubble(i)
    local b = ui.bubbles[i]
    if b then return b end
    b = CreateFrame("Frame", nil, ui.child)
    b.bg = W.Box(b, "surfaceRaised", "line", "md")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(18, 18)
    b.icon:SetPoint("TOPLEFT", 10, -8)
    b.head = W.Text(b, "small", "inkMuted")
    b.text = W.Text(b, "body", "ink")
    b.text:SetWordWrap(true)
    b.text:SetJustifyV("TOP")
    ui.bubbles[i] = b
    return b
end

-- How each kind of block looks: what they sent, their whisper, an officer's answer.
local STYLE = {
    item = { fill = "glass", border = "gold", head = "gold" },
    reply = { fill = "surfaceRaised", border = "line", head = "inkMuted" },
    out = { fill = "bronze", border = "goldDeep", head = "goldPale" },
}

local function placeBubbles()
    local width = ui.scroll:GetWidth() or 0
    if width < 60 then return end
    ui.child:SetWidth(width)
    local y = 0
    for i, x in ipairs(ui.blocks or {}) do
        local b, st = bubble(i), STYLE[x.look]
        local w = x.look == "item" and width - 4 or math.min(560, math.floor(width * 0.8))
        b.bg:SetVertexColor(Theme.Color(st.fill))
        b:SetBorderColor(st.border)
        b.icon:SetShown(x.icon ~= nil)
        if x.icon then b.icon:SetTexture(x.icon) end
        b.head:SetTextColor(Theme.Color(st.head))
        b.head:SetText(x.head)
        b.head:ClearAllPoints()
        b.head:SetPoint("TOPLEFT", x.icon and 34 or 10, x.icon and -11 or -8)
        b.head:SetPoint("RIGHT", -10, 0)
        b.text:SetText(x.text)
        b.text:ClearAllPoints()
        b.text:SetPoint("TOPLEFT", 10, x.icon and -32 or -24)
        b.text:SetWidth(w - 20)
        local h = (x.icon and 32 or 24) + math.max(13, b.text:GetStringHeight() or 13) + 10
        b:SetSize(w, h)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", x.look == "out" and width - w - 4 or 0, -y)
        b:Show()
        y = y + h + 8
    end
    for i = #(ui.blocks or {}) + 1, #ui.bubbles do ui.bubbles[i]:Hide() end
    ui.child:SetHeight(math.max(10, y))
    local over = y - (ui.scroll:GetHeight() or 0)
    local bar = ui.scroll.ScrollBar
    if type(bar) == "table" and bar.SetShown then bar:SetShown(over > 0) end
    return math.max(0, over)
end

-- Newest line in view: now, and once the game has measured the new height.
local function toEnd()
    local function go()
        local over = placeBubbles()
        if over then ui.scroll:SetVerticalScroll(over) end
    end
    go()
    ns.After(0.05, go)
end

local function blocks(p)
    local out = {}
    for _, x in ipairs(p.items) do
        local title = x.kind == "idea" and L["IDEA OR PROBLEM"] or x.friend and L["WANTS TO JOIN THE GUILD"]
            or string.format(L["APPLICATION: %s"], (x.role or "?"):upper())
        out[#out + 1] = { look = "item", at = x.at, text = x.text,
            icon = I .. (x.kind == "idea" and "INV_Misc_Note_01" or x.friend and "INV_Misc_GroupNeedMore" or "INV_Crown_01"),
            head = title .. Theme.Hex("muted", "   " .. ns.Util.Day(x.at, true)) }
    end
    for i, x in ipairs(p.lines) do
        local who = x.out and officerName(x.by) or string.format(L["%s to %s"], p.name, officerName(x.by))
        out[#out + 1] = { look = x.out and "out" or "reply", at = x.at, n = i, text = x.text,
            head = who .. ",  " .. ns.Util.Day(x.at) .. "  " .. ns.Util.Clock(x.at) }
    end
    table.sort(out, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return (a.n or 0) < (b.n or 0)
    end)
    return out
end

----------------------------------------------------------------------
-- The answer box
----------------------------------------------------------------------
local function person(key)
    for _, p in ipairs(ui.people or {}) do if p.key == key then return p end end
end

local function syncSend()
    local p = person(ui.picked)
    if not p then return end
    local _, online = T.Target(p.who)
    local till = T.SharedUntil(p.who)
    local text, color, off
    if T.Pending() then
        text, off = L["Sending..."], true
    elseif T.Lockdown() then
        text, color, off = L["In a dungeon, raid or battleground the game hides whispers from add-ons. Answer once you are out."], "danger", true
    elseif ui.failed and ui.failed.key == p.key then
        text, color = L[ui.failed.why], "danger"
    elseif online == false then
        text, off = string.format(L["%s is offline. The game only delivers whispers to players who are online."], p.name), true
    elseif till then
        text = string.format(L["Your whispers with %s are kept here for the officers until %s."], p.name, ns.Util.Day(till, true))
    else
        text = string.format(L["Sent as a whisper. %s is first told that all the officers can read this conversation."], p.name)
    end
    ui.state:SetText(Theme.Hex(color or "muted", text))
    ui.send:SetDisabled(off == true)
    ui.stop:SetShown(till ~= nil)
    ui.state:SetPoint("RIGHT", ui.compose, "RIGHT", till and -126 or 0, 0)
end

local function send()
    local p = person(ui.picked)
    if not p or p.me then return end
    ui.failed = nil
    local ok, err = T.Send(p.who, p.name, ui.box:GetText())
    if not ok then ui.failed = { key = p.key, why = err } end
    syncSend()
end

----------------------------------------------------------------------
-- The page
----------------------------------------------------------------------
local fill

local function stash()
    if ui.picked then ui.drafts[ui.picked] = ui.box:GetText() or "" end
end

local function pick(key)
    if key == ui.picked then return end
    stash()
    ui.picked, ui.failed = key, nil
    ui.box:SetText(ui.drafts[key] or "")
    ui.shown = nil
    fill()
end

local function linkThread()
    local row
    for _, r in ipairs(ui.list.rows) do
        if r.item and r.item.key == ui.picked and r:IsShown() then row = r.box end
    end
    ui.thread:Link(row, row and ui.knot or nil)
    if ns.Window.LinkPage then ns.Window.LinkPage(ui.left, row) end
end

local FILTERS = {
    { "all", "All", function() return true end },
    { "app", "Applications", function(p) return p.app end },
    { "idea", "Ideas", function(p)
        for _, x in ipairs(p.items) do if x.kind == "idea" then return true end end
        return false
    end },
}

local function fillTalk()
    local p = person(ui.picked)
    ui.none:SetShown(p == nil)
    for _, f in ipairs({ ui.head, ui.scroll }) do f:SetShown(p ~= nil) end
    ui.compose:SetShown(p ~= nil and not p.me)
    if not p then return end
    markRead(p)
    ui.class:SetClass(p.class)
    ui.name:SetText(Theme.ClassText(p.class, p.name))
    local _, online = T.Target(p.who)
    local bits = { p.friend and (p.guild and string.format(L["Friend of the guild, %s"], p.guild) or L["Friend of the guild"])
        or p.me and L["This is you"] or L["Member"] }
    if online ~= nil and not p.me then
        bits[#bits + 1] = online and Theme.Hex("success", L["online"]) or L["offline"]
    end
    ui.info:SetText(table.concat(bits, "  ·  "))
    ui.blocks = blocks(p)
    local sig = p.key .. #ui.blocks
    if sig ~= ui.shown then ui.shown = sig; toEnd() else placeBubbles() end
    if not p.me then syncSend() end
end

fill = function()
    if not ui.list then return end
    ui.people = Inbox.People()
    local shown = {}
    for _, f in ipairs(FILTERS) do
        local n = 0
        for _, p in ipairs(ui.people) do
            if f[3](p) then
                n = n + 1
                if f[1] == ui.filter then shown[n] = p end
            end
        end
        ui.filters[f[1]].label:SetText(string.format("%s %d", L[f[2]], n))
        ui.filters[f[1]]:SetBorderColor(f[1] == ui.filter and "gold" or "line")
    end
    fillTalk()                             -- first: it marks the person as read
    ui.list:SetItems(shown)
    ui.empty:SetShown(#shown == 0)
end

local function buildList(page)
    local left = W.Card(page)
    ui.left = left
    left:SetPoint("TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", 0, 0)
    left:SetWidth(LIST_W)
    ui.filters = {}
    local x = 8
    for _, f in ipairs(FILTERS) do
        local b = W.Button(left, L[f[2]], "ghost", function() ui.filter = f[1]; fill() end)
        local w = f[1] == "app" and 104 or 62
        b:SetSize(w, 24)
        b:SetPoint("TOPLEFT", x, -8)
        x = x + w + 3
        ui.filters[f[1]] = b
    end
    ui.list = W.List(left, ROW_H, function(row)
        row.box = CreateFrame("Frame", nil, row)
        row.box:SetPoint("TOPLEFT", 0, 0)
        row.box:SetPoint("BOTTOMRIGHT", -2, 6)
        row.box.bg = W.Box(row.box, "surfaceRaised", "line", "md")
        row.class = W.ClassIcon(row.box, 30)
        row.class:SetPoint("LEFT", 8, 0)
        row.ago = W.Text(row.box, "label", "inkMuted", "RIGHT")
        row.ago:SetPoint("TOPRIGHT", -8, -8)
        row.name = W.Text(row.box, "heading")
        row.name:SetPoint("TOPLEFT", 46, -7)
        row.name:SetPoint("RIGHT", row.ago, "LEFT", -6, 0)
        row.dot = row.box:CreateTexture(nil, "OVERLAY")
        row.dot:SetSize(8, 8)
        row.dot:SetPoint("BOTTOMRIGHT", -9, 9)
        row.dot:SetTexture(W.Rounded() and "Interface\\AddOns\\AngryOwlNest\\Media\\Round4.tga" or Theme.WHITE)
        row.dot:SetVertexColor(Theme.Color("goldBright"))
        row.sub = W.Text(row.box, "small", "inkMuted")
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
        row.sub:SetPoint("RIGHT", -22, 0)
        row.by = W.Text(row.box, "small", "success")
        row.by:SetPoint("TOPLEFT", row.sub, "BOTTOMLEFT", 0, -1)
        row.by:SetPoint("RIGHT", -22, 0)
        row:SetScript("OnClick", function(self) if self.item then pick(self.item.key) end end)
        row:SetScript("OnEnter", function(self) self.box:SetBorderColor("gold") end)
        row:SetScript("OnLeave", function(self)
            self.box:SetBorderColor(self.item and self.item.key == ui.picked and "gold" or "line")
        end)
    end, function(row, p)
        local on = p.key == ui.picked
        row.box:SetBorderColor(on and "gold" or "line")
        row.box.bg:SetVertexColor(Theme.Color(on and "bronze" or "surfaceRaised"))
        row.class:SetClass(p.class)
        row.name:SetText(Theme.ClassText(p.class, p.name))
        row.ago:SetText(W.Ago(p.at))
        row.sub:SetText(kindText(p))
        row.by:SetText(p.by and string.format(L["Answered by %s"], officerName(p.by)) or "")
        row.dot:SetShown(unread(p))
    end)
    ui.list:SetPoint("TOPLEFT", 8, -40)
    ui.list:SetPoint("BOTTOMRIGHT", -6, 8)
    -- The thread follows the picked person when the list scrolls.
    local refresh = ui.list.Refresh
    function ui.list:Refresh() refresh(self); linkThread() end
    ui.empty = W.Text(left, "body", "inkMuted", "CENTER")
    ui.empty:SetPoint("TOPLEFT", 16, -60)
    ui.empty:SetPoint("RIGHT", -16, 0)
    ui.empty:SetWordWrap(true)
    ui.empty:SetText(L["Nothing yet. Members apply in Guild > Recruitment, friends of the guild in their own panel, ideas come from the Feedback button."])
end

local function buildTalk(page)
    local c = W.Card(page)
    ui.talk = c
    c:SetPoint("TOPLEFT", ui.left, "TOPRIGHT", W.COL_GAP, 0)
    c:SetPoint("BOTTOMRIGHT", 0, 0)
    ui.knot = CreateFrame("Frame", nil, c)          -- where the gold thread arrives: the card's head
    ui.knot:SetPoint("TOPLEFT", 0, -10)
    ui.knot:SetSize(4, 36)
    ui.none = W.Text(c, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("LEFT", 30, 0)
    ui.none:SetPoint("RIGHT", -30, 0)
    ui.none:SetWordWrap(true)
    ui.none:SetText(L["Click a person to read what they sent and answer them."])

    ui.head = CreateFrame("Frame", nil, c)
    ui.head:SetPoint("TOPLEFT", 12, -10)
    ui.head:SetPoint("RIGHT", -12, 0)
    ui.head:SetHeight(36)
    ui.class = W.ClassIcon(ui.head, 34)
    ui.class:SetPoint("LEFT")
    ui.name = W.Text(ui.head, "title")
    ui.name:SetPoint("TOPLEFT", 44, -1)
    ui.name:SetPoint("RIGHT")
    ui.info = W.Text(ui.head, "small", "inkMuted")
    ui.info:SetPoint("TOPLEFT", ui.name, "BOTTOMLEFT", 0, -3)
    ui.info:SetPoint("RIGHT")

    -- The answer box keeps its place under what scrolls (docs/UI.md 4b rule 8).
    ui.compose = CreateFrame("Frame", nil, c)
    ui.compose:SetPoint("BOTTOMLEFT", 12, 10)
    ui.compose:SetPoint("BOTTOMRIGHT", -12, 10)
    ui.compose:SetHeight(SEND_H)
    ui.send = W.Button(ui.compose, L["Send"], "primary", send)
    ui.send:SetSize(96, 54)
    ui.send:SetPoint("TOPRIGHT")
    ui.box = W.TextArea(ui.compose, T.TEXT_MAX)
    ui.box:SetPoint("TOPLEFT")
    ui.box:SetPoint("RIGHT", ui.send, "LEFT", -8, 0)
    ui.box:SetHeight(54)
    ui.box.box:SetScript("OnTextChanged", function(_, typed)
        if typed and ui.failed then ui.failed = nil; syncSend() end
    end)
    ui.stop = W.Button(ui.compose, L["Stop sharing"], "ghost", function()
        local p = person(ui.picked)
        if p then T.Stop(p.who) end
    end)
    ui.stop:SetSize(110, 24)
    ui.stop:SetPoint("BOTTOMRIGHT", 0, 8)
    ui.stop.tooltip = L["Your next whispers with this person stay between you two. What is already here stays."]
    ui.state = W.Text(ui.compose, "small", "inkMuted")
    ui.state:SetPoint("TOPLEFT", ui.box, "BOTTOMLEFT", 0, -6)
    ui.state:SetPoint("RIGHT", 0, 0)
    ui.state:SetWordWrap(true)

    ui.bubbles = {}
    ui.scroll = CreateFrame("ScrollFrame", nil, c, "UIPanelScrollFrameTemplate")
    ui.scroll:SetPoint("TOPLEFT", ui.head, "BOTTOMLEFT", 0, -10)
    ui.scroll:SetPoint("BOTTOMRIGHT", -32, SEND_H + 18)
    ui.child = CreateFrame("Frame", nil, ui.scroll)
    ui.child:SetSize(10, 10)
    ui.scroll:SetScrollChild(ui.child)
    ui.scroll:SetScript("OnSizeChanged", function() if ui.blocks then placeBubbles() end end)
end

local function build(page)
    ui.thread = W.GoldThread(page)
    buildList(page)
    buildTalk(page)
    local function redraw()
        if ns.Window.Current() == "officers/inbox" then fill() elseif ns.Window.RefreshNav then ns.Window.RefreshNav() end
    end
    for _, ev in ipairs({ "Events.Changed", "Feedback.Changed", "Talks.Changed" }) do ns.Bus.On(ev, redraw) end
    ns.Bus.On("Guild.Changed", function()               -- someone came online or left
        if ns.Window.Current() == "officers/inbox" then fill() end
    end)
    ns.Bus.On("PLAYER_ENTERING_WORLD", redraw)          -- in or out of an instance
    ns.Bus.On("Talks.Sent", function(_, key)
        local group = T.Group(key)
        ui.drafts[group] = nil
        if ui.picked == group then
            ui.box:SetText("")
            ui.send:Confirm(L["Sent"])
        end
        redraw()
    end)
    ns.Bus.On("Talks.Failed", function(_, key, why)
        ui.failed = { key = T.Group(key), why = why }
        syncSend()
    end)
end

local function show(_, args)
    ns.Guild.Request()                                  -- fresh online states
    if args and args.person then pick(T.Group(args.person)) end
    fill()
end

-- Leaving with an answer typed and not sent: a gentle reminder.
local function leave()
    stash()
    local p = person(ui.picked)
    if p and ns.Toast and (ui.drafts[ui.picked] or ""):find("%S") and not T.Pending() then
        ns.Toast.Show(L["Message not sent"], string.format(L["Your answer to %s is written but not sent. Click to go back."], p.name),
            function() ns.Window.Show("officers", "inbox") end)
    end
end

-- The menu's dot when a reply comes in and the page was never opened.
ns.Bus.On("Talks.Changed", function() if ns.Window.RefreshNav then ns.Window.RefreshNav() end end)

ns.Window.AddPage({ section = "officers", key = "inbox", title = "Inbox", order = 10,
    visible = function() return F.CanRead() end, build = build, show = show, leave = leave })
