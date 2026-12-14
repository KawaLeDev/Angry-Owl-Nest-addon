----------------------------------------------------------------------
-- Angry Owl Nest - Friend of the guild panel
--
-- What a player outside the guild sees (/nest, the minimap owl): the
-- events the guild opened to friends, Yes / Maybe / No with a role, and
-- who signed up (name in class colour, role, maybe, friend), as members see it.
-- Players in another guild open it with /nest friend.
-- Before anything else, the guild's friends of the guild rules (D67): they
-- cover the panel until "I have read and accept these rules".
-- Data and messages: Modules/Guests.lua.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local GuestView = {}
ns.GuestView = GuestView

local frame
local st = { selected = nil }

local function events() return ns.Guests.State().events end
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

local function fill()
    if not frame then return end
    local gs = ns.Guests.State()
    local must = ns.Guests.MustSign() and not ns.Guests.Revoked()
    frame.rules:SetShown(must)
    if must then
        local text, guild = ns.Guests.Charter()
        frame.rulesHead:SetText(string.format(L["Rules for friends of %s"], guild or "?"))
        if frame.rulesShown ~= text then frame.rulesShown = text; frame.rulesText:SetText(text or "") end
    end
    frame.sub:SetText(gs.guild and string.format(L["Events of %s open to friends"], gs.guild)
        or L["Sign up for a guild's events without joining it."])
    frame.status:SetText(statusText())
    local picked = {}
    for _, sp in ipairs(ns.Guests.MySpecs(frame.specClass)) do picked[sp] = true end
    for _, b in ipairs(frame.specs or {}) do b:SetBorderColor(picked[b.spec] and "gold" or "line") end
    local items = {}
    for _, e in ipairs(events()) do items[#items + 1] = e end
    frame.list:SetItems(items)
    frame.none:SetShown(#items == 0)
    local e = st.selected and find(st.selected)
    frame.detail:SetShown(e ~= nil)
    if not e then return end
    local mine = ns.Guests.MyAnswer(e.k)
    frame.dTitle:SetText(Theme.Hex("goldPale", (e.kd and L[e.kd]:upper() or "") .. "  ") .. e.t .. (e.x and Theme.Hex("muted", "  " .. L["(cancelled)"]) or ""))
    frame.dWhen:SetText(ns.Events.When(e.at) .. (e.d and string.format(L[", about %d min"], e.d) or "")
        .. (e.by and ("   " .. Theme.Hex("muted", string.format(L["Posted by %s"], e.by))) or ""))
    frame.dNote:SetText(e.n or "")
    for k, b in pairs(frame.answers) do
        b:SetBorderColor(mine and mine.s == k and "gold" or "line")
        b:SetDisabled(e.x == true)
    end
    for k, b in pairs(frame.roles) do b:SetBorderColor(mine and mine.r == k and "gold" or "line") end
    local res = (e.sr or 0) > 0 or #(e.hr or {}) > 0
    frame.loot:SetShown(res and not e.x)
    frame.loot.label:SetText((e.sr or 0) > 0 and string.format(L["Reserve loot (%d / %d)"], mine and mine.sr and #mine.sr or 0, e.sr)
        or L["Loot list (hard reserves)"])
    -- Who signed up (sent by members from 0.9.0-dev95 on; older ones send counts only).
    local people, roles = e.p or {}, { tank = 0, heal = 0, dps = 0 }
    for _, x in ipairs(people) do if not x.m and x.r and roles[x.r] then roles[x.r] = roles[x.r] + 1 end end
    frame.count:SetText(string.format(e.max and L["%d going / %d"] or L["%d going"], e.y, e.max or 0)
        .. (e.p and ("   " .. Theme.Hex("muted", string.format(L["T %d  H %d  D %d"], roles.tank, roles.heal, roles.dps))) or ""))
    frame.people:SetItems(people)
    frame.noPeople:SetShown(#people == 0)
    frame.noPeople:SetText(e.p and L["Nobody yet."] or L["The list shows once a member updates the add-on."])
end
GuestView.Fill = fill

local function answer(status, role)
    local e = st.selected and find(st.selected)
    if not e or e.x then return end
    local mine = ns.Guests.MyAnswer(e.k)
    ns.Guests.Answer(e.k, status or (mine and mine.s) or "yes", role or (mine and mine.r))
    fill()
end

local function build()
    local f = CreateFrame("Frame", "AngryOwlNestGuest", UIParent)
    f:SetSize(680, 560)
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
    if #specList > 0 then         -- under the buttons, right-aligned: the title keeps its room
        local lab = W.Text(f, "small", "inkMuted", "RIGHT")
        lab:SetPoint("TOPRIGHT", close, "BOTTOMLEFT", -6, -4)
        lab:SetText(L["My specs (pick 2)"])
    end
    f.specClass = cls

    -- Contact: the member who invited me.
    f.contact = W.Input(f, L["Guild contact, e.g. Kawa Doe"], 260)
    f.contact:SetPoint("TOPLEFT", 16, -64)
    local connect = W.Button(f, L["Connect"], "primary", function()
        ns.Guests.Refresh(f.contact:GetText())
        f.contact:SetText("")
        fill()
    end)
    connect:SetSize(110, 24)
    connect:SetPoint("LEFT", f.contact, "RIGHT", 8, 0)
    local refresh = W.Button(f, L["Refresh"], "ghost", function() ns.Guests.Refresh(); fill() end)
    refresh:SetSize(90, 24)
    refresh:SetPoint("LEFT", connect, "RIGHT", 8, 0)
    -- The raid and dungeon guides, readable by friends too (Kawa, 2026-12-13).
    local guides = W.Button(f, L["Guides"], "ghost", function() ns.GuideReader.ShowWindow() end)
    guides:SetSize(110, 24)
    guides:SetPoint("LEFT", refresh, "RIGHT", 8, 0)
    guides.tooltip = L["Raid and dungeon guides: bosses, entrances, tips."]
    f.status = W.Text(f, "small", "inkMuted")
    f.status:SetPoint("TOPLEFT", f.contact, "BOTTOMLEFT", 0, -6)
    f.status:SetPoint("RIGHT", -16, 0)

    -- Events (left), the one picked (right).
    f.list = W.List(f, 40, function(row)
        row.bg = W.Box(row, "surfaceRaised", "line", "md")
        row.title = W.Text(row, "body")
        row.title:SetPoint("TOPLEFT", 8, -4)
        row.title:SetPoint("RIGHT", -8, 0)
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", 8, 5)
        row.sub:SetPoint("RIGHT", -8, 0)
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
    f.list:SetPoint("TOPLEFT", 16, -122)
    f.list:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", 300, 16)
    f.none = W.Text(f, "small", "inkMuted", "CENTER")
    f.none:SetPoint("TOP", f.list, "TOP", 0, -20)
    W.FitWidth(f.none, 270)
    f.none:SetWordWrap(true)
    f.none:SetText(L["No event open to friends yet."])

    local d = CreateFrame("Frame", nil, f)
    d:SetPoint("TOPLEFT", f.list, "TOPRIGHT", 16, 0)
    d:SetPoint("BOTTOMRIGHT", -16, 16)
    f.detail = d
    f.dTitle = W.Text(d, "heading", "gold")
    f.dTitle:SetPoint("TOPLEFT")
    f.dTitle:SetPoint("RIGHT")
    f.dWhen = W.Text(d, "small", "inkMuted")
    f.dWhen:SetPoint("TOPLEFT", f.dTitle, "BOTTOMLEFT", 0, -6)
    f.dWhen:SetPoint("RIGHT")
    f.dNote = W.Text(d, "body")
    f.dNote:SetPoint("TOPLEFT", f.dWhen, "BOTTOMLEFT", 0, -10)
    f.dNote:SetPoint("RIGHT")
    f.dNote:SetWordWrap(true)
    f.answers, f.roles = {}, {}
    local list = {}
    for _, k in ipairs({ "yes", "maybe", "no" }) do
        f.answers[k] = W.Button(d, L[k], "ghost", function() answer(k) end)
        list[#list + 1] = f.answers[k]
    end
    W.Row(list, 270, 26, 6, function(b) b:SetPoint("TOPLEFT", f.dNote, "BOTTOMLEFT", 0, -16) end)
    list = {}
    for _, k in ipairs(ns.Events.ROLES) do
        f.roles[k] = W.Button(d, L[k], "ghost", function() answer(nil, k) end)
        list[#list + 1] = f.roles[k]
    end
    W.Row(list, 270, 26, 6, function(b) b:SetPoint("TOPLEFT", f.answers.yes, "BOTTOMLEFT", 0, -8) end)
    -- Loot reserves (D78): when the organiser turned them on.
    f.loot = W.Button(d, L["Reserve loot"], "primary", function()
        local e = st.selected and find(st.selected)
        if e and ns.LootPicker then ns.LootPicker.Open(e.k) end
    end)
    f.loot:SetSize(270, 26)
    f.loot:SetPoint("TOPLEFT", f.roles[ns.Events.ROLES[1]], "BOTTOMLEFT", 0, -8)
    -- Who signed up, under the buttons, down to the hint.
    f.count = W.Text(d, "small", "inkMuted")
    f.count:SetPoint("TOPLEFT", f.loot, "BOTTOMLEFT", 0, -10)
    f.count:SetPoint("RIGHT")
    local hint = W.Text(d, "small", "inkMuted")
    hint:SetPoint("BOTTOMLEFT")
    hint:SetPoint("RIGHT")
    hint:SetWordWrap(true)
    hint:SetText(L["The organiser sees your answer and invites you to the group at start time."])
    f.people = W.List(d, 20, function(row)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", 2, 0)
        row.role = W.Text(row, "small", "inkMuted", "RIGHT")
        row.role:SetPoint("RIGHT", -8, 0)
    end, function(row, x)
        row.name:SetText(Theme.ClassText(x.c, x.n) .. (x.f and Theme.Hex("goldPale", "  " .. L["(friend)"]) or ""))
        row.role:SetText((x.r and L[x.r] or "") .. (x.m and ("  " .. L["maybe"]) or ""))
    end)
    f.people:SetPoint("TOPLEFT", f.count, "BOTTOMLEFT", 0, -6)
    f.people:SetPoint("RIGHT")
    f.people:SetPoint("BOTTOM", hint, "TOP", 0, 8)
    f.noPeople = W.Text(d, "small", "inkMuted")
    f.noPeople:SetPoint("TOPLEFT", f.count, "BOTTOMLEFT", 0, -8)
    f.noPeople:SetPoint("RIGHT")
    f.noPeople:SetWordWrap(true)

    -- The friends' rules, over everything under the title, until accepted.
    local rules = CreateFrame("Frame", nil, f)
    rules:SetPoint("TOPLEFT", 12, -58)
    rules:SetPoint("BOTTOMRIGHT", -12, 12)
    rules:SetFrameLevel((f:GetFrameLevel() or 1) + 20)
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
    f:Hide()
    return f
end

function GuestView.Show()
    if not frame then frame = build() end
    frame:Show()
    fill()
    local gs = ns.Guests.State()
    if #gs.contacts > 0 and (not gs.at or ns.Util.Now() - gs.at > 60) then ns.Guests.Refresh() end
end

function GuestView.Toggle()
    if frame and frame:IsShown() then frame:Hide() else GuestView.Show() end
end

-- New friends' rules to accept: the panel opens on them by itself, once a session (D67).
local rulesShown
ns.Bus.On("Guests.Changed", function()
    if frame and frame:IsShown() then fill() return end
    if ns.Guests.MustSign() and not rulesShown and ns.Window and ns.Window.GuestOnly() then
        rulesShown = true
        ns.OutOfCombat(GuestView.Show)
    end
end)
