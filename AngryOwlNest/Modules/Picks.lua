----------------------------------------------------------------------
-- Angry Owl Nest - Who comes to a raid, among those who signed up (D124)
--
-- Kawa, 2026-12-23: 15 players may apply for a raid of 10, the raid leader
-- chooses at the end. Signing up is never refused; the organiser or an
-- officer then picks (Calendar > Pick who comes > Save the picks). Everyone
-- sees who is picked and who is in reserve. No picks saved = nobody chosen yet.
--
--   "pick"  one record per raid night, "<author>#<slot>": { u, ev = event key,
--           at = its start, t = teams { { n = name, m = characters } } }.
--           We write one team without a name; the list of teams keeps room for
--           several rosters on the same raid. Newest record wins. Counts only
--           from an officer or the event's own organiser, confirmed copies only
--           (Replica.CONFIRMED_ONLY).
--
-- Picks are about players, not characters: a picked player who changes the
-- character they sign up with stays picked; one who answers "Can't" leaves
-- a free seat.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Events = ns.Events
local Picks = ns:Module("Picks", { deps = { "Replica", "Players", "Events" } })
ns.Picks = Picks

Picks.SLOTS = 20                   -- raid nights one author can hold picks for
Picks.KEEP = 2 * 24 * 3600         -- a slot is free again this long after the raid

local S = Schema
local STAMP = S.Int(0, 2 ^ 40)
Picks.SCHEMA = S.Obj({ u = STAMP, ev = S.Str(80, "^.+#%d+$"), at = STAMP,
    t = S.List(S.Obj({ n = S.Opt(S.Text(24)), m = S.List(S.Str(64), 40) }), 6) })
local function slotOf(id, author)
    local n = type(id) == "string" and id:sub(1, #author + 1) == author .. "#" and tonumber(id:match("#(%d+)$"))
    return n and id == author .. "#" .. n and n >= 1 and n <= Picks.SLOTS and n or nil
end
Replica.Kind("pick", { schema = Picks.SCHEMA, max = 300, idOk = function(id, author) return slotOf(id, author) ~= nil end })

local function mine()
    local name = Guild.Name()
    local g = name and Store.Guild(name)
    if not g then return nil end
    if type(g.picks) ~= "table" then g.picks = {} end
    return g.picks
end
Replica.OnRestore("pick", function(id, data)
    local me, t = ns.Transport.MyKey(), mine()
    local n = me and t and slotOf(id, me)
    if n and Replica.TakeBack(t, n, data) then Events._Invalidate() end
end)

local function playerOf(key)
    local p = ns.Players.OfChar(key)
    return p and p.id or key
end

-- Is this pick about that night of the event? A weekly raid has picks per week
-- (moving the raid by a few hours or days keeps them).
local function sameNight(ev, at, pick)
    return not ev.weekly or math.abs(pick.at - at) < Events.WEEK / 2
end

-- The picks that count for one night of an event: { set = { [player] = true }, by, u }, or
-- nil when the leader has not picked yet. A player = the sign-up list's `player`.
function Picks.For(ev, at)
    local best
    for _, rec in Replica.Each("pick") do
        local d = rec.d
        local key = Events._alias and Events._alias[d.ev] or d.ev
        if key == ev.key and sameNight(ev, at, d) and Guild.IsMember(rec.a)
            and (Guild.IsOfficer(rec.a) or playerOf(rec.a) == playerOf(ev.author))
            and (not best or d.u > best.d.u) then best = rec end
    end
    if not best then return nil end
    local set, n = {}, 0
    for _, team in ipairs(best.d.t) do
        for _, key in ipairs(team.m) do
            set[playerOf(key)] = true
            set["guest:" .. key] = true
            n = n + 1
        end
    end
    if n == 0 then return nil end
    return { set = set, by = best.a, u = best.d.u }
end

-- Is this player picked? chars: a friend's characters (D134): picked with one, the friend is
-- picked, even if they now come with another.
function Picks.Has(picks, player, chars)
    if picks.set[player] then return true end
    for _, key in ipairs(chars or {}) do
        if picks.set["guest:" .. key] then return true end
    end
    return false
end

-- Is this player left out of the raid for now? (nobody is before the leader picks)
function Picks.InReserve(ev, player, chars)
    return ev ~= nil and ev.picks and not Picks.Has(ev.picks, player, chars) or false
end

-- Save who comes: keys = the characters picked (the sign-up list's `key`);
-- none = no picks any more. Returns true, or false and an error key.
function Picks.Set(key, at, keys)
    local ev = Events.Week(key, at)
    local me, t = ns.Transport.MyKey(), mine()
    if not (ev and me and t) then return false, "This event is no longer listed." end
    if not Events.CanEdit(ev) then return false, "Only the organiser or an officer picks who comes." end
    if ev.max and #keys > ev.max then return false, "More players than seats." end
    local slot, free
    for n = 1, Picks.SLOTS do
        local p = t[n]
        if type(p) ~= "table" or p.at + Picks.KEEP < Util.Now() then free = free or n
        elseif p.ev == ev.key and sameNight(ev, ev.at, p) then slot = n end
    end
    slot = slot or free
    if not slot then return false, "You hold picks for too many raids: wait until one is over." end
    -- Newer than any pick it replaces, another officer's too.
    local u = math.max(Util.Now(), ev.picks and ev.picks.u + 1 or 0)
    if type(t[slot]) == "table" then u = math.max(u, t[slot].u + 1) end
    local list = {}
    for i, k in ipairs(keys) do list[i] = k end
    t[slot] = { u = u, ev = ev.key, at = ev.at, t = { { m = list } } }
    Replica.Publish("pick", t[slot], me .. "#" .. slot)
    Events._Invalidate()
    return true
end

----------------------------------------------------------------------
-- Telling me: picked, or in reserve. Once per change, also after a login.
----------------------------------------------------------------------
function Picks.Tell()
    local a, me = Store.Account(), ns.Transport.MyKey()
    if not me then return end
    local old, new = type(a.pickTold) == "table" and a.pickTold or {}, {}
    for _, ev in ipairs(Events.List()) do
        if ev.myPick and not ev.cancelled and ev.at > Util.Now() then
            local id = ev.key .. "@" .. ev.at
            new[id] = ev.myPick
            if old[id] ~= ev.myPick and ev.picks.by ~= me then
                Events._notify(string.format(ev.myPick == "in" and ns.L["You are picked for %s, %s."]
                    or ns.L["You are in reserve for %s, %s: the raid is full for now."], ev.title, Events.WhenServer(ev.at)))
            end
        end
    end
    a.pickTold = new
end

function Picks:OnEnable()
    local ready = false
    local function soon() if ready then ns.Coalesce("picks.tell", 3, Picks.Tell) end end
    Bus.On("Replica.Changed", function(_, kind) if kind == "pick" then Events._Invalidate() end end)
    Bus.On("Events.Changed", soon)
    ns.After(60, function() ready = true; soon() end)
end
