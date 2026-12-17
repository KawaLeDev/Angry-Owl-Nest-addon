----------------------------------------------------------------------
-- Angry Owl Nest - Tips (the "?" button, top right of the window)
--
-- A panel of short tips over the page, as gold cards (docs/UI.md). It opens
-- by itself once, right after the guild rules are accepted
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
      "Type /nest or click the owl on the minimap. It opens on My panel > My hub: your next event, what waits "
        .. "for your answer, your reserves and feathers. The ? at the top right opens these tips again." },
    { I .. "INV_Misc_Gear_01", "NOTHING ELSE TO FILL IN",
      "The add-on reads your gear and professions by itself and shares them with the guild. "
        .. "Log in each of your characters once so they all appear." },
    { I .. "INV_Misc_PocketWatch_01", "GUILD CALENDAR",
      "Guild > Calendar shows the month, with each raid's icon on its day. Click a day: its event opens on "
        .. "the right. Pick Yes, Maybe or No and your role, then click Save my answer. Mine shows only the events you go to." },
    { I .. "INV_Misc_Bag_09", "SOFT RESERVES",
      "When an event uses reserves, open My panel > My loot & reserves and click MS (main spec) or OS (off spec) "
        .. "on the items you want, then Save my reserves. Lose your roll on a reserved item and you get +1 feather." },
    { I .. "INV_Misc_Coin_01", "FEATHERS",
      "Coming to events, giving to the guild and your first steps in the add-on earn feathers. "
        .. "See them in My panel > My feathers." },
    { I .. "INV_Misc_Gear_01", "A SMALLER ADD-ON",
      "Two menus do it all: Me is about you, Guild is what you do with the guild. "
        .. "Never read guides? My panel > My settings > Menus I use hides the Encyclopedia." },
    { I .. "Spell_Holy_Silence", "RIGHT-CLICK A PLAYER",
      "Report a player to the banlist. "
        .. "Invite a player outside the guild to our events with \"Invite as friend of the guild\"." },
    { I .. "INV_Misc_Note_01", "COMMANDS",
      "/nest opens the window. /nest event: post an event. /nest options: the add-on in Esc > Options > AddOns. "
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
