-- Angry Owl Nest - a simulated WoW: Forever world for offline tests.
--
-- Several clients run in one Lua process. Each has its own globals (its own
-- SavedVariables, roster view and character) and loads the addon's files
-- from the .toc into its own environment. A shared "server" carries addon
-- messages between them with the game's rules: 255 bytes, GUILD to every
-- guild member online, WHISPER to one name, the sender as "First-Surname".
--
--   local W = World.new{ guild = "Angry Owl", ranks = {...} }
--   local a = W:client("Ana Costa", { rank = 0 })
--   W:run(30)     -- advance 30 s of game time, delivering messages and timers

World = {}
World.__index = World

local ROOT = ROOT or "./"
local ADDON_DIR = ROOT .. "AngryOwlNest/"

local function tocFiles()
    local files = {}
    for line in io.lines(ADDON_DIR .. "AngryOwlNest.toc") do
        line = line:gsub("\r", "")
        if line ~= "" and not line:find("^#") then
            files[#files + 1] = (line:gsub("\\", "/"))
        end
    end
    return files
end

function World.new(opts)
    local w = setmetatable({}, World)
    w.now = 1765300000          -- server time
    w.gt = 100000               -- GetTime()
    w.timers = {}
    w.clients = {}
    w.byKey = {}
    w.guild = opts and opts.guild or "Angry Owl"
    w.numRanks = opts and opts.numRanks or 5
    w.officerChatRanks = opts and opts.officerChatRanks or 2   -- ranks 0..1 read officer chat
    w.sent = {}
    return w
end

function World:schedule(delay, fn, env)
    self.timers[#self.timers + 1] = { at = self.gt + math.max(0, delay), fn = fn }
end

-- Advance time by `seconds`, firing timers in order.
function World:run(seconds)
    local stop = self.gt + seconds
    while true do
        table.sort(self.timers, function(a, b) return a.at < b.at end)
        local t = self.timers[1]
        if not t or t.at > stop then break end
        table.remove(self.timers, 1)
        self.now = self.now + (t.at - self.gt)
        self.gt = t.at
        t.fn()
    end
    self.now = self.now + (stop - self.gt)
    self.gt = stop
end

local function senderName(name)   -- "Ana Costa" -> "Ana-Costa", as the game writes addon senders
    return (name:gsub(" ", "-"))
end

function World:deliver(from, prefix, text, channel, target)
    if #text > 255 then error("frame over 255 bytes: " .. #text) end
    self.sent[#self.sent + 1] = { from = from.name, channel = channel, target = target, text = text }
    local recipients = {}
    if channel == "GUILD" or channel == "OFFICER" then
        for _, c in ipairs(self.clients) do
            if c ~= from and c.online and c.inGuild then
                if channel == "GUILD" or c.rank < self.officerChatRanks then recipients[#recipients + 1] = c end
            end
        end
    elseif channel == "RAID" or channel == "PARTY" then
        -- w.group: the names in the one group of the test, guild or not.
        for _, c in ipairs(self.clients) do
            for _, n in ipairs(self.group or {}) do
                if c ~= from and c.online and n == c.name then recipients[#recipients + 1] = c end
            end
        end
    elseif channel == "WHISPER" then
        -- Like the game (GuildOS WhisperTarget): a target with a space reaches
        -- nobody; "First-Surname" or "First-Surname-12" does.
        if not target:find(" ", 1, true) then
            local key = target:gsub("%-%d+$", ""):gsub("-", " "):lower()
            local c = self.byKey[key]
            if c and c.online then recipients[1] = c end
        end
    end
    for _, c in ipairs(recipients) do
        local sender = senderName(from.name)
        if channel == "WHISPER" and self.serverSuffix then sender = from.name .. "-" .. self.serverSuffix end
        self:schedule(0.05, function() c:event("CHAT_MSG_ADDON", prefix, text, channel, sender) end)
    end
end

----------------------------------------------------------------------
-- A client
----------------------------------------------------------------------
local Client = {}
Client.__index = Client

function World:client(name, opts)
    opts = opts or {}
    local c = setmetatable({ world = self, name = name, rank = opts.rank or 4, online = true,
        inGuild = opts.inGuild ~= false, level = opts.level or 60, class = opts.class or "WARLOCK",
        frames = {}, saved = opts.saved }, Client)
    self.clients[#self.clients + 1] = c
    self.byKey[name:lower()] = c
    c:boot(opts)
    -- The game tells everyone else the roster changed (someone came online).
    for _, o in ipairs(self.clients) do
        if o ~= c and o.online then o:later(0.5, "GUILD_ROSTER_UPDATE", true) end
    end
    return c
end

function Client:event(event, ...)
    if not self.online then return end
    for _, f in ipairs(self.frames) do
        if f.events[event] and f.script then f.script(f, event, ...) end
    end
end

function Client:makeEnv(opts)
    local w, c = self.world, self
    local env = {}
    env._G = env
    setmetatable(env, { __index = _G })
    -- Timers
    env.GetTime = function() return w.gt end
    env.SlashCmdList = {}   -- the game always has it; the add-on must never reassign it
    env.GetServerTime = function() return math.floor(w.now) end
    env.time = function() return math.floor(w.now) end
    env.C_Timer = {
        After = function(d, fn) w:schedule(d, function() if c.online then fn() end end) end,
        NewTicker = function(d, fn)
            local ticker = { cancelled = false }
            function ticker:Cancel() self.cancelled = true end
            local function tick()
                if ticker.cancelled or not c.online then return end
                fn(ticker)
                w:schedule(d, tick)
            end
            w:schedule(d, tick)
            return ticker
        end,
    }
    env.date = os.date
    env.debugstack = function() return "" end
    env.InCombatLockdown = function() return c.combat == true end
    -- Frames
    env.CreateFrame = function(kind, name, parent)
        local f = { events = {}, kind = kind }
        function f:RegisterEvent(e) self.events[e] = true end
        function f:UnregisterEvent(e) self.events[e] = nil end
        function f:SetScript(what, fn) if what == "OnEvent" then self.script = fn end end
        c.frames[#c.frames + 1] = f
        return f
    end
    env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) c.chat = c.chat or {}; table.insert(c.chat, msg) end }
    -- Player
    local first, surname = c.name:match("^(%S+)%s+(.+)$")
    env.UnitFullName = function(unit) if unit == "player" then return first or c.name, surname end end
    env.UnitName = function(unit) if unit == "player" then return first or c.name end end
    env.UnitClass = function() return c.class, c.class end
    env.UnitLevel = function() return c.level end
    env.UnitRace = function() return "Orc", "Orc" end
    env.UnitSex = function() return 2 end
    env.GetMoney = function() return c.money or 0 end
    env.GetRealmName = function() return "" end
    env.GetLocale = function() return opts.locale or "frFR" end
    env.IsTrialAccount = function() return opts.trial == true end
    env.IsVeteranTrialAccount = function() return false end
    env.GetAverageItemLevel = function() return 60, 58 end
    env.GetInventoryItemLink = function(_, slot) return c.gear and c.gear[slot] end
    -- Guild
    env.IsInGuild = function() return c.inGuild end
    env.GetGuildInfo = function() if c.inGuild then return w.guild, "Rank", c.rank end end
    env.GetNumGuildMembers = function()
        local n = 0
        for _, o in ipairs(w.clients) do if o.inGuild then n = n + 1 end end
        for _ in pairs(w.extraMembers or {}) do n = n + 1 end
        return n
    end
    env.GetGuildRosterInfo = function(i)
        local list = {}
        for _, o in ipairs(w.clients) do if o.inGuild then list[#list + 1] = o end end
        local o = list[i]
        if not o then return nil end
        local full = w.serverSuffix and (o.name .. "-" .. w.serverSuffix) or o.name
        return full, "R" .. o.rank, o.rank, o.level, o.class, "Orgrimmar", "", "", o.online, 0, o.class
    end
    env.GuildControlGetNumRanks = function() return w.numRanks end
    env.SetGuildRosterShowOffline = function() end
    env.C_GuildInfo = {
        GuildRoster = function() c:later(0.1, "GUILD_ROSTER_UPDATE", false) end,
        GuildControlGetRankFlags = function(order)
            return { [3] = order <= w.officerChatRanks }
        end,
    }
    -- Chat
    env.C_ChatInfo = {
        RegisterAddonMessagePrefix = function() return true end,
        InChatMessagingLockdown = function() return c.lockdown == true end,
        SendAddonMessage = function(prefix, text, channel, target)
            if opts.trial then return 9 end
            w:deliver(c, prefix, text, channel, target)
            return 0
        end,
    }
    -- A whisper, as the game does it: INFORM to the sender once delivered, or
    -- "No player named..."; the texts are secret for someone in a dungeon or raid.
    env.C_ChatInfo.SendChatMessage = opts.whispers and function(text, channel, _, target)
        if channel ~= "WHISPER" then return end
        assert(#text <= 255, "chat message over 255 bytes")
        w.whispers = w.whispers or {}
        table.insert(w.whispers, { from = c.name, to = target, text = text })
        local o = not target:find(" ", 1, true) and w.byKey[target:gsub("-", " "):lower()]
        if not (o and o.online) then
            c:later(0.1, "CHAT_MSG_SYSTEM", "No player named '" .. target .. "' is currently playing.")
            return
        end
        c:later(0.1, "CHAT_MSG_WHISPER_INFORM", text, target)
        o:later(0.1, "CHAT_MSG_WHISPER", text, senderName(c.name))
    end or nil
    -- Professions (filled by tests)
    env.GetProfessions = function() return unpack(c.profSlots or {}) end
    env.GetProfessionInfo = function(i)
        local p = c.profs and c.profs[i]
        if p then return p.name, nil, p.rank, p.max, 0, 0, p.line end
    end
    env.IsPlayerSpell = function(id) return c.spells and c.spells[id] == true end
    env.C_Spell = {
        GetSpellCooldown = function(id)
            local cd = c.cooldowns and c.cooldowns[id]
            if cd then return { startTime = cd.start, duration = cd.duration, isEnabled = true } end
            return { startTime = 0, duration = 0, isEnabled = true }
        end,
        GetSpellInfo = function(id) return { name = "Spell " .. id } end,
    }
    env.C_AddOns = { GetAddOnMetadata = function() return "0.1.0-test" end }
    return env
end

function Client:later(delay, event, ...)
    local args = { ... }
    self.world:schedule(delay, function() self:event(event, unpack(args)) end)
end

function Client:boot(opts)
    local env = self:makeEnv(opts)
    self.env = env
    env.AngryOwlNestDB = self.saved
    local ns = {}
    self.ns = ns
    for _, file in ipairs(tocFiles()) do
        if file:find("%.lua$") then
            local chunk, err = loadfile(ADDON_DIR .. file)
            if not chunk then error(err) end
            setfenv(chunk, env)
            chunk("AngryOwlNest", ns)
        end
    end
    self:event("ADDON_LOADED", "AngryOwlNest")
    self:event("PLAYER_LOGIN")
    self:event("PLAYER_ENTERING_WORLD", true, false)
end

-- Log out: the SavedVariables are what is left.
function Client:logout()
    self:event("PLAYER_LOGOUT")
    self.online = false
    return self.env.AngryOwlNestDB
end

return World
