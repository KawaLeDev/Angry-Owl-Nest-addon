----------------------------------------------------------------------
-- Angry Owl Nest - Officers > Early sign-up (D138, Kawa 2026-12-24)
--   EARLY SIGN-UP BONUS  on or off, and the steps: days before the event, bonus
--   WHAT COUNTS          which events, which rolls, friends of the guild or not
--   SIGN-UP RECORD       per player: signed up, early, withdrew, did not come
-- Nothing applies before Save, in the bar that never scrolls. The rules and the
-- counting are in Modules/EarlyBonus.lua.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local EB, GR = ns.EarlyBonus, ns.GuideReader

local PAD, STEP_H = 12, 32
local LIST_ROW, LIST_MIN, LIST_MAX = 26, 3, 12
local KIND = { raid = "Raids", dungeon = "Dungeons", farm = "Farm runs" }
local ROLL = { sr = "Soft reserve rolls", ms = "Main spec rolls", os = "Off spec and free rolls" }
local ui = {}
local draft                        -- what the officer changed, not saved yet; nil = as saved

local function toSet(list)
    local set = {}
    for _, k in ipairs(list) do set[k] = true end
    return set
end
local function toList(set, order)
    local out = {}
    for _, k in ipairs(order) do if set[k] then out[#out + 1] = k end end
    return out
end

local function saved()
    local c = EB.Get()
    return { on = c.on, t = ns.Util.Copy(c.t), nr = toSet(c.nr), nk = toSet(c.nk), nf = c.nf }
end
local function shown() return draft or saved() end
local function sig(c)
    local parts = { tostring(c.on), tostring(c.nf), table.concat(toList(c.nr, EB.ROLLS), ","), table.concat(toList(c.nk, EB.KINDS), ",") }
    for _, x in ipairs(EB.CleanTiers(c.t)) do parts[#parts + 1] = x.d .. ":" .. x.b end
    return table.concat(parts, "|")
end
local function dirty() return draft ~= nil and sig(draft) ~= sig(saved()) end

local function fill()
    if not ui.stack then return end
    local c = shown()
    ui.on.label:SetText(W.Tick(c.on, L["Give the bonus"]))
    for i, row in ipairs(ui.steps) do
        local x = c.t[i]
        for _, f in ipairs(row.parts) do f:SetShown(x ~= nil) end
        if x then
            row.days.value:SetText(x.d)
            row.bonus.value:SetText("+" .. x.b)
        end
    end
    ui.add:SetDisabled(#c.t >= EB.MAX_TIERS)
    ui.add:ClearAllPoints()
    ui.add:SetPoint("TOPLEFT", PAD, -98 - #c.t * STEP_H)
    local clean = EB.CleanTiers(c.t)
    ui.hint:ClearAllPoints()
    ui.hint:SetPoint("TOPLEFT", ui.add, "BOTTOMLEFT", 0, -10)
    ui.hint:SetPoint("RIGHT", -PAD, 0)
    ui.hint:SetText(clean[1] and string.format(
        L["Signed up later: no bonus. To give everyone a chance at +%d, post the event more than %d days ahead."], clean[1].b, clean[1].d)
        or L["No step: nobody gets a bonus."])
    for _, b in ipairs(ui.ticks) do
        local on = not c.nf
        if b.kind then on = not c.nk[b.kind] elseif b.roll then on = not c.nr[b.roll] end
        b.label:SetText(W.Tick(on, b.words))
    end
    local rec = EB.Record()
    ui.none:SetShown(#rec == 0)
    local s = ui.stack
    local w = math.max(200, (s:GetWidth() or 0) - 22) - 2 * PAD
    s:Begin()
    s:Place(ui.rules, 98 + #c.t * STEP_H + 24 + 52)
    local lines = W.Wrap(ui.ticks, w, 8, function(f) f:SetPoint("TOPLEFT", PAD, -62) end) or 1
    s:Place(ui.what, 62 + lines * 32 + 6)
    s:Place(ui.who, 64 + math.max(LIST_MIN, math.min(LIST_MAX, #rec)) * LIST_ROW + 10)
    s:Finish(true)
    ui.list:SetItems(rec)
    local on = dirty()
    ui.save:SetDisabled(not on)
    ui.state:SetText(on and Theme.Hex("goldBright", L["Not saved yet: click Save for the guild."])
        or Theme.Hex(c.on and "success" or "muted", c.on and L["The bonus is on."] or L["The bonus is off: members see nothing about it."]))
end

-- Change the draft, then show it.
local function change(fn)
    draft = draft or saved()
    fn(draft)
    if not dirty() and #EB.CleanTiers(draft.t) == #draft.t then draft = nil end
    fill()
end

local function save(self)
    if not dirty() then return end
    local ok, err = EB.Save({ on = draft.on, t = draft.t, nr = toList(draft.nr, EB.ROLLS), nk = toList(draft.nk, EB.KINDS), nf = draft.nf })
    if not ok then return ui.state:SetText(Theme.Hex("danger", L[err])) end
    draft = nil
    fill()
    self:Confirm()
end

local STATE = { came = { "success", "came" }, absent = { "danger", "did not come" }, left = { "goldBright", "withdrew" },
    reserve = { "muted", "in reserve" }, unknown = { "muted", "not checked" } }
local function tip(row)
    local r = row.item
    if not r then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(r.name)
    for i, x in ipairs(r.list) do
        if i > 12 then break end
        local st = STATE[x.state]
        GameTooltip:AddLine(string.format("%s  %s  %s", Theme.Hex("muted", ns.Util.Day(x.at)), x.title, Theme.Hex(st[1], L[st[2]])))
        if x.days then
            GameTooltip:AddLine(Theme.Hex("muted", string.format(L["      signed up %d days before"], x.days)))
        end
    end
    GameTooltip:Show()
end

local function build(page)
    local bar = W.ActionBar(page, L["Save for the guild"], save)
    bar:SetPoint("BOTTOMLEFT", 0, 8)
    bar:SetPoint("BOTTOMRIGHT", -26, 8)
    ui.save, ui.state = bar.save, bar.state
    local s = GR.Stack(page)
    s:SetPoint("TOPLEFT", 0, 0)
    s:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 22, 8)
    ui.stack = s

    local c = W.IconCard(s, "INV_Misc_PocketWatch_02", L["EARLY SIGN-UP BONUS"])
    ui.rules = c
    ui.on = W.Button(c, "", "ghost", function() change(function(d) d.on = not d.on end) end)
    ui.on:SetSize(180, 26)
    ui.on:SetPoint("TOPLEFT", PAD, -38)
    ui.on.tooltip = L["Off: sign-up dates are still recorded, nobody gets a bonus."]
    local t = W.Text(c, "body", "inkMuted")
    t:SetPoint("LEFT", ui.on, "RIGHT", 10, 0)
    t:SetPoint("RIGHT", -PAD, 0)
    t:SetWordWrap(false)
    t:SetText(L["Added to the item rolls read by Master loot."])
    local h = W.Text(c, "body", "ink")
    h:SetPoint("TOPLEFT", PAD, -74)
    h:SetText(L["Answered \"I'm in\" at least:"])
    ui.steps = {}
    for i = 1, EB.MAX_TIERS do
        local function turn(field, max)
            return function(dir)
                change(function(d) d.t[i][field] = math.max(1, math.min(max, d.t[i][field] + dir)) end)
            end
        end
        local row = { days = W.Stepper(c, turn("d", EB.MAX_DAYS)), bonus = W.Stepper(c, turn("b", EB.MAX_BONUS)) }
        row.days.minus:SetPoint("TOPLEFT", PAD, -96 - (i - 1) * STEP_H)
        local words = W.Text(c, "body", "ink")
        words:SetPoint("LEFT", row.days.plus, "RIGHT", 10, 0)
        words:SetWidth(120)
        words:SetText(L["days before:"])
        row.bonus.minus:SetPoint("LEFT", words, "RIGHT", 6, 0)
        local del = W.Button(c, L["Remove"], "ghost", function() change(function(d) table.remove(d.t, i) end) end)
        del:SetSize(90, 24)
        del:SetPoint("LEFT", row.bonus.plus, "RIGHT", 16, 0)
        row.parts = { row.days.minus, row.days.value, row.days.plus, words, row.bonus.minus, row.bonus.value, row.bonus.plus, del }
        ui.steps[i] = row
    end
    ui.add = W.Button(c, L["Add a step"], "ghost", function()
        change(function(d)
            local used, days = {}, 1
            for _, x in ipairs(d.t) do used[x.d] = true end
            while used[days] do days = days + 1 end
            d.t[#d.t + 1] = { d = days, b = 1 }
        end)
    end)
    ui.add:SetSize(120, 24)
    ui.hint = W.Text(c, "small", "inkMuted")
    ui.hint:SetWordWrap(true)

    local wc = W.IconCard(s, "INV_Misc_Dice_01", L["WHAT COUNTS"])
    ui.what = wc
    local wt = W.Text(wc, "body", "ink")
    wt:SetPoint("TOPLEFT", PAD, -38)
    wt:SetText(L["The bonus counts for:"])
    ui.ticks = {}
    local function tick(field, key, words)
        local b = W.Button(wc, "", "ghost", function()
            change(function(d)
                if field == "nf" then d.nf = not d.nf else d[field][key] = not d[field][key] or nil end
            end)
        end)
        b:SetSize(204, 24)
        b.words = words
        if field == "nk" then b.kind = key elseif field == "nr" then b.roll = key end
        ui.ticks[#ui.ticks + 1] = b
    end
    for _, k in ipairs(EB.KINDS) do tick("nk", k, L[KIND[k]]) end
    for _, k in ipairs(EB.ROLLS) do tick("nr", k, L[ROLL[k]]) end
    tick("nf", nil, L["Friends of the guild"])

    local lc = W.IconCard(s, "INV_Misc_Note_01", L["SIGN-UP RECORD"])
    ui.who = lc
    local sum = W.Text(lc, "small", "inkMuted")
    sum:SetPoint("TOPLEFT", PAD, -36)
    sum:SetPoint("RIGHT", -PAD, 0)
    sum:SetWordWrap(false)
    sum:SetText(string.format(L["The last %d days, officers only. Written by itself during each event. Hover a player for the details."], EB.DAYS))
    ui.list = W.List(lc, LIST_ROW, function(row)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("LEFT", 4, 0)
        local right
        row.cols = {}
        for i, w in ipairs({ 130, 110, 100, 110 }) do
            local x = W.Text(row, "body", "ink", "RIGHT")
            x:SetWidth(w)
            if right then x:SetPoint("RIGHT", right, "LEFT", -8, 0) else x:SetPoint("RIGHT", -10, 0) end
            row.cols[i], right = x, x
        end
        row.name:SetPoint("RIGHT", right, "LEFT", -8, 0)
        row.name:SetWordWrap(false)
        row:SetScript("OnEnter", tip)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end, function(row, r)
        row.name:SetText(Theme.ClassText(r.class, r.name) .. (r.guest and Theme.Hex("muted", "  " .. L["(friend)"]) or ""))
        local function put(i, n, text, color) row.cols[i]:SetText(Theme.Hex(n > 0 and color or "muted", string.format(text, n))) end
        put(4, r.n, L["%d signed up"], "goldPale")
        put(3, r.early, L["%d early"], "success")
        put(2, r.left, L["%d withdrew"], "goldBright")
        put(1, r.absent, L["%d did not come"], "danger")
    end)
    ui.list:SetPoint("TOPLEFT", PAD, -56)
    ui.list:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.none = W.Text(lc, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("CENTER", ui.list, "CENTER")
    W.FitWidth(ui.none, 420)
    ui.none:SetWordWrap(true)
    ui.none:SetText(L["Nothing yet. An event is recorded about 30 minutes after it starts, when an officer is online."])
    local function redraw()
        if ns.Window.Current() == "officers/early" and page:IsVisible() then ns.Coalesce("early.officers", 0.3, fill) end
    end
    s:HookScript("OnSizeChanged", redraw)
    ns.Bus.On("EarlyBonus.Changed", redraw)
end

ns.Window.AddPage({ section = "officers", key = "early", title = "Early sign-up", order = 24,
    visible = function() return EB.CanEdit() end, build = build, show = function() fill() end,
    leave = function()
        if dirty() and ns.Toast then
            ns.Toast.Show(L["Early sign-up not saved"], L["You changed the bonus but did not click Save for the guild. Click to go back."],
                function() ns.Window.Show("officers", "early") end)
        end
    end })
