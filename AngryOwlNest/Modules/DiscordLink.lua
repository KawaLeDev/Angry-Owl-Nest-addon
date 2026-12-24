----------------------------------------------------------------------
-- Angry Owl Nest - Events between the game and Discord (D121)
--
-- Blizzard links the guild to one Discord channel: what a player writes on
-- one side shows on the other. A change of an event or of a sign-up travels
-- there as one chat line, with the data in braces at its end:
--
--   [Nest] Ana Costa: yes (heal) {A1;S;event;at;character;player;CLASS;role;status;updated;every}
--   [Nest] Event {A1;E;event;kind;at;minutes;size;level;weekly;cancelled;updated;title}
--
--   Discord to game: the guild's bot gives a member their line after a
--     sign-up, the member pastes it in the linked channel, every add-on in
--     game reads it. Lines written while nobody was in game are read from
--     the channel's history at login.
--   Game to Discord: the add-on writes the line on the player's own click
--     (officers turn it on in Officer tools), the bot reads it.
--
--   With the officers' Windows app (companion/, optional): the same lines
--     without copy-paste. The app writes AngryOwlNest_App/Inbox.lua, read here
--     at login or /reload; what the guild knows is left in AngryOwlNestOut at
--     logout or /reload, for the app to send.
--
-- Numbers are base 36, empty = not set. Same format in the bot's
-- repository (src/modules/events/codec.ts): change both together. Only
-- Encode, Decode, the chat and the history know about lines; Link.Take and
-- the record work with plain changes, so another carrier could bring them.
--
--   "dsc"   the changes a member's client heard first, in 4 records (pages
--           "<member>#1" to "#4", so a full raid never outgrows a message):
--           { u, e = events made on Discord, a = answers given on Discord }.
--           Modules/Events.lua merges them: the newest change wins.
--
-- Trust: the game hides who wrote a Discord message, so a line can sign up
-- somebody else. Such answers carry a Discord mark in the Calendar, and the
-- player's own newer answer in game replaces them. A line never changes an
-- event that was posted in game.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Events = ns.Events
local Link = ns:Module("DiscordLink", { deps = { "Replica", "Rules", "Events" } })
ns.DiscordLink = Link

Link.LINE_MAX = 255                -- a chat line, in bytes
Link.PAGES = 4
Link.MAX_EVENTS = 6                -- per page: one message (about 7 KB) with the longest names
Link.MAX_ANSWERS = 32
Link.HISTORY = 100                 -- messages of the channel looked at after login
Link.CHAT = "GUILD_DISCORD"

local S = Schema
local STAMP = S.Int(0, 2 ^ 40)
local EVENT = S.Obj({
    i = S.Str(24, "^discord#%d+$"),
    k = S.Tag(), t = S.Text(Events.TITLE_MAX), at = STAMP, u = STAMP,
    d = S.Opt(S.Int(1, 24 * 60)), max = S.Opt(S.Int(1, 40)), lv = S.Opt(S.Int(1, Events.MAX_LEVEL)),
    w = S.Opt(S.Bool()), x = S.Opt(S.Bool()),
})
local ANSWER = S.Obj({
    i = S.Str(80, "^[^#%s;{}]+#%d+$"), at = STAMP, u = STAMP,
    c = S.Str(64, "^[^%s;{}#|]+$"),                -- the character who comes ("ana-costa")
    p = S.Opt(S.Str(64, "^[^%s;{}#|]+$")),         -- another character of the same player
    k = S.Opt(S.Str(16, "^%u+$")), r = S.Opt(S.Tag()), s = S.Tag(),
})
Link.SCHEMA = S.Obj({ u = STAMP, e = S.List(EVENT, 24), a = S.List(ANSWER, 80) })
local function pageOf(id, author)
    local n = id:sub(1, #author + 1) == author .. "#" and id:match("#(%d)$")
    n = n and id == author .. "#" .. n and tonumber(n)
    return n and n >= 1 and n <= Link.PAGES and n or nil
end
Replica.Kind("dsc", { schema = Link.SCHEMA, max = 300, idOk = function(id, author) return pageOf(id, author) ~= nil end })

----------------------------------------------------------------------
-- Lines
----------------------------------------------------------------------
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function to36(n)
    if not n then return "" end
    local out = ""
    repeat
        local d = n % 36
        out = DIGITS:sub(d + 1, d + 1) .. out
        n = (n - d) / 36
    until n == 0
    return out
end
-- (tonumber(s, 36) stops at 32 bits on some systems.)
local function from36(s)
    if not s:find("^[0-9a-z]+$") or #s > 9 then return nil end
    local n = 0
    for i = 1, #s do n = n * 36 + DIGITS:find(s:sub(i, i), 1, true) - 1 end
    return n
end
local function flag(b) return b and "1" or "0" end

-- c = { type = "answer", i, at, c, p, k, r, s, u, every, name } or
--     { type = "event", i, k, t, at, d, max, lv, w, x, u } (fields as in the record).
function Link.Encode(c)
    if c.type == "answer" then
        local data = "{" .. table.concat({ "A1", "S", c.i, to36(c.at), c.c, c.p or "", c.k or "", c.r or "", c.s, to36(c.u),
            c.every == nil and "" or flag(c.every) }, ";") .. "}"
        local intro = "[Nest] " .. (c.name or c.c) .. ": " .. c.s .. (c.r and (" (" .. c.r .. ")") or "") .. " "
        return #intro + #data <= Link.LINE_MAX and intro .. data or "[Nest] " .. data
    end
    local head = "[Nest] Event {" .. table.concat({ "A1", "E", c.i, c.k, to36(c.at), to36(c.d), to36(c.max), to36(c.lv),
        flag(c.w), flag(c.x), to36(c.u) }, ";") .. ";"
    local title = c.t:gsub("[;{}|`%c]+", " "):gsub("%s+", " ")
    return head .. Util.CleanText(title, Link.LINE_MAX - #head - 1) .. "}"
end

local function isIn(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end
local function set(s) return s ~= "" and s or nil end

-- A chat line -> the change it tells, or nil when it is not one of ours.
function Link.Decode(text)
    local data = type(text) == "string" and text:match("{A1;([^{}]*)}%s*$")
    if not data then return nil end
    local f = {}
    for v in (data .. ";"):gmatch("([^;]*);") do f[#f + 1] = v end
    local c, schema
    if f[1] == "S" and #f == 10 then
        c = { i = f[2], at = from36(f[3]), c = f[4], p = set(f[5]), k = set(f[6]), r = set(f[7]), s = f[8], u = from36(f[9]) }
        if not isIn(Events.STATUS, c.s) or (c.r and not isIn(Events.ROLES, c.r)) then return nil end
        schema = ANSWER
    elseif f[1] == "E" and #f == 11 then
        c = { i = f[2], k = f[3], at = from36(f[4]), d = from36(f[5]), max = from36(f[6]), lv = from36(f[7]),
            w = f[8] == "1" or nil, x = f[9] == "1" or nil, u = from36(f[10]), t = Util.CleanText(f[11], Events.TITLE_MAX) }
        -- An event of the game: only told, never changed from here.
        if not c.i:find("^discord#") then return c.u and { type = "event", i = c.i, u = c.u, game = true } or nil end
        if c.t == "" then return nil end
        schema = EVENT
    end
    c = schema and Schema.Validate(schema, c)
    if not c then return nil end
    c.type = schema == ANSWER and "answer" or "event"
    return c
end

----------------------------------------------------------------------
-- What Discord told us, for Modules/Events.lua
----------------------------------------------------------------------
-- The newest version of each change among the members' records:
-- events by id, and answers by event id.
function Link.Changes()
    local events, best, answers = {}, {}, {}
    for _, rec in Replica.Each("dsc") do
        if Guild.IsMember(rec.a) then
            for _, e in ipairs(rec.d.e) do
                if not events[e.i] or e.u > events[e.i].u then events[e.i] = e end
            end
            for _, a in ipairs(rec.d.a) do
                local k = a.i .. "@" .. a.at .. "@" .. a.c
                if not best[k] or a.u > best[k].u then best[k] = a end
            end
        end
    end
    for _, a in pairs(best) do
        answers[a.i] = answers[a.i] or {}
        table.insert(answers[a.i], a)
    end
    return events, answers
end

-- Does the guild already have this change, or a newer one?
local function known(c)
    local events, answers = Link.Changes()
    local ev = Events.BySlug(c.i)
    if c.type == "event" then
        return (events[c.i] and events[c.i].u >= c.u) or (ev and ev.updated >= c.u) or false
    end
    for _, a in ipairs(answers[c.i] or {}) do
        if a.c == c.c and a.at == c.at and a.u >= c.u then return true end
    end
    local wev = ev and Events.Week(ev.key, c.at)
    for _, bucket in ipairs(wev and { wev.going, wev.maybe, wev.no } or {}) do
        for _, x in ipairs(bucket) do
            if Util.Slug(x.key) == c.c and x.t and x.t >= c.u then return true end
        end
    end
    return false
end

local function guildTable()
    local name = Guild.Name()
    return name and Store.Guild(name) or nil
end

-- One page of what I heard first.
local function mine(g, page)
    if type(g.dsc) ~= "table" then g.dsc = {} end
    g.dsc[page] = (type(g.dsc[page]) == "table" and Schema.Validate(Link.SCHEMA, g.dsc[page])) or { u = 0, e = {}, a = {} }
    return g.dsc[page]
end
Replica.OnRestore("dsc", function(id, data)
    local g, me = guildTable(), ns.Transport.MyKey()
    local page = g and me and pageOf(id, me)
    if page then mine(g, page); Replica.TakeBack(g.dsc, page, data) end
end)

-- Put a change in a list: it replaces its older version; past ones go, then the oldest.
local function put(list, c, same, max)
    local now = Util.Now()
    for _, o in ipairs(list) do if same(o) and o.u >= c.u then return end end
    for i = #list, 1, -1 do
        if same(list[i]) or (not list[i].w and list[i].at + Events.KEEP < now) then table.remove(list, i) end
    end
    list[#list + 1] = c
    table.sort(list, function(a, b) return a.u < b.u end)
    while #list > max do table.remove(list, 1) end
end

-- Take changes from Discord: those the guild does not have yet go in my
-- record and to everyone. Returns how many were new.
function Link.Take(changes)
    local g = guildTable()
    local me = ns.Transport.MyKey()
    if not (g and me) then return 0 end
    local changed, n = {}, 0
    for _, c in ipairs(changes) do
        local over = not c.w and not c.game and c.at + Events.KEEP < Util.Now()
        if not c.game and not over and Util.StampOk(c.u) and not known(c) then
            local kind = c.type
            c.type = nil
            local page = Util.Adler32(c.c or c.i) % Link.PAGES + 1
            local rec = mine(g, page)
            changed[page] = rec
            if kind == "event" then
                put(rec.e, c, function(o) return o.i == c.i end, Link.MAX_EVENTS)
            else
                put(rec.a, c, function(o) return o.i == c.i and o.at == c.at and o.c == c.c end, Link.MAX_ANSWERS)
            end
            n = n + 1
        end
    end
    for page, rec in pairs(changed) do
        rec.u = math.max(Util.Now(), rec.u + 1)
        Replica.Publish("dsc", rec, me .. "#" .. page)
    end
    return n
end

----------------------------------------------------------------------
-- Reading the linked channel
----------------------------------------------------------------------
Link.stats = { heard = 0, locked = 0, history = nil, lines = 0, app = nil }
local waiting = {}
local told = {}                     -- [event id] = the newest version seen in the channel

-- Everyone in game hears the same line. Each waits a random moment: the
-- first one shares it, the others then have it already.
local function flush()
    if not Replica.Settled() then ns.After(15, flush); return end
    local list = waiting
    waiting = {}
    if #list > 0 then Link.Take(list) end
end

function Link.Hear(text)
    if not Util.Readable(text) then
        Link.stats.locked = Link.stats.locked + 1
        return
    end
    Link.stats.heard = Link.stats.heard + 1
    local c = Link.Decode(text)
    if not c then return end
    Link.stats.lines = Link.stats.lines + 1
    if c.type == "event" and Util.StampOk(c.u) then told[c.i] = math.max(told[c.i] or 0, c.u) end
    if c.game then return end
    waiting[#waiting + 1] = c
    if #waiting == 1 then ns.After(1 + math.random() * 9, flush) end
end

-- The lines are for add-ons: hidden from the chat window.
local function chatFilter(_, _, text)
    return Util.Readable(text) and type(text) == "string" and text:find("{A1;", 1, true) ~= nil
end
Link._Filter = chatFilter

-- The channel among the guild's own chat channels.
local function stream()
    local C = _G.C_Club
    local club = C and C.GetGuildClubId and C.GetGuildClubId()
    if not club then return nil end
    local discord = (Enum and Enum.ClubStreamType and Enum.ClubStreamType.Discord) or 3
    for _, s in ipairs(C.GetStreams(club) or {}) do
        if s.streamType == discord then return club, s.streamId end
    end
    return nil
end

local function readHistory()
    local club, id = stream()
    if not club then return end
    local ranges = _G.C_Club.GetMessageRanges(club, id)
    local last = ranges and ranges[#ranges]
    if not last then return end
    local n = 0
    for _, m in ipairs(_G.C_Club.GetMessagesBefore(club, id, last.newestMessageId, Link.HISTORY) or {}) do
        if not m.destroyed then n = n + 1; Link.Hear(m.content) end
    end
    Link.stats.history = n
end

-- Once after login: ask for the old messages, read them when they are there.
function Link.CatchUp()
    local ok, err = pcall(function()
        local club, id = stream()
        if not club then return end
        _G.C_Club.FocusStream(club, id)
        _G.C_Club.RequestMoreMessagesBefore(club, id, nil, Link.HISTORY)
        ns.After(10, function()
            local ok2, err2 = pcall(readHistory)
            if not ok2 then ns.Log("warn", "Discord history: %s", tostring(err2)) end
        end)
    end)
    if not ok then ns.Log("warn", "Discord history: %s", tostring(err)) end
end

----------------------------------------------------------------------
-- Writing in the linked channel: only inside the player's own click
----------------------------------------------------------------------
-- The guild has the channel, and officers turned this on (Officer tools).
function Link.CanTell()
    if not ns.Rules.Get().dl or not Guild.InGuild() then return false end
    local separate = _G.C_GuildInfo and _G.C_GuildInfo.IsDiscordStreamSeparate
    if not (separate and separate()) then return false end
    return not (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown())
end

local function say(c)
    local line = Link.Encode(c)
    return #line <= Link.LINE_MAX and ns.Chat(line, Link.CHAT) or false
end

local function eventChange(ev)
    return { type = "event", i = ev.slug, k = ev.kind, t = ev.title, at = ev.firstAt, d = ev.duration, max = ev.max,
        lv = ev.minLevel, w = ev.weekly, x = ev.cancelled, u = ev.updated }
end

function Link.TellEvent(key)
    local ev = Link.CanTell() and Events.Get(key)
    if not ev then return false end
    return say(eventChange(ev))
end

-- My answer for one week. every = true / false when I just started / stopped
-- answering for every week.
function Link.TellAnswer(key, at, every)
    local ev = Link.CanTell() and Events.Week(key, at)
    if not (ev and ev.myAnswer and ev.myChar) then return false end
    -- The bot can't list an answer to an event it never heard of.
    if (told[ev.slug] or 0) < ev.updated then Link.TellEvent(key) end
    local info = ns.Players.CharInfo(ev.myChar)
    local slug, main = Util.Slug(ev.myChar), nil
    local p = ns.Players.OfChar(ev.myChar)
    if p and Util.Slug(p.id) ~= slug and Guild.IsMember(p.id) then main = Util.Slug(p.id) end
    -- Discord knows three answers: a Bench is a Maybe there (D125).
    local s = ev.myAnswer == "bench" and "maybe" or ev.myAnswer
    return say({ type = "answer", i = ev.slug, at = ev.at, c = slug, p = main, k = info.class, name = info.name,
        r = ev.myAnswer ~= "no" and ev.myRole or nil, s = s, u = ev.myAt, every = every })
end

----------------------------------------------------------------------
-- The officers' Windows app: files instead of chat lines
----------------------------------------------------------------------
Link.OUT_MAX = 1500                -- lines left for the app, at most

-- The app's file, when it is there and for this guild. (Anyone can edit a
-- file: its lines are checked like those of the chat.)
local function inbox()
    local box = _G.AngryOwlNestInbox
    if type(box) ~= "table" or type(box.lines) ~= "table" or type(box.guild) ~= "string" then return nil end
    local name = Guild.Name()
    return name and box.guild:lower() == name:lower() and box or nil
end

-- What the app brought from Discord. Returns how many changes were new.
function Link.ReadApp()
    local box = inbox()
    if not box then return 0 end
    if not Replica.Settled() then ns.After(15, Link.ReadApp); return 0 end
    local list = {}
    for i = 1, math.min(#box.lines, 1000) do
        local c = Link.Decode(box.lines[i])
        if c and not c.game then list[#list + 1] = c end
    end
    Link.stats.app = Link.Take(list)
    return Link.stats.app
end

-- Every open event and its answers, as lines. First the guild's name: the
-- account may have characters in another guild.
function Link.OutLines()
    local out = { "guild:" .. Guild.Name() }
    local function add(c)
        local line = Link.Encode(c)
        if #line <= Link.LINE_MAX and #out <= Link.OUT_MAX then out[#out + 1] = line end
    end
    for _, ev in ipairs(Events.List()) do
        add(eventChange(ev))
        for s, bucket in pairs({ yes = ev.going, maybe = ev.maybe, no = ev.no }) do
            for _, x in ipairs(bucket) do
                -- (Under the event's level: listed as a no, but the player never said no.)
                if not x.low and x.t then
                    local slug, main = Util.Slug(x.key), not x.guest and x.player and Util.Slug(x.player) or nil
                    add({ type = "answer", i = ev.slug, at = ev.at, c = slug, p = main ~= slug and main or nil, k = x.class,
                        name = x.name, r = s ~= "no" and x.role or nil, s = s, u = x.t })
                end
            end
        end
    end
    return out
end

-- At logout and /reload. Without the app nothing is written; in another
-- guild, what is there stays.
function Link.LeaveForApp()
    if type(_G.AngryOwlNestInbox) ~= "table" then _G.AngryOwlNestOut = nil; return end
    if inbox() and Replica.Settled() then _G.AngryOwlNestOut = Link.OutLines() end
end

----------------------------------------------------------------------
-- /nest discord: is it working?  /nest discord <words>: say them in the channel.
----------------------------------------------------------------------
function Link.Slash(words)
    if words and words ~= "" then
        local ok, err = ns.Chat(words, Link.CHAT)
        ns.Print(ok and "Sent to the Discord channel." or err)
        return
    end
    local s = Link.stats
    local separate = _G.C_GuildInfo and _G.C_GuildInfo.IsDiscordStreamSeparate
    ns.Print(string.format("Discord channel: %s. Messages read: %d (%s from before login), event lines: %d, unreadable: %d. Sending: %s.",
        separate and separate() and "linked" or "not found", s.heard, s.history or "none", s.lines, s.locked,
        ns.Rules.Get().dl and "on" or "off"))
    if type(_G.AngryOwlNestInbox) == "table" then
        ns.Print(inbox() and string.format("Windows app: found, %d changes in its file, %s new.", #_G.AngryOwlNestInbox.lines, s.app or "none")
            or "Windows app: found, but connected to another guild.")
    end
end

function Link:OnEnable()
    Bus.On("CHAT_MSG_GUILD_DISCORD", function(_, text) Link.Hear(text) end)
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or _G.ChatFrame_AddMessageEventFilter
    if add then pcall(add, "CHAT_MSG_GUILD_DISCORD", chatFilter) end
    ns.After(25, Link.CatchUp)
    ns.After(20, Link.ReadApp)
    Bus.On("PLAYER_LOGOUT", function()
        local ok, err = pcall(Link.LeaveForApp)
        if not ok then ns.Log("warn", "for the app: %s", tostring(err)) end
    end)
end
