----------------------------------------------------------------------
-- Angry Owl Nest - Utilities
-- Secret values, text cleaning, WoW: Forever names, time, tables, logging.
----------------------------------------------------------------------
local _, ns = ...
local Util = {}
ns.Util = Util

local type, tostring, select, pairs = type, tostring, select, pairs
local floor, huge = math.floor, math.huge

----------------------------------------------------------------------
-- Secret values (Midnight engine). Comparing, concatenating, indexing or
-- doing arithmetic with a secret raises, so every value read from the game
-- that the API documentation may mark secret goes through Readable first.
----------------------------------------------------------------------
local issecret = _G.issecretvalue

-- True when every argument can be used freely.
function Util.Readable(...)
    if not issecret then return true end
    for i = 1, select("#", ...) do
        if issecret((select(i, ...))) then return false end
    end
    return true
end

----------------------------------------------------------------------
-- Numbers
----------------------------------------------------------------------
-- A finite number, or nil (NaN, infinities, non-numbers are refused).
function Util.Finite(v)
    if type(v) ~= "number" or v ~= v or v == huge or v == -huge then return nil end
    return v
end

-- A whole number within [lo, hi], or nil.
function Util.Int(v, lo, hi)
    v = Util.Finite(v)
    if not v or v ~= floor(v) then return nil end
    if (lo and v < lo) or (hi and v > hi) then return nil end
    return v
end

function Util.Clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

----------------------------------------------------------------------
-- Text. Anything that came from another client is shown only after
-- CleanText: WoW escape sequences would let a name draw an icon, a colour,
-- a link or a keystone where it stands.
----------------------------------------------------------------------
function Util.CleanText(s, maxLen)
    if type(s) ~= "string" then return nil end
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
    s = s:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", "")
    s = s:gsub("|n", " "):gsub("|", "")          -- any escape left becomes plain text
    s = s:gsub("[%c]", " "):gsub("%s+", " ")
    s = s:match("^%s*(.-)%s*$")
    if maxLen and #s > maxLen then s = s:sub(1, maxLen) end
    return s
end

----------------------------------------------------------------------
-- Names on WoW: Forever.
--   roster:          "Ana Costa" or "Ana Costa-Server"
--   addon sender:    "Ana-Costa"
--   whisper sender:  "Ana Costa-Server"
--   UnitFullName:    "Ana", "Costa"
--   UnitName(unit):  "Ana", "Costa"   (the second value is the surname, not a realm;
--                                      seen in Global Ignore List's Forever code)
-- The display name is "Ana Costa"; the key is its lower-case form. A name
-- with no surname (other clients, tests) is kept as is.
----------------------------------------------------------------------
local clientRealm   -- compacted lower-case realm, when the client reports one

-- "Ana Costa" for a unit, or nil (no unit, or a secret value in combat).
function Util.UnitName(unit)
    if not (UnitName and unit) then return nil end
    local ok, first, second = pcall(UnitName, unit)
    if not ok or type(first) ~= "string" or first == "" then return nil end
    if issecretvalue and (issecretvalue(first) or (second ~= nil and issecretvalue(second))) then return nil end
    if type(second) == "string" and second ~= "" then return first .. " " .. second end
    return first
end

-- The name from a menu's context (chat names have no unit): "Ana Costa",
-- "Ana-Costa", or "Ana" with the surname in `server`, as Global Ignore List
-- reads it. Returns a raw name for CharKey/DisplayName, or nil.
function Util.MenuName(name, server)
    if type(name) ~= "string" or name == "" then return nil end
    if issecretvalue and (issecretvalue(name) or (server ~= nil and issecretvalue(server))) then return nil end
    if not name:find("[ %-]") and type(server) == "string" and server:find("^[^%d%(%)%s]+$") then
        return name .. "-" .. server
    end
    return name
end

function Util.SetClientRealm(realm)
    if type(realm) == "string" and realm ~= "" then
        clientRealm = realm:gsub("[%s%-']", ""):lower()
    else
        clientRealm = nil
    end
end

function Util.DisplayName(raw)
    if type(raw) ~= "string" or raw == "" then return nil end
    raw = Util.CleanText(raw, 64)
    if not raw or raw == "" then return nil end
    if raw:find(" ", 1, true) then
        -- "Ana Costa" or "Ana Costa-Server": a hyphen after a space is a realm.
        return (raw:match("^([^-]+)") or raw):match("^%s*(.-)%s*$")
    end
    local first, rest = raw:match("^([^-]+)%-(.+)$")
    if not first then return raw end
    local surname = rest:match("^([^-]+)") or rest
    if clientRealm and surname:gsub("[%s%-']", ""):lower() == clientRealm then
        return first                      -- "Ana-Server": a realm, not a surname
    end
    return first .. " " .. surname
end

-- Lowercase that also knows accented capitals (UTF-8), like JavaScript's
-- toLowerCase on the bot side: "Élise" -> "élise". string.lower only knows A-Z.
function Util.Lower(s)
    if type(s) ~= "string" then return s end
    s = s:lower()
    -- Latin-1 capitals U+00C0..U+00DE (but not U+00D7, the multiplication sign).
    s = s:gsub("\195([\128-\158])", function(c)
        if c == "\151" then return "\195\151" end
        return "\195" .. string.char(c:byte() + 32)
    end)
    return (s:gsub("\197\146", "\197\147"):gsub("\197\184", "\195\191"))   -- Œ -> œ, Ÿ -> ÿ
end

function Util.CharKey(raw)
    local name = Util.DisplayName(raw)
    return name and Util.Lower(name) or nil
end

-- The Discord bot's character slug (its normalizeSlug, in the bot repository):
-- lowercase, spaces become hyphens. "Ana Costa" -> "ana-costa".
function Util.Slug(raw)
    local key = Util.CharKey(raw)
    return key and (key:gsub("%s+", "-")) or nil
end

----------------------------------------------------------------------
-- Time. Server time for anything stored or sent (all clients agree on it);
-- GetTime() only for local durations.
----------------------------------------------------------------------
function Util.Now()
    return (GetServerTime and GetServerTime()) or time()
end

Util.FUTURE_SLACK = 15 * 60   -- a stamp further ahead than this is refused

function Util.StampOk(t, now)
    t = Util.Int(t, 0)
    return t ~= nil and t <= (now or Util.Now()) + Util.FUTURE_SLACK
end

----------------------------------------------------------------------
-- Tables
----------------------------------------------------------------------
function Util.Copy(v, depth)
    depth = depth or 0
    if type(v) ~= "table" or depth > 16 then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = Util.Copy(x, depth + 1) end
    return out
end

function Util.Count(t)
    local n = 0
    if type(t) == "table" then for _ in pairs(t) do n = n + 1 end end
    return n
end

function Util.SortedKeys(t, less)
    local out = {}
    for k in pairs(t) do out[#out + 1] = k end
    table.sort(out, less or function(a, b) return tostring(a) < tostring(b) end)
    return out
end

-- Adler-32 of a string, as a number (used for digests, not for security).
function Util.Adler32(s)
    local a, b = 1, 0
    for i = 1, #s do
        a = (a + s:byte(i)) % 65521
        b = (b + a) % 65521
    end
    return b * 65536 + a
end

-- A random id of n characters from a 62-letter alphabet.
local ALPHA = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
function Util.RandomId(n)
    local out = {}
    for i = 1, n or 8 do
        local k = math.random(1, 62)
        out[i] = ALPHA:sub(k, k)
    end
    return table.concat(out)
end

----------------------------------------------------------------------
-- Logging. Kept in a small ring in memory; printed only in debug mode.
----------------------------------------------------------------------
local LOG_MAX = 200
local ring, head = {}, 0
ns.debug = false

function ns.Log(level, fmt, ...)
    local ok, msg = pcall(string.format, fmt, ...)
    if not ok then msg = tostring(fmt) end
    head = head % LOG_MAX + 1
    ring[head] = { t = (GetTime and GetTime()) or 0, level = level, msg = msg }
    if ns.debug or level == "error" then
        local out = DEFAULT_CHAT_FRAME
        if out and out.AddMessage and (ns.debug or level == "error") then
            -- Errors: the first line only (the full text is in /nest log).
            local line = ns.debug and msg or (msg:match("^[^\n]*") or msg)
            out:AddMessage("|cffcd9f43Nest|r [" .. level .. "] " .. line)
        end
    end
end

function ns.LogLines()
    local out = {}
    for i = 1, LOG_MAX do
        local e = ring[(head + i - 1) % LOG_MAX + 1]
        if e then out[#out + 1] = e end
    end
    return out
end

-- A user-facing line in the chat frame.
function ns.Print(fmt, ...)
    local ok, msg = pcall(string.format, fmt, ...)
    if not ok then msg = tostring(fmt) end
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffcd9f43Angry Owl Nest|r " .. msg) end
end
