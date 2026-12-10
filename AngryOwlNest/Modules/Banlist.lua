----------------------------------------------------------------------
-- Angry Owl Nest - Shared banlist
--
-- Any member can report a player, with a reason (a preset, or "other" with a
-- note) and an optional note. The list is shared:
--   * by all my characters: my reports live in the account database, and
--     every character of mine publishes the same list;
--   * by the whole guild: each member's list is a "ban" record, replicated
--     like any other record, so it is the author's own word (Replica).
--
-- Moderation: I can withdraw my own reports; an officer can clear a name,
-- which hides every report on it made before the clearing ("banmod"
-- records, counted only while their author is an officer). A new report
-- made after a clearing shows again.
--
-- Nothing is ever sent to the reported player or posted in chat.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Banlist = ns:Module("Banlist", { deps = { "Replica", "Players", "Export" } })
ns.Banlist = Banlist

Banlist.REASONS = { "scam", "ninja", "toxic", "other" }
Banlist.MAX_MINE = 60        -- reports per account (the game's ignore list holds 50); older versions accept 64
Banlist.NOTE_MAX = 80
Banlist.NAME_MAX = 48
Banlist.MAX_CLEARED = 200

local S = Schema
local REASON = S.Tag()                           -- known: Banlist.REASONS
local ENTRY = S.Obj({
    n = S.Text(Banlist.NAME_MAX),
    k = REASON,
    t = S.Opt(S.Text(Banlist.NOTE_MAX)),
    at = S.Int(0, 2 ^ 40),
})
-- We write at most MAX_MINE entries but accept more: a later version may raise it.
Banlist.SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), e = S.List(ENTRY, 64) })
Banlist.MOD_SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), x = S.Map(S.Str(Banlist.NAME_MAX), S.Int(0, 2 ^ 40), Banlist.MAX_CLEARED) })

Replica.Kind("ban", { schema = Banlist.SCHEMA, max = 800 })
Replica.Kind("banmod", { schema = Banlist.MOD_SCHEMA, max = 200 })

local cache                  -- aggregated list, rebuilt on demand
local function invalidate()
    cache = nil
    Bus.Emit("Banlist.Changed")
end
Banlist._Invalidate = invalidate

----------------------------------------------------------------------
-- Names
----------------------------------------------------------------------
-- A name typed by a player or read from the game, cleaned. Returns the
-- display name and its key, or nil.
function Banlist.CleanName(raw)
    if type(raw) ~= "string" or (issecretvalue and issecretvalue(raw)) then return nil end
    local name = Util.DisplayName(Util.CleanText(raw, Banlist.NAME_MAX))
    if not name or #name < 2 or name:find("%d") then return nil end
    -- First letter up, as the game shows names.
    name = name:gsub("^%l", string.upper):gsub(" (%l)", function(c) return " " .. c:upper() end)
    return name, Util.Lower(name)
end

----------------------------------------------------------------------
-- My reports (account-wide)
----------------------------------------------------------------------
local function mine()
    local a = Store.Account()
    if type(a.bans) ~= "table" then a.bans = { u = 0, e = {} } end
    local clean = Schema.Validate(Banlist.SCHEMA, a.bans)
    if not clean then
        ns.Log("warn", "stored banlist invalid, reset")
        clean = { u = 0, e = {} }
    end
    a.bans = clean
    return clean
end
Banlist.Mine = mine

local function publishMine()
    invalidate()
    if not Guild.InGuild() then return end
    Replica.Publish("ban", mine())
end

-- Put a report in my list without sending it. Returns true, or nil and an error key.
local function addEntry(rawName, reason, note)
    local name, key = Banlist.CleanName(rawName)
    if not name then return nil, "Enter a character name." end
    local known = false
    for _, k in ipairs(Banlist.REASONS) do if k == reason then known = true end end
    if not known then return nil, "Pick a reason." end
    note = Util.CleanText(note or "", Banlist.NOTE_MAX)
    if note == "" then note = nil end
    if reason == "other" and not note then return nil, "Say why in the note." end
    if key == ns.Transport.MyKey() or Store.Account().chars[key] then return nil, "That is one of your characters." end
    local m = mine()
    for i = #m.e, 1, -1 do
        if Util.Lower(m.e[i].n) == key then table.remove(m.e, i) end
    end
    if #m.e >= Banlist.MAX_MINE then return nil, "You have too many reports: withdraw an old one first." end
    local now = Util.Now()
    m.e[#m.e + 1] = { n = name, k = reason, t = note, at = now }
    m.u = math.max(now, m.u + 1)
    return true
end

-- Add (or update) my report on a player. Returns true, or nil and an error key.
function Banlist.Add(rawName, reason, note)
    local ok, err = addEntry(rawName, reason, note)
    if ok then publishMine() end
    return ok, err
end

-- The game's ignore list (C_FriendList, 50 names at most), cleaned.
function Banlist.IgnoreNames()
    local F = C_FriendList
    if not (F and F.GetNumIgnores and F.GetIgnoreName) then return {} end
    local out = {}
    for i = 1, math.min(tonumber(F.GetNumIgnores()) or 0, 50) do
        local name = Banlist.CleanName(F.GetIgnoreName(i))
        if name then out[#out + 1] = name end
    end
    return out
end

-- Report everyone on my ignore list (one click, Banlist page). Names I already
-- reported keep my report. Returns added, skipped (full list, my own characters...).
function Banlist.ImportIgnores()
    local m, added, skipped = mine(), 0, 0
    local have = {}
    for _, e in ipairs(m.e) do have[Util.Lower(e.n)] = true end
    for _, name in ipairs(Banlist.IgnoreNames()) do
        local _, key = Banlist.CleanName(name)
        if not have[key] then
            if addEntry(name, "other", ns.L["From my ignore list"]) then
                added = added + 1
                have[key] = true
            else
                skipped = skipped + 1
            end
        end
    end
    if added > 0 then publishMine() end
    return added, skipped
end

-- Withdraw my report on a player.
function Banlist.Withdraw(key)
    local m = mine()
    local found = false
    for i = #m.e, 1, -1 do
        if Util.Lower(m.e[i].n) == key then table.remove(m.e, i); found = true end
    end
    if not found then return false end
    m.u = math.max(Util.Now(), m.u + 1)
    publishMine()
    return true
end

----------------------------------------------------------------------
-- Officer clearing (per guild)
----------------------------------------------------------------------
local function cleared()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    local clean = type(g.banmod) == "table" and Schema.Validate(Banlist.MOD_SCHEMA, g.banmod)
    g.banmod = clean or { u = 0, x = {} }
    return g.banmod
end

function Banlist.CanClear()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

-- An officer hides every report on `key` made until now.
function Banlist.Clear(key)
    if not Banlist.CanClear() then return false end
    local mod = cleared()
    if not mod then return false end
    local now = Util.Now()
    mod.x[key] = now
    if Util.Count(mod.x) > Banlist.MAX_CLEARED then
        -- Forget the oldest clearing.
        local oldK, oldT
        for k, t in pairs(mod.x) do if not oldT or t < oldT then oldK, oldT = k, t end end
        mod.x[oldK] = nil
    end
    mod.u = math.max(now, mod.u + 1)
    Replica.Publish("banmod", mod)
    invalidate()
    return true
end

----------------------------------------------------------------------
-- The shared list
----------------------------------------------------------------------
-- Every name, with its reports. Each player counts once: of the records of
-- one player's characters, only the newest counts.
function Banlist.Build()
    local clearedAt = {}
    for _, rec in Replica.Each("banmod") do
        if Guild.IsOfficer(rec.a) then
            for k, t in pairs(rec.d.x) do
                if not clearedAt[k] or t > clearedAt[k] then clearedAt[k] = t end
            end
        end
    end

    -- Newest record per player (alts grouped by the Players module).
    local newest = {}
    local myKey = ns.Transport.MyKey()
    for author, rec in Replica.Each("ban") do
        local p = ns.Players.OfChar(author)
        local who = p and p.id or author
        local cur = newest[who]
        if not cur or rec.d.u > cur.d.u then newest[who] = { a = author, d = rec.d, mine = p and p.mine } end
    end
    -- Mine from the account database, even outside a guild or before sync.
    local me = myKey and ns.Players.OfChar(myKey)
    newest[me and me.id or "me"] = { a = myKey or "me", d = mine(), mine = true }

    local byKey, list = {}, {}
    for _, src in pairs(newest) do
        for _, e in ipairs(src.d.e) do
            local key = Util.Lower(e.n)
            if not (clearedAt[key] and e.at <= clearedAt[key]) then
                local b = byKey[key]
                if not b then
                    b = { key = key, name = e.n, reports = {}, reasons = {}, last = 0 }
                    byKey[key] = b
                    list[#list + 1] = b
                end
                local info = ns.Players.CharInfo(src.a)
                b.reports[#b.reports + 1] = {
                    by = src.a, byName = info and info.name or src.a, class = info and info.class,
                    k = e.k, t = e.t, at = e.at, mine = src.mine or false,
                }
                b.reasons[e.k] = (b.reasons[e.k] or 0) + 1
                if e.at > b.last then b.last, b.name = e.at, e.n end
                if src.mine then b.mine = true end
            end
        end
    end
    for _, b in ipairs(list) do
        table.sort(b.reports, function(x, y) return x.at > y.at end)
        b.count = #b.reports
    end
    table.sort(list, function(x, y)
        if x.count ~= y.count then return x.count > y.count end
        return x.last > y.last
    end)
    cache = { list = list, byKey = byKey }
    return cache
end

local function ensure() return cache or Banlist.Build() end

function Banlist.Get(key) return key and ensure().byKey[key] or nil end

function Banlist.List(text)
    local q = text and text ~= "" and Util.Lower(text) or nil
    if not q then return ensure().list end
    local out = {}
    for _, b in ipairs(ensure().list) do
        if b.key:find(q, 1, true) then out[#out + 1] = b end
    end
    return out
end

-- "Arnaque, Ninja loot" for a name, or nil.
function Banlist.Summary(key)
    local b = Banlist.Get(key)
    if not b then return nil end
    local parts = {}
    local seen = {}
    for _, k in ipairs(Banlist.REASONS) do
        if b.reasons[k] then parts[#parts + 1] = ns.L[Banlist.ReasonLabel(k)]; seen[k] = true end
    end
    for k in pairs(b.reasons) do      -- a reason from a newer version: "Other", once
        if not seen[k] and not seen.other then parts[#parts + 1] = ns.L["Other"]; seen.other = true end
    end
    return table.concat(parts, ", "), b.count
end

local LABELS = { scam = "Scam", ninja = "Ninja loot", toxic = "Toxic behaviour", other = "Other" }
function Banlist.ReasonLabel(k) return LABELS[k] or LABELS.other end

-- Export section "banlist" (Modules/Export.lua).
ns.Export.Section("banlist", function()
    local Json, list = ns.Json, ns.Json.Array()
    for _, b in ipairs(Banlist.List()) do
        local reports = Json.Array()
        for i, r in ipairs(b.reports) do
            reports[i] = { by = Util.Slug(r.by) or r.by, reason = r.k, note = r.t or Json.null, at = Json.Time(r.at) }
        end
        list[#list + 1] = { name = b.name, slug = Util.Slug(b.name), reports = reports }
    end
    return list
end)

----------------------------------------------------------------------
-- Warnings: a reported player joins my group, invites me or whispers me
----------------------------------------------------------------------
local warned = {}            -- [key] = true, once per session and name

local function warn(rawName, where)
    if not Store.Settings().banAlerts then return end
    local _, key = Banlist.CleanName(rawName)
    if not key or warned[key] then return end
    local reasons, n = Banlist.Summary(key)
    if not reasons then return end
    warned[key] = true
    ns.Print(ns.Theme.Hex("danger", ns.L["Banlist"] .. " : ") .. string.format(ns.L[where], Banlist.Get(key).name)
        .. " (" .. reasons .. (n > 1 and string.format(ns.L[", %d reports"], n) or "") .. ")")
    if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
end
Banlist._Warn = warn
function Banlist._ResetWarnings() for k in pairs(warned) do warned[k] = nil end end

local function checkGroup()
    if not (GetNumGroupMembers and UnitName) then return end
    local n = GetNumGroupMembers()
    if n == 0 then return end
    local prefix = (IsInRaid and IsInRaid()) and "raid" or "party"
    for i = 1, n do
        local name = Util.UnitName(prefix .. i)
        if name then warn(name, "%s is in your group.") end
    end
end

function Banlist:OnEnable()
    Bus.On("Replica.Changed", function(_, kind) if kind == "ban" or kind == "banmod" then invalidate() end end)
    Bus.On("Players.Changed", invalidate)
    Bus.On("Guild.Changed", invalidate)
    Bus.On("GROUP_ROSTER_UPDATE", function() ns.Coalesce("banlist.group", 2, checkGroup) end)
    Bus.On("CHAT_MSG_WHISPER", function(_, _, sender) warn(sender, "%s whispered you.") end)
    -- A warning only: declining for the player is their call.
    Bus.On("PARTY_INVITE_REQUEST", function(_, inviter) warn(inviter, "%s invites you to a group.") end)
    -- Publish my list once the guild is known, so it reaches members who
    -- were offline when I last changed it (Replica only sends what differs).
    local published = false
    Bus.On("Guild.Changed", function()
        if not published and Guild.InGuild() and #mine().e > 0 then
            published = true
            ns.After(20, function()
                local own = Replica.Get("ban", ns.Transport.MyKey() or "")
                if not own or own.d.u < mine().u then Replica.Publish("ban", mine()) end
            end)
        end
    end)
end
