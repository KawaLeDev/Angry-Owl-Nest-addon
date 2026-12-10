----------------------------------------------------------------------
-- Angry Owl Nest - Character section
--   My characters  this account's player and every sheet
--   Profile        my tags (Raider, PvP, PvE...), shared on all my characters
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L

local view
ns.Window.AddPage({ section = "character", key = "mine", title = "My characters", order = 10,
    build = function(f) view = ns.PlayerView.Create(f, { mine = true }) end,
    show = function(_, args) view.Show(args) end })

----------------------------------------------------------------------
-- Profile: my tags
----------------------------------------------------------------------
local tagButtons = {}

local function fillProfile()
    local mine = {}
    for _, t in ipairs(ns.Characters.Tags()) do mine[t] = true end
    for t, b in pairs(tagButtons) do
        b:SetBorderColor(mine[t] and "gold" or "line")
        b.label:SetTextColor(Theme.Color(mine[t] and "gold" or "ink"))
    end
end

local function buildProfile(page)
    local h = W.Text(page, "heading", "gold")
    h:SetPoint("TOPLEFT", 24, -16)
    h:SetText(L["My tags"])
    local intro = W.Text(page, "body", "inkMuted")
    intro:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8)
    intro:SetWidth(560)
    intro:SetWordWrap(true)
    intro:SetText(L["Tell the guild what you like to do. Your tags are shown in the roster, on all your characters, and anyone can filter the roster by tag."])
    local prev, rowStart
    for i, t in ipairs(ns.Characters.TAGS) do
        local b = W.Button(page, ns.Characters.TagLabel(t), "ghost", function()
            ns.Characters.ToggleTag(t)
            fillProfile()
        end)
        b:SetSize(130, 30)
        if i == 1 then
            b:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -16)
            rowStart = b
        elseif (i - 1) % 4 == 0 then
            b:SetPoint("TOPLEFT", rowStart, "BOTTOMLEFT", 0, -8)
            rowStart = b
        else
            b:SetPoint("LEFT", prev, "RIGHT", 8, 0)
        end
        tagButtons[t] = b
        prev = b
    end
end

ns.Window.AddPage({ section = "character", key = "profile", title = "Profile", order = 20,
    build = buildProfile, show = fillProfile })
