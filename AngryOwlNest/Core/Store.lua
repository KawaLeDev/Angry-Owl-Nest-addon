----------------------------------------------------------------------
-- Angry Owl Nest - Storage (SavedVariables)
--
-- AngryOwlNestDB is account-wide. Layout (docs/ARCHITECTURE.md §4):
--   schema    format version, upgraded by MIGRATIONS in order
--   account   { id, chars = { [charKey] = record } }  this account's characters
--   guilds    { [guildKey] = { records = {...}, ... } } one space per guild
--   settings  user interface settings
--
-- Modules never touch the global: they ask for their own space with
-- Store.Account(), Store.Guild(name) or Store.Settings(). Everything read
-- back from disk is shape-checked, because a SavedVariables file is just a
-- Lua file anyone can edit.
----------------------------------------------------------------------
local _, ns = ...
local Util = ns.Util
local Store = {}
ns.Store = Store

Store.SCHEMA = 1

local DEFAULT_SETTINGS = {
    minimap = { hide = false, angle = 200 },
    window = { scale = 1, point = nil, alpha = 0.9, open = "last" },   -- open: last | min | max size at opening
    round = true,
    -- Gold off by default (Kawa 2026-12-16): each player turns it on in My settings.
    share = { gold = false, gear = true, professions = true },
    tooltips = true,
    banAlerts = true,
    farmMarks = true,           -- guild farm: owl on mobs that drop a wanted item, gold halo in bags (D106)
    farmTrades = true,          -- officers: after a trade from a member, ask "record as a donation?"
    exportFile = true,          -- write the full export into the SavedVariables at logout
    eventAlerts = true,         -- new guild events and "starting soon" reminders
    kos = true,
    kosSound = true,            -- kill on sight: the raid-warning sound (Kawa 2026-12-21: can be turned off)
    orderAlerts = true,         -- crafting orders: tell crafters and the member who ordered                 -- kill on sight: alert, sound and screen message; guild sightings
    lootWindow = true,          -- the master looter's window opens by itself on a corpse (D139)
    rollCard = true,            -- a card to roll with one click when the master looter starts a roll
    rollUsable = true,          -- no roll card (an automatic pass) for items my class cannot use (D150)
    lootTimer = 30,             -- seconds of a roll I start
    lang = "auto",
    welcomeSeen = false,        -- the tips (the "?" button) open once by themselves, after the rules
}

-- One function per schema step: MIGRATIONS[n] turns version n-1 into n.
-- Version 1 is the first release, so there is nothing to migrate yet.
local MIGRATIONS = {}

local db

local function tableOr(t)
    return type(t) == "table" and t or {}
end

local function fillDefaults(t, defaults)
    for k, v in pairs(defaults) do
        if t[k] == nil then
            t[k] = Util.Copy(v)
        elseif type(v) == "table" and type(t[k]) == "table" then
            fillDefaults(t[k], v)
        elseif type(v) ~= "nil" and type(t[k]) ~= type(v) then
            t[k] = Util.Copy(v)      -- wrong type on disk: back to the default
        end
    end
end

-- Open (or create) the database. Called once, at ADDON_LOADED.
function Store.Open()
    local raw = _G.AngryOwlNestDB
    if type(raw) ~= "table" then raw = {} end

    local version = Util.Int(raw.schema, 0) or 0
    if version > Store.SCHEMA then
        -- Written by a newer version: read it, but never write over it with
        -- an older format. Keep a copy aside and start a fresh table.
        ns.Log("warn", "database schema %d is newer than %d", version, Store.SCHEMA)
        raw = { schema = Store.SCHEMA, newerCopy = raw }
    end
    for v = version + 1, Store.SCHEMA do
        local migrate = MIGRATIONS[v]
        if migrate then
            local ok, err = pcall(migrate, raw)
            if not ok then ns.Log("error", "migration %d failed: %s", v, err) end
        end
    end
    raw.schema = Store.SCHEMA

    raw.account = tableOr(raw.account)
    raw.account.chars = tableOr(raw.account.chars)
    if type(raw.account.id) ~= "string" or not raw.account.id:find("^[%w]+$") or #raw.account.id ~= 16 then
        raw.account.id = Util.RandomId(16)
    end
    raw.guilds = tableOr(raw.guilds)
    raw.settings = tableOr(raw.settings)
    fillDefaults(raw.settings, DEFAULT_SETTINGS)
    -- 0.29.0: gold sharing became opt-in. It was on by default, so nobody really
    -- chose it: turned off once for everyone; My settings turns it back on.
    if type(raw.settings.share) == "table" and not raw.settings.share.goldOptIn then
        raw.settings.share.gold = false
        raw.settings.share.goldOptIn = true
    end

    _G.AngryOwlNestDB = raw
    db = raw
    return db
end

function Store.IsOpen() return db ~= nil end

function Store.Account()
    return db.account
end

function Store.Settings()
    return db.settings
end

-- The space of one guild, created on first use. Keyed by the guild's name in
-- lower case: WoW: Forever has no realms.
function Store.Guild(guildName)
    if type(guildName) ~= "string" or guildName == "" then return nil end
    local key = guildName:lower()
    local g = db.guilds[key]
    if type(g) ~= "table" then
        g = {}
        db.guilds[key] = g
    end
    g.name = guildName
    g.records = tableOr(g.records)
    g.prices = tableOr(g.prices)
    return g
end

-- A sub-table of a space, created on first use.
function Store.Sub(space, name)
    local t = space[name]
    if type(t) ~= "table" then
        t = {}
        space[name] = t
    end
    return t
end

-- For tests.
function Store._Reset() db = nil end
