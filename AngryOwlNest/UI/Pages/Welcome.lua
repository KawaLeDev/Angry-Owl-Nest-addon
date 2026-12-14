----------------------------------------------------------------------
-- Angry Owl Nest - Tips (the "?" button, top right of the window)
--
-- A panel of short tips over the page, as gold cards (docs/UI.md). It opens
-- by itself once, right after the guild rules and the availability week
-- (setting welcomeSeen), then only from the "?" button. There is no Guild >
-- Welcome tab any more (Kawa 2026-12-13).
----------------------------------------------------------------------
local _, ns = ...
local W, L = ns.Widgets, ns.L
local Welcome = {}
ns.Welcome = Welcome

local I = "Interface\\Icons\\"

-- Every tip must stay true to the code: check it when a feature changes.
-- { icon, title, text }
Welcome.TIPS = {
    { I .. "INV_Misc_Book_09", "OPEN THE NEST",
      "Type /nest or click the owl on the minimap (drag the owl to move it). "
        .. "The ? at the top right of this window opens these tips again." },
    { I .. "INV_Misc_Gear_01", "NOTHING ELSE TO FILL IN",
      "The add-on reads your gear and professions by itself and shares them with the guild. "
        .. "Log in each of your characters once so they all appear. Opening a profession window refreshes your recipes at once." },
    { I .. "INV_Shirt_GuildTabard_01", "GUILD CALENDAR",
      "Guild > Calendar: the strip at the top shows the next 7 days with the raid icon, size and time. "
        .. "Click an event to sign up, with any of your characters." },
    { I .. "INV_Misc_Head_Dragon_01", "SOFT RESERVES",
      "When an event uses reserves, open PvE > Loot & reserves, pick the event and click MS (main spec) "
        .. "or OS (off spec) on the items you want. Hover an item to see it, shift-click to link it. "
        .. "Lose your roll on a reserved item and you get +1 guild point." },
    { I .. "INV_Misc_Bag_10_Black", "MASTER LOOT AND LOOT HISTORY",
      "The master looter opens PvE > Master loot: the items of each corpse, who reserved them, one-click rolls "
        .. "and Give to. Everyone can read the loot history at the bottom: who got what, kept 8 weeks." },
    { I .. "INV_Misc_Book_09", "ENCYCLOPEDIA",
      "Raid and dungeon guides, macros, spells, profession leveling, hunter pets, "
        .. "and the Changelog: what Blizzard changed in WoW Forever, newest first." },
    { I .. "INV_Crown_01", "OFFICERS",
      "The crown in the left menu. Officers find their tools there; members see who to ask for PvP, roleplay, crafting and raids." },
    { I .. "INV_Misc_Coin_01", "GUILD POINTS",
      "Each starter step done for the first time (post an event, sign up to one, open the guild bank, tag yourself...) "
        .. "gives +1 guild point, for the Shop. Open the guild bank now and then: each visit shares its stock with everyone." },
    { I .. "Spell_Holy_Silence", "RIGHT-CLICK A PLAYER",
      "Report a player to the banlist, or add an enemy to kill on sight. "
        .. "Invite a player outside the guild to our events with \"Invite as friend of the guild\"." },
    { I .. "Spell_Holy_RemoveCurse", "LEAVING THE GUILD",
      "If you leave the guild, or the officers remove your access, the add-on deletes the guild's data on your PC "
        .. "(not for officers). Your own characters' notes and settings stay." },
    { I .. "INV_Misc_Note_01", "COMMANDS",
      "/nest opens the window. /nest options: the add-on in Esc > Options > AddOns. /nest event: post an event. "
        .. "/nest check: pre-raid check. /nest invite Name: invite a friend of the guild. "
        .. "/nest reset: the window back to its size. /nest log: something wrong? Send it to an officer." },
}

function Welcome.Seen()
    return ns.Store.Settings().welcomeSeen == true
end

-- Opens by itself once: after the rules and the week, before anything else.
function Welcome.Due()
    return not Welcome.Seen() and not (ns.Window.Gate and ns.Window.Gate())
end

local panel
local function build(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetPoint("TOPLEFT", 10, -8)
    f:SetPoint("BOTTOMRIGHT", -10, 8)
    f:SetFrameLevel((parent:GetFrameLevel() or 1) + 40)
    f:EnableMouse(true)                         -- the page underneath cannot be clicked
    if f.EnableMouseWheel then f:EnableMouseWheel(true) end
    W.Box(f, "surface", "gold", "lg")
    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetSize(28, 28)
    icon:SetPoint("TOPLEFT", 24, -18)
    icon:SetTexture(I .. "INV_Misc_QuestionMark")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local title = W.Text(f, "display", "gold")
    title:SetPoint("LEFT", icon, "RIGHT", 10, 0)
    title:SetText(L["Tips"])
    local close = W.Button(f, L["Close"], "primary", function() Welcome.Hide() end)
    close:SetSize(140, 30)
    close:SetPoint("TOPRIGHT", -20, -16)
    local rule = W.Rule(f, "gold")
    rule:SetPoint("TOPLEFT", 20, -58)
    rule:SetPoint("TOPRIGHT", -20, -58)
    f.stack = ns.GuideReader.Stack(f)
    f.stack:SetPoint("TOPLEFT", 24, -70)
    f.stack:SetPoint("BOTTOMRIGHT", -30, 16)
    f:Hide()
    return f
end

local function render()
    local st = panel.stack
    st:Begin()
    for _, tip in ipairs(Welcome.TIPS) do st:Card(tip[1], L[tip[2]], L[tip[3]]) end
    st:Finish()
end

function Welcome.Shown() return panel ~= nil and panel:IsShown() end

function Welcome.Show()
    local parent = ns.Window.Content and ns.Window.Content()
    if not parent then return end
    panel = panel or build(parent)
    ns.Store.Settings().welcomeSeen = true
    panel:Show()
    render()
end

function Welcome.Hide()
    if panel then panel:Hide() end
end

function Welcome.Toggle()
    if Welcome.Shown() then Welcome.Hide() else Welcome.Show() end
end
