----------------------------------------------------------------------
-- Angry Owl Nest - Officers > Inbox (D87, Kawa 2026-12-14: "where do I see
-- the officer applications?"). Officers only. Two gold cards side by side:
-- applications (sent from Guild > Recruitment) and ideas (the Feedback
-- button). A gold dot on Officers and Inbox while something is unread.
-- Same records as before (kind `idea`): nothing new to sync.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local F = ns.Feedback
local Inbox = {}
ns.Inbox = Inbox
local ui = {}
local APPLY = "^Application %("     -- Recruit.lua's prefix

local function line(e)
    local who = Theme.ClassText(e.class, e.name)
    if e.friend then
        who = who .. Theme.Hex("goldPale", "  " .. (e.guild and string.format(L["(friend of the guild, %s)"], e.guild)
            or L["(friend of the guild)"]))
    end
    return Theme.Hex("muted", ns.Util.Day(e.at, true)) .. "  " .. who .. "\n" .. e.text
end

-- Applications and ideas, newest first, and the newest time.
function Inbox.Split()
    local apps, ideas, newest = {}, {}, 0
    for _, e in ipairs(F.All()) do
        if e.text:find(APPLY) then apps[#apps + 1] = e else ideas[#ideas + 1] = e end
        if e.at > newest then newest = e.at end
    end
    -- Friends of the guild apply from their own panel (0.27.0): same list.
    for _, x in ipairs(ns.Guests and ns.Guests.Applications() or {}) do
        apps[#apps + 1] = { name = x.name, class = x.class, guild = x.guild, text = x.text, at = x.at, friend = true }
        if x.at > newest then newest = x.at end
    end
    table.sort(apps, function(a, b) return a.at > b.at end)
    return apps, ideas, newest
end

-- Something new since the officer last opened the inbox?
function Inbox.Unread()
    if not F.CanRead() then return false end
    local _, _, newest = Inbox.Split()
    return newest > (tonumber(ns.Store.Settings().inboxSeen) or 0)
end

local function fill()
    local apps, ideas, newest = Inbox.Split()
    local a, i = {}, {}
    for _, e in ipairs(apps) do a[#a + 1] = line(e) end
    for _, e in ipairs(ideas) do i[#i + 1] = line(e) end
    ui.appsCount:SetText(string.format(L["%d in the last 3 months"], #apps))
    ui.ideasCount:SetText(string.format(L["%d in the last 3 months"], #ideas))
    ui.apps:SetText(#a > 0 and table.concat(a, "\n\n") or Theme.Hex("muted", L["No application yet. Members apply in Guild > Recruitment, friends of the guild in their own panel."]))
    ui.ideas:SetText(#i > 0 and table.concat(i, "\n\n") or Theme.Hex("muted", L["No ideas yet."]))
    ns.Store.Settings().inboxSeen = newest
    if ns.Window.RefreshNav then ns.Window.RefreshNav() end
end

local function card(page, title)
    local c = CreateFrame("Frame", nil, page)
    W.Box(c, "glass", "lineGold", "md")
    local h = W.Text(c, "heading", "gold")
    h:SetPoint("TOPLEFT", 12, -10)
    h:SetText(title)
    local n = W.Text(c, "small", "goldPale")
    n:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -4)
    local body = W.ScrollText(c, "body")
    body:SetPoint("TOPLEFT", n, "BOTTOMLEFT", 0, -10)
    body:SetPoint("BOTTOMRIGHT", -30, 12)
    return c, n, body
end

local function build(page)
    local left, right
    left, ui.appsCount, ui.apps = card(page, L["APPLICATIONS"])
    right, ui.ideasCount, ui.ideas = card(page, L["IDEAS AND PROBLEMS"])
    left:SetPoint("TOPLEFT", 8, -8)
    left:SetPoint("BOTTOMRIGHT", page, "BOTTOM", -6, 8)
    right:SetPoint("TOPLEFT", page, "TOP", 6, -8)
    right:SetPoint("BOTTOMRIGHT", -8, 8)
    ns.Bus.On("Events.Changed", function()
        if ns.Window.Current() == "officers/inbox" then fill() end
    end)
    ns.Bus.On("Feedback.Changed", function()
        if ns.Window.Current() == "officers/inbox" then fill() elseif ns.Window.RefreshNav then ns.Window.RefreshNav() end
    end)
end

ns.Window.AddPage({ section = "officers", key = "inbox", title = "Inbox", order = 10,
    visible = function() return F.CanRead() end, build = build, show = fill })
