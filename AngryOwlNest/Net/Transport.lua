----------------------------------------------------------------------
-- Angry Owl Nest - Transport
--
-- Moves text between clients over the hidden addon channel.
--
-- Frames (each at most 255 bytes, the game's limit):
--   "S" .. text                                  the whole message
--   "M" .. id(4) .. index(2) .. total(2) .. part  one part of a long message
-- index and total are base-36, 1 <= index <= total <= MAX_PARTS.
--
-- Sending respects the server's budget (10 messages at once, then about one
-- a second per prefix) with a token bucket, and waits out chat lockdowns
-- (boss encounters, PvP matches) instead of losing messages.
--
-- Receiving is bounded: parts per message, messages in flight per sender
-- and in total, and a timeout. A message is handed to the protocol only
-- when every part arrived.
----------------------------------------------------------------------
local _, ns = ...
local Util, Bus = ns.Util, ns.Bus
local Transport = ns:Module("Transport", { deps = { "Guild" } })
ns.Transport = Transport

Transport.PREFIX = "AONest"
Transport.FRAME_MAX = 255
Transport.PART_SIZE = 255 - 9
Transport.MAX_PARTS = 32
Transport.MAX_INFLIGHT_PER_SENDER = 4
Transport.MAX_INFLIGHT = 64
Transport.PART_TIMEOUT = 30
Transport.BUCKET_SIZE = 9          -- one under the server's 10, for safety
Transport.REFILL_SECONDS = 1.1     -- a little slower than the server's 1/s
Transport.QUEUE_MAX = 600          -- frames waiting at most

local RESULT_OK = 0
local RETRY_RESULTS = { [3] = true, [8] = true, [11] = true }   -- throttle, channel throttle, lockdown

local clock = function() return (GetTime and GetTime()) or 0 end
Transport._SetClock = function(fn) clock = fn end

----------------------------------------------------------------------
-- Base-36 helpers for the frame header
----------------------------------------------------------------------
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function b36(n, width)
    local s = ""
    repeat
        local d = n % 36
        s = DIGITS:sub(d + 1, d + 1) .. s
        n = math.floor(n / 36)
    until n == 0
    return string.rep("0", width - #s) .. s
end
local function fromB36(s)
    if not s:find("^[0-9a-z]+$") then return nil end
    return tonumber(s, 36)
end

----------------------------------------------------------------------
-- Sending
----------------------------------------------------------------------
local queues = { alert = {}, normal = {}, bulk = {} }
local ORDER = { "alert", "normal", "bulk" }
local queued = 0
local tokens, lastRefill = Transport.BUCKET_SIZE, nil
local pausedUntil = 0
local pumping = false

Transport.readOnly = false     -- trial and veteran accounts cannot send addon messages

local function refill(now)
    lastRefill = lastRefill or now
    local gained = (now - lastRefill) / Transport.REFILL_SECONDS
    if gained > 0 then
        tokens = math.min(Transport.BUCKET_SIZE, tokens + gained)
        lastRefill = now
    end
end

local function inLockdown()
    local f = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if not f then return false end
    local ok, v = pcall(f)
    return ok and v == true
end

local function rawSend(frame, channel, target)
    local send = C_ChatInfo and C_ChatInfo.SendAddonMessage
    if not send then return 9 end
    local ok, result = pcall(send, Transport.PREFIX, frame, channel, target)
    if not ok then return 9 end
    if result == nil or result == true then return RESULT_OK end   -- older clients return nothing
    if type(result) == "number" then return result end
    return RESULT_OK
end

----------------------------------------------------------------------
-- Whisper targets that are offline
--
-- A whisper to a character who is not logged in makes the server print
-- "No player named X is currently playing." once per frame. A long reply
-- queued for someone who just logged out (an alt swap) used to print it
-- dozens of times. So: never whisper a guild member the roster shows
-- offline (unless we heard from them a moment ago: the roster lags), and
-- when the server says a target is gone, drop every frame queued for it,
-- stop whispering it for a while and hide the line.
----------------------------------------------------------------------
Transport.HEARD_FRESH = 300        -- seconds a message from someone counts as "online"
Transport.GONE_SECONDS = 120       -- no whisper to a target the server said is gone
Transport.WHISPERED_WINDOW = 30    -- a "not playing" line this soon after our whisper is ours
local heard, gone, whispered = {}, {}, {}

local function keyOf(name)
    return type(name) == "string" and Util.CharKey(name) or nil
end

-- Whether a whisper to `target` may go out now.
function Transport.CanWhisper(target, now)
    local key = keyOf(target)
    if not key then return false end
    now = now or clock()
    if gone[key] and now < gone[key] then return false end
    local m = ns.Guild and ns.Guild.Member and ns.Guild.Member(target)
    if m and m.online == false and not (heard[key] and now - heard[key] < Transport.HEARD_FRESH) then
        return false
    end
    return true
end

-- The server said `target` is not playing: drop what we queued for them.
function Transport.MarkGone(target, now)
    local key = keyOf(target)
    if not key then return end
    now = now or clock()
    gone[key] = now + Transport.GONE_SECONDS
    heard[key] = nil
    Bus.Emit("Transport.Gone", key)
    for _, prio in ipairs(ORDER) do
        local q = queues[prio]
        for i = #q, 1, -1 do
            if q[i].channel == "WHISPER" and keyOf(q[i].target) == key then
                table.remove(q, i)
                queued = queued - 1
            end
        end
    end
end

-- A question the player asks again: `target` may have logged in since.
function Transport.TryAgain(target)
    local key = keyOf(target)
    if key then gone[key] = nil end
end

-- Whether a whisper to `target` still waits in our own queue.
function Transport.Waiting(target)
    local key = keyOf(target)
    for _, prio in ipairs(ORDER) do
        for _, item in ipairs(queues[prio]) do
            if item.channel == "WHISPER" and keyOf(item.target) == key then return true end
        end
    end
    return false
end

-- The name inside the game's "No player named '%s' is currently playing."
local notFoundPattern
local function notFoundName(text)
    if not notFoundPattern then
        local fmt = type(_G.ERR_CHAT_PLAYER_NOT_FOUND_S) == "string" and _G.ERR_CHAT_PLAYER_NOT_FOUND_S
            or "No player named '%s' is currently playing."
        local pat = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)")
        notFoundPattern = "^" .. pat .. "$"
    end
    return text:match(notFoundPattern)
end

Transport.NotFoundName = notFoundName

-- Chat filter for CHAT_MSG_SYSTEM: true hides the line. Only lines about
-- a character we whispered in the last moments are hidden.
function Transport.SystemFilter(_, _, text)
    if type(text) ~= "string" or not Util.Readable(text) then return false end
    local name = notFoundName(text)
    if not name then return false end
    local key = keyOf(name)
    local now = clock()
    local hit = key and whispered[key] and now - whispered[key] < Transport.WHISPERED_WINDOW
    if not hit and key then
        -- The line may show the first name only: match on it.
        local first = key:match("^(%S+)")
        for k, t in pairs(whispered) do
            if now - t < Transport.WHISPERED_WINDOW and k:match("^(%S+)") == first then key, hit = k, true; break end
        end
    end
    if not hit then return false end
    Transport.MarkGone(key, now)
    return true
end

-- Send as many queued frames as the budget allows. Returns frames sent.
function Transport.Pump()
    local now = clock()
    if now < pausedUntil or inLockdown() then return 0 end
    refill(now)
    local sent = 0
    for _, prio in ipairs(ORDER) do
        local q = queues[prio]
        while q[1] and tokens >= 1 do
            local item = q[1]
            if item.channel == "WHISPER" and not Transport.CanWhisper(item.target, now) then
                table.remove(q, 1)               -- target offline: drop, costs no budget
                queued = queued - 1
            else
                if item.channel == "WHISPER" then whispered[keyOf(item.target)] = now end
                local result = rawSend(item.frame, item.channel, item.target)
                if RETRY_RESULTS[result] then
                    pausedUntil = now + 2
                    return sent
                end
                table.remove(q, 1)
                queued = queued - 1
                tokens = tokens - 1
                sent = sent + 1
                if result ~= RESULT_OK then
                    ns.Log("warn", "send refused (%s) on %s", tostring(result), item.channel)
                end
            end
        end
    end
    return sent
end

local function schedule()
    if pumping or not (C_Timer and C_Timer.After) then return end
    pumping = true
    local function tick()
        Transport.Pump()
        if queued > 0 then
            C_Timer.After(0.25, tick)
        else
            pumping = false
        end
    end
    C_Timer.After(0, tick)
end

-- Queue a text for `channel` ("GUILD", "OFFICER", "RAID", "PARTY" or "WHISPER"
-- with `target`). priority: "alert" | "normal" (default) | "bulk".
-- Returns true when queued.
function Transport.Send(text, channel, target, priority)
    if Transport.readOnly then return false end
    if type(text) ~= "string" or #text == 0 then return false end
    if channel == "WHISPER" and not Transport.CanWhisper(target) then return false end
    local q = queues[priority or "normal"] or queues.normal
    local frames = {}
    if #text <= Transport.FRAME_MAX - 1 then
        frames[1] = "S" .. text
    else
        local total = math.ceil(#text / Transport.PART_SIZE)
        if total > Transport.MAX_PARTS then
            ns.Log("warn", "message too long (%d bytes)", #text)
            return false
        end
        local id = Util.RandomId(4)
        for i = 1, total do
            local part = text:sub((i - 1) * Transport.PART_SIZE + 1, i * Transport.PART_SIZE)
            frames[i] = "M" .. id .. b36(i, 2) .. b36(total, 2) .. part
        end
    end
    if queued + #frames > Transport.QUEUE_MAX then
        ns.Log("warn", "send queue full")
        return false
    end
    for _, f in ipairs(frames) do
        q[#q + 1] = { frame = f, channel = channel, target = target }
    end
    queued = queued + #frames
    schedule()
    return true
end

function Transport.Pending() return queued end

----------------------------------------------------------------------
-- Receiving
----------------------------------------------------------------------
local inflight = {}         -- [sender .. "\1" .. id] = { parts, got, total, last, sender }
local inflightBySender = {} -- [sender] = count
local inflightTotal = 0

local function dropInflight(key)
    local m = inflight[key]
    if not m then return end
    inflight[key] = nil
    inflightTotal = inflightTotal - 1
    inflightBySender[m.sender] = (inflightBySender[m.sender] or 1) - 1
    if inflightBySender[m.sender] <= 0 then inflightBySender[m.sender] = nil end
end

local function expire(now)
    for key, m in pairs(inflight) do
        if now - m.last > Transport.PART_TIMEOUT then dropInflight(key) end
    end
end

-- The handler the protocol installs: fn(text, channel, sender).
local deliver = function() end
function Transport.SetHandler(fn) deliver = fn end

-- One frame from CHAT_MSG_ADDON. Returns the completed text, if any (tests).
function Transport.Receive(frame, channel, sender)
    if type(frame) ~= "string" or type(sender) ~= "string" then return nil end
    if #frame > Transport.FRAME_MAX or #frame < 2 then return nil end
    local kind = frame:sub(1, 1)
    if kind == "S" then
        local text = frame:sub(2)
        deliver(text, channel, sender)
        return text
    end
    if kind ~= "M" or #frame < 10 then return nil end
    local id = frame:sub(2, 5)
    local index, total = fromB36(frame:sub(6, 7)), fromB36(frame:sub(8, 9))
    if not (id:find("^%w%w%w%w$") and index and total) then return nil end
    if total < 2 or total > Transport.MAX_PARTS or index < 1 or index > total then return nil end
    local now = clock()
    expire(now)
    local key = sender .. "\1" .. id
    local m = inflight[key]
    if not m then
        if inflightTotal >= Transport.MAX_INFLIGHT then return nil end
        if (inflightBySender[sender] or 0) >= Transport.MAX_INFLIGHT_PER_SENDER then return nil end
        m = { parts = {}, got = 0, total = total, last = now, sender = sender }
        inflight[key] = m
        inflightTotal = inflightTotal + 1
        inflightBySender[sender] = (inflightBySender[sender] or 0) + 1
    end
    if m.total ~= total then dropInflight(key); return nil end
    m.last = now
    if not m.parts[index] then
        m.parts[index] = frame:sub(10)
        m.got = m.got + 1
    end
    if m.got < m.total then return nil end
    local text = table.concat(m.parts, "", 1, m.total)
    dropInflight(key)
    deliver(text, channel, sender)
    return text
end

-- Whether a long message from `name` is arriving: a part came in the last `within` seconds.
function Transport.Receiving(name, within)
    local key, now = keyOf(name), clock()
    for _, m in pairs(inflight) do
        if now - m.last <= within and keyOf(m.sender) == key then return true end
    end
    return false
end

function Transport.InflightCount() return inflightTotal end

----------------------------------------------------------------------
-- Wiring
----------------------------------------------------------------------
local myKey

function Transport:OnEnable()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        C_ChatInfo.RegisterAddonMessagePrefix(Transport.PREFIX)
    end
    local trial = (IsTrialAccount and IsTrialAccount()) or (IsVeteranTrialAccount and IsVeteranTrialAccount())
    Transport.readOnly = trial == true
    local first, surname
    if UnitFullName then first, surname = UnitFullName("player") end
    if Util.Readable(first, surname) and first then
        myKey = Util.CharKey(surname and surname ~= "" and (first .. " " .. surname) or first)
    end
    Bus.On("CHAT_MSG_ADDON", function(_, prefix, text, channel, sender)
        -- Readable first: comparing a secret value raises (Midnight engine).
        if not Util.Readable(prefix, text, channel, sender) then return end
        if prefix ~= Transport.PREFIX then return end
        if myKey and Util.CharKey(sender) == myKey then return end   -- our own echo
        local key = keyOf(sender)
        if key then heard[key], gone[key] = clock(), nil end
        Transport.Receive(text, channel, sender)
    end)
    -- Read from the event too: the filter only runs when a chat window shows system lines.
    Bus.On("CHAT_MSG_SYSTEM", function(_, text) Transport.SystemFilter(nil, nil, text) end)
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or _G.ChatFrame_AddMessageEventFilter
    if add then pcall(add, "CHAT_MSG_SYSTEM", Transport.SystemFilter) end
end

function Transport.MyKey() return myKey end
function Transport._SetMyKey(k) myKey = k end
