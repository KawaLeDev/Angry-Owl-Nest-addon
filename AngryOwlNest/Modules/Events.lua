----------------------------------------------------------------------
-- Angry Owl Nest - Guild events (dungeons, farm runs, raids...)
--
-- Made to get a group together fast: post in two clicks, everyone online
-- with the add-on is told, join in one click.
--
--   "evt"   one record per author: the events they posted (at most 20 open).
--           Counted only if the author may post that kind (Rules.MayPost:
--           raids are for officers by default, the rest for everyone).
--   "rsvp"  one record per character: their answers { [eventKey] = {s, r, c} },
--           s = yes | maybe | no, r = tank | heal | dps, c = the character
--           who comes (any of the player's own characters; missing = the
--           record's character, as in builds before 0.9.0-dev44). The answers live in the
--           account's database, so every character of the account publishes
--           the same list: per event, one answer per player, the newest
--           record wins.
--   "gst"   one record per member: the answers of friends of the guild
--           (players outside it, Modules/Guests.lua) who signed up through
--           that member's add-on. { [guestKey] = { n = name, c = class, a = answers } }
--           (c from 0.9.0-dev95 on; older builds drop it and show no class colour).
--           Only events open to friends (field g) count.
--
-- An event key is "<author>#<id>", id = when it was posted. Times are
-- server time (UTC seconds); the interface shows local time. Events more
-- than a day old are dropped when their author next publishes.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Events = ns:Module("Events", { deps = { "Replica", "Players", "Rules", "Export" } })
ns.Events = Events

Events.KINDS = { "dungeon", "farm", "raid", "pvp", "other" }
Events.STATUS = { "yes", "maybe", "no" }
Events.ROLES = { "tank", "heal", "dps" }
Events.MAX_OPEN = 20
Events.PLAN_DAYS = 56               -- the form plans up to 8 weeks ahead (Post accepts 60 days)
Events.TITLE_MAX = 48
Events.NOTE_MAX = 120
Events.KEEP = 24 * 3600            -- an event stays listed this long after it starts
Events.SOON = 15 * 60              -- "starting soon" window for reminders
Events.WEEK = 7 * 24 * 3600
Events.HR_MAX = 40                 -- hard-reserved items per event
Events.SR_MAX = 3                  -- soft reserves per player, at most

-- The occurrence to show for an event: its start, or for a weekly event the
-- current one (the first whose day is not over).
function Events.Occurrence(e, now)
    if not e.w then return e.at end
    local t = e.at
    if t + Events.KEEP < now then
        t = t + math.ceil((now - Events.KEEP - t) / Events.WEEK) * Events.WEEK
    end
    return t
end

-- When an event happens between d0 and d1 (start times), or nil. A weekly
-- event happens every week from its current occurrence, up to the planning
-- window (Kawa 2026-12-14: the month showed a weekly raid only once).
function Events.OccursIn(ev, d0, d1, now)
    local t = ev.at
    if ev.weekly and t < d0 then t = t + math.ceil((d0 - t) / Events.WEEK) * Events.WEEK end
    if t < d0 or t >= d1 then return nil end
    if t ~= ev.at and t > (now or Util.Now()) + Events.PLAN_DAYS * 86400 then return nil end
    return t
end

local S = Schema
local STAMP = S.Int(0, 2 ^ 40)
local EVENT = S.Obj({
    id = STAMP,                                  -- when posted (also its id)
    k = S.Tag(),                                 -- kind (Events.KINDS; newer kinds accepted)
    t = S.Text(Events.TITLE_MAX),
    at = STAMP,                                  -- start (server time)
    d = S.Opt(S.Int(0, 24 * 60)),                -- expected length, minutes
    n = S.Opt(S.Text(Events.NOTE_MAX)),
    max = S.Opt(S.Int(1, 40)),                   -- group size wanted
    x = S.Opt(S.Bool()),                         -- cancelled
    w = S.Opt(S.Bool()),                         -- repeats every week (at = first occurrence)
    aud = S.Opt(S.Tag()),                        -- for players with this tag (Characters.TAGS): only they are alerted
    g = S.Opt(S.Bool()),                         -- open to friends of the guild (0.9.0-dev74 on; older builds drop it).
                                                 -- 0.12.0 on: open unless false (Kawa: friends see every event, PvP and farm too)
    -- Loot reserves (D78, 0.13.0 on; older builds drop these fields and show a plain event):
    ins = S.Opt(S.Str(40, "^[%w':]+$")),         -- the instance (Data/Loot.lua key)
    sr = S.Opt(S.Int(0, 3)),                     -- soft reserves per player, 0 = off
    hr = S.Opt(S.List(S.Int(1, 2 ^ 31 - 1), 48)),-- hard-reserved items (off roll); we write at most HR_MAX
    srp = S.Opt(S.Bool()),                       -- SR+ (bonus per lost roll): kept for later, never written yet
    lk = S.Opt(STAMP),                           -- reserves locked for the occurrence starting then (0.19.0 on;
                                                 -- older builds drop it and keep reserves open)
})
Events.SCHEMA = S.Obj({ u = STAMP, e = S.List(EVENT, 32) })     -- we write at most MAX_OPEN
-- o: the occurrence answered (start time), for weekly events; older versions leave it out.
-- c: the character who comes, when the player signs up an alt (0.9.0-dev44 on; older
-- builds drop it and show the character who sent the record).
local ANSWER = S.Obj({ s = S.Tag(), r = S.Opt(S.Tag()), o = S.Opt(STAMP), c = S.Opt(S.Str(64)) })
Events.RSVP_SCHEMA = S.Obj({ u = STAMP, r = S.Map(S.Str(80, "^.+#%d+$"), ANSWER, 64) })

-- Friends of the guild: their answers, kept by the member they signed up through.
Events.GUESTS_MAX = 60             -- guests per member's record
Events.GUEST_ANSWERS = 8           -- events answered per guest
local GUEST_ANSWER = S.Obj({ s = S.Tag(), r = S.Opt(S.Tag()), o = S.Opt(STAMP), t = STAMP,
    sr = S.Opt(S.List(S.Int(1, 2 ^ 31 - 1), 4)),               -- the guest's soft reserves (D78, 0.13.0 on)
    so = S.Opt(S.List(S.Int(1, 2 ^ 31 - 1), 4)) })              -- the ones that are off spec
Events.GUEST_SCHEMA = S.Obj({ u = STAMP, r = S.Map(S.Str(64), S.Obj({
    n = S.Text(48),                                          -- the guest's name, as the game writes it
    c = S.Opt(S.Str(16, "^%u+$")),                           -- the guest's class (WARRIOR...), 0.9.0-dev95 on
    a = S.Map(S.Str(80, "^.+#%d+$"), GUEST_ANSWER, Events.GUEST_ANSWERS),
    -- Friends roster (D83, 0.16.0 on; older builds drop these): their own guild, level,
    -- the 2 specs they play (of their class's 3), when they last came by.
    g = S.Opt(S.Text(48)), l = S.Opt(S.Int(1, 100)), sp = S.Opt(S.List(S.Text(24), 3)), t = S.Opt(STAMP),
}), Events.GUESTS_MAX) })

Replica.Kind("evt", { schema = Events.SCHEMA, max = 300 })
Replica.Kind("rsvp", { schema = Events.RSVP_SCHEMA, max = 800 })
Replica.Kind("gst", { schema = Events.GUEST_SCHEMA, max = 300 })

local function isIn(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end

local cache
local ensure                        -- defined after Events.Build
local function invalidate()
    cache = nil
    Bus.Emit("Events.Changed")
end
Events._Invalidate = invalidate

local function guildData()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    g.events = (type(g.events) == "table" and Schema.Validate(Events.SCHEMA, g.events)) or { u = 0, e = {} }
    g.rsvp = (type(g.rsvp) == "table" and Schema.Validate(Events.RSVP_SCHEMA, g.rsvp)) or { u = 0, r = {} }
    return g
end

local function bump(t) t.u = math.max(Util.Now(), (t.u or 0) + 1) end

local function publishMine(g)
    -- Drop my events that are over (and cancelled ones after a while).
    local now = Util.Now()
    for i = #g.events.e, 1, -1 do
        local e = g.events.e[i]
        -- A weekly event stays until it is cancelled (then it goes like any other).
        if (not e.w or e.x) and Events.Occurrence(e, now) + Events.KEEP < now then table.remove(g.events.e, i) end
    end
    bump(g.events)
    Replica.Publish("evt", g.events)
    invalidate()
end

----------------------------------------------------------------------
-- Posting
----------------------------------------------------------------------
-- Post an event. o = { kind, title, at, duration, note, max }.
-- The organiser is NOT signed up (Kawa, 2026-12-12: officers post events
-- they don't go to); they answer from the event like everyone else.
-- Returns the event key, or nil and an error key.
function Events.Post(o)
    local me = ns.Transport.MyKey()
    if not me then return nil, "Not in a guild" end
    if not isIn(Events.KINDS, o.kind) then return nil, "Pick a kind of event." end
    if not ns.Rules.MayPost(o.kind, me) then return nil, "Only officers can post this kind of event." end
    local title = Util.CleanText(o.title or "", Events.TITLE_MAX)
    if title == "" then return nil, "Give it a title." end
    local now = Util.Now()
    local at = tonumber(o.at)
    if not at or at < now - 3600 or at > now + 60 * 24 * 3600 then return nil, "Pick a time." end
    local g = guildData()
    if not g then return nil, "Not in a guild" end
    local open = 0
    for _, e in ipairs(g.events.e) do if not e.x and e.at + Events.KEEP >= now then open = open + 1 end end
    if open >= Events.MAX_OPEN then return nil, "Too many open events: cancel one first." end
    local id = now
    for _, e in ipairs(g.events.e) do if e.id >= id then id = e.id + 1 end end
    local note = Util.CleanText(o.note or "", Events.NOTE_MAX)
    local aud = o.audience and isIn(ns.Characters.TAGS, o.audience) and o.audience or nil
    g.events.e[#g.events.e + 1] = { id = id, k = o.kind, t = title, at = math.floor(at),
        d = tonumber(o.duration) and math.floor(tonumber(o.duration)) or nil,
        n = note ~= "" and note or nil, max = tonumber(o.max) and math.floor(tonumber(o.max)) or nil,
        w = o.weekly and true or nil, aud = aud, g = o.guests ~= false }
    Events._SetLoot(g.events.e[#g.events.e], o)
    publishMine(g)
    local key = me .. "#" .. id
    if ns.Firsts then ns.Firsts.Done("event") end
    return key
end

-- Loot settings of an event: o.instance (Data/Loot.lua key or nil),
-- o.reserves (0..3 soft reserves per player), o.hr (item ids, off roll).
local function cleanHr(list)
    local out, seen = {}, {}
    for _, id in ipairs(type(list) == "table" and list or {}) do
        id = tonumber(id)
        if id and id >= 1 and id < 2 ^ 31 and id == math.floor(id) and not seen[id] and #out < Events.HR_MAX then
            seen[id] = true
            out[#out + 1] = id
        end
    end
    return out
end
function Events._SetLoot(e, o)
    local inst = o.instance and ns.Loot and ns.Loot.Get(o.instance) and o.instance or nil
    local sr = math.floor(tonumber(o.reserves) or 0)
    sr = math.max(0, math.min(Events.SR_MAX, sr))
    local hr = cleanHr(o.hr)
    e.ins = inst
    e.sr = sr > 0 and sr or nil
    e.hr = #hr > 0 and hr or nil
    e.srp = nil
end

-- The author changes an event's loot settings (instance, reserves, hard reserves).
function Events.SetLoot(key, o)
    local me = ns.Transport.MyKey()
    local g = guildData()
    if not (me and g) then return false end
    for _, e in ipairs(g.events.e) do
        if me .. "#" .. e.id == key then
            Events._SetLoot(e, o)
            publishMine(g)
            return true
        end
    end
    return false
end

-- The author locks (or unlocks) the reserves of an event's next occurrence.
function Events.SetLock(key, on)
    local me = ns.Transport.MyKey()
    local g = guildData()
    if not (me and g) then return false end
    local now = Util.Now()
    for _, e in ipairs(g.events.e) do
        if me .. "#" .. e.id == key then
            local at = Events.Occurrence(e, now)
            if on then e.lk = at else e.lk = nil end
            publishMine(g)
            return true
        end
    end
    return false
end

function Events.Cancel(key, cancelled)
    local me = ns.Transport.MyKey()
    local g = guildData()
    if not (me and g) then return false end
    for _, e in ipairs(g.events.e) do
        if me .. "#" .. e.id == key then
            e.x = cancelled ~= false or nil
            publishMine(g)
            return true
        end
    end
    return false
end

-- The characters I can sign up: the one logged in first, then this account's
-- other characters in this guild, highest level first.
-- { { key, name, class, level }, ... }
function Events.MyChars()
    local me = ns.Characters.Me()
    local guild = Guild.Name()
    local out = {}
    if me then
        local info = ns.Players.CharInfo(me.key)
        out[1] = { key = me.key, name = info.name or me.name, class = info.class, level = info.level }
    end
    local others = {}
    for key, c in pairs(Store.Account().chars) do
        if c.guild == guild and not (me and key == me.key) and Guild.IsMember(key) then
            others[#others + 1] = { key = key, name = c.name or key, class = c.class, level = c.level }
        end
    end
    table.sort(others, function(a, b)
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
        return a.name < b.name
    end)
    for _, c in ipairs(others) do out[#out + 1] = c end
    return out
end

local function isMyChar(key)
    for _, c in ipairs(Events.MyChars()) do if c.key == key then return true end end
    return false
end

-- My answer to an event: status yes | maybe | no, role tank | heal | dps,
-- char = which of my characters comes (default: the one I am playing).
function Events.Answer(key, status, role, char)
    if type(key) ~= "string" or not key:find("^.+#%d+$") then return false end
    if not isIn(Events.STATUS, status) then return false end
    if role ~= nil and not isIn(Events.ROLES, role) then role = nil end
    local g = guildData()
    if not g then return false end
    local me = ns.Characters.Me()
    if not (char and isMyChar(char)) then char = me and me.key or nil end
    local ev = ensure().byKey[key]
    g.rsvp.r[key] = { s = status, r = role, o = ev and ev.weekly and ev.at or nil, c = char }
    -- Forget answers to events that no longer exist.
    local live = ensure().byKey
    local n = 0
    for k in pairs(g.rsvp.r) do
        n = n + 1
        if k ~= key and not live[k] then g.rsvp.r[k] = nil end
    end
    bump(g.rsvp)
    Replica.Publish("rsvp", g.rsvp)
    invalidate()
    if ev and not ev.mine and status ~= "no" and ns.Firsts then ns.Firsts.Done("join") end
    return true
end

----------------------------------------------------------------------
-- The guild's calendar
----------------------------------------------------------------------
function Events.Build()
    local now = Util.Now()
    local list, byKey = {}, {}
    local me = ns.Transport.MyKey()
    for author, rec in Replica.Each("evt") do
        if Guild.IsMember(rec.a) then
            for _, e in ipairs(rec.d.e) do
                local kind = isIn(Events.KINDS, e.k) and e.k or "other"
                local at = Events.Occurrence(e, now)
                if ns.Rules.MayPost(kind, rec.a) and at + Events.KEEP >= now then
                    local ev = { key = author .. "#" .. e.id, author = rec.a, kind = kind, title = e.t, at = at,
                        weekly = e.w == true, audience = e.aud, firstAt = e.at, guests = e.g ~= false,
                        duration = e.d, note = e.n, max = e.max, cancelled = e.x == true,
                        instance = e.ins, reserves = e.sr or 0, hr = e.hr or {}, srPlus = e.srp == true,
                        locked = e.lk ~= nil and e.lk == at,
                        mine = author == me, going = {}, maybe = {}, no = {}, roles = { tank = 0, heal = 0, dps = 0 } }
                    list[#list + 1] = ev
                    byKey[ev.key] = ev
                end
            end
        end
    end
    -- Answers. A player's characters share one list of answers (the account's
    -- database), so several records may answer the same event: per event and
    -- player, the newest record wins. The character who comes (c) counts only
    -- when it is one of the sender's own linked characters.
    local function playerOf(key)
        local p = ns.Players.OfChar(key)
        return p and p.id or key
    end
    local myPlayer = me and playerOf(me) or nil
    local best = {}                 -- [eventKey] = { [playerId] = { r, who, a } }
    for who, rec in Replica.Each("rsvp") do
        if Guild.IsMember(who) then
            local pid = playerOf(who)
            for key, a in pairs(rec.d.r) do
                local ev = byKey[key]
                -- A weekly event: only answers to this week's occurrence (or from older versions).
                if ev and ev.weekly and a.o and a.o ~= ev.at then ev = nil end
                if ev and isIn(Events.STATUS, a.s) then
                    best[key] = best[key] or {}
                    local b = best[key][pid]
                    if not b or rec.r > b.r then best[key][pid] = { r = rec.r, who = who, a = a } end
                end
            end
        end
    end
    for key, players in pairs(best) do
        local ev = byKey[key]
        for pid, b in pairs(players) do
            local a, char = b.a, b.who
            if a.c and a.c ~= b.who and playerOf(a.c) == pid and Guild.IsMember(a.c) then char = a.c end
            local role = isIn(Events.ROLES, a.r or "") and a.r or nil
            local info = ns.Players.CharInfo(char)
            local entry = { key = char, name = info.name, class = info.class, level = info.level, role = role,
                online = info.online, player = pid }
            local bucket = (a.s == "yes" and ev.going) or (a.s == "maybe" and ev.maybe) or ev.no
            bucket[#bucket + 1] = entry
            if a.s == "yes" and role then ev.roles[role] = ev.roles[role] + 1 end
            if pid == myPlayer then ev.myAnswer, ev.myRole, ev.myChar = a.s, role, char end
        end
    end
    -- Friends of the guild: per event and guest, the newest answer among the
    -- members' records. A guest is never a member (a member's own answer wins).
    local guestBest = {}            -- [eventKey] = { [guestKey] = { n, a } }
    for who, rec in Replica.Each("gst") do
        if Guild.IsMember(who) then
            for gk, gr in pairs(rec.d.r) do
                if not Guild.IsMember(gk) and not ns.Rules.Revoked(gk) then     -- revoked friends: dropped (D84)
                    for key, a in pairs(gr.a) do
                        local ev = byKey[key]
                        if ev and ev.weekly and a.o and a.o ~= ev.at then ev = nil end
                        if ev and ev.guests and isIn(Events.STATUS, a.s) then
                            guestBest[key] = guestBest[key] or {}
                            local b = guestBest[key][gk]
                            if not b or a.t > b.a.t then guestBest[key][gk] = { n = gr.n, c = gr.c, a = a } end
                        end
                    end
                end
            end
        end
    end
    for key, guests in pairs(guestBest) do
        local ev = byKey[key]
        for gk, b in pairs(guests) do
            local role = isIn(Events.ROLES, b.a.r or "") and b.a.r or nil
            local entry = { key = gk, name = Util.DisplayName(b.n) or gk, class = b.c, role = role, guest = true,
                whisper = (b.n:gsub(" ", "-")), player = "guest:" .. gk }
            local bucket = (b.a.s == "yes" and ev.going) or (b.a.s == "maybe" and ev.maybe) or ev.no
            bucket[#bucket + 1] = entry
            if b.a.s == "yes" and role then ev.roles[role] = ev.roles[role] + 1 end
        end
    end
    for _, ev in ipairs(list) do
        -- The organiser is not counted unless they signed up (no auto sign-up, weekly or not).
        table.sort(ev.going, function(a, b) return a.name < b.name end)
        ev.full = ev.max and #ev.going >= ev.max or false
    end
    table.sort(list, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.key < b.key
    end)
    cache = { list = list, byKey = byKey, at = now }
    return cache
end

-- Rebuilt when data changes, and at least every minute: which occurrence of a
-- weekly event to show, and which events are over, depend on the clock.
ensure = function()
    if cache and Util.Now() - cache.at < 60 then return cache end
    return Events.Build()
end
function Events.List() return ensure().list end
function Events.Get(key) return ensure().byKey[key] end

-- The events a list shows me (Kawa 2026-12-12, D71): members don't see
-- cancelled events; officers and the event's author still do (greyed, "cancelled").
function Events.Shown()
    local me = ns.Transport.MyKey()
    if me and Guild.IsOfficer(me) then return Events.List() end
    local out = {}
    for _, ev in ipairs(Events.List()) do
        if not ev.cancelled or ev.mine then out[#out + 1] = ev end
    end
    return out
end

-- How many events are open now or later (for the minimap tooltip).
function Events.Upcoming()
    local n = 0
    for _, ev in ipairs(Events.List()) do if not ev.cancelled then n = n + 1 end end
    return n
end

----------------------------------------------------------------------
-- Notifications: a new event, and "starting soon" for those who said yes
----------------------------------------------------------------------
local told = {}                     -- [key] = true once announced this session
local reminded = {}

-- Is this event for me? (no audience, or one of my characters has its tag)
function Events.ForMe(ev)
    if not ev.audience then return true end
    for _, t in ipairs(ns.Characters.AllTags()) do if t == ev.audience then return true end end
    return false
end

local function notify(text)
    if not Store.Settings().eventAlerts then return end
    ns.Print(text)
    if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
        pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo.RAID_WARNING)
    end
    if PlaySound and SOUNDKIT and SOUNDKIT.READY_CHECK then pcall(PlaySound, SOUNDKIT.READY_CHECK) end
end
Events._notify = notify

local function checkNew(initial)
    local now = Util.Now()
    for _, ev in ipairs(Events.List()) do
        if not told[ev.key] then
            told[ev.key] = true
            -- Only events posted while I am online, not the backlog at login.
            if not initial and not ev.mine and not ev.cancelled and ev.at + 3600 > now and Events.ForMe(ev) then
                notify(string.format(ns.L["%s posts: %s, %s. /nest to join."],
                    (ns.Players.CharInfo(ev.author) or {}).name or ev.author, ev.title, Events.When(ev.at)))
            end
        end
    end
end
Events._CheckNew = checkNew

local function checkSoon()
    local now = Util.Now()
    for _, ev in ipairs(Events.List()) do
        local rk = ev.key .. "@" .. ev.at
        if ev.myAnswer == "yes" and not ev.cancelled and not reminded[rk]
            and ev.at > now and ev.at - now <= Events.SOON then
            reminded[rk] = true
            notify(string.format(ns.L["Starting soon: %s, %s."], ev.title, Events.When(ev.at)))
        end
    end
end

-- "today 9:00 PM", "tomorrow 8:30 PM", "Fri Dec 12 9:00 PM", "now".
function Events.When(at, now)
    now = now or Util.Now()
    if at <= now and at > now - 3600 then return ns.L["now"] end
    if not date then return tostring(at) end
    local d, n = date("*t", at), date("*t", now)
    local hm = Util.Clock(at)
    if d.year == n.year and d.yday == n.yday then return ns.L["today"] .. " " .. hm end
    local t = date("*t", now + 86400)
    if d.year == t.year and d.yday == t.yday then return ns.L["tomorrow"] .. " " .. hm end
    return Util.Day(at, true) .. " " .. hm
end

-- A local time today/later as server seconds: dayOffset 0 = today, "9:00 PM" (or "21:00").
function Events.TimeAt(dayOffset, hhmm)
    local h, m = Util.ParseClock(hhmm)
    if not h or not (date and time) then return nil end
    local t = date("*t", Util.Now() + (dayOffset or 0) * 86400)
    t.hour, t.min, t.sec = h, m, 0
    return time(t)
end

----------------------------------------------------------------------
-- Export section "events"
----------------------------------------------------------------------
ns.Export.Section("events", function()
    local Json, list = ns.Json, ns.Json.Array()
    for _, ev in ipairs(Events.List()) do
        local function names(bucket)
            local out = Json.Array()
            for i, x in ipairs(bucket) do
                out[i] = { character = Util.Slug(x.key), role = x.role or Json.null, guest = x.guest == true }
            end
            return out
        end
        list[#list + 1] = { id = Util.Slug(ev.author) .. "#" .. ev.key:match("#(%d+)$"), kind = ev.kind,
            title = ev.title, starts_at = Json.Time(ev.at), duration_minutes = ev.duration or Json.null,
            note = ev.note or Json.null, size = ev.max or Json.null, posted_by = Util.Slug(ev.author),
            cancelled = ev.cancelled, going = names(ev.going), maybe = names(ev.maybe),
            weekly = ev.weekly, audience = ev.audience or Json.null, open_to_guests = ev.guests,
            instance = ev.instance or Json.null, soft_reserves = ev.reserves, hard_reserved = Json.Array({ unpack(ev.hr) }) }
    end
    return list
end)

function Events:OnEnable()
    local ready = false
    Bus.On("Replica.Changed", function(_, kind)
        if kind == "evt" or kind == "rsvp" or kind == "gst" then
            invalidate()
            if kind == "evt" and ready then ns.Coalesce("events.new", 1, function() checkNew(false) end) end
        end
    end)
    Bus.On("Guild.Changed", invalidate)
    Bus.On("Rules.Changed", invalidate)
    -- Linked characters decide whose answer is whose: rebuild quietly.
    Bus.On("Players.Changed", function() cache = nil end)
    -- The backlog seen at login is not "new"; after that, announce.
    ns.After(60, function()
        checkNew(true)
        ready = true
    end)
    ns.Ticker(30, function() pcall(checkSoon) end)
end
