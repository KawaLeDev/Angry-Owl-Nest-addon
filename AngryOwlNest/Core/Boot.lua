----------------------------------------------------------------------
-- Angry Owl Nest - Start-up and slash command
-- Loaded last: every module is declared by now.
----------------------------------------------------------------------
local ADDON, ns = ...
local Bus, Store = ns.Bus, ns.Store
local L = ns.L

local loaded, enabled = false, false

Bus.On("ADDON_LOADED", function(_, name)
    if name ~= ADDON or loaded then return end
    loaded = true
    Store.Open()
    ns:ApplyLocale()
end)

Bus.On("PLAYER_LOGIN", function()
    if not loaded then return end
    ns:InitializeModules()
end)

Bus.On("PLAYER_ENTERING_WORLD", function()
    if not loaded or enabled then return end
    enabled = true
    ns:EnableModules()
    Bus.Emit("Nest.Ready")
end)

----------------------------------------------------------------------
-- /nest
----------------------------------------------------------------------
local commands = {}

commands[""] = function()
    local W = ns:Get("Window")
    if W then W.Toggle() else ns.Print(L["The window is not available: see /nest status."]) end
end

-- The window back to normal: size, scale and place (if it got too big or lost).
commands.reset = function()
    if ns.Window and ns.Window.Reset then
        ns.Window.Reset()
        ns.Print(L["Window reset: normal size, in the middle of the screen."])
    end
end

commands.status = function()
    ns.Print("%s %s", ns.Brand.title, ns.VERSION)
    for _, m in ipairs(ns:Status()) do
        local color = (m.state == "enabled") and "6dba65" or (m.state == "failed" and "e0574c" or "a39c8c")
        ns.Print("|cff%s%s|r %s%s", color, m.state, m.name, m.error and (" - " .. tostring(m.error):match("^[^\n]*")) or "")
    end
    local P = ns.Protocol and ns.Protocol.Stats()
    if P then ns.Print(L["Messages received: %d, accepted: %d"], P.received, P.accepted) end
    if ns.Transport and ns.Transport.readOnly then ns.Print(L["This account cannot send addon messages (trial account): read only."]) end
end

commands.debug = function()
    ns.debug = not ns.debug
    ns.Print("debug %s", ns.debug and "on" or "off")
end

-- /nest log: the recent log (errors included), selected, ready to copy.
commands.log = function()
    local W = ns:Get("Window")
    if not (W and ns.Widgets) then return end
    W.Show("character", "settings")
    local lines = {}
    for _, e in ipairs(ns.LogLines()) do
        lines[#lines + 1] = string.format("[%.0f] %s: %s", e.t or 0, e.level, e.msg)
    end
    lines[#lines + 1] = "version " .. tostring(ns.VERSION)
    ns.Widgets.CopyWindow(W.CurrentFrame(), "Log", table.concat(lines, "\n"))
end

commands.sync = function()
    if ns.Replica and ns.Replica.SendHello then ns.Replica.SendHello("GUILD") end
    if ns.Characters then ns.Characters.Update() end
    if ns.Professions then ns.Professions.Update() end
    ns.Print(L["Sync requested."])
end

-- /nest ban [Name]: the banlist form, filled with Name or my target.
commands.ban = function(rest)
    local W = ns:Get("Window")
    if not W then return commands[""]() end
    local name = rest ~= "" and rest or nil
    if not name and UnitExists and UnitExists("target") and UnitIsPlayer("target") then
        name = ns.Util.UnitName("target")
    end
    W.Show("guild", "banlist", { add = name or "" })
end

-- /nest kos [Name]: put Name (or my target) on kill on sight at once; without
-- either, open the page (Guild > Kill on sight). Works in a macro: one key on the target.
commands.kos = function(rest)
    local name = rest ~= "" and rest or nil
    if not name and UnitExists and UnitExists("target") and UnitIsPlayer("target") then
        name = ns.Util.UnitName("target")
    end
    if name and ns.Kos then
        local ok, err = ns.Kos.Add(name)
        ns.Print(ok and string.format(L["%s is now kill on sight."], (ns.Banlist.CleanName(name))) or L[err])
        return
    end
    local W = ns:Get("Window")
    if W then W.Show("guild", "kos") end
end

-- /nest event: the form to post a guild event.
commands.event = function()
    local W = ns:Get("Window")
    if W then W.Show("guild", "calendar", { post = true }) end
end

-- /nest check: the pre-raid check.
commands.check = function()
    local W = ns:Get("Window")
    if ns.RaidCheck then ns.RaidCheck.Start() end
    if W then W.Show("guild", "check") end
end

-- /nest raid: the small raid panel (UI/RaidBar.lua).
commands.raid = function()
    if ns.RaidBar then ns.RaidBar.Toggle() end
end

-- /nest loot: the loot window (master looter). /nest loot test: an example, alone.
-- /nest loot log: what its buttons showed and why, ready to copy (D155).
commands.loot = function(rest)
    if not ns.LootWindow then return end
    if rest == "log" then
        local W = ns:Get("Window")
        if not W then return end
        W.Show("guild", "masterloot")
        ns.Widgets.CopyWindow(W.CurrentFrame(), "Loot log", table.concat(ns.MasterLoot.Notes(), "\n") .. "\nversion " .. tostring(ns.VERSION))
    elseif rest == "test" then ns.LootWindow.Example() else ns.LootWindow.Open() end
end

-- /nest boss: was the last boss's health readable? (Modules/BossHealth.lua)
commands.boss = function()
    if ns.BossHealth then ns.BossHealth.Report() end
end

-- /nest discord: is the linked Discord channel read? (Modules/DiscordLink.lua)
commands.discord = function(rest)
    if ns.DiscordLink then ns.DiscordLink.Slash(rest) end
end

-- /nest macros: check the macro library's spells against the game.
commands.macros = function()
    if not ns.Encyclopedia then return end
    local bad = ns.Encyclopedia.CheckMacros()
    if #bad == 0 then ns.Print(L["Macros: every spell is known to the game."]) return end
    for _, line in ipairs(bad) do ns.Print("Macros: %s", line) end
end

-- /nest friend: the Friend of the guild panel (sign up for another guild's events).
commands.friend = function()
    if ns.GuestView then ns.GuestView.Show() end
end

-- /nest invite First Surname: invite a player outside the guild to our events.
commands.invite = function(rest)
    if ns.Guests and rest ~= "" then ns.Guests.Invite(rest) end
end

-- /nest options: the add-on's entry in Esc > Options > AddOns (UI/Options.lua).
commands.options = function()
    if not (ns.Options and ns.Options.Open()) then ns.Print(L["Esc > Options > AddOns > Angry Owl Nest."]) end
end

commands.help = function()
    ns.Print("/nest, /nest options, /nest event, /nest friend, /nest invite [%s], /nest check, /nest raid, /nest loot, /nest boss, /nest discord, /nest macros, "
        .. "/nest ban [%s], /nest kos [%s], /nest status, /nest log, /nest sync, /nest reset, /nest debug", L["name"], L["name"], L["name"])
end

for i, s in ipairs(ns.Brand.slash) do _G["SLASH_ANGRYOWLNEST" .. i] = s end
-- Never reassign SlashCmdList itself: that taints every typed command (/ginvite was blocked).
SlashCmdList.ANGRYOWLNEST = function(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    local fn = commands[cmd:lower()] or commands.help
    fn(rest or "")
end

----------------------------------------------------------------------
-- A read-only handle for other addons and for /dump.
----------------------------------------------------------------------
_G.AngryOwlNest = setmetatable({}, {
    __index = { version = ns.VERSION, Status = function() return ns:Status() end },
    __newindex = function() end,
    __metatable = false,
})
