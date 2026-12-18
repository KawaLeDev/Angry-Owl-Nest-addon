----------------------------------------------------------------------
-- Angry Owl Nest - Guild farm marks (D106)
--
-- What the guild farm list wants, shown where the player already looks:
--   * a mob that drops a wanted item: owl line in its tooltip, owl stamp over its
--     name plate (open world; the game hides plates inside instances), and
--     a toast the first time you target it in a session;
--   * a wanted item in the default bags: gold halo + owl on the slot.
-- Wanted = an open farm goal (not closed, not yet complete).
-- Mob -> item comes from Data/Drops.lua (AllTheThings' WoW Forever
-- database, MIT). Items with no named mob (world drops "any mob level
-- 40-50", instance trash drops) cannot be marked on a mob.
-- Read only: nothing is shared, nothing goes to chat.
----------------------------------------------------------------------
local _, ns = ...
local Util, Bus = ns.Util, ns.Bus
local FarmMarks = ns:Module("FarmMarks", { deps = { "Farm" } })
ns.FarmMarks = FarmMarks

FarmMarks.ICON = "Interface\\AddOns\\AngryOwlNest\\Media\\Mark"  -- the stamp's inner disc (owl + 2 gold rings), Kawa 2026-12-18

local function drops() return (ns.DropData and ns.DropData.items) or {} end

-- cache = { items = { [itemID] = goal }, npcs = { [npcID] = { itemID, ... } } }
local cache
local function invalidate()
    cache = nil
    Bus.Emit("FarmMarks.Changed")
end
FarmMarks._Invalidate = invalidate

local function build()
    local items, npcs = {}, {}
    if ns.Guild.InGuild() then
        for _, g in ipairs(ns.Farm.Goals()) do
            if not g.closed and (g.have or 0) < g.want and not items[g.item] then
                items[g.item] = g
                for _, npc in ipairs(drops()[g.item] or {}) do
                    npcs[npc] = npcs[npc] or {}
                    table.insert(npcs[npc], g.item)
                end
            end
        end
    end
    cache = { items = items, npcs = npcs }
    return cache
end
local function ensure() return cache or build() end

function FarmMarks.On() return ns.Store.Settings().farmMarks ~= false end

-- The open goal for this item, or nil.
function FarmMarks.Wanted(itemID)
    if type(itemID) ~= "number" or not FarmMarks.On() then return nil end
    return ensure().items[itemID]
end

-- The wanted items this creature drops (list of item ids), or nil.
function FarmMarks.ItemsOfNpc(npcID)
    if type(npcID) ~= "number" or not FarmMarks.On() then return nil end
    return ensure().npcs[npcID]
end

-- NPC id from a unit GUID ("Creature-0-...-<npc>-..."), or nil. Secret = nil.
function FarmMarks.NpcOfGuid(guid)
    if type(guid) ~= "string" or not Util.Readable(guid) then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind ~= "Creature" then return nil end
    return tonumber(id)
end

function FarmMarks.NpcOfUnit(unit)
    if type(unit) ~= "string" or not UnitGUID then return nil end
    local ok, guid = pcall(UnitGUID, unit)
    return ok and FarmMarks.NpcOfGuid(guid) or nil
end

local function itemName(itemID)
    local get = (C_Item and C_Item.GetItemNameByID) or GetItemInfo
    local ok, name = pcall(get or function() end, itemID)
    if ok and type(name) == "string" and Util.Readable(name) then return name end
    return nil
end

-- "Rugged Leather, Thick Hide" (names the game knows yet; others "an item on the list").
function FarmMarks.Names(list, max)
    max = max or 3
    local out = {}
    for i = 1, math.min(#list, max) do out[#out + 1] = itemName(list[i]) or ns.L["an item on the list"] end
    local text = table.concat(out, ", ")
    if #list > max then text = text .. string.format(" +%d", #list - max) end
    return text
end

-- The tooltip line for a creature, or nil.
function FarmMarks.UnitLine(npcID)
    local list = FarmMarks.ItemsOfNpc(npcID)
    if not list then return nil end
    return string.format("|T%s:16:16|t ", FarmMarks.ICON)
        .. ns.Theme.Hex("gold", ns.L["Guild farm target"] .. " : ")
        .. ns.Theme.Hex("goldPale", FarmMarks.Names(list))
end

-- The tooltip line for an item, or nil.
function FarmMarks.ItemLine(itemID)
    local g = FarmMarks.Wanted(itemID)
    if not g then return nil end
    return string.format("|T%s:16:16|t ", FarmMarks.ICON)
        .. ns.Theme.Hex("gold", ns.L["The guild wants this"] .. " : ")
        .. string.format("%d / %d", g.have or 0, g.want)
end

function FarmMarks:OnEnable()
    Bus.On("Farm.Changed", invalidate)
    Bus.On("Guild.Changed", invalidate)
end
