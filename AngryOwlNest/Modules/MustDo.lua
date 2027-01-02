----------------------------------------------------------------------
-- Angry Owl Nest - What a member must fill in (D166, Kawa 2027-01-02)
--
-- Three things, in this order:
--   "spec"    the talent tree(s) of the character being played, level 10 or more
--   "week"    my usual week, at least one hour
--   "raids"   an answer (Can't come counts) to every raid of the next 7 days
-- While one is missing, the window stays on the page that asks for it
-- (Window.Gate, UI/Pages/MustDo.lua) and a small card stays on the screen
-- (UI/MustDoCard.lua). The game itself is never blocked: nothing of this in
-- combat, in an instance or in a raid group.
-- Officers switch the two halves on or off in Officer tools (Rules, field `mu`).
----------------------------------------------------------------------
local _, ns = ...
local Util, Bus = ns.Util, ns.Bus
local MustDo = ns:Module("MustDo", { deps = { "Events", "Availability", "Characters", "Rules" } })
ns.MustDo = MustDo

MustDo.DAYS = 7                -- a raid asks for its answer this many days before
MustDo.MIN_LEVEL = 10          -- no talents before: nothing to ask

-- Playing with others right now: leave the player alone.
function MustDo.Busy()
    if InCombatLockdown and InCombatLockdown() then return true end
    if IsInRaid and IsInRaid() then return true end
    return IsInInstance ~= nil and IsInInstance() and true or false
end

local function needSpec()
    local me = ns.Characters.Me()
    local level = me and ns.Events.CharLevel(me.key)
    return me ~= nil and (level or 0) >= MustDo.MIN_LEVEL and #ns.Characters.Specs(me.key) == 0
end

-- The characters I can send to this event: high enough for it.
function MustDo.CharsFor(ev)
    local out = {}
    for _, c in ipairs(ns.Events.MyChars()) do
        if not ns.Events.TooLow(ev, c.level) then out[#out + 1] = c end
    end
    return out
end

-- The raids that wait for my answer, soonest first. Not the ones I posted, not
-- those for a team or a tag I am not in, nor those none of my characters can join.
function MustDo.Raids()
    local E, now, out = ns.Events, Util.Now(), {}
    for _, ev in ipairs(E.List()) do
        if ev.kind == "raid" and not ev.cancelled and not ev.mine and not ev.myAnswer and ev.at > now
            and ns.EarlyBonus.DaysBefore(now, ev.at) <= MustDo.DAYS and E.ForMe(ev) and #MustDo.CharsFor(ev) > 0 then
            out[#out + 1] = ev
        end
    end
    table.sort(out, function(a, b) return a.at < b.at end)
    return out
end

-- What is missing, in the order it is asked: { "spec", "week", "raids" } or less.
function MustDo.List()
    local out = {}
    if not ns.Guild.InGuild() or ns.Window.GuestOnly() or ns.Rules.MeRevoked() then return out end
    local mu = ns.Rules.Get().mu
    if not mu.nw then
        if needSpec() then out[#out + 1] = "spec" end
        if not ns.Availability.Filled() then out[#out + 1] = "week" end
    end
    if not mu.nr and #MustDo.Raids() > 0 then out[#out + 1] = "raids" end
    return out
end

-- Does the window stay on the page that asks?
function MustDo.Locked() return not MustDo.Busy() and #MustDo.List() > 0 end

----------------------------------------------------------------------
-- The warning: once per raid and session, when it comes within 7 days
----------------------------------------------------------------------
local warned = {}
function MustDo.Warn()
    if MustDo.Busy() or ns.Window.GuestOnly() or ns.Rules.MeRevoked() or ns.Rules.Get().mu.nr then return 0 end
    local now, n = Util.Now(), 0
    for _, ev in ipairs(MustDo.Raids()) do
        local id = ev.key .. "@" .. ev.at
        if not warned[id] then
            warned[id] = true
            -- Just posted: "... posts: ..." said it already (Events).
            if now - (tonumber(ev.key:match("#(%d+)$")) or 0) > 300 then
                n = n + 1
                local days = ns.EarlyBonus.DaysBefore(now, ev.at)
                local when = days == 0 and ns.L["Raid today"] or days == 1 and ns.L["Raid tomorrow"]
                    or string.format(ns.L["Raid in %d days"], days)
                ns.Events._notify(string.format(ns.L["%s: %s, %s. Answer now: /nest."], when, ev.title, ns.Events.WhenServer(ev.at)))
            end
        end
    end
    return n
end

function MustDo:OnEnable()
    local function changed() ns.Coalesce("mustdo.changed", 0.5, function() Bus.Emit("MustDo.Changed") end) end
    for _, e in ipairs({ "Events.Changed", "Availability.Changed", "Characters.Updated", "Rules.Changed", "Guild.Changed",
        "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "ZONE_CHANGED_NEW_AREA" }) do
        Bus.On(e, changed)
    end
    ns.After(30, function() MustDo.Warn() end)        -- at login, once the guild's data is there
    ns.Ticker(60, function() MustDo.Warn(); changed() end)
end
