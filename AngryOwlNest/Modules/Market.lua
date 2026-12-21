----------------------------------------------------------------------
-- Angry Owl Nest - Guild market (Guild > Market, Kawa 2026-12-21, D120)
--
-- A member offers an item they have: shift-click it into the box, Save.
-- Everyone in the guild sees it with the owner's name; one click on "Ask"
-- tells the owner (a line in their chat frame) and the owner sees who
-- asked. The hand-over itself is in game (mail or trade); the owner then
-- removes the offer. Nothing goes to chat by itself: whispering is a button.
--
--   "mkt"     my offers (one record per character): { u, e = { {n, i, s, q, t, at} } }
--             n slot, i item id, s random suffix id (".. of the Bear"), q quantity, t note.
--   "mktask"  my asks: { u, x = { ["owner#n"] = at } }
-- Offers older than 30 days are not shown; asks on a gone offer are dropped.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Market = ns:Module("Market", { deps = { "Replica", "Players", "Export" } })
ns.Market = Market

Market.MAX_OPEN = 20
Market.MAX_QTY = 200
Market.NOTE_MAX = 60
Market.TTL = 30 * 86400

local S = Schema
local ENTRY = S.Obj({
    n = S.Int(1, 99),
    i = S.Int(1, 2 ^ 31),
    s = S.Opt(S.Int(-2 ^ 31, 2 ^ 31)),
    q = S.Int(1, 999),
    t = S.Opt(S.Text(Market.NOTE_MAX)),
    at = S.Int(0, 2 ^ 40),
})
Market.SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), e = S.List(ENTRY, 30) })
Market.ASK_SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), x = S.Map(S.Str(64), S.Int(0, 2 ^ 40), 40) })
Replica.Kind("mkt", { schema = Market.SCHEMA, max = 600 })
Replica.Kind("mktask", { schema = Market.ASK_SCHEMA, max = 600 })

local cache
local function invalidate()
    cache = nil
    Bus.Emit("Market.Changed")
end

----------------------------------------------------------------------
-- Item links
----------------------------------------------------------------------
-- "|cff...|Hitem:19019:0:0:0:0:0:-12:...|h[Name]|h|r", "item:19019...", or a bare id
-- -> item id, random suffix id (nil when none). Anything else -> nil.
function Market.ParseItem(text)
    text = tostring(text or "")
    local body = text:match("item:([%-%d:]+)")
    if body then
        local f, k = {}, 0
        for v in (body .. ":"):gmatch("([^:]*):") do
            k = k + 1
            f[k] = v
        end
        local id = tonumber(f[1])
        if not id or id <= 0 then return nil end
        local suffix = tonumber(f[7] or "")
        return id, (suffix and suffix ~= 0) and suffix or nil
    end
    local id = tonumber(text:match("^%s*(%d+)%s*$"))
    if id and id > 0 then return id end
end

-- The game's item string for an offer (keeps the "of the Bear" suffix).
function Market.ItemString(id, suffix)
    if suffix then return string.format("item:%d::::::%d", id, suffix) end
    return "item:" .. id
end

----------------------------------------------------------------------
-- My offers (this character) and my asks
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
local function mine() return perChar("market", Market.SCHEMA, function() return { u = 0, e = {} } end) end
local function myAsks() return perChar("marketasks", Market.ASK_SCHEMA, function() return { u = 0, x = {} } end) end

-- Lost add-on files (D51): my offers and asks come back from the guild
-- before my next Save, so it continues my list instead of replacing it.
Replica.OnRestore("mkt", function(_, data)
    mine()
    if Replica.TakeBack(Store.Account().market, myKey() or "?", data) then invalidate() end
end)
Replica.OnRestore("mktask", function(_, data)
    myAsks()
    if Replica.TakeBack(Store.Account().marketasks, myKey() or "?", data) then invalidate() end
end)

local function publishMine()
    invalidate()
    if Guild.InGuild() then Replica.Publish("mkt", mine()) end
end
local function publishAsks()
    invalidate()
    if Guild.InGuild() then Replica.Publish("mktask", myAsks()) end
end

-- Offer an item: a link (or item id), quantity, note. Returns the offer key, or nil and an error.
function Market.Offer(link, qty, note)
    local id, suffix = Market.ParseItem(link)
    if not id then return nil, ns.L["Shift-click an item from your bags into the box first."] end
    if not Guild.InGuild() then return nil, ns.L["You are not in a guild."] end
    local m = mine()
    local now = Util.Now()
    for i = #m.e, 1, -1 do if now - m.e[i].at > Market.TTL then table.remove(m.e, i) end end
    if #m.e >= Market.MAX_OPEN then return nil, ns.L["You already offer 20 items: remove one first."] end
    local used = {}
    for _, e in ipairs(m.e) do used[e.n] = true end
    local n = 1
    while used[n] do n = n + 1 end
    qty = math.max(1, math.min(Market.MAX_QTY, math.floor(tonumber(qty) or 1)))
    note = Util.CleanText(note or "", Market.NOTE_MAX)
    m.e[#m.e + 1] = { n = n, i = id, s = suffix, q = qty, t = note ~= "" and note or nil, at = now }
    m.u = math.max(now, m.u + 1)
    publishMine()
    return myKey() .. "#" .. n
end

-- Remove one of my offers (given away, sold, or kept after all).
function Market.Remove(n)
    local m = mine()
    for i, e in ipairs(m.e) do
        if e.n == n then
            table.remove(m.e, i)
            m.u = math.max(Util.Now(), m.u + 1)
            publishMine()
            return true
        end
    end
    return false
end

-- Ask the owner for an offer (on = true), or take my ask back (on = false).
function Market.Ask(offerKey, on)
    local o = Market.Get(offerKey)
    if on and not o then return false end
    if on and o.mine then return false end
    local a = myAsks()
    local now = Util.Now()
    if on then a.x[offerKey] = now else a.x[offerKey] = nil end
    -- Forget asks on offers that are gone.
    local live = {}
    for _, x in ipairs(Market.All()) do live[x.key] = true end
    for k in pairs(a.x) do if not live[k] and k ~= offerKey then a.x[k] = nil end end
    a.u = math.max(now, a.u + 1)
    publishAsks()
    return true
end

----------------------------------------------------------------------
-- Every offer in the guild
----------------------------------------------------------------------
-- offer = { key, n, by, byName, item, suffix, qty, note, at, mine (my offer),
--           askers = { {key, name, at} } oldest first, asked (I asked) }
function Market.Build()
    local now = Util.Now()
    local list, byKey = {}, {}
    local me = myKey()
    local function add(author, d, isMine)
        for _, e in ipairs(d.e) do
            local key = author .. "#" .. e.n
            if now - e.at <= Market.TTL and not byKey[key] then
                local info = ns.Players.CharInfo(author)
                local o = { key = key, n = e.n, by = author, byName = info and info.name or author, item = e.i,
                    suffix = e.s, qty = e.q, note = e.t, at = e.at, mine = isMine, askers = {} }
                byKey[key] = o
                list[#list + 1] = o
            end
        end
    end
    if me then add(me, mine(), true) end
    for author, rec in Replica.Each("mkt") do
        if author ~= me and Guild.IsMember(author) then add(author, rec.d, false) end
    end
    local function asks(author, x)
        for k, at in pairs(x) do
            local o = byKey[k]
            if o and o.by ~= author and at >= o.at then
                local info = ns.Players.CharInfo(author)
                o.askers[#o.askers + 1] = { key = author, name = info and info.name or author, at = at }
                if author == me then o.asked = true end
            end
        end
    end
    for author, rec in Replica.Each("mktask") do
        if author ~= me and Guild.IsMember(author) then asks(author, rec.d.x) end
    end
    if me then asks(me, myAsks().x) end
    for _, o in ipairs(list) do
        table.sort(o.askers, function(a, b) return a.at < b.at end)
    end
    table.sort(list, function(a, b) return a.at > b.at end)
    cache = { list = list, byKey = byKey }
    return cache
end

local function ensure() return cache or Market.Build() end
function Market.All() return ensure().list end
function Market.Get(key) return ensure().byKey[key] end

-- Offers from others (what I can ask for), newest first.
function Market.Others()
    local out = {}
    for _, o in ipairs(Market.All()) do if not o.mine then out[#out + 1] = o end end
    return out
end

function Market.Mine()
    local out = {}
    for _, o in ipairs(Market.All()) do if o.mine then out[#out + 1] = o end end
    table.sort(out, function(a, b) return a.n < b.n end)
    return out
end

----------------------------------------------------------------------
-- Telling the owner (a line in their chat frame, once per ask)
----------------------------------------------------------------------
local told = {}
local function itemName(o)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if get then
        local ok, name, link = pcall(get, Market.ItemString(o.item, o.suffix))
        if ok and type(link) == "string" then return link end
        if ok and type(name) == "string" then return name end
    end
    return "item " .. o.item
end
local function notify()
    if Store.Settings().orderAlerts == false then return end
    for _, o in ipairs(Market.Mine()) do
        for _, a in ipairs(o.askers) do
            local k = o.key .. a.key .. a.at
            if not told[k] then
                told[k] = true
                ns.Print(string.format(ns.L["%s asks for your %s (Guild > Market)."], a.name, itemName(o)))
            end
        end
    end
end
Market._Notify = notify

----------------------------------------------------------------------
-- Export section "market"
----------------------------------------------------------------------
ns.Export.Section("market", function()
    local Json, out = ns.Json, ns.Json.Array()
    for _, o in ipairs(Market.All()) do
        local asked = Json.Array()
        for _, a in ipairs(o.askers) do asked[#asked + 1] = Util.Slug(a.key) or a.key end
        out[#out + 1] = { by = Util.Slug(o.by) or o.by, item_id = o.item, suffix_id = o.suffix or Json.null,
            quantity = o.qty, note = o.note or Json.null, at = Json.Time(o.at), asked_by = asked }
    end
    return out
end)

function Market:OnEnable()
    Bus.On("Replica.Changed", function(_, kind)
        if kind == "mkt" or kind == "mktask" then
            invalidate()
            ns.Coalesce("market.notify", 3, notify)
        end
    end)
    Bus.On("Guild.Changed", function()
        invalidate()
        if Guild.InGuild() and #mine().e > 0 then Replica.Publish("mkt", mine()) end
    end)
end
