----------------------------------------------------------------------
-- Angry Owl Nest - Ledger (My hub > My economy, D164, Kawa 2026-12-31)
--
-- Every move of gold of my characters, line by line: what, which item, how
-- many, where, with whom. Plus what I craft, with what the materials cost.
-- The idea comes from the addon ForeverGold by WolfyAddons (its description
-- page only; none of its code was read or used).
--
-- Where gold comes from is worked out once, in Modules/Tax.lua ("Tax.Moved").
-- This module writes the lines and finds the item:
--   vendor     my bags before and after: what left was sold, what came was bought.
--              An item is named only when its vendor price explains the gold.
--   auction    sold: the invoice of the mail. Bought: the game's own purchase
--              event, else the invoice of the mail that brings the item.
--   crafting   the recipe I cast, priced at that moment (an estimate, never
--              counted as gold)
-- No auction house or vendor function is hooked: hooking such functions can make
-- the game refuse other addons (seen with guild bank deposits, D131).
--
-- Everything stays on this computer (account.ledger, account.purse); nothing here is shared.
----------------------------------------------------------------------
local _, ns = ...
local Util, Bus, Store = ns.Util, ns.Bus, ns.Store
local Ledger = ns:Module("Ledger", { deps = { "Tax", "Economy", "Crafting" } })
ns.Ledger = Ledger

Ledger.MAX_ROWS = 1500          -- lines kept per character
Ledger.KEEP_DAYS = 90           -- days a line is kept (the totals per day are kept 400 days, Tax.MONEY_DAYS)
Ledger.JOIN = 1800              -- seconds: the same thing again goes in the same line
Ledger.ALL = 400

-- The kinds a line can be filtered by. Each line: side ("i", "x" or "craft") .. source.
Ledger.KINDS = { "all", "sold", "bought", "craft", "loot", "quest", "people", "costs", "guild", "other" }
local KIND = {
    ivendor = "sold", iauction = "sold", xbuy = "bought", xauction = "bought", craft = "craft",
    iloot = "loot", iquest = "quest", itrade = "people", xtrade = "people", imail = "people", xmail = "people",
    xrepair = "costs", xtrain = "costs", xflight = "costs", iguild = "guild", xguild = "guild",
}
function Ledger.KindOf(row) return KIND[row.k] or "other" end

local function gameTime() return GetTime and GetTime() or 0 end
local function changed() Bus.Emit("Ledger.Changed") end

----------------------------------------------------------------------
-- The lines: account.ledger[charKey] = { row, ... }, oldest first
--   { t = last time, k = side .. source, v = copper (+ in, - out), i = item id, s = name, n = how many,
--     r = times, z = zone, w = who, f = flag, p = recipe (craft), m = materials, o = worth, u = some price unknown }
----------------------------------------------------------------------
local function rowsOf(key) return Store.Sub(Store.Sub(Store.Account(), "ledger"), key) end

local function zone()
    local z = GetRealZoneText and GetRealZoneText()
    return Util.Readable(z) and type(z) == "string" and z ~= "" and z or nil
end

-- Item name <-> id: the game knows the items it has seen; my own lines know the others.
local function itemInfo(item)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not (get and item) then return nil end
    local ok, name, link, _, _, _, _, _, _, _, icon, sell = pcall(get, item)
    if ok and name then return name, type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil, icon, tonumber(sell) end
end
Ledger.ItemInfo = itemInfo

local idOf = {}
local function learn(row) if row.i and row.s then idOf[row.s] = row.i end end
function Ledger.ItemId(row)
    if row.i then return row.i end
    if not row.s then return nil end
    if idOf[row.s] == nil then
        local _, id = itemInfo(row.s)
        if id then idOf[row.s] = id end
    end
    return idOf[row.s]
end

local function trim(rows)
    local first = Util.Now() - Ledger.KEEP_DAYS * 86400
    local cut = math.max(0, #rows - Ledger.MAX_ROWS)
    while rows[cut + 1] and (rows[cut + 1].t or 0) < first do cut = cut + 1 end
    if cut == 0 then return end
    local n = #rows
    for i = 1, n do rows[i] = rows[i + cut] end
end

local SAME = { "k", "i", "s", "z", "w", "f", "p" }
local function add(row)
    local me = ns.Transport.MyKey()
    if not me then return nil end
    row.t, row.z = Util.Now(), row.z or zone()
    if row.s then row.s = Util.CleanText(row.s, 60) end
    if row.w then row.w = Util.CleanText(row.w, 40) end
    if row.i and not row.s then row.s = (itemInfo(row.i)) end
    learn(row)
    local rows = rowsOf(me)
    -- The same thing a moment ago (coins mob after mob, twenty of the same item): one line.
    for i = #rows, math.max(1, #rows - 5), -1 do
        local old = rows[i]
        local same = row.t - old.t < Ledger.JOIN and ns.Tax.DayKey(old.t) == ns.Tax.DayKey(row.t)
            and (old.v or 0) * (row.v or 0) >= 0
        for _, f in ipairs(SAME) do same = same and old[f] == row[f] end
        -- Purchases whose item is not known yet stay apart: the mail names them later.
        if same and not (row.k == "xauction" and not row.s and not row.f) then
            for _, f in ipairs({ "v", "n", "m", "o" }) do
                if old[f] or row[f] then old[f] = (old[f] or 0) + (row[f] or 0) end
            end
            old.r, old.t, old.u = (old.r or 1) + 1, row.t, old.u or row.u
            table.remove(rows, i)
            rows[#rows + 1] = old
            changed()
            return old
        end
    end
    rows[#rows + 1] = row
    if #rows > Ledger.MAX_ROWS + 50 then trim(rows) end
    changed()
    return row
end
Ledger._Add = add

----------------------------------------------------------------------
-- At a vendor: the bags tell the item
----------------------------------------------------------------------
local bags                                   -- { [item id] = how many } when last looked at, while a vendor is open
local atVendor = false
local shop = {}                              -- gold moved since then: { sold, buy, undo }
local AWAY = 1.2                             -- seconds for the bags to follow the gold

local function readBags()
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return nil end
    local out = {}
    for bag = 0, _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4 do
        local ok, n = pcall(C.GetContainerNumSlots, bag)
        for slot = 1, ok and Util.Readable(n) and tonumber(n) or 0 do
            local ok2, info = pcall(C.GetContainerItemInfo, bag, slot)
            if ok2 and type(info) == "table" and Util.Readable(info.itemID, info.stackCount) and info.itemID then
                out[info.itemID] = (out[info.itemID] or 0) + (tonumber(info.stackCount) or 1)
            end
        end
    end
    return out
end

-- What left the bags and what came: two lists of { id, n }.
local function compare(before, after)
    local gone, came = {}, {}
    for id, n in pairs(before) do
        local d = (after[id] or 0) - n
        if d < 0 then gone[#gone + 1] = { id = id, n = -d } end
    end
    for id, n in pairs(after) do
        local d = n - (before[id] or 0)
        if d > 0 then came[#came + 1] = { id = id, n = d } end
    end
    table.sort(gone, function(a, b) return a.id < b.id end)
    return gone, came
end

local function settle()
    local s = shop
    shop = {}
    if not (s.sold or s.buy or s.undo) then return end
    local after = bags and readBags()
    local gone, came = {}, {}
    if after then gone, came = compare(bags, after) end
    bags = atVendor and after or nil
    if s.sold then
        local sum, priced = 0, #gone > 0
        for _, g in ipairs(gone) do
            local _, _, _, sell = itemInfo(g.id)
            g.v = (sell or 0) * g.n
            sum, priced = sum + g.v, priced and sell ~= nil
        end
        if priced and sum == s.sold then
            for _, g in ipairs(gone) do if g.v > 0 then add({ k = "ivendor", v = g.v, i = g.id, n = g.n }) end end
        elseif #gone == 1 then add({ k = "ivendor", v = s.sold, i = gone[1].id, n = gone[1].n })
        else add({ k = "ivendor", v = s.sold }) end
    end
    local one = #came == 1 and not (s.buy and s.undo) and came[1] or {}
    if s.buy then add({ k = "xbuy", v = -s.buy, i = one.id, n = one.n }) end
    if s.undo then add({ k = "ivendor", v = -s.undo, i = one.id, n = one.n, f = "undo" }) end
end

local function atShop(what, copper)
    shop[what] = (shop[what] or 0) + copper
    local mark = {}
    shop.mark = mark
    ns.After(AWAY, function() if shop.mark == mark then settle() end end)
end

----------------------------------------------------------------------
-- At the auction house: which item was bought
----------------------------------------------------------------------
local bought                                 -- { i, n, at }: the game said what I bought, its gold not seen yet
local posting = 0                            -- an auction of mine was just created: the gold was its deposit

local function lastAuction(seconds)
    local me = ns.Transport.MyKey()
    local rows = me and rowsOf(me) or {}
    for i = #rows, math.max(1, #rows - 5), -1 do
        local r = rows[i]
        if r.k == "xauction" and not r.s and not r.f and r.v < 0 and Util.Now() - r.t <= seconds then return r end
    end
end

local function purchased(id, n)
    if not Util.Readable(id, n) then return end
    id, n = Util.Int(id, 1, 9999999), Util.Int(n, 1, 1e6) or 1
    if not id then return end
    local r = lastAuction(10)
    if r then
        r.i, r.n, r.s = id, n, (itemInfo(id))
        learn(r)
        changed()
    else bought = { i = id, n = n, at = gameTime() } end
end

-- The mail that brings an item I bought tells its name and the price I paid.
local function readBought()
    if not (GetInboxNumItems and GetInboxInvoiceInfo) then return end
    local me = ns.Transport.MyKey()
    local ok, count = pcall(GetInboxNumItems)
    if not (me and ok and Util.Readable(count) and type(count) == "number") then return end
    local rows, first = rowsOf(me), Util.Now() - 31 * 86400
    for m = 1, count do
        local ok2, kind, name, seller, bid, _, _, _, _, _, _, n = pcall(GetInboxInvoiceInfo, m)
        if ok2 and Util.Readable(kind, name, seller, bid, n) and kind == "buyer" and type(name) == "string" and type(bid) == "number" then
            local found
            for i = #rows, 1, -1 do
                local r = rows[i]
                if r.t < first then break end
                if r.k == "xauction" and r.v == -bid then
                    if r.s == name then found = nil; break end            -- told already
                    if not r.s and not r.f then found = found or r end
                end
            end
            if found then
                found.s, found.n, found.w = Util.CleanText(name, 60), Util.Int(n, 1, 1e6), type(seller) == "string" and Util.CleanText(seller, 40) or nil
                changed()
            end
        end
    end
end

----------------------------------------------------------------------
-- Gold moved (Modules/Tax.lua)
----------------------------------------------------------------------
local partner                                -- the player I trade with

local function money(side, what, copper, more)
    more = more or {}
    local me = ns.Transport.MyKey()
    if not me then return end
    local day = Store.Sub(Store.Sub(Store.Sub(Store.Account(), "money"), me), ns.Tax.DayKey())
    if what == "guild" then
        local g = Store.Sub(day, "g")
        g[side] = (g[side] or 0) + copper
    elseif side == "i" and (what == "loot" or what == "quest") and zone() then
        local z = Store.Sub(day, "z")
        z[zone()] = (z[zone()] or 0) + copper
    end
    if side == "i" and what == "vendor" then return atShop(copper < 0 and "undo" or "sold", math.abs(copper)) end
    if side == "x" and what == "buy" then return atShop("buy", copper) end
    local row = { k = side .. what, v = side == "i" and copper or -copper, s = more.s, w = more.who, n = Util.Int(more.n, 1, 1e6), f = more.f }
    if what == "trade" then row.w = partner end
    if side == "x" and what == "auction" and not row.f then
        if gameTime() < posting then row.f = "dep"
        elseif bought and gameTime() - bought.at < 10 then row.i, row.n = bought.i, bought.n; bought = nil end
    end
    if row.s then row.i = Ledger.ItemId(row) end
    add(row)
end

----------------------------------------------------------------------
-- Crafting
----------------------------------------------------------------------
-- One craft at today's prices: materials, what the item is worth (auction price less the cut, else what a
-- vendor pays), true when a price is unknown.
function Ledger.CraftValue(recipe)
    local r = ns.RecipeData and ns.RecipeData.recipes[recipe]
    if not r then return nil end
    local cost = ns.Crafting.MatsCost(recipe)
    local worth
    if r[2] > 0 then
        local price = ns.Economy.Price(r[2])
        local _, _, _, sell = itemInfo(r[2])
        worth = price and price * (1 - ns.AH_CUT) or nil
        if (sell or 0) > (worth or 0) then worth = sell end
        worth = worth and math.floor(worth * r[3] + 0.5)
    end
    return cost.all, worth, #cost.unknown > 0 or worth == nil
end

local function crafted(recipe)
    local r = ns.RecipeData and ns.RecipeData.recipes[recipe]
    if not r then return end
    local ok, mats, worth, unknown = pcall(Ledger.CraftValue, recipe)
    if not ok then mats, worth, unknown = 0, nil, true end
    add({ k = "craft", p = recipe, i = r[2] > 0 and r[2] or nil, n = r[2] > 0 and r[3] or 1, m = mats, o = worth, u = unknown or nil })
end
Ledger._Crafted = crafted

----------------------------------------------------------------------
-- Reading: filter = { days = 1 | 7 | 30 | Ledger.ALL, char = key or nil, kind = "all" or a kind, text }
----------------------------------------------------------------------
local function eachChar(filter, fn)
    local seen = {}
    for _, space in ipairs({ "money", "ledger", "purse" }) do
        for key in pairs(Store.Sub(Store.Account(), space)) do
            if type(key) == "string" and not seen[key] and (not filter.char or filter.char == key) then
                seen[key] = true
                fn(key)
            end
        end
    end
end

-- My characters that have something here: { { key, name, class } }, by name.
function Ledger.Chars()
    local out = {}
    eachChar({}, function(key)
        local info = ns.Players.CharInfo(key) or {}
        out[#out + 1] = { key = key, name = info.name or key, class = info.class }
    end)
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

local function sum(t)
    local n = 0
    for _, v in pairs(type(t) == "table" and t or {}) do n = n + (Util.Finite(v) or 0) end
    return n
end
local function merge(to, from)
    for k, v in pairs(type(from) == "table" and from or {}) do to[k] = (to[k] or 0) + (Util.Finite(v) or 0) end
end

-- { i = { source = copper }, x = {...}, income, spent, net, zones = { { name, v } }, chars = { { key, name,
--   class, gold, goldAt, income, spent } }, gold, unknown = characters whose gold is not known yet,
--   guild = { i, x }, bars = { { at, label, income, spent } } }
-- income and spent leave out the guild bank: that gold only changes place.
function Ledger.Summary(filter)
    local now = Util.Now()
    local days = filter.days or 1
    local first = ns.Tax.DayKey(now - (days - 1) * 86400)
    local out = { i = {}, x = {}, income = 0, spent = 0, gold = 0, unknown = 0, zones = {}, chars = {}, guild = { i = 0, x = 0 } }
    local perDay, zones = {}, {}
    local purse = Store.Sub(Store.Account(), "purse")
    eachChar(filter, function(key)
        local info = ns.Players.CharInfo(key) or {}
        local c = { key = key, name = info.name or key, class = info.class, i = {}, x = {} }
        for day, d in pairs(Store.Sub(Store.Sub(Store.Account(), "money"), key)) do
            if type(day) == "number" and type(d) == "table" then
                local p = perDay[day] or { i = 0, x = 0 }
                perDay[day] = p
                p.i, p.x = p.i + sum(d.i), p.x + math.max(0, sum(d.x))
                if day >= first then
                    merge(c.i, d.i); merge(c.x, d.x); merge(zones, d.z); merge(out.guild, d.g)
                end
            end
        end
        for k, v in pairs(c.x) do c.x[k] = math.max(0, v) end      -- more deposits given back than paid in the period
        merge(out.i, c.i); merge(out.x, c.x)
        c.income, c.spent = sum(c.i), sum(c.x)
        local g = type(purse[key]) == "table" and Util.Finite(purse[key].g)
        if g then c.gold, c.goldAt = g, purse[key].t; out.gold = out.gold + g else out.unknown = out.unknown + 1 end
        out.chars[#out.chars + 1] = c
    end)
    out.income, out.spent = sum(out.i), sum(out.x)
    out.net = out.income - out.spent
    table.sort(out.chars, function(a, b)
        if (a.gold or -1) ~= (b.gold or -1) then return (a.gold or -1) > (b.gold or -1) end
        return a.name < b.name
    end)
    for name, v in pairs(zones) do if v > 0 then out.zones[#out.zones + 1] = { name = name, v = v } end end
    table.sort(out.zones, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.name < b.name end)
    out.bars = Ledger._Bars(perDay, days, now)
    return out
end

-- The bars of the graph: one per day (a week at least), one per month for everything.
function Ledger._Bars(perDay, days, now)
    local bars, byKey = {}, {}
    if days > 31 then
        local d = Util.Date(now)
        for back = 11, 0, -1 do
            local at = Util.TimeOf({ year = d.year, month = d.month - back, day = 1, hour = 12 })
            local b = { at = at, month = true, income = 0, spent = 0 }
            bars[#bars + 1] = b
            byKey[math.floor(ns.Tax.DayKey(at) / 100)] = b
        end
        for day, p in pairs(perDay) do
            local b = byKey[math.floor(day / 100)]
            if b then b.income, b.spent = b.income + p.i, b.spent + p.x end
        end
        return bars
    end
    local noon = Util.DayStart(now) + 43200
    for back = math.max(7, days) - 1, 0, -1 do
        local at = noon - back * 86400
        local p = perDay[ns.Tax.DayKey(at)]
        bars[#bars + 1] = { at = at, income = p and p.i or 0, spent = math.max(0, p and p.x or 0) }
    end
    return bars
end

-- The lines, newest first: { { row, char } }.
function Ledger.Rows(filter)
    local out = {}
    local from = Util.DayStart(Util.Now()) - ((filter.days or 1) - 1) * 86400
    local text = filter.text and filter.text ~= "" and Util.Lower(filter.text) or nil
    local kind = filter.kind ~= "all" and filter.kind or nil
    eachChar(filter, function(key)
        for _, r in ipairs(rowsOf(key)) do
            if type(r) == "table" and (r.t or 0) >= from and (not kind or Ledger.KindOf(r) == kind) then
                local hit = not text
                if text then
                    for _, f in ipairs({ r.s or r.p and Ledger.CraftName(r) or "", r.w or "", r.z or "" }) do
                        if Util.Lower(f):find(text, 1, true) then hit = true end
                    end
                end
                if hit then out[#out + 1] = { row = r, char = key } end
            end
        end
    end)
    table.sort(out, function(a, b) if a.row.t ~= b.row.t then return a.row.t > b.row.t end return a.char < b.char end)
    return out
end

-- The name of what a craft line made: the item, or the enchant.
function Ledger.CraftName(row)
    if row.s then return row.s end
    if row.i then return (itemInfo(row.i)) or ("item:" .. row.i) end
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(row.p) or GetSpellInfo and GetSpellInfo(row.p)
    return name or ("spell:" .. tostring(row.p))
end

-- Item by item: { { name, id, inN, inV, outN, outV, net } }, best first. inV = got for it, outV = paid for it.
function Ledger.Items(filter)
    local by, out = {}, {}
    for _, e in ipairs(Ledger.Rows({ days = filter.days, char = filter.char, kind = "all", text = filter.text })) do
        local r = e.row
        local kind = Ledger.KindOf(r)
        if r.s and (kind == "sold" or kind == "bought") then
            local it = by[r.s]
            if not it then
                it = { name = r.s, inN = 0, inV = 0, outN = 0, outV = 0 }
                by[r.s] = it
                out[#out + 1] = it
            end
            it.id = it.id or Ledger.ItemId(r)
            if kind == "sold" then
                it.inV, it.inN = it.inV + r.v, it.inN + (r.v < 0 and -1 or 1) * (r.n or 1)
            else it.outV, it.outN = it.outV - r.v, it.outN + (r.n or 1) end
        end
    end
    for _, it in ipairs(out) do it.net = it.inV - it.outV end
    table.sort(out, function(a, b) if a.net ~= b.net then return a.net > b.net end return a.name < b.name end)
    return out
end

-- What was crafted: { { recipe, id, name, n, mats, worth, unknown } }, the best paid first, and the totals.
function Ledger.Crafts(filter)
    local by, out, total = {}, {}, { mats = 0, worth = 0, n = 0 }
    for _, e in ipairs(Ledger.Rows({ days = filter.days, char = filter.char, kind = "craft" })) do
        local r = e.row
        local c = by[r.p]
        if not c then
            c = { recipe = r.p, id = r.i, name = Ledger.CraftName(r), n = 0, mats = 0, worth = 0 }
            by[r.p] = c
            out[#out + 1] = c
        end
        c.n, c.mats, c.worth, c.unknown = c.n + (r.n or 1), c.mats + (r.m or 0), c.worth + (r.o or 0), c.unknown or r.u
    end
    for _, c in ipairs(out) do
        total.n = total.n + c.n
        if not c.unknown then total.mats, total.worth = total.mats + c.mats, total.worth + c.worth end
    end
    table.sort(out, function(a, b)
        if (a.unknown or false) ~= (b.unknown or false) then return not a.unknown end
        local x, y = a.worth - a.mats, b.worth - b.mats
        if x ~= y then return x > y end
        return a.name < b.name
    end)
    return out, total
end

----------------------------------------------------------------------
function Ledger:OnEnable()
    bags, shop, bought, posting, atVendor = nil, {}, nil, 0, false
    for _, rows in pairs(Store.Sub(Store.Account(), "ledger")) do
        if type(rows) == "table" then
            for i = #rows, 1, -1 do if type(rows[i]) ~= "table" or not rows[i].t or not rows[i].k then table.remove(rows, i) end end
            trim(rows)
            for _, r in ipairs(rows) do learn(r) end
        end
    end
    local function purse()
        local me, g = ns.Transport.MyKey(), GetMoney and GetMoney()
        if not me or not Util.Readable(g) or type(g) ~= "number" then return end
        Store.Sub(Store.Account(), "purse")[me] = { g = g, t = Util.Now() }
        changed()
    end
    Bus.On("PLAYER_MONEY", purse)
    ns.After(5, purse)
    Bus.On("Tax.Moved", function(_, ...) money(...) end)

    Bus.On("MERCHANT_SHOW", function() atVendor = true; bags = readBags() end)
    Bus.On("MERCHANT_CLOSED", function()
        atVendor = false
        ns.After(AWAY + 1, function() if not atVendor and not next(shop) then bags = nil end end)
    end)
    -- Bags that move with no gold (sorting, a quest item): start from there.
    Bus.On("BAG_UPDATE_DELAYED", function()
        if bags then ns.After(AWAY + 0.5, function() if bags and not next(shop) then bags = readBags() end end) end
    end)
    Bus.On("TRADE_SHOW", function() partner = Util.UnitName("NPC") end)

    Bus.On("ITEM_PURCHASED", function(_, id) purchased(id, 1) end)
    Bus.On("COMMODITY_PURCHASED", function(_, id, n) purchased(id, n) end)
    Bus.On("AUCTION_HOUSE_AUCTION_CREATED", function()
        posting = gameTime() + 3
        local r = lastAuction(3)
        if r then r.f = "dep"; posting = 0; changed() end
    end)
    Bus.On("MAIL_INBOX_UPDATE", readBought)
    Bus.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spell)
        if unit == "player" and Util.Readable(spell) then crafted(spell) end
    end)
end
