----------------------------------------------------------------------
-- Angry Owl Nest - Esc > Options > AddOns > Angry Owl Nest (Kawa, 2026-12-13)
--
-- The game's own options list gets an "Angry Owl Nest" entry that shows
-- the add-on's Settings page (UI/Pages/Settings.lua): same toggles, same
-- saves (every click saves at once), plus a button to open the add-on.
--
-- The Forever client is the modern one (Interface 16001): the Settings API
-- (Settings.RegisterCanvasLayoutCategory + Settings.RegisterAddOnCategory)
-- is there, as Forever add-ons such as "Forever SettingsSearch" use it.
-- InterfaceOptions_AddCategory is only a fallback for older clients.
----------------------------------------------------------------------
local _, ns = ...
local W, L = ns.Widgets, ns.L
local Options = {}
ns.Options = Options

local panel

local function build(f)
    local title = W.Text(f, "display", "gold")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(ns.Brand and ns.Brand.title or "Angry Owl Nest")
    local open = W.Button(f, L["Open Angry Owl Nest"], "primary", function()
        if SettingsPanel and SettingsPanel.Close then pcall(SettingsPanel.Close, SettingsPanel, true)
        elseif HideUIPanel and SettingsPanel then HideUIPanel(SettingsPanel) end
        ns.Window.Show()
    end)
    open:SetSize(200, 26)
    open:SetPoint("LEFT", title, "RIGHT", 16, 0)
    local body = CreateFrame("Frame", nil, f)
    body:SetPoint("TOPLEFT", 0, -50)
    body:SetPoint("BOTTOMRIGHT", 0, 0)
    ns.SettingsPage.Build(body)
end

function Options.Register()
    if panel then return true end
    local modern = Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory
    if not (modern or InterfaceOptions_AddCategory) then return false end
    panel = CreateFrame("Frame", "AngryOwlNestOptions")
    panel.name = "Angry Owl Nest"
    panel:Hide()
    local built
    panel:SetScript("OnShow", function(self)
        if not built then
            built = true
            W.Safe(build)(self)
        end
        ns.SettingsPage.Refresh()
    end)
    if modern then
        local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, panel, panel.name)
        if ok and cat then
            pcall(Settings.RegisterAddOnCategory, cat)
            Options.category = cat
            return true
        end
    end
    if InterfaceOptions_AddCategory then
        return pcall(InterfaceOptions_AddCategory, panel)
    end
    return false
end

-- /nest options: open that entry directly.
function Options.Open()
    if Options.category and Settings and Settings.OpenToCategory then
        local id = Options.category.GetID and Options.category:GetID() or Options.category.ID
        pcall(Settings.OpenToCategory, id)
        return true
    end
    return false
end

ns.Bus.On("PLAYER_LOGIN", function() Options.Register() end)
