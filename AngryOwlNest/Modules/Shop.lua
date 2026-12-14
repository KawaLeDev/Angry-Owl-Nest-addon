----------------------------------------------------------------------
-- Angry Owl Nest - Reward shop (spend guild points)
--
--   "shop"   one record per officer: their offers { id, t, i, p, s, n, x }
--            (name, item, price in hundredths of a point, stock, note, closed).
--            Counted only while the author is an officer.
--   "ask"    one record per character: their open requests { [offerKey] = {at, n} }.
--            A request moves no points.
--   "spend"  officer ledger, several pages per officer (like donations):
--            { o = offerKey or nil, w = player's character, p = price, t = title,
--            at, c = comment }. This is what lowers a balance.
--
-- An officer delivers the reward in game, then records it: only then are the
-- points taken, and only if the player has enough. Balance = points earned
-- (Modules/Points.lua) - points spent. A delivered request closes itself.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Shop = ns:Module("Shop", { deps = { "Replica", "Players", "Banlist", "Points", "Export" } })
ns.Shop = Shop

Shop.MAX_OFFERS = 40
Shop.PAGE_SIZE = 80
Shop.PAGE_BYTES = 6800
Shop.MAX_PAGES = 250

local S = Schema
local STAMP = S.Int(0, 2 ^ 40)
local PRICE = S.Int(0, 100000000)
local OFFER = S.Obj({
    id = STAMP, t = S.Text(48), i = S.Opt(S.Int(1, 2 ^ 31)), p = PRICE,
    s = S.Opt(S.Int(0, 10000)), n = S.Opt(S.Text(120)), x = S.Opt(S.Bool()),
})
Shop.OFFERS_SCHEMA = S.Obj({ u = STAMP, o = S.List(OFFER, 64) })            -- we write at most MAX_OFFERS
local KEYPAT = "^.+#%d+$"
Shop.ASK_SCHEMA = S.Obj({ u = STAMP, a = S.Map(S.Str(80, KEYPAT), S.Obj({ at = STAMP, n = S.Opt(S.Text(80)) }), 32) })
local SPEND = S.Obj({
    o = S.Opt(S.Str(80, KEYPAT)), w = S.Text(48), p = PRICE, t = S.Text(48), at = STAMP, c = S.Opt(S.Text(60)),
})
Shop.PAGE_SCHEMA = S.Obj({ u = STAMP, e = S.List(SPEND, 120) })

local function pageOk(id, author)
    if type(id) ~= "string" then return false end
    local who, n = id:match("^(.+)#(%d+)$")
    n = tonumber(n)
    return who == author and n ~= nil and n >= 1 and n <= Shop.MAX_PAGES
end

Replica.Kind("shop", { schema = Shop.OFFERS_SCHEMA, max = 100 })
Replica.Kind("ask", { schema = Shop.ASK_SCHEMA, max = 800 })
Replica.Kind("spend", { schema = Shop.PAGE_SCHEMA, max = 2000, idOk = pageOk })

local cache
local pending                -- my deliveries not yet published (see Deliver)
local function invalidate()
    cache = nil
    Bus.Emit("Shop.Changed")
end
Shop._Invalidate = invalidate

local function bump(t) t.u = math.max(Util.Now(), (t.u or 0) + 1) end

local function own()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    if type(g.shop) ~= "table" then g.shop = {} end
    local s = g.shop
    s.offers = (type(s.offers) == "table" and Schema.Validate(Shop.OFFERS_SCHEMA, s.offers)) or { u = 0, o = {} }
    s.asks = (type(s.asks) == "table" and Schema.Validate(Shop.ASK_SCHEMA, s.asks)) or { u = 0, a = {} }
    if type(s.pages) ~= "table" then s.pages = {} end
    for n, p in pairs(s.pages) do
        s.pages[n] = (type(n) == "number" and Schema.Validate(Shop.PAGE_SCHEMA, p)) or nil
    end
    return s
end

function Shop.IsOfficer()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

----------------------------------------------------------------------
-- Offers (officers)
----------------------------------------------------------------------
-- o = { title, item, price (hundredths), stock, note }. Returns the offer key.
function Shop.AddOffer(o)
    if not Shop.IsOfficer() then return nil, "Only officers can put rewards in the shop." end
    local title = Util.CleanText(o.title or "", 48)
    if title == "" then return nil, "Give it a title." end
    local price = tonumber(o.price)
    if not price or price < 0 or price > 100000000 then return nil, "Invalid value." end
    local s = own()
    if not s then return nil, "Not in a guild" end
    local open = 0
    for _, x in ipairs(s.offers.o) do if not x.x then open = open + 1 end end
    if open >= Shop.MAX_OFFERS then return nil, "Too many rewards: close some first." end
    -- Forget closed offers first when the list is full.
    while #s.offers.o >= Shop.MAX_OFFERS do
        local removed = false
        for i, x in ipairs(s.offers.o) do
            if x.x then table.remove(s.offers.o, i); removed = true; break end
        end
        if not removed then break end
    end
    local id = Util.Now()
    for _, x in ipairs(s.offers.o) do if x.id >= id then id = x.id + 1 end end
    local note = Util.CleanText(o.note or "", 120)
    s.offers.o[#s.offers.o + 1] = { id = id, t = title, i = tonumber(o.item), p = math.floor(price),
        s = tonumber(o.stock) and math.floor(tonumber(o.stock)) or nil, n = note ~= "" and note or nil }
    bump(s.offers)
    Replica.Publish("shop", s.offers)
    invalidate()
    return ns.Transport.MyKey() .. "#" .. id
end

function Shop.CloseOffer(key, closed)
    if not Shop.IsOfficer() then return false end
    local s, me = own(), ns.Transport.MyKey()
    if not (s and me) then return false end
    for _, x in ipairs(s.offers.o) do
        if me .. "#" .. x.id == key then
            x.x = closed ~= false or nil
            bump(s.offers)
            Replica.Publish("shop", s.offers)
            invalidate()
            return true
        end
    end
    return false
end

----------------------------------------------------------------------
-- Requests (members)
----------------------------------------------------------------------
function Shop.Ask(offerKey, note)
    local offer = Shop.Get(offerKey)
    if not offer or offer.closed then return nil, "This reward is no longer offered." end
    if offer.left and offer.left <= 0 then return nil, "Out of stock." end
    local s = own()
    if not s then return nil, "Not in a guild" end
    note = Util.CleanText(note or "", 80)
    s.asks.a[offerKey] = { at = Util.Now(), n = note ~= "" and note or nil }
    -- Drop requests for offers that are gone.
    for k in pairs(s.asks.a) do if not Shop.Get(k) then s.asks.a[k] = nil end end
    bump(s.asks)
    Replica.Publish("ask", s.asks)
    invalidate()
    return true
end

function Shop.CancelAsk(offerKey)
    local s = own()
    if not (s and s.asks.a[offerKey]) then return false end
    s.asks.a[offerKey] = nil
    bump(s.asks)
    Replica.Publish("ask", s.asks)
    invalidate()
    return true
end

----------------------------------------------------------------------
-- Spending (officers): what lowers a balance
----------------------------------------------------------------------
-- My offers and spending pages, back from the guild after a lost SavedVariables (D51).
Replica.OnRestore("shop", function(_, data)
    local s = own()
    if s and Replica.TakeBack(s, "offers", data) then invalidate() end
end)
Replica.OnRestore("spend", function(id, data)
    local s, n = own(), tonumber(id:match("#(%d+)$"))
    if s and n and Replica.TakeBack(s.pages, n, data) then invalidate() end
end)

local function publishPage(n)
    ns.Coalesce("shop.page." .. n, 2, function()
        local s, me = own(), ns.Transport.MyKey()
        if s and s.pages[n] and me then
            Replica.Publish("spend", s.pages[n], me .. "#" .. n)
            invalidate()
        end
    end)
end

-- Record that a player received a reward (offerKey) or spent points for
-- something else (offerKey nil: give title and price). Checks the balance.
function Shop.Deliver(player, offerKey, title, price, comment)
    if not Shop.IsOfficer() then return nil, "Only officers can record a delivery." end
    local s0 = own()
    if s0 and next(s0.pages) == nil and not Replica.Settled() then
        return nil, "Getting your past records back from the guild: try again in a minute."
    end
    local name, key = ns.Banlist.CleanName(player)
    if not key or not Guild.IsMember(key) then return nil, "Not a guild member." end
    local offer = offerKey and Shop.Get(offerKey)
    if offerKey and not offer then return nil, "This reward is no longer offered." end
    if offer then
        title, price = offer.title, offer.price
        if offer.left and offer.left <= 0 then return nil, "Out of stock." end
    end
    title = Util.CleanText(title or "", 48)
    price = tonumber(price)
    if title == "" or not price or price < 0 then return nil, "Invalid value." end
    local p = ns.Players.OfChar(key)
    local bal = Shop.Balance(p and p.id or key)
    if bal < price then return nil, "Not enough feathers." end
    local s = own()
    if not s then return nil, "Not in a guild" end
    comment = Util.CleanText(comment or "", 60)
    local entry = { o = offerKey, w = (ns.Players.CharInfo(key) or {}).name or name, p = math.floor(price), t = title,
        at = Util.Now(), c = comment ~= "" and comment or nil }
    local last = 0
    for k in pairs(s.pages) do if k > last then last = k end end
    local page = s.pages[last]
    if page then
        page.e[#page.e + 1] = entry
        if #page.e > Shop.PAGE_SIZE or #ns.Codec.Encode(page) > Shop.PAGE_BYTES then
            page.e[#page.e] = nil
            page = nil
        end
    end
    if not page then
        last = last + 1
        if last > Shop.MAX_PAGES then return nil, "The ledger is full." end
        page = { u = 0, e = { entry } }
        s.pages[last] = page
    end
    bump(page)
    publishPage(last)
    -- Count it at once here (the page leaves within 2 seconds).
    cache = nil
    pending = pending or {}
    pending[#pending + 1] = { by = ns.Transport.MyKey(), entry = entry }
    Bus.Emit("Shop.Changed")
    return true
end

----------------------------------------------------------------------
-- The shared view
----------------------------------------------------------------------
function Shop.Build()
    local offers, byKey = {}, {}
    for author, rec in Replica.Each("shop") do
        if ns.Rules.Trusted(rec.a) then
            for _, x in ipairs(rec.d.o) do
                local o = { key = author .. "#" .. x.id, author = rec.a, title = x.t, item = x.i, price = x.p,
                    stock = x.s, note = x.n, closed = x.x == true, at = x.id, delivered = 0, asks = {},
                    mine = author == ns.Transport.MyKey() }
                offers[#offers + 1] = o
                byKey[o.key] = o
            end
        end
    end
    -- Spending, from officers' ledgers (plus mine not yet published).
    local spends, seen = {}, {}
    local function addSpend(by, e)
        local id = by .. "|" .. e.at .. "|" .. e.w .. "|" .. e.t
        if seen[id] then return end
        seen[id] = true
        local _, key = ns.Banlist.CleanName(e.w)
        spends[#spends + 1] = { by = by, offer = e.o, player = key or e.w, playerName = e.w, price = e.p, title = e.t,
            at = e.at, comment = e.c }
    end
    for _, rec in Replica.Each("spend") do
        if ns.Rules.Trusted(rec.a) then
            for _, e in ipairs(rec.d.e) do addSpend(rec.a, e) end
        end
    end
    for _, p in ipairs(pending or {}) do addSpend(p.by, p.entry) end
    table.sort(spends, function(a, b) return a.at > b.at end)
    local spentBy, lastDelivery = {}, {}
    for _, sp in ipairs(spends) do
        local pl = ns.Players.OfChar(sp.player)
        local pid = pl and pl.id or sp.player
        spentBy[pid] = (spentBy[pid] or 0) + sp.price
        local o = sp.offer and byKey[sp.offer]
        if o then
            o.delivered = o.delivered + 1
            local k = sp.offer .. "|" .. pid
            if not lastDelivery[k] or sp.at > lastDelivery[k] then lastDelivery[k] = sp.at end
        end
    end
    for _, o in ipairs(offers) do o.left = o.stock and math.max(0, o.stock - o.delivered) or nil end
    -- Open requests: not delivered since they were made.
    for who, rec in Replica.Each("ask") do
        if Guild.IsMember(who) then
            for k, a in pairs(rec.d.a) do
                local o = byKey[k]
                local pl = ns.Players.OfChar(who)
                local pid = pl and pl.id or who
                if o and not o.closed and (lastDelivery[k .. "|" .. pid] or 0) < a.at then
                    local info = ns.Players.CharInfo(who)
                    o.asks[#o.asks + 1] = { key = who, name = info.name, class = info.class, at = a.at, note = a.n,
                        online = info.online, playerId = pid }
                end
            end
        end
    end
    for _, o in ipairs(offers) do table.sort(o.asks, function(a, b) return a.at < b.at end) end
    table.sort(offers, function(a, b)
        if a.closed ~= b.closed then return not a.closed end
        if a.price ~= b.price then return a.price < b.price end
        return a.title < b.title
    end)
    cache = { offers = offers, byKey = byKey, spends = spends, spentBy = spentBy }
    return cache
end

local function ensure() return cache or Shop.Build() end
function Shop.Offers() return ensure().offers end
function Shop.Get(key) return key and ensure().byKey[key] or nil end
function Shop.Spends() return ensure().spends end
function Shop.Spent(playerId) return ensure().spentBy[playerId] or 0 end

-- Points left to spend (hundredths): earned - spent.
function Shop.Balance(playerId)
    local p = ns.Points.Of(playerId)
    return (p and p.points or 0) - Shop.Spent(playerId)
end

-- My open request on an offer, if any.
function Shop.MyAsk(offerKey)
    local o = Shop.Get(offerKey)
    local me = ns.Transport.MyKey()
    for _, a in ipairs(o and o.asks or {}) do if a.key == me then return a end end
end

ns.Export.Section("shop", function()
    local Json = ns.Json
    local offers, spends = Json.Array(), Json.Array()
    for _, o in ipairs(Shop.Offers()) do
        offers[#offers + 1] = { id = Util.Slug(o.author) .. "#" .. o.at, title = o.title, item_id = o.item or Json.null,
            price = o.price / 100, stock = o.stock or Json.null, left = o.left or Json.null, closed = o.closed,
            note = o.note or Json.null, requests = #o.asks }
    end
    for _, sp in ipairs(Shop.Spends()) do
        spends[#spends + 1] = { player = Util.Slug(sp.player) or sp.player, title = sp.title, price = sp.price / 100,
            at = Json.Time(sp.at), recorded_by = Util.Slug(sp.by), comment = sp.comment or Json.null }
    end
    return { offers = offers, spent = spends }
end)

function Shop:OnEnable()
    Bus.On("Replica.Changed", function(_, kind)
        if kind == "spend" then pending = nil end
        if kind == "shop" or kind == "ask" or kind == "spend" then invalidate() end
    end)
    Bus.On("Points.Changed", invalidate)
    Bus.On("Players.Changed", invalidate)
    Bus.On("Guild.Changed", invalidate)
end
