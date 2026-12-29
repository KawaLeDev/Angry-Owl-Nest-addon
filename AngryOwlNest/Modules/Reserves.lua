----------------------------------------------------------------------
-- Angry Owl Nest - Loot reserves: soft reserve (SR) and hard reserve (HR) (D78)
--
-- Kawa, 2026-12-13: optional per event (dungeon, raid, farm...): the organiser picks the instance and 0 (off), 1, 2 or 3
-- soft reserves per player. Hard-reserved items (gear, mats, recipes) are off
-- roll for everyone; officers keep a default HR list per instance that fills
-- in by itself when an event for it is posted. Members AND friends of the
-- guild reserve from the instance's loot list (Modules/Loot.lua) or any item
-- link (mats a mob drops). Pugs without the add-on reserve on a website, the
-- organiser imports the list (Modules/ReserveImport.lua, D140).
-- Each reserve is main spec (MS, the default) or off spec (OS),
-- as in LootReserve / Gargul style runs: when both want an item, MS reservers
-- roll first; OS reservers get it only if no MS reserver does.
-- SR+ (a bonus per lost roll) is NOT built: the data keeps room
-- for it (event field srp, reserve field b) so it can come later.
--
--   "sr"   one record per character: { u, r = { [eventKey] = { i = item ids,
--          o = occurrence, c = character who comes, b = SR+ bonus (later) } } }.
--          Like "rsvp", account-wide: per event and player, the newest record wins.
--   "hrd"  officers: default hard reserves { u, m = { [instanceKey] = item ids } };
--          the newest record of a current or former officer (Rules.Trusted) counts.
--   "srl"  officers' ledger of lost rolls (pages, like "att"): when a soft-reserved
--          item goes to someone, the other players who reserved it lost the roll:
--          +1 guild point each (Points.lua). An officer's add-on in the group
--          writes it by itself from the loot message; nobody clicks anything.
--
-- Guests' reserves travel with their answers ("gq" -> member's "gst", field sr).
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Reserves = ns:Module("Reserves", { deps = { "Replica", "Players", "Events", "Loot", "Rules", "Trial", "Export" } })
ns.Reserves = Reserves

Reserves.LOST_VALUE = 100          -- hundredths: one point per lost roll on a soft-reserved item
-- Weekly events (Kawa 2026-12-14): my reserves carry over to the next week,
-- still editable each week until the lock. false = reserve again every week.
Reserves.CARRY_WEEKLY = true
Reserves.WINDOW_BEFORE = 2 * 3600  -- an event is "running" from 2 h before its start...
Reserves.WINDOW_AFTER = 2 * 3600   -- ...to 2 h after its expected end (4 h when unknown)
Reserves.PAGE_SIZE = 80
Reserves.PAGE_BYTES = 6800
Reserves.MAX_PAGES = 250
Reserves.SAME_LOOT = 180           -- two officers' entries this close are the same loot

local S = Schema
local STAMP = S.Int(0, 2 ^ 40)
local ITEM = S.Int(1, 2 ^ 31 - 1)
local EVENT_KEY = S.Str(80, "^.+#%d+$")
Reserves.ITEM = ITEM
local ENTRY = S.Obj({
    i = S.List(ITEM, 4),                     -- reserved items; we write at most Events.SR_MAX
    o = S.Opt(STAMP),                        -- the occurrence (weekly events)
    c = S.Opt(S.Str(64)),                    -- the character who comes
    b = S.Opt(S.Map(ITEM, S.Int(0, 1000), 4)),   -- SR+ bonus per item: later, never written yet
    os = S.Opt(S.List(ITEM, 4)),             -- the reserves that are off spec (the rest are main spec)
})
Reserves.SCHEMA = S.Obj({ u = STAMP, r = S.Map(EVENT_KEY, ENTRY, 32) })
Reserves.HRD_SCHEMA = S.Obj({ u = STAMP, m = S.Map(S.Str(40, "^[%w':]+$"), S.List(ITEM, 48), 64) })
local LOST = S.Obj({
    ev = EVENT_KEY,                          -- the event
    t = S.Text(48),                          -- its title (the event will be gone)
    at = STAMP,                              -- when the item was looted
    it = ITEM,                               -- the item
    w = S.Text(48),                          -- who got it
    l = S.List(S.Text(48), 40),              -- who reserved it and lost the roll
})
Reserves.PAGE_SCHEMA = S.Obj({ u = STAMP, e = S.List(LOST, 160) })

local function pageOk(id, author)
    if type(id) ~= "string" then return false end
    local who, n = id:match("^(.+)#(%d+)$")
    n = tonumber(n)
    return who == author and n ~= nil and n >= 1 and n <= Reserves.MAX_PAGES
end
Replica.Kind("sr", { schema = Reserves.SCHEMA, max = 800 })
Replica.Kind("hrd", { schema = Reserves.HRD_SCHEMA, max = 60 })
Replica.Kind("srl", { schema = Reserves.PAGE_SCHEMA, max = 1000, idOk = pageOk })

local function isIn(list, v) for _, x in ipairs(list or {}) do if x == v then return true end end return false end

local cache
local function invalidate()
    cache = nil
    Bus.Emit("Reserves.Changed")
end
Reserves._Invalidate = invalidate

local function guildStore()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    g.sr = (type(g.sr) == "table" and Schema.Validate(Reserves.SCHEMA, g.sr)) or { u = 0, r = {} }
    g.hrd = (type(g.hrd) == "table" and Schema.Validate(Reserves.HRD_SCHEMA, g.hrd)) or { u = 0, m = {} }
    if type(g.srl) ~= "table" then g.srl = {} end
    for n, p in pairs(g.srl) do
        g.srl[n] = (type(n) == "number" and Schema.Validate(Reserves.PAGE_SCHEMA, p)) or nil
    end
    return g
end

local function bump(t) t.u = math.max(Util.Now(), (t.u or 0) + 1) end

-- Weekly events (Kawa 2026-12-15): each week has its own reserves. The
-- current week is stored under the event key (as before); a later week under
-- "<event key>#<its start time>" (older versions find no such event and skip
-- it). A week with nothing of its own carries the last list over.
local function occKey(key, at) return key .. "#" .. math.floor(at) end
local function baseOf(k)
    local base, at = k:match("^(.+#%d+)#(%d+)$")
    return base, tonumber(at)
end
Reserves._OccKey, Reserves._BaseOf = occKey, baseOf
-- The entry for one week of an event, from a list of entries (r).
local function entryOf(r, ev, at)
    at = at or ev.at
    local own = ev.weekly and r[occKey(ev.key, at)]
    if own then return own end
    local e = r[ev.key]
    if e and ev.weekly and not Reserves.CARRY_WEEKLY and e.o and e.o ~= at then return nil end
    return e
end

Replica.OnRestore("sr", function(_, data)
    local g = guildStore()
    if g and Replica.TakeBack(g, "sr", data) then invalidate() end
end)
Replica.OnRestore("hrd", function(_, data)
    local g = guildStore()
    if g and Replica.TakeBack(g, "hrd", data) then invalidate() end
end)
Replica.OnRestore("srl", function(id, data)
    local g, n = guildStore(), tonumber(id:match("#(%d+)$"))
    if g and n and Replica.TakeBack(g.srl, n, data) then invalidate() end
end)

----------------------------------------------------------------------
-- Rules of one event
----------------------------------------------------------------------
-- Does this event use reserves? (soft or hard)
function Reserves.On(ev)
    return ev ~= nil and not ev.cancelled and ((ev.reserves or 0) > 0 or #(ev.hr or {}) > 0)
end

-- Locked reserves (Kawa 2026-12-14): nobody changes them once the raid has
-- started. Locked by the organiser (button, or their first boss pull), or on
-- my own screen when I see the first boss pull of the event.
local LOCKED = "Reserves are locked: the raid has started."
function Reserves.Locked(ev, at)
    if not ev then return false end
    if at and at ~= ev.at then return false end      -- a later week of a weekly event
    if ev.locked then return true end
    local g = guildStore()
    return g ~= nil and type(g.srPulled) == "table" and g.srPulled[ev.key] == ev.at
end

-- The organiser locks or unlocks an event's reserves.
function Reserves.SetLock(key, on)
    local ev = ns.Events.Get(key)
    if not ns.Events.CanEdit(ev) then return false, "Only the organiser or an officer can lock the reserves." end
    local g = guildStore()
    if not on and g and type(g.srPulled) == "table" then
        g.srPulled[key] = nil
        local other = ns.Events.OtherPart(ev)
        if other then g.srPulled[other.key] = nil end
    end
    local ok = ns.Events.SetLock(key, on)
    invalidate()
    return ok
end

-- A boss pull during an event I signed up to (or posted): lock it.
function Reserves._OnPull()
    local ev = Reserves.Running()
    if not ev or Reserves.Locked(ev) then return end
    local g = guildStore()
    if not g then return end
    if type(g.srPulled) ~= "table" then g.srPulled = {} end
    for k in pairs(g.srPulled) do if not ns.Events.Get(k) then g.srPulled[k] = nil end end
    g.srPulled[ev.key] = ev.at
    -- A raid over 2 days: picks close for both parts at the first pull of Part 1.
    local other = ns.Events.OtherPart(ev)
    if other and other.at == ns.Events.Get(other.key).at then g.srPulled[other.key] = other.at end
    if ns.Events.CanEdit(ev) then ns.Events.SetLock(ev.key, true) end
    if (ev.reserves or 0) > 0 then ns.Print(string.format(ns.L["Reserves locked for %s: first boss pull."], ev.title)) end
    invalidate()
end

function Reserves.IsHard(ev, itemID)
    return ev ~= nil and isIn(ev.hr, itemID)
end

-- Clean a player's wish list for an event: known numbers, no HR item, at most ev.reserves.
function Reserves.Clean(ev, items)
    local out, seen = {}, {}
    local max = ev and ev.reserves or 0
    for _, id in ipairs(type(items) == "table" and items or {}) do
        id = tonumber(id)
        if id and id >= 1 and id < 2 ^ 31 and id == math.floor(id) and not seen[id]
            and not Reserves.IsHard(ev, id) and #out < max then
            seen[id] = true
            out[#out + 1] = id
        end
    end
    return out
end

----------------------------------------------------------------------
-- My reserves
----------------------------------------------------------------------
-- Set my reserves for an event (a full list; empty = none). char: which of
-- my characters comes (default: the one signed up, else the one I play).
-- A raid over 2 days: the same list goes to both parts, except to a part I
-- don't come to (I would "lose" rolls there).
function Reserves.Set(key, items, char, offspec, at)
    local ev = ns.Events.Get(key)
    local other = ns.Events.OtherPart(ev, at)
    local ok, err = Reserves._Set(key, items, char, offspec, at)
    if ok and other and not other.cancelled then
        local mine = (ns.Events.Week(ev.key, at) or ev).myAnswer
        local comes = other.myAnswer ~= "no" and (other.myAnswer or not mine or mine == "no")
        if comes then Reserves._Set(other.key, items, char, offspec, other.at) end
    end
    return ok, err
end
function Reserves._Set(key, items, char, offspec, at)
    local ev = ns.Events.Get(key)
    if not Reserves.On(ev) or (ev.reserves or 0) == 0 then return false, "This event has no soft reserves." end
    key = ev.key
    if at and (not ev.weekly or at == ev.at) then at = nil end
    if Reserves.Locked(ev, at) then return false, LOCKED end
    local g = guildStore()
    if not g then return false, "Not in a guild" end
    local list = Reserves.Clean(ev, items)
    local me = ns.Characters.Me()
    char = char or ev.myChar or (me and me.key)
    local slot = at and occKey(key, at) or key
    if #list == 0 and not at then
        g.sr.r[slot] = nil
    else
        local os = {}
        for _, id in ipairs(list) do if offspec and offspec[id] then os[#os + 1] = id end end
        g.sr.r[slot] = { i = list, o = ev.weekly and (at or ev.at) or nil, c = char, os = #os > 0 and os or nil }
    end
    -- This week's own list wins over an older "later week" one.
    if not at and ev.weekly then g.sr.r[occKey(key, ev.at)] = nil end
    -- Forget reserves for events that are gone, and weeks that are over.
    for k in pairs(g.sr.r) do
        local base, kat = baseOf(k)
        local e2 = ns.Events.Get(base or k)
        if k ~= slot and (not e2 or (kat and kat < e2.at)) then g.sr.r[k] = nil end
    end
    bump(g.sr)
    Replica.Publish("sr", g.sr)
    invalidate()
    return true
end

-- My off-spec reserves for an event: { [itemID] = true }.
function Reserves.MineOs(key, at)
    local g = guildStore()
    local ev = ns.Events.Get(key)
    local e = g and ev and entryOf(g.sr.r, ev, at)
    local out = {}
    for _, id in ipairs(e and e.os or {}) do out[id] = true end
    return out
end

-- Reserve an item as main spec ("ms") or off spec ("os"), or take it back (nil).
function Reserves.SetSpec(key, itemID, spec, at)
    local ev = ns.Events.Get(key)
    if not ev then return false, "This event is no longer listed." end
    if Reserves.Locked(ev, at) then return false, LOCKED end
    if Reserves.IsHard(ev, itemID) then return false, "This item is hard reserved." end
    local mine, os = Reserves.Mine(key, at), Reserves.MineOs(key, at)
    local list = {}
    for _, id in ipairs(mine) do if id ~= itemID then list[#list + 1] = id end end
    os[itemID] = nil
    if spec == "ms" or spec == "os" then
        if #list >= (ev.reserves or 0) then
            return false, string.format(ns.L["You can reserve %d item(s) for this event: take one back first."], ev.reserves or 0)
        end
        list[#list + 1] = itemID
        if spec == "os" then os[itemID] = true end
    end
    return Reserves.Set(key, list, nil, os, at)
end

-- Add or take back one item (main spec). Returns true, or false and an error text.
function Reserves.Toggle(key, itemID)
    local ev = ns.Events.Get(key)
    if not ev then return false, "This event is no longer listed." end
    if Reserves.Locked(ev) then return false, LOCKED end
    if Reserves.IsHard(ev, itemID) then return false, "This item is hard reserved." end
    local mine = Reserves.Mine(key)
    local list, found = {}, false
    for _, id in ipairs(mine) do
        if id == itemID then found = true else list[#list + 1] = id end
    end
    if not found then
        if #list >= (ev.reserves or 0) then
            return false, string.format(ns.L["You can reserve %d item(s) for this event: take one back first."], ev.reserves or 0)
        end
        list[#list + 1] = itemID
    end
    local os = Reserves.MineOs(key)
    os[itemID] = nil
    return Reserves.Set(key, list, nil, os)
end

----------------------------------------------------------------------
-- Everyone's reserves, from the records (members) and the guests' answers
----------------------------------------------------------------------
function Reserves.Build()
    local byEvent = {}              -- [eventKey] = { byItem = { [id] = { who... } }, byPlayer = { [pid] = entry } }
    local function playerOf(key)
        local p = ns.Players.OfChar(key)
        return p and p.id or key
    end
    local me = ns.Transport.MyKey()
    local myPlayer = me and playerOf(me)
    local best = {}                 -- [eventKey] = { [pid] = { r, who, e } }
    for who, rec in Replica.Each("sr") do
        if Guild.IsMember(who) then
            local pid = playerOf(who)
            -- Entries by the event's own key (another copy's key maps to it).
            local rr, evs = {}, {}
            for k, e in pairs(rec.d.r) do
                local base, at = baseOf(k)
                local ev = ns.Events.Get(base or k)
                if ev then
                    rr[at and occKey(ev.key, at) or ev.key] = e
                    evs[ev.key] = ev
                end
            end
            for key, ev in pairs(evs) do
                local e = entryOf(rr, ev)
                if e then
                    best[key] = best[key] or {}
                    local b = best[key][pid]
                    if not b or rec.r > b.r then best[key][pid] = { r = rec.r, who = who, e = e } end
                end
            end
        end
    end
    local function slot(key)
        local x = byEvent[key]
        if not x then x = { byItem = {}, list = {} }; byEvent[key] = x end
        return x
    end
    for key, players in pairs(best) do
        local ev = ns.Events.Get(key)
        local x = slot(key)
        for pid, b in pairs(players) do
            local char = b.who
            if b.e.c and b.e.c ~= b.who and playerOf(b.e.c) == pid and Guild.IsMember(b.e.c) then char = b.e.c end
            local info = ns.Players.CharInfo(char)
            local items = Reserves.Clean(ev, b.e.i)
            -- In reserve (D124): not in the raid, so no roll and no point for a lost one.
            if #items > 0 and not ns.Picks.InReserve(ev, pid) then
                local os = {}
                for _, id in ipairs(b.e.os or {}) do os[id] = true end
                local who = { key = char, name = info.name or char, class = info.class, player = pid, items = items,
                    mine = pid == myPlayer, os = os }
                x.list[#x.list + 1] = who
                for _, id in ipairs(items) do
                    x.byItem[id] = x.byItem[id] or {}
                    table.insert(x.byItem[id], who)
                end
            end
        end
    end
    -- Friends of the guild (their answers carry their reserves).
    local guestBest = {}
    for who, rec in Replica.Each("gst") do
        if Guild.IsMember(who) then
            for gk, gr in pairs(rec.d.r) do
                if not Guild.IsMember(gk) then
                    for key0, a in pairs(gr.a) do
                        local ev = ns.Events.Get(key0)
                        local key = ev and ev.key
                        if ev and ev.weekly and not Reserves.CARRY_WEEKLY and a.o and a.o ~= ev.at then ev = nil end
                        if ev and ev.guests then
                            guestBest[key] = guestBest[key] or {}
                            local b = guestBest[key][gk]
                            if not b or a.t > b.a.t then guestBest[key][gk] = { n = gr.n, c = gr.c, a = a } end
                        end
                    end
                end
            end
        end
    end
    local friendOf = next(guestBest) and ns.Guests.Groups() or {}
    for key, guests in pairs(guestBest) do
        local ev = ns.Events.Get(key)
        guests = ns.Guests.OnePerFriend(guests, friendOf)      -- a friend's alts: one set of reserves (D134)
        for gk, b in pairs(guests) do
            local items = b.a.s ~= "no" and Reserves.Clean(ev, b.a.sr or {}) or {}
            if #items > 0 and not ns.Picks.InReserve(ev, "guest:" .. gk, b.chars) then
                local os = {}
                for _, id in ipairs(b.a.so or {}) do os[id] = true end
                local who = { key = gk, name = Util.DisplayName(b.n) or gk, class = b.c, player = "guest:" .. gk,
                    items = items, guest = true, os = os }
                local x = slot(key)
                x.list[#x.list + 1] = who
                for _, id in ipairs(items) do
                    x.byItem[id] = x.byItem[id] or {}
                    table.insert(x.byItem[id], who)
                end
            end
        end
    end
    -- Reserves made on a website and imported (D140): people who did not reserve in the add-on.
    for _, ev in ipairs(ns.ReserveImport and ns.Events.List() or {}) do
        if (ev.reserves or 0) > 0 and not ev.cancelled then
            local x = byEvent[ev.key]
            local known = {}
            for _, w in ipairs(x and x.list or {}) do known[w.key], known[w.player] = true, true end
            for _, who in ipairs(ns.ReserveImport.Reservers(ev, function(key, player) return known[key] or known[player] end)) do
                x = slot(ev.key)
                x.list[#x.list + 1] = who
                for _, id in ipairs(who.items) do
                    x.byItem[id] = x.byItem[id] or {}
                    table.insert(x.byItem[id], who)
                end
            end
        end
    end
    for _, x in pairs(byEvent) do
        table.sort(x.list, function(a, b) return a.name < b.name end)
        for id, l in pairs(x.byItem) do
            table.sort(l, function(a, b)
                local ao, bo = a.os[id] == true, b.os[id] == true
                if ao ~= bo then return bo end              -- main spec first
                return a.name < b.name
            end)
        end
    end
    cache = { byEvent = byEvent, lost = nil }
    return cache
end

local function ensure() return cache or Reserves.Build() end

-- Who reserved what for an event: { list = { {name, class, items, guest, mine} }, byItem = { [id] = { who... } } }.
function Reserves.Of(key)
    local ev = ns.Events.Get(key)
    return ensure().byEvent[ev and ev.key or key] or { list = {}, byItem = {} }
end

-- My reserved item ids for an event (my own record, what I last chose).
function Reserves.Mine(key, at)
    local g = guildStore()
    local ev = ns.Events.Get(key)
    if not (g and ev) then return {} end
    local e = entryOf(g.sr.r, ev, at)
    if not e then
        -- Made on another copy of the same event (two characters, bug 2026-12-15).
        for k, x in pairs(g.sr.r) do
            if not baseOf(k) and k ~= ev.key and ns.Events.Get(k) == ev then e = x end
        end
    end
    if not e then return {} end
    return Reserves.Clean(ev, e.i)
end

-- Who reserved this item for this event.
function Reserves.WhoFor(key, itemID)
    return Reserves.Of(key).byItem[itemID] or {}
end

-- Is this reserver in my group now (with any of their characters)? Yes when I am in
-- no group, or when the game does not give every name.
function Reserves.Here(w)
    local ML = ns.MasterLoot
    if not (ML and IsInGroup and IsInGroup()) then return true end
    local group, complete = ML.Group()
    if not complete then return true end
    local p = ns.Players.OfChar(w.key or w.name)
    for _, x in ipairs(group) do
        if ML.SameName(x.name, w.name) then return true end
        local q = p and ns.Players.OfChar(x.key)
        if q and q.id == p.id then return true end
    end
    return false
end

-- The ones who may roll for it now: in the group (D155), and not on trial in a full guild raid (D137).
function Reserves.Rollers(key, itemID)
    local out = {}
    for _, w in ipairs(Reserves.WhoFor(key, itemID)) do
        if (w.guest or not ns.Trial.Blocks(w.key)) and Reserves.Here(w) then out[#out + 1] = w end
    end
    return out
end

----------------------------------------------------------------------
-- Default hard reserves per instance (officers)
----------------------------------------------------------------------
function Reserves.Defaults()
    local bestRec
    for _, rec in Replica.Each("hrd") do
        if ns.Rules.Trusted(rec.a) and (not bestRec or rec.d.u > bestRec.d.u) then bestRec = rec end
    end
    return bestRec and bestRec.d.m or {}
end

function Reserves.DefaultHr(instanceKey)
    return Reserves.Defaults()[instanceKey] or {}
end

function Reserves.CanEditDefaults()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

-- Officer: save the default HR list of an instance (starts from the guild's current lists).
function Reserves.SetDefaultHr(instanceKey, items)
    if not Reserves.CanEditDefaults() then return false, "Only officers can change the default hard reserves." end
    if not ns.Loot.Get(instanceKey) then return false, "Pick an instance." end
    local g = guildStore()
    if not g then return false, "Not in a guild" end
    local m = Util.Copy(Reserves.Defaults())
    local list, seen = {}, {}
    for _, id in ipairs(items or {}) do
        id = tonumber(id)
        if id and id >= 1 and id < 2 ^ 31 and not seen[id] and #list < ns.Events.HR_MAX then
            seen[id] = true
            list[#list + 1] = math.floor(id)
        end
    end
    m[instanceKey] = #list > 0 and list or nil
    g.hrd = { u = math.max(Util.Now(), (g.hrd.u or 0) + 1, (Reserves._defaultsU() or 0) + 1), m = m }
    Replica.Publish("hrd", g.hrd)
    invalidate()
    return true
end
function Reserves._defaultsU()
    local u = 0
    for _, rec in Replica.Each("hrd") do
        if ns.Rules.Trusted(rec.a) and rec.d.u > u then u = rec.d.u end
    end
    return u
end

----------------------------------------------------------------------
-- The event running now (for loot help): reserves on, now within its
-- window, and I take part (organiser or signed up), the instance I am in first.
----------------------------------------------------------------------
-- any: an event with loot counts even without reserves (the early sign-up bonus, D138).
function Reserves.Running(now, any)
    now = now or Util.Now()
    local here = ns.Loot.Current()
    local best, bestScore
    for _, ev in ipairs(ns.Events.List()) do
        if Reserves.On(ev) or (any and not ev.cancelled and isIn(ns.EarlyBonus.KINDS, ev.kind)) then
            local stop = ev.at + (ev.duration and ev.duration * 60 or 2 * 3600) + Reserves.WINDOW_AFTER
            if now >= ev.at - Reserves.WINDOW_BEFORE and now <= stop and (ev.mine or ev.myAnswer == "yes") then
                local score = math.abs(now - ev.at) - ((here and ev.instance == here) and 10 ^ 7 or 0)
                if not bestScore or score < bestScore then best, bestScore = ev, score end
            end
        end
    end
    return best
end

-- The reserve line for an item in the running event, or nil (tooltips).
function Reserves.Line(itemID, ev)
    ev = ev or Reserves.Running()
    if not ev then return nil end
    if Reserves.IsHard(ev, itemID) then return ns.L["Hard reserved"], true end
    local who = Reserves.WhoFor(ev.key, itemID)
    if #who == 0 then return nil end
    local names = {}
    for i, w in ipairs(who) do names[i] = w.name .. (w.os[itemID] and " (OS)" or "") end
    return string.format(ns.L["Soft reserved by %s"], table.concat(names, ", ")), false, who
end

----------------------------------------------------------------------
-- Lost rolls: officers' ledger, written from the loot messages
----------------------------------------------------------------------
local function ownPages()
    local g = guildStore()
    return g and g.srl
end

local function publishPage(n)
    ns.Coalesce("reserves.page." .. n, 2, function()
        local pages, me = ownPages(), ns.Transport.MyKey()
        if pages and pages[n] and me then
            Replica.Publish("srl", pages[n], me .. "#" .. n)
            invalidate()
        end
    end)
end

-- Record that `winner` got a soft-reserved item: the other reservers lost.
-- Officers only. Returns the number of players who lost, or nil and an error.
function Reserves.RecordLoot(ev, itemID, winner)
    local me = ns.Transport.MyKey()
    if not (me and Guild.IsOfficer(me)) then return nil, "officers only" end
    if not (ev and itemID and winner) or Reserves.IsHard(ev, itemID) then return nil, "not reserved" end
    local who = Reserves.Rollers(ev.key, itemID)
    if #who == 0 then return nil, "not reserved" end
    local winKey = Util.CharKey(winner)
    local winPlayer = winKey and (ns.Players.OfChar(winKey) or {}).id or winKey
    local losers = {}
    for _, w in ipairs(who) do
        if not w.guest and w.key ~= winKey and w.player ~= winPlayer and #losers < 40 then
            losers[#losers + 1] = w.name
        end
    end
    if #losers == 0 then return 0 end
    local pages = ownPages()
    if not pages then return nil, "Not in a guild" end
    local p0 = next(pages) == nil
    if p0 and not Replica.Settled() then
        -- Too early after login to know my old pages: try again in a minute.
        ns.After(60, function() Reserves.RecordLoot(ev, itemID, winner) end)
        return nil, "later"
    end
    local entry = { ev = ev.key, t = Util.CleanText(ev.title, 48), at = Util.Now(), it = itemID,
        w = Util.CleanText(Util.DisplayName(winner) or winner, 48), l = losers }
    local last = 0
    for k in pairs(pages) do if k > last then last = k end end
    local page = pages[last]
    if page then
        page.e[#page.e + 1] = entry
        if #page.e > Reserves.PAGE_SIZE or #ns.Codec.Encode(page) > Reserves.PAGE_BYTES then
            page.e[#page.e] = nil
            page = nil
        end
    end
    if not page then
        last = last + 1
        if last > Reserves.MAX_PAGES then return nil, "The ledger is full." end
        page = { u = 0, e = { entry } }
        pages[last] = page
    end
    page.u = math.max(Util.Now(), page.u + 1)
    publishPage(last)
    return #losers
end

-- Every lost roll (two officers' copies of the same loot count once), newest first:
-- { ev, title, at, item, winner, losers = { name... }, by }.
function Reserves.Lost()
    local c = ensure()
    if c.lost then return c.lost end
    local all = {}
    for _, rec in Replica.Each("srl") do
        if ns.Rules.Trusted(rec.a) then
            for _, e in ipairs(rec.d.e) do
                all[#all + 1] = { ev = e.ev, title = e.t, at = e.at, item = e.it, winner = e.w, losers = e.l, by = rec.a }
            end
        end
    end
    table.sort(all, function(a, b) return a.at < b.at end)
    local out, last = {}, {}
    for _, e in ipairs(all) do
        local k = e.ev .. "|" .. e.item .. "|" .. Util.Lower(e.winner)
        if not (last[k] and e.at - last[k] <= Reserves.SAME_LOOT) then out[#out + 1] = e end
        last[k] = e.at
    end
    table.sort(out, function(a, b) return a.at > b.at end)
    c.lost = out
    return out
end

----------------------------------------------------------------------
-- Loot help: who reserved the item that drops (roll window, loot window),
-- and the officer's ledger from the loot message
----------------------------------------------------------------------
local function itemIdOf(link)
    return type(link) == "string" and Util.Readable(link) and tonumber(link:match("item:(%d+)")) or nil
end
Reserves._ItemIdOf = itemIdOf

local function groupChannel()
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil
end

-- The text announced (on a click) for an item.
function Reserves.AnnounceText(ev, itemID, link)
    local line, hard = Reserves.Line(itemID, ev)
    if not line then return nil end
    if hard then return string.format(ns.L["[Angry Owl] %s is hard reserved: not for roll."], link) end
    local who = Reserves.Rollers(ev.key, itemID)
    if #who == 0 then return nil end
    local ms, os = {}, {}
    for _, w in ipairs(who) do
        if w.os[itemID] then os[#os + 1] = w.name else ms[#ms + 1] = w.name end
    end
    if #who == 1 then return string.format(ns.L["[Angry Owl] %s: soft reserved by %s."], link, who[1].name) end
    if #ms == 1 then
        return string.format(ns.L["[Angry Owl] %s: soft reserved by %s (main spec, wins over off spec)."], link, ms[1])
    end
    local text = string.format(ns.L["[Angry Owl] %s: soft reserved by %s. Reservers only: /roll now."], link,
        table.concat(#ms > 0 and ms or os, ", "))
    if #ms > 0 and #os > 0 then text = text .. " " .. ns.L["(Main spec first; off spec only if none of them takes it.)"] end
    return text
end

-- Rolls seen after an announce, for a short while (only mine to read).
local rolls                        -- { item, ev, names = { [lower] = true }, got = { [name] = n }, untill }
local ROLL_PATTERN
local function rollPattern()
    if ROLL_PATTERN then return ROLL_PATTERN end
    local f = _G.RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
    f = f:gsub("([%(%)%.%-%+%[%]%?%*%^%$])", "%%%1"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    ROLL_PATTERN = "^" .. f .. "$"
    return ROLL_PATTERN
end
Reserves._rollPattern = rollPattern

function Reserves.Announce(ev, itemID, link)
    local text = Reserves.AnnounceText(ev, itemID, link)
    local channel = groupChannel()
    if not (text and channel) then return false end
    if not ns.Chat(text, channel) then return false end
    local who = Reserves.WhoFor(ev.key, itemID)
    local contenders = 0
    do
        local anyMs = false
        for _, w in ipairs(who) do if not w.os[itemID] then anyMs = true end end
        for _, w in ipairs(who) do if not (anyMs and w.os[itemID]) then contenders = contenders + 1 end end
    end
    if contenders > 1 then
        local anyMs = false
        for _, w in ipairs(who) do if not w.os[itemID] then anyMs = true end end
        local names = {}
        for _, w in ipairs(who) do
            if not (anyMs and w.os[itemID]) then names[Util.Lower((w.name:match("^(%S+)")) or w.name)] = w.name end
        end
        rolls = { item = itemID, link = link, names = names, got = {}, untill = Util.Now() + 45 }
        ns.After(46, function()
            local r = rolls
            rolls = nil
            if not r then return end
            local bestName, bestN
            for name, n in pairs(r.got) do
                if not bestN or n > bestN then bestName, bestN = name, n end
            end
            if bestName then
                ns.Print(ns.L["Highest roll among the reservers for %s: %s (%d)."], r.link, bestName, bestN)
            else
                ns.Print(ns.L["No roll from the reservers for %s yet."], r.link)
            end
        end)
    end
    return true
end

function Reserves._OnSystem(text)
    if not (rolls and type(text) == "string" and Util.Readable(text)) then return end
    if Util.Now() > rolls.untill then rolls = nil; return end
    local name, n, lo, hi = text:match(rollPattern())
    n, lo, hi = tonumber(n), tonumber(lo), tonumber(hi)
    if not (name and n and lo == 1 and hi == 100) then return end
    local first = Util.Lower((name:match("^([^%s%-]+)")) or name)
    for low, full in pairs(rolls.names) do
        if low == first or Util.Lower(name) == low then
            if not rolls.got[full] then rolls.got[full] = n end        -- first roll counts
        end
    end
end

-- A card when a reserved item drops (roll frame or loot window).
local shown = {}
local function offer(itemID, link, corpse)
    local ev = Reserves.Running()
    if not (ev and itemID) then return end
    local line, hard = Reserves.Line(itemID, ev)
    if not line then return end
    local k = itemID .. "@" .. math.floor(Util.Now() / 20)
    if shown[k] then return end
    shown[k] = true
    if ns.Toast then
        -- Everyone sees the card; only the master looter (or the leader when
        -- there is no master looter) can click it: it opens the loot window
        -- on the item (Kawa 2026-12-13, D80; D139). No card when that window
        -- opens by itself: it says the same.
        local ML = ns.MasterLoot
        local can = ML and ML.CanRun()
        if corpse and can and ns.LootWindow and ns.LootWindow.Auto() then return end
        local tail = can and ("\n" .. ns.L["Click to hand it out (Master loot)."]) or ""
        ns.Toast.Show(hard and ns.L["Hard reserve"] or ns.L["Soft reserve"], (link or "") .. "\n" .. line .. tail,
            can and function()
                local d
                for _, x in ipairs(ML.Drops()) do if x.id == itemID and x.state ~= "given" then d = d or x end end
                ns.LootWindow.Open(d or ML._AddDrop(itemID, link))
            end or nil)
    end
end
Reserves._Offer = offer

-- "X receives loot: [item]." -> X, link. Built from the game's own strings.
local LOOT_PATTERNS
local function lootPatterns()
    if LOOT_PATTERNS then return LOOT_PATTERNS end
    LOOT_PATTERNS = {}
    local function add(fmt, self, won)
        if type(fmt) ~= "string" then return end
        local p = fmt:gsub("([%(%)%.%-%+%[%]%?%*%^%$])", "%%%1"):gsub("%%s", "(.-)"):gsub("%%d", "%%d+")
        LOOT_PATTERNS[#LOOT_PATTERNS + 1] = { p = "^" .. p .. "$", self = self, won = won }
    end
    add(_G.LOOT_ITEM or "%s receives loot: %s.", false)
    add(_G.LOOT_ITEM_MULTIPLE or "%s receives loot: %sx%d.", false)
    add(_G.LOOT_ITEM_SELF or "You receive loot: %s.", true)
    add(_G.LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.", true)
    add(_G.LOOT_ITEM_PUSHED or "%s receives item: %s.", false)
    add(_G.LOOT_ROLL_WON or "%s won: %s", false, true)
    return LOOT_PATTERNS
end

-- Who, which item, its link, and true when the line only says who won the game's own roll.
function Reserves._OnLootMessage(text, me)
    if type(text) ~= "string" or not Util.Readable(text) then return nil end
    for _, lp in ipairs(lootPatterns()) do
        local a, b = text:match(lp.p)
        if a then
            local who, link
            if lp.self then who, link = me, a else who, link = a, b end
            local id = itemIdOf(link)
            if who and id then return who, id, link, lp.won end
        end
    end
    return nil
end

local lastWin = {}
local function onLoot(_, text)
    local myName = UnitName and UnitName("player") or nil
    local who, id, _, won = Reserves._OnLootMessage(text, myName)
    if not who then return end
    -- "Request Roll" in the game's window: the winner has nothing until the looter gives it (D155).
    if won and ns.MasterLoot and ns.MasterLoot.LooterUnit() then return end
    local ev = Reserves.Running()
    if not ev or Reserves.IsHard(ev, id) then return end
    local k = id .. "|" .. Util.Lower(who)
    if lastWin[k] and Util.Now() - lastWin[k] < 10 then return end       -- the same line twice
    lastWin[k] = Util.Now()
    local me = ns.Transport.MyKey()
    -- The master looter took it to trade it: whoever gets it in the end counts (D139).
    if ns.MasterLoot and ns.MasterLoot.Holds(id, who) then return end
    if me and Guild.IsOfficer(me) then Reserves.RecordLoot(ev, id, who) end
end

----------------------------------------------------------------------
-- Export section "reserves": who reserved what, and the lost rolls
----------------------------------------------------------------------
ns.Export.Section("reserves", function()
    local Json = ns.Json
    local events = Json.Array()
    for _, ev in ipairs(ns.Events.List()) do
        if Reserves.On(ev) then
            local list = Json.Array()
            for _, w in ipairs(Reserves.Of(ev.key).list) do
                list[#list + 1] = { character = w.guest and Json.null or Util.Slug(w.key), name = w.name,
                    guest = w.guest == true, items = Json.Array({ unpack(w.items) }) }
            end
            events[#events + 1] = { event = Util.Slug(ev.author) .. "#" .. ev.key:match("#(%d+)$"),
                instance = ev.instance or Json.null, soft_reserves = ev.reserves, hard_reserved = Json.Array({ unpack(ev.hr) }),
                reserves = list }
        end
    end
    local lost = Json.Array()
    for _, e in ipairs(Reserves.Lost()) do
        local l = Json.Array()
        for i, n in ipairs(e.losers) do l[i] = Util.Slug(Util.CharKey(n) or n) end
        lost[#lost + 1] = { event = e.ev:gsub("^(.+)#", function(who) return Util.Slug(who) .. "#" end),
            title = e.title, looted_at = Json.Time(e.at), item = e.item, winner = e.winner, lost = l,
            recorded_by = Util.Slug(e.by) }
    end
    return { events = events, lost_rolls = lost }
end)

function Reserves:OnEnable()
    Bus.On("Replica.Changed", function(_, kind)
        if kind == "sr" or kind == "hrd" or kind == "srl" or kind == "gst" or kind == "evt" then invalidate() end
    end)
    Bus.On("Events.Changed", function() cache = nil end)
    Bus.On("Guild.Changed", invalidate)
    Bus.On("Players.Changed", function() cache = nil end)
    Bus.On("START_LOOT_ROLL", function(_, rollID)
        if not (GetLootRollItemLink and rollID) then return end
        local ok, link = pcall(GetLootRollItemLink, rollID)
        if ok then offer(itemIdOf(link), link) end
    end)
    Bus.On("LOOT_OPENED", function()
        if not (GetNumLootItems and GetLootSlotLink) then return end
        local okN, n = pcall(GetNumLootItems)
        if not okN or not Util.Readable(n) then return end
        for slot = 1, math.min(n or 0, 20) do
            local ok, link = pcall(GetLootSlotLink, slot)
            if ok then offer(itemIdOf(link), link, true) end
        end
    end)
    Bus.On("CHAT_MSG_LOOT", function(_, text) pcall(onLoot, nil, text) end)
    Bus.On("CHAT_MSG_SYSTEM", function(_, text) pcall(Reserves._OnSystem, text) end)
    Bus.On("ENCOUNTER_START", function() pcall(Reserves._OnPull) end)
end

function Reserves._Reset() rolls, shown, lastWin, cache = nil, {}, {}, nil end
