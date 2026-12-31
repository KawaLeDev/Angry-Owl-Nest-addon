----------------------------------------------------------------------
-- Angry Owl Nest - Guild tax (My hub > My guild tax, D131, Kawa 2026-12-23)
--
-- Voluntary: a player picks a percentage of what they earn for the guild
-- bank. The add-on follows their gold, works out what is due, and pays it at
-- the guild bank, on a click ("Pay now") or by itself if they ticked it.
--
-- Where gold comes from is told by the window that is open when it moves
-- (vendor, mailbox, trade...) and by the game's loot and quest messages.
-- Officers choose which income sources count (rules field `tx`). Never
-- counted: player mail, auction deposits given back, outbid refunds, guild
-- bank withdrawals.
--
-- Money mails: every mail with gold in the inbox is known beforehand (sale,
-- refund, or a player's mail), and gold is only counted when it arrives, once
-- per mail. So "take all" add-ons miss nothing and count nothing twice.
--
-- The day-by-day detail stays on this account. Shared ("gtax", one record per
-- character): the percentage and what was paid, nothing else.
--
-- The way gold sources are told apart and deposits are confirmed comes from
-- Guild Coffers by FoobyGitHub (MIT License, notice in LICENSE).
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Tax = ns:Module("Tax", { deps = { "Replica", "Rules", "Players", "Charter" } })
ns.Tax = Tax

Tax.RECOMMENDED = 5            -- percent, until the officers save another one
Tax.MAX_RATE = 50
Tax.AUTO_MIN = 10000           -- the automatic payment waits for 1 gold due (short guild bank log)
Tax.KEEP_DAYS = 62
Tax.MONEY_DAYS = 400            -- income and spending per day, for My hub > My economy (D164)
Tax.KEEP_STEPS = { 0, 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000 }   -- gold always kept on me

-- Income sources an officer can switch off; all count by default.
Tax.SOURCES = { "loot", "quest", "vendor", "auction", "trade" }
Tax.INCOME = { "loot", "quest", "vendor", "auction", "trade", "mail", "other" }
Tax.SPENT = { "repair", "buy", "train", "flight", "auction", "trade", "mail", "other" }

local S = Schema
Tax.SCHEMA = S.Obj({
    u = S.Int(0, 2 ^ 40),
    r = S.Int(0, 100),                                             -- percentage, 0 = not taking part
    p = S.Int(0, 2 ^ 46),                                          -- paid by this character, copper
    l = S.Opt(S.Int(0, 2 ^ 40)),                                   -- last payment
    m = S.Opt(S.Map(S.Int(202001, 209912), S.Int(0, 2 ^ 46), 24)), -- paid per month
})
Replica.Kind("gtax", { schema = Tax.SCHEMA, max = 600 })

local function gameTime() return GetTime and GetTime() or 0 end
local function changed() Bus.Emit("Tax.Changed") end

----------------------------------------------------------------------
-- What is kept on this account
----------------------------------------------------------------------
function Tax.DayKey(t)
    local d = Util.Date(t or Util.Now())
    return d.year * 10000 + d.month * 100 + d.day
end
local function monthKey(t) return math.floor(Tax.DayKey(t) / 100) end

local function int(v) return Util.Finite(v) and math.max(0, math.floor(v)) or 0 end

-- The choice and the bill, one per guild for the whole account:
-- { rate (nil = no answer yet), auto, keep, owed (may hold a fraction of a copper),
--   days = { [day] = { b counted income, t tax } }, chars = { [charKey] = my shared record } }
local function state()
    local name = Guild.Name()
    if not name then return nil end
    local all = Store.Sub(Store.Account(), "tax")
    local st = Store.Sub(all, name:lower())
    st.rate = Util.Int(st.rate, 0, Tax.MAX_RATE)
    st.keep = int(st.keep)
    st.owed = math.max(0, Util.Finite(st.owed) or 0)
    if type(st.days) ~= "table" then st.days = {} end
    if type(st.chars) ~= "table" then st.chars = {} end
    return st
end
Tax._State = state

-- What moved, per character and day: { i = { source = copper }, x = { ... } }.
local function dayOf(t)
    local me = ns.Transport.MyKey()
    if not me then return nil end
    local days = Store.Sub(Store.Sub(Store.Account(), "money"), me)
    local d = Store.Sub(days, Tax.DayKey(t))
    Store.Sub(d, "i")
    Store.Sub(d, "x")
    return d
end

local function prune()
    local function clean(days, keep)
        local first = Tax.DayKey(Util.Now() - keep * 86400)
        for k in pairs(days) do if type(k) ~= "number" or k < first then days[k] = nil end end
    end
    for _, days in pairs(Store.Sub(Store.Account(), "money")) do if type(days) == "table" then clean(days, Tax.MONEY_DAYS) end end
    for _, st in pairs(Store.Sub(Store.Account(), "tax")) do
        if type(st) == "table" and type(st.days) == "table" then clean(st.days, Tax.KEEP_DAYS) end
    end
end

----------------------------------------------------------------------
-- The guild's settings (officers) and my choice
----------------------------------------------------------------------
function Tax.Recommended() return ns.Rules.Get().tx.r or Tax.RECOMMENDED end
function Tax.Counts(source)
    for _, k in ipairs(Tax.SOURCES) do if k == source then return not ns.Rules.Get().tx.off[k] end end
    return false
end

-- The presentation players read on My guild tax. Kawa's text, until an officer saves another one.
-- A line starting with "- " is a point of the list (the page gives it an icon).
Tax.SPEECH_MAX = 900
function Tax.DefaultSpeech(rate)
    return table.concat({
        "A small part of the gold you earn goes to the guild bank, and it comes back to the members:",
        "- more guild bank pages",
        "- the crafting recipes we are missing",
        "- herbs for the raid and PvP consumables",
        "- in the long run, materials for big crafts: Lionheart Helm, the dawn tunic, etc.",
        string.format("We recommend starting with %d %%. We will adjust it together.", rate or Tax.Recommended()),
        "It is not mandatory. If you do not take part, you simply do not get these advantages.",
    }, "\n")
end
function Tax.Speech()
    local own = ns.Rules.Get().tx.s
    if own and own ~= "" then return ns.Charter.Unwrap(own), true end
    return Tax.DefaultSpeech(), false
end

-- Officers: the recommended percentage, which sources count ({ loot = true, trade = false... }) and
-- the presentation text (nil = as it was; empty or the default text = the default).
function Tax.SetRules(rate, on, speech)
    rate = Util.Int(rate, 0, Tax.MAX_RATE)
    if not rate then return nil, "Invalid value." end
    local own = ns.Rules.Get().tx.s
    if speech ~= nil then
        speech = tostring(speech):gsub("\r", ""):gsub("|", "/"):gsub("^%s+", ""):gsub("%s+$", "")
        if #speech > Tax.SPEECH_MAX then return nil, "The presentation text is too long." end
        if speech == "" or speech == Tax.DefaultSpeech(rate) or speech == Tax.DefaultSpeech() then own = nil
        else own = ns.Charter.Wrap(speech) end
    end
    return ns.Rules.Edit(function(c)
        local off = {}
        for _, k in ipairs(Tax.SOURCES) do if on[k] == false then off[k] = true end end
        c.tx = { r = rate, off = off, s = own }
    end)
end

-- My shared record for this character.
local function mine(st)
    local me = ns.Transport.MyKey()
    if not me then return nil end
    local ok = type(st.chars[me]) == "table" and Schema.Validate(Tax.SCHEMA, st.chars[me])
    st.chars[me] = ok or { u = 0, r = st.rate or 0, p = 0 }
    return st.chars[me]
end

local function publish(st)
    local rec = mine(st)
    if not rec then return end
    rec.r = st.rate or 0
    rec.u = math.max(Util.Now(), (rec.u or 0) + 1)
    Replica.Publish("gtax", Util.Copy(rec))
end

-- Lost add-on files (D51): what I paid and my percentage come back from the guild.
-- The automatic payment does not: it has to be ticked again.
Replica.OnRestore("gtax", function(_, data)
    local st = state()
    local me = ns.Transport.MyKey()
    if not (st and me) then return end
    if Replica.TakeBack(st.chars, me, data) then
        if st.rate == nil and data.r > 0 then st.rate = Util.Int(data.r, 0, Tax.MAX_RATE) end
        changed()
    end
end)

-- { rate, answered, auto, keep, owed, paid, month, last } for my page.
function Tax.Mine()
    local st = state()
    local out = { rate = 0, answered = false, auto = false, keep = 0, owed = 0, paid = 0, month = 0 }
    if not st then return out end
    out.rate, out.answered = st.rate or 0, st.rate ~= nil
    out.auto, out.keep, out.owed = st.auto == true, st.keep, math.floor(st.owed)
    local month = monthKey()
    for _, r in pairs(st.chars) do
        if type(r) == "table" then
            out.paid = out.paid + int(r.p)
            out.month = out.month + int(type(r.m) == "table" and r.m[month])
            if r.l and (not out.last or r.l > out.last) then out.last = r.l end
        end
    end
    return out
end

-- Save my choice. rate 0 = not taking part: nothing is due any more.
-- A new percentage only counts for gold earned from now on.
function Tax.Save(rate, auto, keep)
    local st = state()
    rate = Util.Int(rate, 0, Tax.MAX_RATE)
    if not st then return nil, "You are not in a guild." end
    if not rate then return nil, "Invalid value." end
    if rate == 0 then
        for _, d in ipairs(Tax.Week(Tax.KEEP_DAYS).days) do
            local x = st.days[d.day]
            if x then x.t = math.max(0, (x.t or 0) - d.due) end
        end
        st.owed = 0
    end
    st.rate, st.auto, st.keep = rate, auto == true and rate > 0, int(keep)
    publish(st)
    changed()
    return true
end

----------------------------------------------------------------------
-- Counting
----------------------------------------------------------------------
local function addTax(source, copper)
    local st = Guild.InGuild() and state()
    if not (st and Tax.Counts(source)) then return end
    local d = Store.Sub(st.days, Tax.DayKey())
    d.b = math.max(0, (d.b or 0) + copper)
    local t = copper * (st.rate or 0) / 100
    if t < 0 then t = -math.min(-t, d.t or 0, st.owed) end        -- an item bought back
    d.t = (d.t or 0) + t
    st.owed = math.max(0, st.owed + t)
end

-- Every move of gold, for My economy (Modules/Ledger.lua): side "i" (in) or "x" (out), what it is, copper
-- (below 0 = given back), more = { who, s = item name, n = how many, f = "dep" | "back" }.
local function moved(side, what, copper, more) Bus.Emit("Tax.Moved", side, what, copper, more) end

local function earn(source, copper, more)
    local d = copper ~= 0 and dayOf()
    if not d then return end
    moved("i", source, copper, more)
    d.i[source] = math.max(0, (d.i[source] or 0) + copper)
    addTax(source, copper)
    changed()
end

local function spend(what, copper, more)
    local d = copper ~= 0 and dayOf()
    if not d then return end
    moved("x", what, copper, more)
    d.x[what] = (d.x[what] or 0) + copper          -- auction refunds come back as a negative amount
    changed()
end

-- Gold put in the guild bank: it pays the oldest days first; more than what is due is a gift.
local function paid(copper)
    if copper > 0 then moved("x", "guild", copper) end
    local st = state()
    local rec = st and mine(st)
    if not rec or copper <= 0 then return end
    st.owed = math.max(0, st.owed - copper)
    if st.owed < 1 then st.owed = 0 end
    rec.p = rec.p + copper
    rec.l = Util.Now()
    rec.m = rec.m or {}
    local month = monthKey()
    rec.m[month] = (rec.m[month] or 0) + copper
    local months = Util.SortedKeys(rec.m)
    for i = 1, #months - 12 do rec.m[months[i]] = nil end
    publish(st)
    changed()
end

-- The last n days, today first: { days = { { day, at, income, tax, due } }, older, total }.
-- Payments settle the oldest days first, so what is still due is the newest tax.
function Tax.Week(n)
    local st = state()
    local out = { days = {}, older = 0, total = 0 }
    if not st then return out end
    local left = st.owed
    out.total = math.floor(left)
    local now = Util.Now()
    local seen = {}
    for i = 0, (n or 7) - 1 do
        local at = now - i * 86400
        local key = Tax.DayKey(at)
        if not seen[key] then                       -- the hour change can name a day twice
            seen[key] = true
            local d = type(st.days[key]) == "table" and st.days[key] or {}
            local tax = d.t or 0
            local due = math.min(tax, left)
            left = left - due
            out.days[#out.days + 1] = { day = key, at = at, income = d.b or 0, tax = tax, due = due }
        end
    end
    out.older = left >= 1 and math.floor(left) or 0
    return out
end

-- Income and spending of all my characters over the last n days: { i = {...}, x = {...}, income, spent }.
function Tax.Totals(n)
    local first = Tax.DayKey(Util.Now() - ((n or 1) - 1) * 86400)
    local out = { i = {}, x = {}, income = 0, spent = 0 }
    for _, days in pairs(Store.Sub(Store.Account(), "money")) do
        for key, d in pairs(type(days) == "table" and days or {}) do
            if type(key) == "number" and key >= first and type(d) == "table" then
                for _, side in ipairs({ "i", "x" }) do
                    for k, v in pairs(type(d[side]) == "table" and d[side] or {}) do
                        out[side][k] = (out[side][k] or 0) + (Util.Finite(v) or 0)
                    end
                end
            end
        end
    end
    for _, v in pairs(out.i) do out.income = out.income + v end
    for k, v in pairs(out.x) do
        out.x[k] = math.max(0, v)
        out.spent = out.spent + out.x[k]
    end
    return out
end

----------------------------------------------------------------------
-- Which window is open
----------------------------------------------------------------------
local GRACE = { taxi = 3, trade = 2 }           -- gold can move just after the window closed (default 1 s)
local open, grace = {}, {}
local LOOT_WAIT = 1                             -- the loot message can come just after the gold

local function setOpen(kind, on)
    if on then
        if open[kind] then return false end
        open[kind] = true
        return true
    end
    if open[kind] then
        open[kind] = nil
        grace[kind] = gameTime() + (GRACE[kind] or 1)
    end
end

-- The first of `kinds` that is open; else the first that closed a moment ago.
local function where(kinds)
    for _, k in ipairs(kinds) do if open[k] then return k end end
    for _, k in ipairs(kinds) do if grace[k] and gameTime() < grace[k] then return k end end
end

----------------------------------------------------------------------
-- Money mails
----------------------------------------------------------------------
-- pool = { { key, amount, kind = "sale" | "back" | "own" | "mail", net, inbox, taken, done } }
local pool = {}

local function pattern(text)
    if type(text) ~= "string" then return nil end
    return "^" .. text:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"):gsub("%%%%s", ".+") .. "$"
end
local function subjectIs(subject, ...)
    for i = 1, select("#", ...) do
        local p = pattern((select(i, ...)))
        if p and subject:find(p) then return true end
    end
    return false
end

local function isMine(name)
    local key = type(name) == "string" and Util.CharKey(name)
    return key and Store.Account().chars[key] ~= nil or false
end

-- What a mail with gold is: kind, what was really earned (sales only), and what My economy shows of it.
local function readMail(i)
    local ok, _, _, sender, subject, money, _, _, _, _, returned = pcall(GetInboxHeaderInfo, i)
    if not ok or not Util.Readable(sender, subject, money, returned) then return nil end
    if type(money) ~= "number" or money <= 0 then return nil end
    subject = type(subject) == "string" and subject or ""
    local key = tostring(sender) .. "|" .. subject .. "|" .. money
    local more = { who = type(sender) == "string" and sender or nil }
    if GetInboxInvoiceInfo then
        local ok2, kind, item, buyer, _, _, deposit, _, _, _, _, count = pcall(GetInboxInvoiceInfo, i)
        if ok2 and Util.Readable(kind, deposit) and kind == "seller" then
            -- The mail holds the price, less the auction cut, plus the deposit given back.
            if not Util.Readable(item, buyer, count) then item, buyer, count = nil, nil, nil end
            return key, money, "sale", math.max(0, money - int(deposit)), { s = item, who = buyer, n = count }
        end
    end
    local G = _G
    if subjectIs(subject, G.AUCTION_SOLD_MAIL_SUBJECT) then return key, money, "sale", money, {} end
    if returned or subjectIs(subject, G.AUCTION_OUTBID_MAIL_SUBJECT, G.AUCTION_REMOVED_MAIL_SUBJECT,
        G.AUCTION_EXPIRED_MAIL_SUBJECT, G.AUCTION_WON_MAIL_SUBJECT) then return key, money, "back", 0, { f = "back" } end
    return key, money, isMine(sender) and "own" or "mail", 0, more
end

local function scanInbox()
    if not (GetInboxNumItems and GetInboxHeaderInfo) then return end
    local ok, n = pcall(GetInboxNumItems)
    if not ok or not Util.Readable(n) or type(n) ~= "number" then return end
    local before = {}
    for _, e in ipairs(pool) do if e.inbox then before[#before + 1] = e end end
    for i = 1, n do
        local key, money, kind, net, more = readMail(i)
        if key then
            local found
            for k, e in ipairs(before) do
                if e.key == key then found = table.remove(before, k); break end
            end
            if found then
                found.kind, found.net, found.more = kind, net, more          -- the invoice can load after the list
            else
                pool[#pool + 1] = { key = key, amount = money, kind = kind, net = net, more = more, inbox = true }
            end
        end
    end
    for _, e in ipairs(before) do e.inbox = false end      -- gone from the inbox: its gold may still be on its way
    for i = #pool, 1, -1 do if pool[i].done and not pool[i].inbox then table.remove(pool, i) end end
end

-- The player (or a mail add-on) takes the gold of mail i.
local function taking(i)
    local key, _, kind, net, more = readMail(i)
    if not key then return end
    for _, e in ipairs(pool) do
        if e.key == key and not e.taken and not e.done then
            e.taken, e.kind, e.net, e.more = gameTime(), kind, net, more
            return
        end
    end
end

-- The mails whose gold makes up `amount`: one, or several that arrived together. nil = none.
local function matchMails(amount, takenOnly)
    local list = {}
    local function add(test)
        for _, e in ipairs(pool) do
            if not e.done and not e.listed and test(e) then
                e.listed = true
                list[#list + 1] = e
            end
        end
    end
    add(function(e) return e.taken and (not takenOnly or gameTime() - e.taken < 15) end)
    if not takenOnly then
        add(function(e) return not e.inbox end)
        add(function() return true end)
    end
    for _, e in ipairs(list) do e.listed = nil end
    for _, e in ipairs(list) do if e.amount == amount then return { e } end end
    -- Several at once: try the likeliest first, within a limit.
    local tries, picked = 0, {}
    local function search(i, left)
        if left == 0 then return true end
        if i > #list or tries > 5000 then return false end
        tries = tries + 1
        if list[i].amount <= left then
            picked[#picked + 1] = list[i]
            if search(i + 1, left - list[i].amount) then return true end
            picked[#picked] = nil
        end
        return search(i + 1, left)
    end
    if #list > 1 and search(1, amount) then return picked end
end

local function mailGain(amount, takenOnly)
    local mails = matchMails(amount, takenOnly)
    if not mails then
        if takenOnly then return false end
        earn("mail", amount)
        return true
    end
    for _, e in ipairs(mails) do
        e.done = true
        if e.kind == "sale" then
            earn("auction", e.net, e.more)
            spend("auction", -(e.amount - e.net), { f = "dep" })
        elseif e.kind == "back" then
            spend("auction", -e.amount, e.more)
        elseif e.kind == "mail" then
            earn("mail", e.amount, e.more)
        end                                        -- "own": moved between my characters
    end
    return true
end

----------------------------------------------------------------------
-- Gold moves
----------------------------------------------------------------------
local lastMoney
local waiting = {}                  -- gold that arrived with no known source yet
local pending                       -- { amount } while our payment is on its way
local bankTabs, repairCost
local buyback, toMyself = 0, 0
local mailTo                        -- the last player I sent a mail to

local function tabs() return GetNumGuildBankTabs and tonumber(GetNumGuildBankTabs()) or nil end
local function repairAll()
    if not GetRepairAllCost then return nil end
    local ok, cost = pcall(GetRepairAllCost)
    return ok and Util.Readable(cost) and tonumber(cost) or nil
end

local function gained(copper)
    local w = where({ "guildbank", "bank", "trade", "mail", "auction", "quest", "merchant", "loot", "questmsg", "lootmsg" })
    if w ~= "mail" and mailGain(copper, true) then return end         -- taken just before the mailbox closed
    if w == "guildbank" then return moved("i", "guild", copper) end   -- a withdrawal: shown, never income
    if w == "bank" then return end
    if w == "trade" then return earn("trade", copper) end
    if w == "mail" then return mailGain(copper) end
    if w == "auction" then return spend("auction", -copper, { f = "back" }) end       -- a cancelled bid
    if w == "quest" or w == "questmsg" then return earn("quest", copper) end
    if w == "merchant" then return earn("vendor", copper) end
    if w then return earn("loot", copper) end
    -- No window: a loot or quest message may follow.
    local g = { copper = copper }
    waiting[#waiting + 1] = g
    ns.After(LOOT_WAIT, function()
        for i, x in ipairs(waiting) do
            if x == g then
                table.remove(waiting, i)
                return earn("other", copper)
            end
        end
    end)
end

local function sourceKnown(source)
    grace[source .. "msg"] = gameTime() + LOOT_WAIT
    local list = waiting
    waiting = {}
    for _, g in ipairs(list) do earn(source, g.copper) end
end

local function lost(copper)
    if pending then
        local mineToo = math.min(copper, pending.amount)
        pending = nil
        paid(mineToo)
        ns.Print(ns.L["Guild tax: %s paid to the guild bank. Thank you!"], ns.Economy.Money(mineToo))
        if copper > mineToo then spend("other", copper - mineToo) end
        return
    end
    local w = where({ "guildbank", "trade", "mail", "auction", "merchant", "trainer", "taxi" })
    if w == "guildbank" then
        -- A deposit by hand counts too. A new bank tab is bought in the same window: tell them apart.
        local before = bankTabs
        ns.After(1.5, function()
            local after = tabs()
            if before and after and after > before then
                bankTabs = after
                spend("other", copper)
            else
                paid(copper)
            end
        end)
    elseif w == "trade" then spend("trade", copper)
    elseif w == "mail" then
        if gameTime() >= toMyself then spend("mail", copper, { who = mailTo }) end
    elseif w == "auction" then spend("auction", copper)
    elseif w == "merchant" then
        if gameTime() < buyback then                -- an item bought back: that sale never happened
            buyback = 0
            return earn("vendor", -copper, { f = "undo" })
        end
        local before = repairCost
        ns.After(0.5, function()
            local after = repairAll()
            repairCost = after
            local saved = before and after and before - after or 0
            spend(saved > 0 and math.abs(saved - copper) <= 1 and "repair" or "buy", copper)
        end)
    elseif w == "trainer" then spend("train", copper)
    elseif w == "taxi" then spend("flight", copper)
    else spend("other", copper) end
end

local function moneyChanged()
    local money = GetMoney and GetMoney()
    if not Util.Readable(money) or type(money) ~= "number" then return end
    local delta = lastMoney and money - lastMoney or 0
    lastMoney = money
    if delta > 0 then gained(delta) elseif delta < 0 then lost(-delta) end
end

----------------------------------------------------------------------
-- Paying
----------------------------------------------------------------------
Tax.CONFIRM = 3                     -- seconds for the gold to leave
function Tax.AtBank() return open.guildbank == true end

-- What a payment would be now: the amount due, never below the gold I keep on me.
function Tax.Payable()
    local st = state()
    local money = GetMoney and GetMoney()
    if not st or not Util.Readable(money) or type(money) ~= "number" then return 0 end
    return math.max(0, math.floor(math.min(st.owed, money - st.keep)))
end

-- Pay what is due. Returns true, or nil and why not.
function Tax.Pay()
    local st = state()
    if not st then return nil, "You are not in a guild." end
    if pending then return nil, "A payment is already on its way." end
    if st.owed < 1 then return nil, "Nothing to pay." end
    if not Tax.AtBank() then return nil, "Open the guild bank first, then click Pay now." end
    if not DepositGuildBankMoney then return nil, "The game does not let the addon pay: put the gold in by hand, it counts too." end
    local amount = Tax.Payable()
    if amount < 1 then return nil, "You would go below the gold you keep on you." end
    local mineToo = { amount = amount }
    pending = mineToo
    DepositGuildBankMoney(amount)
    -- A refused deposit gives no error: the gold simply does not leave.
    ns.After(Tax.CONFIRM, function()
        if pending ~= mineToo then return end
        pending = nil
        ns.Print(ns.L["Guild tax: the game refused the payment. Put the gold in the guild bank by hand, it counts too."])
        changed()
    end)
    return true
end

local function guildBankOpened()
    if not setOpen("guildbank", true) then return end
    bankTabs = nil
    ns.After(1, function()
        if not Tax.AtBank() then return end
        bankTabs = tabs()
        local st = state()
        if not st or (st.rate or 0) == 0 then return end
        if st.auto then
            if Tax.Payable() >= Tax.AUTO_MIN then Tax.Pay() end
        elseif st.owed >= Tax.AUTO_MIN and ns.Toast then
            ns.Toast.Show(ns.L["Guild tax"], string.format(ns.L["%s due. Click to open My guild tax."], ns.Economy.Money(st.owed)),
                function() ns.Window.Show("character", "tax") end)
        end
        changed()
    end)
end

----------------------------------------------------------------------
-- Officers: who takes part
----------------------------------------------------------------------
-- { list = { { id, name, class, rate, month, paid, last } }, part, no, month, paid }
function Tax.Guild()
    local byPlayer, out = {}, { list = {}, part = 0, no = 0, month = 0, paid = 0 }
    local month = monthKey()
    for author, rec in Replica.Each("gtax") do
        if Guild.IsMember(author) then
            local pl = ns.Players.OfChar(author)
            local id = pl and pl.id or author
            local info = ns.Players.CharInfo(author) or {}
            local r = byPlayer[id]
            if not r then
                r = { id = id, name = pl and pl.name or info.name or author, class = pl and pl.class or info.class,
                    month = 0, paid = 0, u = -1 }
                byPlayer[id] = r
                out.list[#out.list + 1] = r
            end
            if rec.d.u > r.u then r.u, r.rate = rec.d.u, rec.d.r end       -- the newest choice of the player
            r.month = r.month + (rec.d.m and rec.d.m[month] or 0)
            r.paid = r.paid + rec.d.p
            if rec.d.l and (not r.last or rec.d.l > r.last) then r.last = rec.d.l end
        end
    end
    for _, r in ipairs(out.list) do
        if r.rate > 0 then out.part = out.part + 1 else out.no = out.no + 1 end
        out.month, out.paid = out.month + r.month, out.paid + r.paid
    end
    table.sort(out.list, function(a, b)
        if (a.rate > 0) ~= (b.rate > 0) then return a.rate > 0 end
        if a.month ~= b.month then return a.month > b.month end
        if a.paid ~= b.paid then return a.paid > b.paid end
        return a.name < b.name
    end)
    return out
end

----------------------------------------------------------------------
function Tax:OnEnable()
    lastMoney = nil
    prune()
    -- Gold is compared from the moment the character is in the world.
    Bus.On("PLAYER_ENTERING_WORLD", function()
        for k in pairs(open) do open[k] = nil end
        if lastMoney then return moneyChanged() end
        local money = GetMoney and GetMoney()
        if Util.Readable(money) and type(money) == "number" then lastMoney = money end
    end)
    Bus.On("PLAYER_MONEY", moneyChanged)
    Bus.On("CHAT_MSG_MONEY", function() sourceKnown("loot") end)
    Bus.On("QUEST_TURNED_IN", function() sourceKnown("quest") end)

    local onOpen = {
        guildbank = guildBankOpened,
        mail = function()
            if setOpen("mail", true) then pool = {} end
            scanInbox()
        end,
        merchant = function() if setOpen("merchant", true) then repairCost = repairAll() end end,
    }
    local function window(kind, on)
        if on and onOpen[kind] then return onOpen[kind]() end
        setOpen(kind, on)
        if kind == "guildbank" then changed() end
    end
    for kind, ev in pairs({
        merchant = { "MERCHANT_SHOW", "MERCHANT_CLOSED" }, mail = { "MAIL_SHOW", "MAIL_CLOSED" },
        trade = { "TRADE_SHOW", "TRADE_CLOSED" }, guildbank = { "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED" },
        bank = { "BANKFRAME_OPENED", "BANKFRAME_CLOSED" }, auction = { "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" },
        taxi = { "TAXIMAP_OPENED", "TAXIMAP_CLOSED" }, trainer = { "TRAINER_SHOW", "TRAINER_CLOSED" },
        loot = { "LOOT_OPENED", "LOOT_CLOSED" }, quest = { "QUEST_COMPLETE", "QUEST_FINISHED" },
    }) do
        Bus.On(ev[1], function() window(kind, true) end)
        Bus.On(ev[2], function() window(kind, false) end)
    end
    -- The modern client's one event for every such window.
    local PI, byType = Enum and Enum.PlayerInteractionType, {}
    for name, kind in pairs({ GuildBanker = "guildbank", Banker = "bank", AccountBanker = "bank", CharacterBanker = "bank",
        TradePartner = "trade", Merchant = "merchant", MailInfo = "mail", Auctioneer = "auction", TaxiNode = "taxi",
        Trainer = "trainer", TalentMaster = "trainer" }) do
        if PI and PI[name] ~= nil then byType[PI[name]] = kind end
    end
    Bus.On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, t) if byType[t] then window(byType[t], true) end end)
    Bus.On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, t) if byType[t] then window(byType[t], false) end end)
    Bus.On("MAIL_INBOX_UPDATE", function() if open.mail then scanInbox() end end)
    Bus.On("CONFIRM_TALENT_WIPE", function() grace.trainer = gameTime() + 30 end)

    -- Only listening: these run after the game's own functions. Never hook a guild bank
    -- function: Guild Coffers found that the game then ignores add-on deposits.
    if hooksecurefunc then
        if TakeInboxMoney then hooksecurefunc("TakeInboxMoney", taking) end
        if AutoLootMailItem then hooksecurefunc("AutoLootMailItem", taking) end
        if BuybackItem then hooksecurefunc("BuybackItem", function() buyback = gameTime() + 2 end) end
        if SendMail then
            hooksecurefunc("SendMail", function(to)
                mailTo = type(to) == "string" and to or nil
                if isMine(to) then toMyself = gameTime() + 5 end
            end)
        end
    end

    Bus.On("Rules.Changed", changed)
    Bus.On("Replica.Changed", function(_, kind) if kind == "gtax" then changed() end end)
    -- My choice was made on another character: tell the guild for this one too.
    Bus.On("Guild.Changed", function()
        ns.Coalesce("tax.share", 30, function()
            local st = Guild.InGuild() and state()
            if st and st.rate and mine(st).r ~= st.rate then publish(st) end
        end)
    end)
end
