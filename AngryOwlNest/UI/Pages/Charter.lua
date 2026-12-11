----------------------------------------------------------------------
-- Angry Owl Nest - the charter, on three pages
--   Guild > Charter            the guild rules only, and "I accept". The window
--                              opens here until they are accepted (UI/Window.lua).
--   Raid > Roster rules        the raid roster rules, "I accept"; officers also
--                              see who has accepted what.
--   Raid > Raiding elsewhere   tell the officers you use your lockout outside
--                              the guild (a week ahead); officers see every notice.
-- Officers edit both texts from the Charter page (one editor); Roster rules
-- has an "Edit the roster rules" button that opens it.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local C = ns.Charter

----------------------------------------------------------------------
-- Guild > Charter
----------------------------------------------------------------------
local g = { edit = false }

local function fillGuild()
    local t = C.Get()
    local accepted = C.Accepted("g")
    g.read:SetShown(not g.edit)
    g.editor:SetShown(g.edit)
    g.text:SetText(t.g)
    g.accept:SetShown(not accepted)
    g.ok:SetShown(accepted)
    g.banner:SetText(accepted and L["The rules every member of the guild has accepted."]
        or L["Read the guild rules and accept them to use the add-on."])
    g.editBtn:SetShown(C.CanEdit())
end

-- One editor for both texts (guild rules and raid roster rules).
function g.openEditor()
    local t = C.Get()
    g.editG:SetText(t.g)
    g.editR:SetText(t.r)
    g.edit = true
    fillGuild()
end

local function buildGuild(page)
    -- Black and gold, centred: the owl, the title, a gold rule, the rules, the button.
    local r = CreateFrame("Frame", nil, page)
    r:SetPoint("TOPLEFT", 40, -6)
    r:SetPoint("BOTTOMRIGHT", -40, 10)
    g.read = r
    local owl = r:CreateTexture(nil, "ARTWORK")
    owl:SetTexture(ns.Brand.emblem)
    owl:SetSize(56, 56)
    owl:SetPoint("TOP")
    local title = W.Text(r, "display", "gold", "CENTER")
    title:SetPoint("TOP", owl, "BOTTOM", 0, -4)
    title:SetText(L["Guild Charter"])
    g.banner = W.Text(r, "small", "goldPale", "CENTER")
    g.banner:SetPoint("TOP", title, "BOTTOM", 0, -4)
    g.banner:SetPoint("LEFT")
    g.banner:SetPoint("RIGHT")
    local rule = W.Rule(r, "gold")
    rule:SetPoint("TOP", g.banner, "BOTTOM", 0, -10)
    rule:SetWidth(420)

    g.accept = W.Button(r, L["I have read and accept the guild rules"], "primary", function()
        C.Accept("g")
        fillGuild()
        -- First time: the tips page right after the rules.
        if ns.Welcome and ns.Welcome.Due() then ns.Window.Show("guild", "welcome") end
    end)
    g.accept:SetSize(360, 34)
    g.accept:SetPoint("BOTTOM")
    g.ok = W.Text(r, "heading", "success", "CENTER")
    g.ok:SetPoint("BOTTOM", 0, 10)
    g.ok:SetText(L["You accepted the guild rules."])
    g.editBtn = W.Button(r, L["Edit the charter"], "ghost", function() g.openEditor() end)
    g.editBtn:SetSize(140, 26)
    g.editBtn:SetPoint("BOTTOMRIGHT")

    -- The rules, on black, framed in gold, centred.
    local box = CreateFrame("Frame", nil, r)
    W.Box(box, "surface", "goldDeep", "md")
    box:SetPoint("TOP", rule, "BOTTOM", 0, -12)
    box:SetPoint("LEFT", 60, 0)
    box:SetPoint("RIGHT", -60, 0)
    box:SetPoint("BOTTOM", g.accept, "TOP", 0, 14)
    g.text = W.ScrollText(box, "reading", "CENTER")
    g.text:SetPoint("TOPLEFT", 28, -20)
    g.text:SetPoint("BOTTOMRIGHT", -40, 20)

    -- Officers: both texts in one editor.
    local e = CreateFrame("Frame", nil, page)
    e:SetAllPoints(r)
    e:Hide()
    g.editor = e
    local lg = W.Text(e, "label", "inkMuted")
    lg:SetPoint("TOPLEFT")
    lg:SetText(L["GUILD RULES (everyone)"])
    g.editG = W.TextArea(e, C.TEXT_MAX)
    g.editG:SetPoint("TOPLEFT", lg, "BOTTOMLEFT", 0, -4)
    g.editG:SetPoint("RIGHT")
    g.editG:SetPoint("BOTTOM", e, "CENTER", 0, 10)
    local lr = W.Text(e, "label", "inkMuted")
    lr:SetPoint("TOPLEFT", g.editG, "BOTTOMLEFT", 0, -10)
    lr:SetText(L["RAID ROSTER RULES (raiders)"])
    local cancel = W.Button(e, L["Cancel"], "ghost", function() g.edit = false; fillGuild() end)
    local save = W.Button(e, L["Save: everyone accepts again"], "primary", function()
        local ok, err = C.Save(g.editG:GetText(), g.editR:GetText())
        if not ok then ns.Print(L[err]); return end
        g.edit = false
        fillGuild()
    end)
    W.Row({ cancel, save }, 420, 30, 8, function(b) b:SetPoint("BOTTOMLEFT") end)
    g.editR = W.TextArea(e, C.TEXT_MAX)
    g.editR:SetPoint("TOPLEFT", lr, "BOTTOMLEFT", 0, -4)
    g.editR:SetPoint("RIGHT")
    g.editR:SetPoint("BOTTOM", cancel, "TOP", 0, 10)

    ns.Bus.On("Charter.Changed", function()
        if ns.Window.Current() == "guild/charter" and not g.edit then fillGuild() end
    end)
end

ns.Window.AddPage({ section = "guild", key = "charter", title = "Charter", order = 14,
    build = buildGuild, show = fillGuild })

----------------------------------------------------------------------
-- Raid > Roster rules
----------------------------------------------------------------------
local rr = {}
local SIDE_W = 300

local function fillRoster()
    local t = C.Get()
    local accepted = C.Accepted("r")
    rr.text:SetText(t.r)
    rr.accept:SetShown(not accepted)
    rr.ok:SetShown(accepted)
    local officer = C.CanEdit()
    rr.side:SetShown(officer)
    rr.left:SetPoint("BOTTOMRIGHT", rr.left:GetParent(), "BOTTOMRIGHT", officer and -(SIDE_W + 20) or -8, 10)
    if officer then
        local lines, missingG, missingR = {}, 0, 0
        for _, s in ipairs(C.Signatures()) do
            if not s.g then missingG = missingG + 1 end
            if not s.r then missingR = missingR + 1 end
            lines[#lines + 1] = s.name .. "  " .. Theme.Hex(s.g and "success" or "danger", L["guild"])
                .. "  " .. Theme.Hex(s.r and "success" or "muted", L["roster"])
        end
        rr.count:SetText(string.format(L["%d without the guild rules, %d without the roster rules"], missingG, missingR))
        rr.list:SetText(table.concat(lines, "\n"))
    end
end

local function buildRoster(page)
    rr.side = W.Panel(page, "surfaceRaised")
    rr.side:SetPoint("TOPRIGHT", -8, -4)
    rr.side:SetPoint("BOTTOMRIGHT", -8, 8)
    rr.side:SetWidth(SIDE_W)
    local h = W.Text(rr.side, "heading", "gold")
    h:SetPoint("TOPLEFT", 12, -12)
    h:SetText(L["Who accepted (officers)"])
    rr.count = W.Text(rr.side, "small", "goldPale")
    rr.count:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -4)
    rr.count:SetWidth(SIDE_W - 24)
    rr.count:SetWordWrap(true)
    -- Officers edit the roster rules in the charter editor (second box).
    local edit = W.Button(rr.side, L["Edit the roster rules"], "ghost", function()
        ns.Window.Show("guild", "charter")
        g.openEditor()
    end)
    edit:SetSize(SIDE_W - 24, 26)
    edit:SetPoint("BOTTOM", 0, 12)
    rr.list = W.ScrollText(rr.side, "small")
    rr.list:SetPoint("TOPLEFT", rr.count, "BOTTOMLEFT", 0, -8)
    rr.list:SetPoint("BOTTOMRIGHT", -30, 46)

    -- Black, gold and green, centred: the owl, the title, the rules, the button.
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -6)
    left:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -8, 10)
    rr.left = left
    local owl = left:CreateTexture(nil, "ARTWORK")
    owl:SetTexture(ns.Brand.emblem)
    owl:SetSize(56, 56)
    owl:SetPoint("TOP")
    local title = W.Text(left, "display", "gold", "CENTER")
    title:SetPoint("TOP", owl, "BOTTOM", 0, -4)
    title:SetText(L["Raid Roster Rules"])
    local sub = W.Text(left, "small", "success", "CENTER")
    sub:SetPoint("TOP", title, "BOTTOM", 0, -4)
    sub:SetText(L["For every member of the raid roster."])
    local rule = W.Rule(left, "success")
    rule:SetPoint("TOP", sub, "BOTTOM", 0, -10)
    rule:SetWidth(360)

    rr.accept = W.Button(left, L["I am in the raid roster: I accept these rules"], "primary", function()
        C.Accept("r")
        fillRoster()
    end)
    rr.accept:SetSize(380, 34)
    rr.accept:SetPoint("BOTTOM")
    rr.ok = W.Text(left, "heading", "success", "CENTER")
    rr.ok:SetPoint("BOTTOM", 0, 10)
    rr.ok:SetText(L["You accepted the raid roster rules."])
    local box = CreateFrame("Frame", nil, left)
    W.Box(box, "surface", "goldDeep", "md")
    box:SetPoint("TOP", rule, "BOTTOM", 0, -12)
    box:SetPoint("LEFT", 30, 0)
    box:SetPoint("RIGHT", -30, 0)
    box:SetPoint("BOTTOM", rr.accept, "TOP", 0, 14)
    rr.text = W.ScrollText(box, "reading", "CENTER")
    rr.text:SetPoint("TOPLEFT", 28, -20)
    rr.text:SetPoint("BOTTOMRIGHT", -40, 20)

    ns.Bus.On("Charter.Changed", function() if ns.Window.Current() == "raid/roster" then fillRoster() end end)
end

ns.Window.AddPage({ section = "raid", key = "roster", title = "Roster rules", order = 15,
    build = buildRoster, show = fillRoster })

----------------------------------------------------------------------
-- Raid > Raiding elsewhere
----------------------------------------------------------------------
local aw = {}
local FORM_W = 340

local function dayText(t) return (date and date("%d/%m", t)) or tostring(t) end

local function dayStart(offset)
    local t = ns.Util.Now() + offset * 86400
    if date and time then
        local d = date("*t", t)
        if type(d) == "table" then
            d.hour, d.min, d.sec = 20, 0, 0
            return time(d)
        end
    end
    return t
end

local function fillAway()
    aw.day.label:SetText(string.format(L["on %s (in %d days)"], dayText(dayStart(aw.dayN)), aw.dayN))
    aw.late:SetShown(aw.dayN < C.NOTICE_DAYS)
    local officer = C.CanEdit()
    local list = {}
    for _, n in ipairs(C.Notices()) do
        if officer or n.mine then list[#list + 1] = n end
    end
    aw.list:SetItems(list)
    aw.none:SetShown(#list == 0)
    aw.head:SetText(officer and L["Every notice (officers)"] or L["My notices"])
end

local function buildAway(page)
    aw.dayN = 7
    local form = W.Panel(page, "surfaceRaised")
    form:SetPoint("TOPLEFT", 8, -4)
    form:SetPoint("BOTTOMLEFT", 8, 8)
    form:SetWidth(FORM_W)
    local inner = FORM_W - 24
    local h = W.Text(form, "title", "gold")
    h:SetPoint("TOPLEFT", 12, -12)
    h:SetText(L["Raiding elsewhere"])
    local why = W.Text(form, "small", "inkMuted")
    why:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6)
    why:SetWidth(inner)
    why:SetWordWrap(true)
    why:SetText(L["Raiding outside the guild? You're free to. Tell an officer here at least one week before, thank you."])
    aw.raid = W.Input(form, L["Which raid (e.g. Barrow Deeps)"])
    aw.raid:SetPoint("TOPLEFT", why, "BOTTOMLEFT", 0, -12)
    aw.raid:SetWidth(inner)
    local minus = W.Button(form, "-", "ghost", function() aw.dayN = math.max(0, aw.dayN - 1); fillAway() end)
    aw.day = W.Button(form, "", "ghost", function() end)
    local plus = W.Button(form, "+", "ghost", function() aw.dayN = math.min(60, aw.dayN + 1); fillAway() end)
    minus:SetSize(34, 28)
    minus:SetPoint("TOPLEFT", aw.raid, "BOTTOMLEFT", 0, -8)
    plus:SetSize(34, 28)
    plus:SetPoint("TOPRIGHT", aw.raid, "BOTTOMRIGHT", 0, -8)
    aw.day:SetHeight(28)
    aw.day:SetPoint("LEFT", minus, "RIGHT", 6, 0)
    aw.day:SetPoint("RIGHT", plus, "LEFT", -6, 0)
    aw.late = W.Text(form, "small", "danger")
    aw.late:SetPoint("TOPLEFT", minus, "BOTTOMLEFT", 0, -6)
    aw.late:SetWidth(inner)
    aw.late:SetText(L["Less than a week: the officers will see it as late."])
    local tell = W.Button(form, L["Tell the officers"], "primary", function()
        local ok, err = C.TellAway(aw.raid:GetText(), dayStart(aw.dayN))
        if not ok then ns.Print(L[err]); return end
        aw.raid:SetText("")
        fillAway()
    end)
    tell:SetSize(inner, 32)
    tell:SetPoint("TOPLEFT", minus, "BOTTOMLEFT", 0, -30)

    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPLEFT", form, "TOPRIGHT", 16, 0)
    right:SetPoint("BOTTOMRIGHT", -8, 8)
    aw.head = W.Text(right, "heading", "gold")
    aw.head:SetPoint("TOPLEFT", 0, -8)
    aw.list = W.List(right, 44, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.name = W.Text(row, "body")
        row.name:SetPoint("TOPLEFT", 10, -6)
        row.name:SetPoint("RIGHT", -90, 0)
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", 10, 6)
        row.sub:SetPoint("RIGHT", -90, 0)
        row.cancel = W.Button(row, L["Cancel"], "ghost", function()
            if row.item and row.item.mine then C.CancelAway(row.item.n) end
        end)
        row.cancel:SetSize(76, 24)
        row.cancel:SetPoint("RIGHT", -8, 0)
    end, function(row, n)
        row.name:SetText(n.name .. "  -  " .. n.raid)
        row.sub:SetText(string.format(L["on %s, told %s"], dayText(n.when), W.Ago(n.at))
            .. (n.late and ("  " .. Theme.Hex("danger", L["LATE"])) or ""))
        row.cancel:SetShown(n.mine)
    end)
    aw.list:SetPoint("TOPLEFT", aw.head, "BOTTOMLEFT", 0, -10)
    aw.list:SetPoint("BOTTOMRIGHT")
    aw.none = W.Text(right, "body", "inkMuted", "CENTER")
    aw.none:SetPoint("CENTER", aw.list, "CENTER")
    aw.none:SetText(L["No notice."])

    ns.Bus.On("Charter.Changed", function() if ns.Window.Current() == "raid/away" then fillAway() end end)
end

ns.Window.AddPage({ section = "raid", key = "away", title = "Raiding elsewhere", order = 20,
    build = buildAway, show = fillAway })
