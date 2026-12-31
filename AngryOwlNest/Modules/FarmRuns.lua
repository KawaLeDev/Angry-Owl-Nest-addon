----------------------------------------------------------------------
-- Angry Owl Nest - Farm runs (My hub > My economy > Farm runs, D164)
--
-- A clock on what a farm brings: coins (looted, quests) and the items looted,
-- valued at the auction price or what a vendor pays, whichever is higher.
--   by hand    Start, Pause, Stop
--   dungeons   the clock starts when I walk in, waits when I walk out, and the
--              run ends 10 minutes later (or when I enter somewhere else)
-- The value of the loot is an estimate: it is never added to the gold earned.
-- One run at a time, kept through /reload; time offline does not count.
-- Everything stays on this computer (account.runs, account.run).
----------------------------------------------------------------------
local _, ns = ...
local Util, Bus, Store = ns.Util, ns.Bus, ns.Store
local Runs = ns:Module("FarmRuns", { deps = { "Ledger" } })
ns.FarmRuns = Runs

Runs.MAX = 100                  -- runs kept
Runs.AWAY = 600                 -- seconds out of a dungeon before its run ends
Runs.MIN = 60                   -- a shorter run that brought nothing is forgotten

local function gameTime() return GetTime and GetTime() or 0 end
local function changed() Bus.Emit("Ledger.Changed") end

-- The run going on: { t = started, c = character, z = place, s = seconds counted, g = copper, l = { [item] = n },
--   auto = a dungeon, paused, away = when I walked out }. clock = when counting last started, in game time.
local clock
local function current()
    local r = Store.Account().run
    return type(r) == "table" and type(r.l) == "table" and Util.Finite(r.s) and r or nil
end
local function count(r)
    if clock and not r.paused then r.s = r.s + math.max(0, gameTime() - clock) end
    clock = gameTime()
end

local function place()
    local z = GetRealZoneText and GetRealZoneText()
    return Util.Readable(z) and type(z) == "string" and z ~= "" and z or ns.L["Unknown place"]
end

-- What looted items are worth: { [item] = n } -> copper.
function Runs.Value(items)
    local total = 0
    for id, n in pairs(items or {}) do
        local price = ns.Economy.Price(id) or 0
        local _, _, _, sell = ns.Ledger.ItemInfo(id)
        total = total + math.max(price, sell or 0) * n
    end
    return total
end

local function howMany(items)
    local n = 0
    for _, k in pairs(items or {}) do n = n + k end
    return n
end

local function view(r, value)
    local hours = math.max(r.s, 1) / 3600
    local coin, loot = r.g or 0, value or r.v or 0
    return { row = r, at = r.t, char = r.c, place = r.z, seconds = r.s, coin = coin, loot = loot, items = howMany(r.l), auto = r.auto,
        paused = r.paused == true, away = r.away ~= nil, coinHour = math.floor(coin / hours), hour = math.floor((coin + loot) / hours) }
end

-- The run going on, with its numbers now; nil when there is none.
function Runs.Now()
    local r = current()
    if not r then return nil end
    if r.c == ns.Transport.MyKey() then count(r) end
    return view(r, Runs.Value(r.l))
end

function Runs.Start(auto)
    local me = ns.Transport.MyKey()
    if not me then return nil end
    if current() then Runs.Stop() end
    Store.Account().run = { t = Util.Now(), c = me, z = place(), s = 0, g = 0, l = {}, auto = auto or nil }
    clock = gameTime()
    changed()
    return true
end

function Runs.Pause(on)
    local r = current()
    if not r then return nil end
    count(r)
    r.paused = on == true or nil
    if not on then r.away = nil end
    changed()
    return true
end

function Runs.Stop()
    local r = current()
    if not r then return nil end
    if r.c == ns.Transport.MyKey() then count(r) end
    Store.Account().run = nil
    clock = nil
    if r.s >= Runs.MIN or (r.g or 0) > 0 or next(r.l) then
        r.paused, r.away = nil, nil
        r.s, r.v = math.floor(r.s), Runs.Value(r.l)            -- the value stays what it was that day
        local all = Store.Sub(Store.Account(), "runs")
        all[#all + 1] = r
        while #all > Runs.MAX do table.remove(all, 1) end
    end
    changed()
    return true
end

function Runs.Remove(row)
    local all = Store.Sub(Store.Account(), "runs")
    for i, r in ipairs(all) do if r == row then table.remove(all, i); changed(); return true end end
end

-- The runs done, filter = { days, char }; best = the best per hour first, else the newest first.
function Runs.List(filter, best)
    local out = {}
    local from = Util.DayStart(Util.Now()) - ((filter.days or 1) - 1) * 86400
    for _, r in ipairs(Store.Sub(Store.Account(), "runs")) do
        if type(r) == "table" and (r.t or 0) >= from and Util.Finite(r.s) and (not filter.char or r.c == filter.char) then out[#out + 1] = view(r) end
    end
    table.sort(out, function(a, b)
        if best and a.hour ~= b.hour then return a.hour > b.hour end
        return a.at > b.at
    end)
    return out
end

----------------------------------------------------------------------
-- Dungeons by themselves
----------------------------------------------------------------------
local function inside()
    if not IsInInstance then return false end
    local ok, yes, kind = pcall(IsInInstance)
    return ok and yes and (kind == "party" or kind == "raid") or false
end

local function moved()
    local r, here = current(), inside()
    if r and r.auto and not here then
        if not r.away then
            Runs.Pause(true)
            r.away = Util.Now()
            ns.After(Runs.AWAY + 1, function()
                if current() == r and r.away and Util.Now() - r.away >= Runs.AWAY then Runs.Stop() end
            end)
        end
    elseif here then
        if not r then return Runs.Start(true) end
        if not r.auto then return end                          -- a run started by hand goes on
        if r.z == place() and r.c == ns.Transport.MyKey() then
            if r.away then Runs.Pause(false) end
        else Runs.Start(true) end
    end
end

----------------------------------------------------------------------
-- What I loot
----------------------------------------------------------------------
local PATTERNS
local function looted(text)
    if type(text) ~= "string" or not Util.Readable(text) then return end
    if not PATTERNS then
        PATTERNS = {}
        -- The game's own sentences; "x3" first, or the short one would eat it.
        for _, fmt in ipairs({ _G.LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.", _G.LOOT_ITEM_SELF or "You receive loot: %s." }) do
            PATTERNS[#PATTERNS + 1] = "^" .. fmt:gsub("([%(%)%.%-%+%[%]%?%*%^%$])", "%%%1"):gsub("%%s", "(.-)"):gsub("%%d", "(%%d+)") .. "$"
        end
    end
    for _, p in ipairs(PATTERNS) do
        local link, n = text:match(p)
        local id = link and tonumber(link:match("item:(%d+)"))
        if id then return id, tonumber(n) or 1 end
    end
end
Runs._Looted = looted

local function mine()
    local r = current()
    return r and not r.paused and r.c == ns.Transport.MyKey() and r or nil
end

function Runs:OnEnable()
    clock = gameTime()
    local r = current()
    if not r then Store.Account().run = nil end
    -- Left with another character: that run is over.
    if r and r.c ~= ns.Transport.MyKey() then Runs.Stop() end
    Bus.On("PLAYER_LOGOUT", function() local run = mine(); if run then count(run) end end)
    Bus.On("Tax.Moved", function(_, side, what, copper)
        local run = mine()
        if run and side == "i" and (what == "loot" or what == "quest") then run.g = run.g + copper end
    end)
    Bus.On("CHAT_MSG_LOOT", function(_, text)
        local run = mine()
        if not run then return end
        local id, n = looted(text)
        if id then run.l[id] = (run.l[id] or 0) + n; changed() end
    end)
    -- The zone's name can come a moment after the loading screen.
    local function soon() ns.Coalesce("farmruns.zone", 2, moved) end
    Bus.On("PLAYER_ENTERING_WORLD", soon)
    Bus.On("ZONE_CHANGED_NEW_AREA", soon)
    soon()
end
