----------------------------------------------------------------------
-- Angry Owl Nest - Protocol
--
-- An envelope around every message, and the rules that decide whether a
-- received message is believed (docs/ARCHITECTURE.md §5).
--
--   { v = 1,          protocol version
--     k = "char",     kind (registered below by the modules)
--     i = "a1B2c3",   message id, for de-duplication
--     a = "ana costa",author of the record inside (a character key)
--     t = 1733750000, server time the record was written
--     c = true,       an officer vouches for a relayed record (optional)
--     d = { ... } }   the data, checked by the kind's schema
--
-- Kinds are registered with:
--   channels   which channels may carry it ({ GUILD = true, WHISPER = true })
--   authority  "self"    the author's own word; a copy relayed by someone
--                        else is kept as unconfirmed unless an officer vouches
--              "officer" only an officer may send it, under their own name
--              "any"     a plain request; nothing is stored from it
--   schema     the data's schema (ns.Schema)
--   open       true: heard from players outside the guild too (friends of
--              the guild, Modules/Guests.lua; a raid with pick-up players,
--              Modules/LootRolls.lua). Whisper or group only, authority "any":
--              the handler gets the sender's name and nothing is believed
--              beyond what its own checks allow.
--   handler    fn(msg) with msg = { kind, id, author, sender, senderKey,
--              channel, stamp, data, confirmed }
----------------------------------------------------------------------
local _, ns = ...
local Util, Codec, Schema, Guild = ns.Util, ns.Codec, ns.Schema, ns.Guild
local Protocol = ns:Module("Protocol", { deps = { "Guild", "Transport" } })
ns.Protocol = Protocol

Protocol.VERSION = 1
Protocol.SEEN_MAX = 1024

local kinds = {}
local seen, seenOrder, seenHead = {}, {}, 0
local stats = { received = 0, accepted = 0, dropped = {} }

local ENVELOPE = Schema.Obj({
    v = Schema.Int(1, 1000),
    k = Schema.Str(16, "^[%a][%w_]*$"),
    i = Schema.Str(12, "^%w+$"),
    a = Schema.Opt(Schema.Str(64)),
    t = Schema.Int(0, 2 ^ 40),
    c = Schema.Opt(Schema.Bool()),
    -- `d` is checked apart, by the kind's own schema.
})

local function drop(reason)
    stats.dropped[reason] = (stats.dropped[reason] or 0) + 1
    return nil
end

function Protocol.Register(kind, def)
    assert(type(kind) == "string" and #kind <= 16 and not kinds[kind], "bad or duplicate kind " .. tostring(kind))
    assert(def.authority == "self" or def.authority == "officer" or def.authority == "any", "bad authority")
    assert(type(def.channels) == "table" and type(def.handler) == "function", "channels and handler required")
    assert(not def.open or (def.authority == "any" and not def.channels.GUILD and not def.channels.OFFICER),
        "open kinds are whisper or group requests")
    kinds[kind] = def
end

local function markSeen(id)
    if seen[id] then return false end
    seenHead = seenHead % Protocol.SEEN_MAX + 1
    local old = seenOrder[seenHead]
    if old then seen[old] = nil end
    seenOrder[seenHead] = id
    seen[id] = true
    return true
end

----------------------------------------------------------------------
-- Receiving
----------------------------------------------------------------------
-- Returns the handled msg (tests), or nil when dropped.
function Protocol.Receive(text, channel, sender)
    stats.received = stats.received + 1
    local raw, err = Codec.Decode(text)
    if type(raw) ~= "table" then return drop("decode " .. tostring(err)) end
    local env = Schema.Validate(ENVELOPE, raw)
    if not env then return drop("envelope") end
    if env.v > Protocol.VERSION then return drop("newer protocol") end
    local def = kinds[env.k]
    if not def then return drop("unknown kind") end
    if not def.channels[channel] then return drop("channel") end

    local senderKey = Util.CharKey(sender)
    -- Friends of the guild (outside it): open kinds only, by whisper.
    if def.open then
        if not senderKey then return drop("sender") end
        if not Util.StampOk(env.t) then return drop("stamp") end
        if not markSeen(env.i) then return drop("duplicate") end
        local data = nil
        if def.schema then
            local clean, why = Schema.Validate(def.schema, raw.d)
            if clean == nil then return drop("schema " .. tostring(why)) end
            data = clean
        end
        local msg = { kind = env.k, id = env.i, author = senderKey, sender = Util.DisplayName(sender),
            senderKey = senderKey, replyTo = sender, channel = channel, stamp = env.t, data = data, confirmed = false }
        stats.accepted = stats.accepted + 1
        def.handler(msg)
        return msg
    end
    -- Only guild members are heard, under the name the roster has for them.
    if not senderKey or not Guild.IsMember(sender) then
        Guild.Request()        -- maybe a new member: refresh for next time
        return drop("not a member")
    end
    -- The guild channel only carries guild members; a whisper can come from
    -- anyone, so its sender must be the member exactly, server part included.
    if channel == "WHISPER" and not Guild.IsWhisperFromMember(sender) then return drop("whisper impostor") end
    if not Util.StampOk(env.t) then return drop("stamp") end
    if not markSeen(env.i) then return drop("duplicate") end

    local data = raw.d
    if def.schema then
        local clean, why = Schema.Validate(def.schema, data)
        if clean == nil then return drop("schema " .. tostring(why)) end
        data = clean
    else
        data = nil
    end

    local author = env.a and Util.CharKey(env.a) or senderKey
    local senderOfficer = Guild.IsOfficer(sender)
    local confirmed
    if def.authority == "officer" then
        if not senderOfficer then return drop("not an officer") end
        if author ~= senderKey then return drop("officer record not their own") end
        confirmed = true
    elseif def.authority == "self" then
        confirmed = (author == senderKey) or (env.c == true and senderOfficer)
    else
        confirmed = false
    end

    local msg = {
        kind = env.k, id = env.i, author = author, sender = Util.DisplayName(sender), senderKey = senderKey,
        replyTo = Guild.WhisperName(sender) or Util.DisplayName(sender),
        channel = channel, stamp = env.t, data = data, confirmed = confirmed,
    }
    stats.accepted = stats.accepted + 1
    def.handler(msg)
    return msg
end

----------------------------------------------------------------------
-- Sending
----------------------------------------------------------------------
-- Publish data of `kind`. opts: channel ("GUILD" default), target, author
-- (default: me), stamp (default: now), vouch, priority.
function Protocol.Send(kind, data, opts)
    opts = opts or {}
    local def = kinds[kind]
    if not def then return false, "unknown kind" end
    local channel = opts.channel or "GUILD"
    if not def.channels[channel] then return false, "channel" end
    if (channel == "GUILD" or channel == "OFFICER") and not Guild.InGuild() then return false, "no guild" end
    local env = {
        v = Protocol.VERSION, k = kind, i = Util.RandomId(8),
        t = opts.stamp or Util.Now(), d = data,
    }
    local me = ns.Transport.MyKey()
    if opts.author and opts.author ~= me then env.a = opts.author end
    if opts.vouch then env.c = true end
    local text, err = Codec.Encode(env)
    if not text then return false, err end
    markSeen(env.i)
    return ns.Transport.Send(text, channel, opts.target, opts.priority)
end

function Protocol.Stats() return stats end

function Protocol:OnEnable()
    ns.Transport.SetHandler(function(text, channel, sender)
        Protocol.Receive(text, channel, sender)
    end)
end

-- Enable the protocol without the module system (tests).
function Protocol._Wire()
    ns.Transport.SetHandler(function(text, channel, sender) Protocol.Receive(text, channel, sender) end)
end
