----------------------------------------------------------------------
-- Angry Owl Nest - Guild charter (Guild > Charter)
--
-- The guild's rules, written by officers, in two parts:
--   * the guild rules, which every member accepts once (and again when the
--     officers change them);
--   * the raid roster rules, which raiders accept.
-- Until a member has accepted the current guild rules, the window opens on
-- the charter (one click: "I accept"). Sync keeps working meanwhile.
--
-- Raiding outside the guild: a raider is free to, and tells an officer at
-- least one week before (Kawa's rule); the notice is shared with the
-- officers, the add-on flags late ones. Doing it often means not being
-- counted as one of the guild's raiders (Kawa, 2026-12-11).
--
--   "charter"  officer record: { u, g = guild text, r = raid text }; newest officer record wins.
--   "sign"     each player's acceptance: { u, g = version accepted, r = version accepted }.
--   "fchart"   officer record: { u, t = friends of the guild rules } (D67); newest officer record wins.
--              Members' add-ons send it to friends of the guild (Guests "gev"), who
--              accept it before anything else opens.
--   "away"     a player's notices: { u, e = { {n, x = raid, w = when, t = note, at} } }.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Charter = ns:Module("Charter", { deps = { "Replica", "Players", "Export" } })
ns.Charter = Charter

Charter.TEXT_MAX = 3000
Charter.NOTICE_DAYS = 7
Charter.MAX_NOTICES = 10

local S = Schema
Charter.SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), g = S.Opt(S.Text(3500)), r = S.Opt(S.Text(3500)) })
Charter.SIGN_SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), g = S.Opt(S.Int(0, 2 ^ 40)), r = S.Opt(S.Int(0, 2 ^ 40)) })
Charter.AWAY_SCHEMA = S.Obj({
    u = S.Int(0, 2 ^ 40),
    e = S.List(S.Obj({
        n = S.Int(1, 99),
        x = S.Text(48),                  -- which raid
        w = S.Int(0, 2 ^ 40),            -- when (day of the raid)
        t = S.Opt(S.Text(80)),
        at = S.Int(0, 2 ^ 40),           -- when the officers were told
    }), 20),
})
Charter.FRIEND_MAX = 1500             -- it rides in the whisper answer to a friend: kept short
Charter.FRIEND_SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), t = S.Opt(S.Text(1800)) })
Replica.Kind("charter", { schema = Charter.SCHEMA, max = 50 })
Replica.Kind("fchart", { schema = Charter.FRIEND_SCHEMA, max = 50 })
Replica.Kind("sign", { schema = Charter.SIGN_SCHEMA, max = 800 })
Replica.Kind("away", { schema = Charter.AWAY_SCHEMA, max = 800 })

-- What the officers start from. They rewrite it in game (Guild > Charter).
Charter.DEFAULT = {
    g = "ANGRY OWL GUILD RULES\n\n"
        .. "1. Respect: be decent with everyone, in the guild and outside.\n"
        .. "No insults, no harassment, no discrimination.\n"
        .. "2. Help each other: help newer players and share what you know.\n"
        .. "3. Guild loot is shared by the rules the officers announce.\n"
        .. "4. A problem with someone? Talk to an officer, not in public.\n\n"
        .. "(Starting text: officers rewrite it in Guild > Charter.)",
    r = "RAID ROSTER RULES\n\n"
        .. "Building a raid roster takes time and energy, and the officers and raid leaders who organize it "
        .. "give their free time to do so. Please respect that.\n\n"
        .. "- You're free to raid outside the guild, but tell an officer at least one week before "
        .. "(Guild > Charter, Raiding elsewhere).\n"
        .. "- If it happens often, we won't be able to count you as one of the guild's raiders.\n"
        .. "- Sign up for raids in the Calendar, be on time and ready (consumables, repairs).",
    f = "FRIENDS OF THE GUILD RULES\n\n"
        .. "You join our events as a guest. Thank you for coming!\n"
        .. "- Be on time and ready when you sign up.\n"
        .. "- Loot follows the rules the raid leader announces.\n"
        .. "- Be respectful with everyone.\n\n"
        .. "(Starting text: officers rewrite it in Guild > Charter.)",
}

-- The wire refuses line breaks inside a text (Schema Text turns them into
-- spaces): they travel as BREAK and come back as "\n". Older versions show
-- the mark where a line break should be.
Charter.BREAK = "\194\182"            -- the paragraph sign, UTF-8
function Charter.Wrap(text) return text and (text:gsub("\n", Charter.BREAK)) end
function Charter.Unwrap(text) return ((text or ""):gsub(Charter.BREAK, "\n")) end

local cache
local friendCache
local function invalidate()
    cache, friendCache = nil, nil
    Bus.Emit("Charter.Changed")
end

----------------------------------------------------------------------
-- The text
----------------------------------------------------------------------
-- { g, r, u (version: 0 = the default text), by }
function Charter.Get()
    if cache and cache.text then return cache.text end
    local best
    for _, rec in Replica.Each("charter") do
        if Guild.IsOfficer(rec.a) and (not best or rec.d.u > best.d.u) then best = rec end
    end
    local t = best and { g = Charter.Unwrap(best.d.g), r = Charter.Unwrap(best.d.r), u = best.d.u, by = best.a }
        or { g = Charter.DEFAULT.g, r = Charter.DEFAULT.r, u = 0 }
    cache = cache or {}
    cache.text = t
    return t
end

function Charter.CanEdit()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

-- The friends of the guild rules: { t, u (0 = the default text), by }.
function Charter.Friend()
    if friendCache then return friendCache end
    local best
    for _, rec in Replica.Each("fchart") do
        if Guild.IsOfficer(rec.a) and (not best or rec.d.u > best.d.u) then best = rec end
    end
    friendCache = best and { t = Charter.Unwrap(best.d.t), u = best.d.u, by = best.a }
        or { t = Charter.DEFAULT.f, u = 0 }
    return friendCache
end

local function clean(s, max)
    s = (s or ""):gsub("\r", ""):gsub("|", "/"):match("^%s*(.-)%s*$")
    return s ~= "" and Charter.Wrap(s:sub(1, max)) or nil
end

-- Officer: save the texts. Only a text that changed is published, so members
-- accept again only when their rules changed, friends only when theirs did.
-- friendText nil = leave the friends' rules as they are.
function Charter.Save(guildText, raidText, friendText)
    if not Charter.CanEdit() then return nil, "Only officers can change the charter." end
    local cur = Charter.Get()
    local g, r = clean(guildText, Charter.TEXT_MAX), clean(raidText, Charter.TEXT_MAX)
    if Charter.Unwrap(g) ~= cur.g or Charter.Unwrap(r) ~= cur.r then
        local d = Schema.Validate(Charter.SCHEMA, { u = Util.Now(), g = g, r = r })
        if not d then return nil, "Unknown page." end
        Replica.Publish("charter", d)
    end
    if friendText ~= nil then
        local f = clean(friendText, Charter.FRIEND_MAX)
        if Charter.Unwrap(f) ~= Charter.Friend().t then
            local d = Schema.Validate(Charter.FRIEND_SCHEMA, { u = Util.Now(), t = f })
            if not d then return nil, "Unknown page." end
            Replica.Publish("fchart", d)
        end
    end
    invalidate()
    return true
end

----------------------------------------------------------------------
-- Accepting (account-wide: one click covers all my characters)
----------------------------------------------------------------------
local function mySign()
    local a = Store.Account()
    local g = Guild.Name() or "?"
    a.signs = type(a.signs) == "table" and a.signs or {}
    local ok = type(a.signs[g]) == "table" and Schema.Validate(Charter.SIGN_SCHEMA, a.signs[g])
    a.signs[g] = ok or { u = 0 }
    return a.signs[g]
end

-- My acceptance, back from the guild after a lost SavedVariables (D51): no
-- need to accept the same rules again.
Replica.OnRestore("sign", function(_, data)
    local a, g = Store.Account(), Guild.Name() or "?"
    mySign()
    if Replica.TakeBack(a.signs, g, data) then invalidate() end
end)

-- part: "g" (guild rules) or "r" (raid roster rules).
function Charter.Accept(part)
    if part ~= "g" and part ~= "r" then return false end
    local s = mySign()
    s[part] = Charter.Get().u
    s.u = math.max(Util.Now(), s.u + 1)
    if Guild.InGuild() then Replica.Publish("sign", s) end
    invalidate()
    return true
end

-- Have I accepted the current text of this part?
function Charter.Accepted(part)
    local s = mySign()
    return s[part] ~= nil and s[part] >= Charter.Get().u
end

-- Should the window open on the charter? In a guild and never accepted any
-- version of the guild rules (Kawa 2026-12-14: sign once; when officers change
-- the rules later, members are told on Home, not blocked).
function Charter.MustSign()
    return Guild.InGuild() and mySign().g == nil
end

----------------------------------------------------------------------
-- Raiding elsewhere
----------------------------------------------------------------------
local function myAway()
    local a = Store.Account()
    local g = Guild.Name() or "?"
    a.away = type(a.away) == "table" and a.away or {}
    local ok = type(a.away[g]) == "table" and Schema.Validate(Charter.AWAY_SCHEMA, a.away[g])
    a.away[g] = ok or { u = 0, e = {} }
    return a.away[g]
end

local function publishAway()
    invalidate()
    if Guild.InGuild() then Replica.Publish("away", myAway()) end
end

-- Tell the officers: raid name, day (time), note. Returns true, or nil and an error.
function Charter.TellAway(raid, when, note)
    raid = Util.CleanText(raid or "", 48)
    if raid == "" then return nil, "Say which raid." end
    when = tonumber(when)
    if not when then return nil, "Say when." end
    local m = myAway()
    local now = Util.Now()
    for i = #m.e, 1, -1 do if m.e[i].w < now - 86400 then table.remove(m.e, i) end end
    if #m.e >= Charter.MAX_NOTICES then return nil, "Too many notices." end
    local used = {}
    for _, e in ipairs(m.e) do used[e.n] = true end
    local n = 1
    while used[n] do n = n + 1 end
    note = Util.CleanText(note or "", 80)
    m.e[#m.e + 1] = { n = n, x = raid, w = math.floor(when), t = note ~= "" and note or nil, at = now }
    m.u = math.max(now, m.u + 1)
    publishAway()
    return true
end

function Charter.CancelAway(n)
    local m = myAway()
    for i, e in ipairs(m.e) do
        if e.n == n then
            table.remove(m.e, i)
            m.u = math.max(Util.Now(), m.u + 1)
            publishAway()
            return true
        end
    end
    return false
end

-- Notices still to come: { player, name, raid, when, note, at, late (less than a week's notice), mine, n }
function Charter.Notices()
    local now = Util.Now()
    -- Newest record per player; mine comes from my own database.
    local newest = {}
    for author, rec in Replica.Each("away") do
        local p = ns.Players.OfChar(author)
        local who = p and p.id or author
        if Guild.IsMember(author) and (not newest[who] or rec.d.u > newest[who].d.u) then
            newest[who] = { a = author, d = rec.d }
        end
    end
    local me = ns.Transport.MyKey()
    if me then
        local myP = ns.Players.OfChar(me)
        newest[myP and myP.id or me] = { a = me, d = myAway(), mine = true }
    end
    local out = {}
    for who, v in pairs(newest) do
        local p = ns.Players.OfChar(v.a)
        local info = ns.Players.CharInfo(v.a)
        for _, e in ipairs(v.d.e) do
            if e.w >= now - 86400 then
                out[#out + 1] = { player = who, name = (p and p.name) or (info and info.name) or v.a, raid = e.x,
                    when = e.w, note = e.t, at = e.at, n = e.n, mine = v.mine == true,
                    late = (e.w - e.at) < Charter.NOTICE_DAYS * 86400 }
            end
        end
    end
    table.sort(out, function(x, y) return x.when < y.when end)
    return out
end

----------------------------------------------------------------------
-- Who accepted (officers)
----------------------------------------------------------------------
-- { { name, id, g = true/false, r = true/false } } for every player of the roster.
function Charter.Signatures()
    local cur = Charter.Get().u
    local best = {}
    for author, rec in Replica.Each("sign") do
        local p = ns.Players.OfChar(author)
        local who = p and p.id or author
        if not best[who] or rec.d.u > best[who].u then best[who] = rec.d end
    end
    local me = ns.Transport.MyKey()
    local myP = me and ns.Players.OfChar(me)
    if myP then best[myP.id] = mySign() end
    local out = {}
    for _, p in ipairs(ns.Players.List and ns.Players.List("") or {}) do
        local s = best[p.id] or {}
        out[#out + 1] = { name = p.name, id = p.id, g = (s.g or -1) >= cur, r = (s.r or -1) >= cur }
    end
    table.sort(out, function(a, b)
        if a.g ~= b.g then return not a.g end
        return a.name < b.name
    end)
    return out
end

----------------------------------------------------------------------
-- Export section "charter"
----------------------------------------------------------------------
ns.Export.Section("charter", function()
    local Json = ns.Json
    local t = Charter.Get()
    local signed, notices = Json.Array(), Json.Array()
    for _, s in ipairs(Charter.Signatures()) do
        signed[#signed + 1] = { player = s.name, guild_rules = s.g, raid_rules = s.r }
    end
    for _, n in ipairs(Charter.Notices()) do
        notices[#notices + 1] = { player = n.name, raid = n.raid, day = Json.Time(n.when), told_at = Json.Time(n.at),
            late = n.late, note = n.note or Json.null }
    end
    return { version = t.u, guild_rules = t.g, raid_rules = t.r, signed = signed, raid_elsewhere = notices }
end)

function Charter:OnEnable()
    Bus.On("Replica.Changed", function(_, kind)
        if kind == "charter" or kind == "fchart" or kind == "sign" or kind == "away" then invalidate() end
    end)
    Bus.On("Players.Changed", invalidate)
    Bus.On("Guild.Changed", function()
        invalidate()
        if Guild.InGuild() then
            local s = mySign()
            if s.u > 0 then Replica.Publish("sign", s) end
            if #myAway().e > 0 then Replica.Publish("away", myAway()) end
        end
    end)
end
