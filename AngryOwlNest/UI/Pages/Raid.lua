----------------------------------------------------------------------
-- Angry Owl Nest - Raid > Check
-- Before the pull: who has the add-on, durability, flask, food, item level.
-- Each member's add-on reports its own state (Modules/RaidCheck.lua). One
-- click posts what is missing in the group or raid chat.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local RC = ns.RaidCheck

local ui = {}

local function yesNo(v) return v and Theme.Hex("success", L["Yes"]) or Theme.Hex("danger", L["No"]) end

local function fill()
    local list, waiting = RC.Results()
    ui.none:SetShown(not list)
    ui.list:SetItems(list or {})
    ui.status:SetText(not list and "" or (waiting and L["Waiting for answers..."] or L["Done."]))
    ui.post:SetShown(list ~= nil)
end

local function build(page)
    local start = W.Button(page, L["Run the check"], "primary", function()
        local ok, err = RC.Start()
        if not ok then ui.status:SetText(Theme.Hex("danger", L[err])) end
        fill()
    end)
    start:SetWidth(190)
    start:SetPoint("TOPLEFT", 16, -10)
    ui.post = W.Button(page, L["Post what is missing in group chat"], "ghost", function()
        local text = RC.Summary()
        if not (text and SendChatMessage) then return end
        local channel = (IsInRaid and IsInRaid()) and "RAID" or ((GetNumGroupMembers and GetNumGroupMembers() > 0) and "PARTY")
        if channel then pcall(SendChatMessage, text, channel) end
    end)
    ui.post:SetWidth(270)
    ui.post:SetPoint("LEFT", start, "RIGHT", 8, 0)
    ui.status = W.Text(page, "small", "inkMuted")
    ui.status:SetPoint("LEFT", ui.post, "RIGHT", 12, 0)

    local head = CreateFrame("Frame", nil, page)
    head:SetPoint("TOPLEFT", 16, -46)
    head:SetPoint("RIGHT", -16, 0)
    head:SetHeight(18)
    local cols = { { L["PLAYER"], 0 }, { L["ADD-ON"], 230 }, { L["DURABILITY"], 330 }, { L["FLASK"], 430 },
        { L["FOOD"], 500 }, { L["ITEM LEVEL"], 570 } }
    for _, c in ipairs(cols) do
        local t = W.Text(head, "label", "inkMuted")
        t:SetPoint("LEFT", c[2], 0)
        t:SetText(c[1])
    end
    ui.list = W.List(page, 26, function(row)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", 0, 0)
        row.name:SetWidth(220)
        row.addon = W.Text(row, "small")
        row.addon:SetPoint("LEFT", 230, 0)
        row.dur = W.Text(row, "body")
        row.dur:SetPoint("LEFT", 330, 0)
        row.flask = W.Text(row, "small")
        row.flask:SetPoint("LEFT", 430, 0)
        row.fed = W.Text(row, "small")
        row.fed:SetPoint("LEFT", 500, 0)
        row.il = W.Text(row, "body", "inkMuted")
        row.il:SetPoint("LEFT", 570, 0)
    end, function(row, r)
        row.name:SetText(Theme.ClassText(r.class, r.name))
        if not r.answered then
            row.addon:SetText(Theme.Hex("muted", r.member and L["no answer"] or L["not in the guild"]))
            for _, f in ipairs({ row.dur, row.flask, row.fed, row.il }) do f:SetText(Theme.Hex("muted", "-")) end
            return
        end
        row.addon:SetText(Theme.Hex("success", r.version or "?"))
        local low = (r.durability or 100) < RC.LOW_DURABILITY
        row.dur:SetText(Theme.Hex(low and "danger" or "ink", (r.durability or "?") .. " %"))
        row.flask:SetText(yesNo(r.flask))
        row.fed:SetText(yesNo(r.fed))
        row.il:SetText(r.il and tostring(r.il) or "-")
    end)
    ui.list:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -4)
    ui.list:SetPoint("BOTTOMRIGHT", -16, 12)
    ui.none = W.Text(page, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("CENTER")
    ui.none:SetWidth(460)
    ui.none:SetWordWrap(true)
    ui.none:SetText(L["Before the pull, out of combat: run the check. Every member with the add-on answers with their durability, flask, food and item level."])
end

ns.Window.AddPage({ section = "raid", key = "check", title = "Pre-raid check", order = 10, build = build, show = fill })
ns.Bus.On("RaidCheck.Changed", function()
    if ns.Window.Current and ns.Window.Current() == "raid/check" then ns.Window.Redraw() end
end)
