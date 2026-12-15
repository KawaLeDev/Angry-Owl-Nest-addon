----------------------------------------------------------------------
-- Angry Owl Nest - Guild roster
--
-- The single source for "who is in the guild" and "who is an officer".
-- Officers are worked out from the game's own rank permissions, never from
-- anything another client says: the officers are the unbroken run of ranks
-- from the top whose members may read officer chat (rank flag 3). When the
-- client cannot tell, the Guild Master and the rank below count.
----------------------------------------------------------------------
local _, ns = ...
local Util, Bus = ns.Util, ns.Bus
local Guild = ns:Module("Guild")
ns.Guild = Guild

Guild.REQUEST_GAP = 10        -- seconds between two roster requests
Guild.FALLBACK_OFFICER_RANK = 1

local members = {}            -- [charKey] = { name, rank, rankName, level, class, online, zone, guid }
local guildName
local officerMax = Guild.FALLBACK_OFFICER_RANK
local lastRequest = -math.huge
local count = 0

function Guild.Name() return guildName end
function Guild.InGuild() return guildName ~= nil end

-- The add-on works for one guild only (Kawa 2026-12-15): the one named in
-- Brand.guild. A player in any other guild counts as guildless here: no
-- guild data, no sync, no invitations; they get the Friend of the guild panel.
function Guild.IsHome(name)
    if type(name) ~= "string" or not Util.Readable(name) then return false end
    local function norm(x) return (x:gsub("^%s+", ""):gsub("%s+$", ""):lower()) end
    return norm(name) == norm(ns.Brand.guild)
end
-- The name of the other guild I am in (not ours), or nil.
function Guild.OtherGuild() return Guild.other end
function Guild.Count() return count end

-- A member's roster entry by any spelling of their name, or nil.
function Guild.Member(name)
    local key = Util.CharKey(name)
    return key and members[key] or nil
end

function Guild.IsMember(name) return Guild.Member(name) ~= nil end

-- Whether a whisper's sender is the guild member of that name. Anyone in the
-- game can whisper, and the same first name and surname on another server
-- is somebody else: the sender must match the roster's full name, server
-- part included, when the roster gives one.
function Guild.IsWhisperFromMember(sender)
    local m = Guild.Member(sender)
    if not (m and type(sender) == "string") then return false end
    local rosterServer = m.full and m.full:match("^[^-]+%-(.+)$")
    if not rosterServer then return true end          -- the roster names no server: nothing more to check
    local s = Util.CleanText(sender, 80) or ""
    if s:find(" ", 1, true) then
        local server = s:match("^[^-]+%-(.+)$")
        return server ~= nil and server:lower() == rosterServer:lower()
    end
    -- "First-Surname-Server"
    local server = s:match("^[^-]+%-[^-]+%-(.+)$")
    return server ~= nil and server:lower() == rosterServer:lower()
end

-- The name to whisper a member with: the roster's own spelling.
-- The name to whisper or invite a member by. Forever names have a space
-- ("Bob Doe"); a whisper target cannot, so it becomes a hyphen ("Bob-Doe",
-- "Bob-Doe-12"), as the game writes senders and as GuildOS does
-- (Core/Utils.lua WhisperTarget). Used for /w, invitations and add-on whispers.
function Guild.WhisperName(name)
    local m = Guild.Member(name)
    local full = m and (m.full or m.name)
    return full and (full:gsub(" ", "-")) or nil
end

function Guild.IsOfficer(name)
    local m = Guild.Member(name)
    return m ~= nil and m.rank <= officerMax
end

function Guild.IsGuildMaster(name)
    local m = Guild.Member(name)
    return m ~= nil and m.rank == 0
end

function Guild.OfficerMaxRank() return officerMax end

-- Iterate members: for key, m in Guild.Each() do ... end
function Guild.Each() return pairs(members) end

-- The officer ranks from the game's permissions. Returns the highest rank
-- index that counts as officer, and whether officer chat is private to them.
local function readOfficerRanks(numRanks)
    local flagsOf = C_GuildInfo and C_GuildInfo.GuildControlGetRankFlags
    if not flagsOf or not numRanks or numRanks < 1 then return Guild.FALLBACK_OFFICER_RANK, false end
    local readsOfficer = {}
    for order = 1, numRanks do
        local ok, flags = pcall(flagsOf, order)
        if not ok or type(flags) ~= "table" or not Util.Readable(flags[3]) then
            return Guild.FALLBACK_OFFICER_RANK, false
        end
        readsOfficer[order] = flags[3] and true or false
    end
    local top = 0
    while top < numRanks and readsOfficer[top + 1] do top = top + 1 end
    if top == 0 then return 0, false end
    local private = true
    for order = top + 1, numRanks do
        if readsOfficer[order] then private = false end
    end
    return top - 1, private     -- rank index is order - 1
end

function Guild.Refresh()
    if not (IsInGuild and IsInGuild()) then
        guildName, count, Guild.other = nil, 0, nil
        for k in pairs(members) do members[k] = nil end
        Bus.Emit("Guild.Changed")
        return
    end
    local name = GetGuildInfo and GetGuildInfo("player")
    if type(name) ~= "string" or not Util.Readable(name) then return end   -- not ready yet
    if not Guild.IsHome(name) then
        -- Another guild: the add-on is not theirs (security, Kawa 2026-12-15).
        Guild.other = name
        guildName, count = nil, 0
        for k in pairs(members) do members[k] = nil end
        Bus.Emit("Guild.Changed")
        return
    end
    Guild.other = nil
    guildName = name
    local n = GetNumGuildMembers and GetNumGuildMembers() or 0
    if not Util.Readable(n) then return end
    local seen, maxRank = {}, 0
    for i = 1, n do
        local fullName, rankName, rankIndex, level, _, zone, _, _, online, _, classFile, _, _, _, _, _, guid =
            GetGuildRosterInfo(i)
        if Util.Readable(fullName, rankIndex, level, online, classFile) and type(fullName) == "string" then
            local key = Util.CharKey(fullName)
            if key then
                local m = members[key] or {}
                m.name = Util.DisplayName(fullName)
                m.full = Util.CleanText(fullName, 80)   -- as the roster writes it, server part included
                m.rank = Util.Int(rankIndex, 0, 20) or 20
                m.rankName = Util.Readable(rankName) and Util.CleanText(rankName, 32) or nil
                m.level = Util.Int(level, 1, 100)
                m.class = type(classFile) == "string" and classFile or nil
                m.online = online and true or false
                m.zone = Util.Readable(zone) and Util.CleanText(zone, 48) or nil
                m.guid = Util.Readable(guid) and type(guid) == "string" and guid or nil
                members[key] = m
                seen[key] = true
                if m.rank > maxRank then maxRank = m.rank end
            end
        end
    end
    count = 0
    for k in pairs(members) do
        if seen[k] then count = count + 1 else members[k] = nil end
    end
    local numRanks = (GuildControlGetNumRanks and GuildControlGetNumRanks()) or (maxRank + 1)
    officerMax, Guild.officerChatPrivate = readOfficerRanks(Util.Readable(numRanks) and numRanks or maxRank + 1)
    Bus.Emit("Guild.Changed")
end

function Guild.Request()
    local now = (GetTime and GetTime()) or 0
    if now - lastRequest < Guild.REQUEST_GAP then return end
    lastRequest = now
    if C_GuildInfo and C_GuildInfo.GuildRoster then
        C_GuildInfo.GuildRoster()
    elseif GuildRoster then
        GuildRoster()
    end
end

function Guild:OnEnable()
    if SetGuildRosterShowOffline then SetGuildRosterShowOffline(true) end
    Bus.On("GUILD_ROSTER_UPDATE", function(_, canRequest)
        -- True means the list the client holds is stale: ask for the new one.
        if canRequest then Guild.Request() end
        ns.Coalesce("guild.refresh", 1, Guild.Refresh)
    end)
    Bus.On("PLAYER_GUILD_UPDATE", function()
        Guild.Request()
        ns.Coalesce("guild.refresh", 1, Guild.Refresh)
    end)
    Guild.Request()
    Guild.Refresh()
end
