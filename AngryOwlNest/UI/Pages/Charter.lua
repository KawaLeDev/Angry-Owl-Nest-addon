----------------------------------------------------------------------
-- Angry Owl Nest - Guild > Charter
-- Left: the guild rules and the raid roster rules, each with its "I accept"
-- button. Right: "I raid elsewhere" (tell the officers, a week ahead), the
-- notices; officers also see who has not accepted yet and can edit the text.
-- The window opens here until the guild rules are accepted (UI/Window.lua).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local C = ns.Charter

local SIDE_W = 340
local INNER = SIDE_W - 24
local ui = {}
local st = { edit = false, day = 7 }

local function dayText(t)
    return (date and date("%d/%m", t)) or tostring(t)
end

local function dayStart(offset)
    local now = ns.Util.Now()
    local t = now + offset * 86400
    if date and time then
        local d = date("*t", t)
        if type(d) == "table" then
            d.hour, d.min, d.sec = 20, 0, 0
            return time(d)
        end
    end
    return t
end

local function fill()
    local t = C.Get()
    local officer = C.CanEdit()
    ui.read:SetShown(not st.edit)
    ui.editor:SetShown(st.edit)
    ui.guild:SetText(t.g)
    ui.raid:SetText(t.r)
    local g, r = C.Accepted("g"), C.Accepted("r")
    ui.acceptG:SetShown(not g)
    ui.okG:SetShown(g)
    ui.acceptR:SetShown(not r)
    ui.okR:SetShown(r)
    ui.banner:SetShown(not g)
    ui.edit:SetShown(officer)
    -- Right side
    ui.day.label:SetText(string.format(L["on %s (in %d days)"], dayText(dayStart(st.day)), st.day))
    ui.late:SetShown(st.day < C.NOTICE_DAYS)
    local list = {}
    for _, n in ipairs(C.Notices()) do
        if officer or n.mine then list[#list + 1] = n end
    end
    ui.notices:SetItems(list)
    ui.noNotice:SetShown(#list == 0)
    ui.signHead:SetShown(officer)
    ui.signs:SetShown(officer)
    if officer then
        local missing, total = {}, 0
        for _, s in ipairs(C.Signatures()) do
            total = total + 1
            if not s.g then missing[#missing + 1] = s.name end
        end
        ui.signs:SetText(#missing == 0 and Theme.Hex("success", L["Everyone has accepted the guild rules."])
            or (string.format(L["%d of %d have not accepted yet:"], #missing, total) .. "\n"
                .. Theme.Hex("muted", table.concat(missing, ", "))))
    end
end

local function build(page)
    -- Read
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -4)
    left:SetPoint("BOTTOMRIGHT", -(SIDE_W + 20), 8)
    ui.read = left
    ui.banner = W.Text(left, "heading", "ember")
    ui.banner:SetPoint("TOPLEFT")
    ui.banner:SetPoint("RIGHT")
    ui.banner:SetText(L["Read the guild rules and accept them to use the add-on."])
    ui.guild = W.ScrollText(left, "body")
    ui.guild:SetPoint("TOPLEFT", 0, -24)
    ui.guild:SetPoint("RIGHT", -22, 0)
    ui.guild:SetPoint("BOTTOM", left, "CENTER", 0, 30)
    ui.acceptG = W.Button(left, L["I have read and accept the guild rules"], "primary", function()
        C.Accept("g")
        fill()
    end)
    ui.acceptG:SetPoint("TOPLEFT", ui.guild, "BOTTOMLEFT", 0, -6)
    ui.acceptG:SetSize(320, 28)
    ui.okG = W.Text(left, "small", "success")
    ui.okG:SetPoint("TOPLEFT", ui.guild, "BOTTOMLEFT", 0, -12)
    ui.okG:SetText(L["You accepted the guild rules."])
    ui.raid = W.ScrollText(left, "body")
    ui.raid:SetPoint("TOPLEFT", ui.acceptG, "BOTTOMLEFT", 0, -14)
    ui.raid:SetPoint("RIGHT", -22, 0)
    ui.raid:SetPoint("BOTTOM", 0, 40)
    ui.acceptR = W.Button(left, L["I am in the raid roster: I accept these rules"], "ghost", function()
        C.Accept("r")
        fill()
    end)
    ui.acceptR:SetPoint("BOTTOMLEFT")
    ui.acceptR:SetSize(320, 28)
    ui.okR = W.Text(left, "small", "success")
    ui.okR:SetPoint("BOTTOMLEFT", 0, 8)
    ui.okR:SetText(L["You accepted the raid roster rules."])
    ui.edit = W.Button(left, L["Edit the charter"], "ghost", function()
        local t = C.Get()
        ui.editG:SetText(t.g)
        ui.editR:SetText(t.r)
        st.edit = true
        fill()
    end)
    ui.edit:SetSize(160, 28)
    ui.edit:SetPoint("BOTTOMRIGHT", -22, 0)

    -- Edit (officers)
    local e = CreateFrame("Frame", nil, page)
    e:SetAllPoints(left)
    e:Hide()
    ui.editor = e
    local lg = W.Text(e, "label", "inkMuted")
    lg:SetPoint("TOPLEFT")
    lg:SetText(L["GUILD RULES (everyone)"])
    ui.editG = W.TextArea(e, C.TEXT_MAX)
    ui.editG:SetPoint("TOPLEFT", lg, "BOTTOMLEFT", 0, -4)
    ui.editG:SetPoint("RIGHT")
    ui.editG:SetPoint("BOTTOM", e, "CENTER", 0, 10)
    local lr = W.Text(e, "label", "inkMuted")
    lr:SetPoint("TOPLEFT", ui.editG, "BOTTOMLEFT", 0, -10)
    lr:SetText(L["RAID ROSTER RULES (raiders)"])
    local cancel = W.Button(e, L["Cancel"], "ghost", function() st.edit = false; fill() end)
    local save = W.Button(e, L["Save: everyone accepts again"], "primary", function()
        local ok, err = C.Save(ui.editG:GetText(), ui.editR:GetText())
        if not ok then ns.Print(L[err]); return end
        st.edit = false
        fill()
    end)
    W.Row({ cancel, save }, 420, 30, 8, function(b) b:SetPoint("BOTTOMLEFT") end)
    ui.editR = W.TextArea(e, C.TEXT_MAX)
    ui.editR:SetPoint("TOPLEFT", lr, "BOTTOMLEFT", 0, -4)
    ui.editR:SetPoint("RIGHT")
    ui.editR:SetPoint("BOTTOM", cancel, "TOP", 0, 10)

    -- Right: raiding elsewhere, and (officers) who accepted
    local panel = W.Panel(page, "surfaceRaised")
    panel:SetPoint("TOPRIGHT", -8, -4)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    panel:SetWidth(SIDE_W)
    local h = W.Text(panel, "title", "gold")
    h:SetPoint("TOPLEFT", 12, -12)
    h:SetText(L["I raid elsewhere"])
    local why = W.Text(panel, "small", "inkMuted")
    why:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -4)
    why:SetWidth(INNER)
    why:SetWordWrap(true)
    why:SetText(L["Using your lockout outside the guild? Tell the officers at least a week before."])
    ui.raidName = W.Input(panel, L["Which raid (e.g. Barrow Deeps)"])
    ui.raidName:SetPoint("TOPLEFT", why, "BOTTOMLEFT", 0, -8)
    ui.raidName:SetWidth(INNER)
    local minus = W.Button(panel, "-", "ghost", function() st.day = math.max(0, st.day - 1); fill() end)
    ui.day = W.Button(panel, "", "ghost", function() end)
    local plus = W.Button(panel, "+", "ghost", function() st.day = math.min(60, st.day + 1); fill() end)
    minus:SetSize(30, 26)
    minus:SetPoint("TOPLEFT", ui.raidName, "BOTTOMLEFT", 0, -6)
    plus:SetSize(30, 26)
    plus:SetPoint("TOPRIGHT", ui.raidName, "BOTTOMRIGHT", 0, -6)
    ui.day:SetPoint("LEFT", minus, "RIGHT", 6, 0)
    ui.day:SetPoint("RIGHT", plus, "LEFT", -6, 0)
    ui.day:SetHeight(26)
    ui.late = W.Text(panel, "small", "danger")
    ui.late:SetPoint("TOPLEFT", minus, "BOTTOMLEFT", 0, -4)
    ui.late:SetText(L["Less than a week: the officers will see it as late."])
    local tell = W.Button(panel, L["Tell the officers"], "primary", function()
        local ok, err = C.TellAway(ui.raidName:GetText(), dayStart(st.day))
        if not ok then ns.Print(L[err]); return end
        ui.raidName:SetText("")
        fill()
    end)
    tell:SetSize(INNER, 28)
    tell:SetPoint("TOPLEFT", minus, "BOTTOMLEFT", 0, -22)
    ui.notices = W.List(panel, 40, function(row)
        row.name = W.Text(row, "body")
        row.name:SetPoint("TOPLEFT", 0, -4)
        row.name:SetPoint("RIGHT", -70, 0)
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", 0, 4)
        row.sub:SetPoint("RIGHT", -70, 0)
        row.cancel = W.Button(row, L["Cancel"], "ghost", function()
            if row.item and row.item.mine then C.CancelAway(row.item.n) end
        end)
        row.cancel:SetSize(64, 22)
        row.cancel:SetPoint("RIGHT")
    end, function(row, n)
        row.name:SetText(n.name .. "  -  " .. n.raid)
        row.sub:SetText(string.format(L["on %s, told %s"], dayText(n.when), W.Ago(n.at))
            .. (n.late and ("  " .. Theme.Hex("danger", L["LATE"])) or ""))
        row.cancel:SetShown(n.mine)
    end)
    ui.notices:SetPoint("TOPLEFT", tell, "BOTTOMLEFT", 0, -10)
    ui.notices:SetPoint("RIGHT", -12, 0)
    ui.notices:SetHeight(140)
    ui.noNotice = W.Text(panel, "small", "inkMuted")
    ui.noNotice:SetPoint("TOPLEFT", tell, "BOTTOMLEFT", 0, -12)
    ui.noNotice:SetText(L["No notice."])
    ui.signHead = W.Text(panel, "heading", "gold")
    ui.signHead:SetPoint("TOPLEFT", ui.notices, "BOTTOMLEFT", 0, -10)
    ui.signHead:SetText(L["Who accepted (officers)"])
    ui.signs = W.ScrollText(panel, "small")
    ui.signs:SetPoint("TOPLEFT", ui.signHead, "BOTTOMLEFT", 0, -4)
    ui.signs:SetPoint("BOTTOMRIGHT", -30, 12)

    ns.Bus.On("Charter.Changed", function() if ns.Window.Current() == "guild/charter" and not st.edit then fill() end end)
end

ns.Window.AddPage({ section = "guild", key = "charter", title = "Charter", order = 11, build = build, show = fill })
