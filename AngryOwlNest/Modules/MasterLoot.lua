----------------------------------------------------------------------
-- Angry Owl Nest - Master loot helper and loot history (D80)
--
-- The rules; the screens are UI/LootWindow.lua (the master looter's window,
-- opens by itself on a corpse, D139), UI/RollCard.lua (the raiders' card) and
-- UI/Pages/MasterLoot.lua (tonight's drops and the history).
--   Tonight's drops   filled by itself when the master looter (or the leader
--                     when there is no master looter) opens a corpse: item,
--                     HR / SR / free roll, who reserved it (Modules/Reserves).
--   Rolls             "sr" (reservers only, main spec first), "free" (nobody
--                     reserved it: /roll 100 for everyone) or "ms" (main spec
--                     /roll 100 and off spec /roll 99 together, main spec
--                     first). One roll at a time: the game's roll line does not
--                     say for which item it is. Rolls are read from the chat;
--                     the roll ends by itself when everyone answered.
--                     Messages go to the group only on a click.
--   Give              GiveMasterLoot(slot, candidate) on the looter's click,
--                     while the corpse is open: the call the game's own window
--                     makes on Forever 1.60.1 (Gethe/wow-ui-source `forever`,
--                     GroupLootFrame.lua; UNVERIFIED in game). An item the
--                     looter took in their bags is marked by hand once traded.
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

ML.ROLL_TIME = 30                  -- seconds, unless the looter picked another (My settings)
ML.ROLL_TIMES = { 10, 15, 20, 30, 45, 60 }
ML.MORE_TIME = 10                  -- the "+10 s" button
ML.GIVE_WAIT = 4                   -- seconds for the game to confirm an item given
ML.BAG_QUALITY = 3                 -- rare and better: the looter who bags it keeps it on the list
ML.KEEP_DAYS = 56                  -- 8 weeks by default
ML.PAGE_SIZE = 90
ML.PAGE_BYTES = 6800
ML.MAX_PAGES = 250
ML.MIN_QUALITY = 3                 -- rare (blue) and better go to the drops list and the history;
                                   -- reserved items always (Kawa 2026-12-24: no greens from dungeons)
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
    if not ML.Worth(e.item, e.kind, e.quality) then return nil, "below rare" end
    if next(g.lh) == nil and not Replica.Settled() then
        -- Too early after login to know my old pages: try again in a minute.
        ns.After(60, function() ML.Record(e) end)
        return nil, "later"
    end
    local now = Util.Now()
    local entry = { at = now, it = e.item, w = Util.CleanText(Util.DisplayName(e.winner) or e.winner, 48),
        r = tonumber(e.roll) and math.floor(e.roll) or nil, x = (e.bonus or 0) > 0 and e.bonus or nil, k = isIn(ML.KINDS, e.kind) and e.kind or nil,
        i = e.instance and Util.CleanText(e.instance, 48) or nil, b = e.boss and Util.CleanText(e.boss, 48) or nil }
    -- Drop my entries past the time kept, and greens written by older versions
    -- (pages get rewritten anyway; History() already hides them).
    local cut = now - ML.Settings().keep * 86400
    for n, page in pairs(g.lh) do
        local kept = {}
        for _, x in ipairs(page.e) do if x.at >= cut and ML.Worth(x.it, x.k) then kept[#kept + 1] = x end end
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
                if e.at >= cut and ML.Worth(e.it, e.k) then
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
    if partyID == 0 then return "player" end          -- the game's own word for "it is you", in a raid too
    if raidID and IsInRaid and IsInRaid() then return "raid" .. raidID end
    if partyID then return "party" .. partyID end
    return nil
end

local function isUnit(unit, other)
    if not (unit and UnitIsUnit) then return false end
    if unit == other then return true end
    local ok, same = pcall(UnitIsUnit, unit, other)
    if ok and Util.Readable(same) then return same == true end
    -- The game keeps the answer to itself: the names decide (D155).
    local a, b = Util.CharKey(Util.UnitName(unit)), Util.CharKey(Util.UnitName(other))
    return a ~= nil and a == b
end

-- Is it me the game made master looter?
function ML.IsLooter() return isUnit(ML.LooterUnit(), "player") end

-- Every unit of my group: "raid1"..., or "player", "party1"...
local function groupUnits()
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    if not Util.Readable(n) then n = 0 end
    n = tonumber(n) or 0
    local out = {}
    if IsInRaid and IsInRaid() then
        for i = 1, n do out[i] = "raid" .. i end
    else
        out[1] = "player"
        for i = 1, n - 1 do out[#out + 1] = "party" .. i end
    end
    return out
end

-- My group: { { name, key, class } }, A to Z; and true when every name is known.
function ML.Group()
    local out, units = {}, groupUnits()
    for _, unit in ipairs(units) do
        local name = Util.UnitName(unit)
        if name then
            local class
            if UnitClass then
                local ok, _, file = pcall(UnitClass, unit)
                if ok and Util.Readable(file) and type(file) == "string" then class = file end
            end
            out[#out + 1] = { name = Util.DisplayName(name) or name, key = Util.CharKey(name), class = class }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out, #units > 0 and #out == #units
end

-- Two spellings of one player? The full names decide; a bare first name matches any surname.
local function sameName(a, b)
    local x, y = Util.CharKey(a), Util.CharKey(b)
    if not (x and y) then return false end
    if x == y then return true end
    if x:find(" ", 1, true) and y:find(" ", 1, true) then return false end
    return x:match("^%S+") == y:match("^%S+")
end
ML.SameName = sameName

-- The one entry of `list` called `name`: same full name, else the only one with that first name.
local function findName(list, name)
    local key, hit, n = Util.CharKey(name), nil, 0
    for _, x in ipairs(list) do
        if Util.CharKey(x.name) == key then return x end
        if sameName(x.name, name) then hit, n = x, n + 1 end
    end
    return n == 1 and hit or nil
end

-- Does this character run the loot of my group (the master looter, else the leader)?
function ML.RunsLoot(key)
    if not key then return false end
    local unit = ML.LooterUnit()
    if unit then return Util.CharKey(Util.UnitName(unit)) == key end
    for _, u in ipairs(groupUnits()) do
        local ok, lead = pcall(UnitIsGroupLeader, u)
        if ok and Util.Readable(lead) and lead == true then return Util.CharKey(Util.UnitName(u)) == key end
    end
    return false
end

-- May I run the loot? The master looter, or the group leader when there is none.
-- d (optional): a drop; the ones of the example belong to whoever looks at it.
function ML.CanRun(d)
    if d and d.demo then return true end
    local unit = ML.LooterUnit()
    if unit then return isUnit(unit, "player") end
    if not (IsInGroup and IsInGroup()) then return false end
    if not UnitIsGroupLeader then return false end
    local ok, lead = pcall(UnitIsGroupLeader, "player")
    return ok and Util.Readable(lead) and lead == true
end

-- The name of the master looter, or nil (none, or the game does not say).
function ML.LooterName()
    local unit = ML.LooterUnit()
    return unit and Util.DisplayName(Util.UnitName(unit)) or nil
end

----------------------------------------------------------------------
-- Tonight's drops (this session only)
----------------------------------------------------------------------
local drops = {}                    -- { id, link, quality, boss, instance, at, state, winner, roll, kind, rolls }
local lootOpen = false

-- A short record of what the loot window showed, kept on this computer only, to
-- find out after a raid why a button was grey (/nest loot log, D155).
ML.NOTES = 80
function ML.Notes()
    local a = Store.Account()
    if type(a.lootLog) ~= "table" then a.lootLog = {} end
    return a.lootLog
end
function ML.Note(fmt, ...)
    local ok, text = pcall(string.format, fmt, ...)
    if not ok then return end
    local list, t = ML.Notes(), Util.Date(Util.Now())
    list[#list + 1] = string.format("%d-%d %02d:%02d:%02d  %s", t.month, t.day, t.hour, t.min, t.sec or 0, text)
    while #list > ML.NOTES do table.remove(list, 1) end
end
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

-- The same for a drop (the example has its own answer).
function ML.Kind(d) return d.demo and d.demo.kind or ML.KindOf(d.id) end

-- An item's quality when the game knows it (0 grey .. 5 legendary), else nil.
function ML.Quality(id)
    if not (C_Item and C_Item.GetItemQualityByID and id) then return nil end
    local ok, q = pcall(C_Item.GetItemQualityByID, id)
    if ok and Util.Readable(q) and type(q) == "number" then return q end
end

-- Kept in the history: blue and better, or reserved (sr/hr), or quality unknown.
function ML.Worth(id, kind, quality)
    if kind == "sr" or kind == "hr" then return true end
    quality = quality or ML.Quality(id)
    return quality == nil or quality >= ML.MIN_QUALITY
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

-- Read the open corpse. Returns true when it holds something to hand out.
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
        if ok and Util.Readable(t) and type(t) == "number" then threshold = math.max(t, ML.MIN_QUALITY) end
    end
    local ev, matched, found = ns.Reserves.Running(), {}, false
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
            quality = quality or ML.Quality(id)
            local reserved = ev and ML.KindOf(id, ev) ~= "free"
            if reserved or not quality or quality >= threshold then
                addDrop(id, link, quality, boss, matched)
                found = true
            end
        end
    end
    return found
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

-- Is this item on the open corpse?
function ML.OnCorpse(id) return slotOf(id) ~= nil end

-- The players who may receive an item: { { index, name } } (master loot only).
function ML.Candidates(id)
    local slot = slotOf(id)
    local out = {}
    if not (slot and GetMasterLootCandidate) then return out, slot end
    for i = 1, 40 do
        local ok, name, _, class = pcall(GetMasterLootCandidate, slot, i)
        if ok and type(name) == "string" and Util.Readable(name) and name ~= "" then
            out[#out + 1] = { index = i, name = name, class = Util.Readable(class) and type(class) == "string" and class or nil }
        end
    end
    return out, slot
end

ML.ON_TRIAL = "This player is on trial: no loot in a full guild raid."

-- Can this drop be handed out now? "corpse" (the game gives it), "bag" (in my
-- bags: traded by hand, then marked), or nil and why not.
function ML.How(d)
    if d.demo then return "corpse" end
    if d.bag then return "bag" end
    if not ML.LooterUnit() then return nil, "No master looter: the game rolls or shares the loot itself." end
    if not slotOf(d.id) then return nil, "Open the corpse to give it." end
    return "corpse"
end

-- Who can get it: { { name, class } }, A to Z. The game's own list while the
-- corpse is open, else my group.
function ML.Receivers(d)
    if d.demo then return d.demo.group end
    if ML.How(d) == "corpse" then
        local list = ML.Candidates(d.id)
        table.sort(list, function(a, b) return a.name < b.name end)
        return list
    end
    return ML.Group()
end

local function groupChannel()
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil
end

-- "88", or "88 + 5 = 93" with the early sign-up bonus.
function ML.RollText(n, b)
    if (b or 0) > 0 then return string.format("%d + %d = %d", n, b, n + b) end
    return tostring(n)
end

-- Said on the looter's click, for the raiders without the add-on: who won, with what.
local function sayWinner(d, name)
    local r = d.rolls and ML.RollOf(d, name)
    local channel = groupChannel()
    if d.demo or d.told or not (r and channel) then return end
    ns.Chat(string.format(ns.L["[Angry Owl] %s goes to %s (rolled %s)."], d.link, Util.DisplayName(name) or name,
        ML.RollText(r.n, r.b)), channel)
end

-- The item is in my bags: tell the group who gets it, so that they come and trade (a click, D157).
function ML.TellWinner(d, name)
    if not (d and d.bag and name) or d.state == "given" then return false, "Pick a player." end
    if not ML.CanRun(d) then return false, "Only the master looter can give loot." end
    local channel = groupChannel()
    if not channel then return false, "Not in a group." end
    local r = d.rolls and ML.RollOf(d, name)
    local who, me = Util.DisplayName(name) or name, Util.DisplayName(Util.UnitName("player") or "") or "?"
    local text = r and string.format(ns.L["[Angry Owl] %s goes to %s (rolled %s). Trade with %s to get it."], d.link, who, ML.RollText(r.n, r.b), me)
        or string.format(ns.L["[Angry Owl] %s goes to %s. Trade with %s to get it."], d.link, who, me)
    local sent, why = ns.Chat(text, channel)
    if not sent then return false, why end
    d.told = true
    Bus.Emit("MasterLoot.Drops")
    return true
end

-- A drop changed hands: mark it, write the history (officers).
local function handedOver(d, who)
    local mine = d.bag
    d.state, d.winner, d.pending, d.failed, d.bag, d.givenAt = "given", who, nil, nil, nil, Util.Now()
    d.left, d.gone = nil, nil
    if not d.demo and sameName(who, Util.UnitName("player")) then ns.LootBags.Own(d.id) end       -- kept: not to hand out again
    local r = d.rolls and ML.RollOf(d, who)
    d.roll, d.bonus = r and r.n or nil, r and r.b or nil
    if not d.demo and (mine or ML.CanRun()) then
        local kind = ML.KindOf(d.id)
        if kind == "sr" and r and d.kind == "free" then kind = "free" end      -- the reservers let it go (open roll)
        if kind == "free" and r then kind = r.k == "free" and "os" or r.k end      -- "free" is the one-click OS roll
        local inst = d.instance and ns.Loot.Get(d.instance)
        ML.Record({ item = d.id, winner = who, roll = d.roll, bonus = d.bonus, kind = kind, quality = d.quality,
            instance = inst and inst.n or nil, boss = d.boss })
    end
    Bus.Emit("MasterLoot.Drops")
end

-- Give a drop to a player (master looter's click). Returns true, or false and a reason.
function ML.Give(d, name)
    if not d or not name then return false, "Pick a player." end
    if d.demo then handedOver(d, name); return true end
    if d.state == "given" then return false, "Already given." end
    if not ML.LooterUnit() or not ML.CanRun() then return false, "Only the master looter can give loot." end
    if ns.Trial.Blocks(name) then return false, ML.ON_TRIAL end
    if not GiveMasterLoot then return false, "The game does not allow it here." end
    local cands, slot = ML.Candidates(d.id)
    if not slot then return false, "Open the corpse first: the item must be in the loot window." end
    local c = findName(cands, name)
    if not c then return false, "This player cannot receive it (not in the group, or not eligible)." end
    -- Before the call: the loot message can come back at once.
    local token = {}
    d.pending, d.failed, d.giving = name, nil, token
    if not pcall(GiveMasterLoot, slot, c.index) then
        d.pending = nil
        return false, "The game refused it: give it from the loot window."
    end
    sayWinner(d, name)
    ns.After(ML.GIVE_WAIT, function()
        if d.giving == token and d.pending and d.state ~= "given" then
            d.pending, d.failed = nil, name
            Bus.Emit("MasterLoot.Drops")
        end
    end)
    Bus.Emit("MasterLoot.Drops")
    return true
end

-- The looter took it in their bags and traded it: note who has it (a click).
function ML.MarkGiven(d, name)
    if not d or not name then return false, "Pick a player." end
    if not d.bag or d.state == "given" then return false, "Already given." end
    if not ML.CanRun(d) then return false, "Only the master looter can give loot." end
    if ns.Trial.Blocks(name) then return false, ML.ON_TRIAL end
    local ev = ns.Reserves.Running()
    if ev then ns.Reserves.RecordLoot(ev, d.id, name) end
    sayWinner(d, name)
    handedOver(d, name)
    return true
end

-- A finished trade (Modules/LootBags.lua): the item is with `name` now, whoever won it.
function ML.Traded(d, name)
    if d.state == "rolling" then ML.EndRoll(d) end
    local hit = findName(ML.Group(), name)
    name = hit and hit.name or name
    local ev = ns.Reserves.Running()
    if ev then ns.Reserves.RecordLoot(ev, d.id, name) end
    handedOver(d, name)
end

-- Take every item of the open corpse in my bags (one click): roll and trade them later (D157).
function ML.TakeAll()
    if not ML.IsLooter() then return false, "Only the master looter can give loot." end
    if not lootOpen then return false, "Open the corpse first: the item must be in the loot window." end
    if not GiveMasterLoot then return false, "The game does not allow it here." end
    local me, asked = Util.UnitName("player"), 0
    local okN, n = pcall(GetNumLootItems)
    -- From the last slot: the ones before keep their number.
    for slot = okN and Util.Readable(n) and n or 0, 1, -1 do
        local ok, link = pcall(GetLootSlotLink, slot)
        local id = ok and itemIdOf(link)
        local listed = false
        for _, d in ipairs(drops) do listed = listed or (d.id == id and d.state ~= "given" and not d.pending) end
        if id and listed then
            for i = 1, 40 do
                local okC, name = pcall(GetMasterLootCandidate, slot, i)
                if okC and type(name) == "string" and Util.Readable(name) and sameName(name, me) then
                    if pcall(GiveMasterLoot, slot, i) then asked = asked + 1 end
                    break
                end
            end
        end
    end
    if asked == 0 then return false, "The game does not offer these items to you: take them from the loot window." end
    return true
end

-- An item that left without a trace: off the list.
function ML.Forget(d)
    for i, x in ipairs(drops) do if x == d then table.remove(drops, i); return end end
end

-- Take a drop off tonight's list (nothing happens to the item).
function ML.Remove(d)
    for i, x in ipairs(drops) do
        if x == d then
            if d.state == "rolling" then ML.EndRoll(d) end
            if d.bag then ns.LootBags.Own(d.id) end                 -- not found again in my bags
            table.remove(drops, i)
            Bus.Emit("MasterLoot.Drops")
            return true
        end
    end
    return false
end

----------------------------------------------------------------------
-- Rolls
----------------------------------------------------------------------
local rolling                       -- the drop being rolled
ML._rolling = function() return rolling end
function ML.Rolling() return rolling end

function ML.RollTime()
    local s = tonumber(Store.Settings().lootTimer)
    return s and math.max(5, math.min(120, math.floor(s))) or ML.ROLL_TIME
end

-- Who may roll: for a reserved item the main spec reservers (else off spec);
-- otherwise anyone. { [lower short name] = display name } or nil for anyone.
function ML.Contenders(d, ev)
    if d.demo then return d.demo.who end
    ev = ev or ns.Reserves.Running()
    if not ev or ML.KindOf(d.id, ev) ~= "sr" then return nil end
    local who = ns.Reserves.Rollers(ev.key, d.id)
    local anyMs = false
    for _, w in ipairs(who) do if not w.os[d.id] then anyMs = true end end
    local out = {}
    for _, w in ipairs(who) do
        if not (anyMs and w.os[d.id]) then
            local first = Util.Lower((w.name:match("^([^%s%-]+)")) or w.name)
            out[out[first] and Util.Lower(w.name) or first] = w.name       -- two players may share a first name
        end
    end
    return out
end

-- The only player who may have it (one reserver left), or nil.
function ML.Only(d)
    local who, n, name = ML.Contenders(d), 0, nil
    for _, x in pairs(who or {}) do n, name = n + 1, x end
    return n == 1 and name or nil
end

-- May `name` roll for the drop being rolled?
local function mayRoll(d, name)
    if not d.who then return true end
    for _, full in pairs(d.who) do if sameName(full, name) then return true end end
    return false
end

-- The early sign-up bonus (D138) of a player on this roll: 0 without one.
function ML.BonusOf(d, name, kind)
    if d.demo then return 0 end
    return ns.EarlyBonus.For(ns.Reserves.Running() or ns.Reserves.Running(nil, true), name, kind or d.kind)
end

-- End the roll when its time is up; the looter may have added some meanwhile.
local function watch(d, token)
    ns.After(math.max(1, d.ends - Util.Now() + 1), function()
        if d.token ~= token or d.state ~= "rolling" then return end
        if Util.Now() < d.ends then watch(d, token) else ML.EndRoll(d) end
    end)
end

local function begin(d, mode, seconds)
    d.state, d.kind, d.rolls, d.winner, d.roll, d.bonus, d.trial = "rolling", mode, {}, nil, nil, nil, nil
    d.game, d.told, d.hidden = nil, nil, nil
    d.passed, d.failed, d.seconds, d.rollId = {}, nil, seconds, Util.RandomId(8)
    d.who = mode == "sr" and ML.Contenders(d) or nil
    d.max = mode == "os" and 99 or 100       -- "free": /roll 100, anyone
    d.ends = Util.Now() + seconds
    d.endsAt = (GetTime and GetTime() or 0) + seconds
    rolling = d
    d.token = {}
    watch(d, d.token)
    Bus.Emit("MasterLoot.RollStarted", d)
    Bus.Emit("MasterLoot.Drops")
end

-- Start a roll on a drop: mode "sr" (reservers), "free" (everyone, /roll 100),
-- "ms" (main spec /roll 100, off spec /roll 99) or "os" (/roll 99).
function ML.StartRoll(d, mode)
    if rolling and rolling ~= d and rolling.state == "rolling" then
        return false, "A roll is running: end it first."
    end
    if d.state == "given" then return false, "Already given." end
    local seconds = ML.RollTime()
    if d.demo then begin(d, mode, seconds); ML._DemoRolls(d); return true end
    if not ML.CanRun() then return false, "Only the master looter can start a roll." end
    if ML.InFight() then return false, "A boss fight is on: the game hides the rolls. Start it after the fight." end
    local channel = groupChannel()
    if not channel then return false, "Not in a group." end
    local ev = ns.Reserves.Running()
    local text
    if mode == "sr" then
        text = ns.Reserves.AnnounceText(ev, d.id, d.link) or d.link
        text = text .. " " .. string.format(ns.L["(%d seconds)"], seconds)
    elseif mode == "os" then
        text = string.format(ns.L["[Angry Owl] %s: off spec roll, /roll 99 (%d seconds)."], d.link, seconds)
    elseif mode == "free" and ML.KindOf(d.id, ev) == "sr" then
        text = string.format(ns.L["[Angry Owl] %s: open roll for everyone, /roll 100 (%d seconds)."], d.link, seconds)
    elseif mode == "free" then
        text = string.format(ns.L["[Angry Owl] %s: nobody reserved it. OS roll for everyone, /roll 100 (%d seconds)."], d.link, seconds)
    else
        mode = "ms"
        text = string.format(ns.L["[Angry Owl] %s: main spec /roll 100, off spec /roll 99 (%d seconds)."], d.link, seconds)
    end
    -- Said to the whole group, so nobody is surprised by the winner (255 letters at most in chat).
    local extra = " " .. ns.L["Early sign-up bonus is added."]
    local early = ev or ns.Reserves.Running(nil, true)
    if #text + #extra <= 255 and (ns.EarlyBonus.Any(early, mode) or (mode == "ms" and ns.EarlyBonus.Any(early, "os"))) then
        text = text .. extra
    end
    -- Members on trial don't roll in a full guild raid (D137): said when it fits in one chat line.
    if mode ~= "sr" and #ns.Trial.Blocked() > 0 then
        local more = text .. " " .. ns.L["Not for members on trial."]
        if #more <= 255 then text = more end
    end
    -- The roll only starts when its message went out (review 2026-12-14).
    local sent, why = ns.Chat(text, channel)
    if not sent then return false, why end
    begin(d, mode, seconds)
    return true
end

-- A boss fight: chat lines are hidden from add-ons, so rolls cannot be read.
function ML.InFight()
    if not IsEncounterInProgress then return false end
    local ok, on = pcall(IsEncounterInProgress)
    return ok and Util.Readable(on) and on == true
end

----------------------------------------------------------------------
-- One roll after another (D157): Roll on an item while another one rolls puts it
-- in line. Each message to the group comes from the looter's click on that item.
----------------------------------------------------------------------
ML.NEXT_ROLL = 6                    -- seconds between two rolls: time to read the result
local line = {}                     -- { { d, mode } }; mode nil: the usual roll of the item

function ML.Queued(d)
    for i, x in ipairs(line) do if x.d == d then return i end end
    return nil
end

local function nextRoll()
    while not rolling and line[1] and not ML.InFight() do
        local x = table.remove(line, 1)
        local d, here = x.d, false
        for _, y in ipairs(drops) do here = here or y == d end
        if here and d.state ~= "given" and not d.pending then
            local ok, err
            if x.mode then ok, err = ML.StartRoll(d, x.mode) else ok, err = ML.Announce(d) end
            if not ok and err then ns.Print("%s", ns.L[err]) end
        end
        Bus.Emit("MasterLoot.Drops")
    end
end

-- Roll this item now, or after the ones in line; again: out of the line.
function ML.RollOrQueue(d, mode)
    if not rolling or rolling == d then
        if mode then return ML.StartRoll(d, mode) end
        return ML.Announce(d)
    end
    local at = ML.Queued(d)
    if at then table.remove(line, at) else line[#line + 1] = { d = d, mode = mode } end
    Bus.Emit("MasterLoot.Drops")
    return true
end

-- "+10 s" on the roll that runs.
function ML.MoreTime(d)
    if not d or d ~= rolling or d.state ~= "rolling" then return false end
    d.ends, d.endsAt, d.seconds = d.ends + ML.MORE_TIME, d.endsAt + ML.MORE_TIME, d.seconds + ML.MORE_TIME
    Bus.Emit("MasterLoot.RollStarted", d)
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
    local kind = ML.Kind(d)
    if d.demo and kind == "hr" then return true end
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

-- Every roll, best first: { name, n (as rolled), b (bonus), k (ms | os | sr | free), i }.
-- Main spec before off spec, then the total; ties: the first to roll.
function ML.Ranking(d)
    local out = {}
    for name, r in pairs(d.rolls or {}) do out[#out + 1] = { name = name, n = r.n, b = r.b, k = r.k, i = r.i } end
    local mixed = d.kind == "ms"
    table.sort(out, function(x, y)
        if mixed and (x.k == "ms") ~= (y.k == "ms") then return x.k == "ms" end
        if x.n + x.b ~= y.n + y.b then return x.n + x.b > y.n + y.b end
        return x.i < y.i
    end)
    return out
end

-- The best roll so far: name, roll as rolled, bonus.
function ML.Best(d)
    local top = ML.Ranking(d)[1]
    if top then return top.name, top.n, top.b end
end

-- The roll of one player (any spelling), or nil.
function ML.RollOf(d, name)
    if d.rolls[name] then return d.rolls[name] end
    local list = ML.Ranking(d)
    local hit = findName(list, name)
    return hit and d.rolls[hit.name] or nil
end

function ML.EndRoll(d)
    if not d or d.state ~= "rolling" then return end
    d.state = "rolled"
    d.winner, d.roll, d.bonus = ML.Best(d)
    if rolling == d then rolling = nil end
    Bus.Emit("MasterLoot.RollEnded", d)
    Bus.Emit("MasterLoot.Drops")
end

-- How many answered (rolled or passed), of how many who may roll (nil: not known).
function ML.Answers(d)
    local n = Util.Count(d.rolls)
    for key in pairs(d.passed or {}) do
        local rolled = false
        for name in pairs(d.rolls) do if sameName(name, key) then rolled = true end end
        if not rolled then n = n + 1 end
    end
    if d.demo then return n, d.who and Util.Count(d.who) or #d.demo.group end
    local of = 0
    if d.who then
        for _, full in pairs(d.who) do if not ns.Trial.Blocks(full) then of = of + 1 end end
    else
        of = #ML.Group() - #ns.Trial.Blocked()
    end
    return n, of > 0 and of or nil
end

-- Everyone answered: no need to wait for the end of the timer.
local function checkAll(d)
    local n, of = ML.Answers(d)
    if of and n >= of then ML.EndRoll(d) end
end

-- A player clicked Pass on their card (Modules/LootRolls.lua).
function ML.Passed(rollId, name)
    local d = rolling
    if not d or d.rollId ~= rollId or not mayRoll(d, name) then return false end
    if not d.demo and not d.who then
        -- Only people of the group count: a whisper can come from anyone.
        if not findName(ML.Group(), name) then return false end
    end
    d.passed[Util.CharKey(name)] = true
    Bus.Emit("MasterLoot.Drops")
    checkAll(d)
    return true
end

local function addRoll(d, name, n, kind)
    if ML.RollOf(d, name) then return end                 -- the first roll counts
    d.rolls[name] = { n = n, b = ML.BonusOf(d, name, kind), k = kind, i = Util.Count(d.rolls) + 1 }      -- i: rolled first, second...
    Bus.Emit("MasterLoot.Drops")
    checkAll(d)
end

-- A /roll line from the chat.
function ML._OnSystem(text)
    local d = rolling
    if not (d and not d.demo) then return end
    if not Util.Readable(text) then
        -- The game hides the line: say it in the window instead of "Nobody rolled" (D157).
        if not d.hidden then ML.Note("item %d: the game hides the chat lines, rolls cannot be read", d.id) end
        d.hidden = (d.hidden or 0) + 1
        Bus.Emit("MasterLoot.Drops")
        return
    end
    if type(text) ~= "string" then return end
    if Util.Now() > (d.ends or 0) + 2 then return end
    local name, n, lo, hi = text:match(ns.Reserves._rollPattern())
    n, lo, hi = tonumber(n), tonumber(lo), tonumber(hi)
    if not (name and n and lo == 1) then return end
    local kind = hi == d.max and d.kind or (d.kind == "ms" and hi == 99 and "os") or nil
    if not kind or not mayRoll(d, name) then return end
    if ns.Trial.Blocks(name) then                          -- not counted, and the looter sees why
        d.trial = d.trial or {}
        if not isIn(d.trial, name) then d.trial[#d.trial + 1] = name end
        Bus.Emit("MasterLoot.Drops")
        return
    end
    addRoll(d, name, n, kind)
end

-- My own loot line gives my first name only: my full name, or `who` as it is.
local function fullName(who)
    local bare = UnitName and UnitName("player") or nil
    return Util.Readable(bare) and who == bare and Util.UnitName("player") or who
end

-- The looter took the item in their own bags to trade it later: `who` does not
-- keep it. Also true on the other officers' add-ons when that looter is an
-- officer (their own add-on writes who really got it).
function ML.Holds(id, who)
    local unit = ML.LooterUnit()
    if not unit then return false end
    if not ML.IsLooter() then
        local name = Util.UnitName(unit)
        return name ~= nil and sameName(name, who) and Guild.IsOfficer(name) == true
    end
    who = fullName(who)
    if not sameName(who, Util.UnitName("player")) then return false end
    for _, d in ipairs(drops) do
        if d.id == id and d.state ~= "given" and not d.demo then
            local mine = d.pending and sameName(d.pending, who) or (d.winner and sameName(d.winner, who))
            local kept = d.rolls or (d.quality or 0) >= ML.BAG_QUALITY or ML.KindOf(id) ~= "free"
            return not mine and kept and true or false
        end
    end
    return false
end

-- "Request Roll" (the game's own roll, from its loot window): with master loot the winner
-- receives nothing by itself, so the item waits in our window, ready to give to them (D155).
function ML._GameRollWon(id, who)
    for _, d in ipairs(drops) do
        if d.id == id and d.state == "open" and not d.demo and not d.pending then
            local x = findName(ML.Group(), who)
            d.state, d.winner, d.kind, d.game = "rolled", x and x.name or who, nil, true
            d.rolls = {}
            Bus.Emit("MasterLoot.Drops")
            return
        end
    end
end

-- The loot message for an item I gave: mark it, write the history (officers).
function ML._OnLoot(text)
    local myName = UnitName and UnitName("player") or nil
    local who, id, _, won = ns.Reserves._OnLootMessage(text, myName)
    if not who then return end
    who = fullName(who)
    if won and ML.LooterUnit() then return ML._GameRollWon(id, who) end
    local first
    for _, d in ipairs(drops) do
        if d.id == id and d.state ~= "given" and not d.demo then
            -- Two copies: the one being given to this player, else the first still there.
            if d.pending and sameName(d.pending, who) then first = d; break end
            if not first and not d.bag then first = d end
        end
    end
    if not first then return end
    if ML.IsLooter() and ML.Holds(id, who) then
        first.bag = true
        Bus.Emit("MasterLoot.Drops")
        return
    end
    -- The name we know in full, when the game's line shortens it.
    handedOver(first, first.pending and sameName(first.pending, who) and first.pending
        or (first.winner and sameName(first.winner, who) and first.winner) or who)
end

-- Alt-click on an item (loot window, bags, chat): put it in the loot window.
function ML.AddLink(link)
    local id = itemIdOf(link)
    if not id then return nil end
    for _, d in ipairs(drops) do if d.id == id and d.state ~= "given" and not d.demo then return d end end
    local quality
    if C_Item and C_Item.GetItemInfo then quality = select(3, C_Item.GetItemInfo(link)) end
    local d = addDrop(id, link, quality)
    d.bag = slotOf(id) == nil
    return d
end

----------------------------------------------------------------------
-- The example (Master loot > See an example): nothing is said, sent or written
----------------------------------------------------------------------
local DEMO = { { "Ana Costa", "WARRIOR" }, { "Bob Doe", "MAGE" }, { "Cid Roux", "PRIEST" }, { "Dora Finn", "ROGUE" },
    { "Eli Stone", "HUNTER" }, { "Fay Moss", "DRUID" }, { "Gus Hill", "WARLOCK" }, { "Ida Vale", "SHAMAN" } }

function ML.IsDemo() return drops[1] ~= nil and drops[1].demo ~= nil end

function ML.EndDemo()
    for i = #drops, 1, -1 do
        if drops[i].demo then
            if rolling == drops[i] then ML.EndRoll(rolling) end
            table.remove(drops, i)
        end
    end
    Bus.Emit("MasterLoot.Drops")
end

-- Three real items of the first raid: reserved by three players, by one, by nobody.
function ML.Demo()
    ML.EndDemo()
    if rolling then return false, "A roll is running: end it first." end
    local group = {}
    for i, x in ipairs(DEMO) do group[i] = { name = x[1], class = x[2], key = Util.CharKey(x[1]) } end
    local inst = ns.Loot.Instances()[1]
    local plan = { { kind = "sr", who = { ana = "Ana Costa", bob = "Bob Doe", cid = "Cid Roux" } },
        { kind = "sr", who = { eli = "Eli Stone" } }, { kind = "free" } }
    local at = 0
    for _, boss in ipairs(inst.b) do
        for _, id in ipairs(boss.i) do
            if at < #plan then
                at = at + 1
                plan[at].group = group
                table.insert(drops, at, { id = id, link = "|Hitem:" .. id .. "|h[item]|h", quality = 4, boss = boss.n,
                    at = Util.Now(), state = "open", demo = plan[at] })
            end
        end
    end
    Bus.Emit("MasterLoot.Drops")
    return at > 0
end

local DEMO_ROLLS = { { "Bob Doe", 71 }, { "Ana Costa", 88 }, { "Fay Moss", 93 }, { "Cid Roux", 34 }, { "Dora Finn", 12 }, { "Gus Hill", 57 } }
function ML._DemoRolls(d)
    local token = d.token
    for i, r in ipairs(DEMO_ROLLS) do
        ns.After(1 + i * 1.5, function()
            if d.token ~= token or d.state ~= "rolling" or not mayRoll(d, r[1]) then return end
            addRoll(d, r[1], r[2], d.kind == "ms" and i % 2 == 1 and "os" or d.kind)
        end)
    end
end
-- My own click on the card of the example.
function ML.DemoRoll(n, max)
    local d = rolling
    if not (d and d.demo) then return end
    local me = Util.DisplayName(Util.UnitName("player") or "You")
    d.rolls[me] = d.rolls[me] or { n = n, b = 0, k = d.kind == "ms" and max == 99 and "os" or d.kind, i = Util.Count(d.rolls) + 1 }
    Bus.Emit("MasterLoot.Drops")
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
    Bus.On("LOOT_OPENED", function(_, _, fromItem)
        lootOpen = true
        if fromItem == true then return end                            -- a box from my bags is not raid loot
        if not ML.CanRun() then
            if IsInRaid and IsInRaid() then ML.Note("corpse opened, not my loot: master looter = %s", tostring(ML.LooterName())) end
            return
        end
        local ok, found = pcall(scanLoot)
        if ok and found then Bus.Emit("MasterLoot.Corpse") end
        Bus.Emit("MasterLoot.Drops")
    end)
    Bus.On("LOOT_SLOT_CLEARED", function() Bus.Emit("MasterLoot.Drops") end)
    Bus.On("LOOT_CLOSED", function()
        lootOpen = false
        Bus.Emit("MasterLoot.Drops")
    end)
    Bus.On("MasterLoot.RollEnded", function() ns.After(ML.NEXT_ROLL, nextRoll) end)
    Bus.On("ENCOUNTER_END", function() ns.After(ML.NEXT_ROLL, nextRoll) end)
    Bus.On("CHAT_MSG_SYSTEM", function(_, text) pcall(ML._OnSystem, text) end)
    Bus.On("CHAT_MSG_LOOT", function(_, text) pcall(ML._OnLoot, text) end)
end

function ML._Reset() drops, rolling, lootOpen, cache, line = {}, nil, false, nil, {} end
function ML._SetLootOpen(v) lootOpen = v end
