----------------------------------------------------------------------
-- Angry Owl Nest - Master loot helper and loot history (D80)
--
-- Kawa, 2026-12-13: a panel for the master looter (PvE > Master loot).
--   Tonight's drops   filled by itself when the master looter (or the leader
--                     when there is no master looter) opens a corpse: item,
--                     HR / SR / free roll, who reserved it (Modules/Reserves).
--   Rolls             "Start roll" (reservers only; main spec first), or
--                     "MS roll" (/roll 100) then "OS roll" (/roll 99) for a
--                     free item. Rolls are read from the chat for 30 s; the
--                     best is shown. Messages go to the group only on a click.
--   Give              GiveMasterLoot(slot, candidate) on the looter's click,
--                     while the corpse is open (API in Forever 1.60.1,
--                     warcraft.wiki.gg; UNVERIFIED in game).
--   History           every item given, shared with the guild and kept
--                     8 weeks (officers can change that or clear it):
--   "lh"   officers' ledger pages { u, e = { { at, i (instance), b (boss),
--          it (item), w (winner), r (roll), k (sr | hr | ms | os | free) } } }
--   "lhs"  officers' settings { u, keep = days, since = cleared at }; the
--          newest of a current or former officer counts.
-- Only officers' entries count (a member could write anything).
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local ML = ns:Module("MasterLoot", { deps = { "Replica", "Reserves", "Loot", "Rules", "Export" } })
ns.MasterLoot = ML

ML.ROLL_TIME = 30
ML.KEEP_DAYS = 56                  -- 8 weeks by default
ML.PAGE_SIZE = 90
ML.PAGE_BYTES = 6800
ML.MAX_PAGES = 250
ML.MIN_QUALITY = 2                 -- uncommon and better go to the drops list
ML.KINDS = { "sr", "hr", "ms", "os", "free" }

local S = Schema
local STAMP = S.Int(0, 2 ^ 40)
local ITEM = S.Int(1, 2 ^ 31 - 1)
local ENTRY = S.Obj({
    at = STAMP,                    -- when it was given
    i = S.Opt(S.Text(48)),         -- the instance
    b = S.Opt(S.Text(48)),         -- the boss (or mob) it came from
    it = ITEM,
    w = S.Text(48),                -- who got it
    r = S.Opt(S.Int(0, 1000)),     -- the winning roll
    x = S.Opt(S.Int(0, 100)),      -- the early sign-up bonus added to it (0.47.0 on, D138; older builds drop it)
    k = S.Opt(S.Tag()),            -- sr | hr | ms | os | free (newer words shown as "other")
})
ML.PAGE_SCHEMA = S.Obj({ u = STAMP, e = S.List(ENTRY, 160) })
ML.SET_SCHEMA = S.Obj({ u = STAMP, keep = S.Int(1, 3650), since = S.Opt(STAMP) })

local function pageOk(id, author)
    if type(id) ~= "string" then return false end
    local who, n = id:match("^(.+)#(%d+)$")
    n = tonumber(n)
    return who == author and n ~= nil and n >= 1 and n <= ML.MAX_PAGES
end
Replica.Kind("lh", { schema = ML.PAGE_SCHEMA, max = 1000, idOk = pageOk })
Replica.Kind("lhs", { schema = ML.SET_SCHEMA, max = 60 })

local function isIn(list, v) for _, x in ipairs(list or {}) do if x == v then return true end end return false end

local cache
local function invalidate()
    cache = nil
    Bus.Emit("MasterLoot.Changed")
end

local function store()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    if type(g.lh) ~= "table" then g.lh = {} end
    for n, p in pairs(g.lh) do
        g.lh[n] = (type(n) == "number" and Schema.Validate(ML.PAGE_SCHEMA, p)) or nil
    end
    return g
end

Replica.OnRestore("lh", function(id, data)
    local g, n = store(), tonumber(id:match("#(%d+)$"))
    if g and n and Replica.TakeBack(g.lh, n, data) then invalidate() end
end)

----------------------------------------------------------------------
-- Settings: how long the history is kept, cleared from when
----------------------------------------------------------------------
function ML.Settings()
    local best
    for _, rec in Replica.Each("lhs") do
        if ns.Rules.Trusted(rec.a) and (not best or rec.d.u > best.d.u) then best = rec end
    end
    return { keep = best and best.d.keep or ML.KEEP_DAYS, since = best and best.d.since or 0, u = best and best.d.u or 0 }
end

local function isOfficer()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end
ML.IsOfficer = isOfficer

-- Officers: keep the history `days` days; clear = hide everything given until now.
function ML.SetKeep(days, clear)
    if not isOfficer() then return false, "Only officers can change the loot history." end
    days = math.floor(tonumber(days) or 0)
    if days < 1 or days > 3650 then return false, "Pick a number of days." end
    local cur = ML.Settings()
    local data = { u = math.max(Util.Now(), cur.u + 1), keep = days, since = clear and Util.Now() or (cur.since > 0 and cur.since or nil) }
    Replica.Publish("lhs", data)
    invalidate()
    return true
end

----------------------------------------------------------------------
-- History
----------------------------------------------------------------------
local function publishPage(n)
    ns.Coalesce("lh.page." .. n, 2, function()
        local g, me = store(), ns.Transport.MyKey()
        if g and g.lh[n] and me then
            Replica.Publish("lh", g.lh[n], me .. "#" .. n)
            invalidate()
        end
    end)
end

-- Record an item given (officers). e = { item, winner, roll, kind, instance, boss }.
function ML.Record(e)
    if not isOfficer() then return nil, "officers only" end
    local g = store()
    if not (g and e and e.item and e.winner) then return nil, "nothing" end
    if next(g.lh) == nil and not Replica.Settled() then
        -- Too early after login to know my old pages: try again in a minute.
        ns.After(60, function() ML.Record(e) end)
        return nil, "later"
    end
    local now = Util.Now()
    local entry = { at = now, it = e.item, w = Util.CleanText(Util.DisplayName(e.winner) or e.winner, 48),
        r = tonumber(e.roll) and math.floor(e.roll) or nil, x = (e.bonus or 0) > 0 and e.bonus or nil, k = isIn(ML.KINDS, e.kind) and e.kind or nil,
        i = e.instance and Util.CleanText(e.instance, 48) or nil, b = e.boss and Util.CleanText(e.boss, 48) or nil }
    -- Drop my entries past the time kept (pages get rewritten anyway).
    local cut = now - ML.Settings().keep * 86400
    for n, page in pairs(g.lh) do
        local kept = {}
        for _, x in ipairs(page.e) do if x.at >= cut then kept[#kept + 1] = x end end
        if #kept ~= #page.e then
            page.e = kept
            page.u = math.max(now, page.u + 1)
            publishPage(n)
        end
    end
    local last = 0
    for k in pairs(g.lh) do if k > last then last = k end end
    local page = g.lh[last]
    if page then
        page.e[#page.e + 1] = entry
        if #page.e > ML.PAGE_SIZE or #ns.Codec.Encode(page) > ML.PAGE_BYTES then
            page.e[#page.e] = nil
            page = nil
        end
    end
    if not page then
        -- Reuse an emptied page before opening a new one.
        for n, p in pairs(g.lh) do if #p.e == 0 then page, last = p, n end end
        if page then page.e[1] = entry end
    end
    if not page then
        last = last + 1
        if last > ML.MAX_PAGES then return nil, "The ledger is full." end
        page = { u = 0, e = { entry } }
        g.lh[last] = page
    end
    page.u = math.max(now, page.u + 1)
    publishPage(last)
    return true
end

-- Every item given, newest first: { at, instance, boss, item, winner, roll, kind, by }.
-- Copies of the same loot by two officers (same item, winner, within 3 min) count once.
function ML.History()
    if cache then return cache end
    local set = ML.Settings()
    local cut = math.max(Util.Now() - set.keep * 86400, (set.since or -1) + 1)   -- cleared: strictly after
    local all = {}
    for _, rec in Replica.Each("lh") do
        if ns.Rules.Trusted(rec.a) then
            for _, e in ipairs(rec.d.e) do
                if e.at >= cut then
                    all[#all + 1] = { at = e.at, instance = e.i, boss = e.b, item = e.it, winner = e.w, roll = e.r, bonus = e.x,
                        kind = e.k, by = rec.a }
                end
            end
        end
    end
    table.sort(all, function(a, b) return a.at < b.at end)
    local out, last = {}, {}
    for _, e in ipairs(all) do
        local k = e.item .. "|" .. Util.Lower(e.winner)
        if not (last[k] and e.at - last[k] <= 180) then out[#out + 1] = e end
        last[k] = e.at
    end
    table.sort(out, function(a, b) return a.at > b.at end)
    cache = out
    return out
end

----------------------------------------------------------------------
-- Who runs the loot
----------------------------------------------------------------------
-- The master looter's unit, or nil when the group does not use master loot.
function ML.LooterUnit()
    local get = (C_PartyInfo and C_PartyInfo.GetLootMethod) or GetLootMethod
    if not get then return nil end
    local ok, method, partyID, raidID = pcall(get)
    if not ok or not Util.Readable(method) then return nil end
    local master = method == "master" or (type(method) == "number" and method == ((Enum and Enum.LootMethod
        and (Enum.LootMethod.Masterlooter or Enum.LootMethod.MasterLooter)) or 2))
    if not master then return nil end
    if raidID and IsInRaid and IsInRaid() then return "raid" .. raidID end
    if partyID == 0 then return "player" end
    if partyID then return "party" .. partyID end
    return nil
end

local function isUnit(unit, other)
    if not (unit and UnitIsUnit) then return false end
    local ok, same = pcall(UnitIsUnit, unit, other)
    return ok and Util.Readable(same) and same == true
end

-- May I run the loot? The master looter, or the group leader when there is none.
function ML.CanRun()
    local unit = ML.LooterUnit()
    if unit then return isUnit(unit, "player") end
    if not (IsInGroup and IsInGroup()) then return false end
    return UnitIsGroupLeader and UnitIsGroupLeader("player") == true or false
end

----------------------------------------------------------------------
-- Tonight's drops (this session only)
----------------------------------------------------------------------
local drops = {}                    -- { id, link, quality, boss, instance, at, state, winner, roll, kind, rolls }
local lootOpen = false
ML._drops = function() return drops end

local function itemIdOf(link)
    return type(link) == "string" and Util.Readable(link) and tonumber(link:match("item:(%d+)")) or nil
end

-- The kind of an item for the running event: hr, sr (reserved) or free.
function ML.KindOf(id, ev)
    ev = ev or ns.Reserves.Running()
    if ev and ns.Reserves.IsHard(ev, id) then return "hr" end
    if ev and #ns.Reserves.Rollers(ev.key, id) > 0 then return "sr" end
    return "free"
end

-- One line per copy: `matched` counts the lines already used by this corpse.
local function addDrop(id, link, quality, boss, matched)
    matched = matched or {}
    local used = 0
    for _, d in ipairs(drops) do
        if d.id == id and d.state ~= "given" then
            used = used + 1
            if used > (matched[id] or 0) then
                matched[id] = used
                return d
            end
        end
    end
    matched[id] = used + 1
    local d = { id = id, link = link, quality = quality, boss = boss, instance = ns.Loot.Current(), at = Util.Now(),
        state = "open" }
    drops[#drops + 1] = d
    Bus.Emit("MasterLoot.Drops")
    return d
end
ML._AddDrop = addDrop

function ML.Drops() return drops end
function ML.LootOpen() return lootOpen end

local function scanLoot()
    if not (GetNumLootItems and GetLootSlotLink) then return end
    local okN, n = pcall(GetNumLootItems)
    if not okN or not Util.Readable(n) then return end
    local boss
    if UnitExists and UnitExists("target") and UnitIsDead and UnitIsDead("target") and UnitName then
        local name = UnitName("target")
        if Util.Readable(name) then boss = name end
    end
    local threshold = ML.MIN_QUALITY
    if GetLootThreshold then
        local ok, t = pcall(GetLootThreshold)
        if ok and Util.Readable(t) and type(t) == "number" then threshold = t end
    end
    local ev, matched = ns.Reserves.Running(), {}
    for slot = 1, math.min(n or 0, 20) do
        local ok, link = pcall(GetLootSlotLink, slot)
        local id = ok and itemIdOf(link)
        if id then
            local quality
            if GetLootSlotInfo then
                -- icon, name, quantity, currencyID, quality, ...
                local okI, _, _, _, _, q = pcall(GetLootSlotInfo, slot)
                if okI and Util.Readable(q) and type(q) == "number" then quality = q end
            end
            local reserved = ev and ML.KindOf(id, ev) ~= "free"
            if reserved or not quality or quality >= threshold then
                addDrop(id, link, quality, boss, matched)
            end
        end
    end
end

-- The loot slot holding this item now (the corpse must be open), or nil.
local function slotOf(id)
    if not (lootOpen and GetNumLootItems and GetLootSlotLink) then return nil end
    local ok, n = pcall(GetNumLootItems)
    if not ok or not Util.Readable(n) then return nil end
    for slot = 1, n do
        local okL, link = pcall(GetLootSlotLink, slot)
        if okL and itemIdOf(link) == id then return slot end
    end
    return nil
end

-- The players who may receive an item: { { index, name } } (master loot only).
function ML.Candidates(id)
    local slot = slotOf(id)
    local out = {}
    if not (slot and GetMasterLootCandidate) then return out, slot end
    for i = 1, 40 do
        local ok, name = pcall(GetMasterLootCandidate, slot, i)
        if ok and type(name) == "string" and Util.Readable(name) and name ~= "" then
            out[#out + 1] = { index = i, name = name }
        end
    end
    return out, slot
end

local function sameName(a, b)
    if not (a and b) then return false end
    local function short(x) return Util.Lower((x:match("^([^%-]+)")) or x) end
    return short(a) == short(b) or Util.CharKey(a) == Util.CharKey(b)
end

ML.ON_TRIAL = "This player is on trial: no loot in a full guild raid."

-- Give a drop to a player (master looter's click). Returns true, or false and a reason.
function ML.Give(d, name)
    if not d or not name then return false, "Pick a player." end
    if not ML.LooterUnit() or not ML.CanRun() then return false, "Only the master looter can give loot." end
    if ns.Trial.Blocks(name) then return false, ML.ON_TRIAL end
    if not GiveMasterLoot then return false, "The game does not allow it here." end
    local cands, slot = ML.Candidates(d.id)
    if not slot then return false, "Open the corpse first: the item must be in the loot window." end
    for _, c in ipairs(cands) do
        if sameName(c.name, name) then
            local ok = pcall(GiveMasterLoot, slot, c.index)
            if not ok then return false, "The game refused it: give it from the loot window." end
            d.pending = name
            return true
        end
    end
    return false, "This player cannot receive it (not in the group, or not eligible)."
end

----------------------------------------------------------------------
-- Rolls
----------------------------------------------------------------------
local rolling                       -- the drop being rolled
ML._rolling = function() return rolling end

local function groupChannel()
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil
end

-- Who may roll: for a reserved item the main spec reservers (else off spec);
-- otherwise anyone. { [lower short name] = display name } or nil for anyone.
function ML.Contenders(d, ev)
    ev = ev or ns.Reserves.Running()
    if not ev or ML.KindOf(d.id, ev) ~= "sr" then return nil end
    local who = ns.Reserves.Rollers(ev.key, d.id)
    local anyMs = false
    for _, w in ipairs(who) do if not w.os[d.id] then anyMs = true end end
    local out = {}
    for _, w in ipairs(who) do
        if not (anyMs and w.os[d.id]) then out[Util.Lower((w.name:match("^([^%s%-]+)")) or w.name)] = w.name end
    end
    return out
end

-- The early sign-up bonus (D138) of a player on this roll: 0 without one.
function ML.BonusOf(d, name)
    return ns.EarlyBonus.For(ns.Reserves.Running() or ns.Reserves.Running(nil, true), name, d.kind)
end

-- Start a roll on a drop: mode "sr" (reservers), "ms" (/roll 100) or "os" (/roll 99).
function ML.StartRoll(d, mode)
    if not ML.CanRun() then return false, "Only the master looter can start a roll." end
    local channel = groupChannel()
    if not channel then return false, "Not in a group." end
    local ev = ns.Reserves.Running()
    local text
    if mode == "sr" then
        text = ns.Reserves.AnnounceText(ev, d.id, d.link) or d.link
        text = text .. " " .. string.format(ns.L["(%d seconds)"], ML.ROLL_TIME)
    elseif mode == "os" then
        text = string.format(ns.L["[Angry Owl] %s: off spec roll, /roll 99 (%d seconds)."], d.link, ML.ROLL_TIME)
    elseif mode == "free" then
        text = string.format(ns.L["[Angry Owl] %s: nobody reserved it. OS roll for everyone, /roll 100 (%d seconds)."], d.link, ML.ROLL_TIME)
    else
        mode = "ms"
        text = string.format(ns.L["[Angry Owl] %s: main spec roll, /roll 100 (%d seconds). Off spec after."], d.link, ML.ROLL_TIME)
    end
    -- Said to the whole group, so nobody is surprised by the winner (255 letters at most in chat).
    local extra = " " .. ns.L["Early sign-up bonus is added."]
    if #text + #extra <= 255 and ns.EarlyBonus.Any(ev or ns.Reserves.Running(nil, true), mode) then text = text .. extra end
    -- Members on trial don't roll in a full guild raid (D137): said when it fits in one chat line.
    if mode ~= "sr" and #ns.Trial.Blocked() > 0 then
        local more = text .. " " .. ns.L["Not for members on trial."]
        if #more <= 255 then text = more end
    end
    -- The roll only starts when its message went out (review 2026-12-14).
    local sent, why = ns.Chat(text, channel)
    if not sent then return false, why end
    d.state, d.kind, d.rolls, d.winner, d.roll, d.bonus, d.trial = "rolling", mode, {}, nil, nil, nil, nil
    d.who = mode == "sr" and ML.Contenders(d, ev) or nil
    d.max = mode == "os" and 99 or 100       -- "free": /roll 100, anyone
    d.ends = Util.Now() + ML.ROLL_TIME
    rolling = d
    local token = {}
    d.token = token
    ns.After(ML.ROLL_TIME + 1, function()
        if d.token == token and d.state == "rolling" then ML.EndRoll(d) end
    end)
    Bus.Emit("MasterLoot.Drops")
    return true
end

-- One click on an item card (Kawa 2026-12-15): announce it in the group
-- and start the right roll. Soft reserved: its reservers roll (main spec
-- first). Nobody reserved it: an OS roll for everyone. Hard reserved: only
-- announced (the looter gives it to the player it is kept for).
-- Nothing goes to the chat without this click (Blizzard add-on policy).
function ML.Announce(d)
    if not d or d.state == "given" then return false end
    local ev = ns.Reserves.Running()
    local kind = ML.KindOf(d.id, ev)
    if kind == "sr" then return ML.StartRoll(d, "sr") end
    if kind == "hr" then
        if not ML.CanRun() then return false, "Only the master looter can start a roll." end
        local channel = groupChannel()
        if not channel then return false, "Not in a group." end
        local text = (ev and ns.Reserves.AnnounceText(ev, d.id, d.link))
            or string.format(ns.L["[Angry Owl] %s: hard reserved."], d.link)
        local sent, why = ns.Chat(text, channel)
        if not sent then return false, why end
        d.announced = true
        Bus.Emit("MasterLoot.Drops")
        return true
    end
    return ML.StartRoll(d, "free")
end

-- Other loot add-ons running (Gargul, RCLootCouncil...): ours never acts on
-- its own, but two tools announcing the same item confuse a raid.
ML.OTHER_TOOLS = { "Gargul", "RCLootCouncil", "RCLootCouncil_Classic", "BigDumbLootCouncil", "CEPGP", "SoftRes" }
function ML.OtherTools()
    local out = {}
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
    if not loaded then return out end
    for _, name in ipairs(ML.OTHER_TOOLS) do
        local ok, on = pcall(loaded, name)
        if ok and on then out[#out + 1] = name end
    end
    return out
end

-- The best roll so far, bonus included: name, roll as rolled, bonus (ties: the first to roll).
function ML.Best(d)
    local best, bestName
    for name, r in pairs(d.rolls or {}) do
        local n, top = r.n + r.b, best and best.n + best.b
        if not best or n > top or (n == top and r.i < best.i) then best, bestName = r, name end
    end
    if best then return bestName, best.n, best.b end
end

function ML.EndRoll(d)
    if not d then return end
    d.state = "rolled"
    d.winner, d.roll, d.bonus = ML.Best(d)
    if rolling == d then rolling = nil end
    Bus.Emit("MasterLoot.Drops")
end

-- A /roll line from the chat.
function ML._OnSystem(text)
    local d = rolling
    if not (d and type(text) == "string" and Util.Readable(text)) then return end
    if Util.Now() > (d.ends or 0) + 2 then return end
    local name, n, lo, hi = text:match(ns.Reserves._rollPattern())
    n, lo, hi = tonumber(n), tonumber(lo), tonumber(hi)
    if not (name and n and lo == 1 and hi == d.max) then return end
    if d.who and not d.who[Util.Lower((name:match("^([^%s%-]+)")) or name)] then return end
    if ns.Trial.Blocks(name) then                          -- not counted, and the looter sees why
        d.trial = d.trial or {}
        if not isIn(d.trial, name) then d.trial[#d.trial + 1] = name end
        Bus.Emit("MasterLoot.Drops")
        return
    end
    if d.rolls[name] then return end                       -- the first roll counts
    d.rolls[name] = { n = n, b = ML.BonusOf(d, name), i = Util.Count(d.rolls) + 1 }      -- i: rolled first, second...
    Bus.Emit("MasterLoot.Drops")
end

-- The loot message for an item I gave: mark it, write the history (officers).
function ML._OnLoot(text)
    local myName = UnitName and UnitName("player") or nil
    local who, id = ns.Reserves._OnLootMessage(text, myName)
    if not who then return end
    for _, d in ipairs(drops) do
        if d.id == id and d.state ~= "given" then
            d.state, d.winner = "given", who
            local r = d.rolls and d.rolls[who]
            d.roll, d.bonus = r and r.n or nil, r and r.b or nil
            local ev = ns.Reserves.Running()
            local kind = ML.KindOf(id, ev)
            if kind == "free" and (d.kind == "ms" or d.kind == "os") then kind = d.kind end
            if kind == "free" and d.kind == "free" then kind = "os" end      -- the one-click OS roll
            local inst = d.instance and ns.Loot.Get(d.instance)
            if ML.CanRun() then
                ML.Record({ item = id, winner = who, roll = d.roll, bonus = d.bonus, kind = kind,
                    instance = inst and inst.n or nil, boss = d.boss })
            end
            Bus.Emit("MasterLoot.Drops")
            return
        end
    end
end

----------------------------------------------------------------------
-- Export section "loot_history"
----------------------------------------------------------------------
ns.Export.Section("loot_history", function()
    local Json, list = ns.Json, ns.Json.Array()
    for _, e in ipairs(ML.History()) do
        list[#list + 1] = { given_at = Json.Time(e.at), instance = e.instance or Json.null, boss = e.boss or Json.null,
            item = e.item, winner = e.winner, roll = e.roll or Json.null, early_bonus = e.bonus or 0, kind = e.kind or Json.null,
            recorded_by = Util.Slug(e.by) }
    end
    return list
end)

function ML:OnEnable()
    Bus.On("Replica.Changed", function(_, kind) if kind == "lh" or kind == "lhs" then invalidate() end end)
    Bus.On("Guild.Changed", invalidate)
    Bus.On("LOOT_OPENED", function()
        lootOpen = true
        if ML.CanRun() then pcall(scanLoot) end
    end)
    Bus.On("LOOT_SLOT_CLEARED", function() Bus.Emit("MasterLoot.Drops") end)
    Bus.On("LOOT_CLOSED", function()
        lootOpen = false
        Bus.Emit("MasterLoot.Drops")
    end)
    Bus.On("CHAT_MSG_SYSTEM", function(_, text) pcall(ML._OnSystem, text) end)
    Bus.On("CHAT_MSG_LOOT", function(_, text) pcall(ML._OnLoot, text) end)
end

function ML._Reset() drops, rolling, lootOpen, cache = {}, nil, false, nil end
function ML._SetLootOpen(v) lootOpen = v end
