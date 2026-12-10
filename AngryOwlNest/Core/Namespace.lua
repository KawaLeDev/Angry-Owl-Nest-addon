----------------------------------------------------------------------
-- Angry Owl Nest - Namespace and module registry
--
-- Everything lives in the private table `ns` that the game hands to each
-- file of the addon. The only globals are the SavedVariables, the slash
-- command and a read-only `AngryOwlNest` handle for other addons.
--
-- A module is declared once with ns:Module(name, { deps = {...} }) and may
-- define OnInitialize() (data only, no events) and OnEnable() (events,
-- timers, network). Each step runs under xpcall: one module failing never
-- stops the others, and the modules that depend on it stay off.
----------------------------------------------------------------------
local ADDON, ns = ...

ns.ADDON = ADDON
ns.VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version"))
    or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or "dev"

local modules, order = {}, {}
ns.modules = modules

-- Declare a module. Returns its table; declaring the same name twice is a bug.
function ns:Module(name, opts)
    assert(type(name) == "string" and not modules[name], "module declared twice: " .. tostring(name))
    local m = { name = name, deps = (opts and opts.deps) or {}, state = "declared" }
    modules[name] = m
    order[#order + 1] = name
    return m
end

-- The module table when it is running, else nil. Callers must cope with nil.
function ns:Get(name)
    local m = modules[name]
    if m and m.state == "enabled" then return m end
    return nil
end

local function trace(err)
    return tostring(err) .. "\n" .. (debugstack and debugstack(2, 8, 0) or "")
end

-- Run fn(m) under xpcall; record the failure on the module.
local function step(m, fname)
    local fn = m[fname]
    if type(fn) ~= "function" then return true end
    local ok, err = xpcall(function() fn(m) end, trace)
    if not ok then
        m.state, m.error = "failed", err
        if ns.Log then ns.Log("error", "%s:%s failed: %s", m.name, fname, err) end
    end
    return ok
end

-- Modules in dependency order (declaration order breaks ties). A cycle or a
-- missing dependency marks the module as failed.
local function sorted()
    local out, mark = {}, {}
    local function visit(name, path)
        local m = modules[name]
        if not m then return false end
        if mark[name] == "done" then return m.state ~= "failed" end
        if mark[name] == "visiting" then
            m.state, m.error = "failed", "dependency cycle: " .. path
            return false
        end
        mark[name] = "visiting"
        local ok = true
        for _, dep in ipairs(m.deps) do
            if not visit(dep, path .. " > " .. dep) then ok = false end
        end
        mark[name] = "done"
        if not ok and m.state ~= "failed" then
            m.state, m.error = "failed", "dependency unavailable"
        end
        out[#out + 1] = m
        return ok
    end
    for _, name in ipairs(order) do visit(name, name) end
    return out
end

function ns:InitializeModules()
    self._sorted = sorted()
    for _, m in ipairs(self._sorted) do
        if m.state == "declared" then
            local depsOk = true
            for _, dep in ipairs(m.deps) do
                local d = modules[dep]
                if not d or d.state ~= "initialized" then depsOk = false end
            end
            if not depsOk then
                m.state, m.error = "failed", "dependency failed"
            elseif step(m, "OnInitialize") then
                m.state = "initialized"
            end
        end
    end
end

function ns:EnableModules()
    for _, m in ipairs(self._sorted or {}) do
        if m.state == "initialized" then
            local depsOk = true
            for _, dep in ipairs(m.deps) do
                if modules[dep].state ~= "enabled" then depsOk = false end
            end
            if not depsOk then
                m.state, m.error = "failed", "dependency failed"
            elseif step(m, "OnEnable") then
                m.state = "enabled"
            end
        end
    end
end

-- { { name, state, error } } for /nest status.
function ns:Status()
    local out = {}
    for _, name in ipairs(order) do
        local m = modules[name]
        out[#out + 1] = { name = name, state = m.state, error = m.error }
    end
    return out
end
