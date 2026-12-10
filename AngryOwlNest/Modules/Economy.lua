----------------------------------------------------------------------
-- Angry Owl Nest - Economy
--
-- Prices and the passive income of profession cooldowns.
--
-- A price comes from, in order: Auctionator, TradeSkillMaster, the last
-- price this client saw from either, or a price typed in by the player.
-- Every price says where it came from and how old it is.
--
-- Income per cast = (what it makes x price) x (1 - AH cut) - what it uses.
-- Income per month = income per cast x 720 h / cooldown hours, assuming every
-- cooldown is cast again as soon as it is ready (Kami-Labs' published method).
-- Cooldowns sharing a group (alchemy transmutes) count once, the best one.
----------------------------------------------------------------------
local _, ns = ...
local Util, Store, Guild = ns.Util, ns.Store, ns.Guild
local Economy = ns:Module("Economy", { deps = { "Professions" } })
ns.Economy = Economy

Economy.HOURS_PER_MONTH = 720

local function priceStore()
    local name = Guild.Name() or "_"
    return ns.Store.Sub(Store.Guild(name), "prices")
end

local function fromAuctionator(itemID)
    local api = _G.Auctionator and _G.Auctionator.API and _G.Auctionator.API.v1
    if not (api and api.GetAuctionPriceByItemID) then return nil end
    local ok, price = pcall(api.GetAuctionPriceByItemID, "AngryOwlNest", itemID)
    price = ok and Util.Int(price, 1, 1e12)
    if not price then return nil end
    local age = 0
    if api.GetAuctionAgeByItemID then
        local ok2, days = pcall(api.GetAuctionAgeByItemID, "AngryOwlNest", itemID)
        if ok2 and Util.Finite(days) then age = days * 86400 end
    end
    return price, "auctionator", Util.Now() - age
end

local function fromTSM(itemID)
    local api = _G.TSM_API
    if not (api and api.GetCustomPriceValue) then return nil end
    local ok, price = pcall(api.GetCustomPriceValue, "DBMarket", "i:" .. itemID)
    price = ok and Util.Int(price, 1, 1e12)
    if not price then return nil end
    return price, "tsm", Util.Now()
end

-- The price of an item in copper, its source and its time; nil when unknown.
function Economy.Price(itemID)
    itemID = Util.Int(itemID, 1, 9999999)
    if not itemID then return nil end
    local store = priceStore()
    local manual = store[itemID]
    if type(manual) == "table" and manual.src == "manual" and Util.Int(manual.p, 1, 1e12) then
        return manual.p, "manual", manual.t
    end
    local p, src, t = fromAuctionator(itemID)
    if not p then p, src, t = fromTSM(itemID) end
    if p then
        store[itemID] = { p = p, src = src, t = t }
        return p, src, t
    end
    if type(manual) == "table" and Util.Int(manual.p, 1, 1e12) then
        return manual.p, "cache", manual.t
    end
    return nil
end

-- Set (or clear with nil) a price typed in by the player.
function Economy.SetPrice(itemID, copper)
    itemID = Util.Int(itemID, 1, 9999999)
    if not itemID then return false end
    local store = priceStore()
    if copper == nil then
        store[itemID] = nil
        return true
    end
    copper = Util.Int(copper, 1, 1e12)
    if not copper then return false end
    store[itemID] = { p = copper, src = "manual", t = Util.Now() }
    ns.Bus.Emit("Economy.PricesChanged")
    return true
end

-- Gain of one cast of a cooldown, in copper; nil when a price is missing.
-- Second value: the list of item IDs with no price.
function Economy.PerCast(spellID)
    local d = ns.CooldownData and ns.CooldownData[spellID]
    if not d then return nil end
    local value, missing = 0, {}
    for item, n in pairs(d.makes) do
        local p = Economy.Price(item)
        if p then value = value + p * n * (1 - ns.AH_CUT) else missing[#missing + 1] = item end
    end
    for item, n in pairs(d.uses) do
        local p = Economy.Price(item)
        if p then value = value - p * n else missing[#missing + 1] = item end
    end
    if #missing > 0 then return nil, missing end
    return math.floor(value + 0.5), missing
end

function Economy.PerMonth(spellID)
    local d = ns.CooldownData and ns.CooldownData[spellID]
    local per, missing = Economy.PerCast(spellID)
    if not (d and per) then return nil, missing end
    return math.floor(per * Economy.HOURS_PER_MONTH / d.hours + 0.5), missing
end

-- The cooldowns that count for income among `spells` (a set of spell IDs):
-- one per group, the best paid. Returns { { spell, perMonth } }, total.
function Economy.Counted(spells)
    local best, out, total = {}, {}, 0
    for spellID in pairs(spells) do
        local d = ns.CooldownData[spellID]
        if d then
            local pm = Economy.PerMonth(spellID)
            local group = d.group or ("spell" .. spellID)
            local cur = best[group]
            if not cur or (pm or -math.huge) > (cur.pm or -math.huge) then
                best[group] = { spell = spellID, pm = pm }
            end
        end
    end
    for _, b in pairs(best) do
        out[#out + 1] = { spell = b.spell, perMonth = b.pm }
        if b.pm and b.pm > 0 then total = total + b.pm end
    end
    table.sort(out, function(a, b) return (a.perMonth or 0) > (b.perMonth or 0) end)
    return out, total
end

-- A character's passive income: list, total per month, next cooldown ready.
function Economy.OfCharacter(charKey)
    local cds = ns.Professions.CooldownsOf(charKey) or {}
    local list, total = Economy.Counted(cds)
    local nextAt, nextSpell
    for _, row in ipairs(list) do
        row.readyAt = cds[row.spell]
        if row.readyAt and row.readyAt > 0 and (not nextAt or row.readyAt < nextAt) then
            nextAt, nextSpell = row.readyAt, row.spell
        end
    end
    return { list = list, total = total, nextAt = nextAt, nextSpell = nextSpell }
end

-- A player's (several characters) income, and the cooldowns none of them
-- has, with their gain per month at today's prices.
function Economy.OfPlayer(charKeys)
    local total, rows, have = 0, {}, {}
    for _, key in ipairs(charKeys) do
        local e = Economy.OfCharacter(key)
        total = total + e.total
        for _, row in ipairs(e.list) do
            row.char = key
            rows[#rows + 1] = row
            have[row.spell] = true
            local g = ns.CooldownData[row.spell].group
            if g then have[g] = true end
        end
    end
    local missing = {}
    for spellID, d in pairs(ns.CooldownData) do
        if not have[spellID] and not (d.group and have[d.group]) then
            missing[#missing + 1] = { spell = spellID, line = d.line, perMonth = Economy.PerMonth(spellID) }
        end
    end
    -- One line per group in what is missing too: its best.
    local byGroup, out = {}, {}
    for _, m in ipairs(missing) do
        local g = ns.CooldownData[m.spell].group
        if g then
            if not byGroup[g] or (m.perMonth or -1) > (byGroup[g].perMonth or -1) then byGroup[g] = m end
        else
            out[#out + 1] = m
        end
    end
    for _, m in pairs(byGroup) do out[#out + 1] = m end
    table.sort(out, function(a, b) return (a.perMonth or -1) > (b.perMonth or -1) end)
    table.sort(rows, function(a, b) return (a.readyAt or 0) < (b.readyAt or 0) end)
    return { total = total, rows = rows, missing = out }
end

-- "12po 34pa 56pc" style text for copper.
function Economy.Money(copper, short)
    if not copper then return "?" end
    local neg = copper < 0
    copper = math.abs(math.floor(copper + 0.5))
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local L = ns.L
    local text
    if short or g >= 100 then
        text = string.format("%d%s", g, L["g"])
    elseif g > 0 then
        text = string.format("%d%s %d%s", g, L["g"], s, L["s"])
    else
        text = string.format("%d%s %d%s", s, L["s"], c, L["c"])
    end
    return neg and ("-" .. text) or text
end

function Economy:OnEnable()
    -- Auctionator refreshes its prices after a scan: redraw what shows income.
    ns.Bus.On("AUCTION_HOUSE_CLOSED", function() ns.Bus.Emit("Economy.PricesChanged") end)
end
