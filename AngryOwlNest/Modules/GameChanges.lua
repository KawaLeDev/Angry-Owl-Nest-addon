----------------------------------------------------------------------
-- Angry Owl Nest - Game Changes (Encyclopedia > Game Changes)
--
-- What Blizzard changed in WoW Forever since launch, newest first: patch
-- notes and hotfixes (Live), changes announced but not in the game yet
-- (Announced), changes found by players or datamining (Undocumented), and
-- changes undone (Reverted). Data/GameChanges.lua is generated from the
-- project's change log (tools/gen_gamechanges.py) and ships with each
-- release: same data for everyone, nothing shared between players.
----------------------------------------------------------------------
local _, ns = ...
local GameChanges = {}
ns.GameChanges = GameChanges

GameChanges.STATUSES = { "live", "announced", "undocumented", "reverted" }
GameChanges.STATUS = {
    live         = { label = "Live", color = "success", tip = "In Blizzard's notes and in the game." },
    announced    = { label = "Announced", color = "gold", tip = "Blizzard said it is coming. Not in the game yet." },
    undocumented = { label = "Undocumented", color = "muted", tip = "Found by players or datamining, never in Blizzard's notes." },
    reverted     = { label = "Reverted", color = "danger", tip = "Was live, then undone." },
}
GameChanges.KINDS = { "Class", "Raid", "Dungeon", "Profession", "PvP", "Item", "World", "System", "Economy" }

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

local function data() return ns.Data and ns.Data.GameChanges or { log = {}, upcoming = {} } end
function GameChanges.Updated() return data().updated end
function GameChanges.Upcoming() return data().upcoming or {} end
function GameChanges.Log() return data().log or {} end

-- "2026-12-11" -> "Dec 11"; "2026-10-16..21" -> "Oct 16-21".
function GameChanges.Date(d)
    local _, m, day, to = tostring(d or ""):match("^(%d+)-(%d+)-(%d+)%.?%.?(%d*)$")
    m = tonumber(m)
    if not (m and MONTHS[m]) then return tostring(d or "") end
    return MONTHS[m] .. " " .. tonumber(day) .. (to ~= "" and ("-" .. tonumber(to)) or "")
end

-- "Class:Paladin" -> "Class", "Paladin".
function GameChanges.Split(tag)
    local kind, name = tostring(tag):match("^([^:]+):?(.*)$")
    return kind, (name ~= "" and name or nil)
end

-- The class tokens of my own characters ({ PALADIN = true, ... }).
function GameChanges.MyClasses()
    local out = {}
    local chars = ns.Characters and ns.Characters.Mine() or {}
    for _, c in pairs(chars) do
        if type(c) == "table" and type(c.class) == "string" then out[c.class:upper()] = true end
    end
    return out
end

-- Does a row fit the filter { status, kind ("mine" = my classes) }?
function GameChanges.Matches(row, filter, mine)
    filter = filter or {}
    if filter.status and row.s and row.s ~= filter.status then return false end
    local kind = filter.kind
    if not kind then return true end
    for _, tag in ipairs(row.a or {}) do
        local k, name = GameChanges.Split(tag)
        if kind == "mine" then
            if k == "Class" and (not name or (mine or {})[name:upper()]) then return true end
        elseif k == kind then
            return true
        end
    end
    return false
end

-- Log rows (newest first) and upcoming rows that fit the filter.
function GameChanges.Filter(filter)
    local mine = filter and filter.kind == "mine" and GameChanges.MyClasses() or nil
    local log, soon = {}, {}
    for _, row in ipairs(GameChanges.Log()) do
        if GameChanges.Matches(row, filter, mine) then log[#log + 1] = row end
    end
    if not (filter and filter.status and filter.status ~= "announced") then
        local f = { kind = filter and filter.kind }
        for _, row in ipairs(GameChanges.Upcoming()) do
            if GameChanges.Matches(row, f, mine) then soon[#soon + 1] = row end
        end
    end
    return log, soon
end

-- How many rows per area kind (for the left column).
function GameChanges.Counts()
    local n, mine = { all = 0, mine = 0 }, GameChanges.MyClasses()
    for _, row in ipairs(GameChanges.Log()) do
        n.all = n.all + 1
        local seen = {}
        for _, tag in ipairs(row.a or {}) do
            local k = GameChanges.Split(tag)
            if not seen[k] then n[k] = (n[k] or 0) + 1; seen[k] = true end
        end
        if GameChanges.Matches(row, { kind = "mine" }, mine) then n.mine = n.mine + 1 end
    end
    return n
end

-- "New since your last visit": the newest date seen, kept per account.
function GameChanges.LastSeen()
    local v = ns.Store.Account().changesSeen
    return type(v) == "string" and v or nil
end
function GameChanges.MarkSeen()
    local newest = GameChanges.Log()[1]
    if newest then ns.Store.Account().changesSeen = newest.d:sub(1, 10) end
end
function GameChanges.IsNew(row, lastSeen)
    return lastSeen ~= nil and row.d ~= nil and row.d:sub(1, 10) > lastSeen
end
