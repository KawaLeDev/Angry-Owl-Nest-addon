----------------------------------------------------------------------
-- Angry Owl Nest - Event bus
--
-- Two kinds of events share one API:
--   * game events (UPPER_CASE), registered on one hidden frame on demand;
--   * internal events ("Module.Something"), emitted by modules.
-- Every listener runs under xpcall: one failing listener never stops the
-- others. Timers go through ns.After / ns.Ticker so tests can drive them.
----------------------------------------------------------------------
local _, ns = ...
local Bus = {}
ns.Bus = Bus

local listeners = {}     -- [event] = { fn, fn, ... }
local frame

local function trace(err)
    return tostring(err) .. "\n" .. (debugstack and debugstack(2, 6, 0) or "")
end

local function isGameEvent(event)
    return event:find("^[A-Z0-9_]+$") ~= nil
end

local function dispatch(event, ...)
    local list = listeners[event]
    if not list then return end
    -- A copy: a listener may unsubscribe while we iterate.
    local n = #list
    local snapshot = {}
    for i = 1, n do snapshot[i] = list[i] end
    local args, nargs = { ... }, select("#", ...)
    for i = 1, n do
        local fn = snapshot[i]
        -- A closure: plain Lua 5.1's xpcall passes no arguments.
        local ok, err = xpcall(function() return fn(event, unpack(args, 1, nargs)) end, trace)
        if not ok then ns.Log("error", "listener of %s: %s", event, err) end
    end
end

local function ensureFrame()
    if frame or not CreateFrame then return frame end
    frame = CreateFrame("Frame")
    frame:SetScript("OnEvent", function(_, event, ...) dispatch(event, ...) end)
    return frame
end

-- Listen to an event. Returns a handle for Off().
function Bus.On(event, fn)
    assert(type(event) == "string" and type(fn) == "function", "Bus.On(event, fn)")
    local list = listeners[event]
    if not list then
        list = {}
        listeners[event] = list
        if isGameEvent(event) then
            local f = ensureFrame()
            -- Some events do not exist on every client: registering one raises.
            if f then pcall(f.RegisterEvent, f, event) end
        end
    end
    list[#list + 1] = fn
    return { event = event, fn = fn }
end

function Bus.Off(handle)
    local list = handle and listeners[handle.event]
    if not list then return end
    for i = #list, 1, -1 do
        if list[i] == handle.fn then table.remove(list, i) end
    end
end

-- Emit an internal event.
function Bus.Emit(event, ...)
    dispatch(event, ...)
end

-- For tests: deliver a game event.
Bus._Dispatch = dispatch

----------------------------------------------------------------------
-- Timers
----------------------------------------------------------------------
function ns.After(seconds, fn)
    if C_Timer and C_Timer.After then
        C_Timer.After(seconds, function()
            local ok, err = xpcall(fn, trace)
            if not ok then ns.Log("error", "timer: %s", err) end
        end)
    end
end

-- A repeating timer. C_Timer.NewTicker passes the ticker as the first
-- argument: the callback here takes none.
function ns.Ticker(seconds, fn)
    if C_Timer and C_Timer.NewTicker then
        return C_Timer.NewTicker(seconds, function()
            local ok, err = xpcall(fn, trace)
            if not ok then ns.Log("error", "ticker: %s", err) end
        end)
    end
end

-- Run fn at most once per `gap` seconds; calls in between are folded into
-- one run at the end of the gap.
local pendingCoalesce = {}
function ns.Coalesce(key, gap, fn)
    if pendingCoalesce[key] then return end
    pendingCoalesce[key] = true
    ns.After(gap, function()
        pendingCoalesce[key] = nil
        fn()
    end)
end

-- Run fn when out of combat (now, or at PLAYER_REGEN_ENABLED).
local afterCombat = {}
function ns.OutOfCombat(fn)
    if not (InCombatLockdown and InCombatLockdown()) then return fn() end
    afterCombat[#afterCombat + 1] = fn
end
Bus.On("PLAYER_REGEN_ENABLED", function()
    local list = afterCombat
    afterCombat = {}
    for _, fn in ipairs(list) do
        local ok, err = xpcall(fn, trace)
        if not ok then ns.Log("error", "after combat: %s", err) end
    end
end)
