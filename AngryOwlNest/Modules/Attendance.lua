----------------------------------------------------------------------
-- Angry Owl Nest - Event attendance (kept by officers)
--
-- After an event, an officer confirms who came. That confirmation is kept
-- for good in an officer ledger ("att" records, several pages per officer,
-- like the donation ledger), because events themselves leave the calendar a
-- day after they start. Points (Modules/Points.lua) give each present player
-- the value the officers set for that kind of event (Rules: pts.event).
--
-- Only officers write: an organiser cannot hand out points to friends by
-- posting events nobody attended. If two officers confirm the same event,
-- the most recent confirmation counts.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Attendance = ns:Module("Attendance", { deps = { "Replica", "Players", "Events", "Banlist", "Export" } })
ns.Attendance = Attendance

Attendance.PAGE_SIZE = 60
Attendance.PAGE_BYTES = 6800
Attendance.MAX_PAGES = 250
Attendance.MAX_PRESENT = 40

local S = Schema
local STAMP = S.Int(0, 2 ^ 40)
local ENTRY = S.Obj({
    ev = S.Str(80, "^.+#%d+$"),          -- the event's key
    k = S.Tag(),                         -- its kind
    t = S.Text(48),                      -- its title (the event will be gone)
    at = STAMP,                          -- when it started
    v = STAMP,                           -- when it was confirmed
    w = S.List(S.Text(48), 64),          -- who came (character names); we write at most MAX_PRESENT
})
Attendance.PAGE_SCHEMA = S.Obj({ u = STAMP, e = S.List(ENTRY, 120) })

local function pageOk(id, author)
    if type(id) ~= "string" then return false end
    local who, n = id:match("^(.+)#(%d+)$")
    n = tonumber(n)
    return who == author and n ~= nil and n >= 1 and n <= Attendance.MAX_PAGES
end
Replica.Kind("att", { schema = Attendance.PAGE_SCHEMA, max = 2000, idOk = pageOk })

local cache
local function invalidate()
    cache = nil
    Bus.Emit("Attendance.Changed")
end

local function own()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    if type(g.att) ~= "table" then g.att = {} end
    for n, p in pairs(g.att) do
        g.att[n] = (type(n) == "number" and Schema.Validate(Attendance.PAGE_SCHEMA, p)) or nil
    end
    return g.att
end

-- My pages, back from the guild after a lost SavedVariables (D51).
Replica.OnRestore("att", function(id, data)
    local pages, n = own(), tonumber(id:match("#(%d+)$"))
    if pages and n and Replica.TakeBack(pages, n, data) then invalidate() end
end)

local function publishPage(n)
    ns.Coalesce("attendance.page." .. n, 2, function()
        local pages, me = own(), ns.Transport.MyKey()
        if pages and pages[n] and me then
            Replica.Publish("att", pages[n], me .. "#" .. n)
            invalidate()
        end
    end)
end

function Attendance.CanConfirm()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

-- Confirm who came to an event. present: a list of character keys or names.
-- Returns the number of players recorded, or nil and an error key.
function Attendance.Confirm(eventKey, present)
    if not Attendance.CanConfirm() then return nil, "Only officers can confirm attendance." end
    local p0 = own()
    if p0 and next(p0) == nil and not Replica.Settled() then
        return nil, "Getting your past records back from the guild: try again in a minute."
    end
    local ev = ns.Events.Get(eventKey)
    if not ev then return nil, "This event is no longer listed." end
    if ev.at > Util.Now() then return nil, "The event has not started yet." end
    local names, seen = {}, {}
    for _, who in ipairs(present or {}) do
        local name, key = ns.Banlist.CleanName(who)
        if key and not seen[key] and Guild.IsMember(key) and #names < Attendance.MAX_PRESENT then
            seen[key] = true
            local info = ns.Players.CharInfo(key)
            names[#names + 1] = info.name or name
        end
    end
    if #names == 0 then return nil, "Nobody to confirm." end
    local pages = own()
    if not pages then return nil, "Not in a guild" end
    local entry = { ev = eventKey, k = ev.kind, t = Util.CleanText(ev.title, 48), at = ev.at, v = Util.Now(), w = names }
    -- Replace my earlier confirmation of the same event (same occurrence for a weekly one).
    for n, page in pairs(pages) do
        for i, e in ipairs(page.e) do
            if e.ev == eventKey and e.at == ev.at then
                page.e[i] = entry
                page.u = math.max(Util.Now(), page.u + 1)
                publishPage(n)
                return #names
            end
        end
    end
    local last = 0
    for k in pairs(pages) do if k > last then last = k end end
    local page = pages[last]
    if page then
        page.e[#page.e + 1] = entry
        if #page.e > Attendance.PAGE_SIZE or #ns.Codec.Encode(page) > Attendance.PAGE_BYTES then
            page.e[#page.e] = nil
            page = nil
        end
    end
    if not page then
        last = last + 1
        if last > Attendance.MAX_PAGES then return nil, "The ledger is full." end
        page = { u = 0, e = { entry } }
        pages[last] = page
    end
    page.u = math.max(Util.Now(), page.u + 1)
    publishPage(last)
    return #names
end

-- Every confirmed event (latest confirmation per event), newest first:
-- { key, kind, title, at, confirmedAt, by, present = { charKey, ... } }.
function Attendance.Build()
    local byEvent = {}
    for _, rec in Replica.Each("att") do
        if ns.Rules.Trusted(rec.a) then
            for _, e in ipairs(rec.d.e) do
                local id = e.ev .. "@" .. e.at          -- one event occurrence
                local cur = byEvent[id]
                if not cur or e.v > cur.confirmedAt then
                    local present = {}
                    for i, n in ipairs(e.w) do present[i] = Util.CharKey(n) end
                    byEvent[id] = { key = e.ev, kind = e.k, title = e.t, at = e.at, confirmedAt = e.v, by = rec.a,
                        present = present }
                end
            end
        end
    end
    local list = {}
    for _, x in pairs(byEvent) do list[#list + 1] = x end
    table.sort(list, function(a, b) return a.at > b.at end)
    cache = { list = list, byEvent = byEvent }
    return cache
end

local function ensure() return cache or Attendance.Build() end
function Attendance.List() return ensure().list end
-- The confirmation of an event (its current occurrence if `at` is not given).
function Attendance.Of(eventKey, at)
    if not at then
        local ev = ns.Events.Get(eventKey)
        at = ev and ev.at
    end
    if at then return ensure().byEvent[eventKey .. "@" .. at] end
    local best
    for _, a in ipairs(ensure().list) do
        if a.key == eventKey and (not best or a.at > best.at) then best = a end
    end
    return best
end

ns.Export.Section("attendance", function()
    local Json, list = ns.Json, ns.Json.Array()
    for _, a in ipairs(Attendance.List()) do
        local present = Json.Array()
        for i, k in ipairs(a.present) do present[i] = Util.Slug(k) end
        list[#list + 1] = { event = a.key:gsub("^(.+)#", function(who) return Util.Slug(who) .. "#" end), kind = a.kind,
            title = a.title, started_at = Json.Time(a.at), confirmed_at = Json.Time(a.confirmedAt),
            confirmed_by = Util.Slug(a.by), present = present }
    end
    return list
end)

function Attendance:OnEnable()
    Bus.On("Replica.Changed", function(_, kind) if kind == "att" then invalidate() end end)
    Bus.On("Guild.Changed", invalidate)
end
