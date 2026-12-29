----------------------------------------------------------------------
-- Angry Owl Nest - Raid loot in the looter's own bags (D156)
--
-- Kawa 2026-12-29: the master looter takes the items, the raid keeps moving,
-- the rolls come later and the item is traded to the winner. This file:
--   finds     the items of tonight's list in my bags, with the time the game
--             leaves to trade them (its own tooltip line, never our guess);
--             an item I can still trade that is missing from the list is added
--   remembers the items still in my bags through a /reload (this computer only)
--   notes     a finished trade by itself: who got the item
--   puts      the item in the open trade window, on a click
-- The rules of rolls and history stay in Modules/MasterLoot.lua.
----------------------------------------------------------------------
local _, ns = ...
local Util, Bus, Store = ns.Util, ns.Bus, ns.Store
local ML = ns.MasterLoot
local Bags = ns:Module("LootBags", { deps = { "MasterLoot" } })
ns.LootBags = Bags

Bags.KEEP = 5 * 3600                -- seconds an item is remembered; the game's own timer decides

local function idOf(link)
    return type(link) == "string" and Util.Readable(link) and tonumber(link:match("item:(%d+)")) or nil
end

----------------------------------------------------------------------
-- The time left to trade
----------------------------------------------------------------------
-- "You may trade this item with players that were also eligible to loot this item for the next %s."
local function tradePattern()
    local f = _G.BIND_TRADE_TIME_REMAINING
    if type(f) ~= "string" then f = "You may trade this item with players that were also eligible to loot this item for the next %s." end
    return (f:gsub("([%(%)%.%-%+%[%]%?%*%^%$])", "%%%1"):gsub("%%s", "(.+)"))
end

-- "1 hour 43 min" (the game's words), true when it may be traded but the time is not readable, or nil.
function Bags.TimeLeft(bag, slot)
    local get = C_TooltipInfo and C_TooltipInfo.GetBagItem
    if not get then return nil end
    local ok, data = pcall(get, bag, slot)
    if not (ok and type(data) == "table" and type(data.lines) == "table") then return nil end
    local kind = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.TradeTimeRemaining
    local pattern = tradePattern()
    for _, line in ipairs(data.lines) do
        local text = line.leftText
        if Util.Readable(text) and type(text) == "string" then
            local left = text:match(pattern)
            if left then return (left:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
        end
        if kind and Util.Readable(line.type) and line.type == kind then return true end
    end
    return nil
end

-- What my bags hold: { [item id] = { { bag, slot, link, left, bound } } }, and how many items in all.
local function read()
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return nil, 0 end
    local wanted = {}
    for _, d in ipairs(ML.Drops()) do wanted[d.id] = true end
    local out, total = {}, 0
    for bag = 0, (_G.NUM_BAG_SLOTS or 4) do
        local okN, n = pcall(C.GetContainerNumSlots, bag)
        for slot = 1, (okN and tonumber(n) or 0) do
            local ok, info = pcall(C.GetContainerItemInfo, bag, slot)
            local id = ok and type(info) == "table" and Util.Readable(info.itemID) and info.itemID or nil
            if id then
                total = total + 1
                local bound = info.isBound == true
                if wanted[id] or (bound and (info.quality or 0) >= ML.MIN_QUALITY) then
                    local left = Bags.TimeLeft(bag, slot)
                    out[id] = out[id] or {}
                    table.insert(out[id], { bag = bag, slot = slot, link = info.hyperlink, quality = info.quality, left = left, bound = bound })
                end
            end
        end
    end
    -- The copies still tradable first: an old one of mine is not the raid's.
    for _, list in pairs(out) do
        table.sort(list, function(a, b)
            local x, y = a.left ~= nil or not a.bound, b.left ~= nil or not b.bound
            if x ~= y then return x end
            if a.bag ~= b.bag then return a.bag < b.bag end
            return a.slot < b.slot
        end)
    end
    return out, total
end

----------------------------------------------------------------------
-- What I keep for myself: not to hand out again
----------------------------------------------------------------------
local own = {}                      -- { { id, at } }
function Bags.Own(id) own[#own + 1] = { id = id, at = Util.Now() } end
local function ownCount(id)
    local n = 0
    for _, x in ipairs(own) do if x.id == id and Util.Now() - x.at < Bags.KEEP then n = n + 1 end end
    return n
end

----------------------------------------------------------------------
-- The scan
----------------------------------------------------------------------
local function tradable(copy) return copy.left ~= nil or not copy.bound end

function Bags.Scan()
    if ML.IsDemo() then return end
    local mine = false
    for _, d in ipairs(ML.Drops()) do mine = mine or d.bag == true end
    local looter = ML.IsLooter()
    if not (mine or looter) then return end
    local held, total = read()
    if not held then return end
    local changed = false
    local byId = {}
    for _, d in ipairs(ML.Drops()) do
        if d.state ~= "given" and not d.pending then
            byId[d.id] = byId[d.id] or {}
            table.insert(byId[d.id], d.bag and 1 or #byId[d.id] + 1, d)
        end
    end
    local lost = {}
    for id, list in pairs(byId) do
        local copies = held[id] or {}
        local skip = ownCount(id)
        local at = 0
        for _, d in ipairs(list) do
            local copy = copies[at + 1]
            -- My own copies are used up last: they are behind the tradable ones.
            if copy and at + 1 > #copies - skip then copy = nil end
            if copy and (d.bag or (tradable(copy) and not ML.OnCorpse(id))) then
                at = at + 1
                local left = type(copy.left) == "string" and copy.left or nil
                if d.left ~= left or not d.bag or d.gone then changed = true end
                d.bag, d.left, d.gone, d.where, d.restored = true, left, nil, { copy.bag, copy.slot }, nil
            elseif d.bag then
                if d.restored and total > 0 then lost[#lost + 1] = d
                elseif not d.gone then d.gone, d.left, d.where, changed = true, nil, nil, true end
            end
        end
    end
    for _, d in ipairs(lost) do ML.Forget(d); changed = true end
    -- Raid loot in my bags that the list does not know (the window was off, a lost connection).
    if looter then
        for id, copies in pairs(held) do
            local n = 0
            for _, c in ipairs(copies) do if c.left then n = n + 1 end end
            local extra = n - ownCount(id) - #(byId[id] or {})
            for i = 1, extra do
                local c = copies[#(byId[id] or {}) + i]
                if c and c.link then
                    local d = ML._AddDrop(id, c.link, c.quality, nil, { [id] = 99 })
                    d.bag, d.left, d.where = true, type(c.left) == "string" and c.left or nil, { c.bag, c.slot }
                    changed = true
                end
            end
        end
    end
    if changed then Bus.Emit("MasterLoot.Drops") end
end
local function soon() ns.Coalesce("lootbags.scan", 1, function() Bags.Scan() end) end

----------------------------------------------------------------------
-- Through a /reload
----------------------------------------------------------------------
local restored = false
local function save()
    if not restored then return end
    local list = {}
    for _, d in ipairs(ML.Drops()) do
        if d.bag and d.state ~= "given" and not d.demo then
            local rolled = d.state == "rolled"
            list[#list + 1] = { id = d.id, link = d.link, quality = d.quality, boss = d.boss, instance = d.instance, at = d.at,
                winner = rolled and d.winner or nil, roll = rolled and d.roll or nil, bonus = rolled and d.bonus or nil,
                kind = rolled and d.kind or nil, rolls = rolled and Util.Copy(d.rolls) or nil, told = d.told }
        end
    end
    Store.Account().lootBags = (#list > 0 or #own > 0) and { me = ns.Transport.MyKey(), list = list, own = own } or nil
end
Bags._Save = save

function Bags.Restore()
    restored = true
    local s = Store.Account().lootBags
    if type(s) ~= "table" or type(s.list) ~= "table" or s.me ~= ns.Transport.MyKey() then return end
    local now = Util.Now()
    own = {}
    for _, x in ipairs(type(s.own) == "table" and s.own or {}) do
        if type(x) == "table" and x.id and now - (tonumber(x.at) or 0) < Bags.KEEP then own[#own + 1] = x end
    end
    for _, x in ipairs(s.list) do
        if type(x) == "table" and tonumber(x.id) and type(x.link) == "string" and now - (tonumber(x.at) or 0) < Bags.KEEP then
            local d = ML._AddDrop(x.id, x.link, x.quality, x.boss, { [x.id] = 99 })
            d.instance, d.at, d.bag, d.restored, d.told = x.instance, x.at, true, true, x.told
            if x.winner and type(x.rolls) == "table" then
                d.state, d.winner, d.roll, d.bonus, d.kind, d.rolls = "rolled", x.winner, x.roll, x.bonus, x.kind, x.rolls
            end
        end
    end
    soon()
end

----------------------------------------------------------------------
-- The trade window
----------------------------------------------------------------------
local trade                         -- { partner, ids }

-- Is the trade window open with this player?
function Bags.TradeWith(name)
    return trade ~= nil and trade.partner ~= nil and name ~= nil and ML.SameName(trade.partner, name)
end

local function snapshot()
    if not trade or (TradeFrame and TradeFrame.IsShown and not TradeFrame:IsShown()) or not GetTradePlayerItemLink then return end
    local ids = {}
    for i = 1, 6 do                 -- slot 7 is "will not be traded"
        local id = idOf(GetTradePlayerItemLink(i))
        if id then ids[#ids + 1] = id end
    end
    trade.ids = ids
end

local function traded()
    local t = trade
    trade = nil
    if not (t and t.partner) then return end
    for _, id in ipairs(t.ids) do
        local best, score
        for _, d in ipairs(ML.Drops()) do
            if d.id == id and d.bag and d.state ~= "given" then
                local s = d.winner and (ML.SameName(d.winner, t.partner) and 3 or 1) or 2
                if not best or s > score then best, score = d, s end
            end
        end
        if best then ML.Traded(best, t.partner) end
    end
end

-- Put a drop in the open trade window (a click). Returns true, or false and why.
function Bags.PutInTrade(d)
    if not trade then return false, "Open a trade with the winner first." end
    Bags.Scan()
    local C, at = C_Container, d.where
    local slot = TradeFrame_GetAvailableSlot and TradeFrame_GetAvailableSlot()
    if not (at and slot and C and C.PickupContainerItem and ClickTradeButton) then
        return false, "Put it in the trade yourself: right-click it in your bags."
    end
    if CursorHasItem and CursorHasItem() then return false, "Your mouse already holds an item." end
    local ok = pcall(function() C.PickupContainerItem(at[1], at[2]); ClickTradeButton(slot) end)
    if not ok then return false, "Put it in the trade yourself: right-click it in your bags." end
    return true
end

function Bags:OnEnable()
    ns.After(4, function() Bags.Restore() end)
    Bus.On("BAG_UPDATE_DELAYED", soon)
    Bus.On("LOOT_CLOSED", soon)
    Bus.On("MasterLoot.Drops", function() ns.Coalesce("lootbags.save", 2, save) end)
    Bus.On("TRADE_SHOW", function()
        trade = { partner = Util.UnitName("NPC"), ids = {} }
        Bus.Emit("MasterLoot.Drops")
    end)
    for _, ev in ipairs({ "TRADE_PLAYER_ITEM_CHANGED", "TRADE_ACCEPT_UPDATE" }) do Bus.On(ev, function() pcall(snapshot) end) end
    Bus.On("UI_INFO_MESSAGE", function(_, _, msg)
        if trade and Util.Readable(msg) and ERR_TRADE_COMPLETE and msg == ERR_TRADE_COMPLETE then traded() end
    end)
    -- The "complete" message can come just after the window closed.
    Bus.On("TRADE_CLOSED", function()
        local t = trade
        ns.After(1.5, function() if trade == t then trade = nil; Bus.Emit("MasterLoot.Drops") end end)
    end)
end

function Bags._Reset() own, trade, restored = {}, nil, true end
