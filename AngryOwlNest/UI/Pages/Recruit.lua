----------------------------------------------------------------------
-- Angry Owl Nest - Officers > Recruitment (Kawa, 2026-12-13)
-- The Officers button of the left menu opens the officers' tools for
-- officers, and this page for everyone else: the officer roles the guild is
-- looking for, in gold cards (docs/UI.md). Officers see it too, as a tab.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local GR = ns.GuideReader
local I = "Interface\\Icons\\"

-- Each role: icon, title, what the officer does. Kawa's list, in Kawa's order (2026-12-14).
local ROLES = {
    { "INV_Misc_Head_Dragon_01", "PVE OFFICER", "Leads raids and dungeons: prepares the group, explains the fights, "
        .. "calls the pulls." },
    { "INV_Sword_27", "PVP OFFICER", "Leads our world PvP and battlegrounds: calls the groups, keeps the kill on sight "
        .. "list alive, and gets the PvP players together." },
    { "Trade_BlackSmithing", "CRAFT OFFICER", "Looks after professions and the guild farm: who crafts what, "
        .. "consumables for raids, and help to level professions." },
    { "INV_Misc_Book_11", "ROLEPLAY OFFICER", "Brings the guild's story to life: roleplay events, gatherings and the "
        .. "guild's lore, and welcomes players who love roleplay." },
}

local ui = { role = nil }

-- Apply (Kawa 2026-12-14): pick a role, write a few lines, send. It goes to
-- the officers like an idea (Settings > Feedback), so nothing new to sync.
local APPLY_ROLES = { { "PvE officer", "PVE OFFICER" }, { "PvP officer", "PVP OFFICER" },
    { "Craft officer", "CRAFT OFFICER" }, { "Roleplay officer", "ROLEPLAY OFFICER" } }
local APPLY_H = 230
local PREFIX = "Application (%s): "
local function syncApply()
    for _, b in ipairs(ui.roleBtns or {}) do b:SetBorderColor(b.role == ui.role and "gold" or "line") end
end
local function apply()
    if not ui.role then ui.status:SetText(Theme.Hex("danger", L["Pick a role first."])); return end
    local text = ui.box:GetText() or ""
    if #ns.Util.CleanText(text, 300) < 10 then ui.status:SetText(Theme.Hex("danger", L["Write a few words about you first."])); return end
    local ok, err = ns.Feedback.Send(string.format(PREFIX, ui.role) .. text)
    if ok then
        ui.box:SetText("")
        ui.status:SetText(Theme.Hex("success", L["Sent to the officers. Thank you!"]))
    else
        ui.status:SetText(Theme.Hex("danger", L[err or "Not in a guild"]))
    end
end

local function fill()
    local s = ui.stack
    s:Begin()
    s:Card(I .. "INV_Crown_01", L["WE ARE LOOKING FOR OFFICERS"],
        L["Angry Owl grows, and the officers need help. Interested in one of the roles below? Apply "
            .. "here: the officers read it in the add-on."])
    s:Place(ui.card, APPLY_H)          -- first, so Apply shows without scrolling (Kawa 2026-12-23)
    for _, r in ipairs(ROLES) do s:Card(I .. r[1], L[r[2]], L[r[3]]) end
    s:Card(GR.CARD_ICON.tips, L["WHAT WE ASK"], Theme.Hex("goldPale", L["Be there regularly, be fair, and keep "
        .. "the guild's charter. No experience needed: the officers will show you how it works."]))
    s:Finish()
end

local function build(page)
    -- Apply card: placed in the flow, under the first card (fill).
    local card = CreateFrame("Frame", nil, page)
    W.Box(card, "glass", "lineGold", "md")
    ui.card = card
    local h = W.Text(card, "heading", "gold")
    h:SetPoint("TOPLEFT", 12, -10)
    h:SetText(L["APPLY"])
    ui.roleBtns = {}
    for _, r in ipairs(APPLY_ROLES) do
        local b = W.Button(card, L[r[1]], "ghost", function() ui.role = r[1]; syncApply() end)
        b.role = r[1]
        ui.roleBtns[#ui.roleBtns + 1] = b
    end
    for i, b in ipairs(ui.roleBtns) do
        b:SetSize(130, 24)
        if i == 1 then b:SetPoint("LEFT", h, "RIGHT", 16, 0) else b:SetPoint("LEFT", ui.roleBtns[i - 1], "RIGHT", 6, 0) end
    end
    card:SetScript("OnSizeChanged", function(self)
        local w = ((self:GetWidth() or 0) - 24 - (h:GetStringWidth() or 0) - 16 - 18) / 4
        for _, b in ipairs(ui.roleBtns) do b:SetWidth(math.max(80, math.min(130, w))) end
    end)
    -- One inviting line, a bigger box, Apply bottom-right (Kawa 2026-12-15).
    local invite = W.Text(card, "body", "goldPale")
    invite:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -14)
    invite:SetText(L["Tell us about yourself and why you'd like to join."])
    ui.box = W.TextArea(card, ns.Feedback.TEXT_MAX - 40)
    ui.box:SetPoint("TOPLEFT", invite, "BOTTOMLEFT", 0, -8)
    ui.box:SetPoint("RIGHT", -12, 0)
    ui.box:SetHeight(110)
    ui.send = W.Button(card, L["Apply"], "primary", apply)
    ui.send:SetSize(140, 30)
    ui.send:SetPoint("BOTTOMRIGHT", -12, 12)
    ui.status = W.Text(card, "body")
    ui.status:SetPoint("RIGHT", ui.send, "LEFT", -12, 0)
    ui.status:SetPoint("LEFT", 12, 0)
    ui.status:SetJustifyH("LEFT")
    ui.status:SetText("")
    syncApply()
    ui.stack = GR.Stack(page)
    ui.stack:SetPoint("TOPLEFT", 40, -4)
    ui.stack:SetPoint("BOTTOMRIGHT", -20, 8)
    ui.stack:HookScript("OnSizeChanged", function() ns.Coalesce("recruit.fit", 0.1, fill) end)
end

-- A Guild page since D86: the Officers menu is for officers only.
ns.Window.AddPage({ section = "guild", key = "recruit", title = "Recruitment", order = 5, group = "Home", build = build, show = fill })
