----------------------------------------------------------------------
-- Angry Owl Nest - Character section
--   My characters  this account's player and every sheet
--   Profile        tags per character (Raider, PvP, Crafter...)
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L

local view
ns.Window.AddPage({ section = "character", key = "mine", title = "My characters", order = 10,
    build = function(f) view = ns.PlayerView.Create(f, { mine = true }) end,
    show = function(_, args) view.Show(args) end })

----------------------------------------------------------------------
-- Profile: tags per character (pick a character, then its tags)
----------------------------------------------------------------------
local tagButtons, charButtons = {}, {}
local prof = { key = nil }
local pui = {}

-- My characters in this guild (the one I play first).
local function myChars()
    local who = ns.Characters.Me()
    local guild = ns.Guild.Name()
    local out = {}
    if who then out[1] = { key = who.key, name = who.name } end
    local rest = {}
    for key, c in pairs(ns.Characters.Mine()) do
        if (not who or key ~= who.key) and c.guild == guild then rest[#rest + 1] = { key = key, name = c.name or key } end
    end
    table.sort(rest, function(a, b) return a.name < b.name end)
    for _, c in ipairs(rest) do out[#out + 1] = c end
    return out
end

local fillProfile
local function fillChars()
    local chars = myChars()
    local found = false
    for _, c in ipairs(chars) do if c.key == prof.key then found = true end end
    if not found then prof.key = chars[1] and chars[1].key end
    for _, b in ipairs(charButtons) do b:Hide() end
    local prev
    for i, c in ipairs(chars) do
        local b = charButtons[i]
        if not b then
            b = W.Button(pui.chars, "", "ghost", function(self)
                prof.key = self.key
                fillProfile()
            end)
            b:SetHeight(26)
            charButtons[i] = b
        end
        b.key = c.key
        local tags = ns.Characters.TagText(ns.Characters.Tags(c.key))
        b.label:SetText(c.name .. (tags ~= "" and Theme.Hex("goldPale", "  " .. tags) or ""))
        b:SetWidth(math.min(300, (b.label:GetStringWidth() or 100) + 28))
        b:ClearAllPoints()
        if not prev then b:SetPoint("TOPLEFT")
        elseif (i - 1) % 3 == 0 then b:SetPoint("TOPLEFT", charButtons[i - 3], "BOTTOMLEFT", 0, -6)
        else b:SetPoint("LEFT", prev, "RIGHT", 6, 0) end
        b:SetBorderColor(c.key == prof.key and "gold" or "line")
        b.label:SetTextColor(Theme.Color(c.key == prof.key and "gold" or "ink"))
        b:Show()
        prev = b
    end
end

fillProfile = function()
    fillChars()
    local mine = {}
    for _, t in ipairs(ns.Characters.Tags(prof.key)) do mine[t] = true end
    for t, b in pairs(tagButtons) do
        b:SetBorderColor(mine[t] and "gold" or "line")
        b.label:SetTextColor(Theme.Color(mine[t] and "gold" or "ink"))
    end
end

local function buildProfile(page)
    local h = W.Text(page, "heading", "gold")
    h:SetPoint("TOPLEFT", 24, -16)
    h:SetText(L["Tags of my characters"])
    local intro = W.Text(page, "body", "inkMuted")
    intro:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -8)
    intro:SetWidth(600)
    intro:SetWordWrap(true)
    intro:SetText(L["Pick a character, then what it is for: your raider, your PvP character, your crafter... The guild sees it in the roster and can filter by tag."])
    pui.chars = CreateFrame("Frame", nil, page)
    pui.chars:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -14)
    pui.chars:SetSize(640, 90)
    local h2 = W.Text(page, "label", "inkMuted")
    h2:SetPoint("TOPLEFT", pui.chars, "BOTTOMLEFT", 0, -4)
    h2:SetText(L["Its tags"])
    local prev, rowStart
    for i, t in ipairs(ns.Characters.TAGS) do
        local b = W.Button(page, ns.Characters.TagLabel(t), "ghost", function()
            ns.Characters.ToggleTag(t, prof.key)
            fillProfile()
        end)
        b:SetSize(130, 30)
        if i == 1 then
            b:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -8)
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
