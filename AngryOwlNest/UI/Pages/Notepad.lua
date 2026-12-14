----------------------------------------------------------------------
-- Angry Owl Nest - User > Notepad (D60, Kawa 2026-12-11)
-- A private notepad: one per account (all my characters see the same text).
-- Saved on this PC only, in the account's saved data; never shared.
----------------------------------------------------------------------
local _, ns = ...
local W, L = ns.Widgets, ns.L

local MAX = 20000
local area
ns.Notepad = { MAX = MAX }

local function build(page)
    local title = W.Text(page, "title", "gold")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L["My notepad"])
    local hint = W.Text(page, "small", "inkMuted")
    hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    hint:SetText(L["Only you see it, on all your characters. Saved as you type."])
    area = W.TextArea(page, MAX)
    area:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -12)
    area:SetPoint("BOTTOMRIGHT", 0, 0)
    ns.Notepad.area = area
    area.box:SetScript("OnTextChanged", function(self, userInput)
        if userInput then ns.Store.Account().notepad = self:GetText() or "" end
    end)
end

local function show()
    local text = ns.Store.Account().notepad
    area:SetText(type(text) == "string" and text or "")
end

ns.Window.AddPage({ section = "character", key = "notepad", title = "My notepad", order = 30, group = "Notes & settings", build = build, show = show })
