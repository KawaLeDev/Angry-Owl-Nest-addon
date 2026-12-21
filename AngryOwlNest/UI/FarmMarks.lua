----------------------------------------------------------------------
-- Angry Owl Nest - Guild farm marks on screen (D106)
-- Logic and data: Modules/FarmMarks.lua. Here, what the player sees:
--   * mob tooltip: "<owl> Guild farm target : Rugged Leather";
--   * kill on sight: the same stamp in RED + "Kill on sight" over an enemy player on the list;
--   * the owl stamp + gold "Guild target" over the mob's name plate (the game hides name plates from
--     add-ons inside dungeons and raids: tooltip and toast still work);
--   * toast the first time you target such a mob in a session;
--   * default bags and bank: gold halo + owl on a wanted item.
-- Bag add-ons (Bagnon, ...) draw their own slots: only the item tooltip
-- line shows there. Nothing here is a protected action.
----------------------------------------------------------------------
local _, ns = ...
local Bus, L = ns.Bus, ns.L
local FM = ns.FarmMarks
local UI = ns:Module("FarmMarksUI", { deps = { "FarmMarks", "Tooltips" } })

local GOLD = { 0.80, 0.62, 0.26 }
local weak = { __mode = "k" }

----------------------------------------------------------------------
-- Tooltip
----------------------------------------------------------------------
local function onUnit(tooltip, data)
    if tooltip ~= GameTooltip then return end
    local npc = FM.NpcOfGuid(data and data.guid)
    if not npc and tooltip.GetUnit then
        local _, unit = tooltip:GetUnit()
        if unit and ns.Util.Readable(unit) then npc = FM.NpcOfUnit(unit) end
    end
    local line = npc and FM.UnitLine(npc)
    if line then
        tooltip:AddLine(line, 1, 1, 1, true)
        tooltip:Show()
    end
end

----------------------------------------------------------------------
-- Name plates
----------------------------------------------------------------------
local plateMarks = setmetatable({}, weak)     -- [plate] = our frame
local plateOfUnit = {}                         -- [unit token] = plate

local function plateFor(unit)
    if not (_G.C_NamePlate and _G.C_NamePlate.GetNamePlateForUnit) then return nil end
    local ok, plate = pcall(_G.C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or type(plate) ~= "table" then return nil end
    -- Forbidden plates (dungeons, raids) cannot be touched by add-ons.
    if plate.IsForbidden and plate:IsForbidden() then return nil end
    return plate
end

local function markPlate(unit)
    local plate = plateFor(unit)
    if not plate then return end
    plateOfUnit[unit] = plate
    local npc = FM.NpcOfUnit(unit)
    local want = npc and FM.ItemsOfNpc(npc)
    local f = plateMarks[plate]
    if not want then
        if f then f:Hide() end
        return
    end
    if not f then
        f = CreateFrame("Frame", nil, plate)
        f:SetSize(28, 28)
        f:SetPoint("BOTTOM", plate, "TOP", -30, 0)   -- stamp + words centred together
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetAllPoints()
        t:SetTexture(FM.ICON)
        -- Gold words under the stamp (ring lettering is unreadable at 28 px).
        local label = f:CreateFontString(nil, "OVERLAY")
        label:SetFont(ns.Theme.FONT_HEADING, 10, "OUTLINE")
        label:SetTextColor(GOLD[1], GOLD[2], GOLD[3], 1)
        label:SetPoint("LEFT", f, "RIGHT", 2, 0)
        label:SetText(L["Guild target"])
        plateMarks[plate] = f
    end
    f:Show()
end

-- Kill on sight (Kawa 2026-12-21): the same stamp in red + "Kill on sight" over an
-- enemy player on the guild's list (open world; instance plates are forbidden).
local RED = { 1, 0.22, 0.18 }
local kosMarks = setmetatable({}, weak)       -- [plate] = our frame
local function markKos(unit)
    local plate = plateFor(unit)
    if not plate then return end
    plateOfUnit[unit] = plate
    local on = ns.Kos and ns.Store.Settings().kos and ns.Kos.EntryOfUnit(unit)
    local f = kosMarks[plate]
    if not on then
        if f then f:Hide() end
        return
    end
    if not f then
        f = CreateFrame("Frame", nil, plate)
        f:SetSize(30, 30)
        f:SetPoint("BOTTOM", plate, "TOP", -34, 0)
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetAllPoints()
        t:SetTexture(FM.ICON)
        t:SetDesaturated(true)                    -- grey, then tinted: a clean red stamp
        t:SetVertexColor(RED[1], RED[2], RED[3], 1)
        f.tex = t
        local label = f:CreateFontString(nil, "OVERLAY")
        label:SetFont(ns.Theme.FONT_HEADING, 11, "OUTLINE")
        label:SetTextColor(RED[1], RED[2], RED[3], 1)
        label:SetPoint("LEFT", f, "RIGHT", 2, 0)
        label:SetText(L["Kill on sight"])
        kosMarks[plate] = f
    end
    f:Show()
end
UI._MarkKos = markKos

local function unmarkPlate(unit)
    local plate = plateOfUnit[unit]
    plateOfUnit[unit] = nil
    if plate and plateMarks[plate] then plateMarks[plate]:Hide() end
    if plate and kosMarks[plate] then kosMarks[plate]:Hide() end
end

local function refreshPlates()
    for unit in pairs(plateOfUnit) do pcall(markPlate, unit); pcall(markKos, unit) end
end

----------------------------------------------------------------------
-- Target toast: once per mob kind and session
----------------------------------------------------------------------
local told = {}
local function onTarget()
    local npc = FM.NpcOfUnit("target")
    local want = npc and FM.ItemsOfNpc(npc)
    if not want or told[npc] then return end
    local ok, dead = pcall(UnitIsDead, "target")
    if ok and ns.Util.Readable(dead) and dead then return end
    told[npc] = true
    local okN, name = pcall(UnitName, "target")
    name = (okN and type(name) == "string" and ns.Util.Readable(name)) and name or L["This mob"]
    ns.Toast.Show(L["Guild farm target"],
        string.format(L["%s drops %s. The guild wants it: hand it to an officer."], name, FM.Names(want)),
        function() ns.Window.Show("guild", "farm") end)
end

----------------------------------------------------------------------
-- Bags and bank (default UI)
----------------------------------------------------------------------
local slotMarks = setmetatable({}, weak)       -- [item button] = our frame

local function itemAt(bag, slot)
    local get = (C_Container and C_Container.GetContainerItemID) or _G.GetContainerItemID
    if not get or type(bag) ~= "number" or type(slot) ~= "number" then return nil end
    local ok, id = pcall(get, bag, slot)
    return ok and type(id) == "number" and id or nil
end

local function slotOf(button, bag)
    local slot = button.GetID and button:GetID()
    if bag == nil and button.GetBagID then
        local ok, b = pcall(button.GetBagID, button)
        if ok then bag = b end
    end
    if bag == nil then
        local parent = button.GetParent and button:GetParent()
        bag = parent and parent.GetID and parent:GetID()
    end
    return bag, slot
end

local function markButton(button, bag)
    if type(button) ~= "table" or not button.GetID then return end
    local b, slot = slotOf(button, bag)
    local wanted = FM.Wanted(itemAt(b, slot))
    local f = slotMarks[button]
    if not wanted then
        if f then f:Hide() end
        return
    end
    if not f then
        f = CreateFrame("Frame", nil, button)
        f:SetAllPoints()
        f:SetFrameLevel((button:GetFrameLevel() or 0) + 5)
        local w = button:GetWidth() or 37
        if w < 10 then w = 37 end
        local halo = f:CreateTexture(nil, "OVERLAY")
        halo:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        halo:SetBlendMode("ADD")
        halo:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
        halo:SetSize(w * 1.8, w * 1.8)
        halo:SetPoint("CENTER", button, "CENTER", 0, 0)
        local owl = f:CreateTexture(nil, "OVERLAY")
        owl:SetTexture(FM.ICON)
        owl:SetSize(16, 16)
        owl:SetPoint("TOPLEFT", button, "TOPLEFT", -3, 3)
        slotMarks[button] = f
    end
    f:Show()
end

-- Every item button of a bag frame (retail-style or classic-style default bags).
local function eachButton(frame, fn)
    if frame.EnumerateValidItems then
        local ok = pcall(function()
            for _, b in frame:EnumerateValidItems() do fn(b) end
        end)
        if ok then return end
    end
    local name = frame.GetName and frame:GetName()
    if not name then return end
    for i = 1, 40 do
        local b = _G[name .. "Item" .. i]
        if not b then break end
        fn(b)
    end
end

local function refreshFrame(frame)
    if type(frame) ~= "table" or not (frame.IsShown and frame:IsShown()) then return end
    eachButton(frame, function(b) pcall(markButton, b) end)
end

local function bagFrames()
    local list = {}
    for i = 1, (_G.NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f then list[#list + 1] = f end
    end
    if _G.ContainerFrameCombinedBags then list[#list + 1] = _G.ContainerFrameCombinedBags end
    return list
end

local function refreshBank()
    if not (_G.BankFrame and _G.BankFrame:IsShown()) then return end
    for i = 1, (_G.NUM_BANKGENERIC_SLOTS or 28) do
        local b = _G["BankFrameItem" .. i]
        if b then pcall(markButton, b, _G.BANK_CONTAINER or -1) end
    end
end

local function refreshBags()
    for _, f in ipairs(bagFrames()) do refreshFrame(f) end
    refreshBank()
end
UI._RefreshBags = refreshBags

local function hookBags()
    if not hooksecurefunc then return end
    if type(_G.ContainerFrame_Update) == "function" then
        hooksecurefunc("ContainerFrame_Update", function(frame) refreshFrame(frame) end)
    end
    for _, f in ipairs(bagFrames()) do
        if type(f.UpdateItems) == "function" then
            hooksecurefunc(f, "UpdateItems", function(frame) refreshFrame(frame) end)
        end
        if f.HookScript then f:HookScript("OnShow", function(frame) ns.After(0, function() refreshFrame(frame) end) end) end
    end
end

----------------------------------------------------------------------
function UI:OnEnable()
    local P = _G.TooltipDataProcessor
    local E = _G.Enum and _G.Enum.TooltipDataType
    if P and P.AddTooltipPostCall and E and E.Unit then
        P.AddTooltipPostCall(E.Unit, function(tooltip, data)
            local ok, err = pcall(onUnit, tooltip, data)
            if not ok then ns.Log("error", "farm tooltip: %s", tostring(err)) end
        end)
    end
    Bus.On("NAME_PLATE_UNIT_ADDED", function(_, unit) pcall(markPlate, unit); pcall(markKos, unit) end)
    Bus.On("Kos.Changed", function() ns.Coalesce("kosmarks.plates", 0.5, function() pcall(refreshPlates) end) end)
    Bus.On("NAME_PLATE_UNIT_REMOVED", function(_, unit) pcall(unmarkPlate, unit) end)
    Bus.On("PLAYER_TARGET_CHANGED", function() pcall(onTarget) end)
    local ok, err = pcall(hookBags)
    if not ok then ns.Log("error", "farm bags: %s", tostring(err)) end
    Bus.On("BAG_UPDATE_DELAYED", function() ns.Coalesce("farmmarks.bags", 0.2, refreshBags) end)
    Bus.On("BANKFRAME_OPENED", function() ns.After(0, refreshBank) end)
    Bus.On("PLAYERBANKSLOTS_CHANGED", function() ns.Coalesce("farmmarks.bank", 0.2, refreshBank) end)
    Bus.On("FarmMarks.Changed", function()
        ns.Coalesce("farmmarks.all", 0.5, function()
            pcall(refreshPlates)
            refreshBags()
        end)
    end)
end
