----------------------------------------------------------------------
-- Angry Owl Nest - Minimap button (no library)
-- Left-click opens the window; drag moves the button around the minimap.
----------------------------------------------------------------------
local _, ns = ...
local L = ns.L
local MinimapButton = ns:Module("Minimap", { deps = { "Window" } })
ns.Minimap = MinimapButton

local button

local function place()
    local angle = math.rad(ns.Store.Settings().minimap.angle or 200)
    local radius = (Minimap:GetWidth() / 2) + 6
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function create()
    button = CreateFrame("Button", "AngryOwlNestMinimapButton", Minimap)
    button:SetSize(36, 36)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    -- The owl fills the whole button: it already has its own gold ring, so no
    -- grey Blizzard border around it.
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexture(ns.Brand.emblem)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    button:SetScript("OnClick", function() ns.Window.Toggle() end)
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            ns.Store.Settings().minimap.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
            place()
        end)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(ns.Brand.title, 0.83, 0.65, 0.28)
        GameTooltip:AddLine(L["Click: open. Drag: move."], 0.64, 0.61, 0.55)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function MinimapButton.Sync()
    if not Minimap then return end
    if not button then create() end
    place()
    button:SetShown(not ns.Store.Settings().minimap.hide)
end

function MinimapButton:OnEnable()
    if Minimap then MinimapButton.Sync() end
end
