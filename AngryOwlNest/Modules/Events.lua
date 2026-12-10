----------------------------------------------------------------------
-- Angry Owl Nest - Guild events (dungeons, farm runs, raids...)
--
-- Made to get a group together fast: post in two clicks, everyone online
-- with the add-on is told, join in one click.
--
--   "evt"   one record per author: the events they posted (at most 20 open).
--           Counted only if the author may post that kind (Rules.MayPost:
--           raids are for officers by default, the rest for everyone).
--   "rsvp"  one record per character: their answers { [eventKey] = {s, r} },
--           s = yes | maybe | no, r = tank | heal | dps.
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
Events.TITLE_MAX = 48
Events.NOTE_MAX = 120
Events.KEEP = 24 * 3600            -- an event stays listed this long after it starts
Events.SOON = 15 * 60              -- "starting soon" window for reminders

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
})
Events.SCHEMA = S.Obj({ u = STAMP, e = S.List(EVENT, 32) })     -- we write at most MAX_OPEN
local ANSWER = S.Obj({ s = S.Tag(), r = S.Opt(S.Tag()) })
Events.RSVP_SCHEMA = S.Obj({ u = STAMP, r = S.Map(S.Str(80, "^.+#%d+$"), ANSWER, 64) })

Replica.Kind("evt", { schema = Events.SCHEMA, max = 300 })
Replica.Kind("rsvp", { schema = Events.RSVP_SCHEMA, max = 800 })

local function isIn(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end

local cache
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
        if g.events.e[i].at + Events.KEEP < now then table.remove(g.events.e, i) end
    end
    bump(g.events)
    Replica.Publish("evt", g.events)
    invalidate()
end

----------------------------------------------------------------------
-- Posting
----------------------------------------------------------------------
-- Post an event. o = { kind, title, at, duration, note, max }.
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
    g.events.e[#g.events.e + 1] = { id = id, k = o.kind, t = title, at = math.floor(at),
        d = tonumber(o.duration) and math.floor(tonumber(o.duration)) or nil,
        n = note ~= "" and note or nil, max = tonumber(o.max) and math.floor(tonumber(o.max)) or nil }
    publishMine(g)
    local key = me .. "#" .. id
    Events.Answer(key, "yes", o.role)            -- the organiser comes
    return key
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

-- My answer to an event: status yes | maybe | no, role tank | heal | dps.
function Events.Answer(key, status, role)
    if type(key) ~= "string" or not key:find("^.+#%d+$") then return false end
    if not isIn(Events.STATUS, status) then return false end
    if role ~= nil and not isIn(Events.ROLES, role) then role = nil end
    local g = guildData()
    if not g then return false end
    g.rsvp.r[key] = { s = status, r = role }
    -- Forget answers to events that no longer exist.
    local live = cache and cache.byKey or Events.Build().byKey
    local n = 0
    for k in pairs(g.rsvp.r) do
        n = n + 1
        if k ~= key and not live[k] then g.rsvp.r[k] = nil end
    end
    bump(g.rsvp)
    Replica.Publish("rsvp", g.rsvp)
    invalidate()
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
                if ns.Rules.MayPost(kind, rec.a) and e.at + Events.KEEP >= now then
                    local ev = { key = author .. "#" .. e.id, author = rec.a, kind = kind, title = e.t, at = e.at,
                        duration = e.d, note = e.n, max = e.max, cancelled = e.x == true,
                        mine = author == me, going = {}, maybe = {}, no = {}, roles = { tank = 0, heal = 0, dps = 0 } }
                    list[#list + 1] = ev
                    byKey[ev.key] = ev
                end
            end
        end
    end
    -- Answers: each character's own record.
    for who, rec in Replica.Each("rsvp") do
        if Guild.IsMember(who) then
            for key, a in pairs(rec.d.r) do
                local ev = byKey[key]
                if ev and isIn(Events.STATUS, a.s) then
                    local role = isIn(Events.ROLES, a.r or "") and a.r or nil
                    local info = ns.Players.CharInfo(who)
                    local entry = { key = who, name = info.name, class = info.class, role = role, online = info.online }
                    local bucket = (a.s == "yes" and ev.going) or (a.s == "maybe" and ev.maybe) or ev.no
                    bucket[#bucket + 1] = entry
                    if a.s == "yes" and role then ev.roles[role] = ev.roles[role] + 1 end
                    if who == me then ev.myAnswer, ev.myRole = a.s, role end
                end
            end
        end
    end
    for _, ev in ipairs(list) do
        table.sort(ev.going, function(a, b) return a.name < b.name end)
        ev.started = ev.at <= now
        ev.full = ev.max and #ev.going >= ev.max or false
    end
    table.sort(list, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.key < b.key
    end)
    cache = { list = list, byKey = byKey }
    return cache
end

local function ensure() return cache or Events.Build() end
function Events.List() return ensure().list end
function Events.Get(key) return ensure().byKey[key] end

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
            if not initial and not ev.mine and not ev.cancelled and ev.at + 3600 > now then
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
        if ev.myAnswer == "yes" and not ev.cancelled and not reminded[ev.key]
            and ev.at > now and ev.at - now <= Events.SOON then
            reminded[ev.key] = true
            notify(string.format(ns.L["Starting soon: %s, %s."], ev.title, Events.When(ev.at)))
        end
    end
end

-- "today 21:00", "tomorrow 20:30", "Fri 12/12 21:00", "now".
function Events.When(at, now)
    now = now or Util.Now()
    if at <= now and at > now - 3600 then return ns.L["now"] end
    if not date then return tostring(at) end
    local d, n = date("*t", at), date("*t", now)
    local hm = date("%H:%M", at)
    if d.year == n.year and d.yday == n.yday then return ns.L["today"] .. " " .. hm end
    local t = date("*t", now + 86400)
    if d.year == t.year and d.yday == t.yday then return ns.L["tomorrow"] .. " " .. hm end
    local days = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
    return ns.L[days[d.wday]] .. " " .. date("%d/%m", at) .. " " .. hm
end

-- A local time today/later as server seconds: dayOffset 0 = today, "21:00".
function Events.TimeAt(dayOffset, hhmm)
    local h, m = tostring(hhmm or ""):match("^%s*(%d%d?)[:hH]?(%d?%d?)%s*$")
    h, m = tonumber(h), tonumber(m ~= "" and m or "0")
    if not h or h > 23 or not m or m > 59 or not (date and time) then return nil end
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
            for i, x in ipairs(bucket) do out[i] = { character = Util.Slug(x.key), role = x.role or Json.null } end
            return out
        end
        list[#list + 1] = { id = Util.Slug(ev.author) .. "#" .. ev.key:match("#(%d+)$"), kind = ev.kind,
            title = ev.title, starts_at = Json.Time(ev.at), duration_minutes = ev.duration or Json.null,
            note = ev.note or Json.null, size = ev.max or Json.null, posted_by = Util.Slug(ev.author),
            cancelled = ev.cancelled, going = names(ev.going), maybe = names(ev.maybe) }
    end
    return list
end)

function Events:OnEnable()
    local ready = false
    Bus.On("Replica.Changed", function(_, kind)
        if kind == "evt" or kind == "rsvp" then
            invalidate()
            if kind == "evt" and ready then ns.Coalesce("events.new", 1, function() checkNew(false) end) end
        end
    end)
    Bus.On("Guild.Changed", invalidate)
    Bus.On("Rules.Changed", invalidate)
    -- The backlog seen at login is not "new"; after that, announce.
    ns.After(60, function()
        checkNew(true)
        ready = true
    end)
    ns.Ticker(30, function() pcall(checkSoon) end)
end
