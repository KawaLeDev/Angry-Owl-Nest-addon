----------------------------------------------------------------------
-- Angry Owl Nest - Teams: rosters made by the officers (D127, Kawa 2026-12-23)
--
-- "Barrow Deeps 1", "Team Night"...: a name, a type (PvE, PvP, RP), the usual
-- days and hours if any, players and a few reserves. A character is in at most
-- one team per type. An event can be for a team (Modules/Events.lua, field tm):
-- the team's players get the first seats, everyone else may still sign up, as
-- a reserve. The leader's own picks (Modules/Picks.lua) always decide in the end.
--
--   "team"  one record per team an officer saved last, "<officer>#<slot>":
--           { u, id = when the team was made, n = name, k = type, d = days
--             (1 = Monday), h / e = start / end in minutes (server time),
--             m = players { c = character, r = role, b = reserve, n = name of a
--             friend of the guild }, x = deleted }.
--           Any officer changes any team: the newest record of a team wins.
--           Confirmed copies only (Replica.CONFIRMED_ONLY).
--
-- An officer who steps down or leaves: another officer's add-on takes over the
-- teams they saved, as it saw them while they were an officer.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Events = ns.Events
local Teams = ns:Module("Teams", { deps = { "Replica", "Players", "Rules", "Events", "Export" } })
ns.Teams = Teams

Teams.TYPES = { "pve", "pvp", "rp" }
Teams.LABEL = { pve = "PvE", pvp = "PvP", rp = "RP" }
-- Players with these tags come first when a team of that type is built.
Teams.TAGS = { pve = { "raider", "pve" }, pvp = { "pvp" }, rp = { "rp" } }
-- The type listed first for each kind of event (the others can be chosen too).
Teams.KIND_TYPE = { raid = "pve", dungeon = "pve", farm = "pve", pvp = "pvp", other = "rp" }
Teams.NAME_MAX = 24
Teams.MAX = 12                     -- teams in the guild
Teams.PLAYERS_MAX = 40
Teams.RESERVES_MAX = 10
Teams.SLOTS = 20                   -- records one officer can hold
Teams.DAY = 24 * 60

local S = Schema
local STAMP = S.Int(0, 2 ^ 40)
Teams.SCHEMA = S.Obj({ u = STAMP, id = STAMP, n = S.Text(Teams.NAME_MAX), k = S.Tag(),
    d = S.Opt(S.List(S.Int(1, 7), 7)), h = S.Opt(S.Int(0, Teams.DAY - 1)), e = S.Opt(S.Int(0, Teams.DAY - 1)),
    m = S.List(S.Obj({ c = S.Str(64), r = S.Opt(S.Tag()), b = S.Opt(S.Bool()), n = S.Opt(S.Text(48)) }), 60),
    x = S.Opt(S.Bool()) })
local function slotOf(id, author)
    local n = type(id) == "string" and id:sub(1, #author + 1) == author .. "#" and tonumber(id:match("#(%d+)$"))
    return n and id == author .. "#" .. n and n >= 1 and n <= Teams.SLOTS and n or nil
end
Replica.Kind("team", { schema = Teams.SCHEMA, max = 200, idOk = function(id, author) return slotOf(id, author) ~= nil end })

local function isIn(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end

local function guildTable()
    local name = Guild.Name()
    return name and Store.Guild(name) or nil
end
local function mine()
    local g = guildTable()
    if not g then return nil end
    if type(g.teams) ~= "table" then g.teams = {} end
    return g.teams
end

function Teams.CanEdit()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

----------------------------------------------------------------------
-- Reading
----------------------------------------------------------------------
local cache
local function invalidate()
    cache = nil
    Events._Invalidate()
    Bus.Emit("Teams.Changed")
end

-- The newest record of each team, deleted ones too: { [id] = { a = officer, d = data } }.
local function newest()
    local best = {}
    for _, rec in Replica.Each("team") do
        local d = rec.d
        local b = best[d.id]
        if Guild.IsOfficer(rec.a) and (not b or d.u > b.d.u or (d.u == b.d.u and rec.a < b.a)) then best[d.id] = rec end
    end
    return best
end

local function build()
    local list, byId = {}, {}
    for id, rec in pairs(newest()) do
        local d = rec.d
        if not d.x then
            local t = { id = id, name = d.n, type = isIn(Teams.TYPES, d.k) and d.k or "pve", days = d.d or {},
                from = d.h, to = d.e, u = d.u, by = rec.a, players = {}, of = {} }
            for _, p in ipairs(d.m) do
                -- Those who left the guild are out; a friend of the guild carries their name.
                if (Guild.IsMember(p.c) or (p.n and not ns.Rules.Revoked(p.c))) and not t.of[p.c] then
                    local x = { key = p.c, role = isIn(Events.ROLES, p.r or "") and p.r or nil, reserve = p.b == true,
                        friend = not Guild.IsMember(p.c) and p.n or nil }
                    t.players[#t.players + 1] = x
                    t.of[p.c] = { reserve = x.reserve, n = #t.players }
                end
            end
            list[#list + 1] = t
            byId[id] = t
        end
    end
    table.sort(list, function(a, b)
        if a.name ~= b.name then return Util.Lower(a.name) < Util.Lower(b.name) end
        return a.id < b.id
    end)
    local my = {}
    for _, c in ipairs(Events.MyChars()) do
        for _, t in ipairs(list) do if t.of[c.key] then my[t.id] = my[t.id] or c.key end end
    end
    cache = { list = list, byId = byId, my = my }
    return cache
end
local function ensure() return cache or build() end

-- Every team, by name: { id, name, type, days, from, to, u, by, players = { { key, role, reserve, friend } } }.
function Teams.All() return ensure().list end
function Teams.Get(id) return id and ensure().byId[id] or nil end

-- "main", "res" (a reserve of the team) or nil.
function Teams.Standing(team, key)
    local x = team and team.of[key]
    return x and (x.reserve and "res" or "main") or nil
end
-- My character in this team (a member's key), or nil.
function Teams.MyChar(team) return team and ensure().my[team.id] or nil end

-- Is this event for a team I am not in? Not when I signed up to it or posted it.
function Teams.Other(ev)
    return (ev.team and not Teams.MyChar(ev.team) and not ev.mine and not Events.Signed(ev.myAnswer)) or false
end
-- My team's events first, then those for everyone, then the other teams'.
function Teams.Rank(ev)
    if not ev.team then return 2 end
    return Teams.MyChar(ev.team) and 1 or (Teams.Other(ev) and 3 or 2)
end

-- How many of each role, reserves apart: { n, reserves, tank, heal, dps }.
function Teams.Count(players)
    local out = { n = 0, reserves = 0, tank = 0, heal = 0, dps = 0 }
    for _, p in ipairs(players) do
        if p.reserve then out.reserves = out.reserves + 1
        else
            out.n = out.n + 1
            if p.role then out[p.role] = out[p.role] + 1 end
        end
    end
    return out
end

----------------------------------------------------------------------
-- An event for a team: who has a seat (Modules/Events.lua, one night's lists)
----------------------------------------------------------------------
-- Sets ev.team, and on each sign-up x.team = "main" / "res" / nil. Until the leader
-- picks: x.seat = true for the team's players who said yes, in the team's order, as
-- many as there are seats; false for the others. ev.seated = how many, ev.mySeat = "in" / "res".
-- (false, not nil: a later week's copy must not show this week's.)
function Teams.Seat(ev, myPlayer)
    local team = Teams.Get(ev.teamId)
    ev.team, ev.seated, ev.mySeat = team or false, 0, false
    if not team then return end
    local first = {}
    for _, bucket in ipairs({ ev.going, ev.maybe }) do
        for _, x in ipairs(bucket) do
            x.team = Teams.Standing(team, x.key)
            if bucket == ev.going and x.team == "main" then first[#first + 1] = x end
        end
    end
    if ev.picks then return end
    table.sort(first, function(a, b) return team.of[a.key].n < team.of[b.key].n end)
    for i, x in ipairs(first) do
        if not ev.max or i <= ev.max then x.seat = true; ev.seated = ev.seated + 1 end
    end
    for _, bucket in ipairs({ ev.going, ev.maybe }) do
        for _, x in ipairs(bucket) do
            x.seat = x.seat or false
            if x.player == myPlayer then ev.mySeat = x.seat and "in" or "res" end
        end
    end
end

----------------------------------------------------------------------
-- The usual days and hours (server time, like the availability grid)
----------------------------------------------------------------------
-- The next start of the team's usual hour, in server seconds; nil without an hour.
function Teams.Next(team, now)
    if not (team and team.from) then return nil end
    now = now or Util.Now()
    local off = ns.Availability.ServerOffset() * 60
    local day = math.floor((now + off) / 86400)
    for n = 0, 7 do
        local wday = (day + n + 3) % 7 + 1                 -- 1 January 1970 was a Thursday
        local at = (day + n) * 86400 + team.from * 60 - off
        if at > now and (#team.days == 0 or isIn(team.days, wday)) then return at end
    end
    return nil
end

-- "Mon, Wed, 8:00 PM to 11:00 PM (server time)", or nil when nothing is set.
Teams.DAYS = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" }
function Teams.WhenText(team)
    local L, parts = ns.L, {}
    local days = {}
    for d = 1, 7 do if isIn(team.days, d) then days[#days + 1] = L[Teams.DAYS[d]] end end
    if #days > 0 then parts[1] = table.concat(days, ", ") end
    local function clock(m) return Util.HourText(math.floor(m / 60), m % 60) end
    if team.from then
        parts[#parts + 1] = (team.to and string.format(L["%s to %s"], clock(team.from), clock(team.to)) or clock(team.from))
            .. " " .. L["(server time)"]
    end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

----------------------------------------------------------------------
-- Building a team (officers)
----------------------------------------------------------------------
-- The role a character plays: the spec picked by hand, else the talents read by the add-on.
function Teams.RoleOf(key)
    local p = ns.Players.OfChar(key)
    local info = ns.Players.CharInfo(key)
    local manual = ns.Players.ManualSpecs(key, p and p.chars)
    local sp = manual[1] and ns.Characters.SpecOf(info.class, manual[1]) or info.spec
    return type(sp) == "table" and isIn(Events.ROLES, sp.r or "") and sp.r or nil
end

-- Who else has this character for the same type: the other team, or nil.
function Teams.Elsewhere(key, kind, id)
    for _, t in ipairs(Teams.All()) do
        if t.type == kind and t.id ~= id and t.of[key] then return t end
    end
    return nil
end

-- The characters that can join a team of this type: those with a matching tag first,
-- then online, highest level, name; the friends of the guild after them.
-- { key, name, class, level, online, role, tag, friend, other = the team that already has them }
function Teams.Candidates(kind, query, id)
    local q = query and query ~= "" and Util.Lower(query) or nil
    local out = {}
    for _, p in pairs(ns.Players.All()) do
        for _, key in ipairs(p.chars) do
            if Guild.IsMember(key) and (not q or key:find(q, 1, true) or (p.nick and Util.Lower(p.nick):find(q, 1, true))) then
                local info, tag = ns.Players.CharInfo(key), nil
                for _, t in ipairs(Teams.TAGS[kind] or {}) do
                    if not tag and isIn((p.charTags or {})[key] or {}, t) then tag = t end
                end
                out[#out + 1] = { key = key, name = info.name, class = info.class, level = info.level, online = info.online or false,
                    tag = tag, other = Teams.Elsewhere(key, kind, id) }
            end
        end
    end
    -- A friend's low-level alts only come up in a search (D134).
    for _, f in ipairs(ns.Guests and ns.Guests.Friends(not q) or {}) do
        local name = Util.DisplayName(f.name) or f.name
        if not q or f.key:find(q, 1, true) or Util.Lower(name):find(q, 1, true) then
            out[#out + 1] = { key = f.key, name = name, class = f.class, level = f.level, online = false,
                friend = name, other = Teams.Elsewhere(f.key, kind, id) }
        end
    end
    table.sort(out, function(a, b)
        if (a.other ~= nil) ~= (b.other ~= nil) then return b.other ~= nil end
        if (a.friend ~= nil) ~= (b.friend ~= nil) then return b.friend ~= nil end
        if (a.tag ~= nil) ~= (b.tag ~= nil) then return a.tag ~= nil end
        if a.online ~= b.online then return a.online end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
        return a.name < b.name
    end)
    return out
end

-- Put a team's data in one of my records and send it. A record of mine is free again
-- when another officer's is newer, or when it only says that a team nobody else holds is gone.
local function write(d)
    local me, t = ns.Transport.MyKey(), mine()
    if not (me and t) then return false end
    -- Files lost: my own teams may still be on their way back from the guild (D51).
    if next(t) == nil and not Replica.Settled() then return false, "You just logged in: wait a minute, then save again." end
    local best, others = newest(), {}
    for _, rec in Replica.Each("team") do if rec.a ~= me then others[rec.d.id] = true end end
    local slot, free
    for n = 1, Teams.SLOTS do
        local o = t[n]
        if type(o) ~= "table" then free = free or n
        elseif o.id == d.id then slot = n
        elseif (best[o.id] and best[o.id].a ~= me) or (o.x and not others[o.id]) then free = free or n end
    end
    slot = slot or free
    if not slot then return false end
    t[slot] = d
    Replica.Publish("team", d, me .. "#" .. slot)
    invalidate()
    return true
end

-- Save a team: { id (nil = new), u (of the version opened), name, type, days, from, to, players }.
-- Returns its id, or nil and an error key.
function Teams.Save(o)
    if not Teams.CanEdit() then return nil, "Only officers can change the teams." end
    local name = Util.CleanText(o.name or "", Teams.NAME_MAX)
    if name == "" then return nil, "Give the team a name." end
    if not isIn(Teams.TYPES, o.type) then return nil, "Pick PvE, PvP or RP." end
    local old = o.id and Teams.Get(o.id)
    if o.id and not old then return nil, "Another officer deleted this team." end
    if old and o.u and old.u ~= o.u then return nil, "Another officer just changed this team: click Cancel, then open it again." end
    if not old and #Teams.All() >= Teams.MAX then return nil, "Too many teams: delete one first." end
    local id = o.id or Util.Now()
    for _, t in ipairs(Teams.All()) do
        if t.id ~= o.id and Util.Lower(t.name) == Util.Lower(name) then return nil, "Another team has this name." end
    end
    -- (deleted teams keep their number)
    if not o.id then
        local known = newest()
        while known[id] do id = id + 1 end
    end
    local list, seen, n, r = {}, {}, 0, 0
    for _, p in ipairs(o.players or {}) do
        if not seen[p.key] then
            local other = Teams.Elsewhere(p.key, o.type, o.id)
            if other then
                return nil, string.format(ns.L["%s is already in %s. One team per type for each character."],
                    p.friend or ns.Players.CharInfo(p.key).name or Events._NameOf(p.key), other.name)
            end
            seen[p.key] = true
            if p.reserve then r = r + 1 else n = n + 1 end
            list[#list + 1] = { c = p.key, r = p.role, b = p.reserve or nil, n = p.friend }
        end
    end
    if n > Teams.PLAYERS_MAX then return nil, "40 players at most." end
    if r > Teams.RESERVES_MAX then return nil, "10 reserves at most." end
    local days = {}
    for d = 1, 7 do if isIn(o.days or {}, d) then days[#days + 1] = d end end
    local d = Schema.Validate(Teams.SCHEMA, { u = math.max(Util.Now(), old and old.u + 1 or 0), id = id, n = name, k = o.type,
        d = #days > 0 and days or nil, h = o.from, e = o.from and o.to or nil, m = list })
    if not d then return nil, "Could not save: try again." end
    local ok, err = write(d)
    if not ok then return nil, err or "Could not save: try again." end
    return id
end

-- Delete a team. Its events stay, open to everyone.
function Teams.Remove(id)
    if not Teams.CanEdit() then return nil, "Only officers can change the teams." end
    local t = Teams.Get(id)
    if not t then return true end
    local ok, err = write({ u = math.max(Util.Now(), t.u + 1), id = id, n = t.name, k = t.type, m = {}, x = true })
    if not ok then return nil, err or "Could not save: try again." end
    return true
end

----------------------------------------------------------------------
-- An officer who steps down: the teams they saved stay
----------------------------------------------------------------------
-- My add-on (I am an officer) keeps a copy of each team as its officer saved it; when
-- nobody still an officer holds that team, I send it again under my name.
function Teams._TakeOver()
    local g = guildTable()
    if not (g and Teams.CanEdit() and Replica.Settled()) or Guild.Count() == 0 then return end
    if type(g.teamCopies) ~= "table" then g.teamCopies = {} end
    local copies, best = g.teamCopies, newest()
    for id, rec in pairs(best) do
        if not (copies[id] and copies[id].u >= rec.d.u) then copies[id] = Util.Copy(rec.d) end
    end
    local again = {}
    for id, c in pairs(copies) do
        local b = best[id]
        if not b or b.d.u < c.u then
            local d = Schema.Validate(Teams.SCHEMA, Util.Copy(c))
            -- (A deleted team is only told again when an older version of it would come back.)
            if d and (b or not d.x) then again[#again + 1] = d else copies[id] = nil end
        end
    end
    for _, d in ipairs(again) do write(d) end
end

----------------------------------------------------------------------
-- Telling me: I am in a team. Once per team, also after a login.
----------------------------------------------------------------------
function Teams.Tell()
    local a = Store.Account()
    if not ns.Transport.MyKey() or Guild.Count() == 0 then return end
    local old, new = type(a.teamTold) == "table" and a.teamTold or {}, {}
    for _, t in ipairs(Teams.All()) do
        local key = Teams.MyChar(t)
        if key then
            new[t.id] = true
            if not old[t.id] and t.by ~= ns.Transport.MyKey() then
                Events._notify(string.format(ns.L["%s is in the team %s now. See Guild > Teams."],
                    ns.Players.CharInfo(key).name or key, t.name))
            end
        end
    end
    a.teamTold = new
end

-- My own records, back from the guild after a lost SavedVariables (D51).
Replica.OnRestore("team", function(id, data)
    local me, t = ns.Transport.MyKey(), mine()
    local n = me and t and slotOf(id, me)
    if n and Replica.TakeBack(t, n, data) then invalidate() end
end)

----------------------------------------------------------------------
-- Export section "teams"
----------------------------------------------------------------------
ns.Export.Section("teams", function()
    local Json = ns.Json
    local list = Json.Array()
    for i, t in ipairs(Teams.All()) do
        local players = Json.Array()
        for j, p in ipairs(t.players) do
            players[j] = { character = Util.Slug(p.key), role = p.role or Json.null, reserve = p.reserve, guest = p.friend ~= nil }
        end
        list[i] = { id = t.id, name = t.name, type = t.type, days = Json.Array({ unpack(t.days) }),
            from_minutes = t.from or Json.null, to_minutes = t.to or Json.null, players = players }
    end
    return list
end)

function Teams:OnEnable()
    local ready = false
    local function soon()
        if ready then ns.Coalesce("teams.after", 5, function() Teams._TakeOver(); Teams.Tell() end) end
    end
    Bus.On("Replica.Changed", function(_, kind) if kind == "team" then invalidate(); soon() end end)
    Bus.On("Guild.Changed", function() cache = nil; soon() end)
    Bus.On("Rules.Changed", function() cache = nil end)
    Bus.On("Characters.Updated", function() cache = nil end)
    ns.After(Replica.SETTLE + 5, function() ready = true; soon() end)
end
