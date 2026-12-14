----------------------------------------------------------------------
-- Angry Owl Nest - Guild farm and donations
--
-- Farm goals: an officer posts an item the guild needs, how many, and a
-- note (where it drops, which mob, the drop rate...). "farm" records, one
-- per officer, counted only while their author is an officer.
--
-- Donation ledger: what each member gave. Written ONLY by officers, so a
-- member cannot inflate their own (or a friend's) donations:
--   * automatically, when a member trades items or gold to an officer
--     (and the officer gives nothing back: a purchase is not a donation);
--   * by hand, for anything else (mail, guild bank, ...).
-- "don" records, several pages per officer ("ana costa#1", "#2", ...), 100
-- entries per page at most, and never more than one message. The ledger only grows; a reward system can read it
-- later (Donations, Export) without anything to migrate.
--
-- A goal's progress = what the ledger says was given of that item since the
-- goal was posted.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Farm = ns:Module("Farm", { deps = { "Replica", "Players", "Banlist", "Economy", "Crafting", "Export" } })
ns.Farm = Farm

Farm.MAX_GOALS = 40
Farm.NOTE_MAX = 120
Farm.COMMENT_MAX = 60
Farm.PAGE_SIZE = 100            -- entries at most per page...
Farm.PAGE_BYTES = 6800          -- ...and a page must fit in one message (limit 7872, minus the envelope)
Farm.MAX_PAGES = 250            -- about 70 entries per page: ~17 000 gifts per officer
Farm.GOLD = 0                  -- item id 0 in the ledger = gold (count in copper)
Farm.SOURCES = { "trade", "mail", "bank", "manual" }

local S = Schema
local ID = S.Int(0, 2 ^ 31)
local STAMP = S.Int(0, 2 ^ 40)
local GOAL = S.Obj({
    id = STAMP,                                    -- when posted (also its id)
    i = S.Int(1, 2 ^ 31),                          -- item
    w = S.Int(1, 1000000),                         -- how many wanted
    t = S.Opt(S.Text(Farm.NOTE_MAX)),              -- where / how to get it
    p = S.Opt(S.Int(1, 2 ^ 31)),                   -- for this crafted item
    x = S.Opt(S.Bool()),                           -- closed
})
Farm.GOALS_SCHEMA = S.Obj({ u = STAMP, g = S.List(GOAL, 64) })         -- we write at most MAX_GOALS
local ENTRY = S.Obj({
    w = S.Text(48),                                -- donor (character name)
    i = ID,                                        -- item, 0 = gold
    n = S.Int(1, 2 ^ 40),                          -- count (copper for gold)
    t = STAMP,                                     -- when
    s = S.Tag(),                                   -- known: Farm.SOURCES
    c = S.Opt(S.Text(Farm.COMMENT_MAX)),
})
Farm.PAGE_SCHEMA = S.Obj({ u = STAMP, e = S.List(ENTRY, 160) })        -- we write at most PAGE_SIZE

-- Ledger page ids: "<author>#<n>".
local function pageOk(id, author)
    if type(id) ~= "string" then return false end
    local who, n = id:match("^(.+)#(%d+)$")
    n = tonumber(n)
    return who == author and n ~= nil and n >= 1 and n <= Farm.MAX_PAGES
end
Farm._PageOk = pageOk

Replica.Kind("farm", { schema = Farm.GOALS_SCHEMA, max = 100 })
Replica.Kind("don", { schema = Farm.PAGE_SCHEMA, max = 3000, idOk = pageOk })

local cache
local function invalidate()
    cache = nil
    Bus.Emit("Farm.Changed")
end
Farm._Invalidate = invalidate

function Farm.IsOfficer()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

-- My data for this guild: { goals = {u,g}, pages = { [n] = {u,e} } }.
local function own()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    if type(g.farm) ~= "table" then g.farm = {} end
    local f = g.farm
    f.goals = (type(f.goals) == "table" and Schema.Validate(Farm.GOALS_SCHEMA, f.goals)) or { u = 0, g = {} }
    if type(f.pages) ~= "table" then f.pages = {} end
    for n, p in pairs(f.pages) do
        f.pages[n] = (type(n) == "number" and Schema.Validate(Farm.PAGE_SCHEMA, p)) or nil
    end
    return f
end

local function bump(t) t.u = math.max(Util.Now(), (t.u or 0) + 1) end

-- My goals and ledger pages, back from the guild after a lost SavedVariables (D51).
Replica.OnRestore("farm", function(_, data)
    local f = own()
    if f and Replica.TakeBack(f, "goals", data) then invalidate() end
end)
Replica.OnRestore("don", function(id, data)
    local f, n = own(), tonumber(id:match("#(%d+)$"))
    if f and n and Replica.TakeBack(f.pages, n, data) then invalidate() end
end)

-- Send a ledger page at most every 2 seconds: twenty gifts in a row are one
-- message, not twenty copies of a 7 KB page.
local function publishPage(n)
    ns.Coalesce("farm.page." .. n, 2, function()
        local f = own()
        local me = ns.Transport.MyKey()
        if f and f.pages[n] and me then
            Replica.Publish("don", f.pages[n], me .. "#" .. n)
            invalidate()
        end
    end)
end

----------------------------------------------------------------------
-- Goals (officers)
----------------------------------------------------------------------
-- Post a goal. Returns the goal id, or nil and an error key.
function Farm.AddGoal(itemID, want, note, forItem)
    if not Farm.IsOfficer() then return nil, "Only officers can post farm goals." end
    itemID, want = tonumber(itemID), tonumber(want)
    if not itemID or itemID < 1 or itemID ~= math.floor(itemID) then return nil, "Pick an item." end
    if not want or want < 1 or want > 1000000 then return nil, "How many?" end
    local f = own()
    if not f then return nil, "Not in a guild" end
    local open = 0
    for _, g in ipairs(f.goals.g) do if not g.x then open = open + 1 end end
    if #f.goals.g >= Farm.MAX_GOALS then
        -- Make room by forgetting the oldest closed goal.
        for i, g in ipairs(f.goals.g) do
            if g.x then table.remove(f.goals.g, i); break end
        end
        if #f.goals.g >= Farm.MAX_GOALS then return nil, "Too many goals: close some first." end
    end
    note = Util.CleanText(note or "", Farm.NOTE_MAX)
    local id = Util.Now()
    for _, g in ipairs(f.goals.g) do if g.id >= id then id = g.id + 1 end end
    f.goals.g[#f.goals.g + 1] = { id = id, i = itemID, w = math.floor(want), t = note ~= "" and note or nil,
        p = tonumber(forItem) }
    bump(f.goals)
    Replica.Publish("farm", f.goals)
    invalidate()
    return id
end

-- Post a crafted item and its reagents (from the recipe catalog), `count` times.
function Farm.AddWithReagents(itemID, count, note)
    local recipe, per = ns.Crafting.RecipeOfItem(tonumber(itemID))
    if not recipe then return Farm.AddGoal(itemID, count, note) end
    local made = 0
    local crafts = math.ceil((tonumber(count) or 1) / math.max(1, per or 1))
    for _, r in ipairs(ns.Crafting.Reagents(recipe)) do
        if Farm.AddGoal(r.item, r.need * crafts, note, itemID) then made = made + 1 end
    end
    return made > 0 and made or nil, made == 0 and "Pick an item." or nil
end

local function editGoal(id, fn)
    if not Farm.IsOfficer() then return false end
    local f = own()
    if not f then return false end
    for i, g in ipairs(f.goals.g) do
        if g.id == id then
            fn(f.goals.g, i, g)
            bump(f.goals)
            Replica.Publish("farm", f.goals)
            invalidate()
            return true
        end
    end
    return false
end

function Farm.CloseGoal(id, closed) return editGoal(id, function(_, _, g) g.x = closed ~= false or nil end) end
function Farm.RemoveGoal(id) return editGoal(id, function(list, i) table.remove(list, i) end) end

----------------------------------------------------------------------
-- Ledger (officers write)
----------------------------------------------------------------------
-- Record a donation. donor: a character name; itemID 0 = gold (count in copper).
function Farm.Record(donor, itemID, count, source, comment)
    if not Farm.IsOfficer() then return nil, "Only officers can record donations." end
    local f0 = own()
    if f0 and next(f0.pages) == nil and not Replica.Settled() then
        return nil, "Getting your past records back from the guild: try again in a minute."
    end
    local name, key = ns.Banlist.CleanName(donor)
    if not key then return nil, "Enter a character name." end
    if not Guild.IsMember(key) then return nil, "Not a guild member." end
    itemID, count = tonumber(itemID), tonumber(count)
    if not itemID or itemID < 0 or itemID ~= math.floor(itemID) then return nil, "Pick an item." end
    if not count or count < 1 or count ~= math.floor(count) then return nil, "How many?" end
    local known = false
    for _, k in ipairs(Farm.SOURCES) do if k == source then known = true end end
    if not known then source = "manual" end
    local f = own()
    if not f then return nil, "Not in a guild" end
    comment = Util.CleanText(comment or "", Farm.COMMENT_MAX)
    local entry = { w = name, i = itemID, n = count, t = Util.Now(), s = source, c = comment ~= "" and comment or nil }
    local n = 0
    for k in pairs(f.pages) do if k > n then n = k end end
    local page = f.pages[n]
    if page then
        page.e[#page.e + 1] = entry
        if #page.e > Farm.PAGE_SIZE or #ns.Codec.Encode(page) > Farm.PAGE_BYTES then
            page.e[#page.e] = nil
            page = nil
        end
    end
    if not page then
        n = n + 1
        if n > Farm.MAX_PAGES then return nil, "The ledger is full." end
        page = { u = 0, e = { entry } }
        f.pages[n] = page
    end
    bump(page)
    publishPage(n)
    return true
end

-- Remove one of MY entries (a mistake, a trade that was not a gift). `e` is
-- an entry from Entries(); it is found again by its content, not its position.
function Farm.Unrecord(e)
    if not (Farm.IsOfficer() and type(e) == "table") then return false end
    local f = own()
    local pageN = e.page
    local page = f and f.pages[pageN]
    if not page then return false end
    local index
    for i, x in ipairs(page.e) do
        if x.t == e.at and x.i == e.item and x.n == e.count and x.w == e.donorName then index = i; break end
    end
    if not index then return false end
    table.remove(page.e, index)
    bump(page)
    publishPage(pageN)
    return true
end

----------------------------------------------------------------------
-- The shared view
----------------------------------------------------------------------
function Farm.Build()
    local goals, entries = {}, {}
    for author, rec in Replica.Each("farm") do
        if ns.Rules.Trusted(rec.a) then
            for _, g in ipairs(rec.d.g) do
                goals[#goals + 1] = { key = author .. ":" .. g.id, author = rec.a, id = g.id, item = g.i, want = g.w,
                    note = g.t, forItem = g.p, closed = g.x == true, at = g.id, mine = author == ns.Transport.MyKey() }
            end
        end
    end
    for id, rec in Replica.Each("don") do
        if ns.Rules.Trusted(rec.a) then
            local n = tonumber(id:match("#(%d+)$"))
            for idx, e in ipairs(rec.d.e) do
                local _, donorKey = ns.Banlist.CleanName(e.w)
                entries[#entries + 1] = { donor = donorKey or e.w, donorName = e.w, item = e.i, count = e.n, at = e.t,
                    source = e.s, comment = e.c, by = rec.a, page = n, index = idx,
                    mine = rec.a == ns.Transport.MyKey() }
            end
        end
    end
    table.sort(entries, function(x, y) return x.at > y.at end)

    -- Per player (characters grouped by account).
    local players, byPlayer = {}, {}
    for _, e in ipairs(entries) do
        local p = ns.Players.OfChar(e.donor)
        local pid = p and p.id or e.donor
        local pl = byPlayer[pid]
        if not pl then
            pl = { id = pid, name = p and p.name or e.donorName, items = 0, gold = 0, gifts = 0, last = 0,
                entries = {}, byItem = {}, class = (ns.Players.CharInfo(e.donor) or {}).class }
            byPlayer[pid] = pl
            players[#players + 1] = pl
        end
        pl.gifts = pl.gifts + 1
        if e.item == Farm.GOLD then pl.gold = pl.gold + e.count
        else
            pl.items = pl.items + e.count
            pl.byItem[e.item] = (pl.byItem[e.item] or 0) + e.count
        end
        if e.at > pl.last then pl.last = e.at end
        pl.entries[#pl.entries + 1] = e
    end
    table.sort(players, function(x, y)
        if x.gifts ~= y.gifts then return x.gifts > y.gifts end
        return x.name < y.name
    end)

    -- Goal progress: that item, given since the goal was posted.
    for _, g in ipairs(goals) do
        g.have, g.donors = 0, {}
        local seen = {}
        for _, e in ipairs(entries) do
            if e.item == g.item and e.at >= g.at then
                g.have = g.have + e.count
                local p = ns.Players.OfChar(e.donor)
                local name = p and p.name or e.donorName
                if not seen[name] then seen[name] = { name = name, count = 0 }; g.donors[#g.donors + 1] = seen[name] end
                seen[name].count = seen[name].count + e.count
            end
        end
        table.sort(g.donors, function(x, y) return x.count > y.count end)
    end
    table.sort(goals, function(x, y)
        if x.closed ~= y.closed then return not x.closed end
        return x.at > y.at
    end)
    local byItem = {}
    for _, g in ipairs(goals) do if not g.closed and not byItem[g.item] then byItem[g.item] = g end end
    cache = { goals = goals, entries = entries, players = players, goalByItem = byItem }
    return cache
end

local function ensure() return cache or Farm.Build() end
function Farm.Goals() return ensure().goals end
function Farm.Entries() return ensure().entries end
function Farm.Donors() return ensure().players end
function Farm.GoalOfItem(itemID) return ensure().goalByItem[itemID] end
function Farm.GetGoal(key)
    for _, g in ipairs(ensure().goals) do if g.key == key then return g end end
end

-- Wowhead (Forever section) for an item.
function Farm.WowheadURL(itemID)
    return string.format("https://www.wowhead.com/forever/item=%d", itemID)
end

----------------------------------------------------------------------
-- Export sections "farm_goals" and "donations" (Modules/Export.lua)
----------------------------------------------------------------------
ns.Export.Section("donations", function()
    local Json, list = ns.Json, ns.Json.Array()
    for _, e in ipairs(Farm.Entries()) do
        local p = ns.Players.OfChar(e.donor)
        list[#list + 1] = { player = p and p.name or e.donorName, character = Util.Slug(e.donor) or e.donor,
            item_id = e.item, count = e.count, at = Json.Time(e.at), source = e.source,
            recorded_by = Util.Slug(e.by) or e.by, comment = e.comment or Json.null }
    end
    return list
end)

ns.Export.Section("farm_goals", function()
    local Json, list = ns.Json, ns.Json.Array()
    for _, g in ipairs(Farm.Goals()) do
        list[#list + 1] = { item_id = g.item, wanted = g.want, given = g.have, note = g.note or Json.null,
            for_item_id = g.forItem or Json.null, posted_at = Json.Time(g.at), posted_by = Util.Slug(g.author) or g.author,
            closed = g.closed }
    end
    return list
end)

-- Donations and goals as JSON (the export envelope, these two sections).
function Farm.Export()
    return ns.Export.Text({ "donations", "farm_goals" }), #Farm.Entries()
end

----------------------------------------------------------------------
-- Trades: an officer receives items or gold from a member
--
-- A trade is never recorded by itself (Kawa, 2026-12-10: an enchant trade
-- showed up as gifts). After a trade where the officer received something
-- and gave nothing back, a small window asks "Record as a donation?"; one
-- click. Trades that use the "will not be traded" slot (enchants, lockpicking:
-- a service) are not even asked about.
----------------------------------------------------------------------
local trade                        -- { partner, items = { {id, n} }, money, gave, service }
local pending                      -- the last trade waiting for the officer's answer

local function itemIdOf(link)
    return link and tonumber(link:match("item:(%d+)")) or nil
end

local function snapshot()
    if not trade then return end
    -- After the trade completes, the window is empty: keep what we saw.
    if TradeFrame and TradeFrame.IsShown and not TradeFrame:IsShown() then return end
    local items = {}
    for i = 1, 6 do                -- slot 7 is "will not be traded"
        local link = GetTradeTargetItemLink and GetTradeTargetItemLink(i)
        local _, _, count = GetTradeTargetItemInfo(i)
        local id = itemIdOf(link)
        if id and Util.Readable(count) then items[#items + 1] = { id = id, n = tonumber(count) or 1 } end
    end
    trade.items = items
    trade.money = (GetTargetTradeMoney and tonumber(GetTargetTradeMoney())) or 0
    -- Did I give anything? Then it is a purchase or an exchange, not a gift.
    local gave = (GetPlayerTradeMoney and tonumber(GetPlayerTradeMoney()) or 0) > 0
    for i = 1, 6 do
        if GetTradePlayerItemLink and GetTradePlayerItemLink(i) then gave = true end
    end
    trade.gave = gave
    -- Something in the "will not be traded" slot: an enchant or another service.
    trade.service = (GetTradePlayerItemLink and GetTradePlayerItemLink(7) ~= nil)
        or (GetTradeTargetItemLink and GetTradeTargetItemLink(7) ~= nil)
end
Farm._Snapshot = snapshot

-- The officer's answer to the question: record the last trade, or not.
function Farm.ConfirmTrade(yes)
    local t = pending
    pending = nil
    if not (t and yes) then return false end
    for _, it in ipairs(t.items) do Farm.Record(t.partner, it.id, it.n, "trade") end
    if t.money > 0 then Farm.Record(t.partner, Farm.GOLD, t.money, "trade") end
    ns.Print(string.format(ns.L["Donation recorded: %s (%d item(s)%s). Undo it in Feathers > Donations."], t.partner,
        #t.items, t.money > 0 and (", " .. ns.Economy.Money(t.money)) or ""))
    return true
end
function Farm.PendingTrade() return pending end

local function ask(t)
    pending = t
    local what = string.format(ns.L["%d item(s)"], #t.items) .. (t.money > 0 and (", " .. ns.Economy.Money(t.money)) or "")
    if StaticPopupDialogs and StaticPopup_Show then
        StaticPopupDialogs.ANGRYOWLNEST_DONATION = StaticPopupDialogs.ANGRYOWLNEST_DONATION or {
            button1 = ns.L["Yes, a donation"], button2 = ns.L["No"],
            OnAccept = function() Farm.ConfirmTrade(true) end,
            OnCancel = function() Farm.ConfirmTrade(false) end,
            timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        }
        StaticPopupDialogs.ANGRYOWLNEST_DONATION.text = string.format(
            ns.L["Angry Owl Nest: record this trade from %s (%s) as a guild donation?"], t.partner, what)
        StaticPopup_Show("ANGRYOWLNEST_DONATION")
    else
        ns.Print(ns.L["Trade from a member: record it as a donation in Feathers > Donations if it was one."])
    end
end

local function commitTrade()
    local t = trade
    trade = nil
    if not (t and t.partner) or not Store.Settings().farmTrades then return end
    if #t.items == 0 and t.money == 0 then return end
    if t.service or t.gave then return end        -- a service or an exchange: not a gift
    ask(t)
end
Farm._CommitTrade = commitTrade

function Farm:OnEnable()
    Bus.On("Replica.Changed", function(_, kind) if kind == "farm" or kind == "don" then invalidate() end end)
    Bus.On("Players.Changed", invalidate)
    Bus.On("Guild.Changed", invalidate)

    Bus.On("TRADE_SHOW", function()
        trade = nil
        if not Farm.IsOfficer() then return end
        local partner = Util.UnitName("NPC")
        local _, key = ns.Banlist.CleanName(partner)
        if key and Guild.IsMember(key) then trade = { partner = partner, items = {}, money = 0 } end
    end)
    for _, ev in ipairs({ "TRADE_TARGET_ITEM_CHANGED", "TRADE_PLAYER_ITEM_CHANGED", "TRADE_MONEY_CHANGED",
        "TRADE_ACCEPT_UPDATE" }) do
        Bus.On(ev, function() pcall(snapshot) end)
    end
    -- The game confirms a completed trade with a UI message.
    Bus.On("UI_INFO_MESSAGE", function(_, _, msg)
        if trade and Util.Readable(msg) and msg == ERR_TRADE_COMPLETE then commitTrade() end
    end)
    Bus.On("TRADE_REQUEST_CANCEL", function() trade = nil end)
end
