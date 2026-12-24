----------------------------------------------------------------------
-- Angry Owl Nest - Friends of the guild (Kawa, 2026-12-11)
--
-- Players outside the guild (a pug for Onyxia) install the add-on and sign
-- up for the events the organiser opened to them, without Discord.
--
-- The guild channel never reaches them, so everything goes by add-on
-- whisper (works between any two players online; Forever has no realms):
--
--   "gq"   guest -> a member they know: "what is open?" + all their answers
--   "gev"  member -> guest: the guild's name, the events open to friends
--          with who signed up (name, class, role, maybe, friend: the same
--          list members see, nothing else about them), and a few more
--          members to ask next time
--   "ginv" member -> player: "come to our events" (right-click a player ›
--          Invite as friend of the guild). The player gets a card; one click
--          connects them. Nothing to type.
--
-- The member's add-on keeps the guest's answers in its own record "gst"
-- (Modules/Events.lua) and shares it with the guild like any record, so
-- every member sees the guest in the event's list. A guest is believed
-- only about themselves (the game names the sender), only for events open
-- to friends, and at most Events.GUEST_ANSWERS answers each.
--
-- Friends of the guild rules (D67): "gev" carries the officers' text for
-- friends (Charter.Friend) when the guest does not hold that version yet
-- ("gq" field fv). The guest accepts it once (again when it changes) before
-- the Friend panel shows the events or takes an answer.
--
-- Members do nothing: their add-on answers by itself. The guest clicks the
-- invitation card once (or types the inviter's name in the panel).
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Guests = ns:Module("Guests", { deps = { "Events", "Protocol", "EarlyBonus" } })
ns.Guests = Guests

Guests.CONTACTS_MAX = 6         -- members named in one answer (the message's limit)
Guests.KNOWN_MAX = 12           -- members a friend keeps to ask, newest first
Guests.EVENTS_MAX = 12          -- events sent to a guest
-- Waiting for an answer (D141). A long answer travels in parts, about one a
-- second after the first 9: 6,500 bytes need about 20 s. So a contact gets WAIT
-- seconds to start answering (HOST_GAP + a short queue), then all the time their
-- parts keep coming, ANSWER_MAX at most. A contact who is offline costs no wait.
Guests.WAIT = 20                -- seconds for the first part, once my question has left
Guests.PART_GAP = 10            -- seconds without a new part: the answer stopped
Guests.ANSWER_MAX = 60          -- seconds for one contact at most
Guests.ROUND_MAX = 120          -- after that long, no further contact is asked
Guests.REFRESH = 15 * 60        -- a guest asks again this often while online
Guests.HOST_GAP = 10            -- a member answers one guest at most this often
Guests.HOST_PER_MINUTE = 30     -- and all guests together at most this many times a minute
Guests.INVITE_GAP = 600         -- one invitation card per sender per 10 minutes
Guests.ROSTER_MAX = 60          -- people listed per event sent to a guest (going, then maybe)
Guests.SEND_BUDGET = 6500       -- bytes of encoded answer at most (a whisper message holds ~7.8 KB)

local S = Schema
local STAMP = S.Int(0, 2 ^ 40)
local EVENT_KEY = S.Str(80, "^.+#%d+$")
local CLASS = S.Str(16, "^%u+$")
local ITEM = S.Int(1, 2 ^ 31 - 1)
local ANSWER = S.Obj({ s = S.Tag(), r = S.Opt(S.Tag()), o = S.Opt(STAMP), t = STAMP, b = S.Opt(S.Bool()),   -- b: bench (D125)
    sr = S.Opt(S.List(ITEM, 4)),                      -- soft reserves (D78, 0.13.0 on)
    so = S.Opt(S.List(ITEM, 4)),                      -- the ones that are off spec
    f = S.Opt(STAMP), w = S.Opt(STAMP),               -- Going since, taken back at (0.47.0 on, D138)
    c = S.Opt(S.Str(64)) })                           -- my character who comes, when it is not the one asking (0.47.0 on)
Guests.INVITE_SCHEMA = S.Obj({ g = S.Text(48) })
Guests.QUERY_SCHEMA = S.Obj({
    a = S.Opt(S.Map(EVENT_KEY, ANSWER, 8)),
    c = S.Opt(CLASS),                                 -- the guest's class (0.9.0-dev95 on)
    fv = S.Opt(STAMP),                                -- version of the friends' rules I hold (D67)
    -- Friends roster (D83, 0.16.0 on): my own guild, my level, the 2 specs I play.
    gg = S.Opt(S.Text(48)), lv = S.Opt(S.Int(1, 100)), sp = S.Opt(S.List(S.Text(24), 3)),
    -- 0.27.0 on (Kawa 2026-12-15): the events I post, my application to join.
    e = S.Opt(S.List(ns.Events.GUEST_EVENT, ns.Events.GUEST_EVENTS)),
    ap = S.Opt(ns.Events.GUEST_APPLY),
    av = S.Opt(ns.Events.GUEST_AVAIL),                -- 0.32.0 on: my usual week
    -- 0.47.0 on (D134): the same short mark on all my characters, my main one.
    ac = S.Opt(S.Str(8, "^%w+$")), mn = S.Opt(S.Str(64)),
    jv = S.Opt(STAMP),                                -- 0.47.0 on (D137): version of the trial rules I hold
    lt = S.Opt(S.Bool()),                             -- 0.49.0 on (D141): I can read texts over Codec.STR_OLD bytes
})

-- The three specs of each class (talent trees); a friend picks the 2 they play.
Guests.SPECS = ns.Recruitment.SPECS
Guests.SPECS_MAX = 2
Guests.FRIEND_DAYS = 30         -- a friend stays on the members' roster this long after their last visit
Guests.EVENTS_SCHEMA = S.Obj({
    g = S.Text(48),                                   -- the guild's name
    h = S.List(S.Str(64), Guests.CONTACTS_MAX),       -- members to ask next time
    fc = S.Opt(S.Obj({ u = STAMP, t = S.Opt(S.Text(1800)) })),   -- the friends' rules, when the guest lacks them (D67)
    rv = S.Opt(S.Bool()),                             -- the officers revoked my access (D84)
    -- 0.27.0 on: I am a trusted friend (I may post raids); the guild's recruitment
    -- text (Officers > Announcements, the message named "Recruitment"); the
    -- version of my application the guild holds.
    tf = S.Opt(S.Bool()), ra = S.Opt(S.Text(255)), apu = S.Opt(STAMP),
    vr = S.Opt(S.Str(24, "^[%w%.%-]+$")),             -- 0.32.0 on: the answering member's add-on version
    dc = S.Opt(S.Str(100, "^https://[%w%.%-/_]+$")),   -- 0.32.0 on: the Discord link for friends
    -- 0.32.0 on (Kawa 2026-12-17): the whole guild's week, to plan events: players
    -- counted (n), then per hour (server time, Monday 0 AM first) how many are
    -- available (y) and available if needed (m), one base-36 digit each.
    av = S.Opt(S.Obj({ n = S.Int(0, 9999), y = S.Str(7 * 24, "^[0-9a-z]+$"), m = S.Str(7 * 24, "^[0-9a-z]+$") })),
    -- 0.40.0 on (Kawa 2026-12-21): the specs the guild recruits (Officers > Class
    -- recruitment): saved at, open specs ("WARRIOR1"...). Absent = never set.
    rc = S.Opt(S.Obj({ u = STAMP, o = ns.Recruitment.LIST })),
    eb = S.Opt(ns.EarlyBonus.FRIEND_SCHEMA),          -- 0.47.0 on (D138): the early sign-up bonus, while it is on for friends
    -- 0.47.0 on (D137): the rules shown before applying, when the officers changed them and the guest lacks them.
    jr = S.Opt(ns.Trial.TEXT),
    e = S.List(S.Obj({
        k = EVENT_KEY, kd = S.Tag(), t = S.Text(48), at = STAMP,
        d = S.Opt(S.Int(0, 24 * 60)), n = S.Opt(S.Text(120)), max = S.Opt(S.Int(1, 40)),
        w = S.Opt(S.Bool()), x = S.Opt(S.Bool()),
        by = S.Opt(S.Text(48)),                        -- who posted it
        y = S.Int(0, 99), m = S.Int(0, 99),            -- going, maybe
        -- Who signed up (0.9.0-dev95 on; older builds drop it and show the counts only).
        -- n name, c class, r role, m = maybe (else going), f = friend of the guild.
        p = S.Opt(S.List(S.Obj({ n = S.Text(48), c = S.Opt(CLASS), r = S.Opt(S.Tag()),
            m = S.Opt(S.Bool()), f = S.Opt(S.Bool()), k = S.Opt(S.Bool()), b = S.Opt(S.Bool()) }), 80)),     -- k picked, b bench (0.43.0 on)
        pn = S.Opt(S.Int(0, 80)),                     -- players picked by the leader (0.43.0 on; absent = not yet)
        me = S.Opt(S.Tag()),                          -- "in" / "res": am I picked (0.43.0 on)
        tn = S.Opt(S.Text(24)), ti = S.Opt(S.Bool()), -- for a team: its name, am I in it (0.44.0 on)
        -- Loot reserves (D78, 0.13.0 on): instance, soft reserves per player, hard-reserved items.
        ins = S.Opt(S.Str(40, "^[%w':]+$")), sr = S.Opt(S.Int(0, 3)), hr = S.Opt(S.List(ITEM, 48)),
        lk = S.Opt(S.Bool()),                         -- reserves locked (0.19.0 on)
        lv = S.Opt(S.Int(1, 100)),                    -- lowest level that may sign up (0.29.0 on)
    }), Guests.EVENTS_MAX),
})

local function isIn(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end
local contacts                  -- defined below

----------------------------------------------------------------------
-- Member side: answer guests, keep their answers
----------------------------------------------------------------------
local function myRecord()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    g.guests = (type(g.guests) == "table" and Schema.Validate(ns.Events.GUEST_SCHEMA, g.guests)) or { u = 0, r = {} }
    return g
end

Replica.OnRestore("gst", function(_, data)
    local g = myRecord()
    if g and Replica.TakeBack(g, "guests", data) then ns.Events._Invalidate() end
end)

-- Who signed up, as a guest sees it: the members' view without the rest
-- (no level, no online state, no absences, nobody who said no).
local function roster(ev)
    local out = {}
    local function add(bucket, maybe)
        for _, x in ipairs(bucket) do
            if #out >= Guests.ROSTER_MAX then return end
            local name = Util.CleanText(x.name or "", 48)
            if name and name ~= "" then
                out[#out + 1] = { n = name, c = type(x.class) == "string" and x.class:match("^%u+$") and #x.class <= 16 and x.class or nil,
                    r = isIn(ns.Events.ROLES, x.role or "") and x.role or nil, m = maybe or nil, f = x.guest or nil,
                    k = x.picked or nil, b = x.bench }
            end
        end
    end
    add(ev.going, false)
    add(ev.maybe, true)
    return out
end
Guests._Roster = roster

-- The events open to friends, as sent to a guest.
function Guests.OpenEvents(guestKey)
    local out = {}
    for _, ev in ipairs(ns.Events.List()) do
        if ev.guests and not ev.cancelled and #out < Guests.EVENTS_MAX then
            -- What the leader decided for this friend (D124).
            local pm
            for _, bucket in ipairs(ev.picks and guestKey and { ev.going, ev.maybe } or {}) do
                for _, x in ipairs(bucket) do
                    if x.guest and (x.key == guestKey or isIn(x.chars or {}, guestKey)) then pm = x.picked and "in" or "res" end
                end
            end
            out[#out + 1] = { k = ev.key, kd = ev.kind, t = ev.title, at = ev.at, d = ev.duration, n = ev.note,
                max = ev.max, w = ev.weekly or nil, x = ev.cancelled or nil,
                by = ev.authorName or (ns.Players.CharInfo(ev.author) or {}).name, y = math.min(99, #ev.going), m = math.min(99, #ev.maybe),
                p = roster(ev), pn = ev.picks and math.min(80, ev.picked) or nil, me = pm, ins = ev.instance, sr = ev.reserves > 0 and ev.reserves or nil,
                hr = #ev.hr > 0 and ev.hr or nil, lk = ns.Reserves and ns.Reserves.Locked(ev) or nil,
                lv = ev.minLevel, tn = ev.team and ev.team.name or nil,
                ti = ev.team and guestKey and ns.Teams.Standing(ev.team, guestKey) and true or nil }
        end
    end
    return out
end

-- The answer to a guest, kept under the size of one whisper message: the
-- lists of the latest events go first (the soonest events keep theirs).
-- longTexts: the guest's version reads them. An older one would refuse the whole
-- answer: it gets the events without the text that is too long.
function Guests.Reply(heldVersion, guestKey, heldTrial, longTexts)
    local function fits(text) return not text or longTexts or #text <= ns.Codec.STR_OLD end
    local data = { g = Guild.Name(), h = contacts(), e = Guests.OpenEvents(guestKey) }
    if guestKey then
        data.tf = ns.Rules.TrustedFriend(guestKey) or nil
        local g = myRecord()
        local gr = g and g.guests.r[guestKey]
        data.apu = gr and gr.ap and gr.ap.u or nil
    end
    local ad = ns.Announce and ns.Announce.Recruitment()
    if ad then data.ra = ad end
    local open, openAt = ns.Recruitment.Open()
    if openAt then data.rc = { u = openAt, o = ns.Recruitment.ToList(open) } end
    data.eb = ns.EarlyBonus.ForFriends()
    data.av = ns.Availability and ns.Availability.Summary() or nil
    data.dc = ns.Rules.Discord(true)                 -- the friends' link, never the members' one
    if type(ns.VERSION) == "string" and ns.VERSION:find("^[%w%.%-]+$") and #ns.VERSION <= 24 then data.vr = ns.VERSION end
    local fc = ns.Charter and ns.Charter.Friend()
    local ft = fc and ns.Charter.Wrap(fc.t)
    if fc and heldVersion ~= fc.u and fits(ft) then data.fc = { u = fc.u, t = ft } end
    local jt, ju, own = ns.Trial.Text()
    local tt = own and ns.Charter.Wrap(jt) or nil
    if ju and heldTrial ~= ju and fits(tt) then data.jr = { u = ju, t = tt } end
    local function size()
        local text = ns.Codec.Encode({ v = 1, k = "gev", i = "xxxxxxxx", t = Util.Now(), d = data })
        return text and #text or math.huge
    end
    for i = #data.e, 1, -1 do
        if size() <= Guests.SEND_BUDGET then break end
        data.e[i].p = nil
    end
    for i = #data.e, 1, -1 do
        if size() <= Guests.SEND_BUDGET then break end
        data.e[i].hr = nil
    end
    while #data.e > 0 and size() > Guests.SEND_BUDGET do data.e[#data.e] = nil end
    return data
end

-- Store a guest's answers (and class) in my record. Returns true when it changed.
function Guests.Keep(guestKey, guestName, answers, class, profile)
    local g = myRecord()
    if not (g and guestKey) or Guild.IsMember(guestKey) then return false end
    local clean, n = {}, 0
    for key, a in pairs(answers or {}) do
        local ev = ns.Events.Get(key)
        if ev and ev.guests and not ev.cancelled and isIn(ns.Events.STATUS, a.s) and Util.StampOk(a.t) and n < 8 then
            local sr = ns.Reserves and a.s ~= "no" and ns.Reserves.Clean(ev, a.sr) or {}
            local so = {}
            for _, id in ipairs(a.so or {}) do if isIn(sr, id) then so[#so + 1] = id end end
            clean[key] = { s = a.s, r = isIn(ns.Events.ROLES, a.r or "") and a.r or nil, o = a.o, t = a.t,
                b = a.s == "maybe" and a.b or nil, c = a.c ~= guestKey and a.c or nil,
                f = a.f and a.f <= a.t and a.f or nil, w = a.w and a.w <= a.t and a.w or nil,
                sr = #sr > 0 and sr or nil, so = #so > 0 and so or nil }
            n = n + 1
        end
    end
    local r = g.guests.r
    local old = r[guestKey]
    -- Profile (D83): own guild, level, specs; the visit stamp moves at most once a day.
    local pf = type(profile) == "table" and profile or {}
    local pg = type(pf.gg) == "string" and Util.CleanText(pf.gg, 48) or nil
    if pg == "" then pg = nil end
    local pl = tonumber(pf.lv) and math.floor(tonumber(pf.lv)) or nil
    if pl and (pl < 1 or pl > 100) then pl = nil end
    local psp
    if type(pf.sp) == "table" then
        psp = {}
        for _, x in ipairs(pf.sp) do
            local t = type(x) == "string" and Util.CleanText(x, 24) or nil
            if t and t ~= "" and #psp < Guests.SPECS_MAX then psp[#psp + 1] = t end
        end
        if #psp == 0 then psp = nil end
    end
    local hasProfile = pg ~= nil or pl ~= nil or psp ~= nil
    -- The friend's own events (0.27.0): kinds they may post, at most GUEST_EVENTS.
    local evs = {}
    local function mayPost(e)
        if ns.Rules.FriendMayPost(e.k, guestKey) then return true end
        -- Posted with another of their characters, the trusted one (D134).
        local o = e.c and r[e.c]
        return o ~= nil and o.i ~= nil and o.i == pf.ac and ns.Rules.FriendMayPost(e.k, e.c)
    end
    for _, e in ipairs(type(pf.e) == "table" and pf.e or {}) do
        if #evs < ns.Events.GUEST_EVENTS and mayPost(e) and Util.StampOk(e.u) then
            local inst = e.ins
            if inst and not ns.Loot.Get(inst) then inst = nil end
            evs[#evs + 1] = { id = e.id, k = e.k, t = e.t, at = e.at, d = e.d, n = e.n, max = e.max,
                w = e.w or nil, x = e.x or nil, ins = inst, sr = inst and e.sr or nil, lv = e.lv, u = e.u,
                c = e.c ~= guestKey and e.c or nil }
        end
    end
    if #evs == 0 then evs = nil end
    -- The friend's usual week (0.32.0 on): the newest one.
    local av = type(pf.av) == "table" and Util.StampOk(pf.av.u) and pf.av or nil
    if old and old.v and (not av or old.v.u >= av.u) then av = old.v end
    local ap = type(pf.ap) == "table" and Util.StampOk(pf.ap.u) and pf.ap or (old and old.ap) or nil
    if ap and old and old.ap and old.ap.u > ap.u then ap = old.ap end
    if n == 0 and not old and not hasProfile and not evs and not ap and not av then return false end
    class = type(class) == "string" and class:match("^%u+$") and #class <= 16 and class or (old and old.c) or nil
    local seen = (old and old.t) or 0
    -- The friend's mark and main character (D134).
    local pi, pm = pf.ac or (old and old.i) or nil, pf.mn
    if not pf.ac and not pm then pm = old and old.m end          -- an older version does not send them
    local newMark = old ~= nil and (old.i ~= pi or old.m ~= pm)
    if hasProfile and (newMark or Util.Now() - seen > 86400) then seen = Util.Now() end
    local function sig(list)
        local out = {}
        for _, e in ipairs(list or {}) do out[#out + 1] = e.id .. ":" .. e.u .. ":" .. tostring(e.x) end
        return table.concat(out, ",")
    end
    local same = old ~= nil and old.c == class and old.g == pg and old.l == pl and old.t == (seen > 0 and seen or nil)
        and table.concat(old.sp or {}, ",") == table.concat(psp or {}, ",")
        and sig(old.e) == sig(evs) and (old.ap and old.ap.u) == (ap and ap.u)
        and (old.v and old.v.u) == (av and av.u) and old.i == pi and old.m == pm
    if same and n == 0 then
        for _ in pairs(old.a) do same = false end
    end
    if same then
        for key, a in pairs(clean) do
            local b = old.a[key]
            if not (b and b.s == a.s and b.r == a.r and b.o == a.o and b.b == a.b and b.c == a.c and b.t == a.t and b.f == a.f and b.w == a.w
                and table.concat(b.sr or {}, ",") == table.concat(a.sr or {}, ",")
                and table.concat(b.so or {}, ",") == table.concat(a.so or {}, ",")) then same = false end
        end
        for key in pairs(old.a) do if not clean[key] then same = false end end
    end
    if same then return false end
    r[guestKey] = (n > 0 or hasProfile or evs or ap or av) and {
        v = av and { u = av.u, tz = av.tz, g = av.g } or nil, n = Util.CleanText(guestName, 48) or guestKey, c = class, a = clean,
        g = pg, l = pl, sp = psp, t = seen > 0 and seen or nil, e = evs,
        ap = ap and { t = Util.CleanText(ap.t, ns.Events.APPLY_MAX), u = ap.u } or nil, i = pi, m = pm } or nil
    -- What the friend's other characters brought and this one brings again is
    -- kept once: a friend with ten characters stays small (D134).
    for gk, gr in pairs(pi and r[guestKey] and r or {}) do
        if gk ~= guestKey and gr.i == pi then
            if gr.v and av and gr.v.u <= av.u then gr.v = nil end
            for key, a in pairs(clean) do
                local b = gr.a[key]
                if b and (a.t > b.t or (a.t == b.t and a.c)) then gr.a[key] = nil end
            end
        end
    end
    -- Forget answers to events that are gone, then guests with none, then the oldest past the limit.
    local count = 0
    for gk, gr in pairs(r) do
        for key in pairs(gr.a) do if not ns.Events.Get(key) then gr.a[key] = nil end end
        local recent = gr.t and Util.Now() - gr.t < Guests.FRIEND_DAYS * 86400
        if next(gr.a) == nil and not recent and not gr.e and not gr.v then r[gk] = nil else count = count + 1 end
    end
    -- Low-level alts of a friend go before anyone else (D134).
    local top = {}
    for _, gr in pairs(r) do if gr.i then top[gr.i] = math.max(top[gr.i] or 0, gr.l or 0) end end
    while count > ns.Events.GUESTS_MAX do
        local oldest, ot
        for gk, gr in pairs(r) do
            local t = 0
            for _, a in pairs(gr.a) do t = math.max(t, a.t) end
            t = math.max(t, gr.t or 0)
            if gk ~= guestKey and gr.i and gr.m ~= gk and (gr.l or 0) < math.min(top[gr.i], Guests.TOP_LEVEL) then t = t - 2 ^ 40 end
            if not ot or t < ot then oldest, ot = gk, t end
        end
        r[oldest] = nil
        count = count - 1
    end
    g.guests.u = math.max(Util.Now(), (g.guests.u or 0) + 1)
    Replica.Publish("gst", g.guests)
    ns.Events._Invalidate()
    return true
end

-- Members a guest can ask next time: me first, then officers online.
-- (Kawa 2026-12-17: a friend whose only contacts were offline could not reach
-- the guild.) Then other members online who run the add-on, to fill the list.
contacts = function()
    local out = { ns.Transport.MyKey() and Guild.WhisperName(ns.Transport.MyKey()) or nil }
    local function add(m)
        local w = (m.full or m.name or ""):gsub(" ", "-")
        if w ~= "" and not isIn(out, w) and #out < Guests.CONTACTS_MAX then out[#out + 1] = w end
    end
    for _, m in Guild.Each() do
        if m.online and m.rank <= Guild.OfficerMaxRank() then add(m) end
    end
    for _, m in Guild.Each() do
        if #out >= Guests.CONTACTS_MAX then break end
        local key = Util.CharKey(m.full or m.name or "")
        if m.online and key and Replica.Get and Replica.Get("char", key) then add(m) end
    end
    return out
end

local clock = function() return (GetTime and GetTime()) or 0 end
Guests._SetClock = function(fn) clock = fn end
local lastAnswer, minute = {}, { since = -math.huge, n = 0 }

local latest = {}       -- [guest] = their newest question that came too soon (answered later)
local onQuery
onQuery = function(msg)
    if not Guild.InGuild() or Guild.IsMember(msg.senderKey) then return end
    local now = clock()
    local wait = Guests.HOST_GAP - (now - (lastAnswer[msg.senderKey] or -math.huge))
    if wait > 0 then
        -- Too soon (e.g. the friend opened the window, then saved an answer):
        -- answered once the gap is over, never dropped (bug Kawa 2026-12-17:
        -- a friend's sign-up did not reach the guild).
        local queuedBefore = latest[msg.senderKey] ~= nil
        latest[msg.senderKey] = msg
        if not queuedBefore then
            ns.After(wait + 0.1, function()
                local m = latest[msg.senderKey]
                latest[msg.senderKey] = nil
                if m then onQuery(m) end
            end)
        end
        return
    end
    if now - minute.since > 60 then minute.since, minute.n = now, 0 end
    if minute.n >= Guests.HOST_PER_MINUTE then return end
    lastAnswer[msg.senderKey] = now
    minute.n = minute.n + 1
    -- Access revoked (D84): nothing kept, an empty answer that says so.
    if ns.Rules.Revoked(msg.senderKey) then
        ns.Protocol.Send("gev", { g = Guild.Name() or "?", h = {}, e = {}, rv = true }, { channel = "WHISPER", target = msg.replyTo })
        return
    end
    if msg.data then Guests.Keep(msg.senderKey, msg.sender, msg.data.a, msg.data.c, msg.data) end
    ns.Protocol.Send("gev", Guests.Reply(msg.data and msg.data.fv, msg.senderKey, msg.data and msg.data.jv, msg.data and msg.data.lt), { channel = "WHISPER", target = msg.replyTo })
end

----------------------------------------------------------------------
-- Guest side: ask, keep what came back, answer
----------------------------------------------------------------------
-- The guest's state, account-wide: { contacts = { "Bob-Doe", ... },
-- guild, events, at (when they came), answers = { [key] = answer } }.
-- The guild's events as I last got them, without the ones that are over
-- (a friend who has not connected since still sees only what is to come).
function Guests.Live()
    local now, out = Util.Now(), {}
    for _, e in ipairs(Guests.State().events) do
        if not ns.Events.Over(e, e.at, now) then out[#out + 1] = e end
    end
    return out
end

function Guests.State()
    local a = Store.Account()
    local st = type(a.guest) == "table" and a.guest or {}
    st.contacts = type(st.contacts) == "table" and st.contacts or {}
    st.answers = type(st.answers) == "table" and st.answers or {}
    st.events = type(st.events) == "table" and st.events or {}
    st.fsign = type(st.fsign) == "table" and st.fsign or {}       -- [guild] = version of the friends' rules accepted
    -- My application to join, per CHARACTER (bug 0.29.0, Kawa 2026-12-16: an alt
    -- sent its main's text, as `ap` was account-wide). [char key] = { t, u, r }:
    -- text, sent at, the version the guild holds. The old account-wide copy had
    -- no owner: the guild keeps it under the character that sent it; dropped here.
    st.aps = type(st.aps) == "table" and st.aps or {}
    st.ap, st.apu = nil, nil
    a.guest = st
    return st
end

-- While asking: { list, i = contact asked now, token, asked = { [key] = name } (all
-- asked so far), startedAt, askedAt, leftAt (my question left my queue), offline,
-- unsent (contacts not reached), parts (an answer started to arrive), again }.
local pending
local pinged = {}   -- [lower-case name] = time, to hide the game's "not online" line

-- Send my question to one contact. False when it could not even be queued.
local function ask(name)
    ns.Transport.TryAgain(name)
    pinged[Util.Lower(name)] = clock()
    local answers = {}
    local n = 0
    local me = ns.Transport.MyKey()
    -- c only travels when it is another character than the one asking.
    local function mark(x)
        if x.c == nil or x.c ~= me then return x end
        local out = {}
        for k, v in pairs(x) do out[k] = v end
        out.c = nil
        return out
    end
    for key, a in pairs(Guests.State().answers) do
        if n < 8 then answers[key] = mark(a); n = n + 1 end
    end
    local class
    if UnitClass then class = select(2, UnitClass("player")) end
    if not (type(class) == "string" and Util.Readable(class) and class:match("^%u+$")) then class = nil end
    local fc = Guests.State().fc
    local gg = GetGuildInfo and GetGuildInfo("player")
    if not (type(gg) == "string" and Util.Readable(gg) and gg ~= "") then gg = nil end
    local lv = UnitLevel and UnitLevel("player")
    if not (type(lv) == "number" and Util.Readable(lv) and lv >= 1 and lv <= 100) then lv = nil end
    local sp = Guests.MySpecs(class)
    local mine = {}
    for i, e in ipairs(Guests.MyEvents()) do mine[i] = mark(e) end
    local mineAp = me and Guests.State().aps[me]
    local apl = type(mineAp) == "table" and { t = mineAp.t, u = mineAp.u } or nil
    local av = ns.Availability and ns.Availability.Mine()
    av = av and av.u > 0 and { u = av.u, tz = av.tz, g = av.g } or nil
    return ns.Protocol.Send("gq", { lt = true, a = next(answers) and answers or nil, c = class, fv = fc and fc.u or nil,
        gg = gg and Util.CleanText(gg, 48) or nil, lv = lv, sp = #sp > 0 and sp or nil,
        e = #mine > 0 and mine or nil, ap = apl, av = av,
        ac = Store.Account().id:sub(1, 8), mn = Guests.MyMain(),
        jv = type(Guests.State().jr) == "table" and Guests.State().jr.u or nil },
        { channel = "WHISPER", target = name })
end

-- Nobody answered. Say what happened (GuestView): the question never left, every
-- contact is offline, an answer stopped halfway, or silence.
local function giveUp()
    local p = pending
    pending = nil
    local n = #p.list
    Guests.status = p.parts and "partial" or p.unsent == n and "unsent" or p.offline == n and "offline" or "nobody"
    Bus.Emit("Guests.Changed")
end

local watch
local function askNext(token)
    local p = pending
    if not p or p.token ~= token then return end
    while true do
        p.i = p.i + 1
        local name = p.list[p.i]
        if not name or clock() - p.startedAt >= Guests.ROUND_MAX then return giveUp() end
        local key = Util.CharKey(name)
        if key and ask(name) then
            p.asked[key] = name
            p.askedAt, p.leftAt = clock(), clock()
            return watch(token, p.i)
        elseif key and not ns.Transport.CanWhisper(name) then
            p.offline = p.offline + 1
        else
            p.unsent = p.unsent + 1
        end
    end
end

-- Once a second: is the contact asked now still answering?
watch = function(token, i)
    ns.After(1, function()
        local p = pending
        if not p or p.token ~= token or p.i ~= i then return end
        local now, name = clock(), p.list[i]
        if ns.Transport.Waiting(name) then p.leftAt = now end
        local parts = ns.Transport.Receiving(name, Guests.PART_GAP)
        if parts and not p.parts then
            p.parts = true
            Bus.Emit("Guests.Changed")
        end
        if now - p.askedAt >= Guests.ANSWER_MAX or (not parts and now - p.leftAt >= Guests.WAIT) then
            askNext(token)
        else
            watch(token, i)
        end
    end)
end

-- An answer is on its way (the friend sees "Receiving").
function Guests.Receiving() return pending ~= nil and pending.parts == true end

-- The game says a player is not online: no need to wait for them.
local function onGone(key)
    local p = pending
    local name = p and p.list[p.i]
    if not name or Util.CharKey(name) ~= key then return end
    local token, i = p.token, p.i
    ns.After(0, function()
        if pending ~= p or p.token ~= token or p.i ~= i then return end
        p.offline = p.offline + 1
        askNext(token)
    end)
end

-- My specs (D83), per class, account-wide: the 2 I play at most.
function Guests.MySpecs(class)
    if not class and UnitClass then class = select(2, UnitClass("player")) end
    local all = Guests.State().specs
    local mine = type(all) == "table" and type(class) == "string" and all[class] or nil
    local out = {}
    for _, s in ipairs(type(mine) == "table" and mine or {}) do
        for _, ok in ipairs(Guests.SPECS[class] or {}) do if ok == s and #out < Guests.SPECS_MAX then out[#out + 1] = s end end
    end
    return out
end

-- Pick or unpick a spec; a third pick drops the oldest. Returns the new list.
function Guests.ToggleSpec(class, spec)
    local st = Guests.State()
    st.specs = type(st.specs) == "table" and st.specs or {}
    local cur, out, had = Guests.MySpecs(class), {}, false
    for _, s in ipairs(cur) do if s == spec then had = true else out[#out + 1] = s end end
    if not had then
        out[#out + 1] = spec
        while #out > Guests.SPECS_MAX do table.remove(out, 1) end
    end
    st.specs[class] = out
    Bus.Emit("Guests.Changed")
    return out
end

-- Save my specs at once (Kawa 2026-12-17: picks wait for a Save button).
function Guests.SetSpecs(class, list)
    local st = Guests.State()
    st.specs = type(st.specs) == "table" and st.specs or {}
    local out = {}
    for _, s in ipairs(list or {}) do
        if #out < Guests.SPECS_MAX and isIn(Guests.SPECS[class or ""] or {}, s) and not isIn(out, s) then out[#out + 1] = s end
    end
    st.specs[class] = out
    Bus.Emit("Guests.Changed")
    if #st.contacts > 0 then Guests.Refresh() end      -- the guild sees them with my next question
    return out
end

-- My main character (D134): the one the guild sees on my line of its friends list.
function Guests.MyMain()
    local acct = Store.Account()
    return type(acct.main) == "string" and acct.chars[acct.main] and acct.main or nil
end
-- The character I play becomes my main (on = true), or no longer is.
function Guests.SetMain(on)
    local me = ns.Transport.MyKey()
    if not me then return false end
    if on and not Store.Account().chars[me] then ns.Characters.Update(true) end
    if not ns.Characters.SetMain(on and me or nil) then return false end
    Bus.Emit("Guests.Changed")
    if #Guests.State().contacts > 0 then Guests.Refresh() end
    return true
end

-- Members' side (D134, Kawa 2026-12-23): which characters are the same friend.
-- Proof: the same account mark (0.47.0 on), or, for older versions, the same
-- usual week saved at the same second (it is account-wide). Without proof, a
-- character is a friend of its own.
-- Returns { [character key] = group }; group = { main = info, by = { [key] = info },
-- chars = { infos: the main, then by level } }, info = { key, name, class, guild, level, specs, seen, events }.
Guests.TOP_LEVEL = ns.Events.MAX_LEVEL
function Guests.Groups()
    local by, parent, first = {}, {}, {}
    local function find(x)
        while parent[x] ~= x do x = parent[x] end
        return x
    end
    local function link(proof, key)
        if first[proof] then parent[find(key)] = find(first[proof]) else first[proof] = key end
    end
    for who, rec in Replica.Each("gst") do
        for gk, gr in pairs(Guild.IsMember(who) and rec.d.r or {}) do
            if not Guild.IsMember(gk) and not ns.Rules.Revoked(gk) then
                local t, n = gr.t or 0, 0
                for _, a in pairs(gr.a or {}) do t, n = math.max(t, a.t or 0), n + 1 end
                local f = by[gk]
                if not f then
                    f = { key = gk, seen = -1, marked = -1 }
                    by[gk], parent[gk] = f, gk
                end
                if t > f.seen then
                    f.name, f.class, f.guild, f.level, f.specs, f.seen, f.events = gr.n, gr.c, gr.g, gr.l, gr.sp or {}, t, n
                end
                if gr.i and (gr.t or 0) > f.marked then f.mark, f.wants, f.marked = gr.i, gr.m, gr.t or 0 end
                if gr.v and gr.v.u > 0 then link("week:" .. gr.v.u .. ":" .. gr.v.tz .. ":" .. gr.v.g, gk) end
            end
        end
    end
    for gk, f in pairs(by) do if f.mark then link("mark:" .. f.mark, gk) end end
    local groups, of = {}, {}
    for gk, f in pairs(by) do
        local root = find(gk)
        local g = groups[root]
        if not g then g = { by = {}, chars = {} }; groups[root] = g end
        g.by[gk] = f
        g.chars[#g.chars + 1] = f
        of[gk] = g
    end
    for _, g in pairs(groups) do
        -- The main: the friend's choice (the newest one), else the highest level.
        local chosen
        for _, f in ipairs(g.chars) do
            if f.mark and (not chosen or f.marked > chosen.marked) then chosen = f end
        end
        local main = chosen and chosen.wants and g.by[chosen.wants] or nil
        table.sort(g.chars, function(a, b)
            if (a == main) ~= (b == main) then return a == main end
            if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
            return a.key < b.key
        end)
        g.main = g.chars[1]
    end
    return of
end

-- Answers to one event, { [character key] = { n, c, l, a = answer } }: one per
-- friend, the newest, under the character who comes.
function Guests.OnePerFriend(answers, of)
    local out, best = {}, {}
    for gk, b in pairs(answers) do
        local g = of[gk]
        if not g then out[gk] = b
        else
            local x = best[g]
            if not x or b.a.t > x.b.a.t then x = { b = b, has = {} }; best[g] = x end
            if b.a.t == x.b.a.t then
                x.has[gk] = b
                if b.a.c and g.by[b.a.c] then x.char = b.a.c end
            end
        end
    end
    for g, x in pairs(best) do
        local char = x.char
        -- No character named (an older version): the main if it sent the answer, else the highest level.
        for _, f in ipairs(g.chars) do if not char and x.has[f.key] then char = f.key end end
        local f, b = g.by[char], x.has[char] or x.b
        local chars = {}
        for i, c in ipairs(g.chars) do chars[i] = c.key end
        out[char] = { n = f.name, c = f.class, l = f.level, a = b.a, d = b.d, chars = chars }
    end
    return out
end

-- Members' side (D83): every friend of the guild who came by in the last
-- FRIEND_DAYS days, from all members' records, newest data wins.
-- { key, name, class, guild, level, specs, seen, events (signed up), loot = { history entries } }
-- topOnly: of each friend, the main character and the other level 60s.
function Guests.Friends(topOnly)
    local out = {}
    for _, g in ipairs(Guests.FriendLines()) do
        for i, f in ipairs(g.chars) do
            if not topOnly or i == 1 or (f.level or 0) >= Guests.TOP_LEVEL then out[#out + 1] = f end
        end
    end
    table.sort(out, function(a, b) return (a.name or a.key) < (b.name or b.key) end)
    return out
end

-- One line per friend (D134): the groups with a visit in the last FRIEND_DAYS
-- days, by the main's name, plus: seen (any character), loot (all of them,
-- newest first), top = has a level 60, trusted = one of them may post raids.
function Guests.FriendLines()
    local out, done = {}, {}
    local cut = Util.Now() - Guests.FRIEND_DAYS * 86400
    local hist = ns.MasterLoot and ns.MasterLoot.History() or {}
    for _, g in pairs(Guests.Groups()) do
        if not done[g] then
            done[g] = true
            g.seen, g.loot, g.top, g.trusted = 0, {}, false, false
            local names = {}
            for _, f in ipairs(g.chars) do
                g.seen = math.max(g.seen, f.seen)
                g.top = g.top or (f.level or 0) >= Guests.TOP_LEVEL
                g.trusted = g.trusted or ns.Rules.TrustedFriend(f.key) == true
                f.loot = {}
                names[f.key] = f
                local short = Util.Lower((f.name or ""):match("^([^%-]+)") or "")
                if short ~= "" then names[short] = f end
            end
            if g.seen >= cut then
                for _, e in ipairs(hist) do
                    local w = Util.Lower(((e.winner or ""):match("^([^%-]+)")) or "")
                    local f = (w ~= "" and names[w]) or (e.winner and names[Util.CharKey(e.winner) or ""])
                    if f then
                        f.loot[#f.loot + 1] = e
                        g.loot[#g.loot + 1] = e
                    end
                end
                out[#out + 1] = g
            end
        end
    end
    table.sort(out, function(a, b) return (a.main.name or a.main.key) < (b.main.name or b.main.key) end)
    return out
end

-- Ask my contacts, one after the other, until one answers. `first`: a name
-- to try before them (the one just typed).
local lastAsk, refreshLater = -math.huge, false
function Guests.Refresh(first)
    if pending then
        local typed = type(first) == "string" and Util.CharKey(Util.CleanText(first, 64) or "")
        if typed and typed == Util.CharKey(pending.list[pending.i] or "") then return true end   -- a second click
        -- Something of mine changed while an answer is on its way: ask once more after it.
        if not typed then pending.again = true; return true end
    end
    -- Members answer one question from me per Guests.HOST_GAP: a second one
    -- that soon waits here instead of being lost (older members drop it).
    local now = clock()
    if not first and now - lastAsk < Guests.HOST_GAP + 1 then
        if not refreshLater then
            refreshLater = true
            Guests.status = "asking"
            Bus.Emit("Guests.Changed")
            ns.After(Guests.HOST_GAP + 1 - (now - lastAsk), function()
                refreshLater = false
                Guests.Refresh()
            end)
        end
        return true
    end
    lastAsk = now
    local list = {}
    if type(first) == "string" and first ~= "" then
        local w = Util.CleanText(first, 64)
        if w then list[1] = (w:gsub(" ", "-")) end
    end
    for _, c in ipairs(Guests.State().contacts) do if not isIn(list, c) then list[#list + 1] = c end end
    if #list == 0 then
        Guests.status = "nocontact"
        Bus.Emit("Guests.Changed")
        return false
    end
    pending = { list = list, i = 0, token = {}, asked = {}, startedAt = now, offline = 0, unsent = 0 }
    Guests.status = "asking"
    Bus.Emit("Guests.Changed")
    askNext(pending.token)
    return true
end

local function onEvents(msg)
    -- Only an answer to our own question, from a member we asked (a slow one
    -- counts too while the next contact is being asked).
    if not pending then return end
    local asked = pending.asked[msg.senderKey]
    if not asked then return end
    if Guild.InGuild() or not Guild.IsHome(msg.data.g) then return end     -- only our guild, only for outsiders
    local again = pending.again
    pending = nil
    local st = Guests.State()
    if st.guild ~= msg.data.g then st.fc, st.rc, st.jr = nil, nil, nil end   -- another guild: its own rules, its own recruitment
    st.guild, st.events, st.at = msg.data.g, msg.data.e, Util.Now()
    st.revoked = msg.data.rv == true or nil             -- D84: the friend panel shows "Access removed"
    st.trusted = msg.data.tf == true or nil              -- 0.27.0: may post raids
    st.ad = msg.data.ra                                  -- the guild's recruitment text
    st.rc = msg.data.rc or st.rc                         -- the specs the guild recruits (0.40.0 on)
    st.eb = msg.data.eb                                  -- the early sign-up bonus (D138), nil = off
    st.av = msg.data.av or st.av                         -- the whole guild's week (0.32.0 on)
    st.gv = msg.data.vr or st.gv                         -- the guild's add-on version (out-of-date window)
    -- The Discord link: a 0.32.0+ member (who sends vr) without one means "removed".
    if msg.data.vr then st.dc = msg.data.dc else st.dc = msg.data.dc or st.dc end
    local me = ns.Transport.MyKey()                      -- the guild holds my application of then
    if me and type(st.aps[me]) == "table" then st.aps[me].r = msg.data.apu end
    if msg.data.fc then st.fc = { u = msg.data.fc.u, t = ns.Charter.Unwrap(msg.data.fc.t or "") } end
    if msg.data.jr then st.jr = { u = msg.data.jr.u, t = msg.data.jr.t and ns.Charter.Unwrap(msg.data.jr.t) or nil } end
    -- The member who answered first, then the ones they named, then the ones
    -- I knew before (kept: one of them may be the only one online next time).
    local list = { asked }
    local function add(c)
        if #list < Guests.KNOWN_MAX and type(c) == "string" and not isIn(list, c)
            and Util.CharKey(c) ~= ns.Transport.MyKey() then list[#list + 1] = c end
    end
    for _, c in ipairs(msg.data.h) do add(c) end
    for _, c in ipairs(st.contacts) do add(c) end
    st.contacts = list
    -- Forget answers to events that are no longer open.
    local live = {}
    for _, e in ipairs(st.events) do live[e.k] = true end
    for key in pairs(st.answers) do if not live[key] then st.answers[key] = nil end end
    Guests.status = "ok"
    Bus.Emit("Guests.Changed")
    if again then Guests.Refresh() end
end

----------------------------------------------------------------------
-- Friend side (0.27.0, Kawa 2026-12-15): post events, apply to join
----------------------------------------------------------------------
-- My own events (account-wide, like my answers), the ones not over yet.
function Guests.MyEvents()
    local st = Guests.State()
    st.mine = type(st.mine) == "table" and st.mine or {}
    local now, out = Util.Now(), {}
    for _, e in ipairs(st.mine) do
        local at = ns.Events.Occurrence(e, now)
        if not ns.Events.Over(e, at, now) then out[#out + 1] = e end
    end
    st.mine = out
    return out
end

-- The kinds I may post: everything members may post, raids only when the
-- officers made me a trusted friend.
function Guests.CanPost(kind)
    if not isIn(ns.Events.KINDS, kind) then return false end
    if kind == "raid" then return Guests.State().trusted == true end
    return true
end

-- Post an event as a friend. o: kind, title, at, duration, note, max, weekly,
-- instance, reserves (0..3). Returns the event's id, or nil and an error.
function Guests.PostEvent(o)
    local st = Guests.State()
    if Guild.InGuild() then return nil, "Members post in the Calendar." end
    if not st.guild or #st.contacts == 0 then return nil, "Connect to the guild first." end
    if Guests.Revoked() then return nil, "Your access was removed." end
    if Guests.MustSign() then return nil, "Accept the rules first." end
    if not Guests.CanPost(o.kind) then
        return nil, o.kind == "raid" and "Only trusted friends post raids: ask an officer." or "Pick a kind of event."
    end
    local title = Util.CleanText(o.title or "", ns.Events.TITLE_MAX)
    if title == "" then return nil, "Give it a title." end
    local now = Util.Now()
    local at = tonumber(o.at)
    if not at or at < now - 3600 or at > now + ns.Events.PLAN_DAYS * 86400 then return nil, "Pick a time." end
    local mine = Guests.MyEvents()
    if #mine >= ns.Events.GUEST_EVENTS then
        return nil, string.format("%d events at most: cancel one first.", ns.Events.GUEST_EVENTS)
    end
    local id = now
    for _, e in ipairs(mine) do if e.id >= id then id = e.id + 1 end end
    local note = Util.CleanText(o.note or "", ns.Events.NOTE_MAX)
    local inst = o.instance
    if inst and not ns.Loot.Get(inst) then inst = nil end
    local sr = inst and math.max(0, math.min(ns.Events.SR_MAX, tonumber(o.reserves) or 0)) or nil
    local e = { id = id, k = o.kind, t = title, at = math.floor(at),
        d = tonumber(o.duration) and math.floor(tonumber(o.duration)) or nil,
        n = note ~= "" and note or nil, max = tonumber(o.max) and math.max(1, math.min(40, math.floor(tonumber(o.max)))) or nil,
        w = o.weekly and true or nil, ins = inst, sr = sr and sr > 0 and sr or nil,
        lv = ns.Events.CleanLevel(o.minLevel), c = ns.Transport.MyKey(), u = now }
    if not Schema.Validate(ns.Events.GUEST_EVENT, e) then return nil, "Invalid value." end
    mine[#mine + 1] = e
    Guests.Refresh()
    Bus.Emit("Guests.Changed")
    return id
end

-- Cancel (or bring back) one of my events.
function Guests.CancelEvent(id, cancelled)
    for _, e in ipairs(Guests.MyEvents()) do
        if e.id == id then
            e.x = cancelled ~= false or nil
            e.u = math.max(Util.Now(), e.u + 1)
            Guests.Refresh()
            Bus.Emit("Guests.Changed")
            return true
        end
    end
    return false
end

-- My event's key as the guild knows it (to open its reserves).
function Guests.MyEventKey(id)
    local me = ns.Transport.MyKey()
    for _, e in ipairs(Guests.MyEvents()) do if e.id == id and e.c then me = e.c end end
    return me and (me .. "#" .. id) or nil
end

-- The specs my guild recruits: set { ["WARRIOR1"] = true }, or nil when the
-- officers never set them (or the members who answered are older than 0.40.0).
function Guests.Recruiting()
    local rc = Guests.State().rc
    if type(rc) ~= "table" or type(rc.o) ~= "table" then return nil end
    return ns.Recruitment.ToSet(rc.o)
end

-- Apply to join the guild (the Recruitment page): one text the officers read
-- in Officers > Inbox. Sending again replaces it.
function Guests.CanApply(text)
    if #(Util.CleanText(text or "", ns.Events.APPLY_MAX)) < 10 then return nil, "Write a few words about you first." end
    local st = Guests.State()
    if not st.guild or #st.contacts == 0 then return nil, "Connect to the guild first." end
    if Guests.Revoked() then return nil, "Your access was removed." end
    local me = ns.Transport.MyKey()
    if not me then return nil, "Connect to the guild first." end
    return true
end

-- The rules read before applying: the trial period (D137).
function Guests.JoinRules()
    local jr = Guests.State().jr
    return type(jr) == "table" and jr.t or ns.Trial.DefaultText()
end

function Guests.Apply(text)
    local ok, err = Guests.CanApply(text)
    if not ok then return nil, err end
    local t = Util.CleanText(text, ns.Events.APPLY_MAX)
    local st, me = Guests.State(), ns.Transport.MyKey()
    local old = type(st.aps[me]) == "table" and st.aps[me] or nil
    st.aps[me] = { t = t, u = math.max(Util.Now(), (old and old.u or 0) + 1), r = old and old.r or nil }
    Guests.Refresh()
    Bus.Emit("Guests.Changed")
    return true
end

-- My application and whether the guild has it: text, sent at, received.
function Guests.MyApplication()
    local me = ns.Transport.MyKey()
    local ap = me and Guests.State().aps[me]
    if type(ap) ~= "table" or type(ap.t) ~= "string" then return nil end
    return ap.t, ap.u, ap.r ~= nil and ap.r >= ap.u
end

-- Members' side: friends' applications, newest copy per friend, newest first:
-- { { key, name, class, guild, text, at } }. Officers read them in the Inbox.
function Guests.Applications()
    local by = {}
    for who, rec in Replica.Each("gst") do
        if Guild.IsMember(who) then
            for gk, gr in pairs(rec.d.r or {}) do
                if gr.ap and not Guild.IsMember(gk) and not ns.Rules.Revoked(gk) and (not by[gk] or gr.ap.u > by[gk].at) then
                    by[gk] = { key = gk, name = Util.DisplayName(gr.n) or gr.n, class = gr.c, guild = gr.g,
                        text = gr.ap.t, at = gr.ap.u }
                end
            end
        end
    end
    local out = {}
    for _, x in pairs(by) do out[#out + 1] = x end
    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end

-- Member: invite a player outside the guild (one click, their add-on shows a card).
function Guests.Invite(name)
    local w = Util.CleanText(name, 64)
    -- Only a member of our guild (Brand.guild) invites; Guild.InGuild() is false
    -- in any other guild (security, Kawa 2026-12-15).
    if not (w and Guild.InGuild()) or Guild.IsMember(w) then return false end
    w = w:gsub(" ", "-")
    local ok = ns.Protocol.Send("ginv", { g = Guild.Name() }, { channel = "WHISPER", target = w })
    if ok then ns.Print(ns.L["Invitation sent to %s. If they have the add-on, they get a card to connect."], Util.DisplayName(w) or w) end
    return ok and true or false
end

-- Guest: accept an invitation, i.e. ask the inviter first from now on.
function Guests.Accept(name)
    local st = Guests.State()
    local list = { name }
    for _, c in ipairs(st.contacts) do
        if #list < Guests.CONTACTS_MAX and not isIn(list, c) then list[#list + 1] = c end
    end
    st.contacts = list
    Guests.Refresh()
    if ns.GuestView then ns.GuestView.Show() end
end

local invitedBy = {}
local function onInvite(msg)
    -- A member of ours never becomes someone's friend of the guild, and only
    -- our guild invites (a friend running the add-on could send one: bug 2026-12-15).
    if Guild.InGuild() or Guild.IsMember(msg.senderKey) then return end
    if not Guild.IsHome(msg.data.g) then return end
    local now = clock()
    if now - (invitedBy[msg.senderKey] or -math.huge) < Guests.INVITE_GAP then return end
    invitedBy[msg.senderKey] = now
    local who = msg.sender or msg.replyTo
    Guests.lastInvite = { from = msg.replyTo, guild = msg.data.g }
    if ns.Toast then
        ns.Toast.Show(ns.L["Friend of the guild"],
            string.format(ns.L["%s invites you to the events of %s. Click to see them."], who, msg.data.g),
            function() Guests.Accept(msg.replyTo) end)
    else
        Guests.Accept(msg.replyTo)
    end
end

-- Must I accept the guild's friends rules first? (only once a member sent them)
-- The guild revoked my access as a friend (D84).
function Guests.Revoked() return Guests.State().revoked == true end

function Guests.MustSign()
    local st = Guests.State()
    return st.fc ~= nil and st.guild ~= nil and (st.fsign[st.guild] or -1) < st.fc.u
end

function Guests.Charter()
    local st = Guests.State()
    return st.fc and st.fc.t, st.guild
end

function Guests.AcceptCharter()
    local st = Guests.State()
    if not (st.fc and st.guild) then return false end
    st.fsign[st.guild] = st.fc.u
    Bus.Emit("Guests.Changed")
    return true
end

-- My answer to an open event: status yes | maybe | bench | no, role tank | heal | dps.
function Guests.Answer(key, status, role)
    if Guests.MustSign() then return false, "Accept the rules first." end
    if Guests.Revoked() then return false, "Your access was removed." end
    local st = Guests.State()
    local ev
    for _, e in ipairs(st.events) do if e.k == key then ev = e end end
    if not ev or not isIn(ns.Events.CHOICES, status) then return false end
    if status ~= "no" and ev.lv then
        local lv = UnitLevel and UnitLevel("player")
        if type(lv) == "number" and Util.Readable(lv) and lv < ev.lv then
            return false, string.format("Level %d at least for this event.", ev.lv)
        end
    end
    if role ~= nil and not isIn(ns.Events.ROLES, role) then role = nil end
    local old = st.answers[key]
    local bench = status == "bench" or nil
    if bench then status = "maybe" end
    st.answers[key] = { s = status, b = bench, r = role, o = ev.w and ev.at or nil, t = Util.Now(), c = ns.Transport.MyKey(),
        sr = status ~= "no" and old and old.sr or nil, so = status ~= "no" and old and old.so or nil }
    local prev = old and (not ev.w or old.o == ev.at) and old or {}      -- a weekly event: this week's answer only
    ns.Events.Follow(st.answers[key], prev.s, prev.f or prev.t, prev.w, Util.Now())
    Guests.Refresh()            -- sends the answers, brings the new counts back
    return true
end

-- My soft reserves for an open event (a full list of item ids; empty = none).
-- Sent with my answer; I must have answered yes or maybe.
function Guests.Reserve(key, items, offspec)
    if Guests.MustSign() then return false, "Accept the rules first." end
    local st = Guests.State()
    local ev
    for _, e in ipairs(st.events) do if e.k == key then ev = e end end
    local a = st.answers[key]
    if not ev or (ev.sr or 0) == 0 then return false, "This event has no soft reserves." end
    if ev.lk then return false, "Reserves are locked: the raid has started." end
    if not a or a.s == "no" then return false, "Sign up first (Yes or Maybe)." end
    local view = { reserves = ev.sr, hr = ev.hr or {} }
    local list = ns.Reserves.Clean(view, items)
    a.sr = #list > 0 and list or nil
    local so = {}
    for _, id in ipairs(list) do if offspec and offspec[id] then so[#so + 1] = id end end
    a.so = #so > 0 and so or nil
    if a.s == "yes" then a.f = a.f or a.t end        -- answered before 0.47.0: that day still counts (D138)
    a.t = Util.Now()
    Guests.Refresh()
    return true
end

function Guests.MyAnswer(key)
    return Guests.State().answers[key]
end

-- Hide the game's "no player named X is currently playing" for our own
-- silent questions (a contact offline), never for anything else.
local function systemFilter(_, _, text)
    if type(text) ~= "string" or not Util.Readable(text) then return false end
    local now = clock()
    for name, t in pairs(pinged) do
        if now - t > 10 then
            pinged[name] = nil
        else
            local plain = Util.Lower(text)
            local short = name:match("^([^-]+)") or name
            if (plain:find(name, 1, true) or plain:find(short, 1, true))
                and (plain:find("currently playing", 1, true) or plain:find("offline", 1, true)
                    or plain:find("not found", 1, true)) then
                return true
            end
        end
    end
    return false
end
Guests._systemFilter = systemFilter
Guests._ping = function(name, t) pinged[Util.Lower(name)] = t or clock() end

function Guests:OnInitialize()
    local P = ns.Protocol
    P.Register("gq", { channels = { WHISPER = true }, authority = "any", open = true,
        schema = Guests.QUERY_SCHEMA, handler = onQuery })
    P.Register("gev", { channels = { WHISPER = true }, authority = "any", open = true,
        schema = Guests.EVENTS_SCHEMA, handler = onEvents })
    P.Register("ginv", { channels = { WHISPER = true }, authority = "any", open = true,
        schema = Guests.INVITE_SCHEMA, handler = onInvite })
end

function Guests:OnEnable()
    Bus.On("Transport.Gone", function(_, key) onGone(key) end)
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or _G.ChatFrame_AddMessageEventFilter
    if add then pcall(add, "CHAT_MSG_SYSTEM", systemFilter) end
    -- A guest asks at login and every so often, so new events reach them.
    local function tick()
        if #Guests.State().contacts == 0 then return end
        if not pending then Guests.Refresh() end
    end
    ns.After(20, tick)
    ns.Ticker(Guests.REFRESH, tick)
end

-- Tests.
function Guests._Reset()
    pending, lastAnswer, minute, invitedBy = nil, {}, { since = -math.huge, n = 0 }, {}
    latest, lastAsk, refreshLater = {}, -math.huge, false
end
function Guests._Pending() return pending end
