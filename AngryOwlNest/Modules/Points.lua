----------------------------------------------------------------------
-- Angry Owl Nest - Contribution points
--
-- Points are never stored: they are computed from the donation ledger
-- (Modules/Farm.lua, written by officers) and the guild rules (Modules/Rules.lua,
-- written by officers). Change the rules and everyone's points follow, past
-- gifts included: no hidden state, nothing to repair.
--
--   gift of an item   count x value of the item (rules: listed value, or the
--                     default value), x farm bonus when the item was on the
--                     farm list when given
--   gift of gold      gold pieces x value of a gold piece
--   attendance        an event an officer confirmed I came to: the value the
--                     officers set for that kind of event (Modules/Attendance.lua)
--   first steps       one point the first time a player does each key thing
--                     with the add-on (Modules/Firsts.lua)
--   lost rolls        one point each time someone else got an item the player
--                     soft reserved (Modules/Reserves.lua, officers' ledger)
--
-- Spending points (shop, auctions, roll bonuses) will be officer-written
-- entries subtracted here; nothing else has to change.
----------------------------------------------------------------------
local _, ns = ...
local Bus, Util = ns.Bus, ns.Util
local Points = ns:Module("Points", { deps = { "Farm", "Rules", "Players", "Attendance", "Export" } })
ns.Points = Points

local cache
local function invalidate()
    cache = nil
    Bus.Emit("Points.Changed")
end

-- Hundredths of a point for one ledger entry, and whether the farm bonus applied.
function Points.OfEntry(e, rules, goals)
    rules = rules or ns.Rules.Get()
    local p = rules.pts
    if e.item == ns.Farm.GOLD then
        return math.floor(e.count * p.gold / 10000 + 0.5), false      -- copper -> gold pieces
    end
    local value = p.items[e.item] or p.item
    local bonus = false
    for _, g in ipairs(goals or ns.Farm.Goals()) do
        if g.item == e.item and g.at <= e.at then bonus = true; break end
    end
    local v = e.count * value
    if bonus then v = v * p.bonus / 100 end
    return math.floor(v + 0.5), bonus
end

-- Every player with points: { id, name, class, points (hundredths), gifts,
-- byItem = { [itemID] = { count, points } }, mine }, best first.
function Points.Build()
    local rules, goals = ns.Rules.Get(), ns.Farm.Goals()
    local byPlayer, list = {}, {}
    local function player(charKey, fallbackName)
        local p = ns.Players.OfChar(charKey)
        local id = p and p.id or charKey
        local pl = byPlayer[id]
        if not pl then
            pl = { id = id, name = p and p.name or fallbackName or charKey, class = p and p.class, points = 0, gifts = 0,
                fromGifts = 0, fromEvents = 0, fromFirsts = 0, firsts = 0, fromReserves = 0, lostRolls = 0, attended = 0, events = {}, byItem = {}, mine = p and p.mine or false }
            byPlayer[id] = pl
            list[#list + 1] = pl
        end
        return pl
    end
    for _, a in ipairs(ns.Attendance.List()) do
        local value = rules.pts.event[a.kind] or 0
        local seen = {}
        for _, key in ipairs(a.present) do
            local pl = player(key, (ns.Players.CharInfo(key) or {}).name)
            if not seen[pl.id] then                     -- one player, once per event (alts included)
                seen[pl.id] = true
                pl.points = pl.points + value
                pl.fromEvents = pl.fromEvents + value
                pl.attended = pl.attended + 1
                pl.events[#pl.events + 1] = { title = a.title, kind = a.kind, at = a.at, points = value }
            end
        end
    end
    if ns.Firsts then
        for id, steps in pairs(ns.Firsts.ByPlayer()) do
            local n = 0
            for _ in pairs(steps) do n = n + 1 end
            if n > 0 then
                local pl = player(id, (ns.Players.CharInfo(id) or {}).name)
                pl.firsts = n
                pl.fromFirsts = n * ns.Firsts.VALUE
                pl.points = pl.points + pl.fromFirsts
            end
        end
    end
    if ns.Reserves then
        for _, e in ipairs(ns.Reserves.Lost()) do
            local seen = {}
            for _, name in ipairs(e.losers) do
                local key = Util.CharKey(name)
                if key and ns.Guild.IsMember(key) then
                    local pl = player(key, name)
                    if not seen[pl.id] then                 -- one player, once per item (alts included)
                        seen[pl.id] = true
                        pl.points = pl.points + ns.Reserves.LOST_VALUE
                        pl.fromReserves = pl.fromReserves + ns.Reserves.LOST_VALUE
                        pl.lostRolls = pl.lostRolls + 1
                    end
                end
            end
        end
    end
    for _, e in ipairs(ns.Farm.Entries()) do
        local pl = player(e.donor, e.donorName)
        local pts = Points.OfEntry(e, rules, goals)
        pl.points = pl.points + pts
        pl.fromGifts = pl.fromGifts + pts
        pl.gifts = pl.gifts + 1
        local b = pl.byItem[e.item] or { count = 0, points = 0 }
        b.count, b.points = b.count + e.count, b.points + pts
        pl.byItem[e.item] = b
    end
    table.sort(list, function(a, b)
        if a.points ~= b.points then return a.points > b.points end
        return a.name < b.name
    end)
    for i, pl in ipairs(list) do pl.rank = i end
    cache = { list = list, byId = byPlayer }
    return cache
end

local function ensure() return cache or Points.Build() end
function Points.List() return ensure().list end
function Points.Of(playerId) return ensure().byId[playerId] end

-- "12.5" from hundredths.
function Points.Format(h)
    h = h or 0
    if h % 100 == 0 then return tostring(math.floor(h / 100)) end
    return (string.format("%.2f", h / 100):gsub("0$", ""))
end

ns.Export.Section("points", function()
    local Json, list = ns.Json, ns.Json.Array()
    for _, pl in ipairs(Points.List()) do
        local chars = Json.Array()
        local player = ns.Players.All()[pl.id]
        for _, k in ipairs(player and player.chars or { pl.id }) do chars[#chars + 1] = Util.Slug(k) end
        list[#list + 1] = { player = pl.name, characters = chars, points = pl.points / 100, gifts = pl.gifts, rank = pl.rank,
            from_gifts = pl.fromGifts / 100, from_events = pl.fromEvents / 100, events_attended = pl.attended,
            from_first_steps = pl.fromFirsts / 100, from_lost_rolls = pl.fromReserves / 100, lost_rolls = pl.lostRolls }
    end
    return list
end)

function Points:OnEnable()
    Bus.On("Farm.Changed", invalidate)
    Bus.On("Rules.Changed", invalidate)
    Bus.On("Players.Changed", invalidate)
    Bus.On("Attendance.Changed", invalidate)
    Bus.On("Replica.Changed", function(_, kind) if kind == "first" or kind == "srl" then invalidate() end end)
end
