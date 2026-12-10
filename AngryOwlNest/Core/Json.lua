----------------------------------------------------------------------
-- Angry Owl Nest - JSON encoder
-- The one way the add-on writes data for the outside world (the Discord
-- bot, a website, a spreadsheet, Claude). Deterministic: object keys are
-- sorted, so the same data always gives the same text.
--
--   ns.Json.Encode(value)        -> string
--   ns.Json.Array(t)             mark a (possibly empty) table as an array
--   ns.Json.null                 a JSON null inside a table
--
-- A table is an array when it is marked, or when its keys are exactly 1..n
-- (n > 0). Anything else is an object; non-string keys become strings.
-- NaN and infinities become null. Depth is bounded.
----------------------------------------------------------------------
local _, ns = ...
local Json = {}
ns.Json = Json

local ARRAY = {}
Json.null = setmetatable({}, { __tostring = function() return "null" end })
local MAX_DEPTH = 16

function Json.Array(t)
    return setmetatable(t or {}, { __index = nil, __json = ARRAY })
end

local function isArray(t)
    local mt = getmetatable(t)
    if mt and mt.__json == ARRAY then return true end
    local n = #t
    if n == 0 then return false end
    local count = 0
    for k in pairs(t) do
        if type(k) ~= "number" or k < 1 or k > n or k ~= math.floor(k) then return false end
        count = count + 1
    end
    return count == n
end

local ESC = { ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
local function str(s)
    return '"' .. s:gsub('[%c"\\]', function(c) return ESC[c] or string.format("\\u%04x", c:byte()) end) .. '"'
end

local encode
local function num(v)
    if v ~= v or v == math.huge or v == -math.huge then return "null" end
    if v == math.floor(v) and math.abs(v) < 2 ^ 53 then return string.format("%d", v) end
    return string.format("%.14g", v)
end

function encode(v, depth, out)
    local t = type(v)
    if v == nil or v == Json.null then out[#out + 1] = "null"
    elseif t == "boolean" then out[#out + 1] = v and "true" or "false"
    elseif t == "number" then out[#out + 1] = num(v)
    elseif t == "string" then out[#out + 1] = str(v)
    elseif t == "table" then
        if depth > MAX_DEPTH then error("json: too deep", 0) end
        if isArray(v) then
            out[#out + 1] = "["
            for i = 1, #v do
                if i > 1 then out[#out + 1] = "," end
                encode(v[i], depth + 1, out)
            end
            out[#out + 1] = "]"
        else
            local keys = {}
            for k in pairs(v) do keys[#keys + 1] = tostring(k) end
            table.sort(keys)
            out[#out + 1] = "{"
            for i, k in ipairs(keys) do
                if i > 1 then out[#out + 1] = "," end
                local val = v[k]
                if val == nil then val = v[tonumber(k)] end
                out[#out + 1] = str(k)
                out[#out + 1] = ":"
                encode(val, depth + 1, out)
            end
            out[#out + 1] = "}"
        end
    else
        out[#out + 1] = "null"            -- functions, userdata: not data
    end
end

function Json.Encode(v)
    local out = {}
    encode(v, 0, out)
    return table.concat(out)
end

-- "2026-12-10T05:01:02Z", or null for an unknown time.
function Json.Time(t)
    if not (date and type(t) == "number" and t > 0) then return Json.null end
    return date("!%Y-%m-%dT%H:%M:%SZ", t)
end
