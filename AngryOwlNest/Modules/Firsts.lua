----------------------------------------------------------------------
-- Angry Owl Nest - First steps (D47)
--
-- One guild point the first time a player does each key thing with the
-- add-on: it shows members what the add-on can do. Kawa (2026-12-11): one
-- point each, values to balance later.
--
-- Each step is checked from what the add-on already knows (the rules were
-- accepted, a grid was saved...) or marked when it happens (an event was
-- posted). Done steps are kept per guild in the account's database, so a
-- player earns each one once, whatever character they play, and published:
--
--   "first"  one record per character: { u, f = { [step] = when } }.
--
-- Points.lua adds one point per known step per player (alts merged). A step
-- id an older version does not know is ignored there.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica, ns.Guild
local Firsts = ns:Module("Firsts", { deps = { "Replica", "Players", "Charter", "Availability", "Professions",
    "Events", "Characters", "Export" } })
ns.Firsts = Firsts

Firsts.VALUE = 100          -- hundredths of a point: one point per step

-- The steps, in the order the Shop lists them. check(): already done?
Firsts.STEPS = {
    { id = "charter", text = "Accept the guild rules",
      check = function() return ns.Charter.Accepted("g") end },
    { id = "avail", text = "Fill in your availability (User > My availability)",
      check = function() return (ns.Availability.Mine().u or 0) > 0 end },
    { id = "recipes", text = "Open a profession window: your recipes reach the guild",
      check = function()
          local me = ns.Characters.Me()
          for key, c in pairs(Store.Account().chars) do
              if c.guild == Guild.Name() or (me and key == me.key) then
                  for _, p in pairs(ns.Professions.Of(key) or {}) do
                      if #p.ids > 0 then return true end
                  end
              end
          end
          return false
      end },
    { id = "tags", text = "Tag yourself: raider, crafter... (User > My characters > Tags)",
      check = function() return #ns.Characters.AllTags() > 0 end },
    { id = "event", text = "Post an event (Guild > Calendar)" },
    { id = "join", text = "Sign up to someone's event" },
    { id = "bank", text = "Open the guild bank: everyone sees its stock" },
    { id = "idea", text = "Send an idea (Feedback, top of the window)" },
}
local KNOWN = {}
for _, s in ipairs(Firsts.STEPS) do KNOWN[s.id] = s end
Firsts.KNOWN = KNOWN

local S = Schema
Firsts.SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), f = S.Map(S.Tag(), S.Int(0, 2 ^ 40), 32) })
Replica.Kind("first", { schema = Firsts.SCHEMA, max = 800 })

local function mine()
    local name = Guild.Name()
    if not name then return nil end
    local g = Store.Guild(name)
    g.firsts = (type(g.firsts) == "table" and Schema.Validate(Firsts.SCHEMA, g.firsts)) or { u = 0, f = {} }
    return g.firsts
end

-- My steps, back from the guild after a lost SavedVariables (D51): merged.
Replica.OnRestore("first", function(_, data)
    local m = mine()
    if not m then return end
    for step, at in pairs(data.f) do
        if not m.f[step] or at < m.f[step] then m.f[step] = at end
    end
    if (data.u or 0) > m.u then m.u = data.u end
end)

local function publish(m)
    m.u = math.max(Util.Now(), m.u + 1)
    Replica.Publish("first", m)
end

local ready = false
local unsent = 0            -- steps marked before the login catch-up

-- Mark steps done. quiet: no pop-up (the catch-up at login sums them up).
local function grant(ids, quiet)
    local m = mine()
    if not m then return 0 end
    local new = {}
    for _, id in ipairs(ids) do
        if KNOWN[id] and not m.f[id] then
            m.f[id] = Util.Now()
            new[#new + 1] = id
        end
    end
    if #new == 0 then return 0 end
    publish(m)
    Bus.Emit("Firsts.Earned", new, quiet)
    return #new
end

-- Something happened (an event posted, the bank opened...).
function Firsts.Done(id)
    if not ready then
        -- Before the first check: remembered, then counted with the catch-up.
        local m = mine()
        if m and KNOWN[id] and not m.f[id] then
            m.f[id] = Util.Now()
            unsent = unsent + 1
        end
        return
    end
    grant({ id })
end

-- Look at every step that can be checked; earn the new ones.
function Firsts.Check(quiet)
    local ids = {}
    for _, s in ipairs(Firsts.STEPS) do
        if s.check then
            local ok, done = pcall(s.check)
            if ok and done then ids[#ids + 1] = s.id end
        end
    end
    return grant(ids, quiet)
end

function Firsts.IsDone(id)
    local m = mine()
    return m ~= nil and m.f[id] ~= nil
end

-- Per player: { [playerId] = { [step] = true } }, known steps only.
function Firsts.ByPlayer()
    local out = {}
    for who, rec in Replica.Each("first") do
        if Guild.IsMember(who) then
            local p = ns.Players.OfChar(who)
            local id = p and p.id or who
            out[id] = out[id] or {}
            for step in pairs(rec.d.f) do
                if KNOWN[step] then out[id][step] = true end
            end
        end
    end
    return out
end

function Firsts:OnEnable()
    -- At login: catch up quietly on what the player already did (one pop-up
    -- for all of it), then check again when something changes.
    ns.After(30, function()
        if not Guild.InGuild() then return end
        local n = Firsts.Check(true)
        local m = mine()
        if m and unsent > 0 and n == 0 then publish(m) end
        -- Older steps from another character of the account: share them too.
        local own = Replica.Get("first", ns.Transport.MyKey() or "")
        if m and n == 0 and unsent == 0 and next(m.f) and not own then publish(m) end
        if n + unsent > 0 then Bus.Emit("Firsts.CaughtUp", n + unsent) end
        unsent = 0
        ready = true
    end)
    local function soon() if ready then ns.Coalesce("firsts.check", 3, function() Firsts.Check(false) end) end end
    Bus.On("Charter.Changed", soon)
    Bus.On("Availability.Changed", soon)
    Bus.On("Professions.Updated", soon)
    Bus.On("Characters.Updated", soon)
    ns.Ticker(60, soon)          -- tags and the rest, at worst a minute late
end

-- When each player earned each first step (to balance points later, D48).
ns.Export.Section("first_steps", function()
    local Json, list, best = ns.Json, ns.Json.Array(), {}
    for who, rec in Replica.Each("first") do
        if Guild.IsMember(who) then
            local p = ns.Players.OfChar(who)
            local id = p and p.id or who
            local b = best[id] or { name = p and p.name or who, steps = {} }
            best[id] = b
            for step, at in pairs(rec.d.f) do
                if KNOWN[step] and (not b.steps[step] or at < b.steps[step]) then b.steps[step] = at end
            end
        end
    end
    for _, b in pairs(best) do
        local steps = Json.Array()
        for _, s in ipairs(Firsts.STEPS) do
            if b.steps[s.id] then steps[#steps + 1] = { step = s.id, at = Json.Time(b.steps[s.id]) } end
        end
        if #steps > 0 then list[#list + 1] = { player = b.name, points = #steps * Firsts.VALUE / 100, steps = steps } end
    end
    table.sort(list, function(a, c) return a.player < c.player end)
    return list
end)
