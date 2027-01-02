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
    -- Revoked access (D84, 0.16.0 on): character keys every guild add-on ignores.
    rv = S.Opt(S.List(S.Str(64), 120)),
    -- Trusted friends of the guild (0.27.0 on, Kawa 2026-12-15): character keys of
    -- friends the officers allow to post raids. Other friends post the other kinds.
    tf = S.Opt(S.List(S.Str(64), 60)),
    -- The Discord invite links (0.32.0 on, Kawa 2026-12-17), shown with a copy box (an
    -- add-on cannot open a web page): dc for members, df for friends of the
    -- guild (their Connection page). Two links: friends do not join the members' one.
    dc = S.Opt(S.Str(100, "^https://[%w%.%-/_]+$")),
    df = S.Opt(S.Str(100, "^https://[%w%.%-/_]+$")),
    -- Events and sign-ups also go to the Discord channel linked to the guild (0.42.0 on,
    -- Modules/DiscordLink.lua), for the guild's bot.
    dl = S.Opt(S.Bool()),
    -- Guild tax (0.46.0 on, Modules/Tax.lua): r recommended percentage, off = income
    -- sources that do not count (all count by default), s = the officers' own presentation text.
    tx = S.Opt(S.Obj({ r = S.Opt(S.Int(0, 100)), s = S.Opt(S.Text(1200)), off = S.Opt(S.Map(S.Tag(), S.Bool(), 16)) })),
    -- What members must fill in (0.55.0 on, Modules/MustDo.lua): on unless switched off.
    -- nw = spec and week not required, nr = raids of the next 7 days not required.
    mu = S.Opt(S.Obj({ nw = S.Opt(S.Bool()), nr = S.Opt(S.Bool()) })),
    -- Later: shop, tasks per rank... (new optional fields; older versions ignore them)
})
Rules.REVOKE_MAX = 100
Rules.TRUSTED_FRIENDS_MAX = 50
Replica.Kind("rules", { schema = Rules.SCHEMA, max = 50 })

Rules.DEFAULTS = {
    pts = { gold = 100, item = 0, items = {}, bonus = 100, event = {} },
    -- Who may post each kind of event: everyone by default (Kawa 2026-12-14:
    -- a raid officer whose rank lacks the in-game officer box was blocked).
    -- Officers can still set a kind to "officers" in Officer tools.
    perm = {},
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
        rv = Util.Copy(d.rv or {}),
        tf = Util.Copy(d.tf or {}),
        dc = d.dc, df = d.df, dl = d.dl == true,
        tx = { r = d.tx and d.tx.r or nil, s = d.tx and d.tx.s or nil, off = Util.Copy(d.tx and d.tx.off or {}) },
        mu = { nw = d.mu and d.mu.nw or nil, nr = d.mu and d.mu.nr or nil },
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
Rules.LEDGERS = { "don", "att", "spend", "rules", "trial" }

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
        keep = Util.Copy(cur.keep), rv = Util.Copy(cur.rv),
        tf = Util.Copy(cur.tf), dc = cur.dc, df = cur.df, dl = cur.dl or nil, tx = Util.Copy(cur.tx), mu = Util.Copy(cur.mu) }
    fn(copy)
    local n = 0
    for _ in pairs(copy.pts.items or {}) do n = n + 1 end
    if n > Rules.MAX_ITEMS then return nil, "Too many items in the list." end
    if #(copy.bankers or {}) > Rules.MAX_BANKERS then return nil, "Too many banker characters." end
    if copy.bankers and #copy.bankers == 0 then copy.bankers = nil end
    if copy.keep and #copy.keep == 0 then copy.keep = nil end
    if copy.rv and #copy.rv == 0 then copy.rv = nil end
    if copy.tf and #copy.tf == 0 then copy.tf = nil end
    if copy.tf and #copy.tf > Rules.TRUSTED_FRIENDS_MAX then return nil, "Too many trusted friends." end
    if copy.rv and #copy.rv > Rules.REVOKE_MAX then return nil, "Too many revoked players." end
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

-- The Discord invite link for members, or for friends of the guild (`friends`), or nil.
function Rules.Discord(friends)
    local r = Rules.Get()
    if friends then return r.df end
    return r.dc
end

-- "discord.gg/abc", "https://discord.com/invite/abc" -> the https link, or nil
-- and an error. Only Discord invite links: nothing else can be shown to players.
function Rules.CleanDiscord(text)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return false end
    text = text:gsub("^[Hh][Tt][Tt][Pp][Ss]?://", ""):gsub("^www%.", "")
    local code = text:match("^discord%.gg/([%w%-_]+)/?$") or text:match("^discord%.com/invite/([%w%-_]+)/?$")
        or text:match("^discordapp%.com/invite/([%w%-_]+)/?$")
    if not code or #code > 60 then return nil, "Paste a Discord invite link, like https://discord.gg/abc123." end
    return "https://discord.gg/" .. code
end

-- Officers: set both links, members' then friends' ("" removes one);
-- tell = events and sign-ups also go to the linked Discord channel (nil: as it was).
-- Returns true, or nil and an error.
function Rules.SetDiscord(members, friends, tell)
    local m, err = Rules.CleanDiscord(members)
    if m == nil then return nil, err end
    local f, err2 = Rules.CleanDiscord(friends)
    if f == nil then return nil, err2 end
    return Rules.Edit(function(c)
        c.dc, c.df = m or nil, f or nil
        if tell ~= nil then c.dl = tell or nil end
    end)
end

-- May this character post an event of this kind? ("officers" kinds: officers only.)
function Rules.MayPost(kind, charKey)
    if Rules.Get().perm[kind] == "officers" then return Guild.IsOfficer(charKey) end
    return Guild.IsMember(charKey)
end

-- Friends of the guild (0.27.0, Kawa 2026-12-15): a friend posts any kind of
-- event members may post, except raids; a trusted friend (officers pick them
-- in Guild > Friends of the guild) posts raids too. Revoked friends: nothing.
function Rules.TrustedFriend(charKey)
    if type(charKey) ~= "string" or Guild.IsMember(charKey) then return false end
    for _, k in ipairs(Rules.Get().tf) do if k == charKey then return true end end
    return false
end

function Rules.FriendMayPost(kind, charKey)
    if type(charKey) ~= "string" or Guild.IsMember(charKey) or Rules.Revoked(charKey) then return false end
    if Rules.Get().perm[kind] == "officers" then return false end
    if kind == "raid" then return Rules.TrustedFriend(charKey) end
    return true
end

-- Officer: trust (on = true) or untrust a friend of the guild to post raids.
function Rules.SetTrustedFriend(charKey, on)
    if type(charKey) ~= "string" or charKey == "" then return nil, "Pick a friend." end
    if on and Guild.IsMember(charKey) then return nil, "Only friends of the guild can be trusted friends." end
    return Rules.Edit(function(c)
        local out = {}
        for _, k in ipairs(c.tf or {}) do if k ~= charKey then out[#out + 1] = k end end
        if on then out[#out + 1] = charKey end
        c.tf = out
    end)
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

----------------------------------------------------------------------
-- Revoked access (D84, Kawa 2026-12-14)
-- A player an officer revokes (Officers > Access), or one an officer put on
-- the banlist (report not cleared), is ignored by every guild add-on: their
-- records, sign-ups and friend requests are dropped, and their own add-on
-- shows "access removed". Officers are never revoked. Read from the raw
-- records (Replica.EachRaw), because Replica.Each itself filters with it.
----------------------------------------------------------------------
local revoked            -- [char key] = "officer" | "banlist", or nil to rebuild

local function buildRevoked()
    revoked = {}
    local best
    for _, rec in Replica.EachRaw("rules") do
        if Guild.IsOfficer(rec.a) and (not best or rec.d.u > best.d.u) then best = rec end
    end
    for _, k in ipairs(best and best.d.rv or {}) do revoked[k] = "officer" end
    -- Banlist: reports made by officers and not cleared since.
    local cleared = {}
    for _, rec in Replica.EachRaw("banmod") do
        if Guild.IsOfficer(rec.a) then
            for k, t in pairs(rec.d.x or {}) do if not cleared[k] or t > cleared[k] then cleared[k] = t end end
        end
    end
    for _, rec in Replica.EachRaw("ban") do
        if rec.c and Guild.IsOfficer(rec.a) then        -- only the officer's own (confirmed) reports
            for _, e in ipairs(rec.d.e or {}) do
                local lk = Util.Lower(e.n or "")
                if lk ~= "" and not (cleared[lk] and e.at <= cleared[lk]) then
                    local ck = Util.CharKey(e.n)
                    if ck and not revoked[ck] then revoked[ck] = "banlist" end
                end
            end
        end
    end
    return revoked
end

-- Why a character's access is revoked ("officer" / "banlist"), or nil.
function Rules.Revoked(key)
    if type(key) ~= "string" or Guild.IsOfficer(key) then return nil end
    return (revoked or buildRevoked())[key]
end

-- Every revoked character: { { key, why } }, sorted.
function Rules.RevokedList()
    local out = {}
    for k, why in pairs(revoked or buildRevoked()) do out[#out + 1] = { key = k, why = why } end
    table.sort(out, function(a, b) return a.key < b.key end)
    return out
end

-- Officer: revoke (on = true) or restore a character's access. Returns true, or nil and an error.
function Rules.Revoke(rawName, on)
    local key = Util.CharKey(rawName or "")
    if not key or key == "" then return nil, "Type a character name." end
    if on and Guild.IsOfficer(key) then return nil, "Officers cannot be revoked." end
    local ok, err = Rules.Edit(function(c)
        local out = {}
        for _, k in ipairs(c.rv or {}) do if k ~= key then out[#out + 1] = k end end
        if on then out[#out + 1] = key end
        c.rv = out
    end)
    revoked = nil
    return ok, err
end

-- Am I revoked? (my own add-on then shows "access removed")
function Rules.MeRevoked()
    return Rules.Revoked(ns.Transport.MyKey()) ~= nil
end

Bus.On("Replica.Changed", function(_, kind)
    if kind == "rules" or kind == "ban" or kind == "banmod" then revoked = nil end
end)
Bus.On("Guild.Changed", function() revoked = nil end)

-- Every other module reads records through Replica.Each: drop the revoked.
Replica.SetFilter(function(kind, rec)
    if kind == "rules" or kind == "ban" or kind == "banmod" then return true end
    return Rules.Revoked(rec.a) == nil
end)

----------------------------------------------------------------------
-- Wipe the guild's data on my PC (D85, Kawa 2026-12-14): when my access is
-- revoked, or when this character left the guild (kicked or quit). Officers
-- keep theirs. If another of my characters is still in that guild, nothing is
-- wiped (it would only sync back). The "not in a guild" state is checked
-- twice, 30 s apart and not in the first minute, so a slow login never wipes.
----------------------------------------------------------------------
Rules.WIPE_KEEP = { rules = true, ban = true, banmod = true }

local function memberships()
    local a = ns.Store.Account()
    a.charGuild = type(a.charGuild) == "table" and a.charGuild or {}
    return a.charGuild
end

local function wipeGuild(guildName, keepKinds)
    local g = ns.Store.Guild(guildName)
    if not g then return end
    for kind in pairs(g.records) do
        if not (keepKinds and keepKinds[kind]) then g.records[kind] = nil end
    end
    if not keepKinds then
        for k in pairs(g) do if k ~= "name" and k ~= "records" and k ~= "prices" then g[k] = nil end end
        g.prices = {}
    end
    ns.Log("info", "guild data wiped for %s", tostring(guildName))
end
Rules._WipeGuild = wipeGuild

local loginAt = (GetTime and GetTime()) or 0
local function checkLeft()
    local me = ns.Transport.MyKey()
    if not me then return end
    local list = memberships()
    if Guild.InGuild() then
        list[me] = { g = Guild.Name(), off = Guild.IsOfficer(me) or nil }
        return
    end
    local was = list[me]
    if not was or was.off then return end
    if ((GetTime and GetTime()) or 0) - loginAt < 60 then return end
    ns.After(30, function()
        if Guild.InGuild() then return end
        local cur = memberships()[me]
        if not cur or cur.off then return end
        cur = cur.g
        memberships()[me] = nil
        for k, m in pairs(memberships()) do
            if k ~= me and m.g == cur then return end      -- an alt is still in it
        end
        wipeGuild(cur)
    end)
end
Bus.On("Guild.Changed", function() ns.Coalesce("rules.left", 5, checkLeft) end)

-- Revoked: wipe once, and store nothing new (Replica.Put asks Rules.StopStoring).
local wipedRevoked = false
function Rules.StopStoring(kind)
    return not Rules.WIPE_KEEP[kind] and Rules.MeRevoked()
end
Bus.On("Replica.Changed", function(_, kind)
    if Rules.WIPE_KEEP[kind] and not wipedRevoked and Guild.InGuild() and Rules.MeRevoked() then
        wipedRevoked = true
        wipeGuild(Guild.Name(), Rules.WIPE_KEEP)
    end
end)
