----------------------------------------------------------------------
-- Angry Owl Nest - Feedback (D47)
--
-- A member writes an idea or a problem about the add-on; the officers read
-- them all in the same page. There is no internet in the game: ideas travel
-- like everything else, in the guild's add-on channel, so they are not
-- secret, but only officers get the list.
--
--   "idea"  one record per character: { u, e = { {t = text, at = when} } },
--           the account's last few ideas (account-wide, per guild).
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Store, Replica, Guild, Bus = ns.Util, ns.Schema, ns.Store, ns.Replica, ns.Guild, ns.Bus
local Feedback = ns:Module("Feedback", { deps = { "Replica", "Players" } })
ns.Feedback = Feedback

Feedback.TEXT_MAX = 240
Feedback.KEEP = 8                    -- ideas kept per player
Feedback.DAYS = 90                   -- officers see the last three months

local S = Schema
Feedback.SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40),
    e = S.List(S.Obj({ t = S.Text(Feedback.TEXT_MAX), at = S.Int(0, 2 ^ 40) }), 10) })
Replica.Kind("idea", { schema = Feedback.SCHEMA, max = 800 })

local function mine()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    g.ideas = (type(g.ideas) == "table" and Schema.Validate(Feedback.SCHEMA, g.ideas)) or { u = 0, e = {} }
    return g.ideas
end

-- Send an idea. Returns true, or nil and an error text.
function Feedback.Send(text)
    local t = Util.CleanText(text or "", Feedback.TEXT_MAX)
    if #t < 3 then return nil, "Write your idea first." end
    local m = mine()
    if not m then return nil, "Not in a guild" end
    table.insert(m.e, { t = t, at = Util.Now() })
    while #m.e > Feedback.KEEP do table.remove(m.e, 1) end
    m.u = math.max(Util.Now(), m.u + 1)
    Replica.Publish("idea", m)
    Bus.Emit("Feedback.Changed")
    if ns.Firsts then ns.Firsts.Done("idea") end
    return true
end

-- My ideas, newest first.
function Feedback.Mine()
    local out = {}
    local m = mine()
    for i = #(m and m.e or {}), 1, -1 do out[#out + 1] = m.e[i] end
    return out
end

function Feedback.CanRead() return Guild.IsOfficer(ns.Transport.MyKey()) end

-- Every idea of the last months: { {who, name, class, text, at} }, newest first.
-- An account's characters share their list: each idea once.
function Feedback.All()
    local out, seen = {}, {}
    local since = Util.Now() - Feedback.DAYS * 86400
    -- In a fixed order, so an idea always comes from the same character.
    local recs = {}
    for who, rec in Replica.Each("idea") do recs[who] = rec end
    for _, who in ipairs(Util.SortedKeys(recs)) do
        local rec = recs[who]
        if Guild.IsMember(who) then
            local p = ns.Players.OfChar(who)
            local pid = p and p.id or who
            for _, e in ipairs(rec.d.e) do
                local k = pid .. "|" .. e.at .. "|" .. e.t
                if e.at >= since and not seen[k] then
                    seen[k] = true
                    local info = ns.Players.CharInfo(who)
                    out[#out + 1] = { who = who, name = info.name, class = info.class, text = e.t, at = e.at }
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end

function Feedback:OnEnable()
    Bus.On("Replica.Changed", function(_, kind) if kind == "idea" then Bus.Emit("Feedback.Changed") end end)
end
