----------------------------------------------------------------------
-- Angry Owl Nest - PvE > Leader panel (D26, D54)
-- For the raid leader, assistants and officers. Before the pull:
--   * buffs read on every member (add-on or not), out of combat, refreshed
--     every few seconds while the page is open;
--   * durability, item level and version from members who have the add-on;
--   * the pre-pull briefing (Modules/Briefing.lua): pick a boss (or target
--     it), Ready check shows its lines on everyone's screen, Pull in 10.
--     The lines come from the boss's Encyclopedia page (officers edit it there).
-- Nothing goes to chat without a click.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local RC, BR = ns.RaidCheck, ns.Briefing

local ui = {}
local REFRESH = 5

local function yesNo(v) return v and Theme.Hex("success", L["Yes"]) or Theme.Hex("danger", L["No"]) end

local function groupChannel()
    if IsInRaid and IsInRaid() then return "RAID" end
    if GetNumGroupMembers and GetNumGroupMembers() > 0 then return "PARTY" end
end

local function bossLabel()
    local boss = BR.Current()
    if not boss then return L["Briefing: pick a boss (or target it)."], nil end
    local src = BR.Text(boss.id) and L["from the Encyclopedia"] or L["no text in the Encyclopedia yet"]
    return string.format(L["Briefing: %s (%s)"], Theme.Hex("gold", boss.name or "?"), src), boss
end

local function fill()
    local allowed = RC.IsLeader()
    ui.locked:SetShown(not allowed)
    ui.body:SetShown(allowed)
    if not allowed then return end
    local list, waiting = RC.Results()
    ui.none:SetShown(not list)
    ui.list:SetItems(list or {})
    ui.status:SetText(not list and "" or (waiting and L["Waiting for answers..."] or L["Done."]))
    ui.post:SetShown(list ~= nil)
    ui.boss:SetText((bossLabel()))
end

-- Pick the next/previous boss of the guides.
local function step(dir)
    local bosses = BR.Bosses()
    if #bosses == 0 then return end
    local cur = BR.Current()
    local idx = 0
    for i, b in ipairs(bosses) do if cur and b.id == cur.id then idx = i end end
    idx = ((idx - 1 + dir) % #bosses) + 1
    BR.Select(bosses[idx].id)
end

local function build(page)
    ui.locked = W.Text(page, "body", "inkMuted", "CENTER")
    ui.locked:SetPoint("CENTER")
    W.FitWidth(ui.locked, 460)
    ui.locked:SetWordWrap(true)
    ui.locked:SetText(
        L["Lead a group or a raid (or be an assistant) to use this panel: buffs, flasks, food, repairs, briefing and pull timer. When someone else leads, your add-on answers their checks by itself."])

    local body = CreateFrame("Frame", nil, page)
    body:SetAllPoints()
    ui.body = body

    -- Row 1: the check.
    local start = W.Button(body, L["Run the check"], "primary", function()
        local ok, err = RC.Start()
        if not ok then ui.status:SetText(Theme.Hex("danger", L[err])) end
        fill()
    end)
    start:SetWidth(170)
    start:SetPoint("TOPLEFT", 16, -10)
    ui.post = W.Button(body, L["Post what is missing in group chat"], "ghost", function()
        local text, channel = RC.Summary(), groupChannel()
        if not (text and channel) then return end
        local ok, why = ns.Chat(text, channel)
        if not ok then ui.status:SetText(Theme.Hex("danger", L[why])) end
    end)
    ui.post:SetWidth(260)
    ui.post:SetPoint("LEFT", start, "RIGHT", 8, 0)
    ui.status = W.Text(body, "small", "inkMuted")
    ui.status:SetPoint("LEFT", ui.post, "RIGHT", 12, 0)

    -- Row 2: the briefing.
    local prev = W.Button(body, "<", "ghost", function() step(-1) end)
    prev:SetWidth(28)
    prev:SetPoint("TOPLEFT", 16, -44)
    local nxt = W.Button(body, ">", "ghost", function() step(1) end)
    nxt:SetWidth(28)
    nxt:SetPoint("LEFT", prev, "RIGHT", 4, 0)
    ui.boss = W.Text(body, "body", "ink")
    ui.boss:SetPoint("LEFT", nxt, "RIGHT", 10, 0)
    ui.boss:SetWidth(360)
    local ready = W.Button(body, L["Ready check"], "primary", function()
        if not BR.ReadyCheck() then ui.status:SetText(Theme.Hex("danger", L["Ready check not available."])) end
    end)
    ready:SetWidth(120)
    ready:SetPoint("TOPLEFT", 16, -74)
    local pull = W.Button(body, L["Pull in 10"], "ghost", function()
        if not BR.Pull(BR.PULL) then ui.status:SetText(Theme.Hex("danger", L["Pull timer not available."])) end
    end)
    pull:SetWidth(110)
    pull:SetPoint("LEFT", ready, "RIGHT", 8, 0)
    local postBrief = W.Button(body, L["Post briefing in group chat"], "ghost", function()
        local boss, channel = BR.Current(), groupChannel()
        local lines = boss and BR.Text(boss.id)
        if not (lines and channel) then return end
        local ok, why = ns.Chat("[Angry Owl] " .. (boss.name or ""), channel)
        if not ok then ui.status:SetText(Theme.Hex("danger", L[why])); return end
        for _, line in ipairs(lines) do ns.Chat(line, channel) end
    end)
    postBrief:SetWidth(220)
    postBrief:SetPoint("LEFT", pull, "RIGHT", 8, 0)

    -- The table.
    local head = CreateFrame("Frame", nil, body)
    head:SetPoint("TOPLEFT", 16, -110)
    head:SetPoint("RIGHT", -16, 0)
    head:SetHeight(18)
    local cols = { { L["PLAYER"], 0 }, { L["ADD-ON"], 190 }, { L["DURABILITY"], 270 }, { L["FLASK"], 360 },
        { L["FOOD"], 420 }, { L["ITEM LEVEL"], 480 }, { L["MISSING BUFFS"], 570 } }
    for _, c in ipairs(cols) do
        local t = W.Text(head, "label", "inkMuted")
        t:SetPoint("LEFT", c[2], 0)
        t:SetText(c[1])
    end
    local ui_listCard = W.Card(body)          -- the list sits in a card (docs/UI.md 5)
    ui.list = W.List(ui_listCard, 26, function(row)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", 0, 0)
        row.name:SetWidth(180)
        row.addon = W.Text(row, "small")
        row.addon:SetPoint("LEFT", 190, 0)
        row.dur = W.Text(row, "body")
        row.dur:SetPoint("LEFT", 270, 0)
        row.flask = W.Text(row, "small")
        row.flask:SetPoint("LEFT", 360, 0)
        row.fed = W.Text(row, "small")
        row.fed:SetPoint("LEFT", 420, 0)
        row.il = W.Text(row, "body", "inkMuted")
        row.il:SetPoint("LEFT", 480, 0)
        row.buffs = W.Text(row, "small")
        row.buffs:SetPoint("LEFT", 570, 0)
        row.buffs:SetPoint("RIGHT", 0, 0)
    end, function(row, r)
        row.name:SetText(Theme.ClassText(r.class, r.name))
        local dash = Theme.Hex("muted", "-")
        if r.answered then
            row.addon:SetText(Theme.Hex("success", r.version or "?"))
            local low = (r.durability or 100) < RC.LOW_DURABILITY
            row.dur:SetText(Theme.Hex(low and "danger" or "ink", (r.durability or "?") .. " %"))
            row.il:SetText(r.il and tostring(r.il) or "-")
        else
            row.addon:SetText(Theme.Hex("muted", r.member and L["no answer"] or L["not in the guild"]))
            row.dur:SetText(dash)
            row.il:SetText(dash)
        end
        local known = r.answered or r.scanned
        row.flask:SetText(known and yesNo(r.flask) or dash)
        row.fed:SetText(known and yesNo(r.fed) or dash)
        if not r.scanned then row.buffs:SetText(dash)
        elseif #(r.missing or {}) == 0 then row.buffs:SetText(Theme.Hex("success", L["All"]))
        else row.buffs:SetText(Theme.Hex("danger", table.concat(r.missing, ", "))) end
    end)
    ui_listCard:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -4)
    ui_listCard:SetPoint("BOTTOMRIGHT", -16, 12)
    ui.list:SetPoint("TOPLEFT", 8, -8)
    ui.list:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.none = W.Text(body, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("TOP", head, "BOTTOM", 0, -40)
    W.FitWidth(ui.none, 460)
    ui.none:SetWordWrap(true)
    ui.none:SetText(L["Out of combat: run the check. Buffs, flask and food are read on everyone; members with the add-on also send durability and item level."])
end

local function isOpen() return ns.Window.Current and ns.Window.Current() == "guild/check" end

-- While the page is open: read buffs again every few seconds (out of combat).
local ticking = false
local function tick()
    if not isOpen() then ticking = false; return end
    RC.Rescan()
    ns.After(REFRESH, tick)
end

ns.Window.AddPage({ section = "guild", key = "check", title = "Leader panel", order = 20, group = "Raid leading", build = build,
    -- Every member sees it (D87, Kawa: any member may host a raid); the
    -- buttons wake up when they lead or assist.
    show = function()
        fill()
        if not ticking then ticking = true; ns.After(REFRESH, tick) end
    end })
ns.Bus.On("RaidCheck.Changed", function() if isOpen() then ns.Window.Redraw() end end)
ns.Bus.On("Briefing.Changed", function() if isOpen() then ns.Window.Redraw() end end)

----------------------------------------------------------------------
-- The briefing card, on every member's screen (Briefing.Show)
----------------------------------------------------------------------
local card
local CARD_SHOW = 15

local function buildCard()
    local f = CreateFrame("Button", nil, UIParent)
    f:SetSize(460, 120)
    f:SetPoint("TOP", 0, -120)
    f:SetFrameStrata("DIALOG")
    W.Box(f, "surface", "gold", "md")
    f.title = W.Text(f, "title", "gold")
    f.title:SetPoint("TOPLEFT", 16, -12)
    f.title:SetPoint("RIGHT", -16, 0)
    f.text = W.Text(f, "body", "ink")
    f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -8)
    f.text:SetPoint("RIGHT", -16, 0)
    f.text:SetWordWrap(true)
    f.text:SetJustifyV("TOP")
    f:SetScript("OnClick", function(self) self:Hide() end)
    f:Hide()
    return f
end

ns.Bus.On("Briefing.Show", function(_, name, lines)
    card = card or buildCard()
    card.title:SetText(string.format(L["Before the pull: %s"], name or "?"))
    card.text:SetText(table.concat(lines or {}, "\n"))
    card:SetHeight(56 + 18 * #(lines or {}))
    card:Show()
    card.shownAt = (GetTime and GetTime()) or 0
    local at = card.shownAt
    ns.After(CARD_SHOW, function() if card and card.shownAt == at then card:Hide() end end)
end)
