----------------------------------------------------------------------
-- Angry Owl Nest - Availability
--
-- Each player paints their usual week: 7 days x 24 hours, each hour
-- "no", "if needed" or "yes". Like the banlist, it is account-wide (one
-- grid for all my characters) and shared with the guild as an "avail"
-- record, the author's own word.
--
-- Hours are the player's local hours, stored with their UTC offset at the
-- time they saved, so a viewer (or a script) can line up players living in
-- other time zones. Days start on Monday.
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

-- Cell index (1..168) of day d (1 = Monday) and hour h (0..23).
function Availability.Cell(d, h) return (d - 1) * 24 + h + 1 end

----------------------------------------------------------------------
-- Mine (account-wide)
----------------------------------------------------------------------
local function mine()
    local a = Store.Account()
    local clean = type(a.avail) == "table" and Schema.Validate(Availability.SCHEMA, a.avail)
    if not valid(clean) then clean = { u = 0, tz = Availability.LocalOffset(), g = EMPTY } end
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
    m.tz = Availability.LocalOffset()
    m.u = math.max(Util.Now(), m.u + 1)
    Bus.Emit("Availability.Changed")
    if Guild.InGuild() then Replica.Publish("avail", m) end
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

-- Per cell, in my time zone: { yes = {names}, maybe = {names} }.
function Availability.Heat()
    local myTz = Availability.LocalOffset()
    local cells = {}
    for i = 1, Availability.CELLS do cells[i] = { yes = {}, maybe = {} } end
    local players = Availability.All()
    for _, pl in ipairs(players) do
        local g = Availability.Shifted(pl.grid, pl.tz, myTz)
        for i = 1, Availability.CELLS do
            local v = g:byte(i) - 48
            if v == 2 then table.insert(cells[i].yes, pl.name)
            elseif v == 1 then table.insert(cells[i].maybe, pl.name) end
        end
    end
    return cells, #players
end

----------------------------------------------------------------------
-- Export section "availability" (Modules/Export.lua, contracts/)
----------------------------------------------------------------------
-- Grids stay in each player's local hours; utc_offset_minutes lines them up.
ns.Export.Section("availability", function()
    local Json, list = ns.Json, ns.Json.Array()
    for _, pl in ipairs(Availability.All()) do
        local week = {}
        for d, key in ipairs(Availability.DAYS) do week[key] = pl.grid:sub((d - 1) * 24 + 1, d * 24) end
        local chars = Json.Array()
        for k, c in ipairs(pl.chars) do chars[k] = Util.Slug(c) end
        list[#list + 1] = { player = pl.name, characters = chars, utc_offset_minutes = pl.tz,
            updated_at = Json.Time(pl.updated), note = pl.note or Json.null, week = week }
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
    -- Summer time: my hours stay my local hours, only the offset changes.
    -- Refresh it at login so players in the same place keep lining up.
    local m = mine()
    if m.u > 0 and m.tz ~= Availability.LocalOffset() then
        m.tz = Availability.LocalOffset()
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
