----------------------------------------------------------------------
-- Angry Owl Nest - Kill on sight (KOS)
--
-- The banlist's twin, for enemies: any member puts a player on the list
-- (with an optional note). The list is shared like the banlist: my entries
-- live in the account database and every character of mine publishes them
-- ("kos" record); an officer can clear a name ("kosmod", counted only while
-- its author is an officer). I can withdraw my own entries.
--
-- When my add-on sees a listed player (nameplate, mouse-over, target):
--   * a raid-warning style message on MY screen and a sound;
--   * no raid mark: SetRaidTarget is protected since 12.0 and WoW Forever
--     forbids add-ons that mark automatically (review 2026-12-10);
--   * the guild's add-ons are told "X seen at Zone" (an add-on message, never
--     chat), and they show a short line with a sound.
-- One alert per name every two minutes. Nothing is ever sent to the enemy.
-- Names are only readable outside the restricted cases (Midnight: names of
-- players stay readable in the open world); a secret name is just skipped.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Kos = ns:Module("Kos", { deps = { "Replica", "Players", "Banlist", "Export" } })
ns.Kos = Kos

Kos.MAX_MINE = 60
Kos.NOTE_MAX = 80
Kos.MAX_CLEARED = 200
Kos.QUIET = 120              -- seconds between two alerts for one name

-- Ready-made reasons (Kawa 2026-12-21): pick one instead of typing; "Other" needs a few words.
Kos.REASONS = {
    { key = "lowkill", label = "Killing low levels" },
    { key = "camp", label = "Camping" },
    { key = "sneak", label = "Sneaky attack" },
    { key = "other", label = "Other" },
}
local REASON_LABEL = {}
for _, r in ipairs(Kos.REASONS) do REASON_LABEL[r.key] = r.label end
-- The reason's words, or nil (an unknown word from a newer version reads "Other").
function Kos.ReasonLabel(k)
    if not k then return nil end
    return REASON_LABEL[k] or REASON_LABEL.other
end
-- "Camping", "Other: ganks at the bank", or the note alone (older entries).
function Kos.Why(k, note)
    local label = Kos.ReasonLabel(k)
    if label and k ~= "other" and REASON_LABEL[k] then
        return note and (label .. ": " .. note) or label
    end
    return note or label
end

local S = Schema
local NAME = S.Text(48)
-- k = the reason (0.40.0 on, Kawa 2026-12-21): one of Kos.REASONS; older versions ignore it.
local ENTRY = S.Obj({ n = NAME, t = S.Opt(S.Text(Kos.NOTE_MAX)), k = S.Opt(S.Tag()), at = S.Int(0, 2 ^ 40) })
Kos.SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), e = S.List(ENTRY, 64) })
Kos.MOD_SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), x = S.Map(S.Str(48), S.Int(0, 2 ^ 40), Kos.MAX_CLEARED) })
Kos.SEEN_SCHEMA = S.Obj({ n = NAME, z = S.Opt(S.Text(64)) })

Replica.Kind("kos", { schema = Kos.SCHEMA, max = 800 })
Replica.Kind("kosmod", { schema = Kos.MOD_SCHEMA, max = 200 })

local cache
local seen = {}              -- [key] = { at, zone, by } last sighting (this session)
local function invalidate()
    cache = nil
    Bus.Emit("Kos.Changed")
end

local function clean(raw) return ns.Banlist.CleanName(raw) end

----------------------------------------------------------------------
-- My entries (account-wide)
----------------------------------------------------------------------
local function mine()
    local a = Store.Account()
    local ok = type(a.kos) == "table" and Schema.Validate(Kos.SCHEMA, a.kos)
    a.kos = ok or { u = 0, e = {} }
    return a.kos
end

local function publishMine()
    invalidate()
    if Guild.InGuild() then Replica.Publish("kos", mine()) end
end

-- Files wiped (Kawa 2026-12-21: a name vanished): take my own list back from the
-- guild's copy, so the next name I add does not publish a list without the old ones.
Replica.OnRestore("kos", function(_, data)
    mine()
    if Replica.TakeBack(Store.Account(), "kos", data) then invalidate() end
end)

-- Put a player on the list (or update my note). `reason` = a Kos.REASONS key
-- (optional: /nest kos adds without one); "other" needs a note.
-- Returns true, or nil and an error key.
function Kos.Add(rawName, note, reason)
    local name, key = clean(rawName)
    if not name then return nil, "Enter a character name." end
    if key == ns.Transport.MyKey() or Store.Account().chars[key] then return nil, "That is one of your characters." end
    if reason ~= nil and not REASON_LABEL[reason] then return nil, "Pick a reason." end
    note = Util.CleanText(note or "", Kos.NOTE_MAX) or ""
    if reason == "other" and note == "" then return nil, "Write a few words for Other." end
    local m = mine()
    for i = #m.e, 1, -1 do
        if Util.Lower(m.e[i].n) == key then table.remove(m.e, i) end
    end
    if #m.e >= Kos.MAX_MINE then return nil, "You have too many names: withdraw an old one first." end
    local now = Util.Now()
    m.e[#m.e + 1] = { n = name, t = note ~= "" and note or nil, k = reason, at = now }
    m.u = math.max(now, m.u + 1)
    publishMine()
    return true
end

function Kos.Withdraw(key)
    local m, found = mine(), false
    for i = #m.e, 1, -1 do
        if Util.Lower(m.e[i].n) == key then table.remove(m.e, i); found = true end
    end
    if not found then return false end
    m.u = math.max(Util.Now(), m.u + 1)
    publishMine()
    return true
end

----------------------------------------------------------------------
-- Officer clearing
----------------------------------------------------------------------
local function cleared()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    g.kosmod = (type(g.kosmod) == "table" and Schema.Validate(Kos.MOD_SCHEMA, g.kosmod)) or { u = 0, x = {} }
    return g.kosmod
end

function Kos.CanClear()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

function Kos.Clear(key)
    if not Kos.CanClear() then return false end
    local mod = cleared()
    if not mod then return false end
    local now = Util.Now()
    mod.x[key] = now
    if Util.Count(mod.x) > Kos.MAX_CLEARED then
        local oldK, oldT
        for k, t in pairs(mod.x) do if not oldT or t < oldT then oldK, oldT = k, t end end
        mod.x[oldK] = nil
    end
    mod.u = math.max(now, mod.u + 1)
    Replica.Publish("kosmod", mod)
    invalidate()
    return true
end

----------------------------------------------------------------------
-- The shared list
----------------------------------------------------------------------
function Kos.Build()
    local clearedAt = {}
    for _, rec in Replica.Each("kosmod") do
        if Guild.IsOfficer(rec.a) then
            for k, t in pairs(rec.d.x) do
                if not clearedAt[k] or t > clearedAt[k] then clearedAt[k] = t end
            end
        end
    end
    local newest = {}
    for author, rec in Replica.Each("kos") do
        local p = ns.Players.OfChar(author)
        local who = p and p.id or author
        if not newest[who] or rec.d.u > newest[who].d.u then newest[who] = { a = author, d = rec.d, mine = p and p.mine } end
    end
    local myKey = ns.Transport.MyKey()
    local me = myKey and ns.Players.OfChar(myKey)
    newest[me and me.id or "me"] = { a = myKey or "me", d = mine(), mine = true }

    local byKey, list = {}, {}
    for _, src in pairs(newest) do
        for _, e in ipairs(src.d.e) do
            local key = Util.Lower(e.n)
            if not (clearedAt[key] and e.at <= clearedAt[key]) then
                local k = byKey[key]
                if not k then
                    k = { key = key, name = e.n, by = {}, last = 0 }
                    byKey[key] = k
                    list[#list + 1] = k
                end
                local info = ns.Players.CharInfo(src.a)
                k.by[#k.by + 1] = { by = src.a, byName = info and info.name or src.a, t = e.t, k = e.k, at = e.at, mine = src.mine }
                if e.at > k.last then k.last, k.name = e.at, e.n end
                if src.mine then k.mine = true end
            end
        end
    end
    for _, k in ipairs(list) do table.sort(k.by, function(x, y) return x.at > y.at end) end
    table.sort(list, function(x, y)
        local sx, sy = seen[x.key] and seen[x.key].at or 0, seen[y.key] and seen[y.key].at or 0
        if sx ~= sy then return sx > sy end
        return x.last > y.last
    end)
    cache = { list = list, byKey = byKey }
    return cache
end

local function ensure() return cache or Kos.Build() end
function Kos.Get(key) return key and ensure().byKey[key] or nil end
function Kos.Seen(key) return seen[key] end

-- Every sighting since I logged in, newest first: { key, name, at, zone, by, byName, listed }.
function Kos.Sightings()
    local out = {}
    for key, v in pairs(seen) do
        local k = Kos.Get(key)
        local info = v.by and ns.Players.CharInfo(v.by)
        out[#out + 1] = { key = key, name = k and k.name or key, at = v.at, zone = v.zone, by = v.by,
            byName = info and info.name or v.by, listed = k ~= nil }
    end
    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end
function Kos.List(text)
    text = Util.Lower((text or ""):match("^%s*(.-)%s*$"))
    if text == "" then return ensure().list end
    local out = {}
    for _, k in ipairs(ensure().list) do if k.key:find(text, 1, true) then out[#out + 1] = k end end
    return out
end

----------------------------------------------------------------------
-- Sightings
----------------------------------------------------------------------
local lastAlert = {}          -- [key] = time of my last alert for that name

local function zone()
    local z = GetZoneText and GetZoneText() or ""
    local sub = GetSubZoneText and GetSubZoneText() or ""
    if not Util.Readable(z) then z = "" end
    if not Util.Readable(sub) then sub = "" end
    if sub ~= "" and sub ~= z then z = (z ~= "" and (z .. ", ") or "") .. sub end
    return z ~= "" and Util.CleanText(z, 64) or nil
end

local function alertOnScreen(text)
    if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
        pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo.RAID_WARNING)
    end
    if Store.Settings().kosSound ~= false and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
        pcall(PlaySound, SOUNDKIT.RAID_WARNING)
    end
end

local function readable(v) return Util.Readable(v) and v end

-- The list's entry for a unit token (a player on the list), or nil.
function Kos.EntryOfUnit(unit)
    if not (UnitIsPlayer and readable(UnitIsPlayer(unit))) then return nil end
    local _, key = clean(Util.UnitName(unit))
    return key and Kos.Get(key) or nil
end

-- A unit token (nameplateN, mouseover, target): is it someone on the list?
function Kos.Check(unit)
    if not Store.Settings().kos then return end
    if not (UnitIsPlayer and readable(UnitIsPlayer(unit))) then return end
    local _, key = clean(Util.UnitName(unit))
    local k = key and Kos.Get(key)
    if not k then return end
    local now = Util.Now()
    if lastAlert[key] and now - lastAlert[key] < Kos.QUIET then return end
    lastAlert[key] = now
    local where = zone()
    seen[key] = { at = now, zone = where, by = ns.Transport.MyKey() }
    alertOnScreen(string.format(ns.L["KILL ON SIGHT: %s"], k.name))
    ns.Print(ns.Theme.Hex("danger", ns.L["Kill on sight"] .. " : ") .. k.name
        .. (k.by[1] and k.by[1].t and ("  (" .. k.by[1].t .. ")") or ""))
    if Guild.InGuild() then ns.Protocol.Send("kosseen", { n = k.name, z = where }, { channel = "GUILD" }) end
    invalidate()
end

-- Is the sighting's place ("Zone" or "Zone, Subzone") in my zone? Unknown place: no.
function Kos.SameZone(where)
    if type(where) ~= "string" then return false end
    local mineZ = GetZoneText and GetZoneText() or ""
    if not Util.Readable(mineZ) or mineZ == "" then return false end
    local theirs = where:match("^([^,]+)") or where
    return Util.Lower(theirs) == Util.Lower(mineZ)
end

-- Another member saw someone on the list.
local function onSeen(msg)
    local _, key = clean(msg.data.n)
    local k = key and Kos.Get(key)
    if not k or msg.senderKey == ns.Transport.MyKey() then return end
    local now = Util.Now()
    seen[key] = { at = now, zone = msg.data.z, by = msg.senderKey }
    invalidate()
    if not Store.Settings().kos then return end
    -- Only guildmates in the same zone get the alert (Kawa 2026-12-21: the whole map
    -- heard it). Everyone else just sees the sighting on the page, silently.
    if not Kos.SameZone(msg.data.z) then return end
    if lastAlert[key] and now - lastAlert[key] < Kos.QUIET then return end
    lastAlert[key] = now
    local who = (ns.Players.CharInfo(msg.senderKey) or {}).name or msg.senderKey
    ns.Print(ns.Theme.Hex("danger", ns.L["Kill on sight"] .. " : ")
        .. string.format(msg.data.z and ns.L["%s seen at %s by %s"] or ns.L["%s seen by %s"],
            k.name, msg.data.z or who, who))
    if Store.Settings().kosSound ~= false and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
        pcall(PlaySound, SOUNDKIT.RAID_WARNING)
    end
end
Kos._OnSeen = onSeen
function Kos._Reset() for k in pairs(lastAlert) do lastAlert[k] = nil end end

----------------------------------------------------------------------
-- Export section "kos"
----------------------------------------------------------------------
ns.Export.Section("kos", function()
    local Json, list = ns.Json, ns.Json.Array()
    for _, k in ipairs(Kos.List()) do
        local by = Json.Array()
        for i, b in ipairs(k.by) do
            by[i] = { by = Util.Slug(b.by) or b.by, note = b.t or Json.null, reason = b.k or Json.null, at = Json.Time(b.at) }
        end
        list[#list + 1] = { name = k.name, slug = Util.Slug(k.name), added = by }
    end
    return list
end)

----------------------------------------------------------------------
function Kos:OnInitialize()
    ns.Protocol.Register("kosseen", { channels = { GUILD = true }, authority = "self",
        schema = Kos.SEEN_SCHEMA, handler = onSeen })
end

function Kos:OnEnable()
    Bus.On("Replica.Changed", function(_, kind) if kind == "kos" or kind == "kosmod" then invalidate() end end)
    Bus.On("Players.Changed", invalidate)
    Bus.On("Guild.Changed", function()
        invalidate()
        if #mine().e > 0 and Guild.InGuild() then Replica.Publish("kos", mine()) end
    end)
    Bus.On("NAME_PLATE_UNIT_ADDED", function(_, unit) pcall(Kos.Check, unit) end)
    Bus.On("UPDATE_MOUSEOVER_UNIT", function() pcall(Kos.Check, "mouseover") end)
    Bus.On("PLAYER_TARGET_CHANGED", function() pcall(Kos.Check, "target") end)
end
