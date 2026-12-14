----------------------------------------------------------------------
-- Angry Owl Nest - "+1 point" pop-up (D47)
-- A small black and gold card at the top of the screen, with a short sound,
-- when a player earns a first-step point (Modules/Firsts.lua). Shows a few
-- seconds; several in a row wait their turn. Clicking it opens the Shop.
----------------------------------------------------------------------
local _, ns = ...
local W, L = ns.Widgets, ns.L
local Toast = {}
ns.Toast = Toast

Toast.SHOW = 5               -- seconds on screen
local queue, busy, frame = {}, false, nil

local function build()
    local f = CreateFrame("Button", nil, UIParent)
    f:SetSize(380, 76)
    f:SetPoint("TOP", 0, -150)
    f:SetFrameStrata("DIALOG")
    W.Box(f, "surface", "gold", "md")
    local owl = f:CreateTexture(nil, "ARTWORK")
    owl:SetTexture(ns.Brand.emblem)
    owl:SetSize(48, 48)
    owl:SetPoint("LEFT", 14, 0)
    f.title = W.Text(f, "title", "gold")
    f.title:SetPoint("TOPLEFT", owl, "TOPRIGHT", 12, -4)
    f.title:SetPoint("RIGHT", -12, 0)
    f.text = W.Text(f, "body", "ink")
    f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
    f.text:SetPoint("RIGHT", -12, 0)
    f.text:SetWordWrap(true)
    f.text:SetJustifyV("TOP")
    f:SetScript("OnClick", function(self)
        self:Hide()
        if self.onClick then self.onClick() elseif ns.Window then ns.Window.Show("character", "contribution") end
    end)
    f:Hide()
    return f
end

local function nextOne()
    local item = table.remove(queue, 1)
    if not item then busy = false; return end
    busy = true
    frame = frame or build()
    frame.title:SetText(item.title)
    frame.text:SetText(item.text)
    frame.onClick = item.onClick
    frame:Show()
    if PlaySound and SOUNDKIT then
        pcall(PlaySound, SOUNDKIT.IG_QUEST_LIST_COMPLETE or SOUNDKIT.READY_CHECK)
    end
    ns.After(Toast.SHOW, function()
        if frame then frame:Hide() end
        nextOne()
    end)
end

-- onClick (optional): what a click does; default opens the Shop.
function Toast.Show(title, text, onClick)
    queue[#queue + 1] = { title = title, text = text, onClick = onClick }
    if not busy then nextOne() end
end

ns.Bus.On("Firsts.Earned", function(_, ids, quiet)
    if quiet then return end
    for _, id in ipairs(ids) do
        local step = ns.Firsts.KNOWN[id]
        Toast.Show(L["+1 feather - GG!"], step and L[step.text] or "")
    end
end)

ns.Bus.On("Firsts.CaughtUp", function(_, n)
    Toast.Show(string.format(n > 1 and L["+%d feathers - GG!"] or L["+%d feather - GG!"], n),
        L["For what you already did with the add-on. See them in My panel > My feathers."])
end)

