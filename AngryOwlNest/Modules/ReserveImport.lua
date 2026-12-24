----------------------------------------------------------------------
-- Angry Owl Nest - Soft reserves made on a website (D140)
--
-- Kawa, 2026-12-24: a pick-up raid where people don't have the add-on. They
-- reserve on a website (softres.it has the Forever raids), the organiser or
-- an officer copies the site's export and pastes it in My hub > My loot &
-- reserves > Import a list. The reserves then count like the ones made in
-- the add-on (Reserves.Build adds them): loot list, tooltips, Master loot.
--
-- Read here (RI.Read), told apart by itself:
--   Gargul export   base64 of zlib-compressed JSON (Core/Unpack.lua):
--                   { softreserves = { { name, class, items = { { id } } } }, hardreserves = { { id } } }.
--                   Plain base64 JSON of the same shape works too.
--   CSV             a first line with column names, one line per reserve:
--                   "Item ID" / ItemId, "Raider Name" / Name, "Raider Class" / Class.
--
--   "sri"  one record per list, "<author>#<slot>": { u, ev = event key, at = its
--          start, p = players { n = name, c = class, i = item ids } }. An empty
--          p = the list was removed. Newest record wins. Counts only from an
--          officer or the event's own organiser, confirmed copies only.
--
-- A reserve made in the add-on wins over the same player's line in the list.
-- Names are matched with the raid group and the guild (RI.Match): websites
-- let people write anything.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Events, Unpack = ns.Events, ns.Unpack
local RI = ns:Module("ReserveImport", { deps = { "Replica", "Players", "Events", "Reserves" } })
ns.ReserveImport = RI

RI.SLOTS = 20                      -- raid nights one author can hold lists for
RI.KEEP = 2 * 24 * 3600            -- a slot is free again this long after the raid
RI.MAX_PLAYERS = 60
RI.MAX_BYTES = 6800                -- one record must fit in a message

local S = Schema
local STAMP = S.Int(0, 2 ^ 40)
RI.SCHEMA = S.Obj({ u = STAMP, ev = S.Str(80, "^.+#%d+$"), at = STAMP,
    p = S.List(S.Obj({ n = S.Text(48), c = S.Opt(S.Str(16, "^%u+$")), i = S.List(ns.Reserves.ITEM, 4) }), RI.MAX_PLAYERS) })
local function slotOf(id, author)
    local n = type(id) == "string" and id:sub(1, #author + 1) == author .. "#" and tonumber(id:match("#(%d+)$"))
    return n and id == author .. "#" .. n and n >= 1 and n <= RI.SLOTS and n or nil
end
Replica.Kind("sri", { schema = RI.SCHEMA, max = 200, idOk = function(id, author) return slotOf(id, author) ~= nil end })

local function mine()
    local name = Guild.Name()
    local g = name and Store.Guild(name)
    if not g then return nil end
    if type(g.sri) ~= "table" then g.sri = {} end
    return g.sri
end
Replica.OnRestore("sri", function(id, data)
    local me, t = ns.Transport.MyKey(), mine()
    local n = me and t and slotOf(id, me)
    if n and Replica.TakeBack(t, n, data) then ns.Reserves._Invalidate() end
end)

----------------------------------------------------------------------
-- Reading a pasted export
----------------------------------------------------------------------
local CLASSES = { WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true, SHAMAN = true,
    MAGE = true, WARLOCK = true, DRUID = true }
local function classOf(v)
    v = type(v) == "string" and v:gsub("[^%a]", ""):upper() or nil
    return v and CLASSES[v] and v or nil
end
local function itemOf(v)
    v = tonumber(v)
    return v and v >= 1 and v < 2 ^ 31 and v == math.floor(v) and v or nil
end

-- Collects { name, class, items } per player, whatever the format.
local function collector()
    local list, byKey = {}, {}
    return list, function(name, class, id)
        name = type(name) == "string" and Util.CleanText(name, 48) or nil
        local key = name and Util.CharKey(name)
        id = itemOf(id)
        if not (key and id) then return end
        local p = byKey[key]
        if not p then
            p = { name = Util.DisplayName(name), key = key, class = classOf(class), items = {} }
            byKey[key] = p
            list[#list + 1] = p
        end
        for _, x in ipairs(p.items) do if x == id then return end end
        p.items[#p.items + 1] = id
    end
end

-- CSV text -> rows of fields. Quoted fields may hold separators and line breaks.
local function csvRows(text)
    local head = text:match("^[^\r\n]*")
    local sep = ","
    for _, s in ipairs({ "\t", ";" }) do
        if not head:find(",", 1, true) and head:find(s, 1, true) then sep = s end
    end
    local rows, row, field, quoted, pos = {}, {}, {}, false, 1
    local function endField() row[#row + 1] = table.concat(field); field = {} end
    local function endRow()
        endField()
        rows[#rows + 1] = row
        row = {}
    end
    while pos <= #text do
        local c = text:sub(pos, pos)
        if quoted then
            if c == '"' and text:sub(pos + 1, pos + 1) == '"' then field[#field + 1] = '"'; pos = pos + 1
            elseif c == '"' then quoted = false
            else field[#field + 1] = c end
        elseif c == '"' then quoted = true
        elseif c == sep then endField()
        elseif c == "\n" then endRow()
        elseif c ~= "\r" then field[#field + 1] = c end
        pos = pos + 1
    end
    if #field > 0 or #row > 0 then endRow() end
    return rows
end

-- The column names the sites use, without spaces and capitals.
local COLUMNS = { itemid = "id", id = "id", name = "name", raidername = "name", character = "name", charactername = "name",
    player = "name", playername = "name", class = "class", raiderclass = "class" }

local function readCsv(text)
    local rows = csvRows(text)
    local col = {}
    for i, title in ipairs(rows[1] or {}) do
        local what = COLUMNS[(title:lower():gsub("[^%a]", ""))]
        if what and not col[what] then col[what] = i end
    end
    if not (col.id and col.name) then return nil end
    local list, add = collector()
    for i = 2, #rows do
        local r = rows[i]
        add(r[col.name], col.class and r[col.class], r[col.id])
    end
    return { players = list, hr = {} }
end

local function readJson(text)
    local data = Unpack.Json(text)
    if type(data) ~= "table" or type(data.softreserves) ~= "table" then return nil end
    local list, add = collector()
    for _, p in ipairs(data.softreserves) do
        if type(p) == "table" and type(p.items) == "table" then
            for _, it in ipairs(p.items) do add(p.name, p.class, type(it) == "table" and it.id or it) end
        end
    end
    local hr = {}
    for _, it in ipairs(type(data.hardreserves) == "table" and data.hardreserves or {}) do
        hr[#hr + 1] = itemOf(type(it) == "table" and it.id or it)
    end
    return { players = list, hr = hr }
end

-- A pasted text -> { players = { { name, key, class, items } }, hr = { item ids } }, or nil and why not.
function RI.Read(text)
    text = type(text) == "string" and text:gsub("^\239\187\191", ""):match("^%s*(.-)%s*$") or ""
    if text == "" then return nil, "Nothing to read yet." end
    if #text > Unpack.MAX_IN then return nil, "This text is too long for a reserve list." end
    if text:find("^%a+://%S+$") or text:find("^[%w%.%-]+%.%a+/%S*$") then
        return nil, "This is the link of the page. On the website, click Gargul or CSV, copy the text it shows and paste it here."
    end
    local out
    if text:sub(1, 1) == "{" then out = readJson(text)
    elseif text:find("\n") or text:find("[,;\t]") then out = readCsv(text) end
    if not out then
        local bytes = Unpack.Base64(text)
        out = bytes and readJson(bytes:sub(1, 1) == "{" and bytes or Unpack.Zlib(bytes) or "")
    end
    if not out then
        return nil, "This is not a reserve list the add-on can read. On the website, click Gargul or CSV and copy the whole text."
    end
    if #out.players == 0 then return nil, "Nobody has reserved anything in this list yet." end
    if #out.players > RI.MAX_PLAYERS then return nil, "Too many players in this list." end
    return out
end

----------------------------------------------------------------------
-- Who is who: the names of a website against the group and the guild
----------------------------------------------------------------------
local group = {}                   -- [character key] = name, the raid or party I am in
local function readGroup()
    local old, fresh, unreadable = group, {}, false
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    if IsInGroup and IsInGroup() and n > 1 then
        local raid = IsInRaid and IsInRaid()
        for i = 1, raid and n or n - 1 do
            local name = Util.UnitName((raid and "raid" or "party") .. i)
            local key = name and Util.CharKey(name)
            if key then fresh[key] = name else unreadable = true end
        end
        local me = ns.Transport.MyKey()
        if me then fresh[me] = Util.UnitName("player") or old[me] or me end
        -- Names the game hides or has not loaded: keep the ones I knew.
        if unreadable then for key, name in pairs(old) do fresh[key] = fresh[key] or name end end
    end
    group = fresh
end
function RI.InGroup(key) return group[key] ~= nil end

-- { key, name, where = "group" | "guild" | nil } for a name of the list. The full
-- name first; a first name alone counts when only one player has it.
-- twins = several players of the group have that first name.
function RI.Match(p)
    if group[p.key] then return { key = p.key, name = group[p.key], where = "group" } end
    if Guild.IsMember(p.key) then
        return { key = p.key, name = ns.Players.CharInfo(p.key).name or p.name, where = "guild" }
    end
    if not p.key:find(" ", 1, true) then
        local function only(step, state, first)
            local found, n = nil, 0
            for key in step, state, first do
                if key:match("^(%S+)") == p.key then found, n = key, n + 1 end
            end
            return found, n
        end
        local key, n = only(pairs(group))
        if n == 1 then return { key = key, name = group[key], where = "group" } end
        if n > 1 then return { key = p.key, name = p.name, twins = true } end
        key, n = only(Guild.Each())
        if n == 1 and next(group) == nil then
            return { key = key, name = ns.Players.CharInfo(key).name or p.name, where = "guild" }
        end
    end
    return { key = p.key, name = p.name }
end

----------------------------------------------------------------------
-- The list of an event
----------------------------------------------------------------------
local function playerOf(key)
    local p = ns.Players.OfChar(key)
    return p and p.id or key
end
local function sameNight(ev, at, d) return not ev.weekly or math.abs(d.at - at) < Events.WEEK / 2 end

local function newest(ev, at)
    local other = Events.OtherPart(ev, at)          -- a raid over 2 days: one list for both parts
    local best
    for _, rec in Replica.Each("sri") do
        local d = rec.d
        local key = Events._alias and Events._alias[d.ev] or d.ev
        if (key == ev.key or (other and key == other.key)) and sameNight(ev, at, d) and Guild.IsMember(rec.a)
            and (Guild.IsOfficer(rec.a) or playerOf(rec.a) == playerOf(ev.author))
            and (not best or d.u > best.d.u) then best = rec end
    end
    return best
end

-- The list that counts for one night of an event: { players, by, u }, or nil.
function RI.For(ev, at)
    local best = ev and newest(ev, at or ev.at)
    if not best or #best.d.p == 0 then return nil end
    local players = {}
    for i, p in ipairs(best.d.p) do
        players[i] = { name = p.n, key = Util.CharKey(p.n) or p.n, class = p.c, items = p.i }
    end
    return { players = players, by = best.a, u = best.d.u }
end

-- The list's players for Reserves.Build: `taken(key, player)` tells who already reserved in the add-on.
-- Returns { { key, name, class, player, items, guest, import, os } }.
function RI.Reservers(ev, taken)
    local list, out, seen = RI.For(ev), {}, {}
    local me = ns.Transport.MyKey()
    local myPlayer = me and playerOf(me)
    for _, p in ipairs(list and list.players or {}) do
        local m = RI.Match(p)
        local member = Guild.IsMember(m.key)
        local player = member and playerOf(m.key) or "guest:" .. m.key
        local items = ns.Reserves.Clean(ev, p.items)
        -- Not picked for the raid (D124): only for people who answer in the add-on, and never once they are in the group.
        local benched = member and not group[m.key] and ns.Picks.InReserve(ev, player)
        if #items > 0 and not benched and not seen[player] and not taken(m.key, player) then
            seen[player] = true
            out[#out + 1] = { key = m.key, name = m.name, class = p.class or (member and ns.Players.CharInfo(m.key).class) or nil,
                player = player, items = items, os = {}, guest = not member, import = true,
                mine = member and myPlayer ~= nil and player == myPlayer }
        end
    end
    return out
end

-- The soft reserves each the event will have once this list is saved: its own, or the list's when they are off.
function RI.LimitFor(ev, players)
    if (ev.reserves or 0) > 0 then return ev.reserves end
    local most = 0
    for _, p in ipairs(players) do most = math.max(most, #p.items) end
    return math.min(most, Events.SR_MAX)
end

-- What the organiser must know about each line, problems first:
-- { p, name, class, items = { { id, off = "hard" | "limit" | nil, unknown } }, word, ok, bad, badName }.
function RI.Check(ev, players, hr)
    local limit, rows, inGroup = RI.LimitFor(ev, players), {}, next(group) ~= nil
    local hard = {}
    for _, id in ipairs(ev.hr or {}) do hard[id] = true end
    for _, id in ipairs(hr or {}) do hard[id] = true end
    local taken = {}
    for _, w in ipairs(ns.Reserves.Of(ev.key).list) do
        if not w.import then taken[w.key], taken[w.player] = true, true end
    end
    for _, p in ipairs(players) do
        local m = RI.Match(p)
        local row = { p = p, name = m.name, class = p.class, items = {}, bad = false }
        local n = 0
        for i, id in ipairs(p.items) do
            local it = { id = id, unknown = ev.instance ~= nil and not ns.Loot.Has(ev.instance, id) }
            if hard[id] then it.off = "hard"
            elseif n >= limit then it.off = "limit"
            else n = n + 1 end
            if it.off or it.unknown then row.bad = true end
            row.items[i] = it
        end
        if taken[m.key] or (Guild.IsMember(m.key) and taken[playerOf(m.key)]) then
            row.word = "Reserved in the add-on: that one counts"
        elseif m.twins then row.word, row.bad, row.badName = "Several players have this first name", true, true
        elseif m.where == "group" then row.word, row.ok = "In your group", true
        elseif inGroup then row.word, row.bad, row.badName = "Not in your group: check the name", true, true
        elseif m.where == "guild" then row.word, row.ok = "Guild member", true
        else row.word = "Not in the guild" end
        rows[#rows + 1] = row
    end
    table.sort(rows, function(a, b)
        if a.bad ~= b.bad then return a.bad end
        return Util.Lower(a.name) < Util.Lower(b.name)
    end)
    return rows
end

-- The raid most of the list's items come from, or nil.
function RI.InstanceOf(players)
    local best, votes = nil, {}
    for _, p in ipairs(players) do
        for _, id in ipairs(p.items) do
            for _, w in ipairs(ns.Loot.Where(id) or {}) do
                votes[w.inst.k] = (votes[w.inst.k] or 0) + 1
                if not best or votes[w.inst.k] > votes[best] then best = w.inst.k end
            end
        end
    end
    return best
end

----------------------------------------------------------------------
-- Saving and removing (organiser or officer)
----------------------------------------------------------------------
local function publish(ev, at, players)
    local me, t = ns.Transport.MyKey(), mine()
    if not (me and t) then return false, "Not in a guild" end
    local slot, free
    for n = 1, RI.SLOTS do
        local d = t[n]
        if type(d) ~= "table" or d.at + RI.KEEP < Util.Now() then free = free or n
        elseif d.ev == ev.key and sameNight(ev, at, d) then slot = n end
    end
    slot = slot or free
    if not slot then return false, "You hold lists for too many raids: wait until one is over." end
    -- Newer than any list it replaces, another officer's too.
    local old = newest(ev, at)
    local u = math.max(Util.Now(), old and old.d.u + 1 or 0, type(t[slot]) == "table" and t[slot].u + 1 or 0)
    local data = { u = u, ev = ev.key, at = at, p = players }
    if #ns.Codec.Encode(data) > RI.MAX_BYTES then return false, "Too many players in this list." end
    t[slot] = data
    Replica.Publish("sri", data, me .. "#" .. slot)
    ns.Reserves._Invalidate()
    return true
end

-- Save a list read by RI.Read for one night of an event. It also counts while the reserves are
-- locked: the organiser decides, like for hard reserves. The website's hard reserves join the
-- event's, and an event without soft reserves gets them. Returns true, or false and why not.
function RI.Save(key, list, at)
    local ev = Events.Get(key)
    if not ev or ev.cancelled then return false, "This event is no longer listed." end
    if not Events.CanEdit(ev) then return false, "Only the organiser or an officer can import a list." end
    at = at or ev.at
    local players = {}
    for i, p in ipairs(list.players) do
        local items = {}
        for n = 1, math.min(#p.items, 4) do items[n] = p.items[n] end
        players[i] = { n = p.name, c = p.class, i = items }
    end
    -- What the website hard reserved and the add-on doesn't yet.
    local hr, have, more = {}, {}, false
    for _, id in ipairs(ev.hr or {}) do hr[#hr + 1] = id; have[id] = true end
    for _, id in ipairs(list.hr or {}) do
        if not have[id] and #hr < Events.HR_MAX then hr[#hr + 1] = id; have[id] = true; more = true end
    end
    local limit = RI.LimitFor(ev, list.players)
    local ok, err = publish(ev, at, players)
    if not ok then return false, err end
    if more or limit ~= (ev.reserves or 0) or not ev.instance then
        ok, err = Events.Edit(ev.key, { instance = ev.instance or RI.InstanceOf(list.players), reserves = limit, hr = hr })
        if not ok then return false, err end
    end
    return true
end

function RI.Remove(key, at)
    local ev = Events.Get(key)
    if not ev then return false, "This event is no longer listed." end
    if not Events.CanEdit(ev) then return false, "Only the organiser or an officer can import a list." end
    return publish(ev, at or ev.at, {})
end

function RI:OnEnable()
    local function regroup()
        readGroup()
        if next(Replica.Bucket("sri") or {}) ~= nil then ns.Reserves._Invalidate() end
    end
    Bus.On("Replica.Changed", function(_, kind) if kind == "sri" then ns.Reserves._Invalidate() end end)
    Bus.On("GROUP_ROSTER_UPDATE", function() ns.Coalesce("sri.group", 1, regroup) end)
    ns.After(5, regroup)
end

function RI._ReadGroup() readGroup() end
