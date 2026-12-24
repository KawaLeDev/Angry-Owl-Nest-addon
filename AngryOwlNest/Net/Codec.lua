----------------------------------------------------------------------
-- Angry Owl Nest - Codec
--
-- A small text serializer written for hostile input. No compression (no
-- decompression bombs), no code, no references: values are true, false,
-- finite numbers, strings and tables with string or integer keys.
--
--   T / F            booleans
--   I<int>;          integer, decimal
--   D<num>;          other finite number, %.17g
--   S<len>:<bytes>   string, length-prefixed (bytes 32..255 only)
--   { k v k v ... }  table, keys sorted (the same value always gives the
--                    same text, so texts can be compared and digested)
--
-- Decode() enforces limits on input size, depth, item count and string
-- length, and stops at the first error.
----------------------------------------------------------------------
local _, ns = ...
local Util = ns.Util
local Codec = {}
ns.Codec = Codec

local type, tonumber, pairs = type, tonumber, pairs
local floor, huge, format = math.floor, math.huge, string.format
local concat, sort = table.concat, table.sort

Codec.LIMITS = {
    input = 8192,     -- bytes of encoded text
    depth = 8,        -- nested tables
    items = 2000,     -- values in total
    str = 4096,       -- bytes in one string. Above the longest text of any schema (3,500):
                      -- versions before 0.49.0 stop at STR_OLD and refuse the whole message (D141)
}

Codec.STR_OLD = 1024

----------------------------------------------------------------------
-- Encode
----------------------------------------------------------------------
local function keyLess(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta == "number" end
    return a < b
end

local function isInt(v) return v == floor(v) and v >= -2^53 and v <= 2^53 end

local encodeValue

local function encodeNumber(v, out)
    if v ~= v or v == huge or v == -huge then error("non-finite number") end
    if isInt(v) then
        out[#out + 1] = format("I%.0f;", v)   -- %.0f: %d truncates past 32 bits on some builds
    else
        out[#out + 1] = "D" .. format("%.17g", v) .. ";"
    end
end

local function encodeString(v, out)
    if v:find("[%z\1-\31]") then error("control character in string") end
    out[#out + 1] = "S" .. #v .. ":" .. v
end

encodeValue = function(v, out, depth)
    local t = type(v)
    if t == "boolean" then
        out[#out + 1] = v and "T" or "F"
    elseif t == "number" then
        encodeNumber(v, out)
    elseif t == "string" then
        encodeString(v, out)
    elseif t == "table" then
        if depth >= Codec.LIMITS.depth then error("too deep") end
        local keys = {}
        for k in pairs(v) do
            local tk = type(k)
            if not (tk == "string" or (tk == "number" and isInt(k))) then error("bad key type") end
            keys[#keys + 1] = k
        end
        sort(keys, keyLess)
        out[#out + 1] = "{"
        for i = 1, #keys do
            local k = keys[i]
            encodeValue(k, out, depth + 1)
            encodeValue(v[k], out, depth + 1)
        end
        out[#out + 1] = "}"
    else
        error("cannot encode " .. t)
    end
end

-- Encode a value. Returns the text, or nil and a reason.
function Codec.Encode(v)
    local out = {}
    local ok, err = pcall(encodeValue, v, out, 0)
    if not ok then return nil, err end
    return concat(out)
end

----------------------------------------------------------------------
-- Decode
----------------------------------------------------------------------
local function decodeAt(s, pos, depth, budget)
    budget.items = budget.items - 1
    if budget.items < 0 then return nil, nil, "too many items" end
    local c = s:sub(pos, pos)
    if c == "T" then return true, pos + 1 end
    if c == "F" then return false, pos + 1 end
    if c == "I" or c == "D" then
        local stop = s:find(";", pos + 1, true)
        if not stop or stop - pos > 32 then return nil, nil, "bad number" end
        local text = s:sub(pos + 1, stop - 1)
        local pattern = (c == "I") and "^%-?%d+$" or "^[%-%+%.%deE]+$"
        if not text:find(pattern) then return nil, nil, "bad number" end
        local n = Util.Finite(tonumber(text))
        if n == nil then return nil, nil, "bad number" end
        return n, stop + 1
    end
    if c == "S" then
        local colon = s:find(":", pos + 1, true)
        if not colon or colon - pos > 6 then return nil, nil, "bad string" end
        local len = tonumber(s:sub(pos + 1, colon - 1))
        if not len or len < 0 or len ~= floor(len) or len > Codec.LIMITS.str then return nil, nil, "bad string" end
        local str = s:sub(colon + 1, colon + len)
        if #str ~= len or str:find("[%z\1-\31]") then return nil, nil, "bad string" end
        return str, colon + len + 1
    end
    if c == "{" then
        if depth >= Codec.LIMITS.depth then return nil, nil, "too deep" end
        local t = {}
        pos = pos + 1
        while true do
            local nc = s:sub(pos, pos)
            if nc == "}" then return t, pos + 1 end
            if nc == "" then return nil, nil, "unterminated table" end
            local k, v, err
            k, pos, err = decodeAt(s, pos, depth + 1, budget)
            if k == nil then return nil, nil, err end
            local tk = type(k)
            if not (tk == "string" or (tk == "number" and isInt(k))) then return nil, nil, "bad key" end
            if t[k] ~= nil then return nil, nil, "duplicate key" end
            v, pos, err = decodeAt(s, pos, depth + 1, budget)
            if v == nil then return nil, nil, err end
            t[k] = v
        end
    end
    return nil, nil, "unexpected '" .. c .. "'"
end

-- Decode a text. Returns the value, or nil and a reason. The whole text must
-- be one value.
function Codec.Decode(s)
    if type(s) ~= "string" then return nil, "not a string" end
    if #s == 0 or #s > Codec.LIMITS.input then return nil, "bad length" end
    local v, pos, err = decodeAt(s, 1, 0, { items = Codec.LIMITS.items })
    if v == nil then return nil, err end
    if pos ~= #s + 1 then return nil, "trailing data" end
    return v
end
