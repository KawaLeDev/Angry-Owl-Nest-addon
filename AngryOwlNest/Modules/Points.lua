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
--
-- Spending points (shop, auctions, roll bonuses) will be officer-written
-- entries subtracted here; nothing else has to change.
----------------------------------------------------------------------
local _, ns = ...
local Bus, Util = ns.Bus, ns.Util
local Points = ns:Module("Points", { deps = { "Farm", "Rules", "Players", "Export" } })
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
    for _, e in ipairs(ns.Farm.Entries()) do
        local p = ns.Players.OfChar(e.donor)
        local id = p and p.id or e.donor
        local pl = byPlayer[id]
        if not pl then
            pl = { id = id, name = p and p.name or e.donorName, class = p and p.class, points = 0, gifts = 0,
                byItem = {}, mine = p and p.mine or false }
            byPlayer[id] = pl
            list[#list + 1] = pl
        end
        local pts = Points.OfEntry(e, rules, goals)
        pl.points = pl.points + pts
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
        list[#list + 1] = { player = pl.name, characters = chars, points = pl.points / 100, gifts = pl.gifts, rank = pl.rank }
    end
    return list
end)

function Points:OnEnable()
    Bus.On("Farm.Changed", invalidate)
    Bus.On("Rules.Changed", invalidate)
    Bus.On("Players.Changed", invalidate)
end
