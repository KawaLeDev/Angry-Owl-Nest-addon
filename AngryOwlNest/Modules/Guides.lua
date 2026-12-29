----------------------------------------------------------------------
-- Angry Owl Nest - Guides (Encyclopedia > Guides)
--
-- A small encyclopedia of raids and dungeons, read in game: an instance page
-- (facts, layout) and one page per boss (strategy, gear, consumables).
--
--   * Built-in pages ship with the add-on (Data/Guides.lua).
--   * Officers write: a "guide" record replaces a page's text for the whole
--     guild, or adds a page (a new dungeon, a new boss). The newest officer
--     version of a page wins; records from non-officers are ignored.
--   * Members propose: a "guidesub" record is a suggestion for one page,
--     shown to officers only. An officer approves it (opens it in the editor,
--     may fix it, saves: it becomes the guild's text) or rejects it
--     ("guidemod"). A proposal older than the page's current text is done.
--
-- Fields of a page: n name, k kind (raid|dungeon|boss), i parent instance (for
-- a boss), o text, g gear, c consumables, d removed. Text is the author's own
-- words; nothing here is sent to chat.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Guides = ns:Module("Guides", { deps = { "Replica", "Players", "Export" } })
ns.Guides = Guides

Guides.TEXT_MAX = 2000      -- the raid cards fit in it (tests/run.lua): an officer's edit cuts nothing
Guides.SHORT_MAX = 400
Guides.MAX_PAGES = 300       -- official pages one officer may hold
Guides.MAX_SUBS = 20         -- pending proposals per member

local S = Schema
local PAGE_ID = S.Str(80, "^[%w%-/]+$")
Guides.SCHEMA = S.Obj({
    u = S.Int(0, 2 ^ 40),
    p = PAGE_ID,
    n = S.Opt(S.Text(64)),
    k = S.Opt(S.Tag()),
    i = S.Opt(PAGE_ID),
    o = S.Opt(S.Text(2000)),
    g = S.Opt(S.Text(600)),
    c = S.Opt(S.Text(600)),
    d = S.Opt(S.Bool()),
})
Guides.MOD_SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), x = S.Map(S.Str(80), S.Int(0, 2 ^ 40), 400) })

local function pageOk(max)
    return function(id, author)
        if type(id) ~= "string" then return false end
        local who, n = id:match("^(.+)#(%d+)$")
        n = tonumber(n)
        return who == author and n ~= nil and n >= 1 and n <= max
    end
end
Replica.Kind("guide", { schema = Guides.SCHEMA, max = 2000, idOk = pageOk(Guides.MAX_PAGES) })
Replica.Kind("guidesub", { schema = Guides.SCHEMA, max = 400, idOk = pageOk(Guides.MAX_SUBS) })
Replica.Kind("guidemod", { schema = Guides.MOD_SCHEMA, max = 50 })

local cache
local function invalidate()
    cache = nil
    Bus.Emit("Guides.Changed")
end

-- Built-in text is { en, fr }: the add-on shows English.
local function pick(t)
    if type(t) ~= "table" then return t end
    return t.en
end

----------------------------------------------------------------------
-- The pages: built-in, then the guild's versions on top
----------------------------------------------------------------------
-- {
--   instances = { page, ... } in order (raids first),
--   byId = { [id] = page },
-- }
-- page = { id, kind, name, where, size, level, o, g, c, bosses = {page}, parent,
--          by (officer key) / at (time) when the guild changed it, builtin,
--          shipped only: tips, hotfix, entrances, entrancesTitle, entrancesNote (instances),
--          dmg, door, slug, map, facts, hp, groups (Guides.Abilities), changes (bosses) }
local CARD = {}       -- parsed once: the shipped cards never change

-- The ability lines of a raid card (format: Data/RaidCards.lua) as groups:
-- { { name, role, icon (spell id), aura, auraDo, worst, rows = { { name, id, school, tags = { "I" }, when, what, todo } } } }
function Guides.Abilities(text)
    local out = {}
    local function fields(s)
        local f = {}
        for part in (s .. "|"):gmatch("(.-)|") do f[#f + 1] = part:match("^%s*(.-)%s*$") end
        return f
    end
    for line in ((text or "") .. "\n"):gmatch("(.-)\n") do
        local kind, rest = line:match("^([=@!%*])%s+(.+)$")
        if kind == "=" then
            local f = fields(rest)
            out[#out + 1] = { name = f[1], role = f[2] ~= "" and f[2] or nil, icon = tonumber(f[3]), rows = {} }
        elseif kind then
            if #out == 0 then out[1] = { rows = {} } end
            local g, f = out[#out], fields(rest)
            if kind == "*" then
                local tags = {}
                for t in (f[4] or ""):gmatch("%u") do tags[#tags + 1] = t end
                g.rows[#g.rows + 1] = { name = f[1], id = tonumber(f[2]), school = f[3], tags = tags, when = f[5],
                    what = f[6], todo = f[7] }
            else
                g.aura, g.auraDo, g.worst = f[1], f[2], kind == "!"
            end
        end
    end
    return out
end

local function raidCard(id)
    local c = ns.RaidCards and ns.RaidCards[id]
    if c and not CARD[id] then CARD[id] = Guides.Abilities(c.abilities) end
    return c or {}, CARD[id]
end

function Guides.Build()
    local instances, byId = {}, {}
    for _, inst in ipairs(ns.GuideData or {}) do
        local page = { id = inst.id, kind = inst.kind, name = pick(inst.name), where = pick(inst.where),
            size = inst.size, level = inst.level, o = pick(inst.o), new = inst.new, bosses = {}, builtin = true,
            unverified = inst.unverified,
            -- Shipped extras the guild's edits never replace (D72): tips, hotfixes, entrances.
            tips = pick(inst.tips), hotfix = pick(inst.hotfix), entrances = inst.entrances,
            entrancesTitle = inst.entrancesTitle, entrancesNote = pick(inst.entrancesNote) }
        instances[#instances + 1] = page
        byId[page.id] = page
        for _, b in ipairs(inst.bosses or {}) do
            local t = b.o or {}
            local rc, groups = raidCard(b.id)
            local bp = { id = inst.id .. "/" .. b.id, kind = "boss", name = b.name, parent = page,
                o = pick(t.o) or rc.text, hp = rc.hp, groups = groups, changes = rc.changes, g = pick(t.g), c = pick(t.c), builtin = true, unverified = inst.unverified,
                dmg = b.dmg, door = b.door, slug = b.id, map = b.map, facts = b.facts }
            page.bosses[#page.bosses + 1] = bp
            byId[bp.id] = bp
        end
    end

    -- Officer versions: newest per page.
    local newest = {}
    for id, rec in Replica.Each("guide") do
        if Guild.IsOfficer(rec.a) then
            local cur = newest[rec.d.p]
            if not cur or rec.d.u > cur.d.u then newest[rec.d.p] = { a = rec.a, d = rec.d, id = id } end
        end
    end
    -- Instances first, so new bosses find their parent.
    local order = {}
    for p, v in pairs(newest) do order[#order + 1] = { p = p, v = v } end
    table.sort(order, function(x, y)
        local bx, by = x.v.d.k == "boss", y.v.d.k == "boss"
        if bx ~= by then return by end
        return x.v.d.u < y.v.d.u
    end)
    for _, it in ipairs(order) do
        local d, page = it.v.d, byId[it.p]
        if not page then
            if d.k == "boss" then
                local parent = d.i and byId[d.i]
                if parent and parent.kind ~= "boss" then
                    page = { id = it.p, kind = "boss", parent = parent }
                    parent.bosses[#parent.bosses + 1] = page
                end
            elseif d.k == "raid" or d.k == "dungeon" then
                page = { id = it.p, kind = d.k, bosses = {} }
                instances[#instances + 1] = page
            end
            if page then byId[it.p] = page end
        end
        if page then
            if d.n then page.name = d.n end
            page.o, page.g, page.c = d.o, d.g, d.c
            page.by, page.at, page.removed = it.v.a, d.u, d.d == true
            page.unverified = nil         -- an officer wrote it: the guild's own text
        end
    end

    -- Remove what officers removed.
    local kept = {}
    for _, inst in ipairs(instances) do
        if not inst.removed and inst.name then
            local bosses = {}
            for _, b in ipairs(inst.bosses) do if not b.removed and b.name then bosses[#bosses + 1] = b end end
            inst.bosses = bosses
            kept[#kept + 1] = inst
        end
    end
    local rank = { raid = 1, dungeon = 2 }
    for i, inst in ipairs(kept) do inst.ord = i end
    table.sort(kept, function(x, y)
        if x.kind ~= y.kind then return (rank[x.kind] or 3) < (rank[y.kind] or 3) end
        return x.ord < y.ord
    end)
    cache = { instances = kept, byId = byId }
    return cache
end

local function ensure() return cache or Guides.Build() end
function Guides.Instances() return ensure().instances end
function Guides.Get(id)
    local p = id and ensure().byId[id]
    if p and not p.removed then return p end
end

-- Instances whose name (or one of whose bosses) matches `text`.
function Guides.Search(text)
    text = Util.Lower((text or ""):match("^%s*(.-)%s*$"))
    if text == "" then return Guides.Instances() end
    local out = {}
    for _, inst in ipairs(Guides.Instances()) do
        local hit = Util.Lower(inst.name):find(text, 1, true)
        for _, b in ipairs(inst.bosses) do
            if Util.Lower(b.name):find(text, 1, true) then hit = true end
        end
        if hit then out[#out + 1] = inst end
    end
    return out
end

function Guides.CanEdit()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

----------------------------------------------------------------------
-- Writing
----------------------------------------------------------------------
local function cleanFields(f)
    local function long(s, max)
        if type(s) ~= "string" then return nil end
        s = s:gsub("\r", ""):gsub("|", "/")               -- no escape codes
        s = s:match("^%s*(.-)%s*$")
        if s == "" then return nil end
        return s:sub(1, max)
    end
    return {
        n = f.n and Util.CleanText(f.n, 64) or nil,
        o = long(f.o, Guides.TEXT_MAX),
        g = long(f.g, Guides.SHORT_MAX),
        c = long(f.c, Guides.SHORT_MAX),
        d = f.d == true or nil,
    }
end

-- The record for a page: what is shown now, changed by `fields`.
local function recordFor(pageId, fields, kind, parent)
    local cur = Guides.Get(pageId)
    local f = cleanFields(fields)
    local d = {
        u = Util.Now(), p = pageId,
        k = kind or (cur and cur.kind),
        i = parent or (cur and cur.parent and cur.parent.id) or nil,
        n = f.n or (cur and not cur.builtin and cur.name) or nil,
        o = f.o, g = f.g, c = f.c, d = f.d,
    }
    if f.n and cur and cur.builtin and f.n == cur.name then d.n = nil end
    if d.n == "" then d.n = nil end
    if not (d.k == "raid" or d.k == "dungeon" or d.k == "boss") then return nil, "Unknown page." end
    if d.k == "boss" and not d.i then return nil, "Unknown page." end
    if not cur and not d.n then return nil, "Give it a name." end
    return Schema.Validate(Guides.SCHEMA, d)
end

local function slots(kind)
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    g.guideSlots = type(g.guideSlots) == "table" and g.guideSlots or {}
    g.guideSlots[kind] = type(g.guideSlots[kind]) == "table" and g.guideSlots[kind] or {}
    return g.guideSlots[kind]
end

-- Officer: save a page for the guild. `fields`: n, o, g, c. Returns true or nil, error.
function Guides.Save(pageId, fields, kind, parent)
    if not Guides.CanEdit() then return nil, "Only officers can edit the guides." end
    local rec, err = recordFor(pageId, fields, kind, parent)
    if not rec then return nil, err or "Unknown page." end
    local map = slots("guide")
    if not map then return nil, "You are not in a guild." end
    local n = map[pageId]
    if not n then
        n = Util.Count(map) + 1
        if n > Guides.MAX_PAGES then return nil, "Too many pages." end
        map[pageId] = n
    end
    Replica.Publish("guide", rec, ns.Transport.MyKey() .. "#" .. n)
    invalidate()
    return true
end

-- Officer: remove a page (a boss that does not exist, a duplicate...).
function Guides.Remove(pageId)
    local cur = Guides.Get(pageId)
    if not cur then return nil end
    return Guides.Save(pageId, { n = cur.name, o = cur.o, g = cur.g, c = cur.c, d = true })
end

-- A new page id under `parent` (or a new instance), from its name.
function Guides.NewId(name, parent)
    local slug = Util.Slug(name or "")
    if not slug or slug == "" then return nil end
    return parent and (parent .. "/" .. slug) or slug
end

-- Member: propose a change (or a new page). Returns true or nil, error.
function Guides.Propose(pageId, fields, kind, parent)
    local rec, err = recordFor(pageId, fields, kind, parent)
    if not rec then return nil, err or "Unknown page." end
    if not Guild.InGuild() then return nil, "You are not in a guild." end
    local me = ns.Transport.MyKey()
    -- Reuse my slot for this page, else the first free (or oldest) slot.
    local slot, oldest, oldestU
    for n = 1, Guides.MAX_SUBS do
        local r = Replica.Get("guidesub", me .. "#" .. n)
        if r and r.d.p == pageId then slot = n; break end
        if not r and not slot then slot = n end
        if r and (not oldestU or r.d.u < oldestU) then oldest, oldestU = n, r.d.u end
    end
    slot = slot or oldest
    Replica.Publish("guidesub", rec, me .. "#" .. slot)
    invalidate()
    return true
end

----------------------------------------------------------------------
-- Proposals (officers see them)
----------------------------------------------------------------------
local function rejected()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    g.guidemod = (type(g.guidemod) == "table" and Schema.Validate(Guides.MOD_SCHEMA, g.guidemod)) or { u = 0, x = {} }
    return g.guidemod
end

-- Pending proposals: { id, by, byName, at, page (may be nil for a new page), d }, newest first.
function Guides.Proposals()
    local done = {}
    for _, rec in Replica.Each("guidemod") do
        if Guild.IsOfficer(rec.a) then
            for k, t in pairs(rec.d.x) do if not done[k] or t > done[k] then done[k] = t end end
        end
    end
    local out = {}
    for id, rec in Replica.Each("guidesub") do
        local page = Guides.Get(rec.d.p)
        local closed = (done[id] and done[id] >= rec.d.u) or (page and page.at and page.at >= rec.d.u)
        if not closed and Guild.IsMember(rec.a) then
            local info = ns.Players.CharInfo(rec.a)
            out[#out + 1] = { id = id, by = rec.a, byName = info and info.name or rec.a, at = rec.d.u,
                page = page, d = rec.d, mine = rec.a == ns.Transport.MyKey() }
        end
    end
    table.sort(out, function(x, y) return x.at > y.at end)
    return out
end

function Guides.ProposalsFor(pageId)
    local out = {}
    for _, p in ipairs(Guides.Proposals()) do if p.d.p == pageId then out[#out + 1] = p end end
    return out
end

-- Officer: approve = save the (possibly edited) text as the guild's.
function Guides.Approve(prop, fields)
    local d = prop.d
    return Guides.Save(d.p, fields or { n = d.n, o = d.o, g = d.g, c = d.c }, d.k, d.i)
end

function Guides.Reject(prop)
    if not Guides.CanEdit() then return false end
    local mod = rejected()
    if not mod then return false end
    mod.x[prop.id] = prop.at
    if Util.Count(mod.x) > 400 then
        local oldK, oldT
        for k, t in pairs(mod.x) do if not oldT or t < oldT then oldK, oldT = k, t end end
        mod.x[oldK] = nil
    end
    mod.u = math.max(Util.Now(), mod.u + 1)
    Replica.Publish("guidemod", mod)
    invalidate()
    return true
end

----------------------------------------------------------------------
-- Export section "guides": what the guild changed or added (not the built-in text)
----------------------------------------------------------------------
ns.Export.Section("guides", function()
    local Json, out = ns.Json, ns.Json.Array()
    local function add(p)
        if p.at then
            out[#out + 1] = { id = p.id, kind = p.kind, name = p.name, parent = p.parent and p.parent.id or Json.null,
                text = p.o or Json.null, gear = p.g or Json.null, consumables = p.c or Json.null,
                by = Util.Slug(p.by) or p.by, at = Json.Time(p.at) }
        end
    end
    for _, inst in ipairs(Guides.Instances()) do
        add(inst)
        for _, b in ipairs(inst.bosses) do add(b) end
    end
    return out
end)

function Guides:OnEnable()
    Bus.On("Replica.Changed", function(_, kind)
        if kind == "guide" or kind == "guidesub" or kind == "guidemod" then invalidate() end
    end)
    Bus.On("Guild.Changed", invalidate)
end
