----------------------------------------------------------------------
-- Angry Owl Nest - Early sign-up bonus (D138, Kawa 2026-12-23 and 24)
--
-- People signed up late and planning was a mess: whoever says Going early
-- gets a bonus on their item rolls. The officers set everything on
-- Officers > Early sign-up, and turn it on when they want (off by default).
--
--   When a player signed up   kept on their own answer (Modules/Events.lua,
--             fields f and w): f = since when they are Going, w = when they
--             took it back. Changing role or character keeps f; saying No,
--             Maybe or Bench loses it, and Going again starts from that day.
--             Followed from this version on, bonus on or off.
--   Days      counted on the server's calendar: 7 days before a raid on
--             Tuesday the 5th = any hour of Tuesday the 29th.
--   Rolls     added by Master loot to the rolls it reads (Modules/MasterLoot.lua).
--
--   "esb"  officers' settings { u, on, t = { { d = days, b = bonus } }, nr / nk =
--          rolls and kinds of event that do NOT count, nf = friends don't get it };
--          the newest record of a current or former officer counts.
--   "esl"  officers only, 90 days: who signed up, withdrew or did not come, one
--          record per event, written by itself by an officer's add-on once the
--          event is under way. No sanction comes from it (Kawa: not decided).
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Replica, ns.Guild
local EB = ns:Module("EarlyBonus", { deps = { "Replica", "Events", "Rules", "Players", "Attendance" } })
ns.EarlyBonus = EB

EB.DEFAULT_TIERS = { { d = 7, b = 5 }, { d = 3, b = 1 } }     -- Kawa's numbers
EB.MAX_TIERS = 5
EB.MAX_DAYS = 28
EB.MAX_BONUS = 50
EB.KINDS = { "raid", "dungeon", "farm" }        -- the events with loot
EB.ROLLS = { "sr", "ms", "os" }                 -- soft reserve, main spec, off spec (free rolls too)
EB.DAYS = 90
EB.FIRST_LOOK = 30 * 60                         -- the record is written this long after the start
EB.FROM_OUTSIDE = 45 * 60                       -- ... by an officer who is not in the group

local S = Schema
local STAMP = S.Int(0, 2 ^ 40)
local TIERS = S.List(S.Obj({ d = S.Int(1, 60), b = S.Int(1, 100) }), 8)
EB.SCHEMA = S.Obj({ u = STAMP, on = S.Bool(), t = TIERS, nr = S.Opt(S.List(S.Tag(), 8)), nk = S.Opt(S.List(S.Tag(), 8)),
    nf = S.Opt(S.Bool()) })
-- What a friend of the guild is told ("gev" field eb): only while it is on, and for them.
EB.FRIEND_SCHEMA = S.Obj({ t = TIERS, nk = S.Opt(S.List(S.Tag(), 8)) })
EB.LOG_SCHEMA = S.Obj({ u = STAMP, ev = S.Str(80, "^.+#%d+$"), at = STAMP, k = S.Tag(), t = S.Text(48),
    g = S.Opt(S.Bool()),                         -- written from inside the group: s is known
    e = S.List(S.Obj({ k = S.Str(64), n = S.Text(48), c = S.Opt(S.Str(16, "^%u+$")),
        f = S.Opt(STAMP), w = S.Opt(STAMP),      -- Going since, taken back at
        s = S.Opt(S.Bool()),                     -- seen in the group
        r = S.Opt(S.Bool()),                     -- in reserve: the leader did not pick them
        fr = S.Opt(S.Bool()) }), 80) })          -- friend of the guild
Replica.Kind("esb", { schema = EB.SCHEMA, max = 60 })
Replica.Kind("esl", { schema = EB.LOG_SCHEMA, max = 600, officers = true, days = EB.DAYS,
    idOk = function(id, author)
        return id:sub(1, #author + 1) == author .. "|" and id:sub(#author + 2):find("^%d+@%d+$") ~= nil
    end })

local function isIn(list, v) for _, x in ipairs(list or {}) do if x == v then return true end end return false end
local function isOfficer()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end
EB.CanEdit = isOfficer

----------------------------------------------------------------------
-- Settings
----------------------------------------------------------------------
-- { on, t = tiers (most days first), nr, nk, nf, u, by }
local current
function EB.Get()
    if current then return current end
    local best
    for _, rec in Replica.Each("esb") do
        if ns.Rules.Trusted(rec.a) and (not best or rec.d.u > best.d.u) then best = rec end
    end
    local d = best and best.d or { on = false, t = EB.DEFAULT_TIERS }
    current = { on = d.on == true, t = EB.CleanTiers(d.t), nr = Util.Copy(d.nr or {}), nk = Util.Copy(d.nk or {}),
        nf = d.nf == true, u = d.u or 0, by = best and best.a or nil }
    return current
end

-- Most days first, one bonus per number of days (the highest).
function EB.CleanTiers(list)
    local by, out = {}, {}
    for _, x in ipairs(list or {}) do
        local d, b = math.floor(tonumber(x.d) or 0), math.floor(tonumber(x.b) or 0)
        if d >= 1 and b >= 1 then by[d] = math.max(by[d] or 0, b) end
    end
    for d, b in pairs(by) do out[#out + 1] = { d = d, b = b } end
    table.sort(out, function(x, y) return x.d > y.d end)
    while #out > EB.MAX_TIERS do out[#out] = nil end
    return out
end

-- Officers save everything at once: o = { on, t, nr, nk, nf }.
function EB.Save(o)
    if not isOfficer() then return nil, "Only officers can change the early sign-up bonus." end
    local t = EB.CleanTiers(o.t)
    if o.on and #t == 0 then return nil, "Add at least one step first." end
    local d = Schema.Validate(EB.SCHEMA, { u = math.max(Util.Now(), EB.Get().u + 1), on = o.on == true, t = t,
        nr = #(o.nr or {}) > 0 and o.nr or nil, nk = #(o.nk or {}) > 0 and o.nk or nil, nf = o.nf or nil })
    if not d then return nil, "Invalid value." end
    Replica.Publish("esb", d)
    return true
end

-- What friends of the guild are told, or nil.
function EB.ForFriends()
    local c = EB.Get()
    if not c.on or c.nf or #c.t == 0 then return nil end
    return { t = c.t, nk = #c.nk > 0 and c.nk or nil }
end

----------------------------------------------------------------------
-- How much, for whom
----------------------------------------------------------------------
-- Whole days between two moments, on the server's calendar.
function EB.DaysBefore(from, at)
    return math.floor((Util.DayStart(at) - Util.DayStart(from)) / 86400 + 0.5)
end

-- The bonus of someone Going since `from` to an event at `at`.
function EB.Points(tiers, from, at)
    if not from or from > at then return 0 end
    local days = EB.DaysBefore(from, at)
    for _, x in ipairs(tiers) do if days >= x.d then return x.b end end
    return 0
end

-- The best step still within reach: its bonus, and the last day to sign up (noon).
function EB.Next(tiers, at, now)
    local days = EB.DaysBefore(now or Util.Now(), at)
    for _, x in ipairs(tiers) do
        if days >= x.d then return x.b, Util.DayStart(at) + 43200 - x.d * 86400 end
    end
    return nil
end

-- One line for the player on an event, or nil: cfg = Get() or what a friend was told,
-- kind, at; from = Going since (nil when not Going). Second value: a colour.
function EB.Line(cfg, kind, at, from, now)
    now = now or Util.Now()
    if not cfg or cfg.on == false or not isIn(EB.KINDS, kind) or isIn(cfg.nk, kind) then return nil end
    if from then
        local b = EB.Points(cfg.t, from, at)
        if b > 0 then return string.format(ns.L["Early sign-up: +%d on your item rolls."], b), "success" end
        return ns.L["No early sign-up bonus: you signed up too late for it."], "muted"
    end
    if now >= at then return nil end
    local b, day = EB.Next(cfg.t, at, now)
    if not b then return nil end
    return string.format(ns.L["Answer \"I'm in\" by %s: +%d on your item rolls."], Util.Day(day, true), b), "goldPale"
end

-- The bonus of a player who rolls ("Ana Costa" or "Ana", as the chat writes it)
-- during an event. roll: sr | ms | os | free.
function EB.For(ev, name, roll)
    local c = EB.Get()
    if not (c.on and ev and name) or not isIn(EB.KINDS, ev.kind) or isIn(c.nk, ev.kind) then return 0 end
    if isIn(c.nr, roll == "free" and "os" or roll) then return 0 end
    local key = Util.CharKey(name)
    local p = key and ns.Players.OfChar(key)
    local first = Util.Lower((name:match("^([^%s%-]+)")) or name)
    local found, short, n = nil, nil, 0
    for _, x in ipairs(ev.going) do
        if x.key == key or (p and x.player == p.id) or isIn(x.chars, key) then found = x; break end
        if Util.Lower((x.name:match("^([^%s%-]+)")) or x.name) == first then short, n = x, n + 1 end
    end
    -- The first name alone counts only when the chat gave no more, and one player has it.
    local bare = not name:find("[%s%-]")
    found = found or (bare and n == 1 and short) or nil
    if not found or (found.guest and c.nf) then return 0 end
    return EB.Points(c.t, found.from, ev.at)
end

-- Does anyone Going get a bonus on this roll? (Not a member on trial in a full guild raid: no roll, D137.)
function EB.Any(ev, roll)
    for _, x in ipairs(ev and ev.going or {}) do
        if EB.For(ev, x.name, roll) > 0 and not ns.Trial.Blocks(x.name) then return true end
    end
    return false
end

----------------------------------------------------------------------
-- The officers' record: signed up, withdrew, did not come
----------------------------------------------------------------------
local seen = {}                     -- [event@start] = { [character key or player id] = true }: my group, this session
EB._seen = seen

local function occ(ev) return ev.key .. "@" .. ev.at end

-- Everyone in my group (me too) as character keys.
local function groupKeys()
    local out = {}
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    if not Util.Readable(n) or (tonumber(n) or 0) < 2 then return out end
    out[1] = ns.Transport.MyKey()
    local raid = IsInRaid and IsInRaid()
    for i = 1, raid and n or n - 1 do
        local name = Util.UnitName((raid and "raid" or "party") .. i)
        local key = name and Util.CharKey(name)
        if key and key ~= out[1] then out[#out + 1] = key end
    end
    return out
end

local function here(set, x)
    if set[x.k or x.key] or (x.player and set[x.player]) then return true end
    for _, k in ipairs(x.chars or {}) do if set[k] then return true end end
    return false
end

-- Look at my group during an event: at least 2 players who signed up, besides me.
local function look(ev)
    local set, n = {}, 0
    for _, key in ipairs(groupKeys()) do
        set[key] = true
        local p = ns.Players.OfChar(key)
        if p then set[p.id] = true end
    end
    local me = ns.Transport.MyKey()
    for _, x in ipairs(ev.going) do if x.key ~= me and here(set, x) then n = n + 1 end end
    if n < 2 then return end
    local all = seen[occ(ev)] or {}
    seen[occ(ev)] = all
    for k in pairs(set) do all[k] = true end
end

-- For the officers, on the event itself (D156): who was Going and said Can't since, the
-- latest first. Those now Maybe or Bench stay in ev.maybe, with their own `out`.
function EB.Withdrawn(ev)
    local out = {}
    if not (ev and isOfficer()) then return out end
    for _, x in ipairs(ev.no) do if x.out then out[#out + 1] = x end end
    table.sort(out, function(a, b)
        if a.out ~= b.out then return a.out > b.out end
        return a.name < b.name
    end)
    return out
end

-- "Signed up Tue Dec 22, 8:00 PM (7 days before)" and the same for a withdrawal, as lines.
function EB.History(x, at)
    local function when(t)
        local day = string.format("%s, %s %s", Util.Day(t, true), Util.Clock(t), ns.L["server time"])
        if t > at then return string.format(ns.L["%s (after the start)"], day) end
        local n = EB.DaysBefore(t, at)
        return string.format(n == 0 and ns.L["%s (the same day)"] or n == 1 and ns.L["%s (1 day before)"]
            or ns.L["%s (%d days before)"], day, n)
    end
    local lines = {}
    if x.from then lines[1] = string.format(ns.L["Signed up: %s"], when(x.from)) end
    if x.out then lines[#lines + 1] = string.format(ns.L["Withdrew: %s"], when(x.out)) end
    return lines
end

-- The people of an event's record, from its answers.
local function people(ev, set)
    local out = {}
    for _, bucket in ipairs({ ev.going, ev.maybe, ev.no }) do
        for _, x in ipairs(bucket) do
            -- Taken back after the start: they were Going when it began.
            local out0 = bucket ~= ev.going and x.out and x.out <= ev.at and x.out or nil
            if (bucket == ev.going or x.out) and #out < 80 then
                out[#out + 1] = { k = x.key, n = Util.CleanText(x.name, 48), f = x.from, w = out0,
                    c = type(x.class) == "string" and x.class:match("^%u+$") and #x.class <= 16 and x.class or nil,
                    s = set and here(set, x) or nil, r = ev.picks and bucket == ev.going and not x.picked or nil,
                    fr = x.guest or nil }
            end
        end
    end
    return out
end

-- Every record of one event put together (several officers may write it), by event and start.
local function merged()
    local by = {}
    for _, rec in Replica.Each("esl") do
        if ns.Rules.Trusted(rec.a) then
            local d = rec.d
            local id = d.ev .. "@" .. d.at
            local m = by[id]
            if not m then m = { ev = d.ev, at = d.at, kind = d.k, title = d.t, u = -1, by = {}, seen = {} }; by[id] = m end
            m.grouped = m.grouped or d.g == true
            for _, x in ipairs(d.e) do
                if x.s then m.seen[x.k] = true end
                if not m.by[x.k] or d.u > m.u then m.by[x.k] = x end
            end
            m.u = math.max(m.u, d.u)
        end
    end
    return by
end

-- Once a minute on an officer's client: write what is missing about the events under way.
function EB._Track()
    if not (Guild.InGuild() and isOfficer()) then return end
    local now, me, known = Util.Now(), ns.Transport.MyKey(), nil
    for _, ev in ipairs(ns.Events.List()) do
        if not ev.cancelled and isIn(EB.KINDS, ev.kind) and now >= ev.at then
            look(ev)
            local set = seen[occ(ev)]
            if now >= ev.at + (set and EB.FIRST_LOOK or EB.FROM_OUTSIDE) and Replica.Settled() then
                known = known or merged()
                local m = known[occ(ev)]
                local list = people(ev, set)
                local need = not m or (set ~= nil and not m.grouped)
                for _, x in ipairs(m and list or {}) do if x.s and not m.seen[x.k] then need = true end end
                if need and #list > 0 then
                    Replica.Publish("esl", { u = now, ev = ev.key, at = ev.at, k = ev.kind, t = Util.CleanText(ev.title, 48),
                        g = set and true or nil, e = list }, string.format("%s|%.0f@%d", me, Util.Adler32(ev.key), ev.at))
                end
            end
        end
    end
end

-- One line per player, the most sign-ups first: { name, class, guest, n (events),
-- early (with a bonus at today's steps), left (withdrew), absent, list = { { title, at,
-- days, bonus, state } } }; state = came | absent | left | reserve | unknown.
function EB.Record()
    local cfg, players, out = EB.Get(), {}, {}
    for _, m in pairs(merged()) do
        local conf = ns.Attendance.Of(m.ev, m.at)
        local there = {}
        for _, k in ipairs(conf and conf.present or {}) do
            there[k] = true
            local p = ns.Players.OfChar(k)
            if p then there[p.id] = true end
        end
        for _, x in pairs(m.by) do
            local p = not x.fr and ns.Players.OfChar(x.k) or nil
            local id = p and p.id or x.k
            local r = players[id]
            if not r then
                r = { name = x.n, class = x.c, guest = x.fr, n = 0, early = 0, left = 0, absent = 0, last = 0, list = {} }
                players[id] = r
                out[#out + 1] = r
            end
            local state = "unknown"
            if x.w then state = "left"
            elseif x.r then state = "reserve"
            elseif conf and not x.fr then state = (there[x.k] or there[id]) and "came" or "absent"
            elseif m.grouped then state = m.seen[x.k] and "came" or "absent" end
            local b = not x.w and EB.Points(cfg.t, x.f, m.at) or 0
            r.n = r.n + 1
            if b > 0 then r.early = r.early + 1 end
            if state == "left" then r.left = r.left + 1 elseif state == "absent" then r.absent = r.absent + 1 end
            if m.at > r.last then r.last, r.name, r.class = m.at, x.n, x.c or r.class end
            r.list[#r.list + 1] = { title = m.title, at = m.at, days = x.f and math.max(0, EB.DaysBefore(x.f, m.at)) or nil,
                bonus = b, state = state, from = x.f, out = x.w }
        end
    end
    for _, r in ipairs(out) do table.sort(r.list, function(a, b) return a.at > b.at end) end
    table.sort(out, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.name < b.name
    end)
    return out
end

function EB:OnEnable()
    local function changed() current = nil; Bus.Emit("EarlyBonus.Changed") end
    Bus.On("Replica.Changed", function(_, kind) if kind == "esb" or kind == "esl" or kind == "rules" then changed() end end)
    Bus.On("Guild.Changed", changed)
    Bus.On("Attendance.Changed", function() Bus.Emit("EarlyBonus.Changed") end)
    ns.Ticker(60, function() pcall(EB._Track) end)
end
