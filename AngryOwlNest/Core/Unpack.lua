----------------------------------------------------------------------
-- Angry Owl Nest - Unpack: read what a website exports as one long string
-- (base64 text around zlib-compressed JSON, the "Gargul export" of the soft
-- reserve sites). Written for hostile input, like Net/Codec.lua: sizes and
-- depth are bounded and every error stops the reading. Never used on
-- messages from other players, only on a text the player pastes.
--
--   ns.Unpack.Base64(text)   -> bytes or nil
--   ns.Unpack.Zlib(bytes)    -> bytes or nil     (RFC 1950 / 1951, checksum verified)
--   ns.Unpack.Json(text)     -> value or nil     (null becomes nil)
----------------------------------------------------------------------
local _, ns = ...
local Unpack = {}
ns.Unpack = Unpack

Unpack.MAX_IN = 256 * 1024         -- letters pasted
Unpack.MAX_OUT = 1024 * 1024       -- bytes once decompressed (no decompression bomb)
Unpack.MAX_DEPTH = 16              -- nested JSON

local floor, byte, char, concat = math.floor, string.byte, string.char, table.concat

-- fn's result, or nil when it stopped on an error.
local function try(fn, ...)
    local ok, out = pcall(fn, ...)
    if ok then return out end
    return nil
end

----------------------------------------------------------------------
-- Base64 (the web's - and _ too; spaces and line breaks are skipped)
----------------------------------------------------------------------
local B64 = {}
do
    local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    for i = 1, 64 do B64[byte(abc, i)] = i - 1 end
    B64[byte("-")], B64[byte("_")] = 62, 63
end

function Unpack.Base64(text)
    if type(text) ~= "string" or #text > Unpack.MAX_IN then return nil end
    text = text:gsub("%s+", ""):gsub("=+$", "")
    if text == "" or #text % 4 == 1 then return nil end
    local out, acc, bits = {}, 0, 0
    for i = 1, #text do
        local v = B64[byte(text, i)]
        if not v then return nil end
        acc, bits = acc * 64 + v, bits + 6
        if bits >= 8 then
            bits = bits - 8
            local p = 2 ^ bits
            local b = floor(acc / p)
            out[#out + 1] = char(b)
            acc = acc - b * p
        end
    end
    return concat(out)
end

----------------------------------------------------------------------
-- Zlib
----------------------------------------------------------------------
local LEN_BASE = { 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258 }
local LEN_BITS = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 }
local DIST_BASE = { 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073,
    4097, 6145, 8193, 12289, 16385, 24577 }
local DIST_BITS = { 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 }
local ORDER = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 }

-- lens[0..n-1] = code length of each symbol -> how many codes of each length, and the symbols in code order.
local function huffman(lens, n)
    local count, offs, symbols = {}, { [1] = 0 }, {}
    for i = 0, 15 do count[i] = 0 end
    for s = 0, n - 1 do count[lens[s]] = count[lens[s]] + 1 end
    local left = 1
    for i = 1, 15 do
        left = left * 2 - count[i]
        if left < 0 then error("bad codes") end
        offs[i + 1] = offs[i] + count[i]
    end
    for s = 0, n - 1 do
        local l = lens[s]
        if l > 0 then
            symbols[offs[l]] = s
            offs[l] = offs[l] + 1
        end
    end
    return { count = count, symbols = symbols }
end

local FIXED_LEN, FIXED_DIST
local function fixed()
    if not FIXED_LEN then
        local l, d = {}, {}
        for s = 0, 287 do l[s] = s < 144 and 8 or s < 256 and 9 or s < 280 and 7 or 8 end
        for s = 0, 29 do d[s] = 5 end
        FIXED_LEN, FIXED_DIST = huffman(l, 288), huffman(d, 30)
    end
    return FIXED_LEN, FIXED_DIST
end

-- Raw deflate data from `pos`. Returns the bytes as a list and the position after them.
local function inflate(data, pos)
    local acc, have = 0, 0
    local function bits(n)
        while have < n do
            local b = byte(data, pos)
            if not b then error("too short") end
            acc, have, pos = acc + b * 2 ^ have, have + 8, pos + 1
        end
        local p = 2 ^ n
        local v = acc % p
        acc, have = floor(acc / p), have - n
        return v
    end
    local function symbol(h)
        local code, first, index = 0, 0, 0
        for l = 1, 15 do
            code = code + bits(1)
            local c = h.count[l]
            if code - c < first then return h.symbols[index + code - first] end
            index, first = index + c, (first + c) * 2
            code = code * 2
        end
        error("bad code")
    end
    local out, n = {}, 0
    local function put(b)
        n = n + 1
        if n > Unpack.MAX_OUT then error("too big") end
        out[n] = b
    end
    local last
    repeat
        last = bits(1) == 1
        local kind = bits(2)
        if kind == 0 then
            acc, have = 0, 0                                -- the rest of this byte is unused
            local size = bits(16)
            if bits(16) ~= 65535 - size then error("bad block") end
            for _ = 1, size do put(bits(8)) end
        elseif kind == 3 then
            error("bad block")
        else
            local lenCodes, distCodes = fixed()
            if kind == 2 then
                local nLen, nDist, nCode = bits(5) + 257, bits(5) + 1, bits(4) + 4
                if nLen > 286 or nDist > 30 then error("bad block") end
                local lens = {}
                for i = 1, 19 do lens[ORDER[i]] = i <= nCode and bits(3) or 0 end
                local codes, i = huffman(lens, 19), 0
                lens = {}
                while i < nLen + nDist do
                    local s, value, times = symbol(codes), 0, 1
                    if s < 16 then value = s
                    elseif s == 16 then
                        if i == 0 then error("bad lengths") end
                        value, times = lens[i - 1], 3 + bits(2)
                    elseif s == 17 then times = 3 + bits(3)
                    else times = 11 + bits(7) end
                    if i + times > nLen + nDist then error("bad lengths") end
                    for _ = 1, times do lens[i] = value; i = i + 1 end
                end
                local dist = {}
                for s = 0, nDist - 1 do dist[s] = lens[nLen + s] end
                lenCodes, distCodes = huffman(lens, nLen), huffman(dist, nDist)
            end
            while true do
                local s = symbol(lenCodes)
                if s < 256 then put(s)
                elseif s == 256 then break
                else
                    s = s - 256
                    if not LEN_BASE[s] then error("bad length") end
                    local size = LEN_BASE[s] + bits(LEN_BITS[s])
                    local d = symbol(distCodes) + 1
                    local back = DIST_BASE[d] + bits(DIST_BITS[d])
                    if back > n then error("bad distance") end
                    for _ = 1, size do put(out[n - back + 1]) end
                end
            end
        end
    until last
    return out, pos
end

function Unpack.Zlib(data)
    if type(data) ~= "string" or #data < 6 then return nil end
    local a, b = byte(data, 1, 2)
    -- Deflate, a valid header, no preset dictionary.
    if a % 16 ~= 8 or (a * 256 + b) % 31 ~= 0 or floor(b / 32) % 2 ~= 0 then return nil end
    return try(function()
        local out, pos = inflate(data, 3)
        local x, y = 1, 0
        for i = 1, #out do
            x = (x + out[i]) % 65521
            y = (y + x) % 65521
            out[i] = char(out[i])
        end
        -- The bytes read ahead are whole ones: the checksum starts at the next unread byte.
        local c1, c2, c3, c4 = byte(data, pos, pos + 3)
        if not c4 or c1 * 256 + c2 ~= y or c3 * 256 + c4 ~= x then error("bad checksum") end
        return concat(out)
    end)
end

----------------------------------------------------------------------
-- JSON
----------------------------------------------------------------------
local ESC = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }

local function utf8(c)
    if c < 128 then return char(c) end
    if c < 2048 then return char(192 + floor(c / 64), 128 + c % 64) end
    if c < 65536 then return char(224 + floor(c / 4096), 128 + floor(c / 64) % 64, 128 + c % 64) end
    return char(240 + floor(c / 262144), 128 + floor(c / 4096) % 64, 128 + floor(c / 64) % 64, 128 + c % 64)
end

local function parse(text)
    local pos = 1
    local function skip() pos = text:find("[^ \t\r\n]", pos) or #text + 1 end
    local function str()
        local out = {}
        pos = pos + 1
        while true do
            local stop = text:find('["\\]', pos)
            if not stop then error("open string") end
            out[#out + 1] = text:sub(pos, stop - 1)
            pos = stop + 1
            if text:sub(stop, stop) == '"' then return concat(out) end
            local e = text:sub(pos, pos)
            pos = pos + 1
            if e == "u" then
                local c = tonumber(text:match("^%x%x%x%x", pos) or error("bad escape"), 16)
                pos = pos + 4
                local low = c >= 0xD800 and c < 0xDC00 and text:match("^\\u([dD][c-fC-F]%x%x)", pos)
                if low then
                    c = 0x10000 + (c - 0xD800) * 1024 + tonumber(low, 16) - 0xDC00
                    pos = pos + 6
                end
                out[#out + 1] = utf8(c)
            else
                out[#out + 1] = ESC[e] or error("bad escape")
            end
        end
    end
    local value
    -- The items between two brackets: one() reads one of them.
    local function items(close, one)
        pos = pos + 1
        skip()
        if text:sub(pos, pos) == close then pos = pos + 1; return end
        while true do
            one()
            skip()
            local c = text:sub(pos, pos)
            pos = pos + 1
            if c == close then return end
            if c ~= "," then error("bad list") end
            skip()
        end
    end
    function value(depth)
        if depth > Unpack.MAX_DEPTH then error("too deep") end
        skip()
        local c = text:sub(pos, pos)
        if c == '"' then return str() end
        if c == "{" then
            local t = {}
            items("}", function()
                if text:sub(pos, pos) ~= '"' then error("bad key") end
                local k = str()
                skip()
                if text:sub(pos, pos) ~= ":" then error("bad key") end
                pos = pos + 1
                t[k] = value(depth + 1)
            end)
            return t
        end
        if c == "[" then
            local t, n = {}, 0
            items("]", function() n = n + 1; t[n] = value(depth + 1) end)
            return t
        end
        for word, v in pairs({ ["true"] = true, ["false"] = false }) do
            if text:sub(pos, pos + #word - 1) == word then pos = pos + #word; return v end
        end
        if text:sub(pos, pos + 3) == "null" then pos = pos + 4; return nil end
        local num = text:match("^%-?%d+%.?%d*[eE]?[%+%-]?%d*", pos)
        if not num or not tonumber(num) then error("bad value") end
        pos = pos + #num
        return tonumber(num)
    end
    local v = value(0)
    skip()
    if pos <= #text then error("text after the end") end
    return v
end

function Unpack.Json(text)
    if type(text) ~= "string" or #text > Unpack.MAX_OUT then return nil end
    return try(parse, text)
end
