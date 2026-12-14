----------------------------------------------------------------------
-- Angry Owl Nest - Guild bank (what the guild owns, and where it is)
--
-- Two sources, because guilds work differently:
--
--   * The game's guild bank. Whenever a member opens it, the add-on reads
--     the tabs they can see and the gold, and shares that view: one "gbank"
--     record per tab ("ana costa#1", "#2", ...). For each tab, the newest
--     view wins, whoever took it. Shown as "seen by Ana, 2 h ago".
--   * Banker characters. Officers name them in Officers > Officer tools (rules
--     "bankers"). A banker's add-on shares its own bags (page #1) and its
--     bank (page #2, refreshed each time the bank is opened). Records from
--     a character that is not (or no longer) a banker are ignored.
--
-- Nothing here moves an item: it only reads and shares counts.
-- The page is Guild > Guild bank (UI/Pages/Bank.lua); the farm goals are
-- compared with this stock.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Replica, ns.Guild
local Bank = ns:Module("Bank", { deps = { "Replica", "Rules", "Farm", "Export" } })
ns.Bank = Bank

Bank.MAX_TABS = 16
Bank.PAGE_ITEMS = 300          -- distinct items per page we write (~4 KB, a message holds 7.8)
Bank.BAGS, Bank.VAULT = 1, 2   -- banker pages

local S = Schema
local ITEMS = S.Map(S.Int(1, 2 ^ 31), S.Int(1, 2 ^ 31), 400)       -- item -> count
Bank.TAB_SCHEMA = S.Obj({
    u = S.Int(0, 2 ^ 40),                -- when it was read
    n = S.Opt(S.Text(32)),               -- tab name
    m = S.Opt(S.Int(0, 2 ^ 46)),         -- the guild bank's gold (copper)
    i = ITEMS,
})
Bank.STOCK_SCHEMA = S.Obj({
    u = S.Int(0, 2 ^ 40),
    m = S.Opt(S.Int(0, 2 ^ 46)),         -- the banker's own gold (bags page)
    i = ITEMS,
})

local function pageOk(max)
    return function(id, author)
        if type(id) ~= "string" then return false end
        local who, n = id:match("^(.+)#(%d+)$")
        n = tonumber(n)
        return who == author and n ~= nil and n >= 1 and n <= max
    end
end
Replica.Kind("gbank", { schema = Bank.TAB_SCHEMA, max = 400, idOk = pageOk(Bank.MAX_TABS) })
Replica.Kind("bstock", { schema = Bank.STOCK_SCHEMA, max = 100, idOk = pageOk(2) })

local cache
local function invalidate()
    cache = nil
    Bus.Emit("Bank.Changed")
end

local function pageNumber(id) return tonumber(id:match("#(%d+)$")) end

-- Keep the biggest stacks when a page would be too long.
local function trim(items)
    local list = {}
    for id, n in pairs(items) do list[#list + 1] = { id = id, n = n } end
    if #list <= Bank.PAGE_ITEMS then return items end
    table.sort(list, function(a, b) return a.n > b.n end)
    local out = {}
    for k = 1, Bank.PAGE_ITEMS do out[list[k].id] = list[k].n end
    return out
end

----------------------------------------------------------------------
-- The shared view
----------------------------------------------------------------------
-- {
--   items = { { item, total, places = { {kind, where, count, at, by} } } }, newest totals first
--   byItem = { [itemID] = that entry },
--   sources = { {kind = "gbank"|"banker", where, at, by, count} },
--   gold = { bank = copper or nil, bankAt, bankers = copper },
-- }
function Bank.Build()
    local items, byItem, sources = {}, {}, {}
    local gold = { bank = nil, bankAt = nil, bankers = 0 }
    local function add(itemID, count, place)
        local e = byItem[itemID]
        if not e then
            e = { item = itemID, total = 0, places = {} }
            byItem[itemID] = e
            items[#items + 1] = e
        end
        e.total = e.total + count
        e.places[#e.places + 1] = { kind = place.kind, where = place.where, count = count, at = place.at, by = place.by }
    end

    -- Guild bank: for each tab, the newest view from a current member.
    local tabs = {}
    for id, rec in Replica.Each("gbank") do
        local n = pageNumber(id)
        if n and Guild.IsMember(rec.a) and (not tabs[n] or rec.d.u > tabs[n].d.u) then tabs[n] = rec end
    end
    for n = 1, Bank.MAX_TABS do
        local rec = tabs[n]
        if rec then
            local where = rec.d.n or string.format(ns.L["Tab %d"], n)
            local src = { kind = "gbank", tab = n, where = where, at = rec.d.u, by = rec.a, count = 0 }
            for itemID, count in pairs(rec.d.i) do
                add(itemID, count, src)
                src.count = src.count + count
            end
            sources[#sources + 1] = src
            if rec.d.m and (not gold.bankAt or rec.d.u > gold.bankAt) then gold.bank, gold.bankAt = rec.d.m, rec.d.u end
        end
    end

    -- Banker characters: bags and bank.
    for id, rec in Replica.Each("bstock") do
        local n = pageNumber(id)
        if n and ns.Rules.IsBanker(rec.a) and Guild.IsMember(rec.a) then
            local who = (ns.Players.CharInfo(rec.a) or {}).name or rec.a
            local src = { kind = "banker", page = n, banker = rec.a, at = rec.d.u, by = rec.a, count = 0,
                where = string.format(n == Bank.BAGS and ns.L["%s (bags)"] or ns.L["%s (bank)"], who) }
            for itemID, count in pairs(rec.d.i) do
                add(itemID, count, src)
                src.count = src.count + count
            end
            sources[#sources + 1] = src
            if rec.d.m then gold.bankers = gold.bankers + rec.d.m end
        end
    end

    for _, e in ipairs(items) do table.sort(e.places, function(a, b) return a.count > b.count end) end
    table.sort(items, function(a, b)
        if a.total ~= b.total then return a.total > b.total end
        return a.item < b.item
    end)
    table.sort(sources, function(a, b)
        if a.kind ~= b.kind then return a.kind == "gbank" end
        return a.where < b.where
    end)
    cache = { items = items, byItem = byItem, sources = sources, gold = gold }
    return cache
end

local function ensure() return cache or Bank.Build() end
function Bank.Items() return ensure().items end
function Bank.Sources() return ensure().sources end
function Bank.Gold() return ensure().gold end
function Bank.Count(itemID)
    local e = ensure().byItem[itemID]
    return e and e.total or 0, e
end

-- Open farm goals with the stock: { goal, stock, missing } (missing = still to find).
function Bank.Goals()
    local out = {}
    for _, g in ipairs(ns.Farm.Goals()) do
        if not g.closed then
            local stock = Bank.Count(g.item)
            out[#out + 1] = { goal = g, stock = stock, missing = math.max(0, g.want - math.max(stock, g.have)) }
        end
    end
    return out
end

-- Items matching a search (item name when the game knows it, or the ID).
function Bank.Search(text)
    text = Util.Lower((text or ""):match("^%s*(.-)%s*$"))
    if text == "" then return Bank.Items() end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local out = {}
    for _, e in ipairs(Bank.Items()) do
        local name = get and get(e.item)
        if tostring(e.item) == text or (type(name) == "string" and Util.Lower(name):find(text, 1, true)) then
            out[#out + 1] = e
        end
    end
    return out
end

----------------------------------------------------------------------
-- Reading the game's guild bank (any member)
----------------------------------------------------------------------
local reading                          -- true while the guild bank is open

local function readGuildBank()
    if not (GetNumGuildBankTabs and GetGuildBankItemInfo and GetGuildBankItemLink) then return end
    local me = ns.Transport.MyKey()
    if not (me and Guild.Name()) then return end
    local now = Util.Now()
    local money = GetGuildBankMoney and tonumber(GetGuildBankMoney()) or nil
    local slots = _G.MAX_GUILDBANK_SLOTS_PER_TAB or 98
    local tabs = math.min(tonumber(GetNumGuildBankTabs()) or 0, Bank.MAX_TABS)
    for tab = 1, tabs do
        local name, _, viewable = GetGuildBankTabInfo(tab)
        if viewable then
            local items = {}
            for slot = 1, slots do
                local link = GetGuildBankItemLink(tab, slot)
                local id = link and tonumber(link:match("item:(%d+)"))
                local _, count = GetGuildBankItemInfo(tab, slot)
                if id and Util.Readable(count) and tonumber(count) and count > 0 then
                    items[id] = (items[id] or 0) + count
                end
            end
            local data = { u = now, n = Util.Readable(name) and name ~= "" and Util.CleanText(name, 32) or nil,
                m = money, i = trim(items) }
            local clean = Schema.Validate(Bank.TAB_SCHEMA, data)
            if clean then Replica.Publish("gbank", clean, me .. "#" .. tab) end
        end
    end
    if ns.Firsts then ns.Firsts.Done("bank") end
    invalidate()
end
Bank._ReadGuildBank = readGuildBank

local function guildBankOpened()
    reading = true
    if GetNumGuildBankTabs and QueryGuildBankTab then
        for tab = 1, math.min(tonumber(GetNumGuildBankTabs()) or 0, Bank.MAX_TABS) do QueryGuildBankTab(tab) end
    end
    -- The server answers tab by tab: read once it has settled.
    ns.Coalesce("bank.gbank", 3, function() if reading then pcall(readGuildBank) end end)
end

----------------------------------------------------------------------
-- A banker's own bags and bank
----------------------------------------------------------------------
local function readContainers(bags)
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return nil end
    local items, seen = {}, {}
    for _, bag in ipairs(bags) do
        if bag and not seen[bag] then
            seen[bag] = true
            local ok, n = pcall(C.GetContainerNumSlots, bag)
            for slot = 1, (ok and tonumber(n) or 0) do
                local info = C.GetContainerItemInfo(bag, slot)
                local id, count = info and info.itemID, info and info.stackCount
                if id and Util.Readable(count) and tonumber(count) and count > 0 then
                    items[id] = (items[id] or 0) + count
                end
            end
        end
    end
    return items
end

local function bagIDs()
    local out = {}
    for b = 0, (_G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4) do out[#out + 1] = b end
    return out
end

-- Bank containers: the old layout (BANK_CONTAINER and the bank bags) and the
-- tabbed one; whichever this client has answers, the others have 0 slots.
local function bankIDs()
    local out = { _G.BANK_CONTAINER or -1 }
    local first = (_G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4) + 1
    for b = first, first + (_G.NUM_BANKBAGSLOTS or 7) - 1 do out[#out + 1] = b end
    local E = Enum and Enum.BagIndex
    if E then
        for k = 1, 6 do
            local id = E["CharacterBankTab_" .. k]
            if id then out[#out + 1] = id end
        end
    end
    return out
end

local function publishStock(page, items, money)
    local me = ns.Transport.MyKey()
    if not (me and items and Guild.Name() and ns.Rules.IsBanker(me)) then return end
    local clean = Schema.Validate(Bank.STOCK_SCHEMA, { u = Util.Now(), m = money, i = trim(items) })
    if clean then
        Replica.Publish("bstock", clean, me .. "#" .. page)
        invalidate()
    end
end

function Bank.ReadBags()
    if not ns.Rules.IsBanker(ns.Transport.MyKey()) then return end
    publishStock(Bank.BAGS, readContainers(bagIDs()), GetMoney and tonumber(GetMoney()) or nil)
end

function Bank.ReadVault()
    if not ns.Rules.IsBanker(ns.Transport.MyKey()) then return end
    publishStock(Bank.VAULT, readContainers(bankIDs()))
end

-- Am I a banker? (the page explains what my add-on shares)
function Bank.IAmBanker() return ns.Rules.IsBanker(ns.Transport.MyKey()) end

----------------------------------------------------------------------
-- Export section "bank" (Modules/Export.lua)
----------------------------------------------------------------------
ns.Export.Section("bank", function()
    local Json = ns.Json
    local g = Bank.Gold()
    local out = { guild_bank_gold = g.bank or Json.null, bankers_gold = g.bankers,
        sources = Json.Array(), items = Json.Array() }
    for _, s in ipairs(Bank.Sources()) do
        out.sources[#out.sources + 1] = { kind = s.kind == "gbank" and "guild_bank" or "banker", where = s.where,
            seen_at = Json.Time(s.at), seen_by = Util.Slug(s.by) or s.by }
    end
    for _, e in ipairs(Bank.Items()) do
        local places = Json.Array()
        for _, p in ipairs(e.places) do
            places[#places + 1] = { kind = p.kind == "gbank" and "guild_bank" or "banker", where = p.where,
                count = p.count }
        end
        out.items[#out.items + 1] = { item_id = e.item, total = e.total, places = places }
    end
    return out
end)

----------------------------------------------------------------------
local GUILD_BANKER, BANKER
function Bank:OnEnable()
    Bus.On("Replica.Changed", function(_, kind) if kind == "gbank" or kind == "bstock" then invalidate() end end)
    Bus.On("Rules.Changed", invalidate)
    Bus.On("Guild.Changed", invalidate)
    Bus.On("Farm.Changed", function() Bus.Emit("Bank.Changed") end)

    local PI = Enum and Enum.PlayerInteractionType
    GUILD_BANKER, BANKER = PI and PI.GuildBanker, PI and PI.Banker
    Bus.On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, kind)
        if GUILD_BANKER and kind == GUILD_BANKER then guildBankOpened()
        elseif BANKER and kind == BANKER then ns.Coalesce("bank.vault", 1, function() pcall(Bank.ReadVault) end) end
    end)
    Bus.On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind)
        if GUILD_BANKER and kind == GUILD_BANKER then reading = false end
    end)
    Bus.On("GUILDBANKFRAME_OPENED", guildBankOpened)
    Bus.On("GUILDBANKFRAME_CLOSED", function() reading = false end)
    Bus.On("GUILDBANKBAGSLOTS_CHANGED", function()
        if reading then ns.Coalesce("bank.gbank", 3, function() if reading then pcall(readGuildBank) end end) end
    end)
    Bus.On("BANKFRAME_OPENED", function() ns.Coalesce("bank.vault", 1, function() pcall(Bank.ReadVault) end) end)
    -- Bags: after any change, at most once every 30 s; and once at login.
    Bus.On("BAG_UPDATE_DELAYED", function() ns.Coalesce("bank.bags", 30, function() pcall(Bank.ReadBags) end) end)
    ns.After(20, function() pcall(Bank.ReadBags) end)
end
