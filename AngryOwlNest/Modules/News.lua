----------------------------------------------------------------------
-- Angry Owl Nest - Guild news (D56)
--
-- An officer writes a short post (Guild > News). Every member sees it once:
--   * at login, a small card on screen: "Guild news - open the Nest";
--   * when they open the window, the post covers the panel until they
--     click "Close", with today's guild events under it.
-- Nothing goes to chat. Read state is account-wide: an alt does not see the
-- same post again.
--
--   "news"  officer record: { u = posted at (also the post's id), h = title,
--           p = lines }; the newest record from an officer wins. Lines are a
--           list because the wire refuses line breaks inside a text.
--           e = edited at (0.40.0 on, Kawa 2026-12-21): a correction keeps the
--           post's u, so members who read it are not asked to read it again.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local News = ns:Module("News", { deps = { "Replica", "Events" } })
ns.News = News

News.TITLE_MAX = 60
News.LINE_MAX = 300
News.LINES = 30
News.TEXT_MAX = 1500            -- letters in the whole post
News.LOGIN_DELAY = 20           -- seconds after login: the guild's records have arrived

local S = Schema
News.SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), h = S.Opt(S.Text(News.TITLE_MAX)),
    p = S.List(S.Text(News.LINE_MAX), News.LINES), e = S.Opt(S.Int(0, 2 ^ 40)) })
Replica.Kind("news", { schema = News.SCHEMA, max = 50 })

-- The current post: { u, title, lines = {...}, by, edited } or nil. The newest post
-- wins; for one post, its newest correction.
function News.Get()
    local best
    for _, rec in Replica.Each("news") do
        if Guild.IsOfficer(rec.a) and Util.StampOk(rec.d.e or 0) and (not best or rec.d.u > best.d.u
            or (rec.d.u == best.d.u and (rec.d.e or 0) > (best.d.e or 0))) then best = rec end
    end
    if not best or #best.d.p == 0 then return nil end
    return { u = best.d.u, title = best.d.h, lines = best.d.p, by = best.a, edited = best.d.e }
end

function News.CanPost()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

-- Officer: post (replaces the previous post for everyone). Text may hold line breaks.
-- edit = true: correct the current post instead (same post, nobody asked to read it again).
function News.Post(title, text, edit)
    if not News.CanPost() then return nil, "Only officers can post guild news." end
    local current = edit and News.Get()
    if edit and not current then return nil, "No news to edit." end
    text = (text or ""):gsub("\r", ""):sub(1, News.TEXT_MAX)
    local lines, blank = {}, false
    for raw in (text .. "\n"):gmatch("(.-)\n") do
        local l = Util.CleanText(raw, News.LINE_MAX) or ""
        if l ~= "" then
            if blank and #lines > 0 then lines[#lines + 1] = "" end   -- keep one empty line between paragraphs
            lines[#lines + 1] = l
            blank = false
        else
            blank = true
        end
        if #lines >= News.LINES then break end
    end
    if #lines == 0 then return nil, "Write the news first." end
    local h = Util.CleanText(title or "", News.TITLE_MAX)
    local d = Schema.Validate(News.SCHEMA, { u = current and current.u or Util.Now(), h = (h ~= "" and h) or nil,
        p = lines, e = current and math.max(Util.Now(), (current.edited or 0) + 1) or nil })
    if not d then return nil, "The news could not be saved." end
    Replica.Publish("news", d)
    if not edit then News.MarkRead(d.u) end   -- the author has read it
    Bus.Emit("News.Changed")
    return true
end

local function seen()
    local a = Store.Account()
    a.newsSeen = type(a.newsSeen) == "table" and a.newsSeen or {}
    return a.newsSeen
end

-- A post I have not closed yet, or nil.
function News.Unread()
    local n, g = News.Get(), Guild.Name()
    if not (n and g) then return nil end
    if (tonumber(seen()[g:lower()]) or 0) >= n.u then return nil end
    return n
end

function News.MarkRead(u)
    local g = Guild.Name()
    if not g then return end
    u = u or (News.Get() or {}).u
    if u then seen()[g:lower()] = u end
    Bus.Emit("News.Read")
end

-- Today's guild events for me (not cancelled, not over): { {title, at} }, soonest first.
function News.TodayEvents()
    local out, now = {}, Util.Now()
    if not (date and ns.Events) then return out end
    local today = date("*t", now)
    for _, ev in ipairs(ns.Events.List()) do
        local d = date("*t", ev.at)
        if not ev.cancelled and d.year == today.year and d.yday == today.yday
            and ev.at > now - 3 * 3600 and ns.Events.ForMe(ev) then
            out[#out + 1] = { title = ev.title, at = ev.at }
        end
    end
    table.sort(out, function(a, b) return a.at < b.at end)
    return out
end

-- The login card: once per post and session, when a post is unread.
local toasted
local function remind()
    local n = News.Unread()
    if n and toasted ~= n.u then
        toasted = n.u
        Bus.Emit("News.Remind", n)
    end
end
News._Remind = remind

function News:OnEnable()
    Bus.On("Replica.Changed", function(_, kind)
        if kind == "news" then
            Bus.Emit("News.Changed")
            ns.After(2, remind)          -- a post arriving while I play
        end
    end)
    ns.After(News.LOGIN_DELAY, remind)
end
