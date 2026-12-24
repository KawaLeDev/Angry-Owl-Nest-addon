----------------------------------------------------------------------
-- Angry Owl Nest - Officers > Trials (D137, Kawa 2026-12-23), officers only.
-- Left:  who is on trial, the ones to decide first; a member can be put on
--        trial by hand, and the rules shown to who applies are edited here.
-- Right: the person: the officers' opinions, mine, the decision. One Save,
--        always in view. The counting is in Modules/Trial.lua.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local T = ns.Trial

local LIST_W, ROW_H, PAD = 290, 62, 12
local OPINION = { yes = "Yes", unsure = "Not sure", no = "No" }
local OPINION_COLOR = { yes = "success", unsure = "goldPale", no = "danger" }
local DECISION = { on = "On trial", renew = "Second week", full = "Full member", no = "Not accepted", skip = "No trial needed" }
local DECISION_TIP = {
    on = "The trial goes on. Without a decision, the second week starts by itself.",
    renew = "The officers add the second week.",
    full = "The trial is over: loot in every raid. Possible after 1 week.",
    no = "Still no loot in full guild raids. Remove the player from the guild in the game's guild window.",
    skip = "For a member's other character, or someone who comes back. Possible at any time.",
}

local ui = { drafts = {} }               -- drafts[key] = { v = opinion, n = note, s = decision }, nil = as saved
local fill

local function day(t) return ns.Util.Day(t, true) end

local function person(key)
    for _, t in ipairs(ui.people or {}) do if t.key == key then return t end end
end
local function draft(t)
    ui.drafts[t.key] = ui.drafts[t.key] or {}
    return ui.drafts[t.key]
end
-- The decision as saved, as one of the five buttons.
local function saved(t)
    if t.state == "on" then return t.renewed and "renew" or "on" end
    return t.state == "over" and "full" or t.state
end
local function dirty(t)
    local d = draft(t)
    return (d.v ~= nil and d.v ~= (t.mine and t.mine.v)) or (d.n ~= nil and d.n ~= (t.mine and t.mine.n or ""))
        or (d.s ~= nil and d.s ~= saved(t))
end

local function stateText(t)
    if t.state == "no" then return Theme.Hex("danger", L["Not accepted"]) end
    if t.state ~= "on" then return Theme.Hex("success", t.state == "skip" and L["No trial needed"] or L["Full member"]) end
    local text = string.format(L["Day %d, until %s"], t.day, day((t.renewed or t.week == 2) and t.ends or t.half))
    return t.due and Theme.Hex("goldBright", text) or text
end

----------------------------------------------------------------------
-- Fill
----------------------------------------------------------------------
local function sync(t)
    local d = draft(t)
    local v = d.v or (t.mine and t.mine.v)
    for k, b in pairs(ui.opinions) do b:SetBorderColor(v == k and "gold" or "line") end
    local s = d.s or saved(t)
    for k, b in pairs(ui.decisions) do
        b:SetBorderColor(s == k and "gold" or "line")
        b:SetDisabled(k == "full" and t.state ~= "over" and ns.Util.Now() < t.half)
    end
    ui.tip:SetText(L[DECISION_TIP[s]])
    ui.save:SetDisabled(not dirty(t))
    if ui.err then ui.state:SetText(Theme.Hex("danger", L[ui.err]))
    else ui.state:SetText(dirty(t) and Theme.Hex("goldBright", L["Not saved yet: click Save."]) or "") end
end

local function fillPerson()
    local t = not ui.editing and person(ui.picked) or nil
    ui.rules:SetShown(ui.editing == true)
    ui.card:SetShown(not ui.editing)
    ui.body:SetShown(t ~= nil)
    ui.none:SetShown(t == nil)
    if not t then return end
    ui.class:SetClass(t.class)
    ui.name:SetText(Theme.ClassText(t.class, t.name) .. (t.level and Theme.Hex("muted", "  " .. t.level) or ""))
    ui.info:SetText(string.format(L["Joined %s. Week 1 ends %s, week 2 %s."],
        ns.Util.Day(t.at), ns.Util.Day(t.half), ns.Util.Day(t.ends)))
    ui.says:SetItems(t.opinions)
    ui.noSays:SetShown(#t.opinions == 0)
    if ui.noteFor ~= t.key then
        ui.noteFor = t.key
        ui.note:SetText(draft(t).n or (t.mine and t.mine.n) or "")
    end
    sync(t)
end

local function linkThread()
    local row
    for _, r in ipairs(ui.list.rows) do
        if r.item and not ui.editing and r.item.key == ui.picked and r:IsShown() then row = r.box end
    end
    ui.thread:Link(row or (ui.editing and ui.edit) or nil, (row or ui.editing) and ui.knot or nil)
    if ns.Window.LinkPage then ns.Window.LinkPage(ui.left, row) end
end

fill = function()
    if not ui.list then return end
    ui.people = T.List()
    if not person(ui.picked) then ui.picked = ui.people[1] and ui.people[1].key or nil end
    ui.edit:SetBorderColor(ui.editing and "gold" or "line")
    ui.empty:SetShown(#ui.people == 0)
    fillPerson()
    ui.list:SetItems(ui.people)
end

----------------------------------------------------------------------
-- Save
----------------------------------------------------------------------
local function save(self)
    local t = person(ui.picked)
    if not t or not dirty(t) then return end
    local d = draft(t)
    local ok, err = true, nil
    if d.v or d.n then
        ok, err = T.Say(t.key, d.v or (t.mine and t.mine.v), d.n or (t.mine and t.mine.n))
        if ok then d.v, d.n = nil, nil end
    end
    if ok and d.s and d.s ~= saved(t) then ok, err = T.Decide(t.key, d.s) end
    ui.err = not ok and err or nil
    if ok then
        ui.drafts[t.key] = nil
        self:Confirm()
    end
    fill()
    if ok then ui.state:SetText(Theme.Hex("success", L["Saved."])) end
end

local function syncRules()
    ui.saveRules:SetDisabled(not ui.typed)
    ui.rulesState:SetText(ui.typed and Theme.Hex("goldBright", L["Not saved yet: click Save the rules."]) or "")
end
local function openRules()
    ui.editing = not ui.editing
    if ui.editing and not ui.typed then ui.text:SetText((T.Text())) end
    syncRules()
    fill()
end

----------------------------------------------------------------------
-- Build
----------------------------------------------------------------------
local function buildList(page)
    local left = W.Card(page)
    ui.left = left
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(LIST_W)
    ui.edit = W.Button(left, L["Rules shown before applying"], "ghost", openRules)
    ui.edit:SetPoint("TOPLEFT", 8, -8)
    ui.edit:SetPoint("RIGHT", -8, 0)
    ui.edit:SetHeight(26)
    ui.edit.tooltip = L["What a friend of the guild reads and accepts before the application is sent."]
    ui.list = W.List(left, ROW_H, function(row)
        row.box = CreateFrame("Frame", nil, row)
        row.box:SetPoint("TOPLEFT", 0, 0)
        row.box:SetPoint("BOTTOMRIGHT", -2, 6)
        row.box.bg = W.Box(row.box, "surfaceRaised", "line", "md")
        row.class = W.ClassIcon(row.box, 30)
        row.class:SetPoint("LEFT", 8, 0)
        row.name = W.Text(row.box, "heading")
        row.name:SetPoint("TOPLEFT", 46, -7)
        row.name:SetPoint("RIGHT", -8, 0)
        row.name:SetWordWrap(false)
        row.sub = W.Text(row.box, "small", "inkMuted")
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
        row.sub:SetPoint("RIGHT", -8, 0)
        row.sub:SetWordWrap(false)
        row.says = W.Text(row.box, "small", "inkMuted")
        row.says:SetPoint("TOPLEFT", row.sub, "BOTTOMLEFT", 0, -1)
        row.says:SetPoint("RIGHT", -8, 0)
        row.says:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            if not self.item then return end
            ui.picked, ui.editing, ui.err = self.item.key, false, nil
            fill()
        end)
        row:SetScript("OnEnter", function(self) self.box:SetBorderColor("gold") end)
        row:SetScript("OnLeave", function(self)
            self.box:SetBorderColor(self.item and not ui.editing and self.item.key == ui.picked and "gold" or "line")
        end)
    end, function(row, t)
        local on = not ui.editing and t.key == ui.picked
        row.box:SetBorderColor(on and "gold" or "line")
        row.box.bg:SetVertexColor(Theme.Color(on and "bronze" or "surfaceRaised"))
        row.class:SetClass(t.class)
        row.name:SetText(Theme.ClassText(t.class, t.name))
        row.sub:SetText(stateText(t))
        local n = { yes = 0, unsure = 0, no = 0 }
        for _, o in ipairs(t.opinions) do if n[o.v] then n[o.v] = n[o.v] + 1 end end
        row.says:SetText(t.state == "on" and not t.mine and Theme.Hex("goldPale", L["Your opinion is missing"])
            or string.format(L["%d yes, %d not sure, %d no"], n.yes, n.unsure, n.no))
    end)
    ui.list:SetPoint("TOPLEFT", 8, -42)
    ui.list:SetPoint("BOTTOMRIGHT", -6, 64)
    local refresh = ui.list.Refresh
    function ui.list:Refresh() refresh(self); linkThread() end
    ui.empty = W.Text(left, "body", "inkMuted", "CENTER")
    ui.empty:SetPoint("TOPLEFT", 16, -60)
    ui.empty:SetPoint("RIGHT", -16, 0)
    ui.empty:SetWordWrap(true)
    ui.empty:SetText(L["Nobody is on trial. Who joins the guild from now on shows up here by itself."])
    -- By hand: a join the add-on missed.
    ui.startState = W.Text(left, "small", "inkMuted")
    ui.startState:SetPoint("BOTTOMLEFT", 10, 42)
    ui.startState:SetPoint("RIGHT", -8, 0)
    ui.startState:SetWordWrap(false)
    ui.startState:SetText(L["Missing someone? Put them on trial:"])
    ui.who = W.Input(left, L["Character name"], 170)
    ui.who:SetPoint("BOTTOMLEFT", 8, 10)
    local go = W.Button(left, L["Start trial"], "ghost", function()
        local name = ui.who:GetText()
        local ok, err = T.Start(name)
        ui.startState:SetText(ok and Theme.Hex("success", L["On trial from today."]) or Theme.Hex("danger", L[err]))
        if ok then
            local t = T.Of(name)
            ui.who:SetText("")
            ui.picked, ui.editing = t and t.key or ui.picked, false
        end
        fill()
    end)
    go:SetSize(92, 26)
    go:SetPoint("LEFT", ui.who, "RIGHT", 8, 0)
end

local function label(parent, text)
    local t = W.Text(parent, "label", "goldPale")
    t:SetText(text)
    return t
end

local function buildPerson(page)
    local c = W.Card(page)
    ui.card = c
    c:SetPoint("TOPLEFT", ui.left, "TOPRIGHT", W.COL_GAP, 0)
    c:SetPoint("BOTTOMRIGHT")
    ui.knot = CreateFrame("Frame", nil, page)       -- where the gold thread arrives
    ui.knot:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -10)
    ui.knot:SetSize(4, 36)
    ui.none = W.Text(c, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("LEFT", 30, 0)
    ui.none:SetPoint("RIGHT", -30, 0)
    ui.none:SetWordWrap(true)
    ui.none:SetText(L["A trial lasts 1 week, 2 at most. Until then: no loot in full guild raids, loot as usual when pick-up players are in the raid."])

    local b = CreateFrame("Frame", nil, c)
    ui.body = b
    b:SetPoint("TOPLEFT", PAD, -10)
    b:SetPoint("BOTTOMRIGHT", -PAD, 10)
    ui.class = W.ClassIcon(b, 34)
    ui.class:SetPoint("TOPLEFT")
    ui.name = W.Text(b, "title")
    ui.name:SetPoint("TOPLEFT", 44, -1)
    ui.name:SetPoint("RIGHT")
    ui.info = W.Text(b, "small", "inkMuted")
    ui.info:SetPoint("TOPLEFT", ui.name, "BOTTOMLEFT", 0, -3)
    ui.info:SetPoint("RIGHT")
    ui.info:SetWordWrap(false)

    -- From the bottom up: Save, the decision, my opinion; the opinions take the room left.
    ui.save = W.Button(b, L["Save"], "primary", save)
    ui.save:SetSize(140, 28)
    ui.save:SetPoint("BOTTOMLEFT")
    ui.state = W.Text(b, "small", "inkMuted")
    ui.state:SetPoint("LEFT", ui.save, "RIGHT", 12, 0)
    ui.state:SetPoint("RIGHT")
    ui.tip = W.Text(b, "small", "inkMuted")
    ui.tip:SetPoint("BOTTOMLEFT", 0, 36)
    ui.tip:SetPoint("RIGHT")
    ui.tip:SetWordWrap(true)
    local form = CreateFrame("Frame", nil, b)
    form:SetPoint("BOTTOMLEFT", 0, 66)
    form:SetPoint("RIGHT")
    ui.decisions, ui.opinions = {}, {}
    local mineLab = label(form, L["MY OPINION: SHOULD THEY STAY? (ONLY OFFICERS SEE IT)"])
    mineLab:SetPoint("TOPLEFT")
    local x = 0
    for _, k in ipairs(T.OPINIONS) do
        local o = W.Button(form, L[OPINION[k]], "ghost", function()
            local t = person(ui.picked)
            if t then ui.err = nil; draft(t).v = k; sync(t) end
        end)
        o:SetSize(96, 26)
        o:SetPoint("TOPLEFT", x, -18)
        x = x + 102
        ui.opinions[k] = o
    end
    ui.note = W.Input(form, L["Why, in a few words (optional)"], 300)
    ui.note:SetPoint("TOPLEFT", 0, -50)
    ui.note:SetPoint("RIGHT")
    if ui.note.SetMaxLetters then ui.note:SetMaxLetters(T.NOTE_MAX) end
    ui.note:HookScript("OnTextChanged", function(self, typed)
        local t = typed and person(ui.picked)
        if t then ui.err = nil; draft(t).n = self:GetText() or ""; sync(t) end
    end)
    local decLab = label(form, L["DECISION OF THE OFFICERS"])
    decLab:SetPoint("TOPLEFT", 0, -88)
    local list = {}
    for _, k in ipairs(T.DECISIONS) do
        local o = W.Button(form, L[DECISION[k]], "ghost", function()
            local t = person(ui.picked)
            if t then ui.err = nil; draft(t).s = k; sync(t) end
        end)
        o:SetSize(110, 26)
        o.tooltip = L[DECISION_TIP[k]]
        ui.decisions[k] = o
        list[#list + 1] = o
    end
    local function wrap()
        local lines = W.Wrap(list, math.max(130, b:GetWidth() or 0), 6, function(f) f:SetPoint("TOPLEFT", 0, -106) end) or 1
        form:SetHeight(106 + lines * 32)
    end
    b:SetScript("OnSizeChanged", wrap)
    wrap()

    local says = label(b, L["WHAT THE OFFICERS THINK"])
    says:SetPoint("TOPLEFT", 0, -50)
    ui.says = W.List(b, 22, function(row)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT")
        row.name:SetWidth(130)
        row.name:SetWordWrap(false)
        row.v = W.Text(row, "body")
        row.v:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
        row.v:SetWidth(64)
        row.n = W.Text(row, "body", "ink")
        row.n:SetPoint("LEFT", row.v, "RIGHT", 8, 0)
        row.n:SetPoint("RIGHT", -8, 0)
        row.n:SetWordWrap(false)
        row:SetScript("OnEnter", function(self)
            if not (self.item and self.item.n) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.item.name)
            GameTooltip:AddLine(self.item.n, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    end, function(row, o)
        row.name:SetText(Theme.ClassText(ns.Players.CharInfo(o.by).class, o.name))
        row.v:SetText(Theme.Hex(OPINION_COLOR[o.v] or "muted", L[OPINION[o.v] or "?"]))
        row.n:SetText(o.n or "")
    end)
    ui.says:SetPoint("TOPLEFT", 0, -68)
    ui.says:SetPoint("RIGHT")
    ui.says:SetPoint("BOTTOM", form, "TOP", 0, 10)
    ui.noSays = W.Text(b, "body", "inkMuted")
    ui.noSays:SetPoint("TOPLEFT", 0, -70)
    ui.noSays:SetText(L["No opinion yet."])
end

local function buildRules(page)
    local c = W.Card(page)
    ui.rules = c
    c:SetPoint("TOPLEFT", ui.left, "TOPRIGHT", W.COL_GAP, 0)
    c:SetPoint("BOTTOMRIGHT")
    c:Hide()
    local h = W.Text(c, "heading", "gold")
    h:SetPoint("TOPLEFT", PAD, -PAD)
    h:SetText(L["APPLICATION RULES"])
    local back = W.Button(c, L["Back to the default text"], "ghost", function()
        ui.text:SetText(T.DefaultText())
        ui.typed = select(3, T.Text()) or nil
        syncRules()
    end)
    back:SetSize(180, 24)
    back:SetPoint("TOPRIGHT", -PAD, -8)
    local hint = W.Text(c, "small", "inkMuted")
    hint:SetPoint("TOPLEFT", PAD, -38)
    hint:SetPoint("RIGHT", -PAD, 0)
    hint:SetWordWrap(false)
    hint:SetText(L["Read and accepted before an application is sent."])
    ui.saveRules = W.Button(c, L["Save the rules"], "primary", function(self)
        local ok, err = T.SetText(ui.text:GetText())
        if not ok then return ui.rulesState:SetText(Theme.Hex("danger", L[err])) end
        ui.typed = nil
        ui.text:SetText((T.Text()))
        syncRules()
        self:Confirm()
        ui.rulesState:SetText(Theme.Hex("success", L["Saved. Friends get it the next time a member answers them."]))
    end)
    ui.saveRules:SetSize(150, 28)
    ui.saveRules:SetPoint("BOTTOMLEFT", PAD, 10)
    ui.rulesState = W.Text(c, "small", "inkMuted")
    ui.rulesState:SetPoint("LEFT", ui.saveRules, "RIGHT", 12, 0)
    ui.rulesState:SetPoint("RIGHT", -PAD, 0)
    ui.text = W.TextArea(c, T.TEXT_MAX)
    ui.text:SetPoint("TOPLEFT", PAD, -60)
    ui.text:SetPoint("BOTTOMRIGHT", -PAD, 48)
    ui.text.box:SetScript("OnTextChanged", function(_, typed) if typed then ui.typed = true; syncRules() end end)
end

local function build(page)
    ui.thread = W.GoldThread(page)
    buildList(page)
    buildPerson(page)
    buildRules(page)
    ns.Bus.On("Trial.Changed", function()
        if ns.Window.Current() == "officers/trials" then ns.Coalesce("trials.page", 0.3, fill)
        elseif ns.Window.RefreshNav then ns.Window.RefreshNav() end
    end)
end

local function unsaved()
    if ui.typed then return true end
    for _, t in ipairs(ui.people or {}) do if ui.drafts[t.key] and dirty(t) then return true end end
    return false
end

ns.Window.AddPage({ section = "officers", key = "trials", title = "Trials", order = 15,
    visible = function() return T.CanEdit() end, build = build, show = function() fill() end,
    leave = function()
        if unsaved() and ns.Toast then
            ns.Toast.Show(L["Trials not saved"], L["You changed something but did not click Save. Click to go back."],
                function() ns.Window.Show("officers", "trials") end)
        end
    end })
