----------------------------------------------------------------------
-- Angry Owl Nest - Officers > Recruitment (Kawa, 2026-12-13)
-- The Officers button of the left menu opens the officers' tools for
-- officers, and this page for everyone else: the officer roles the guild is
-- looking for, in gold cards (docs/UI.md). Officers see it too, as a tab.
----------------------------------------------------------------------
local _, ns = ...
local Theme, L = ns.Theme, ns.L
local GR = ns.GuideReader
local I = "Interface\\Icons\\"

-- Each role: icon, title, what the officer does. Kawa's list.
local ROLES = {
    { "INV_Sword_27", "PVP OFFICER", "Leads our world PvP and battlegrounds: calls the groups, keeps the kill on sight "
        .. "list alive, and gets the PvP players together." },
    { "INV_Misc_Book_11", "ROLEPLAY OFFICER", "Brings the guild's story to life: roleplay events, gatherings and the "
        .. "guild's lore, and welcomes players who love roleplay." },
    { "Trade_BlackSmithing", "CRAFT OFFICER", "Looks after professions and the guild farm: who crafts what, "
        .. "consumables for raids, and help to level professions." },
    { "INV_Misc_Head_Dragon_01", "RAID LEADERS (SEVERAL)", "Lead raids: prepare the group, explain the fights, "
        .. "call the pulls. We want several, so raids can run on more nights." },
}

local ui = {}

local function fill()
    local s = ui.stack
    s:Begin()
    s:Card(I .. "INV_Crown_01", L["WE ARE LOOKING FOR OFFICERS"],
        L["Angry Owl grows, and the officers need help. Interested in one of these roles? Whisper an officer, "
            .. "or write to them with the Feedback button at the top."])
    for _, r in ipairs(ROLES) do s:Card(I .. r[1], L[r[2]], L[r[3]]) end
    s:Card(GR.CARD_ICON.tips, L["WHAT WE ASK"], Theme.Hex("goldPale", L["Be there regularly, be fair, and keep "
        .. "the guild's charter. No experience needed: the officers will show you how it works."]))
    s:Finish()
end

local function build(page)
    ui.stack = GR.Stack(page)
    ui.stack:SetPoint("TOPLEFT", 40, -4)
    ui.stack:SetPoint("BOTTOMRIGHT", -60, 8)
end

ns.Window.AddPage({ section = "officers", key = "recruit", title = "Recruitment", order = 20, build = build, show = fill })
