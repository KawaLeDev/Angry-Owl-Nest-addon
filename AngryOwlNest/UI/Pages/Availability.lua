----------------------------------------------------------------------
-- Angry Owl Nest - availability card (in My hub > My agenda since 0.25.0, Kawa 2026-12-14)
--   My week     paint my usual hours (click or drag): available, if needed, not
--   Whole guild how many players are available each hour (hover: who)
--   Export      the guild's grids as JSON, to copy (Ctrl+C) and process elsewhere
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local A = ns.Availability

local CELL_W, CELL_H, LABEL_W = 26, 28, 64          -- an hour is CELL_W wide, narrower in a small window (View.Fit)
local BAR_TOP, BAR_H = 88, 114
local GRID_TOP = BAR_TOP + BAR_H + 14
local DAY_NAMES = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" }
local BRUSHES = {
    { v = 2, key = "Available", color = "success" },
    { v = 1, key = "If needed", color = "gold" },
    { v = 0, key = "Not available", color = "surfaceSunken" },
}

local st = { mode = "mine", brush = 2, draft = nil, dirty = false }
local ui = {}

local function draftValue(i) return st.draft:byte(i) - 48 end
local function setDraft(i, v)
    if draftValue(i) == v then return end
    st.draft = st.draft:sub(1, i - 1) .. tostring(v) .. st.draft:sub(i + 1)
    st.dirty = true
end

----------------------------------------------------------------------
-- Drawing
----------------------------------------------------------------------
local function paintCell(cell)
    local i = cell.index
    if st.mode == "mine" then
        local v = draftValue(i)
        local color = (v == 2 and "success") or (v == 1 and "gold") or "surfaceSunken"
        cell.fill:SetVertexColor(Theme.Color(color))
        cell.fill:SetAlpha(1)
        cell.count:SetText("")
    else
        local c = ui.heat[i]
        local n, nm, max = c.ny or #c.yes, c.nm or #c.maybe, math.max(1, ui.heatMax)
        local score = (n + nm * 0.5) / max
        cell.fill:SetVertexColor(Theme.Color(score > 0 and "gold" or "surfaceSunken"))
        cell.fill:SetAlpha(score > 0 and (0.15 + 0.85 * score) or 1)
        cell.count:SetText(n > 0 and n or (nm > 0 and Theme.Hex("muted", "~") or ""))
    end
end

local function redraw()
    if st.mode == "guild" then
        local cells, players = A.Heat()
        ui.heat, ui.heatMax = cells, 0
        for _, c in ipairs(cells) do ui.heatMax = math.max(ui.heatMax, (c.ny or #c.yes) + (c.nm or #c.maybe) * 0.5) end
        ui.info:SetText(string.format(players > 1 and L["%d players filled in their week"]
            or L["%d player filled in their week"], players))
    else
        ui.info:SetText(st.dirty and Theme.Hex("goldBright", L["Not saved yet"])
            or (A.Mine().u > 0 and string.format(L["Saved %s"], W.Ago(A.Mine().u)) or L["Paint your usual week, then save."]))
    end
    for _, cell in ipairs(ui.cells) do paintCell(cell) end
    for k, b in pairs(ui.modes) do b:SetBorderColor(st.mode == k and "gold" or "line") end
    for _, b in ipairs(ui.brushes) do b:SetBorderColor(st.brush == b.v and "gold" or "line") end
    ui.mineBar:SetShown(st.mode == "mine")
    ui.legend:SetShown(st.mode == "guild")
end

local function resetDraft()
    local m = A.Mine()
    st.draft, st.dirty = m.g, false
    if ui.note then ui.note:SetText(m.n or "") end
end

----------------------------------------------------------------------
-- Cell events
----------------------------------------------------------------------
local function apply(cell)
    if st.mode ~= "mine" then return end
    setDraft(cell.index, st.brush)
    paintCell(cell)
    if st.dirty then ui.info:SetText(Theme.Hex("goldBright", L["Not saved yet"])) end
end

local function cellEnter(cell)
    if st.mode == "mine" then
        if IsMouseButtonDown and IsMouseButtonDown("LeftButton") and ui.painting then apply(cell) end
        return
    end
    local c = ui.heat and ui.heat[cell.index]
    if not c then return end
    GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
    GameTooltip:SetText(string.format("%s %s - %s", L[DAY_NAMES[cell.day]], ns.Util.Hour12(cell.hour), ns.Util.Hour12(cell.hour + 1)), 1, 1, 1)
    -- A friend of the guild gets counts only (no names).
    local ny, nm = c.ny or #c.yes, c.nm or #c.maybe
    if ny > 0 then GameTooltip:AddLine(Theme.Hex("success", L["Available"] .. " : ") .. (c.ny and tostring(ny) or table.concat(c.yes, ", ")), 1, 1, 1, true) end
    if nm > 0 then GameTooltip:AddLine(Theme.Hex("gold", L["If needed"] .. " : ") .. (c.nm and tostring(nm) or table.concat(c.maybe, ", ")), 1, 1, 1, true) end
    if ny + nm == 0 then GameTooltip:AddLine(L["Nobody"], 0.6, 0.6, 0.6) end
    GameTooltip:Show()
end

local function showExport(page)
    W.CopyWindow(page, L["Export (JSON)"], (A.Export()))
end

----------------------------------------------------------------------
-- Building
----------------------------------------------------------------------
-- Draws the whole availability view in `page` (a card of My agenda): my usual
-- week or the whole guild, the server clock, the grid, the brushes and Save.
-- Its height is AvailabilityView.HEIGHT.
local function build(page)
    resetDraft()
    local top = CreateFrame("Frame", nil, page)
    top:SetPoint("TOPLEFT", 16, -14)
    top:SetPoint("TOPRIGHT", -16, -14)
    top:SetHeight(26)
    ui.modes = {}
    local prev
    for _, m in ipairs({ { "mine", L["My usual week"] }, { "guild", L["Whole guild"] } }) do
        local b = W.Button(top, m[2], "ghost", function()
            st.mode = m[1]
            redraw()
        end)
        b:SetWidth(120)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("LEFT") end
        ui.modes[m[1]] = b
        prev = b
    end
    local export = W.Button(top, L["Export (JSON)"], "ghost", function() showExport(page) end)
    export:SetWidth(130)
    export:SetPoint("RIGHT")
    ui.export = export
    ui.info = W.Text(top, "small", "inkMuted", "RIGHT")
    ui.info:SetPoint("RIGHT", export, "LEFT", -12, 0)

    -- The reference clock (Kawa 2026-12-12, D68): server time, next to the
    -- player's own time, so anyone living elsewhere sees the difference.
    local ref = W.Text(page, "heading", "ink")
    ref:SetPoint("TOPLEFT", 16, -52)
    ref:SetText(L["We use server time as reference:"])
    local function clockBox(label, anchor)
        local b = CreateFrame("Frame", nil, page)
        b:SetSize(170, 26)
        b:SetPoint("LEFT", anchor, "RIGHT", 12, 0)
        W.Box(b, "surfaceRaised", "goldDeep", "md")
        local l = W.Text(b, "small", "inkMuted")
        l:SetPoint("LEFT", 10, 0)
        l:SetText(label)
        b.time = W.Text(b, "heading", "goldBright", "RIGHT")
        b.time:SetPoint("RIGHT", -10, 0)
        return b
    end
    ui.serverClock = clockBox(L["Server time"], ref)
    ui.myClock = clockBox(L["Your time"], ui.serverClock)
    local tick = 0
    page:HookScript("OnUpdate", function(_, elapsed)
        tick = tick - (elapsed or 0)
        if tick > 0 then return end
        tick = 1
        ui.updateClocks()
    end)

    -- Grid
    local grid = CreateFrame("Frame", nil, page)
    grid:SetPoint("TOPLEFT", 16, -GRID_TOP)
    ui.grid, ui.hours = grid, {}
    for h = 0, 23, 2 do
        -- "12 AM", "2 AM" ... "10 PM", in the day labels' style (Kawa 2026-12-12),
        -- centred over the hour's column, two columns wide.
        local t = W.Text(grid, "heading", "ink", "CENTER")
        t:SetText(ns.Util.Hour12(h))
        t.hour = h
        ui.hours[#ui.hours + 1] = t
    end
    ui.cells = {}
    for d = 1, 7 do
        local day = W.Text(grid, "heading", "ink")
        day:SetPoint("TOPLEFT", 0, -18 - (d - 1) * CELL_H - 7)
        day:SetText(L[DAY_NAMES[d]])
        for h = 0, 23 do
            local cell = CreateFrame("Button", nil, grid)
            cell.fill = W.Surface(cell, "surfaceSunken", "sm")
            cell.count = W.Text(cell, "small", "onGold", "CENTER")
            cell.count:SetPoint("CENTER")
            cell.index, cell.day, cell.hour = A.Cell(d, h), d, h
            cell:SetScript("OnMouseDown", function(self) ui.painting = true; apply(self) end)
            cell:SetScript("OnMouseUp", function() ui.painting = false end)
            cell:SetScript("OnEnter", cellEnter)
            cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
            ui.cells[#ui.cells + 1] = cell
        end
    end

    -- My week: brushes, note, save. Above the grid: Save shows without scrolling
    -- on the smallest window (Kawa 2026-12-23).
    local bar = W.Card(page)                 -- brushes, note and Save in one card (docs/UI.md 5)
    bar:SetPoint("TOPLEFT", 16, -BAR_TOP)
    bar:SetPoint("RIGHT", -16, 0)
    bar:SetHeight(BAR_H)
    ui.mineBar = bar
    ui.brushes = {}
    prev = nil
    for _, br in ipairs(BRUSHES) do
        local b = W.Button(bar, L[br.key], "ghost", function()
            st.brush = br.v
            redraw()
        end)
        b:SetWidth(130)
        local sw = b:CreateTexture(nil, "ARTWORK")
        sw:SetTexture(Theme.WHITE)
        sw:SetVertexColor(Theme.Color(br.color))
        sw:SetSize(10, 10)
        sw:SetPoint("LEFT", 8, 0)
        b.v = br.v
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("TOPLEFT", 12, -12) end
        ui.brushes[#ui.brushes + 1] = b
        prev = b
    end
    local clear = W.Button(bar, L["Clear all"], "ghost", function()
        st.draft = string.rep("0", A.CELLS)
        st.dirty = true
        redraw()
    end)
    clear:SetWidth(110)
    clear:SetPoint("LEFT", prev, "RIGHT", 18, 0)

    ui.note = W.Input(bar, L["A note (e.g. not on even weeks)"])
    ui.note:SetPoint("TOPLEFT", ui.brushes[1], "BOTTOMLEFT", 0, -12)
    if ui.note.SetMaxLetters then ui.note:SetMaxLetters(A.NOTE_MAX) end
    ui.note:SetText(A.Mine().n or "")
    ui.note:HookScript("OnTextChanged", function(self, user) if user then st.dirty = true end end)
    local save = W.Button(bar, L["Save"], "primary", function()
        local wasGated = ns.Window.Current() == "character/mustdo"
        if wasGated and not st.draft:find("[12]") then        -- D166: at least one hour
            ui.info:SetText(Theme.Hex("danger", L["Paint at least one hour first, then click Save."]))
            return
        end
        if A.Save(st.draft, ui.note:GetText()) then
            st.dirty = false
            redraw()
            if wasGated then ns.Window.Next() end      -- on to what is missing next, or My agenda
        end
    end)
    save:SetWidth(150)
    save:SetPoint("TOPRIGHT", -12, -48)
    ui.note:SetPoint("RIGHT", save, "LEFT", -10, 0)
    local undo = W.Button(bar, L["Undo changes"], "ghost", function() resetDraft(); redraw() end)
    undo:SetWidth(150)
    undo:SetPoint("TOPLEFT", save, "BOTTOMLEFT", 0, -6)

    -- Whole guild: legend
    local legend = W.Text(page, "small", "inkMuted")
    legend:SetPoint("TOPLEFT", 16, -BAR_TOP - 8)
    legend:SetPoint("RIGHT", -16, 0)
    legend:SetWordWrap(true)
    legend:SetText(L["Number = players available at that hour, server time. Brighter = more players (\"if needed\" counts half). Hover a cell to see who."])
    ui.legend = legend
    ns.AvailabilityView.Fit(ns.AvailabilityView.WIDTH)
end

-- The hours take the width there is: 26 px each, down to 20. Returns the card's width.
local function fit(width)
    local V = ns.AvailabilityView
    CELL_W = math.max(20, math.min(26, math.floor(((width or 0) - 32 - LABEL_W) / 24)))
    V.WIDTH = 16 + LABEL_W + 24 * CELL_W + 16
    if ui.grid then
        ui.grid:SetSize(LABEL_W + 24 * CELL_W, 18 + 7 * CELL_H)
        for _, t in ipairs(ui.hours) do
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", LABEL_W + t.hour * CELL_W - CELL_W / 2, 0)
            t:SetWidth(2 * CELL_W)
        end
        for _, cell in ipairs(ui.cells) do
            cell:SetSize(CELL_W - 2, CELL_H - 2)
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", LABEL_W + cell.hour * CELL_W, -18 - (cell.day - 1) * CELL_H)
        end
    end
    return V.WIDTH
end

local function clock(h, m)
    if type(h) ~= "number" or type(m) ~= "number" then return "-" end
    local h12 = h % 12 == 0 and 12 or h % 12
    return string.format("%d:%02d %s", h12, m, h < 12 and "AM" or "PM")
end

function ui.updateClocks()
    if not ui.serverClock then return end
    -- The same server clock the grid uses (Availability.ServerOffset).
    local s = date and date("!*t", ns.Util.Now() + A.ServerOffset() * 60)
    ui.serverClock.time:SetText(s and clock(s.hour, s.min) or "-")
    local t = date and date("*t")
    ui.myClock.time:SetText(t and clock(t.hour, t.min) or "-")
end

local function show()
    if ui.export then ui.export:SetShown(ns.Guild.IsOfficer(ns.Transport.MyKey())) end   -- technical: officers only
    ui.updateClocks()
    if not st.dirty then resetDraft() end
    redraw()
end

-- The members' one card: My agenda holds it, the must-fill page borrows it (D166).
local shared
local function sharedCard(parent)
    if not shared then
        shared = W.Card(parent)
        shared:SetSize(ns.AvailabilityView.WIDTH, ns.AvailabilityView.HEIGHT)
        shared:SetPoint("TOPLEFT", 0, 0)
        build(shared)
    end
    if shared:GetParent() ~= parent then
        shared:SetParent(parent)
        shared:ClearAllPoints()
        shared:SetPoint("TOPLEFT", 0, 0)
    end
    shared:Show()
    return shared
end
-- Only my own week (not the whole guild's view).
local function mineOnly() st.mode = "mine" end

-- My agenda embeds it (UI/Pages/News.lua). Fit(width): call it when the room changes.
ns.AvailabilityView = { Build = build, Show = show, Fit = fit, Card = sharedCard, Mine = mineOnly,
    HEIGHT = GRID_TOP + 18 + 7 * CELL_H + 16, WIDTH = 16 + LABEL_W + 24 * CELL_W + 16 }
ns.Bus.On("Availability.Changed", function()
    local cur = ns.Window.Current and ns.Window.Current()
    if ui.cells and (cur == "character/hub" or cur == "character/mustdo" or cur == "friend/availability") and not st.dirty then show() end
end)
