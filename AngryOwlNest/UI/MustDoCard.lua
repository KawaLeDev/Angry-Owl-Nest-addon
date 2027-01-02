----------------------------------------------------------------------
-- Angry Owl Nest - The small card that stays on the screen (D166)
--
-- While something must be filled in (Modules/MustDo.lua) and the window is
-- closed: one gold card at the top of the screen saying what; a click opens
-- the page. It can be dragged. It goes away by itself when everything is
-- filled in, and during fights, instances and raid groups.
----------------------------------------------------------------------
local _, ns = ...
local W, L = ns.Widgets, ns.L
local Card = {}
ns.MustDoCard = Card

local f
local function build()
    local c = CreateFrame("Button", nil, UIParent)
    c:SetSize(400, 58)
    W.Box(c, "surface", "gold", "md")
    ns.RollCard.Movable(c, "mustDoCard", "TOP", 0, -84)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetTexture(ns.Brand.emblem)
    c.icon:SetSize(42, 42)
    c.icon:SetPoint("LEFT", 10, 0)
    c.title = W.Text(c, "heading", "gold")
    c.title:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 10, -4)
    c.title:SetPoint("RIGHT", -10, 0)
    c.title:SetJustifyH("LEFT")
    c.text = W.Text(c, "body", "ink")
    c.text:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -5)
    c.text:SetPoint("RIGHT", -10, 0)
    c.text:SetJustifyH("LEFT")
    c.text:SetWordWrap(false)
    c:SetScript("OnClick", W.Safe(function() ns.Window.Show("character", "mustdo") end))
    c:Hide()
    f = c
end

-- Title and line of the card, or nil.
function Card.Text()
    local M = ns.MustDo
    local list = M.Locked() and M.List() or {}
    if #list == 0 then return nil end
    local parts = {}
    for _, k in ipairs(list) do
        if k == "spec" then parts[#parts + 1] = L["your spec"]
        elseif k == "week" then parts[#parts + 1] = L["your usual week"]
        else
            local raids = M.Raids()
            if #list == 1 then
                local more = #raids > 1 and string.format(L[" (+%d)"], #raids - 1) or ""
                return L["A RAID WAITS FOR YOUR ANSWER: CLICK HERE"], raids[1].title .. ", " .. ns.Events.When(raids[1].at) .. more
            end
            parts[#parts + 1] = string.format(#raids > 1 and L["%d raids to answer"] or L["%d raid to answer"], #raids)
        end
    end
    return L["THE GUILD NEEDS THIS FROM YOU: CLICK HERE"], table.concat(parts, ", ")
end

function Card.Refresh()
    local title, text = Card.Text()
    local win = _G.AngryOwlNestWindow
    if not title or (win and win:IsShown()) then
        if f then f:Hide() end
        return false
    end
    if not f then build() end
    f.title:SetText(title)
    f.text:SetText(text)
    f:Show()
    return true
end
function Card._Reset() f = nil end             -- tests
function Card.Shown() return f ~= nil and f:IsShown() end

local function soon() ns.Coalesce("mustdo.card", 0.3, Card.Refresh) end
-- Not before the login window had its chance (Window.LOGIN_DELAY).
ns.After(15, function()
    ns.Bus.On("MustDo.Changed", soon)
    ns.Bus.On("Window.Toggled", soon)
    soon()
end)
ns.Bus.On("PLAYER_REGEN_DISABLED", function() if f then f:Hide() end end)     -- a fight starts: gone at once
