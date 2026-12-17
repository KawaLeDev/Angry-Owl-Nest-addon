----------------------------------------------------------------------
-- Angry Owl Nest - Availability
--
-- Each player paints their usual week: 7 days x 24 hours, each hour
-- "no", "if needed" or "yes". Like the banlist, it is account-wide (one
-- grid for all my characters) and shared with the guild as an "avail"
-- record, the author's own word.
--
-- Hours are SERVER hours (Kawa 2026-12-12, D68: "we use server time as
-- reference"), stored with the server's UTC offset, so every player paints
-- and reads the same clock. Records from older builds (the player's local
-- hours with their own offset) still line up through the offset. Days start
-- on Monday.
--
-- This module only collects. Export() gives the whole guild's grids as JSON
-- for processing outside the game (Claude Code, a spreadsheet, the bot).
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Availability = ns:Module("Availability", { deps = { "Replica", "Players", "Export" } })
ns.Availability = Availability

Availability.DAYS = { "mon", "tue", "wed", "thu", "fri", "sat", "sun" }
Availability.HOURS = 24
Availability.CELLS = 7 * 24
Availability.NO, Availability.MAYBE, Availability.YES = 0, 1, 2
Availability.NOTE_MAX = 80
local EMPTY = string.rep("0", 7 * 24)

local S = Schema
Availability.SCHEMA = S.Obj({
    u = S.Int(0, 2 ^ 40),                                        -- when saved
    tz = S.Int(-14 * 60, 14 * 60),                               -- UTC offset in minutes
    g = S.Str(7 * 24, "^[012]+$"),                               -- the grid, day by day
    n = S.Opt(S.Text(Availability.NOTE_MAX)),
})
Replica.Kind("avail", { schema = Availability.SCHEMA, max = 800 })

local function valid(rec)
    return rec and #rec.g == Availability.CELLS
end

----------------------------------------------------------------------
-- Time
----------------------------------------------------------------------
-- My UTC offset in minutes, from the computer's clock.
function Availability.LocalOffset(t)
    if not (date and time) then return 0 end
    t = t or time()
    local here, utc = date("*t", t), date("!*t", t)
    utc.isdst = here.isdst
    local off = math.floor((time(here) - time(utc)) / 60 + 0.5)
    return math.max(-14 * 60, math.min(14 * 60, off))
end

-- The server's UTC offset in minutes (to the quarter hour): the clock the
-- grid uses. C_DateAndTime.GetServerTimeLocal (Forever 1.60.1 has it) minus
-- GetServerTime; else GetGameTime against UTC; else my own offset.
function Availability.ServerOffset()
    local off
    local D = C_DateAndTime
    if D and D.GetServerTimeLocal and GetServerTime then
        local ok, sl = pcall(D.GetServerTimeLocal)
        local utc = GetServerTime()
        if ok and type(sl) == "number" and type(utc) == "number" then off = (sl - utc) / 60 end
    end
    if not off and GetGameTime and date then
        local h, m = GetGameTime()
        local u = date("!*t")
        if type(h) == "number" and type(m) == "number" then
            off = (h * 60 + m) - (u.hour * 60 + u.min)
            if off > 14 * 60 then off = off - 1440 elseif off < -12 * 60 then off = off + 1440 end
        end
    end
    if not off then return Availability.LocalOffset() end
    off = math.floor(off / 15 + 0.5) * 15
    return math.max(-14 * 60, math.min(14 * 60, off))
end

-- Cell index (1..168) of day d (1 = Monday) and hour h (0..23).
function Availability.Cell(d, h) return (d - 1) * 24 + h + 1 end

----------------------------------------------------------------------
-- Mine (account-wide)
----------------------------------------------------------------------
local function mine()
    local a = Store.Account()
    local clean = type(a.avail) == "table" and Schema.Validate(Availability.SCHEMA, a.avail)
    if not valid(clean) then clean = { u = 0, tz = Availability.ServerOffset(), g = EMPTY } end
    a.avail = clean
    return clean
end
Availability.Mine = mine

-- Has my week been filled in (saved with at least one hour)? The first-open
-- gate (Window.Gate) waits for it.
function Availability.Filled()
    local m = mine()
    return m.u > 0 and m.g:find("[12]") ~= nil
end

-- My grid, back from the guild after a lost SavedVariables (D51).
Replica.OnRestore("avail", function(_, data)
    local a = Store.Account()
    mine()
    if valid(data) and Replica.TakeBack(a, "avail", data) then Bus.Emit("Availability.Changed") end
end)

-- Save my grid (a 168-character string of 0/1/2) and note, and share them.
function Availability.Save(grid, note)
    if type(grid) ~= "string" or #grid ~= Availability.CELLS or not grid:find("^[012]+$") then return false end
    local m = mine()
    note = Util.CleanText(note or "", Availability.NOTE_MAX)
    m.g, m.n = grid, (note ~= "" and note or nil)
    m.tz = Availability.ServerOffset()
    m.u = math.max(Util.Now(), m.u + 1)
    Bus.Emit("Availability.Changed")
    if Guild.InGuild() then Replica.Publish("avail", m)
    elseif ns.Guests and #ns.Guests.State().contacts > 0 then ns.Guests.Refresh() end   -- a friend: sent with my next question
    return true
end

----------------------------------------------------------------------
-- The guild's grids
----------------------------------------------------------------------
-- One entry per player: the newest grid among their characters.
function Availability.All()
    local best = {}
    for author, rec in Replica.Each("avail") do
        local p = ns.Players.OfChar(author)
        local id = p and p.id or author
        if valid(rec.d) and (not best[id] or rec.d.u > best[id].d.u) then
            best[id] = { a = author, d = rec.d, p = p }
        end
    end
    local me = ns.Transport.MyKey()
    local myP = me and ns.Players.OfChar(me)
    local m = mine()
    if m.u > 0 then best[myP and myP.id or "me"] = { a = me or "me", d = m, p = myP, mine = true } end

    local out = {}
    -- Friends of the guild (0.32.0, Kawa 2026-12-17): their week, kept by the
    -- members they talk to (record gst); the newest copy of each friend.
    local friends = {}
    for who, rec in Replica.Each("gst") do
        if Guild.IsMember(who) then
            for gk, gr in pairs(rec.d.r) do
                local v = gr.v
                if v and valid(v) and not Guild.IsMember(gk) and not (ns.Rules and ns.Rules.Revoked(gk))
                    and (not friends[gk] or v.u > friends[gk].v.u) then friends[gk] = { v = v, gr = gr } end
            end
        end
    end
    for gk, f in pairs(friends) do
        out[#out + 1] = { name = (Util.DisplayName(f.gr.n) or gk), class = f.gr.c, chars = {}, friend = true,
            grid = f.v.g, tz = f.v.tz, updated = f.v.u, mine = false }
    end
    for _, b in pairs(best) do
        local info = ns.Players.CharInfo(b.a)
        local chars = {}
        if b.p then for i, k in ipairs(b.p.chars) do chars[i] = ns.Players.CharInfo(k).name end end
        out[#out + 1] = {
            name = (b.p and b.p.name) or info.name, class = info.class, chars = chars,
            grid = b.d.g, tz = b.d.tz, note = b.d.n, updated = b.d.u, mine = b.mine or false,
        }
    end
    table.sort(out, function(x, y) return x.name < y.name end)
    return out
end

-- A player's grid seen in my time zone: hours shift by the offset difference.
function Availability.Shifted(grid, theirTz, myTz)
    local shift = math.floor(((myTz or 0) - (theirTz or 0)) / 60 + 0.5) % Availability.CELLS
    if shift == 0 then return grid end
    local n = Availability.CELLS
    return grid:sub(n - shift + 1) .. grid:sub(1, n - shift)
end

-- Per cell, in server time: { yes = {names}, maybe = {names} }.
function Availability.Heat()
    local myTz = Availability.ServerOffset()
    local cells = {}
    for i = 1, Availability.CELLS do cells[i] = { yes = {}, maybe = {} } end
    local players = Availability.All()
    -- A friend of the guild has no guild records: the counts the guild sent
    -- (Guests "gev" av), without names (Kawa 2026-12-17: friends plan events too).
    local gs = not Guild.InGuild() and ns.Guests and ns.Guests.State()
    if gs and gs.av then
        for i = 1, Availability.CELLS do
            cells[i].ny = tonumber(gs.av.y:sub(i, i), 36) or 0
            cells[i].nm = tonumber(gs.av.m:sub(i, i), 36) or 0
        end
        return cells, gs.av.n
    end
    for _, pl in ipairs(players) do
        local g = Availability.Shifted(pl.grid, pl.tz, myTz)
        local name = pl.friend and (pl.name .. " " .. "(friend)") or pl.name
        for i = 1, Availability.CELLS do
            local v = g:byte(i) - 48
            if v == 2 then table.insert(cells[i].yes, name)
            elseif v == 1 then table.insert(cells[i].maybe, name) end
        end
    end
    return cells, #players
end

-- The whole guild's week as counts, for friends of the guild (Guests.Reply):
-- n players, y / m = per hour how many are available / if needed (base 36, max 35).
local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"
function Availability.Summary()
    local cells, n = Availability.Heat()
    if n == 0 then return nil end
    local y, m = {}, {}
    for i = 1, Availability.CELLS do
        local a, b = math.min(35, #cells[i].yes), math.min(35, #cells[i].maybe)
        y[i], m[i] = B36:sub(a + 1, a + 1), B36:sub(b + 1, b + 1)
    end
    return { n = math.min(9999, n), y = table.concat(y), m = table.concat(m) }
end

----------------------------------------------------------------------
-- Export section "availability" (Modules/Export.lua, contracts/)
----------------------------------------------------------------------
-- Grids stay as saved (server hours since D68, the player's local hours
-- before); utc_offset_minutes lines them up.
ns.Export.Section("availability", function()
    local Json, list = ns.Json, ns.Json.Array()
    for _, pl in ipairs(Availability.All()) do
        if not pl.friend then                          -- the export lists members only (contract unchanged)
            local week = {}
            for d, key in ipairs(Availability.DAYS) do week[key] = pl.grid:sub((d - 1) * 24 + 1, d * 24) end
            local chars = Json.Array()
            for k, c in ipairs(pl.chars) do chars[k] = Util.Slug(c) end
            list[#list + 1] = { player = pl.name, characters = chars, utc_offset_minutes = pl.tz,
                updated_at = Json.Time(pl.updated), note = pl.note or Json.null, week = week }
        end
    end
    return list
end)

-- The guild's availability as JSON (the export envelope, this section only).
function Availability.Export()
    local text = ns.Export.Text({ "availability" })
    return text, #Availability.All()
end

function Availability:OnEnable()
    Bus.On("Replica.Changed", function(_, kind) if kind == "avail" then Bus.Emit("Availability.Changed") end end)
    -- Once (D68): a grid saved in my local hours moves to server hours, the
    -- same real times. Then summer time: the hours stay server hours, only
    -- the offset changes, refreshed at login.
    local a, m, ref = Store.Account(), mine(), Availability.ServerOffset()
    if not a.availServer then
        a.availServer = true
        if m.u > 0 and m.tz ~= ref then
            m.g = Availability.Shifted(m.g, m.tz, ref)
            m.tz = ref
            m.u = math.max(Util.Now(), m.u + 1)
        end
    elseif m.u > 0 and m.tz ~= ref then
        m.tz = ref
        m.u = math.max(Util.Now(), m.u + 1)
    end
    -- Re-share my grid once per session, for members who missed it.
    local done = false
    Bus.On("Guild.Changed", function()
        if done or not Guild.InGuild() or mine().u == 0 then return end
        done = true
        ns.After(25, function()
            local own = Replica.Get("avail", ns.Transport.MyKey() or "")
            if not own or own.d.u < mine().u then Replica.Publish("avail", mine()) end
        end)
    end)
end
