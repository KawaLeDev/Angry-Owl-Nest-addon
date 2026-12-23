----------------------------------------------------------------------
-- Angry Owl Nest - Usage counts (D48)
--
-- To balance points and improve the add-on later (Kawa, 2026-12-11): how
-- often each player opens the window and each page. Counts only: no
-- times, no text, nothing about the character. Kept per guild in the
-- account's database and shared at most every 30 minutes, so the officer's
-- export (section "usage") holds the whole guild's. When each first-step
-- point was earned is in the section "first_steps" (Modules/Firsts.lua).
--
--   "use"  one record per character: { u, w = window opens, p = { ["section/page"] = opens } }
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Store, Replica, Guild = ns.Util, ns.Schema, ns.Store, ns.Replica, ns.Guild
local Usage = ns:Module("Usage", { deps = { "Replica", "Players", "Export" } })
ns.Usage = Usage

Usage.EVERY = 30 * 60            -- share at most this often
Usage.PAGES = 64

local S = Schema
local COUNT = S.Int(0, 1e7)
Usage.SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), w = COUNT, p = S.Map(S.Str(40, "^[%w_]+/[%w_]+$"), COUNT, Usage.PAGES) })
Replica.Kind("use", { schema = Usage.SCHEMA, max = 800 })

local dirty, lastSent = false, 0

local function mine()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    g.usage = (type(g.usage) == "table" and Schema.Validate(Usage.SCHEMA, g.usage)) or { u = 0, w = 0, p = {} }
    return g.usage
end
Usage.Mine = mine

local function share(force)
    local m = mine()
    if not (m and dirty and Guild.InGuild()) then return end
    if not force and Util.Now() - lastSent < Usage.EVERY then return end
    m.u = math.max(Util.Now(), m.u + 1)
    dirty, lastSent = false, Util.Now()
    Replica.Publish("use", m)
end
Usage._Share = share

-- The window was opened (page = nil) or a page shown ("guild/calendar").
function Usage.Count(page)
    local m = mine()
    if not m then return end
    if not page then
        m.w = math.min(1e7, m.w + 1)
    elseif page:find("^[%w_]+/[%w_]+$") and #page <= 40 then
        local n = 0
        for _ in pairs(m.p) do n = n + 1 end
        if m.p[page] or n < Usage.PAGES then m.p[page] = math.min(1e7, (m.p[page] or 0) + 1) end
    end
    dirty = true
end

-- One entry per player: the newest record of their characters (they share one count).
function Usage.All()
    local best = {}
    for who, rec in Replica.Each("use") do
        if Guild.IsMember(who) then
            local p = ns.Players.OfChar(who)
            local id = p and p.id or who
            if not best[id] or rec.r > best[id].r then best[id] = { r = rec.r, who = who, d = rec.d, player = p } end
        end
    end
    return best
end

-- The guild's totals per page (Officers > Most viewed, D129): how many views, by how many
-- players. Never who. Pages that moved keep their old views. Second and third values:
-- players counted, window opens.
function Usage.Totals()
    local views, players, count, opens = {}, {}, 0, 0
    local moved = ns.Window and ns.Window.MOVED or {}
    for _, b in pairs(Usage.All()) do
        count, opens = count + 1, opens + b.d.w
        local seen = {}
        for page, n in pairs(b.d.p) do
            page = moved[page] or page
            views[page] = (views[page] or 0) + n
            if n > 0 and not seen[page] then
                seen[page] = true
                players[page] = (players[page] or 0) + 1
            end
        end
    end
    return { views = views, players = players }, count, opens
end

ns.Export.Section("usage", function()
    local Json, list = ns.Json, ns.Json.Array()
    for id, b in pairs(Usage.All()) do
        local pages = {}
        for k, v in pairs(b.d.p) do pages[k] = v end
        list[#list + 1] = { player = b.player and b.player.name or (ns.Players.CharInfo(id) or {}).name or id,
            character = Util.Slug(b.who), window_opens = b.d.w, pages = pages, updated_at = Json.Time(b.d.u) }
    end
    table.sort(list, function(a, c) return a.player < c.player end)
    return list
end)

function Usage:OnEnable()
    ns.Ticker(300, function() pcall(share, false) end)
end
