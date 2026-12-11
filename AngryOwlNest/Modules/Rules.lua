----------------------------------------------------------------------
-- Angry Owl Nest - Guild rules (written by officers)
--
-- The settings that belong to the guild, not to a player: how many points
-- an item or a gold piece is worth, the farm bonus, and later the raid
-- schedule, the shop... Every feature that needs "what the officers decided"
-- reads it here.
--
-- One "rules" record per officer; the guild's rules are the most recent
-- record written by someone who is an officer now. An officer edits by
-- publishing a full copy with the change (Rules.Edit). Members read them.
--
-- Values are whole numbers: points are stored in hundredths (250 = 2.5
-- points), the farm bonus in percent (150 = x1.5).
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Replica, ns.Guild
local Rules = ns:Module("Rules", { deps = { "Replica" } })
ns.Rules = Rules

Rules.MAX_ITEMS = 200
Rules.MAX_BANKERS = 20
local S = Schema
local HUNDREDTHS = S.Int(0, 100000000)
Rules.SCHEMA = S.Obj({
    u = S.Int(0, 2 ^ 40),
    pts = S.Opt(S.Obj({
        gold = S.Opt(HUNDREDTHS),                         -- points per gold piece
        item = S.Opt(HUNDREDTHS),                         -- points per unit of an item not listed
        items = S.Opt(S.Map(S.Int(1, 2 ^ 31), HUNDREDTHS, 256)),
        event = S.Opt(S.Map(S.Tag(), HUNDREDTHS, 32)),     -- per attendance, by kind of event
        bonus = S.Opt(S.Int(100, 1000)),                  -- % for items on the farm list
    })),
    -- Who may post each kind of event: "all" or "officers" (Modules/Events.lua).
    perm = S.Opt(S.Map(S.Tag(), S.Tag(), 32)),
    -- Banker characters (names): their bags and bank count as guild stock (Modules/Bank.lua).
    bankers = S.Opt(S.List(S.Text(48), 40)),
    -- Former officers (character keys) whose ledgers still count: donations,
    -- attendance, spending, rules (D51). Added by officers' clients by themselves.
    keep = S.Opt(S.List(S.Str(64), 100)),
    -- Later: shop, tasks per rank... (new optional fields; older versions ignore them)
})
Replica.Kind("rules", { schema = Rules.SCHEMA, max = 50 })

Rules.DEFAULTS = {
    pts = { gold = 100, item = 0, items = {}, bonus = 100, event = {} },
    perm = { raid = "officers" },           -- any other kind: everyone
}

local current                          -- { data, author, at } or false
local function invalidate()
    current = nil
    Bus.Emit("Rules.Changed")
end

-- The guild's rules: the newest record from a current officer, or from a
-- former officer the current officers keep (D51), or defaults.
function Rules.Get()
    if current == nil then
        current = false
        local keep = {}
        for _, rec in Replica.Each("rules") do
            if Guild.IsOfficer(rec.a) then for _, k in ipairs(rec.d.keep or {}) do keep[k] = true end end
        end
        for author, rec in Replica.Each("rules") do
            if (Guild.IsOfficer(rec.a) or keep[rec.a]) and (not current or rec.d.u > current.data.u) then
                current = { data = rec.d, author = author, at = rec.d.u }
            end
        end
        current = current or false
        if current then current.keep = keep end
    end
    local d = current and current.data or {}
    local p = d.pts or {}
    local D = Rules.DEFAULTS.pts
    local perm = Util.Copy(Rules.DEFAULTS.perm)
    for k, v in pairs(d.perm or {}) do perm[k] = v end
    return {
        pts = { gold = p.gold or D.gold, item = p.item or D.item, items = p.items or {}, bonus = p.bonus or D.bonus,
            event = p.event or {} },
        perm = perm,
        bankers = Util.Copy(d.bankers or {}),
        keep = Util.Copy(d.keep or {}),
        author = current and current.author or nil, at = current and current.at or nil,
    }
end

-- Does this author's ledger count (donations, attendance, spending)? A
-- current officer, or a former one the officers keep: points recorded by an
-- officer who steps down or leaves are not lost (D51).
function Rules.Trusted(author)
    if Guild.IsOfficer(author) then return true end
    if current == nil then Rules.Get() end
    return current and current.keep and current.keep[author] == true or false
end

-- Ledger kinds: an author with records of these kinds "holds points".
Rules.LEDGERS = { "don", "att", "spend", "rules" }

-- An officer's client remembers who it saw as an officer with a ledger; when
-- one of them is no longer an officer (demoted, left), it adds them to `keep`.
local function rememberOfficers()
    local name = Guild.Name()
    if not name or Guild.Count() == 0 then return end
    local g = ns.Store.Guild(name)
    if type(g.seenOfficers) ~= "table" then g.seenOfficers = {} end
    local seen = g.seenOfficers
    for _, kind in ipairs(Rules.LEDGERS) do
        for _, rec in Replica.Each(kind) do
            if type(rec.a) == "string" and Guild.IsOfficer(rec.a) then seen[rec.a] = true end
        end
    end
    if not Rules.CanEdit() then return end
    local kept = {}
    for _, k in ipairs(Rules.Get().keep) do kept[k] = true end
    local add = {}
    for who in pairs(seen) do
        if not Guild.IsOfficer(who) and not kept[who] then add[#add + 1] = who end
    end
    if #add == 0 then return end
    table.sort(add)
    Rules.Edit(function(c)
        c.keep = c.keep or {}
        for _, k in ipairs(add) do if #c.keep < 100 then c.keep[#c.keep + 1] = k end end
    end)
end
Rules._RememberOfficers = rememberOfficers

function Rules.CanEdit()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

-- Change the rules: fn(copy) edits a copy of the current rules, which is
-- then published as mine. Returns true, or nil and an error key.
function Rules.Edit(fn)
    if not Rules.CanEdit() then return nil, "Only officers can change the guild rules." end
    local cur = Rules.Get()
    local copy = { u = 0, pts = Util.Copy(cur.pts), perm = Util.Copy(cur.perm), bankers = Util.Copy(cur.bankers),
        keep = Util.Copy(cur.keep) }
    fn(copy)
    local n = 0
    for _ in pairs(copy.pts.items or {}) do n = n + 1 end
    if n > Rules.MAX_ITEMS then return nil, "Too many items in the list." end
    if #(copy.bankers or {}) > Rules.MAX_BANKERS then return nil, "Too many banker characters." end
    if copy.bankers and #copy.bankers == 0 then copy.bankers = nil end
    if copy.keep and #copy.keep == 0 then copy.keep = nil end
    copy.u = math.max(Util.Now(), (cur.at or 0) + 1)
    local clean, err = Schema.Validate(Rules.SCHEMA, copy)
    if not clean then
        ns.Log("error", "rules invalid: %s", tostring(err))
        return nil, "Invalid value."
    end
    Replica.Publish("rules", clean)
    invalidate()
    return true
end

-- May this character post an event of this kind? ("officers" kinds: officers only.)
function Rules.MayPost(kind, charKey)
    if Rules.Get().perm[kind] == "officers" then return Guild.IsOfficer(charKey) end
    return Guild.IsMember(charKey)
end

-- Is this character one of the guild's banker characters?
function Rules.IsBanker(charKey)
    if not charKey then return false end
    for _, name in ipairs(Rules.Get().bankers) do
        local _, key = ns.Banlist.CleanName(name)
        if key == charKey then return true end
    end
    return false
end

-- Points per unit of an item (hundredths), and whether it is listed.
function Rules.ItemValue(itemID)
    local p = Rules.Get().pts
    local v = p.items[itemID]
    if v then return v, true end
    return p.item, false
end

function Rules:OnEnable()
    Bus.On("Replica.Changed", function(_, kind) if kind == "rules" then invalidate() end end)
    -- Rank changes come with the roster: look again a little after, and now and then.
    Bus.On("Guild.Changed", function() ns.Coalesce("rules.keep", 60, function() pcall(rememberOfficers) end) end)
    ns.Ticker(600, function() pcall(rememberOfficers) end)
    Bus.On("Guild.Changed", invalidate)
end
