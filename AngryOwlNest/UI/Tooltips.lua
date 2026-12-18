----------------------------------------------------------------------
-- Angry Owl Nest - Item tooltips
-- On an item the guild can craft: "Angry Owl: Ana, Bob +2" (online first,
-- at most three names). Can be turned off in the settings.
-- On any item we know: "Source: Deadwind Pass: Deadwind Warlock" (Modules/Sources).
-- On a player on the guild banlist: "Banlist: Scam, Ninja loot (3)".
-- The unit menu (right-click on a player) gets "Report to the banlist".
----------------------------------------------------------------------
local _, ns = ...
local Theme = ns.Theme
local Tooltips = ns:Module("Tooltips", { deps = { "Crafting", "Banlist", "Farm", "FarmMarks", "Sources", "Loot", "Reserves" } })
ns.Tooltips = Tooltips

-- The line for an item, or nil. Exposed for tests.
function Tooltips.Line(itemID)
    local shown, more = ns.Crafting.ItemCrafters(itemID, 3)
    if not shown then return nil end
    local names = {}
    for i, c in ipairs(shown) do
        names[i] = c.online and Theme.Hex("ink", c.name) or Theme.Hex("muted", c.name)
    end
    local text = table.concat(names, ", ")
    if more > 0 then text = text .. Theme.Hex("muted", string.format(" +%d", more)) end
    return Theme.Hex("gold", ns.Brand.guild .. " : ") .. text
end

-- "Guild farm: 120 / 500" when the item is an open farm goal, or nil.
function Tooltips.FarmLine(itemID)
    local g = ns.Farm.GoalOfItem(itemID)
    if not g then return nil end
    -- Still wanted: the owl and "The guild wants this" (D106).
    local wanted = ns.FarmMarks.ItemLine(itemID)
    return (wanted or (Theme.Hex("gold", ns.L["Farm"] .. " : ") .. string.format("%d / %d", g.have, g.want)))
        .. (g.note and ("\n" .. Theme.Hex("goldPale", g.note)) or "")
end

-- "Source: Stratholme: Balnazzar" when we know where the item comes from, or nil.
function Tooltips.SourceLine(itemID)
    local text = ns.Sources.Text(itemID, 2)
    if not text then return nil end
    return Theme.Hex("gold", ns.L["Source"] .. " : ") .. Theme.Hex("goldPale", text)
end

-- "Drops: Sneed (The Deadmines)" from the loot tables (AtlasLoot Classic
-- Forever), when the source line does not already name that instance.
function Tooltips.DropLine(itemID)
    local list = ns.Loot.Where(itemID)
    if not list then return nil end
    local src = ns.Sources.Text(itemID, 2) or ""
    if src:find(list[1].inst.n, 1, true) then return nil end
    return Theme.Hex("gold", ns.L["Drops"] .. " : ") .. Theme.Hex("goldPale", ns.Loot.Text(itemID, 2))
end

-- "Soft reserved by Ana, Bob (OS)" / "Hard reserved" during an event with reserves.
function Tooltips.ReserveLine(itemID)
    local line, hard = ns.Reserves.Line(itemID)
    if not line then return nil end
    return Theme.Hex(hard and "ember" or "success", ns.Brand.guild .. " : " .. line)
end

local function onItem(tooltip, data)
    if not ns.Store.Settings().tooltips then return end
    if tooltip ~= GameTooltip and tooltip ~= _G.ItemRefTooltip then return end
    local id = data and data.id
    if type(id) ~= "number" or not ns.Util.Readable(id) then return end
    local line, farm, src = Tooltips.Line(id), Tooltips.FarmLine(id), Tooltips.SourceLine(id)
    local drop, res = Tooltips.DropLine(id), Tooltips.ReserveLine(id)
    if res then tooltip:AddLine(res, 1, 1, 1, true) end
    if src then tooltip:AddLine(src, 1, 1, 1, true) end
    if drop then tooltip:AddLine(drop, 1, 1, 1, true) end
    if line then tooltip:AddLine(line, 1, 1, 1, true) end
    if farm then tooltip:AddLine(farm, 1, 1, 1, true) end
    if line or farm or src or drop or res then tooltip:Show() end
end

-- The banlist line for a player's name, or nil. Exposed for tests.
function Tooltips.BanLine(name)
    local _, key = ns.Banlist.CleanName(name)
    local reasons, n = ns.Banlist.Summary(key)
    if not reasons then return nil end
    return Theme.Hex("danger", ns.L["Banlist"] .. " : " .. reasons)
        .. (n > 1 and Theme.Hex("muted", string.format(" (%d)", n)) or "")
end

local function onUnit(tooltip)
    if tooltip ~= GameTooltip or not tooltip.GetUnit then return end
    local _, unit = tooltip:GetUnit()
    if not unit or (issecretvalue and issecretvalue(unit)) then return end
    if not (UnitIsPlayer and UnitIsPlayer(unit)) then return end
    local name = ns.Util.UnitName(unit)
    if not name then return end
    local line = Tooltips.BanLine(name)
    if line then
        tooltip:AddLine(line, 1, 1, 1, true)
        tooltip:Show()
    end
end

-- Is this unit a hostile player? The game picks the menu (ENEMY_PLAYER, PLAYER,
-- TARGET...) by its own rules, so we also ask the unit itself. Secret or failed
-- answers count as "no".
local function answer(fn, ...)
    if not fn then return nil end
    local ok, v = pcall(fn, ...)
    if not ok or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end
function Tooltips.IsEnemy(unit)
    if not unit then return false end
    if answer(UnitIsEnemy, "player", unit) then return true end
    if answer(UnitCanCooperate, "player", unit) == false then return true end
    local mine, theirs = answer(UnitFactionGroup, "player"), answer(UnitFactionGroup, unit)
    return type(mine) == "string" and type(theirs) == "string" and theirs ~= "Neutral" and mine ~= theirs
end

-- Right-click menu on a player: open the banlist form with the name filled.
local MENUS = { "MENU_UNIT_PLAYER", "MENU_UNIT_ENEMY_PLAYER", "MENU_UNIT_PARTY",
    "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_FRIEND", "MENU_UNIT_TARGET" }
local function addMenus()
    local Menu = _G.Menu
    if not (Menu and Menu.ModifyMenu) then return end
    for _, tag in ipairs(MENUS) do
        pcall(Menu.ModifyMenu, tag, function(_, root, context)
            -- Players only: MENU_UNIT_TARGET also opens on a creature (a Panther
            -- was banned, 2026-12-11). Unknown or secret answer = not a player.
            if context and context.unit then
                local ok, isPlayer = pcall(UnitIsPlayer, context.unit)
                if not ok or (issecretvalue and issecretvalue(isPlayer)) or not isPlayer then return end
            end
            -- The unit gives the full "First Surname"; a chat name may be "First-Surname".
            local name = context and context.unit and ns.Util.UnitName(context.unit)
            if not name and context then name = ns.Util.MenuName(context.name, context.server) end
            if not ns.Banlist.CleanName(name) then return end
            -- Enemy player: offer the guild kill list (PvP > Kill on sight).
            local enemy = tag == "MENU_UNIT_ENEMY_PLAYER"
                or (context and context.unit and Tooltips.IsEnemy(context.unit)) or false
            -- Only members of our guild get these entries (a friend of the guild
            -- could invite people: bug 2026-12-15).
            if not ns.Guild.InGuild() then return end
            root:CreateDivider()
            -- Enemy: kill list only (Kawa 2026-12-12: the banlist is for our side).
            -- Kill on sight is back since 0.29.0 (Guild > People).
            if enemy then
                root:CreateButton(ns.L["Add to kill on sight"], function()
                    ns.Window.Show("guild", "kos", { add = name })
                end)
                return
            end
            root:CreateButton(ns.L["Report to the banlist"], function()
                ns.Window.Show("guild", "banlist", { add = name })
            end)
            -- Someone outside my guild: invite them to our events (Friend of the guild, D58).
            if ns.Guild.InGuild() and not ns.Guild.IsMember(name) then
                root:CreateButton(ns.L["Invite as friend of the guild"], function() ns.Guests.Invite(name) end)
            end
        end)
    end
end

function Tooltips:OnEnable()
    addMenus()
    local P = _G.TooltipDataProcessor
    local E = _G.Enum and _G.Enum.TooltipDataType
    if P and P.AddTooltipPostCall and E and E.Item then
        P.AddTooltipPostCall(E.Item, function(tooltip, data)
            local ok, err = pcall(onItem, tooltip, data)
            if not ok then ns.Log("error", "tooltip: %s", tostring(err)) end
        end)
    end
    if P and P.AddTooltipPostCall and E and E.Unit then
        P.AddTooltipPostCall(E.Unit, function(tooltip)
            if not ns.Store.Settings().banAlerts then return end
            local ok, err = pcall(onUnit, tooltip)
            if not ok then ns.Log("error", "unit tooltip: %s", tostring(err)) end
        end)
    end
end
