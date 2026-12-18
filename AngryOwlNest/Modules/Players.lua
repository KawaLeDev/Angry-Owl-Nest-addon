----------------------------------------------------------------------
-- Angry Owl Nest - Players
--
-- A player is a person: one WoW account, several characters. Characters are
-- grouped from their "char" records, and only on proof:
--
--   * A and B are linked when A's confirmed record lists B, B's confirmed
--     record lists A, and both name the same account id.
--   * My own account's characters are linked from my own database.
--
-- A record relayed by someone else (unconfirmed) never links anything: a
-- changed addon cannot attach its characters to someone else's account, nor
-- detach someone's alts. Guild members without the addon are players of
-- their own, from the roster.
----------------------------------------------------------------------
local _, ns = ...
local Util, Bus, Guild, Replica, Store = ns.Util, ns.Bus, ns.Guild, ns.Replica, ns.Store
local Players = ns:Module("Players", { deps = { "Characters" } })
ns.Players = Players

local cache, dirty = nil, true

local function invalidate() dirty = true; Bus.Emit("Players.Changed") end

-- Union-find over character keys.
local function newSets()
    local parent = {}
    local function find(x)
        parent[x] = parent[x] or x
        while parent[x] ~= x do
            parent[x] = parent[parent[x]]
            x = parent[x]
        end
        return x
    end
    local function union(a, b)
        local ra, rb = find(a), find(b)
        if ra ~= rb then
            if ra < rb then parent[rb] = ra else parent[ra] = rb end
        end
    end
    return find, union, parent
end

local function lists(rec, key)
    if not (rec and rec.c and rec.d and rec.d.alts) then return false end
    for _, k in ipairs(rec.d.alts) do if k == key then return true end end
    return false
end

-- Rebuild the players. Returns { [playerId] = Player } and { [charKey] = playerId }.
-- Player = { id, main, chars = { key, ... }, mine, online, level, class, name }
function Players.Build()
    local find, union, parent = newSets()
    local records = {}
    local own = Store.Account().chars
    -- Characters who left the guild keep their record (they may come back)
    -- but are not shown.
    for key, rec in Replica.Each("char") do
        if Guild.IsMember(key) or own[key] then records[key] = rec; find(key) end
    end
    for key in Guild.Each() do find(key) end

    -- Mutual, confirmed, same account.
    for key, rec in pairs(records) do
        if rec.c and rec.d then
            for _, other in ipairs(rec.d.alts) do
                local o = records[other]
                if o and o.d and o.d.acct == rec.d.acct and lists(o, key) then union(key, other) end
            end
        end
    end
    -- My own account.
    local mine = Store.Account().chars
    local me = ns.Characters.Me()
    local myGuild = Guild.Name()
    local anchor
    for key, c in pairs(mine) do
        if c.guild == myGuild then
            find(key)
            if anchor then union(anchor, key) else anchor = key end
        end
    end
    if me then find(me.key); if anchor then union(anchor, me.key) end end

    local players, byChar = {}, {}
    for key in pairs(parent) do
        local root = find(key)
        local p = players[root]
        if not p then
            p = { id = root, chars = {} }
            players[root] = p
        end
        p.chars[#p.chars + 1] = key
        byChar[key] = root
    end
    -- Describe each player.
    for _, p in pairs(players) do
        table.sort(p.chars)
        local bestLevel, wantedMain
        for _, key in ipairs(p.chars) do
            local info = Players.CharInfo(key)
            if info.online then p.online = true end
            if info.mine then p.mine = true end
            if info.main and not wantedMain then wantedMain = info.main end
            if not bestLevel or (info.level or 0) > bestLevel then bestLevel, p.main = info.level or 0, key end
        end
        -- The main the player chose, when it is one of their linked characters.
        if p.mine and Store.Account().main and byChar[Store.Account().main] == p.id then
            p.main = Store.Account().main
        elseif wantedMain and byChar[wantedMain] == p.id then
            p.main = wantedMain
        end
        local m = Players.CharInfo(p.main)
        p.name, p.class, p.level = m.name, m.class, m.level
        -- The nickname: mine from my account, else the newest one their characters carry (the main's first).
        p.nick = (p.mine and ns.Characters.Nick()) or m.nick
        if not p.nick then
            for _, key in ipairs(p.chars) do p.nick = p.nick or Players.CharInfo(key).nick end
        end
        -- Tags per character: the newest word on each of the player's characters,
        -- from its own record or from a linked character's list (ct). p.tags =
        -- every tag of any of them (the roster filter, event audiences).
        p.charTags = {}
        local set = {}
        for _, key in ipairs(p.chars) do
            local tags = Players.CharTags(key, p.chars)
            p.charTags[key] = tags
            for _, t in ipairs(tags) do set[t] = true end
        end
        p.tags = {}
        for _, t in ipairs(ns.Characters.TAGS) do if set[t] then p.tags[#p.tags + 1] = t end end
        for t in pairs(set) do      -- tags from newer versions, after the known ones
            local known = false
            for _, k in ipairs(p.tags) do if k == t then known = true end end
            if not known then p.tags[#p.tags + 1] = t end
        end
    end
    cache = { players = players, byChar = byChar }
    dirty = false
    return players, byChar
end

local function ensure()
    if dirty or not cache then Players.Build() end
    return cache
end

-- Everything known about a character, merged from the roster, its record
-- and (for my own) the account database.
function Players.CharInfo(key)
    local info = { key = key }
    local m = Guild.Member(key)
    local rec = Replica.Get("char", key)
    local own = Store.Account().chars[key]
    if m then
        info.name, info.level, info.class, info.online = m.name, m.level, m.class, m.online
        info.rank, info.rankName, info.zone, info.inGuild = m.rank, m.rankName, m.zone, true
    end
    local d = rec and rec.d
    if d then
        info.name = info.name or d.name
        info.class = info.class or d.class
        info.level = math.max(info.level or 0, d.lvl or 0)
        info.il, info.gold, info.gear, info.race, info.main = d.il, d.g, d.gear, d.race, d.main
        info.nick = d.nick
        info.version = d.v
        info.tags = d.tags
        info.spec = d.sp                -- main talent tree and role (0.31.0 on)
        info.confirmed = rec.c
        info.updated = rec.r
        info.hasAddon = true
    end
    if own then
        info.mine = true
        info.name = info.name or own.name
        info.class = info.class or own.class
        info.level = math.max(info.level or 0, own.level or 0)
        info.il = info.il or own.il
        info.gold = info.gold or own.g
        info.gear = info.gear or own.gear
        info.updated = info.updated or own.last
        info.confirmed = true
        info.hasAddon = true
        info.tags = ns.Characters.Tags(key)
    end
    info.name = info.name or key
    return info
end

-- A character's tags. `group`: the player's linked characters, whose lists (ct)
-- may speak for it; the newest record wins. Mine come from the account.
function Players.CharTags(key, group)
    if Store.Account().chars[key] or (ns.Characters.Me() and ns.Characters.Me().key == key) then
        return ns.Characters.Tags(key)
    end
    local best, bestAt
    local own = Replica.Get("char", key)
    if own and own.d.tags then best, bestAt = own.d.tags, own.r end
    for _, other in ipairs(group or {}) do
        local rec = other ~= key and Replica.Get("char", other)
        local t = rec and rec.d.ct and rec.d.ct[key]
        if t and (not bestAt or rec.r > bestAt) then best, bestAt = t, rec.r end
    end
    return best or {}
end

-- Specs picked by hand (0.32.0 on): mine from the account, others from the newest
-- record of the player's linked characters (`group`) that lists them.
function Players.ManualSpecs(key, group)
    if Store.Account().chars[key] or (ns.Characters.Me() and ns.Characters.Me().key == key) then
        return ns.Characters.Specs(key)
    end
    local best, bestAt
    for _, other in ipairs(group or { key }) do
        local rec = Replica.Get("char", other)
        local t = rec and rec.d.cs and rec.d.cs[key]
        if t and (not bestAt or rec.r > bestAt) then best, bestAt = t, rec.r end
    end
    return best or {}
end

function Players.All() return ensure().players end
function Players.OfChar(key)
    local c = ensure()
    local id = c.byChar[key]
    return id and c.players[id] or nil
end

-- Players as a sorted list: mine first, then online, then by name.
-- tag: only players with this tag (Characters.TAGS), or nil.
-- Guild > Roster summary (Kawa 2026-12-17): the level-60 characters by class,
-- talent tree and role, to see at a glance if tanks or healers are missing.
-- { chars, players, roles = { tank, heal, dps, unknown },
--   classes = { [CLASS] = { n, specs = { [tree name] = n }, unknown, names = { ... } } } }
Players.MAX_LEVEL = 60
function Players.Recap()
    local out = { chars = 0, players = 0, roles = { tank = 0, heal = 0, dps = 0, unknown = 0 }, classes = {} }
    for _, p in pairs(ensure().players) do
        local any = false
        for _, key in ipairs(p.chars) do
            local info = Players.CharInfo(key)
            if (info.level or 0) >= Players.MAX_LEVEL and info.class then
                any = true
                out.chars = out.chars + 1
                local c = out.classes[info.class] or { n = 0, specs = {}, trees = { 0, 0, 0 }, unknown = 0, names = {} }
                out.classes[info.class] = c
                c.n = c.n + 1
                -- Picked by hand first (Kawa 2026-12-17), else the talents read by the add-on.
                local manual = Players.ManualSpecs(key, p.chars)
                local sp = type(info.spec) == "table" and info.spec or nil
                local label = sp and sp.n
                if #manual > 0 then
                    sp = ns.Characters.SpecOf(info.class, manual[1])
                    label = sp.n
                    if manual[2] then
                        local s2 = ns.Characters.SpecOf(info.class, manual[2])
                        if s2.n then label = (label or "?") .. " / " .. s2.n end
                    end
                end
                local role = sp and sp.r
                if role ~= "tank" and role ~= "heal" and role ~= "dps" then role = nil end
                if sp and sp.n then c.specs[sp.n] = (c.specs[sp.n] or 0) + 1 end
                local tree = sp and tonumber(sp.t)
                if tree and c.trees[tree] then c.trees[tree] = c.trees[tree] + 1 else c.unknown = c.unknown + 1 end
                out.roles[role or "unknown"] = out.roles[role or "unknown"] + 1
                c.names[#c.names + 1] = { name = info.name or key, spec = label, tree = tree, online = info.online }
            end
        end
        if any then out.players = out.players + 1 end
    end
    return out
end

function Players.List(filter, tag)
    local out = {}
    local q = filter and filter ~= "" and Util.Lower(filter) or nil
    for _, p in pairs(ensure().players) do
        local keep = true
        if q then
            keep = false
            for _, k in ipairs(p.chars) do if k:find(q, 1, true) then keep = true break end end
        end
        if keep and tag then
            keep = false
            for _, t in ipairs(p.tags or {}) do if t == tag then keep = true break end end
        end
        if keep then out[#out + 1] = p end
    end
    table.sort(out, function(a, b)
        if (a.mine or false) ~= (b.mine or false) then return a.mine == true end
        if (a.online or false) ~= (b.online or false) then return a.online == true end
        return (a.name or a.id) < (b.name or b.id)
    end)
    return out
end

-- Characters (not players) carrying a tag, e.g. PvP > PvP roster: only the
-- characters their owner tagged, not every alt of a tagged player.
-- Sorted online first, then highest level, then name.
-- Item = { key, name, class, level, il, online, zone, mine, player, alt }
function Players.TaggedChars(tag)
    local out = {}
    for _, p in pairs(ensure().players) do
        for _, key in ipairs(p.chars) do
            local has = false
            for _, t in ipairs((p.charTags or {})[key] or {}) do if t == tag then has = true break end end
            if has then   -- Build() already keeps only characters in this guild
                local info = Players.CharInfo(key)
                out[#out + 1] = { key = key, name = info.name, class = info.class, level = info.level,
                    il = info.il, online = info.online, zone = info.zone, mine = info.mine,
                    player = p, alt = key ~= p.main and p.name or nil }
            end
        end
    end
    table.sort(out, function(a, b)
        if (a.online or false) ~= (b.online or false) then return a.online == true end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
        return (a.name or a.key) < (b.name or b.key)
    end)
    return out
end

----------------------------------------------------------------------
-- A newer add-on version in the guild? (people who installed it by hand
-- get no update from CurseForge: tell them once per session)
----------------------------------------------------------------------
-- "1.2.3" or "1.2.3-beta1" -> comparable list; nil if it does not read.
function Players.ParseVersion(v)
    if type(v) ~= "string" then return nil end
    local a, b, c, rest = v:match("^v?(%d+)%.(%d+)%.?(%d*)(.*)$")
    if not a then return nil end
    local pre = rest:match("^%-%a*(%d*)")
    -- A pre-release (beta) comes before the release itself.
    return { tonumber(a), tonumber(b), tonumber(c) or 0, pre and (tonumber(pre) or 0) or math.huge }
end

function Players.IsNewer(a, b)
    local x, y = Players.ParseVersion(a), Players.ParseVersion(b)
    if not (x and y) then return false end
    for i = 1, 4 do
        if x[i] ~= y[i] then return x[i] > y[i] end
    end
    return false
end

-- A released version (0.31.0), not a test build (0.32.0-dev3, -beta1): only
-- releases are on CurseForge, so only they can be asked for.
function Players.IsRelease(v)
    local x = Players.ParseVersion(v)
    return x ~= nil and x[4] == math.huge
end

-- The newest RELEASED version a guild member runs (or, for a friend of the
-- guild, the one the guild's members told them), when newer than mine.
function Players.NewerVersion()
    local best
    for _, rec in Replica.Each("char") do
        local v = rec.d.v
        if v and rec.c and ns.Guild.IsMember(rec.a) and Players.IsRelease(v)
            and Players.IsNewer(v, best or ns.VERSION) then best = v end
    end
    local gs = not ns.Guild.InGuild() and ns.Guests and ns.Guests.State()
    local gv = gs and gs.gv
    if gv and Players.IsRelease(gv) and Players.IsNewer(gv, best or ns.VERSION) then best = gv end
    return best
end

-- Out of date (Kawa 2026-12-17): a big window at login and each time the
-- add-on opens, plus one chat line per session.
local told
local function checkVersion()
    local v = Players.NewerVersion()
    if v and v ~= told then
        told = v
        ns.Print(string.format(ns.L["Your add-on is out of date (the guild uses %s, you have %s). Update it in the CurseForge app, then type /reload."],
            v, tostring(ns.VERSION)))
        if ns.Window and ns.Window.ShowOutdated then ns.OutOfCombat(function() ns.Window.ShowOutdated(v) end) end
    end
end
Players._CheckVersion = checkVersion

function Players:OnEnable()
    Bus.On("Replica.Changed", function(_, kind)
        if kind == "char" then ns.Coalesce("players.version", 10, checkVersion) end
    end)
    Bus.On("Guests.Changed", function() ns.Coalesce("players.version", 10, checkVersion) end)
    Bus.On("Replica.Changed", function(_, kind) if kind == "char" then invalidate() end end)
    Bus.On("Guild.Changed", invalidate)
    Bus.On("Characters.Updated", invalidate)
end

Players._Invalidate = invalidate
