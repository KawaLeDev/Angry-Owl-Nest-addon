----------------------------------------------------------------------
-- Angry Owl Nest - Encyclopedia > Game Changes (Kawa, 2026-12-13)
-- Left: the area (all, my classes, class, raid, dungeon...). Top: the status
-- (Live / Announced / Undocumented / Reverted). Right, as gold cards: what is
-- coming soon, then every change, newest first, with its source. Changes
-- newer than my last visit say NEW.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local GR, GC = ns.GuideReader, ns.GameChanges

local I = "Interface\\Icons\\"
local AREA_ICON = {
    all = "INV_Misc_Note_01", mine = "INV_Misc_Head_Human_01",
    Class = "INV_Sword_04", Raid = "INV_Misc_Head_Dragon_01", Dungeon = "INV_Misc_Bone_HumanSkull_01",
    Profession = "Trade_BlackSmithing", PvP = "Ability_DualWield", Item = "INV_Chest_Plate06",
    World = "INV_Misc_Map_01", System = "Trade_Engineering", Economy = "INV_Misc_Coin_01",
}
local AREA_NAME = { all = "All changes", mine = "My classes", Class = "Classes", Raid = "Raids", Dungeon = "Dungeons",
    Profession = "Professions", PvP = "PvP", Item = "Items", World = "World", System = "System", Economy = "Economy" }

local st = { kind = "all", status = nil }
local ui = {}

local function areaIcon(row)
    local k = GC.Split((row.a or {})[1] or "")
    return I .. (AREA_ICON[k] or AREA_ICON.all)
end

-- "PALADIN, PRIEST" / "HYJAL SUMMIT" / "ECONOMY": the names of a row's areas.
local function areaText(row)
    local names, seen = {}, {}
    for _, tag in ipairs(row.a or {}) do
        local k, name = GC.Split(tag)
        local t = name or L[AREA_NAME[k] or k]
        if not seen[t] then names[#names + 1] = t; seen[t] = true end
    end
    return table.concat(names, ", "):upper()
end

local function sourceLine(row, status)
    local src = table.concat(row.src or {}, ", ")
    if status == "undocumented" then
        return Theme.Hex("muted", string.format(L["Found by: %s (not in Blizzard's notes)"], src))
    end
    return Theme.Hex("muted", string.format(L["Source: %s"], src))
end

local function fill()
    local items = {}
    local n = GC.Counts()
    for _, k in ipairs({ "all", "mine", unpack(GC.KINDS) }) do
        items[#items + 1] = { key = k, name = L[AREA_NAME[k]], icon = I .. AREA_ICON[k], count = n[k] or 0,
            dim = k ~= "all" and (n[k] or 0) == 0,
            tip = k == "mine" and L["Only the classes of your own characters."] or nil }
    end
    ui.col:Fill(items, st.kind)
    for key, b in pairs(ui.status) do
        local on = key == (st.status or "all")
        b:SetBorderColor(on and "gold" or "line")
        local S = GC.STATUS[key]
        if S and not on then b.label:SetTextColor(Theme.Color(S.color == "muted" and "inkMuted" or S.color)) end
    end

    local log, soon = GC.Filter({ kind = st.kind ~= "all" and st.kind or nil, status = st.status })
    local s = ui.stack
    s:Begin()
    if #soon > 0 then
        local lines = {}
        for _, row in ipairs(soon) do
            lines[#lines + 1] = Theme.Hex("gold", row.due) .. "  " .. Theme.Hex("goldPale", areaText(row)) .. "\n"
                .. row.t .. "\n" .. sourceLine(row)
        end
        s:Card(I .. "INV_Misc_Spyglass_03", L["COMING SOON"], table.concat(lines, "\n\n"))
    end
    local seen = ui.lastSeen
    for _, row in ipairs(log) do
        local S = GC.STATUS[row.s] or GC.STATUS.live
        local title = GC.Date(row.d):upper() .. "  ·  " .. L[S.label]:upper() .. "  ·  " .. areaText(row)
        if GC.IsNew(row, seen) then title = Theme.Hex("goldBright", L["NEW"]) .. "  " .. title end
        local text = row.t
        if row.s == "reverted" then text = Theme.Hex("danger", L["Undone: "]) .. text end
        s:Card(areaIcon(row), title, text .. "\n" .. sourceLine(row, row.s), S.color == "muted" and "inkMuted" or S.color)
    end
    if #log == 0 and #soon == 0 then
        s:Card(I .. "INV_Misc_QuestionMark", L["NOTHING HERE"], L["No change in this area with this status."])
    end
    s:Card(GR.CARD_ICON.game, L["ABOUT THIS LIST"], Theme.Hex("muted",
        string.format(L["Our own short summaries of Blizzard's WoW Forever patch notes and hotfixes, plus changes found by "
            .. "players. Updated with each version of the add-on (last check: %s). Horde side."], GC.Date(GC.Updated() or ""))))
    s:Finish()
end

local function build(page)
    ui.col = W.IconColumn(page, function(key)
        st.kind = key
        fill()
    end)
    ui.col:SetPoint("TOPLEFT", 0, -4)
    ui.col:SetPoint("BOTTOMLEFT", 0, 8)
    -- Status buttons on top: All, Live, Announced, Undocumented, Reverted.
    ui.status = {}
    local list = {}
    for _, key in ipairs({ "all", unpack(GC.STATUSES) }) do
        local S = GC.STATUS[key]
        local b = W.Button(page, S and L[S.label] or L["All"], "ghost", function()
            st.status = key ~= "all" and key or nil
            fill()
        end)
        b:SetSize(key == "undocumented" and 120 or 96, 26)
        if S then b.tooltip = L[S.tip] end
        ui.status[key] = b
        list[#list + 1] = b
    end
    ui.stack = GR.Stack(page)
    local function wrap()
        local w = (page:GetWidth() or 0) - (ui.col:GetWidth() or 0) - W.COL_GAP
        local lines = W.Wrap(list, w, 6, function(b) b:SetPoint("TOPLEFT", ui.col, "TOPRIGHT", W.COL_GAP, 0) end)
        ui.stack:SetPoint("TOPLEFT", ui.col, "TOPRIGHT", W.COL_GAP, -4 - lines * 32)
    end
    page:HookScript("OnSizeChanged", wrap)
    wrap()
    ui.stack:SetPoint("BOTTOMRIGHT", -30, 8)
end

local function show()
    -- NEW marks what came since the last visit; then this visit counts as seen.
    ui.lastSeen = GC.LastSeen()
    fill()
    GC.MarkSeen()
end

ns.Window.AddPage({ section = "encyclopedia", key = "changes", title = "Changelog", order = 1, group = "Changes & classes",
    build = build, show = show })
