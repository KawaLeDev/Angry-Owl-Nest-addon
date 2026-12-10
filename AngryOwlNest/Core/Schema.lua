----------------------------------------------------------------------
-- Angry Owl Nest - Schema validation
--
-- Every record that arrives from another client, from the bridge or from
-- old SavedVariables is passed through a schema. Validate() returns a NEW
-- table holding only the declared fields, each checked and bounded, or nil
-- and a reason. Unknown fields are dropped; nothing received is ever stored
-- by reference.
--
--   local S = ns.Schema
--   local CHAR = S.Obj{
--       level = S.Int(1, 60),
--       class = S.Str(16),
--       gold  = S.Opt(S.Int(0, 1e11)),
--       gear  = S.Opt(S.Map(S.Int(1, 19), S.Int(1, 9999999), 19)),
--   }
--   local clean, err = S.Validate(CHAR, data)
----------------------------------------------------------------------
local _, ns = ...
local Util = ns.Util
local S = {}
ns.Schema = S

local type, pairs, ipairs, next = type, pairs, ipairs, next

local function spec(kind, t)
    t = t or {}
    t.kind = kind
    return t
end

function S.Int(lo, hi) return spec("int", { lo = lo, hi = hi }) end
function S.Num(lo, hi) return spec("num", { lo = lo, hi = hi }) end
function S.Str(max, pattern) return spec("str", { max = max or 64, pattern = pattern }) end
function S.Text(max) return spec("text", { max = max or 256 }) end   -- cleaned of escape codes
function S.Bool() return spec("bool") end
function S.Enum(values)
    local set = {}
    for _, v in ipairs(values) do set[v] = true end
    return spec("enum", { set = set })
end
function S.List(elem, max) return spec("list", { elem = elem, max = max or 64 }) end
function S.Map(key, val, max) return spec("map", { key = key, val = val, max = max or 64 }) end
function S.Obj(fields) return spec("obj", { fields = fields }) end
-- A short lowercase word from a list that may grow in later versions
-- (a ban reason, a donation source). Any well-formed word is accepted, so a
-- newer client's new value never makes an older client reject the whole
-- record; the UI shows unknown words as "other".
function S.Tag() return spec("str", { max = 16, pattern = "^[a-z][a-z_]*$" }) end
function S.Opt(inner) return spec("opt", { inner = inner }) end
-- Any value the codec could produce (already bounded there). The caller MUST
-- validate it with a real schema before use: used for a record's data, whose
-- schema depends on another field.
function S.Raw() return spec("raw") end

local check

local checkers = {}

function checkers.int(sp, v)
    v = Util.Int(v, sp.lo, sp.hi)
    if v == nil then return nil, "int" end
    return v
end

function checkers.num(sp, v)
    v = Util.Finite(v)
    if v == nil or (sp.lo and v < sp.lo) or (sp.hi and v > sp.hi) then return nil, "num" end
    return v
end

function checkers.str(sp, v)
    if type(v) ~= "string" or #v > sp.max then return nil, "str" end
    if sp.pattern and not v:find(sp.pattern) then return nil, "pattern" end
    return v
end

function checkers.text(sp, v)
    if type(v) ~= "string" or #v > sp.max * 2 then return nil, "text" end
    return Util.CleanText(v, sp.max)
end

function checkers.bool(_, v)
    if type(v) ~= "boolean" then return nil, "bool" end
    return v
end

function checkers.enum(sp, v)
    if not sp.set[v] then return nil, "enum" end
    return v
end

function checkers.list(sp, v, depth)
    if type(v) ~= "table" then return nil, "list" end
    local n = #v
    if n > sp.max then return nil, "list too long" end
    -- A list is a sequence: no keys besides 1..n.
    local count = 0
    for _ in pairs(v) do
        count = count + 1
        if count > n then return nil, "list has holes" end
    end
    local out = {}
    for i = 1, n do
        local x, err = check(sp.elem, v[i], depth + 1)
        if x == nil then return nil, "[" .. i .. "] " .. err end
        out[i] = x
    end
    return out
end

function checkers.map(sp, v, depth)
    if type(v) ~= "table" then return nil, "map" end
    local out, n = {}, 0
    for k, x in pairs(v) do
        n = n + 1
        if n > sp.max then return nil, "map too large" end
        local ck, err = check(sp.key, k, depth + 1)
        if ck == nil then return nil, "key " .. err end
        local cx
        cx, err = check(sp.val, x, depth + 1)
        if cx == nil then return nil, "value " .. err end
        out[ck] = cx
    end
    return out
end

function checkers.obj(sp, v, depth)
    if type(v) ~= "table" then return nil, "obj" end
    local out = {}
    for name, fsp in pairs(sp.fields) do
        local x = v[name]
        if x == nil then
            if fsp.kind ~= "opt" then return nil, "missing " .. name end
        else
            local cx, err = check(fsp, x, depth + 1)
            if cx == nil then return nil, name .. ": " .. err end
            out[name] = cx
        end
    end
    return out
end

function checkers.raw(_, v)
    if v == nil then return nil, "absent" end
    return v
end

function checkers.opt(sp, v, depth)
    if v == nil then return nil, "absent" end
    return check(sp.inner, v, depth)
end

S.MAX_DEPTH = 8

check = function(sp, v, depth)
    if depth > S.MAX_DEPTH then return nil, "too deep" end
    local f = checkers[sp.kind]
    if not f then return nil, "bad schema" end
    return f(sp, v, depth)
end

-- Validate a value against a spec. Returns the cleaned copy, or nil, reason.
function S.Validate(sp, v)
    local out, err = check(sp, v, 0)
    if out == nil then return nil, err or "invalid" end
    return out
end

-- True when the table is empty.
function S.Empty(t) return type(t) ~= "table" or next(t) == nil end
