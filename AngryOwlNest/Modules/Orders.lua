----------------------------------------------------------------------
-- Angry Owl Nest - Crafting orders (Guild > Orders)
--
-- A member orders an item in one click from a recipe page (quantity 1, can
-- be changed). The guild's crafters who know the recipe see it and are told
-- once when they are online; one of them takes it, then marks it done; the
-- member is told and closes it when the item has arrived.
--
--   "order"    my open orders (one record per character): { u, e = { {n, r, q, t, at} } }
--              n slot, r recipe (spell id), q quantity, t note.
--   "orderack" a crafter's answers: { u, x = { ["author#n"] = { s = taken|done, at } } }
-- The newest answer on an order wins. Orders older than 14 days are not shown.
-- Nothing goes to chat by itself: whispering is a button.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Orders = ns:Module("Orders", { deps = { "Replica", "Players", "Crafting", "Export" } })
ns.Orders = Orders

Orders.MAX_OPEN = 10
Orders.MAX_QTY = 200
Orders.NOTE_MAX = 60
Orders.TTL = 14 * 86400

local S = Schema
local ENTRY = S.Obj({
    n = S.Int(1, 99),
    r = S.Int(1, 2 ^ 31),
    q = S.Int(1, 999),
    t = S.Opt(S.Text(Orders.NOTE_MAX)),
    at = S.Int(0, 2 ^ 40),
})
Orders.SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), e = S.List(ENTRY, 20) })
Orders.ACK_SCHEMA = S.Obj({
    u = S.Int(0, 2 ^ 40),
    x = S.Map(S.Str(64), S.Obj({ s = S.Tag(), at = S.Int(0, 2 ^ 40) }), 100),
})
Replica.Kind("order", { schema = Orders.SCHEMA, max = 600 })
Replica.Kind("orderack", { schema = Orders.ACK_SCHEMA, max = 300 })

local cache
local function invalidate()
    cache = nil
    Bus.Emit("Orders.Changed")
end

----------------------------------------------------------------------
-- My orders (this character) and my answers
----------------------------------------------------------------------
local function myKey() return ns.Transport.MyKey() end

-- Kept per character in the account database: Store.Account()[space][charKey].
local function perChar(space, schema, empty)
    local a = Store.Account()
    a[space] = type(a[space]) == "table" and a[space] or {}
    local key = myKey() or "?"
    local ok = type(a[space][key]) == "table" and Schema.Validate(schema, a[space][key])
    a[space][key] = ok or empty()
    return a[space][key]
end
local function mine() return perChar("orders", Orders.SCHEMA, function() return { u = 0, e = {} } end) end
local function myAcks() return perChar("orderacks", Orders.ACK_SCHEMA, function() return { u = 0, x = {} } end) end

local function publishMine()
    invalidate()
    if Guild.InGuild() then Replica.Publish("order", mine()) end
end

local function publishAcks()
    invalidate()
    if Guild.InGuild() then Replica.Publish("orderack", myAcks()) end
end

-- Order an item: recipe spell id, quantity (default 1), note. Returns the order key, or nil and an error.
function Orders.Place(recipeID, qty, note)
    if not (ns.RecipeData and ns.RecipeData.recipes[recipeID]) then return nil, "Unknown recipe." end
    if not Guild.InGuild() then return nil, "You are not in a guild." end
    local m = mine()
    local now = Util.Now()
    -- Drop my expired orders first.
    for i = #m.e, 1, -1 do if now - m.e[i].at > Orders.TTL then table.remove(m.e, i) end end
    if #m.e >= Orders.MAX_OPEN then return nil, "You have too many open orders." end
    local used = {}
    for _, e in ipairs(m.e) do used[e.n] = true end
    local n = 1
    while used[n] do n = n + 1 end
    qty = math.max(1, math.min(Orders.MAX_QTY, math.floor(tonumber(qty) or 1)))
    note = Util.CleanText(note or "", Orders.NOTE_MAX)
    m.e[#m.e + 1] = { n = n, r = recipeID, q = qty, t = note ~= "" and note or nil, at = now }
    m.u = math.max(now, m.u + 1)
    publishMine()
    return myKey() .. "#" .. n
end

local function myEntry(n)
    for i, e in ipairs(mine().e) do if e.n == n then return e, i end end
end

-- Change the quantity of one of my orders.
function Orders.SetQty(n, qty)
    local e = myEntry(n)
    if not e then return false end
    e.q = math.max(1, math.min(Orders.MAX_QTY, math.floor(tonumber(qty) or 1)))
    local m = mine()
    m.u = math.max(Util.Now(), m.u + 1)
    publishMine()
    return true
end

-- Close one of my orders (cancelled, or received).
function Orders.Close(n)
    local _, i = myEntry(n)
    if not i then return false end
    local m = mine()
    table.remove(m.e, i)
    m.u = math.max(Util.Now(), m.u + 1)
    publishMine()
    return true
end

-- A crafter answers an order: "taken" or "done"; nil withdraws my answer.
function Orders.Answer(orderKey, status)
    if status ~= nil and status ~= "taken" and status ~= "done" then return false end
    local a = myAcks()
    local now = Util.Now()
    if status then a.x[orderKey] = { s = status, at = now } else a.x[orderKey] = nil end
    -- Forget answers on orders that are gone.
    local live = {}
    for _, o in ipairs(Orders.All()) do live[o.key] = true end
    for k in pairs(a.x) do if not live[k] and k ~= orderKey then a.x[k] = nil end end
    a.u = math.max(now, a.u + 1)
    publishAcks()
    return true
end

----------------------------------------------------------------------
-- Every open order in the guild
----------------------------------------------------------------------
-- order = { key, by, byName, recipe, item, qty, note, at, status (nil|taken|done),
--           crafter (key), crafterName, mine (I ordered it), canCraft (I can make it) }
function Orders.Build()
    local now = Util.Now()
    local list, byKey = {}, {}
    local function add(author, d, isMine)
        for _, e in ipairs(d.e) do
            local key = author .. "#" .. e.n
            if now - e.at <= Orders.TTL and not byKey[key] then
                local rec = ns.RecipeData and ns.RecipeData.recipes[e.r]
                local info = ns.Players.CharInfo(author)
                local o = { key = key, n = e.n, by = author, byName = info and info.name or author, recipe = e.r,
                    item = rec and rec[2] or 0, qty = e.q, note = e.t, at = e.at, mine = isMine }
                byKey[key] = o
                list[#list + 1] = o
            end
        end
    end
    local me = myKey()
    if me then add(me, mine(), true) end
    for author, rec in Replica.Each("order") do
        if author ~= me and Guild.IsMember(author) then add(author, rec.d, false) end
    end
    -- Answers: the newest wins.
    local function answer(author, x)
        for k, v in pairs(x) do
            local o = byKey[k]
            if o and v.at >= o.at and (not o.answeredAt or v.at > o.answeredAt) then
                o.status, o.crafter, o.answeredAt = v.s, author, v.at
            end
        end
    end
    for author, rec in Replica.Each("orderack") do
        if author ~= me and Guild.IsMember(author) then answer(author, rec.d.x) end
    end
    if me then answer(me, myAcks().x) end
    -- Can I make it? (any of my characters knows the recipe)
    local myChars = Store.Account().chars or {}
    for _, o in ipairs(list) do
        for _, cr in ipairs(ns.Crafting.CraftersOf(o.recipe)) do
            if cr.key == me or myChars[cr.key] then o.canCraft = true end
        end
        if o.crafter then
            local ci = ns.Players.CharInfo(o.crafter)
            o.crafterName = ci and ci.name or o.crafter
        end
    end
    table.sort(list, function(a, b) return a.at > b.at end)
    cache = { list = list, byKey = byKey }
    return cache
end

local function ensure() return cache or Orders.Build() end
function Orders.All() return ensure().list end
function Orders.Get(key) return ensure().byKey[key] end

-- Orders I could make (not mine, not done by someone else).
function Orders.ForMe()
    local out = {}
    for _, o in ipairs(Orders.All()) do
        if o.canCraft and not o.mine and not (o.status == "done" and o.crafter ~= myKey()) then out[#out + 1] = o end
    end
    return out
end

-- The orders nobody took yet that I can make, newest first.
function Orders.Waiting()
    local out = {}
    local mineToo = Store.Account().chars or {}          -- not what another character of mine ordered
    for _, o in ipairs(Orders.ForMe()) do
        if not o.status and not mineToo[o.by] then out[#out + 1] = o end
    end
    return out
end

-- The big panel at opening (D126, Kawa 2026-12-23): each order asks for it once per account.
-- The order's time is part of its name: a closed order's number is used again.
local function seenMap()
    local a = Store.Account()
    a.ordersSeen = type(a.ordersSeen) == "table" and a.ordersSeen or {}
    return a.ordersSeen
end
local function seenKey(o) return o.key .. "@" .. o.at end
-- Every waiting order, when at least one is new to me; else nil.
function Orders.News()
    if Store.Settings().orderAlerts == false then return nil end
    local list, seen = Orders.Waiting(), seenMap()
    for _, o in ipairs(list) do if not seen[seenKey(o)] then return list end end
    return nil
end
function Orders.MarkSeen(list)
    local seen, now = seenMap(), Util.Now()
    for k, at in pairs(seen) do if type(at) ~= "number" or now - at > Orders.TTL then seen[k] = nil end end
    for _, o in ipairs(list) do seen[seenKey(o)] = o.at end
end

function Orders.Mine()
    local out = {}
    for _, o in ipairs(Orders.All()) do if o.mine then out[#out + 1] = o end end
    return out
end

----------------------------------------------------------------------
-- Telling people (a line in their chat frame, once per order and status)
----------------------------------------------------------------------
local told = {}
local function notify()
    if not Store.Settings().orderAlerts then return end
    local item = function(o) return (ns.Crafting.RecipeName(o.recipe)) end
    for _, o in ipairs(Orders.All()) do
        if o.canCraft and not o.mine and not o.status and not told[o.key .. "new"] then
            told[o.key .. "new"] = true
            ns.Print(string.format(ns.L["New order: %s wants %s x%d (Guild > Orders)."], o.byName, item(o), o.qty))
        elseif o.mine and o.status and o.crafter ~= myKey() and not told[o.key .. o.status .. (o.answeredAt or 0)] then
            told[o.key .. o.status .. (o.answeredAt or 0)] = true
            ns.Print(string.format(o.status == "done" and ns.L["%s made your %s."] or ns.L["%s is making your %s."],
                o.crafterName or "?", item(o)))
        end
    end
end
Orders._Notify = notify

----------------------------------------------------------------------
-- Export section "orders"
----------------------------------------------------------------------
ns.Export.Section("orders", function()
    local Json, out = ns.Json, ns.Json.Array()
    for _, o in ipairs(Orders.All()) do
        out[#out + 1] = { by = Util.Slug(o.by) or o.by, recipe_id = o.recipe, item_id = o.item, quantity = o.qty,
            note = o.note or Json.null, at = Json.Time(o.at), status = o.status or "open",
            crafter = o.crafter and (Util.Slug(o.crafter) or o.crafter) or Json.null }
    end
    return out
end)

function Orders:OnEnable()
    Bus.On("Replica.Changed", function(_, kind)
        if kind == "order" or kind == "orderack" then
            invalidate()
            ns.Coalesce("orders.notify", 3, notify)
        end
    end)
    Bus.On("Professions.Updated", invalidate)
    Bus.On("Replica.Changed", function(_, kind) if kind == "prof" then invalidate() end end)
    Bus.On("Guild.Changed", function()
        invalidate()
        if Guild.InGuild() and #mine().e > 0 then Replica.Publish("order", mine()) end
    end)
end
