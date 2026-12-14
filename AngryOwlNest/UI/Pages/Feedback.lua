----------------------------------------------------------------------
-- Angry Owl Nest - Settings > Feedback (D47)
-- Left: write an idea or a problem, send it to the officers; my last ideas.
-- Right (officers): every idea from the guild, newest first.
-- The header's "Feedback" button opens this page.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local F = ns.Feedback
local ui = {}
local SIDE_W = 420

local function line(e, who)
    local when = ns.Util.Day(e.at, true)
    return Theme.Hex("muted", when) .. (who and ("  " .. Theme.ClassText(e.class, e.name)) or "") .. "\n" .. e.text
end

local function fill()
    local mine = {}
    for _, e in ipairs(F.Mine()) do mine[#mine + 1] = line(e) end
    ui.mine:SetText(#mine > 0 and table.concat(mine, "\n\n") or Theme.Hex("muted", L["Nothing sent yet."]))
    local officer = F.CanRead()
    ui.side:SetShown(officer)
    if officer then
        local all = {}
        for _, e in ipairs(F.All()) do all[#all + 1] = line(e, true) end
        ui.count:SetText(string.format(L["%d ideas in the last 3 months"], #all))
        ui.all:SetText(#all > 0 and table.concat(all, "\n\n") or Theme.Hex("muted", L["No ideas yet."]))
    end
end

local function build(page)
    ui.side = W.Panel(page, "surfaceRaised")
    ui.side:SetPoint("TOPRIGHT", -8, -8)
    ui.side:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.side:SetWidth(SIDE_W)
    local h2 = W.Text(ui.side, "heading", "gold")
    h2:SetPoint("TOPLEFT", 14, -14)
    h2:SetText(L["Ideas from the guild (officers)"])
    ui.count = W.Text(ui.side, "small", "goldPale")
    ui.count:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -4)
    ui.all = W.ScrollText(ui.side, "body")
    ui.all:SetPoint("TOPLEFT", ui.count, "BOTTOMLEFT", 0, -10)
    ui.all:SetPoint("BOTTOMRIGHT", -30, 14)

    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 24, -16)
    left:SetPoint("BOTTOMRIGHT", ui.side, "BOTTOMLEFT", -24, 8)
    local title = W.Text(left, "title", "gold")
    title:SetPoint("TOPLEFT")
    title:SetText(L["Ideas and problems"])
    local intro = W.Text(left, "body", "inkMuted")
    intro:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    intro:SetPoint("RIGHT")
    intro:SetWordWrap(true)
    intro:SetJustifyV("TOP")
    intro:SetHeight(48)
    intro:SetText(L["Something missing, confusing or broken in the add-on? Tell the officers here. They read every idea; the guild's add-on channel carries it, like everything the add-on shares."])
    ui.box = W.TextArea(left, F.TEXT_MAX)
    ui.box:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -10)
    ui.box:SetPoint("RIGHT")
    ui.box:SetHeight(110)
    ui.send = W.Button(left, L["Send to the officers"], "primary", function()
        local ok, err = F.Send(ui.box:GetText())
        if ok then
            ui.box:SetText("")
            ui.status:SetText(Theme.Hex("success", L["Sent. Thank you!"]))
        else
            ui.status:SetText(Theme.Hex("danger", L[err]))
        end
        fill()
    end)
    ui.send:SetSize(200, 30)
    ui.send:SetPoint("TOPLEFT", ui.box, "BOTTOMLEFT", 0, -10)
    ui.status = W.Text(left, "body")
    ui.status:SetPoint("LEFT", ui.send, "RIGHT", 12, 0)
    local h = W.Text(left, "heading", "gold")
    h:SetPoint("TOPLEFT", ui.send, "BOTTOMLEFT", 0, -24)
    h:SetText(L["My last ideas"])
    ui.mine = W.ScrollText(left, "body")
    ui.mine:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8)
    ui.mine:SetPoint("BOTTOMRIGHT", -24, 0)
    ns.Bus.On("Feedback.Changed", function()
        if ns.Window.Current() == "character/feedback" then fill() end
    end)
end

ns.Window.AddPage({ section = "character", key = "feedback", title = "Feedback", order = 50, inColumn = false,  -- header button (D87)
    build = build,
    show = function() ui.status:SetText(""); fill() end })
