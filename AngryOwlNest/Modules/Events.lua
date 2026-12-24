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
-- server time (UTC seconds); the interface shows server time (Util.Date). Events more
-- than a day old are dropped when their author next publishes.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Events = ns:Module("Events", { deps = { "Replica", "Players", "Rules", "Export" } })
ns.Events = Events

Events.KINDS = { "dungeon", "farm", "raid", "pvp", "other" }
Events.STATUS = { "yes", "maybe", "no" }                -- as sent
-- As shown (D125, Kawa 2026-12-23): "bench" = I can fill in if someone is missing. Sent as a
-- Maybe with the mark `b`, so older versions show a Maybe instead of dropping the player.
Events.CHOICES = { "yes", "maybe", "bench", "no" }
function Events.Choice(a) return a and ((a.s == "maybe" and a.b) and "bench" or a.s) or nil end
-- Is this answer a sign-up (anything but Can't or no answer)?
function Events.Signed(choice) return choice == "yes" or choice == "maybe" or choice == "bench" end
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
    local span = Events.Span(e)
    if t + span < now then
        t = t + math.ceil((now - span - t) / Events.WEEK) * Events.WEEK
    end
    return t
end

-- How long an event stays listed after it starts (Kawa 2026-12-15: Monday's
-- raid still showed on Tuesday evening): its length (3 hours when not given)
-- plus 1 hour, never more than Events.KEEP. Then it is over for everyone.
Events.DEFAULT_LENGTH = 180
function Events.Span(e)
    local d = tonumber(e and (e.d or e.duration)) or Events.DEFAULT_LENGTH
    return math.min(Events.KEEP, (d + 60) * 60)
end

-- Is this event (at its occurrence `at`) over?
function Events.Over(e, at, now)
    return (at or e.at) + Events.Span(e) < (now or Util.Now())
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

-- Level requirement (Kawa 2026-12-16): the organiser sets the lowest level that
-- may sign up; lower characters can't answer Yes or Maybe.
Events.MAX_LEVEL = 60              -- WoW Forever's level cap
Events.LEVEL_STEPS = { 0, 10, 20, 30, 40, 50, 55, 60 }    -- the form's choices (0 = any level)
function Events.CleanLevel(v)
    v = tonumber(v)
    if not v then return nil end
    v = math.floor(v)
    if v < 2 or v > Events.MAX_LEVEL then return nil end    -- 1 or less = no requirement
    return v
end
-- Is this level under the event's requirement? Unknown levels pass (we can't tell).
function Events.TooLow(ev, level)
    local need = ev and (ev.minLevel or ev.lv)
    level = tonumber(level)
    return need ~= nil and level ~= nil and level < need
end

-- A raid over 2 days (Kawa 2026-12-23): one post makes two linked events,
-- Part 1 and Part 2, 1 to 6 days apart.
Events.PART_DAYS = 6
function Events.PartTitle(title, n)
    title = Util.CleanText(title or "", Events.TITLE_MAX):gsub("%s*%-%s*Part %d$", "")
    local tail = " - Part " .. n
    return Util.CleanText(title, Events.TITLE_MAX - #tail) .. tail
end
-- Is Part 2's start right for a Part 1 at `at`? (6 days + a few hours of clock change)
local function partOk(at, at2)
    at2 = tonumber(at2)
    return at2 ~= nil and at2 > at and at2 <= at + Events.PART_DAYS * 86400 + 7200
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
    eu = S.Opt(STAMP),                           -- last edited by the author (0.19.0 on)
    lv = S.Opt(S.Int(1, Events.MAX_LEVEL)),      -- lowest level that may sign up (0.29.0 on; older builds drop it)
    -- A raid over 2 days (D122, 0.43.0 on; older builds drop both and show two events,
    -- told apart by "Part 1" / "Part 2" in their titles):
    pr = S.Opt(S.Int(1, 2)),                     -- which part this is
    pk = S.Opt(STAMP),                           -- the id of the other part (same author)
    tm = S.Opt(STAMP),                           -- the team it is for (Modules/Teams.lua, 0.44.0 on; older builds
                                                 -- drop it and show an event for everyone)
})
-- An officer's edit of someone else's event (0.19.0 on; older builds drop it
-- and show the author's version). The newest edit wins, the author's or an officer's.
local EDIT = S.Obj({
    k = S.Str(80, "^[^#]+#%d+$"),                -- the event's key
    u = STAMP,                                   -- when edited
    t = S.Opt(S.Text(Events.TITLE_MAX)), at = S.Opt(STAMP), d = S.Opt(S.Int(0, 24 * 60)),
    n = S.Opt(S.Text(Events.NOTE_MAX)), max = S.Opt(S.Int(1, 40)), x = S.Opt(S.Bool()), w = S.Opt(S.Bool()),
    ins = S.Opt(S.Str(40, "^[%w':]+$")), sr = S.Opt(S.Int(0, 3)), hr = S.Opt(S.List(S.Int(1, 2 ^ 31 - 1), 48)),
    lk = S.Opt(STAMP), aud = S.Opt(S.Tag()), g = S.Opt(S.Bool()), lv = S.Opt(S.Int(1, Events.MAX_LEVEL)),
    tm = S.Opt(STAMP),
    clr = S.Opt(S.List(S.Tag(), 8)),             -- fields taken off (an optional field set back to none)
})
Events.EDIT_FIELDS = { "t", "at", "d", "n", "max", "x", "w", "ins", "sr", "hr", "lk", "aud", "g", "lv", "tm" }
Events.SCHEMA = S.Obj({ u = STAMP, e = S.List(EVENT, 32), ed = S.Opt(S.List(EDIT, 16)) })   -- we write at most MAX_OPEN
-- o: the occurrence answered (start time), for weekly events; older versions leave it out.
-- c: the character who comes, when the player signs up an alt (0.9.0-dev44 on; older
-- builds drop it and show the character who sent the record).
-- a: "every week" (Kawa 2026-12-15): a standing answer for all weeks of a weekly event,
-- until changed; one week can still be answered on its own ("<key>#<start>", below).
-- t: when this answer was given (0.42.0 on; older builds drop it, the record's time then stands
-- in for it), to compare it with an answer given on Discord (Modules/DiscordLink.lua).
-- b: a Maybe that means Bench (0.43.0 on; older builds drop it and show Maybe).
-- f, w: since when they are Going, when they took it back (0.47.0 on, Modules/EarlyBonus.lua; older
-- builds drop both: t then stands in for f).
local ANSWER = S.Obj({ s = S.Tag(), r = S.Opt(S.Tag()), o = S.Opt(STAMP), c = S.Opt(S.Str(64)), a = S.Opt(S.Bool()),
    t = S.Opt(STAMP), b = S.Opt(S.Bool()), f = S.Opt(STAMP), w = S.Opt(STAMP) })
Events.RSVP_SCHEMA = S.Obj({ u = STAMP, r = S.Map(S.Str(80, "^.+#%d+$"), ANSWER, 64) })

-- Friends of the guild: their answers, kept by the member they signed up through.
Events.GUESTS_MAX = 60             -- guests per member's record
Events.GUEST_ANSWERS = 8           -- events answered per guest
local GUEST_ANSWER = S.Obj({ s = S.Tag(), r = S.Opt(S.Tag()), o = S.Opt(STAMP), t = STAMP, b = S.Opt(S.Bool()),
    f = S.Opt(STAMP), w = S.Opt(STAMP),                        -- Going since, taken back at (0.47.0 on, as in ANSWER)
    c = S.Opt(S.Str(64)),                                      -- the friend's character who comes, when it is another one (0.47.0 on)
    sr = S.Opt(S.List(S.Int(1, 2 ^ 31 - 1), 4)),               -- the guest's soft reserves (D78, 0.13.0 on)
    so = S.Opt(S.List(S.Int(1, 2 ^ 31 - 1), 4)) })              -- the ones that are off spec
-- Events a friend of the guild posts (0.27.0 on, Kawa 2026-12-15): kept by the
-- member they came through, like their answers. Raids only for trusted friends
-- (Rules.FriendMayPost); soft reserves on, no hard reserves.
Events.GUEST_EVENTS = 3
Events.GUEST_EVENT = S.Obj({
    id = STAMP, k = S.Tag(), t = S.Text(Events.TITLE_MAX), at = STAMP,
    d = S.Opt(S.Int(0, 24 * 60)), n = S.Opt(S.Text(Events.NOTE_MAX)), max = S.Opt(S.Int(1, 40)),
    w = S.Opt(S.Bool()), x = S.Opt(S.Bool()),
    ins = S.Opt(S.Str(40, "^[%w':]+$")), sr = S.Opt(S.Int(0, 3)),
    lv = S.Opt(S.Int(1, Events.MAX_LEVEL)),      -- lowest level that may sign up (0.29.0 on)
    c = S.Opt(S.Str(64)),                        -- the friend's character who posted it, when it is another one (0.47.0 on)
    u = STAMP,                                   -- last change (the newest copy wins)
})
-- A friend's application to join the guild (Recruitment page of the friend panel).
Events.APPLY_MAX = 300
Events.GUEST_APPLY = S.Obj({ t = S.Text(Events.APPLY_MAX), u = STAMP })
Events.GUEST_AVAIL = S.Obj({ u = STAMP, tz = S.Int(-14 * 60, 14 * 60), g = S.Str(7 * 24, "^[012]+$") })
Events.GUEST_SCHEMA = S.Obj({ u = STAMP, r = S.Map(S.Str(64), S.Obj({
    n = S.Text(48),                                          -- the guest's name, as the game writes it
    c = S.Opt(S.Str(16, "^%u+$")),                           -- the guest's class (WARRIOR...), 0.9.0-dev95 on
    a = S.Map(S.Str(80, "^.+#%d+$"), GUEST_ANSWER, Events.GUEST_ANSWERS),
    -- Friends roster (D83, 0.16.0 on; older builds drop these): their own guild, level,
    -- the 2 specs they play (of their class's 3), when they last came by.
    g = S.Opt(S.Text(48)), l = S.Opt(S.Int(1, 100)), sp = S.Opt(S.List(S.Text(24), 3)), t = S.Opt(STAMP),
    -- 0.27.0 on (older builds drop these): the friend's own events and application.
    e = S.Opt(S.List(Events.GUEST_EVENT, Events.GUEST_EVENTS)),
    -- 0.32.0 on (Kawa 2026-12-17; older builds drop it): the friend's usual week
    -- (Modules/Availability.lua grid, server hours), counted in "Whole guild".
    v = S.Opt(Events.GUEST_AVAIL),
    ap = S.Opt(Events.GUEST_APPLY),
    -- 0.47.0 on (D134; older builds drop these): which characters are the same
    -- friend (a short account mark), and the main character they chose.
    i = S.Opt(S.Str(8, "^%w+$")), m = S.Opt(S.Str(64)),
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

-- Files wiped (Kawa 2026-12-19): my local list is new (u = 0) while the guild
-- may still hold my record. Take that copy back before anything is changed or
-- sent (Replica keeps a copy of my own record only when it came from me or an
-- officer vouched for it). Returns the table to use.
local function takeBackMine(t, kind, schema)
    if (t.u or 0) > 0 then return t end
    local me = ns.Transport.MyKey()
    local own = me and Replica.Get(kind, me)
    local d = own and type(own.d) == "table" and (own.d.u or 0) > 0 and Schema.Validate(schema, Util.Copy(own.d))
    return d or t
end

local function guildData()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    -- My events are per CHARACTER (bug 2026-12-15, "double events"): the guild
    -- table is account-wide, so every character of the account used to publish
    -- the same list under its own name and each event showed twice. Old
    -- account-wide list: given to the first character that loads this version.
    local me = ns.Transport.MyKey()
    g.evc = type(g.evc) == "table" and g.evc or {}
    if me and g.evc[me] == nil then
        -- Only a real old list is published again: an empty one (files wiped,
        -- Kawa 2026-12-19) would replace my events on every guildmate's client.
        if type(g.events) == "table" and type(g.events.e) == "table" and #g.events.e > 0 then
            Events._migrated = true      -- publish my own list once (see OnEnable)
        end
        g.evc[me] = g.events or { u = 0, e = {} }
        g.events = nil
    end
    local mine = me and g.evc[me]
    mine = (type(mine) == "table" and Schema.Validate(Events.SCHEMA, mine)) or { u = 0, e = {} }
    if not me then return nil end
    mine = takeBackMine(mine, "evt", Events.SCHEMA)
    g.evc[me] = mine
    g = setmetatable({ events = mine }, { __index = g, __newindex = g })
    g.rsvp = (type(g.rsvp) == "table" and Schema.Validate(Events.RSVP_SCHEMA, g.rsvp)) or { u = 0, r = {} }
    g.rsvp = takeBackMine(g.rsvp, "rsvp", Events.RSVP_SCHEMA)
    return g
end
Events._GuildData = guildData
-- A copy of my own record that an officer gives back after my files were
-- wiped: guildData takes it when my local list is still new.
for _, kind in ipairs({ "evt", "rsvp" }) do
    Replica.OnRestore(kind, function()
        guildData()
        if Events._Invalidate then Events._Invalidate() end
    end)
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
-- at2: a raid over 2 days, Part 2 starts then (the key returned is Part 1's).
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
    if o.at2 and not partOk(at, o.at2) then return nil, "Pick a time." end
    local g = guildData()
    if not g then return nil, "Not in a guild" end
    local open = 0
    for _, e in ipairs(g.events.e) do if not e.x and e.at + Events.KEEP >= now then open = open + 1 end end
    if open + (o.at2 and 1 or 0) >= Events.MAX_OPEN then return nil, "Too many open events: cancel one first." end
    local id = now
    for _, e in ipairs(g.events.e) do if e.id >= id then id = e.id + 1 end end
    local note = Util.CleanText(o.note or "", Events.NOTE_MAX)
    -- For a team: its players are the ones told, no tag on top.
    local team = ns.Teams.Get(o.team)
    local aud = not team and o.audience and isIn(ns.Characters.TAGS, o.audience) and o.audience or nil
    g.events.e[#g.events.e + 1] = { id = id, k = o.kind, t = title, at = math.floor(at),
        d = tonumber(o.duration) and math.floor(tonumber(o.duration)) or nil,
        n = note ~= "" and note or nil, max = tonumber(o.max) and math.floor(tonumber(o.max)) or nil,
        w = o.weekly and true or nil, aud = aud, g = o.guests ~= false, lv = Events.CleanLevel(o.minLevel),
        tm = team and team.id or nil }
    local posted = g.events.e[#g.events.e]
    Events._SetLoot(posted, o)
    if o.at2 then Events._Split(g, posted, o.at2) end
    publishMine(g)
    local key = me .. "#" .. id
    if ns.Firsts then ns.Firsts.Done("event") end
    return key
end

-- Make `e`, one of my events, the Part 1 of a raid over 2 days; adds Part 2 at `at2`.
function Events._Split(g, e, at2)
    local id = Util.Now()
    for _, x in ipairs(g.events.e) do if x.id >= id then id = x.id + 1 end end
    local e2 = Util.Copy(e)
    e2.id, e2.at, e2.eu, e2.lk, e2.x = id, math.floor(tonumber(at2)), nil, nil, nil
    e2.t, e.t = Events.PartTitle(e.t, 2), Events.PartTitle(e.t, 1)
    e2.pr, e2.pk, e.pr, e.pk = 2, e.id, 1, id
    g.events.e[#g.events.e + 1] = e2
    return e2
end

-- An event already posted becomes a raid over 2 days (its organiser only:
-- the new part goes in their own list). Answers already given stay on Part 1.
-- Returns Part 2's key, or nil and an error key.
function Events.AddPart(key, at2)
    local me, g, ev = ns.Transport.MyKey(), guildData(), Events.Get(key)
    if not (me and g and ev and ev.mine) then return nil, "Only the organiser can make it a 2-day raid." end
    if ev.part then return nil, "This raid already has 2 parts." end
    if not partOk(ev.at, at2) then return nil, "Pick a time." end
    local open, mine, now = 0, nil, Util.Now()
    for _, e in ipairs(g.events.e) do
        if not e.x and e.at + Events.KEEP >= now then open = open + 1 end
        if me .. "#" .. e.id == ev.key then mine = e end
    end
    if not mine then return nil, "This event is no longer listed." end
    if open >= Events.MAX_OPEN then return nil, "Too many open events: cancel one first." end
    local e2 = Events._Split(g, mine, at2 - (ev.at - mine.at))     -- weekly: from its first week
    mine.eu = math.max(now, (mine.eu or 0) + 1)
    publishMine(g)
    return me .. "#" .. e2.id
end

-- The other part of a raid over 2 days, for the same raid week: the event (or
-- that week of it), nil when there is none, or when it is over.
function Events.OtherPart(ev, at)
    local o = ev and ev.pair and Events.Get(ev.pair)
    if not o then return nil end
    if not (ev.weekly and o.weekly) then return o end
    local t = (at or ev.at) + (o.firstAt - ev.firstAt)
    if t < o.at then return nil end
    return Events.Week(o.key, t)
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

----------------------------------------------------------------------
-- Editing an event after posting (Kawa 2026-12-14): its author and every
-- officer. The author rewrites the event; an officer publishes an edit in
-- their own record ("ed"), and the newest change wins.
----------------------------------------------------------------------
-- An event with an officer's edit applied (when newer than the author's last change).
function Events._Edited(e, x)
    if not x or x.u <= (e.eu or e.id) then return e end
    local out = {}
    for k, v in pairs(e) do out[k] = v end
    for _, f in ipairs(Events.EDIT_FIELDS) do if x[f] ~= nil then out[f] = x[f] end end
    for _, f in ipairs(x.clr or {}) do out[f] = nil end
    out.eu = x.u
    return out
end

function Events.CanEdit(ev)
    if not ev then return false end
    if ev.mine then return true end
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

-- o: any of title, at, duration, note, max, weekly, cancelled, instance,
-- reserves, hr, lock (true/false), team (a team's id, false = everyone). Fields left out stay as they are.
-- The loot settings, the lock and the team of a raid over 2 days are the same for both parts.
-- Returns true, or false and an error key.
function Events.Edit(key, o)
    local ev = Events.Get(key)
    local other = Events.OtherPart(ev)
    local ok, err = Events._Edit(key, o)
    -- (A weekly raid: only when the other part's current week is the same one.)
    if ok and other and other.at == Events.Get(other.key).at then
        local same = { instance = o.instance, reserves = o.reserves, hr = o.hr, lock = o.lock, team = o.team }
        if next(same) ~= nil then Events._Edit(other.key, same) end
    end
    return ok, err
end
function Events._Edit(key, o)
    local me = ns.Transport.MyKey()
    local mine = me ~= nil and type(key) == "string" and key:sub(1, #me + 1) == me .. "#"
    local ev = Events.Get(key) or (mine and {} or nil)
    if not (mine or Events.CanEdit(ev)) then return false, "Only the organiser or an officer can change this event." end
    local g = guildData()
    if not g then return false, "Not in a guild" end
    local now = Util.Now()
    local x = {}
    local clr = {}
    if o.title ~= nil then
        local t = Util.CleanText(o.title, Events.TITLE_MAX)
        if t == "" then return false, "Give it a title." end
        x.t = t
    end
    if o.at ~= nil then
        local at = tonumber(o.at)
        if not at or at > now + 60 * 24 * 3600 then return false, "Pick a time." end
        x.at = math.floor(at)
    end
    if o.duration ~= nil then x.d = tonumber(o.duration) and math.floor(tonumber(o.duration)) or nil end
    if o.note ~= nil then
        local n = Util.CleanText(o.note, Events.NOTE_MAX)
        if n ~= "" then x.n = n else clr[#clr + 1] = "n" end
    end
    if o.max ~= nil then
        local m = tonumber(o.max)
        if m and m >= 1 then x.max = math.min(40, math.floor(m)) else clr[#clr + 1] = "max" end
    end
    if o.weekly ~= nil then x.w = o.weekly and true or false end
    if o.cancelled ~= nil then x.x = o.cancelled and true or false end
    if o.guests ~= nil then x.g = o.guests and true or false end
    if o.minLevel ~= nil then
        local lv = Events.CleanLevel(o.minLevel)
        if lv then x.lv = lv else clr[#clr + 1] = "lv" end
    end
    if o.audience ~= nil then
        if o.audience and isIn(ns.Characters.TAGS, o.audience) then x.aud = o.audience else clr[#clr + 1] = "aud" end
    end
    if o.team ~= nil then
        local team = o.team and ns.Teams.Get(o.team)
        if team then x.tm = team.id else clr[#clr + 1] = "tm" end
    end
    if o.instance ~= nil or o.reserves ~= nil or o.hr ~= nil then
        local loot = {}
        Events._SetLoot(loot, { instance = o.instance == nil and ev.instance or o.instance or nil,
            reserves = o.reserves == nil and ev.reserves or o.reserves, hr = o.hr == nil and ev.hr or o.hr or {} })
        x.ins, x.sr, x.hr = loot.ins, loot.sr or 0, loot.hr or {}
        if not loot.ins then clr[#clr + 1] = "ins" end
    end
    if o.lock ~= nil then
        if o.lock and ev.at then x.lk = ev.at elseif not o.lock then clr[#clr + 1] = "lk" end
    end
    if mine then
        for i, e0 in ipairs(g.events.e) do
            if me .. "#" .. e0.id == key then
                -- An officer's newer edit is kept: it becomes part of my event.
                local e = Events._Edited(e0, ensure().edits[key])
                g.events.e[i] = e
                for _, f in ipairs(Events.EDIT_FIELDS) do if x[f] ~= nil then e[f] = x[f] end end
                for _, f in ipairs(clr) do e[f] = nil end
                if e.x == false then e.x = nil end
                if e.w == false then e.w = nil end
                if e.sr == 0 then e.sr = nil end
                if e.hr and #e.hr == 0 then e.hr = nil end
                e.eu = now
                publishMine(g)
                return true
            end
        end
        return false, "This event is no longer listed."
    end
    -- An officer's edit: kept with the earlier ones for the same event (newest values win).
    local ed = g.events.ed or {}
    local old
    for i = #ed, 1, -1 do
        if ed[i].k == key then old = ed[i]; table.remove(ed, i) end
    end
    local merged = { k = key, u = math.max(now, (old and old.u or 0) + 1) }
    for _, f in ipairs(Events.EDIT_FIELDS) do
        if x[f] ~= nil then merged[f] = x[f] elseif old and old[f] ~= nil then merged[f] = old[f] end
    end
    local gone = {}
    for _, f in ipairs(clr) do gone[f] = true; merged[f] = nil end
    for _, f in ipairs(old and old.clr or {}) do if x[f] == nil then gone[f] = true end end
    local list = {}
    for f in pairs(gone) do list[#list + 1] = f end
    table.sort(list)
    merged.clr = #list > 0 and list or nil
    ed[#ed + 1] = merged
    -- Keep edits of events still listed, at most 16.
    for i = #ed, 1, -1 do if not Events.Get(ed[i].k) then table.remove(ed, i) end end
    while #ed > 16 do table.remove(ed, 1) end
    g.events.ed = #ed > 0 and ed or nil
    publishMine(g)
    return true
end

-- Lock (or unlock) the reserves of an event's current occurrence.
function Events.SetLock(key, on)
    return Events.Edit(key, { lock = on and true or false })
end

function Events.Cancel(key, cancelled)
    return Events.Edit(key, { cancelled = cancelled ~= false })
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

-- The level of one of my characters (the game's own for the one I play).
function Events.CharLevel(key)
    local me = ns.Characters.Me()
    if me and key == me.key and UnitLevel then
        local lv = UnitLevel("player")
        if type(lv) == "number" and Util.Readable(lv) then return lv end
    end
    for _, c in ipairs(Events.MyChars()) do if c.key == key then return c.level end end
    return nil
end

local function isMyChar(key)
    for _, c in ipairs(Events.MyChars()) do if c.key == key then return true end end
    return false
end

-- Weekly events, one answer per week (Kawa 2026-12-15: signing up once must
-- not sign you up for every week). Where an answer is kept in my record:
--   r[key]           this week's answer (o = its start), as older versions read it;
--                    with a = true it stands for every week ("Every week" ticked)
--   r[key .. "#" .. at]  one week's own answer (a later week, or a week that
--                    differs from my standing "every week" answer)
local function weekKey(key, at) return key .. "#" .. math.floor(at) end
local function splitWeek(k)
    local base, at = k:match("^(.+#%d+)#(%d+)$")
    return base, tonumber(at)
end
Events._WeekKey, Events._SplitWeek = weekKey, splitWeek

-- The answer that counts for one week of an event, from a record's answers.
-- `r` keyed by the event's own key (see Build: copies are mapped first).
local function answerFor(r, ev, at, cur)
    cur = cur or ev.at                -- the current week's start (ev may be a later week's copy)
    at = at or cur
    if ev.weekly then
        local own = r[weekKey(ev.key, at)]
        if own then return own end
        local base = r[ev.key]
        if not base then return nil end
        if base.a then return base end                    -- every week
        if base.o and base.o ~= at then return nil end    -- another week's answer
        if not base.o and at ~= cur then return nil end   -- an older version: this week only
        return base
    end
    return r[ev.key]
end
Events._AnswerFor = answerFor

-- Early sign-up (D138): a new answer `a` follows an earlier one (its status, its f and w).
-- Still Going keeps the first day; taken back is remembered; Going again starts over.
function Events.Follow(a, was, f, w, now)
    if a.s == "yes" then a.f, a.w = was == "yes" and f or now, nil
    elseif was == "yes" then a.f, a.w = f or nil, now
    else a.f, a.w = w and f or nil, w or nil end
    return a
end

-- My answer to an event: status yes | maybe | bench | no, role tank | heal | dps,
-- char = which of my characters comes (default: the one I am playing).
-- at = which week of a weekly event (default: this week). every = true:
-- the same answer for every week from now on; false: stop that.
function Events.Answer(key, status, role, char, at, every)
    if type(key) ~= "string" or not key:find("^.+#%d+$") then return false end
    if not isIn(Events.CHOICES, status) then return false end
    if role ~= nil and not isIn(Events.ROLES, role) then role = nil end
    local g = guildData()
    if not g then return false end
    local me = ns.Characters.Me()
    if not (char and isMyChar(char)) then char = me and me.key or nil end
    local ev = Events.Get(key)
    if ev then key = ev.key end
    if ev and status ~= "no" and Events.TooLow(ev, Events.CharLevel(char)) then
        return false, string.format("Level %d at least for this event.", ev.minLevel)
    end
    local bench = status == "bench" or nil
    if bench then status = "maybe" end
    local r = g.rsvp.r
    for _, a in pairs(r) do a.t = a.t or g.rsvp.u end       -- from an older version
    local was = ev and Events.Week(key, at) or {}
    local before, wasS, wasF, wasW = was.myAt, was.myAnswer, was.myFrom, was.myOut
    if ev and ev.weekly then
        local cur = ev.at
        if not at or at < cur then at = cur end
        local base = r[key]
        if every == true then
            -- Every week: one standing answer; the weeks' own answers go.
            r[key] = { s = status, b = bench, r = role, o = cur, c = char, a = true }
            for k in pairs(r) do
                local b2 = splitWeek(k)
                if b2 == key then r[k] = nil end
            end
        elseif every == false and base and base.a then
            base.a = nil                                       -- this week's answer stays
            base.o = cur
            -- (This week's too: before 0.47.0, unticking Every week lost the new answer.)
            if at ~= cur then r[weekKey(key, at)] = { s = status, b = bench, r = role, o = at, c = char }
            else r[key] = { s = status, b = bench, r = role, o = cur, c = char } end
        elseif at == cur and not (base and base.a) then
            r[key] = { s = status, b = bench, r = role, o = cur, c = char }
            r[weekKey(key, cur)] = nil
        else
            r[weekKey(key, at)] = { s = status, b = bench, r = role, o = at, c = char }
        end
    else
        r[key] = { s = status, b = bench, r = role, o = nil, c = char }
    end
    -- The one just given: newer than what it replaces, even from a Discord clock slightly ahead.
    for _, a in pairs(r) do
        if not a.t then
            a.t = math.max(Util.Now(), (before or 0) + 1)
            Events.Follow(a, wasS, wasF, wasW, Util.Now())
        end
    end
    -- Forget answers to events that are gone, and weeks that are over.
    local n = 0
    for k in pairs(r) do
        local b2, wat = splitWeek(k)
        local e2 = Events.Get(b2 or k)
        local justSet = k == key or (b2 == key)
        if (not e2 and not justSet) or (e2 and wat and wat < e2.at) then r[k] = nil else n = n + 1 end
    end
    if n > 60 then           -- the record holds 64: drop the furthest weeks
        local weeks = {}
        for k in pairs(r) do local _, wat = splitWeek(k); if wat then weeks[#weeks + 1] = { k = k, at = wat } end end
        table.sort(weeks, function(x, y) return x.at > y.at end)
        for i = 1, math.min(#weeks, n - 60) do r[weeks[i].k] = nil end
    end
    bump(g.rsvp)
    Replica.Publish("rsvp", g.rsvp)
    invalidate()
    if ev and not ev.mine and status ~= "no" and ns.Firsts then ns.Firsts.Done("join") end
    return true
end

-- The same answer for both parts of a raid over 2 days (one part when the
-- other is over or cancelled). Arguments as Answer.
function Events.AnswerBoth(key, status, role, char, at, every)
    local ev = Events.Get(key)
    local other = Events.OtherPart(ev, at)
    local ok, err = Events.Answer(key, status, role, char, at, every)
    if ok and other and not other.cancelled then
        return Events.Answer(other.key, status, role, char, other.at, every)
    end
    return ok, err
end

-- Do I answer every week of this weekly event?
function Events.EveryWeek(key)
    local g = guildData()
    local ev = Events.Get(key)
    local base = g and ev and g.rsvp.r[ev.key]
    return base ~= nil and base.a == true
end

----------------------------------------------------------------------
-- The guild's calendar
----------------------------------------------------------------------
function Events.Build()
    local now = Util.Now()
    local list, byKey = {}, {}
    local me = ns.Transport.MyKey()
    -- Officers' edits of other people's events: the newest per event.
    local edits = {}
    for _, rec in Replica.Each("evt") do
        if rec.c and Guild.IsOfficer(rec.a) then        -- confirmed copies only (forgery guard)
            for _, x in ipairs(rec.d.ed or {}) do
                if not edits[x.k] or x.u > edits[x.k].u then edits[x.k] = x end
            end
        end
    end
    local function playerOf(key)
        local p = ns.Players.OfChar(key)
        return p and p.id or key
    end
    -- One event posted once, even when several characters of the same player
    -- published it (bug 2026-12-15: the account-wide list went out under each
    -- character's name). Same player + same id = the same event: the newest
    -- record keeps it, answers to the other copy count for it (alias).
    local owner, alias = {}, {}
    for author, rec in Replica.Each("evt") do
        if Guild.IsMember(rec.a) then
            local pid = playerOf(author)
            for _, e0 in ipairs(rec.d.e) do
                local k = pid .. "#" .. e0.id
                local o = owner[k]
                if not o or rec.r > o.r or (rec.r == o.r and author < o.author) then owner[k] = { author = author, r = rec.r } end
            end
        end
    end
    for author, rec in Replica.Each("evt") do
        if Guild.IsMember(rec.a) then
            local pid = playerOf(author)
            for _, e0 in ipairs(rec.d.e) do
                local o = owner[pid .. "#" .. e0.id]
                if o.author ~= author then alias[author .. "#" .. e0.id] = o.author .. "#" .. e0.id end
            end
        end
    end
    Events._alias = alias
    for author, rec in Replica.Each("evt") do
        if Guild.IsMember(rec.a) then
            local pid = playerOf(author)
            for _, e0 in ipairs(rec.d.e) do
              if owner[pid .. "#" .. e0.id].author == author then
                local e = Events._Edited(e0, edits[author .. "#" .. e0.id])
                local kind = isIn(Events.KINDS, e.k) and e.k or "other"
                local at = Events.Occurrence(e, now)
                if ns.Rules.MayPost(kind, rec.a) and not Events.Over(e, at, now) then
                    local ev = { key = author .. "#" .. e.id, author = rec.a, kind = kind, title = e.t, at = at,
                        weekly = e.w == true, audience = e.aud, firstAt = e.at, guests = e.g ~= false,
                        duration = e.d, note = e.n, max = e.max, cancelled = e.x == true,
                        instance = e.ins, reserves = e.sr or 0, hr = e.hr or {}, srPlus = e.srp == true,
                        locked = e.lk ~= nil and e.lk == at, minLevel = e.lv, teamId = e.tm,
                        part = e.pk and e.pr or nil, pair = e.pr and e.pk and (author .. "#" .. e.pk) or nil,
                        updated = e.eu or e.id, mine = author == me, going = {}, maybe = {}, no = {}, roles = { tank = 0, heal = 0, dps = 0 } }
                    list[#list + 1] = ev
                    byKey[ev.key] = ev
                end
              end
            end
        end
    end
    -- Events posted by friends of the guild (0.27.0): per friend and id, the
    -- newest copy among the members' records. Raids only from trusted friends.
    -- A friend's alts all send the friend's events: each counts once, under
    -- the character who posted it (D134).
    local gevents = {}
    local friendOf = ns.Guests and ns.Guests.Groups() or {}
    for who, rec in Replica.Each("gst") do
        if Guild.IsMember(who) then
            for gk, gr in pairs(rec.d.r) do
                for _, e0 in ipairs(gr.e or {}) do
                    local poster, name = gk, gr.n
                    if e0.c and friendOf[gk] and friendOf[e0.c] == friendOf[gk] then
                        poster, name = e0.c, friendOf[gk].by[e0.c].name
                    end
                    local k = poster .. "#" .. e0.id
                    if not gevents[k] or e0.u > gevents[k].e.u then gevents[k] = { gk = poster, n = name, e = e0 } end
                end
            end
        end
    end
    for k, x in pairs(gevents) do
        local e0 = {}
        for f, v in pairs(x.e) do e0[f] = v end
        e0.eu = x.e.u                             -- the friend's own last change
        local e = Events._Edited(e0, edits[k])
        local kind = isIn(Events.KINDS, e.k) and e.k or "other"
        local at = Events.Occurrence(e, now)
        if ns.Rules.FriendMayPost(kind, x.gk) and not Events.Over(e, at, now) then
            local ev = { key = k, author = x.gk, authorName = Util.DisplayName(x.n) or x.n, byFriend = true,
                kind = kind, title = e.t, at = at, weekly = e.w == true, firstAt = e.at, guests = true,
                duration = e.d, note = e.n, max = e.max, cancelled = e.x == true,
                instance = e.ins, reserves = e.sr or 0, hr = {}, srPlus = false,
                locked = e.lk ~= nil and e.lk == at, minLevel = e.lv, teamId = e.tm,
                updated = e.eu, mine = false, going = {}, maybe = {}, no = {}, roles = { tank = 0, heal = 0, dps = 0 } }
            list[#list + 1] = ev
            byKey[ev.key] = ev
        end
    end
    -- Events made on Discord (0.42.0, D121). Officers edit and cancel them like any other.
    local dscEvents, dscAnswers = {}, {}
    if ns.DiscordLink then dscEvents, dscAnswers = ns.DiscordLink.Changes() end
    for id, x in pairs(dscEvents) do
        local e = Events._Edited({ k = x.k, t = x.t, at = x.at, d = x.d, max = x.max, lv = x.lv, w = x.w, x = x.x, eu = x.u }, edits[id])
        local kind = isIn(Events.KINDS, e.k) and e.k or "other"
        local at = Events.Occurrence(e, now)
        if not Events.Over(e, at, now) then
            local ev = { key = id, author = "discord", authorName = "Discord", fromDiscord = true,
                kind = kind, title = e.t, at = at, weekly = e.w == true, audience = e.aud, firstAt = e.at, guests = e.g ~= false,
                duration = e.d, note = e.n, max = e.max, cancelled = e.x == true,
                instance = e.ins, reserves = e.sr or 0, hr = e.hr or {}, srPlus = false,
                locked = e.lk ~= nil and e.lk == at, minLevel = e.lv, teamId = e.tm,
                updated = e.eu, mine = false, going = {}, maybe = {}, no = {}, roles = { tank = 0, heal = 0, dps = 0 } }
            list[#list + 1] = ev
            byKey[ev.key] = ev
        end
    end
    -- The name both sides use for an event: "ana-costa#1766400000".
    local bySlug = {}
    local function slugOf(key)
        local author, id = key:match("^(.+)#(%d+)$")
        return Util.Slug(author) .. "#" .. id
    end
    for _, ev in ipairs(list) do ev.slug = slugOf(ev.key); bySlug[ev.slug] = ev end
    for copy, key in pairs(alias) do bySlug[slugOf(copy)] = bySlug[slugOf(copy)] or byKey[key] end
    local dscFor = {}
    for id, answers in pairs(dscAnswers) do
        local ev = bySlug[id]
        if ev then
            dscFor[ev.key] = dscFor[ev.key] or {}
            for _, a in ipairs(answers) do table.insert(dscFor[ev.key], a) end
        end
    end
    -- Answers. A player's characters share one list of answers (the account's
    -- database), so several records may answer the same event: per event and
    -- player, the newest record wins. The character who comes (c) counts only
    -- when it is one of the sender's own linked characters.
    local myPlayer = me and playerOf(me) or nil
    -- Each record's answers keyed by the event's own key (a copy's key maps to it).
    local recs = {}
    for who, rec in Replica.Each("rsvp") do
        if Guild.IsMember(who) then
            local rr = {}
            for k0, a in pairs(rec.d.r) do
                local base, wat = splitWeek(k0)
                local k = alias[base or k0] or base or k0
                if isIn(Events.STATUS, a.s) then rr[wat and weekKey(k, wat) or k] = a end
            end
            recs[#recs + 1] = { who = who, pid = playerOf(who), r = rec.r, rr = rr }
        end
    end
    -- Friends of the guild: their answers kept in members' records.
    local guestRecs = {}
    for who, rec in Replica.Each("gst") do
        if Guild.IsMember(who) then
            for gk, gr in pairs(rec.d.r) do
                if not Guild.IsMember(gk) and not ns.Rules.Revoked(gk) then     -- revoked friends: dropped (D84)
                    guestRecs[#guestRecs + 1] = { gk = gk, gr = gr }
                end
            end
        end
    end
    -- Fill going / maybe / no of one week of an event.
    local function fillAnswers(ev, at)
        local cur = byKey[ev.key] and byKey[ev.key].at or ev.at
        local best = {}
        for _, x in ipairs(recs) do
            local a = answerFor(x.rr, ev, at, cur)
            if a then
                local b = best[x.pid]
                if not b or x.r > b.r then best[x.pid] = { r = x.r, who = x.who, a = a } end
            end
        end
        -- Answers given on Discord: a player's newest one counts, whichever side it comes from.
        local guests = {}
        for _, x in ipairs(dscFor[ev.key] or {}) do
            if not ev.weekly or x.at == at then
                local char, main = x.c:gsub("-", " "), x.p and x.p:gsub("-", " ")
                local member = (Guild.IsMember(char) and char) or (main and Guild.IsMember(main) and main)
                local a = { s = x.s, r = x.r, t = x.u }
                if member then
                    local pid = playerOf(member)
                    local b = best[pid]
                    if not b or x.u > (b.a.t or b.r) then
                        if b then Events.Follow(a, b.a.s, b.a.f or b.a.t or b.r, b.a.w, x.u) end
                        best[pid] = { r = x.u, who = char, a = a, d = x }
                    end
                elseif not ns.Rules.Revoked(char) and (not guests[char] or x.u > guests[char].a.t) then
                    guests[char] = { a = a, d = x }
                end
            end
        end
        for pid, b in pairs(best) do
            local a, char = b.a, b.who
            if a.c and a.c ~= b.who and playerOf(a.c) == pid and Guild.IsMember(a.c) then char = a.c end
            local role = isIn(Events.ROLES, a.r or "") and a.r or nil
            local info = ns.Players.CharInfo(char)
            local entry = { key = char, name = info.name or Events._NameOf(char), class = info.class or (b.d and b.d.k), level = info.level,
                role = role, online = info.online, player = pid, t = a.t or b.r, discord = b.d ~= nil,
                from = a.f or (a.s == "yes" and (a.t or b.r)) or nil, out = a.s ~= "yes" and a.w or nil }
            -- Under the event's level (an older version let them sign up): listed with the no's.
            local low = Events.TooLow(ev, info.level)
            if low then entry.low, entry.from, entry.out = true, nil, nil end
            local bucket = (not low and a.s == "yes" and ev.going) or (not low and a.s == "maybe" and ev.maybe) or ev.no
            if low then a = { s = "no", r = a.r, a = a.a } end
            entry.bench = Events.Choice(a) == "bench" or nil
            bucket[#bucket + 1] = entry
            if a.s == "yes" and role then ev.roles[role] = ev.roles[role] + 1 end
            if pid == myPlayer then ev.myAnswer, ev.myRole, ev.myChar, ev.myEvery, ev.myAt = Events.Choice(a), role, char, a.a == true, entry.t
                ev.myFrom, ev.myOut = entry.from or false, entry.out or false end
        end
        -- Friends: per guest, the newest answer among the members' records.
        if ev.guests then
            local gb = {}
            for _, x in ipairs(guestRecs) do
                for key0, a in pairs(x.gr.a) do
                    if (alias[key0] or key0) == ev.key and isIn(Events.STATUS, a.s)
                        and (not ev.weekly or not a.o or a.o == at) and (a.o or at == cur) then
                        local b = gb[x.gk]
                        if (not b or a.t > b.a.t or (a.t == b.a.t and a.f and not b.a.f))
                            and not (guests[x.gk] and guests[x.gk].a.t > a.t) then gb[x.gk] = { n = x.gr.n, c = x.gr.c, l = x.gr.l, a = a } end
                    end
                end
            end
            for char, x in pairs(guests) do
                if not gb[char] then gb[char] = { n = Events._NameOf(char), c = x.d.k, a = x.a, d = true } end
            end
            -- One line per friend, whatever the number of their characters (D134).
            if ns.Guests then gb = ns.Guests.OnePerFriend(gb, friendOf) end
            for gk, b in pairs(gb) do
                local role = isIn(Events.ROLES, b.a.r or "") and b.a.r or nil
                local entry = { key = gk, name = Util.DisplayName(b.n) or gk, class = b.c, role = role, guest = true,
                    level = b.l, whisper = (b.n:gsub(" ", "-")), player = "guest:" .. gk, t = b.a.t, discord = b.d, chars = b.chars,
                    from = b.a.f or (b.a.s == "yes" and b.a.t) or nil, out = b.a.s ~= "yes" and b.a.w or nil }
                local low = Events.TooLow(ev, b.l)
                if low then entry.low, entry.from, entry.out = true, nil, nil end
                entry.bench = (not low and Events.Choice(b.a) == "bench") or nil
                local bucket = (not low and b.a.s == "yes" and ev.going) or (not low and b.a.s == "maybe" and ev.maybe) or ev.no
                bucket[#bucket + 1] = entry
                if not low and b.a.s == "yes" and role then ev.roles[role] = ev.roles[role] + 1 end
            end
        end
        -- Who comes among them, once the leader has picked (Modules/Picks.lua, D124).
        -- (false, not nil: a later week's copy must not show this week's.)
        ev.picks = ns.Picks and ns.Picks.For(ev, at) or false
        ev.picked, ev.myPick = 0, false
        if ev.picks then
            for _, bucket in ipairs({ ev.going, ev.maybe }) do
                for _, x in ipairs(bucket) do
                    x.picked = ns.Picks.Has(ev.picks, x.player, x.chars)
                    if x.picked then ev.picked = ev.picked + 1 end
                    if x.player == myPlayer then ev.myPick = x.picked and "in" or "res" end
                end
            end
        end
        ns.Teams.Seat(ev, myPlayer)
        -- By name; those picked (or with a seat of the event's team) first, then the team, the bench last.
        local TEAM = { main = 1, res = 2 }
        local function byName(x, y)
            if (x.picked or false) ~= (y.picked or false) then return x.picked == true end
            if (x.seat or false) ~= (y.seat or false) then return x.seat == true end
            if x.team ~= y.team then return (TEAM[x.team] or 3) < (TEAM[y.team] or 3) end
            if (x.bench or false) ~= (y.bench or false) then return y.bench == true end
            return x.name < y.name
        end
        table.sort(ev.going, byName)
        table.sort(ev.maybe, byName)
        ev.full = ev.max and #ev.going >= ev.max or false
    end
    for _, ev in ipairs(list) do fillAnswers(ev, ev.at) end
    Events._fillAnswers = fillAnswers
    table.sort(list, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.key < b.key
    end)
    cache = { list = list, byKey = byKey, bySlug = bySlug, at = now, edits = edits, weeks = {} }
    return cache
end

-- Rebuilt when data changes, and at least every minute: which occurrence of a
-- weekly event to show, and which events are over, depend on the clock.
ensure = function()
    if cache and Util.Now() - cache.at < 60 then return cache end
    return Events.Build()
end
function Events.List() return ensure().list end
-- One week of a weekly event (a later week): a copy with that week's start
-- and its own sign-ups. The current week (or any other event): the event.
function Events.Week(key, at)
    local ev = Events.Get(key)
    if not ev or not ev.weekly or not at or at <= ev.at then return ev end
    if (at - ev.at) % Events.WEEK ~= 0 then return ev end
    local c = ensure()
    local id = ev.key .. "#" .. at
    local w = c.weeks[id]
    if w then return w end
    w = setmetatable({ at = at, later = true, going = {}, maybe = {}, no = {}, roles = { tank = 0, heal = 0, dps = 0 },
        myAnswer = false, myRole = false, myChar = false, myEvery = false, myFrom = false, myOut = false, locked = false }, { __index = ev })
    if Events._fillAnswers then Events._fillAnswers(w, at) end
    -- (my* stay false, not nil, when I did not answer that week: nil would show this week's.)
    c.weeks[id] = w
    return w
end

function Events.Get(key)
    local c = ensure()
    return c.byKey[key] or (Events._alias and Events._alias[key] and c.byKey[Events._alias[key]]) or nil
end

-- An event by the name both the game and Discord use ("ana-costa#1766400000").
function Events.BySlug(slug) return ensure().bySlug[slug] end

-- "ana costa" -> "Ana Costa", for a player we only know by key.
function Events._NameOf(key)
    return (key:gsub("^%l", string.upper):gsub(" %l", string.upper))
end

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

-- Is this event for me? (for a team: one of my characters is in it; else no
-- audience, or one of my characters has its tag)
function Events.ForMe(ev)
    if ev.team then return ns.Teams.MyChar(ev.team) ~= nil end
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
            -- A raid over 2 days is told once, by its Part 1.
            if not initial and not (ev.part == 2 and Events.Get(ev.pair)) and not ev.mine and not ev.cancelled and ev.at + 3600 > now and Events.ForMe(ev) then
                notify(string.format(ns.L["%s posts: %s, %s. /nest to join."],
                    ev.authorName or (ns.Players.CharInfo(ev.author) or {}).name or ev.author, ev.title, Events.WhenServer(ev.at)))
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
            notify(string.format(ns.L["Starting soon: %s, %s."], ev.title, Events.WhenServer(ev.at)))
        end
    end
end

-- "today 9:00 PM", "tomorrow 8:30 PM", "Fri Dec 12 9:00 PM", "now".
function Events.When(at, now)
    now = now or Util.Now()
    if at <= now and at > now - 3600 then return ns.L["now"] end
    if not date then return tostring(at) end
    local d, n = Util.Date(at), Util.Date(now)
    local hm = Util.Clock(at)
    if d.year == n.year and d.yday == n.yday then return ns.L["today"] .. " " .. hm end
    local t = Util.Date(now + 86400)
    if d.year == t.year and d.yday == t.yday then return ns.L["tomorrow"] .. " " .. hm end
    return Util.Day(at, true) .. " " .. hm
end

-- The same, saying which clock it is: "today 9:00 PM server time".
function Events.WhenServer(at, now)
    local text = Events.When(at, now)
    return text == ns.L["now"] and text or (text .. " " .. ns.L["server time"])
end

-- A server time today/later as seconds: dayOffset 0 = today, "9:00 PM" (or "21:00").
function Events.TimeAt(dayOffset, hhmm)
    local h, m = Util.ParseClock(hhmm)
    if not h or not date then return nil end
    local d = Util.Date(Util.Now())
    return Util.TimeOf({ year = d.year, month = d.month, day = d.day + (dayOffset or 0), hour = h, min = m })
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
                out[i] = { character = Util.Slug(x.key), role = x.role or Json.null, guest = x.guest == true,
                    bench = x.bench == true,
                    picked = x.picked == nil and Json.null or x.picked }
            end
            return out
        end
        list[#list + 1] = { id = Util.Slug(ev.author) .. "#" .. ev.key:match("#(%d+)$"), kind = ev.kind,
            title = ev.title, starts_at = Json.Time(ev.at), duration_minutes = ev.duration or Json.null,
            note = ev.note or Json.null, size = ev.max or Json.null, posted_by = Util.Slug(ev.author),
            cancelled = ev.cancelled, going = names(ev.going), maybe = names(ev.maybe),
            weekly = ev.weekly, audience = ev.audience or Json.null, team_id = ev.team and ev.team.id or Json.null, open_to_guests = ev.guests,
            instance = ev.instance or Json.null, soft_reserves = ev.reserves, hard_reserved = Json.Array({ unpack(ev.hr) }) }
    end
    return list
end)

function Events:OnEnable()
    local ready = false
    Bus.On("Replica.Changed", function(_, kind)
        if kind == "evt" or kind == "rsvp" or kind == "gst" or kind == "dsc" then
            invalidate()
            if (kind == "evt" or kind == "dsc") and ready then ns.Coalesce("events.new", 1, function() checkNew(false) end) end
        end
    end)
    Bus.On("Guild.Changed", invalidate)
    -- First login with per-character lists: send mine, so the copy this
    -- character published of the account's list goes away.
    Bus.On("Guild.Changed", function()
        if not Guild.InGuild() then return end
        local g = guildData()
        if g and Events._migrated then
            Events._migrated = nil
            ns.After(5, function() local g2 = guildData(); if g2 then publishMine(g2) end end)
        end
    end)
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
