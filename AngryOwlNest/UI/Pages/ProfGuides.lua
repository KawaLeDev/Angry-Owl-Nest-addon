----------------------------------------------------------------------
-- Angry Owl Nest - Crafting > Guides (Kawa, 2026-12-13)
-- Left: every profession (game icons). Right, in gold boxes: my skill and the
-- next trainer step, WHAT TO CRAFT NOW (read from my profession window by
-- Modules/ProfGuides.lua), what Forever changed for it, ranks, colours, tips.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local GR = ns.GuideReader

local I = "Interface\\Icons\\"
local LINES = {   -- order on the left: crafting, gathering, secondary
    { 171, "Trade_Alchemy" }, { 164, "Trade_BlackSmithing" }, { 333, "Trade_Engraving" },
    { 202, "Trade_Engineering" }, { 165, "INV_Misc_ArmorKit_17" }, { 197, "Trade_Tailoring" },
    { 182, "Trade_Herbalism" }, { 186, "Trade_Mining" }, { 393, "INV_Misc_Pelt_Wolf_01" },
    { 185, "INV_Misc_Food_15" }, { 129, "Spell_Holy_SealOfSacrifice" }, { 356, "Trade_Fishing" },
}
local GATHERING = { [182] = true, [186] = true, [393] = true, [356] = true }
local COLOR_HEX = { [0] = "ff8040", [1] = "ffff00" }

local st = { line = 171 }
local ui = {}

-- My ranks, [line] = { rank, max }, read straight from the game (cheap: no recipe scan).
local ranks = {}
local function readRanks()
    ranks = {}
    if not (GetProfessions and GetProfessionInfo) then return end
    local slots = { GetProfessions() }
    for i = 1, 6 do
        local index = slots[i]
        if type(index) == "number" and ns.Util.Readable(index) then
            local _, _, rank, maxRank, _, _, line = GetProfessionInfo(index)
            if ns.Util.Readable(line) and ns.Util.Readable(rank) and type(line) == "number" then
                ranks[line] = { rank, maxRank }
            end
        end
    end
end
local function mySkill(line)
    local r = ranks[line]
    return r and r[1], r and r[2]
end

local function fill()
    readRanks()
    local items = {}
    for _, x in ipairs(LINES) do
        local rank = mySkill(x[1])
        items[#items + 1] = { key = x[1], name = ns.Professions.LineName(x[1]), icon = I .. x[2],
            count = rank, dim = rank == nil }
    end
    ui.col:Fill(items, st.line)

    local D = ns.ProfGuideData
    local line, name = st.line, ns.Professions.LineName(st.line)
    local icon = I .. (function() for _, x in ipairs(LINES) do if x[1] == line then return x[2] end end end)()
    local s = ui.stack
    s:Begin()
    -- My skill and the next step.
    local rank, max = mySkill(line)
    local step = ns.ProfGuides.NextStep(rank, max)
    local text
    if not rank then
        text = Theme.Hex("muted", L["This character does not have this profession."])
    else
        text = string.format(L["Skill %d / %d."], rank, max) .. "\n"
            .. (step == "train" and Theme.Hex("gold", string.format(L["Capped: visit a trainer to go past %d."], max))
                or step == "done" and Theme.Hex("success", L["Maxed out."])
                or string.format(L["%d points to go before the next trainer visit."], max - rank))
    end
    s:Card(icon, string.format(L["YOUR %s"], name:upper()), text)
    -- What to craft now.
    if GATHERING[line] then
        s:Card(GR.CARD_ICON.tips, L["HOW IT GROWS"],
            L["A gathering skill rises as you gather: nodes and creatures in orange or yellow on the tooltip give points."])
        for _, box in ipairs(D.gather[line] or {}) do
            local unverified = box[2]:find("unverified", 1, true) or box[2]:find("not confirmed", 1, true)
            s:Card(box[1]:find("RARE") and GR.CARD_ICON.game or icon, box[1], GR.Highlight(box[2]),
                unverified and "goldPale" or nil)
        end
    else
        local note = ns.ProfGuides.Of(line)
        local body
        if not note then
            body = Theme.Hex("muted", string.format(L["Open your %s window once: this list fills in by itself with "
                .. "the recipes the game colours orange or yellow for you."], name))
        elseif #note.list == 0 then
            body = Theme.Hex("muted", L["No orange or yellow recipe left: train new recipes (trainer, vendors, drops)."])
        else
            local rows = {}
            for _, r in ipairs(note.list) do
                rows[#rows + 1] = (r.icon and (GR.Inline(r.icon, 16) .. " ") or "")
                    .. "|cff" .. (COLOR_HEX[r.d] or "ffffff") .. r.n .. "|r"
                    .. (r.can > 0 and Theme.Hex("success", "   " .. string.format(L["can make %d now"], r.can)) or "")
            end
            body = table.concat(rows, "\n") .. "\n\n" .. Theme.Hex("muted", string.format(L["Read from your window %s%s."],
                W.Ago(note.at), note.rank and string.format(L[" at skill %d"], note.rank) or ""))
        end
        s:Card(GR.CARD_ICON.consumables, L["WHAT TO CRAFT NOW"], body)
    end
    if D.lines[line] then s:Card(GR.CARD_ICON.hotfix, L["WHAT FOREVER CHANGED"], GR.Highlight(D.lines[line])) end
    s:Card(GR.CARD_ICON.entrances, L["RANKS AND TRAINERS"], GR.Highlight(D.ranks))
    s:Card(GR.CARD_ICON.text, L["RECIPE COLOURS"], GR.Highlight(D.colors))
    s:Card(GR.CARD_ICON.tips, L["GOOD TO KNOW"], GR.Highlight(D.perks))
    s:Card(GR.CARD_ICON.game, L["SOURCES"], Theme.Hex("muted", D.sources))
    s:Finish()
end

local function build(page)
    ui.col = W.IconColumn(page, function(key)
        st.line = key
        fill()
    end)
    ui.col:SetPoint("TOPLEFT", 8, -4)
    ui.col:SetPoint("BOTTOMLEFT", 8, 8)
    ui.stack = GR.Stack(page)
    ui.stack:SetPoint("TOPLEFT", ui.col, "TOPRIGHT", 12, 0)
    ui.stack:SetPoint("BOTTOMRIGHT", -30, 8)
    ns.Bus.On("ProfGuides.Changed", function(_, line)
        if ns.Window.Current() == "crafting/guides" then
            if line then st.line = line end
            fill()
        end
    end)
end

ns.Window.AddPage({ section = "crafting", key = "guides", title = "Guides", order = 40, build = build, show = fill })
