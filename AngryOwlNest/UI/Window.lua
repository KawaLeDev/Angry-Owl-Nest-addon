----------------------------------------------------------------------
-- Angry Owl Nest - Main window
--
-- Two levels of navigation:
--   sections  in the sidebar: Character, Economy, Crafting, Guild, Settings
--   pages     tabs at the top of a section
--
-- The sections are fixed here; pages come from UI/Pages/*.lua, which call
--   Window.AddPage{ section, key, title, order, build(frame), show(frame, args), soon }
-- A page marked `soon` is listed (so everybody sees what is coming) but not
-- clickable. Pages are built the first time they are shown.
--
-- Window.Show(section, page, args) opens a page; args go to its show().
--
-- First open: the guild rules; then what a member must fill in (spec, week,
-- raids of the next 7 days: Modules/MustDo.lua), and only then the rest
-- (Window.Gate). The window opens by itself on
-- that step at login (Window.AutoOpen, D64). Players outside any guild get
-- the Friend of the guild panel instead (UI/GuestView.lua).
----------------------------------------------------------------------
local _, ns = ...
local W, L = ns.Widgets, ns.L
local Window = ns:Module("Window", { deps = { "Players", "Economy", "Crafting" } })
ns.Window = Window

-- 1120 wide since D86: the page column (204 px) needs room; My availability
-- (24 hours x 26 px + labels) must still fit at the smallest size.
Window.WIDTH, Window.HEIGHT = 1120, 620
Window.SIDEBAR = 184     -- 160 px buttons + 12 px each side (W.NAV_W, Kawa 2026-12-14: slightly narrower)
Window.SEAL = 150        -- the full guild seal, top of the sidebar (Kawa 2026-12-14: about 10% smaller than 168)
Window.HEADER = 56
Window.NAV_STEP = 48     -- from one sidebar section button to the next (34 high + 14 apart)
Window.THREAD_GAP = W.COL_GAP - 4   -- page column offset: the menu card ends 4 px before the sidebar edge, so the gap is W.COL_GAP

-- The left menu (D87, Kawa 2026-12-14: 7 menus -> 3 for members).
-- Rule a player gets at first glance: Me = about you, Guild = with the guild.
-- core = always shown; the others can be hidden in My settings > Menus I use.
-- A menu with no page the player may open (Officers for members) is hidden.
-- compact = its page column shows icons only (its pages have columns of their own).
-- Old menus (PvE "raid", PvP, Crafting, Feathers "shop") are gone: their pages
-- moved (Window.MOVED) or are parked (def.parked, code kept).
Window.SECTIONS = {
    { key = "character", icon = "INV_Misc_Rune_01", title = "My hub", core = true },     -- opens on My agenda
    { key = "guild", icon = "INV_Shirt_GuildTabard_01", title = "Guild", core = true },     -- opens on News
    -- Friends of the guild only (0.29.0, Kawa 2026-12-16: same window as members,
    -- only the friend menus). UI/GuestView.lua fills it. Before Encyclopedia:
    -- a friend's first menu (Kawa 2026-12-17); members never see it.
    { key = "friend", icon = "INV_Misc_GroupNeedMore", title = "Friend of the guild", core = true },
    { key = "encyclopedia", icon = "INV_Misc_Book_09", title = "Encyclopedia" },
    { key = "officers", icon = "INV_Crown_01", title = "Officers", core = true },  -- officers only (pages hidden for others)
}
-- The menus a friend of the guild sees (Window.GuestOnly); members never see "friend".
Window.GUEST_SECTIONS = { friend = true, encyclopedia = true }

-- Pages that moved to another menu in 0.21.0 (D87): old ids still open them.
Window.MOVED = {
    ["raid/loot"] = "character/loot", ["shop/contribution"] = "character/contribution",
    ["shop/shop"] = "character/contribution",
    ["raid/masterloot"] = "guild/masterloot", ["raid/check"] = "guild/check",
    ["crafting/recipes"] = "guild/recipes", ["crafting/orders"] = "guild/orders",
    ["shop/donations"] = "guild/donations",
    ["character/passive"] = "character/economy",  -- My economy is back, rebuilt (D164)
    ["character/availability"] = "character/hub", -- 0.25.0: the week is the first card of My agenda
    ["pvp/kos"] = "guild/kos",                    -- 0.29.0: Kill on sight back, in Guild > People
}

-- The labelled groups of a page column, in order (D87, Kawa's idea): a page
-- with def.group sits under that gold label; no group = top, no label.
Window.GROUPS = { "Home", "People", "Raid leading", "Craft", "Notes & settings",
    -- Encyclopedia (Kawa 2026-12-17): four parts, in this order.
    "Changes & classes", "Dungeons & raids", "Quests & items" }

-- One game icon per page, for the page column (icon + word, docs/UI.md 6).
Window.PAGE_ICON = {
    ["guild/news"] = "INV_Misc_Note_01", ["guild/calendar"] = "INV_Misc_PocketWatch_01",
    ["guild/roster"] = "INV_Shirt_GuildTabard_01", ["guild/friends"] = "INV_Misc_GroupNeedMore",
    ["guild/teams"] = "INV_BannerPVP_01",
    ["guild/bank"] = "INV_Misc_Bag_10_Black", ["guild/farm"] = "Trade_Herbalism", ["guild/charter"] = "INV_Scroll_03",
    ["guild/banlist"] = "Spell_Holy_Silence", ["guild/recruit"] = "INV_Crown_01",
    ["guild/check"] = "Ability_Warrior_BattleShout", ["guild/briefing"] = "INV_Misc_Map_01", ["guild/masterloot"] = "INV_Misc_Bag_10_Black",
    ["guild/recipes"] = "Trade_BlackSmithing", ["guild/orders"] = "INV_Misc_Note_02", ["guild/market"] = "INV_Misc_Bag_10", ["guild/donations"] = "INV_Box_01",
    ["character/hub"] = "INV_Misc_Book_08", ["character/loot"] = "INV_Misc_Bag_09",
    ["character/mine"] = "INV_Misc_Head_Human_01",
    ["character/contribution"] = "INV_Misc_Gem_Pearl_04", ["character/economy"] = "INV_Misc_Coin_02",
    ["character/tax"] = "INV_Misc_Coin_01", ["officers/tax"] = "INV_Misc_Coin_01", ["officers/early"] = "INV_Misc_PocketWatch_02",
    ["character/notepad"] = "INV_Misc_Note_06",
    ["pvp/roster"] = "Ability_DualWield", ["pvp/kos"] = "Ability_Rogue_Ambush", ["guild/kos"] = "Ability_Rogue_Ambush",
    ["crafting/prices"] = "INV_Misc_Coin_04", ["shop/shop"] = "INV_Misc_Coin_01",
    ["encyclopedia/raids"] = "INV_Misc_Head_Dragon_Black", ["encyclopedia/dungeons"] = "INV_Misc_Key_13",
    ["encyclopedia/macros"] = "INV_Misc_Note_05", ["encyclopedia/spells"] = "INV_Misc_Book_11",
    ["encyclopedia/professions"] = "Trade_Engineering", ["encyclopedia/pets"] = "Ability_Hunter_BeastCall", ["encyclopedia/classquests"] = "Ability_Mount_Dreadsteed",
    ["encyclopedia/disenchant"] = "Spell_Holy_RemoveCurse", ["encyclopedia/camping"] = "Spell_Fire_Fire",
    ["encyclopedia/tier05"] = "INV_Chest_Plate06", ["encyclopedia/bags"] = "INV_Misc_Bag_08", ["encyclopedia/invasions"] = "Spell_Nature_Cyclone", ["encyclopedia/useful"] = "INV_Misc_PocketWatch_02",
    ["encyclopedia/changes"] = "INV_Scroll_05", ["encyclopedia/mechanics"] = "INV_Misc_Gear_01",
    ["officers/tools"] = "INV_Crown_01", ["officers/announce"] = "Spell_Holy_Resurrection", ["officers/access"] = "INV_Misc_Key_03",
    ["officers/inbox"] = "INV_Letter_15", ["officers/trials"] = "INV_Misc_PocketWatch_02", ["officers/usage"] = "INV_Misc_Spyglass_03",
    ["friend/events"] = "INV_Misc_PocketWatch_01", ["friend/post"] = "INV_Scroll_03", ["friend/recruit"] = "INV_Crown_01",
    ["friend/rules"] = "INV_Scroll_08", ["friend/connect"] = "INV_Misc_GroupNeedMore", ["friend/availability"] = "INV_Misc_PocketWatch_02",
    ["character/settings"] = "INV_Misc_Gear_01", ["character/feedback"] = "INV_Letter_15",
}
Window.PAGE_COL = 184 + Window.THREAD_GAP   -- the page column: a nav button (160) + 12 px each side, after the gap
Window.PAGE_COL_COMPACT = 64   -- icons only

-- A gold dot on a menu button or a page button: something waits for you there.
Window.DOTS = {
    character = function() return ns.Guild.InGuild() and not ns.Availability.Filled() end,
    ["character/hub"] = function() return ns.Guild.InGuild() and not ns.Availability.Filled() end,
    guild = function() return ns.Charter.MustSign() == false and ns.Guild.InGuild() and not ns.Charter.Accepted("g") end,
    ["guild/charter"] = function() return ns.Guild.InGuild() and not ns.Charter.Accepted("g") end,
    officers = function() return ns.Inbox.Unread() or ns.Trial.Waiting() > 0 end,          -- new idea or application (D87)
    friend = function() return ns.Guests.MustSign() end,          -- the friends' rules wait
    ["friend/rules"] = function() return ns.Guests.MustSign() end,
    ["officers/inbox"] = function() return ns.Inbox.Unread() end,
    ["officers/trials"] = function() return ns.Trial.Waiting() > 0 end,      -- a trial to decide (D137)
}
local function dotOn(key)
    local fn = Window.DOTS[key]
    if not fn then return false end
    local ok, on = pcall(fn)
    return ok and on == true
end
local function dot(b, on)
    if not b.dot then
        b.dot = b:CreateTexture(nil, "OVERLAY")
        b.dot:SetSize(8, 8)
        b.dot:SetPoint("RIGHT", -8, 0)
        b.dot:SetTexture(W.Rounded() and "Interface\\AddOns\\AngryOwlNest\\Media\\Round4.tga" or ns.Theme.WHITE)
        b.dot:SetVertexColor(ns.Theme.Color("goldBright"))
    end
    b.dot:SetShown(on)
end

local openSize            -- defined with Window.ToggleFull (the size at opening)
local pages = {}          -- [section] = { def, ... } sorted by order
local frame
local current = { section = nil, page = {} }   -- page[section] = last page key
local leaving                                   -- a page's "leave" call (set below)

-- Sidebar layout for a sidebar height: { seal, button height, step, main top y,
-- bottom y } (pure, tested). Order of give: the seal shrinks to SEAL_MIN, then
-- the gaps, then the buttons (down to 26 high).
Window.SEAL_MIN, Window.NAV_FOOT = 72, 28
-- The menu buttons sit in a black card with the thin gold line, 8 px inside it;
-- the space above the seal equals the space between the seal and that card
-- (Kawa 2026-12-14).
Window.SEAL_GAP, Window.NAV_CARD_PAD = 12, 8
function Window.NavLayout(height, nMain, nBottom)
    local n = nMain + nBottom
    local top, sealGap, cp = Window.SEAL_GAP, Window.SEAL_GAP, Window.NAV_CARD_PAD
    local bh, gap = W.NAV_H, W.NAV_GAP
    local function need(h, g) return n * h + (n - 1) * g + g end     -- one extra gap between the groups
    local free = height - Window.NAV_FOOT - top - sealGap - cp
    local seal = math.max(Window.SEAL_MIN, math.min(Window.SEAL, free - need(bh, gap)))
    local room = free - seal
    if room < need(bh, gap) then
        gap = math.max(4, math.floor((room - n * bh) / n))
        if room < need(bh, gap) then bh = math.max(26, math.floor((room - n * gap) / n)) end
    end
    local step = bh + gap
    local bottomY = Window.NAV_FOOT                    -- the last bottom button's lower edge
    local zoneTop = top + seal + sealGap               -- from the side's top: the card's top edge
    -- Anchored right under the seal: the buttons stay put when the window is
    -- resized (Kawa 2026-12-14: centred, they drifted and felt stiff).
    local mainY = zoneTop + cp
    return { seal = seal, bh = bh, step = step, mainY = mainY, bottomY = bottomY,
        cardTop = zoneTop, cardBottom = bottomY - cp,
        -- The card ends right after the last menu button (Kawa 2026-12-14), not at the window's bottom.
        cardH = nMain > 0 and (cp + (nMain - 1) * step + bh + cp) or 0 }
end

function Window.LayoutNav(f, height)
    height = height or (f.side and f.side:GetHeight())
    if not height or height <= 0 then height = Window.HEIGHT - 16 end
    -- Only the menus this player sees (officers only, hidden in Settings).
    local mains, bottoms = {}, {}
    for _, b in ipairs(f.navMain) do
        b:SetShown(Window.SectionShown(b.sectionKey))
        dot(b, dotOn(b.sectionKey))
        if b:IsShown() then mains[#mains + 1] = b end
    end
    for _, b in ipairs(f.navBottom) do
        b:SetShown(Window.SectionShown(b.sectionKey))
        if b:IsShown() then bottoms[#bottoms + 1] = b end
    end
    local L_ = Window.NavLayout(height, #mains, #bottoms)
    f.seal:SetSize(L_.seal, L_.seal)
    if f.navCard then
        f.navCard:ClearAllPoints()
        f.navCard:SetPoint("TOPLEFT", f.side, "TOPLEFT", 12 - Window.NAV_CARD_PAD, -L_.cardTop)
        f.navCard:SetPoint("TOPRIGHT", f.side, "TOPRIGHT", -(12 - Window.NAV_CARD_PAD), -L_.cardTop)
        if #bottoms > 0 then        -- a bottom group: the card reaches it
            f.navCard:SetPoint("BOTTOM", f.side, "BOTTOM", 0, L_.cardBottom)
        else
            f.navCard:SetHeight(L_.cardH)
        end
        f.navCard:SetShown(#mains > 0)
    end
    for i, b in ipairs(mains) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f.side, "TOPLEFT", 12, -(L_.mainY + (i - 1) * L_.step))
        b:SetPoint("RIGHT", f.side, "RIGHT", -12, 0)
        b:SetHeight(L_.bh)
    end
    for i, b in ipairs(bottoms) do   -- stacked upwards: Settings at the very bottom
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", f.side, "BOTTOMLEFT", 12, L_.bottomY + (i - 1) * L_.step)
        b:SetPoint("RIGHT", f.side, "RIGHT", -12, 0)
        b:SetHeight(L_.bh)
    end
    return L_
end

-- The left menu again, after Settings > Menus I use or a change of rank.
function Window.RefreshNav()
    if frame then Window.LayoutNav(frame) end
end

-- def.parked = true: the page is set aside (D87: PvP roster, Kill on sight,
-- Bank, Prices, Rewards); its code stays, one line brings it back.
-- def.inColumn = false: reachable (header button, links) but no column button.
-- def.group: the gold label it sits under (Window.GROUPS).
function Window.AddPage(def)
    assert(def.section and def.key and def.title, "AddPage needs section, key and title")
    if def.parked then return end
    pages[def.section] = pages[def.section] or {}
    local list = pages[def.section]
    list[#list + 1] = def
    table.sort(list, function(a, b) return (a.order or 99) < (b.order or 99) end)
end

function Window.Pages(section) return pages[section] or {} end

-- A page with visible = function() ... end shows its tab only when it
-- returns true (Kawa 2026-12-14: hidden, not greyed, e.g. Officer tools).
local function visible(def)
    -- Friends of the guild see only their menus; members never see theirs.
    local guest = Window.GuestOnly()
    if guest and not Window.GUEST_SECTIONS[def.section] then return false end
    if not guest and def.section == "friend" then return false end
    if not def.visible then return true end
    local ok, on = pcall(def.visible)
    return ok and on == true
end
Window.PageVisible = visible

local function firstOpen(section)
    for _, def in ipairs(pages[section] or {}) do
        if not def.soon and visible(def) then return def.key end
    end
end

-- A menu the player sees: it has a page they may open, and (unless core)
-- they did not hide it in Settings > Menus I use.
function Window.SectionShown(sectionKey)
    if not firstOpen(sectionKey) then return false end
    for _, s in ipairs(Window.SECTIONS) do
        if s.key == sectionKey and s.core then return true end
    end
    local hidden = ns.Store.Settings().hiddenMenus
    return not (type(hidden) == "table" and hidden[sectionKey])
end

-- The page column: one nav button per visible page, top-down, no gaps.
Window.GROUP_LABEL_H = 20
local function layoutColumn(sf, sectionKey)
    if not sf.col then return end
    local y, n = 10, 0
    local compact = sf.compact
    local lastGroup
    for _, lbl in pairs(sf.col.labels) do lbl:Hide() end
    for _, def in ipairs(pages[sectionKey] or {}) do
        local b = sf.col.buttons[def.key]
        local on = visible(def) and not def.soon and def.inColumn ~= false
        b:SetShown(on)
        if not compact then dot(b, dotOn(sectionKey .. "/" .. def.key)) end
        -- A gold label above the first shown page of each group (D87).
        if on and def.group ~= lastGroup then
            local lbl = def.group and not compact and sf.col.labels[def.group]
            if lbl then
                if n > 0 then y = y + 6 end
                lbl:ClearAllPoints()
                lbl:SetPoint("TOPLEFT", sf.col, "TOPLEFT", 14, -y)
                lbl:Show()
                y = y + Window.GROUP_LABEL_H
            end
            lastGroup = def.group
        end
        if on then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", sf.col, "TOPLEFT", compact and 4 or 12, -y)
            b:SetSize(compact and (Window.PAGE_COL_COMPACT - Window.THREAD_GAP - 8) or W.NAV_W, W.NAV_H)
            y, n = y + W.NAV_H + W.NAV_GAP, n + 1
        end
    end
    sf.col.panel:SetHeight(math.max(20, y))
    if sf.col.scroll then
        local sc = sf.col.scroll
        local maxS = math.max(0, y - (sc:GetHeight() or 0))
        if (sc:GetVerticalScroll() or 0) > maxS then sc:SetVerticalScroll(maxS) end
    end
    -- One page only, or a first-open step (rules, week): no column.
    local on = n > 1 and not Window.Gate()
    sf.col:SetShown(on)
    sf.body:ClearAllPoints()
    if on then sf.body:SetPoint("TOPLEFT", sf.col, "TOPRIGHT", 0, 0)
    else sf.body:SetPoint("TOPLEFT") end
    sf.body:SetPoint("BOTTOMRIGHT")
end

----------------------------------------------------------------------
-- Building
----------------------------------------------------------------------
-- Pages grow with the window up to PAGE_MAX wide, then stop, packed on the
-- left next to the page column (D86; centred before 0.19.0).
-- Every page also keeps a margin from the header and the sides (Kawa: content
-- was crammed against the top and left).
Window.PAGE_MAX = 1200
Window.PAGE_INSET = { x = W.COL_GAP, top = 14, bottom = 6 }   -- page column -> page: the column gap
local function fitPage(pf, body)
    local I = Window.PAGE_INSET
    local w = (body:GetWidth() or 0) - 2 * I.x
    pf:ClearAllPoints()
    if w <= Window.PAGE_MAX then
        pf:SetPoint("TOPLEFT", body, "TOPLEFT", I.x, -I.top)
        pf:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -I.x, I.bottom)
    else
        -- Wider than PAGE_MAX: the page stays packed against the page column
        -- (Kawa 2026-12-14: centred, a gap opened between the columns on a
        -- full-screen window); the spare room is on the right.
        pf:SetPoint("TOPLEFT", body, "TOPLEFT", I.x, -I.top)
        pf:SetPoint("BOTTOM", body, "BOTTOM", 0, I.bottom)
        pf:SetWidth(Window.PAGE_MAX)
    end
end

-- A menu's frame: the column of its pages on the left (cascading navigation,
-- step 2, D86: it replaces the tab bar), the page on the right.
local function buildSectionFrame(f, section)
    local sf = CreateFrame("Frame", nil, f.content)
    sf:SetAllPoints()
    sf:Hide()
    local list = pages[section.key] or {}
    sf.frames, sf.compact = {}, section.compact
    local body = CreateFrame("Frame", nil, sf)
    sf.body = body
    if #list > 1 then
        local col = CreateFrame("Frame", nil, sf)
        col:SetPoint("TOPLEFT", Window.THREAD_GAP, -8)
        col:SetPoint("BOTTOMLEFT", Window.THREAD_GAP, 8)
        col:SetWidth((section.compact and Window.PAGE_COL_COMPACT or Window.PAGE_COL) - Window.THREAD_GAP)
        -- The buttons scroll (mouse wheel) when the window is too short for them all
        -- (Kawa 2026-12-18: the Guild column ran out of the window at the bottom).
        local scroll = CreateFrame("ScrollFrame", nil, col)
        scroll:SetAllPoints()
        col.scroll = scroll
        col.panel = W.Panel(scroll, "surfaceSunken")
        col.panel:SetWidth(col:GetWidth())
        scroll:SetScrollChild(col.panel)
        local function maxScroll() return math.max(0, (col.panel:GetHeight() or 0) - (scroll:GetHeight() or 0)) end
        if scroll.EnableMouseWheel then scroll:EnableMouseWheel(true) end
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local y = (self:GetVerticalScroll() or 0) - delta * (W.NAV_H + W.NAV_GAP)
            self:SetVerticalScroll(math.max(0, math.min(maxScroll(), y)))
            if Window.Relink then Window.Relink() end
        end)
        scroll:SetScript("OnSizeChanged", function(self)
            if (self:GetVerticalScroll() or 0) > maxScroll() then self:SetVerticalScroll(maxScroll()) end
        end)
        col.buttons, col.labels = {}, {}
        for _, def in ipairs(list) do
            if def.group and not col.labels[def.group] then
                local lbl = W.Text(col.panel, "label", "gold")
                lbl:SetText(string.upper(L[def.group]))
                lbl:Hide()
                col.labels[def.group] = lbl
            end
            local b = W.Button(col.panel, section.compact and "" or L[def.title], "nav",
                function() Window.Show(section.key, def.key) end)
            b.key = def.key
            local ic = b:CreateTexture(nil, "ARTWORK")
            ic:SetSize(20, 20)
            ic:SetTexture("Interface\\Icons\\" .. (Window.PAGE_ICON[section.key .. "/" .. def.key] or "INV_Misc_QuestionMark"))
            ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            if section.compact then
                ic:SetPoint("CENTER")
                b.tooltip = L[def.title]
            else
                ic:SetPoint("LEFT", 8, 0)
                b.label:ClearAllPoints()
                b.label:SetPoint("LEFT", ic, "RIGHT", 8, 0)
                b.label:SetPoint("RIGHT", def.wip and -26 or -6, 0)
                b.label:SetJustifyH("LEFT")
            end
            -- Unfinished page (def.wip): the one Work in progress icon (docs/UI.md 8).
            if def.wip then
                b.wip = b:CreateTexture(nil, "ARTWORK")
                b.wip:SetSize(14, 14)
                b.wip:SetPoint(section.compact and "TOPRIGHT" or "RIGHT", section.compact and -2 or -8, section.compact and -2 or 0)
                b.wip:SetTexture(W.WIP_ICON)
                b.wip:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                b.tooltip = L[def.title] .. "\n" .. L["Work in progress"]
            end
            b.icon = ic
            col.buttons[def.key] = b
        end
        sf.col = col
    end
    body:SetPoint("TOPLEFT")
    body:SetPoint("BOTTOMRIGHT")
    body:SetScript("OnSizeChanged", function(self)
        for _, child in ipairs({ self:GetChildren() }) do fitPage(child, self) end
    end)
    layoutColumn(sf, section.key)
    return sf
end

-- The size the window opens at: a big command center, about 80 % of the
-- screen (D47), never below the designed size. Drag the corner to change it.
function Window.DefaultSize(scale)
    scale = scale or 1
    local sw = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 0
    local sh = UIParent and UIParent.GetHeight and UIParent:GetHeight() or 0
    local w = math.floor(math.min(2400, math.max(Window.WIDTH, sw * 0.88 / scale)))
    local h = math.floor(math.min(1500, math.max(Window.HEIGHT, sh * 0.82 / scale)))
    return w, h
end

-- The biggest the window can be at this scale: the whole screen, minus a margin.
local SCREEN_MARGIN = 8
function Window.ScreenSize(scale)
    scale = scale or 1
    local sw = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 0
    local sh = UIParent and UIParent.GetHeight and UIParent:GetHeight() or 0
    if sw <= 0 or sh <= 0 then return 2400, 1500 end
    return math.floor((sw - 2 * SCREEN_MARGIN) / scale), math.floor((sh - 2 * SCREEN_MARGIN) / scale)
end

-- Keep the window inside the screen, whatever the resolution, UI scale or
-- window scale (Kawa 2026-12-12: it opened bigger than the screen and the
-- corner grip was out of reach). Never bigger than the screen; never smaller
-- than the designed size unless the screen itself is smaller.
local function fit(f)
    local scale = f:GetScale() or 1
    local maxW, maxH = Window.ScreenSize(scale)
    local minW, minH = math.min(Window.WIDTH, maxW), math.min(Window.HEIGHT, maxH)
    if f.SetResizeBounds then
        f:SetResizeBounds(minW, minH, maxW, maxH)
    elseif f.SetMinResize then
        f:SetMinResize(minW, minH)
        f:SetMaxResize(maxW, maxH)
    end
    local w, h = f:GetWidth() or minW, f:GetHeight() or minH
    local nw = math.max(minW, math.min(maxW, w))
    local nh = math.max(minH, math.min(maxH, h))
    if nw ~= w or nh ~= h then
        f:SetSize(nw, nh)
        local st = ns.Store.Settings().window
        st.size = { math.floor(nw + 0.5), math.floor(nh + 0.5) }
    end
end
Window.Fit = function() if frame then fit(frame) end end

local function build()
    local f = CreateFrame("Frame", "AngryOwlNestWindow", UIParent)
    f:SetSize(Window.WIDTH, Window.HEIGHT)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        ns.Store.Settings().window.point = { point, rel, x, y }
    end)
    -- Black glass: rounded, a little see-through (Settings > Transparency).
    f.bg = W.Surface(f, "surface", "lg")
    W.Border(f, "goldDeep", "lg")
    local s = ns.Store.Settings().window
    f.bg:SetAlpha(s.alpha or 0.9)
    f:SetScale(s.scale or 1)
    -- Resizable from the bottom-right corner (no other add-on needed). Never
    -- smaller than the designed size: pages are laid out for it; bigger shows
    -- more rows. Smaller: Settings > Window size (scale).
    f:SetResizable(true)
    if type(s.size) == "table" and tonumber(s.size[1]) and tonumber(s.size[2]) then
        f:SetSize(s.size[1], s.size[2])
    else
        f:SetSize(Window.DefaultSize(s.scale))
    end
    fit(f)
    if type(s.point) == "table" and s.point[1] then
        f:SetPoint(s.point[1], UIParent, s.point[2] or s.point[1], s.point[3] or 0, s.point[4] or 0)
    else
        f:SetPoint("CENTER")
    end
    table.insert(UISpecialFrames, "AngryOwlNestWindow")   -- Escape closes it

    -- Sidebar: a darker rounded card, full height, the seal on top.
    local side = CreateFrame("Frame", nil, f)
    side:SetPoint("TOPLEFT", 8, -8)
    side:SetPoint("BOTTOMLEFT", 8, 8)
    side:SetWidth(Window.SIDEBAR)
    local sideBg = W.Surface(side, "surfaceSunken", "lg")
    sideBg:SetAlpha(0.75)
    local seal = side:CreateTexture(nil, "ARTWORK")
    seal:SetSize(Window.SEAL, Window.SEAL)
    seal:SetPoint("TOP", 0, -Window.SEAL_GAP)
    seal:SetTexture(ns.Brand.seal)
    f.seal, f.side = seal, side
    -- The menu buttons' card (black glass, thin gold line), behind the buttons.
    local navCard = W.Card(side)
    if navCard.SetFrameLevel and side.GetFrameLevel then navCard:SetFrameLevel(side:GetFrameLevel() or 1) end
    f.navCard = navCard
    local foot = W.Text(side, "label", "inkMuted", "CENTER")
    foot:SetPoint("BOTTOM", 0, 9)
    f.foot = foot

    -- Header, right of the sidebar: title, guild line, close.
    local header = CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT", side, "TOPRIGHT", 0, 0)
    header:SetPoint("TOPRIGHT", -8, -8)
    header:SetHeight(Window.HEADER)
    local rule = W.Rule(header, "goldDeep")
    rule:SetPoint("BOTTOMLEFT", 16, 0)
    rule:SetPoint("BOTTOMRIGHT", -8, 0)
    local title = W.Text(header, "display", "gold")
    title:SetPoint("TOPLEFT", 18, -6)
    title:SetText(ns.Brand.title)
    local sub = W.Text(header, "small", "inkMuted")
    sub:SetPoint("BOTTOMLEFT", 18, 9)
    f.sub = sub
    local close = W.Button(header, "X", "ghost", function() f:Hide() end)
    close:SetSize(26, 26)
    close:SetPoint("RIGHT", -6, 0)
    -- Full screen and back (Kawa 2026-12-12).
    local full = W.Button(header, "", "ghost", function() Window.ToggleFull() end)
    full:SetSize(26, 26)
    full:SetPoint("RIGHT", close, "LEFT", -6, 0)
    full.tooltip = L["Full screen, or back to the size you had"]
    local fic = full:CreateTexture(nil, "ARTWORK")
    fic:SetSize(14, 14)
    fic:SetPoint("CENTER")
    fic:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    full.label:SetText("")
    f.fullButton = full
    -- The game's question mark: the add-on tips (Kawa 2026-12-13, replaces Guild > Welcome).
    local help = W.Button(header, "", "ghost", function() if ns.Welcome then ns.Welcome.Toggle() end end)
    help:SetSize(26, 26)
    help:SetPoint("RIGHT", full, "LEFT", -6, 0)
    help.tooltip = L["Tips: how the addon works"]
    local hic = help:CreateTexture(nil, "ARTWORK")
    hic:SetSize(18, 18)
    hic:SetPoint("CENTER")
    hic:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    hic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    help.label:SetText("")
    f.helpButton = help
    -- Settings (Kawa 2026-12-14: a gear here; the pages live in User).
    local gear = W.Button(header, "", "ghost", function() Window.Show("character", "settings") end)
    gear:SetSize(26, 26)
    gear:SetPoint("RIGHT", help, "LEFT", -6, 0)
    gear.tooltip = L["Settings"]
    local gic = gear:CreateTexture(nil, "ARTWORK")
    gic:SetSize(18, 18)
    gic:SetPoint("CENTER")
    gic:SetTexture("Interface\\Icons\\INV_Misc_Gear_01")
    gic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    gear.label:SetText("")
    f.gearButton = gear
    -- Ideas and problems go to the officers (User > Feedback).
    local idea = W.Button(header, L["Feedback"], "ghost", function() Window.Show("character", "feedback") end)
    idea:SetSize(96, 26)
    idea:SetPoint("RIGHT", gear, "LEFT", -8, 0)
    idea.tooltip = L["An idea or a problem with the addon? Tell the officers."]
    f.ideaButton = idea
    -- The guild's Discord links, on every page (Kawa 2026-12-31, D160). Placed by RefreshHeader.
    f.discord = W.DiscordLinks(header)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(false)

    local content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 0)
    content:SetPoint("BOTTOMRIGHT", -8, 8)
    f.content = content

    f.nav, f.sections = {}, {}
    -- Every sidebar button has the same size and the same left and right
    -- margins, all centred in the column (Kawa 2026-12-13). The layout runs
    -- on every resize: the seal shrinks first, then the gaps and buttons, so
    -- nothing overlaps at the smallest window. Main sections sit in the
    -- middle of the space between the seal and the bottom group (Banlist,
    -- Settings) when there is room.
    local mains, bottoms = {}, {}
    for _, section in ipairs(Window.SECTIONS) do
        local b = W.Button(side, L[section.title], "nav", function() Window.Show(section.key) end)
        b:SetPoint("LEFT", side, "LEFT", 12, 0)
        b:SetPoint("RIGHT", side, "RIGHT", -12, 0)
        if section.bottom then bottoms[#bottoms + 1] = b else mains[#mains + 1] = b end
        if section.icon then       -- a small game icon on the left (Kawa 2026-12-11)
            local ic = b:CreateTexture(nil, "ARTWORK")
            ic:SetSize(20, 20)
            ic:SetPoint("LEFT", 10, 0)
            ic:SetTexture("Interface\\Icons\\" .. section.icon)
            ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            b.icon = ic
        end
        b.sectionKey = section.key
        f.nav[section.key] = b
        f.sections[section.key] = buildSectionFrame(f, section)
    end
    f.navMain, f.navBottom = mains, bottoms
    -- From the picked menu to the picked page; on its own layer, over the panels.
    local threadLayer = CreateFrame("Frame", nil, f)
    threadLayer:SetAllPoints()
    threadLayer:SetFrameLevel((f:GetFrameLevel() or 1) + 15)
    f.thread = W.GoldThread(threadLayer)
    f.pageThread = W.GoldThread(threadLayer)   -- page column -> the page's own first column
    side:SetScript("OnSizeChanged", function() Window.LayoutNav(f) end)
    Window.LayoutNav(f, side:GetHeight())
    -- The resize grip, bottom-right. Double-click: back to the normal size.
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -4, 4)
    grip:SetFrameLevel((f:GetFrameLevel() or 1) + 20)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    local function save()
        local point, _, rel, px, py = f:GetPoint()
        local st = ns.Store.Settings().window
        st.point = { point, rel, px, py }
        local w, h = f:GetWidth(), f:GetHeight()
        if w and h then st.size = { math.floor(w + 0.5), math.floor(h + 0.5) } end
    end
    grip:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then f:StartSizing("BOTTOMRIGHT") end end)
    grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        save()
        Window.Redraw()
    end)
    grip:SetScript("OnDoubleClick", function()
        ns.Store.Settings().window.full = nil
        f:SetSize(Window.DefaultSize(ns.Store.Settings().window.scale))
        fit(f)
        save()
        Window.Redraw()
    end)
    f.grip = grip
    f.built = {}            -- ["section/page"] = page frame
    f:Hide()
    f:SetScript("OnShow", function()
        fit(f)
        Window.RefreshHeader()
        -- Unread guild news covers the panel (D56), but never the first-open steps (D64).
        -- Then the crafting orders I can make (D126): one cover after the other.
        if ns.NewsView and not Window.Gate() and not Window.GuestOnly() and not ns.NewsView.Check(f) then
            ns.OrdersView.Check(f)
        end
        -- Out of date: the warning each time the add-on opens (Kawa 2026-12-17).
        if ns.Players and ns.Players.NewerVersion() then Window.ShowOutdated() end
        ns.Bus.Emit("Window.Toggled")
    end)
    f:SetScript("OnHide", function()
        ns.Bus.Emit("Window.Toggled")
        if current.section then leaving(nil, current.section .. "/" .. (current.page[current.section] or "")) end
    end)
    return f
end

function Window.RefreshHeader()
    if not frame then return end
    -- A friend of the guild: whose friend, and the connection; no member tools.
    local guest = Window.GuestOnly()
    for _, b in ipairs({ frame.ideaButton, frame.gearButton, frame.helpButton }) do if b then b:SetShown(not guest) end end
    -- The Discord links, left of the buttons; the guild line ends before them.
    local d, buttons = frame.discord, guest and frame.fullButton or frame.ideaButton
    d:ClearAllPoints()
    d:SetPoint("RIGHT", buttons, "LEFT", -14, 0)
    if guest then                                   -- a friend only ever has the friends' link
        d:Fill({ { label = L["Guild Discord"], url = ns.Guests.State().dc } })
    else
        d:Fill({ { label = L["Discord, members"], url = ns.Rules.Discord(),
                tip = L["The guild's Discord, for members only. Don't share this link outside the guild."] },
            { label = L["Discord, friends"], url = ns.Rules.Discord(true),
                tip = L["To invite a friend of the guild to the Discord, give them this link."] } })
    end
    frame.sub:SetPoint("RIGHT", d:IsShown() and d or buttons, "LEFT", -14, 0)
    if guest then
        local gs = ns.Guests.State()
        local status = ns.GuestView and ns.GuestView.Status and ns.GuestView.Status() or ""
        frame.sub:SetText((gs.guild and string.format(L["Friend of %s"], gs.guild) or L["Friend of the guild"])
            .. (status ~= "" and ("  -  " .. status) or ""))
        frame.foot:SetText(string.format("v%s", ns.VERSION))
        return
    end
    local g = ns.Guild.Name()
    local players = 0
    for _ in pairs(ns.Players.All()) do players = players + 1 end
    frame.sub:SetText(g and string.format(L["%s  -  %d members, %d players"], g, ns.Guild.Count(), players)
        or L["Not in a guild"])
    local stats = ns.Protocol.Stats()
    frame.foot:SetText(string.format("v%s  -  %s", ns.VERSION,
        ns.Transport.readOnly and L["read only"] or string.format(L["%d messages"], stats.accepted)))
end

local function findPage(section, key)
    for _, def in ipairs(pages[section] or {}) do
        if def.key == key then return def end
    end
end

local function run(def, what, pf, args)
    local fn = def[what]
    if not fn then return end
    local ok, err = pcall(fn, pf, args)
    if not ok then ns.Log("error", "page %s/%s %s: %s", def.section, def.key, what, tostring(err)) end
end

-- The step a member must finish before using the add-on, as section, page;
-- nil when there is none. 1. accept the guild rules, once. 2. spec, usual week
-- and an answer to the raids of the next 7 days (Kawa 2027-01-02, D166), never
-- in combat, in an instance or in a raid group.
function Window.Gate()
    if Window.GuestOnly() then
        -- A friend of the guild: the friends' rules first (D67), once a member sent them.
        if ns.Guests and ns.Guests.MustSign() and not ns.Guests.Revoked() then return "friend", "rules" end
        return nil
    end
    if ns.Charter and ns.Charter.MustSign() then return "guild", "charter" end
    if ns.MustDo and ns.MustDo.Locked() then return "character", "mustdo" end
    return nil
end


-- Only the Friend of the guild panel (events, sign-up lists, guides,
-- recruitment) for anyone who is not in our guild (Brand.guild): guildless
-- players and players of any other guild alike (Kawa 2026-12-15: the add-on
-- is ours; another guild can never use it for itself).
function Window.GuestOnly()
    if not (IsInGuild and IsInGuild()) then return true end
    local name = GetGuildInfo and GetGuildInfo("player")
    if type(name) ~= "string" or not ns.Util.Readable(name) then return false end   -- not known yet
    return not ns.Guild.IsHome(name)
end

-- Access revoked by the officers (D84): a small notice instead of the window.
local revokedFrame
function Window.ShowRevoked()
    if frame and frame:IsShown() then frame:Hide() end
    if not revokedFrame then
        local f = CreateFrame("Frame", "AngryOwlNestRevoked", UIParent)
        f:SetSize(440, 150)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(true)
        W.Box(f, "surface", "goldDeep", "lg")
        table.insert(UISpecialFrames, "AngryOwlNestRevoked")
        local t = W.Text(f, "title", "gold")
        t:SetPoint("TOP", 0, -18)
        t:SetText(L["Access removed"])
        local b = W.Text(f, "body", "ink", "CENTER")
        b:SetPoint("TOPLEFT", 20, -52)
        b:SetPoint("TOPRIGHT", -20, -52)
        b:SetWordWrap(true)
        b:SetText(L["The officers removed your access to the guild's addon. Talk to an officer if you think it is a mistake."])
        local close = W.Button(f, L["Close"], "ghost", function() f:Hide() end)
        close:SetSize(120, 26)
        close:SetPoint("BOTTOM", 0, 14)
        revokedFrame = f
    end
    revokedFrame:Show()
end
-- Out of date (Kawa 2026-12-17): a big window, at login and each time the
-- add-on opens, until the player updates (Players.NewerVersion).
local outdatedFrame
function Window.ShowOutdated(v)
    v = v or (ns.Players and ns.Players.NewerVersion())
    if not v then return end
    if not outdatedFrame then
        local f = CreateFrame("Frame", "AngryOwlNestOutdated", UIParent)
        f:SetSize(520, 230)
        f:SetPoint("CENTER", 0, 80)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:EnableMouse(true)
        W.Box(f, "surface", "gold", "lg")
        table.insert(UISpecialFrames, "AngryOwlNestOutdated")
        local icon = f:CreateTexture(nil, "ARTWORK")
        icon:SetSize(40, 40)
        icon:SetPoint("TOPLEFT", 20, -18)
        icon:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
        local t = W.Text(f, "title", "gold")
        t:SetPoint("LEFT", icon, "RIGHT", 12, 0)
        t:SetText(L["Be careful: your addon is out of date"])
        f.body = W.Text(f, "body", "ink")
        f.body:SetPoint("TOPLEFT", 20, -72)
        f.body:SetPoint("TOPRIGHT", -20, -72)
        f.body:SetJustifyH("LEFT")
        f.body:SetWordWrap(true)
        local close = W.Button(f, L["OK, I will update"], "primary", function() f:Hide() end)
        close:SetSize(180, 30)
        close:SetPoint("BOTTOM", 0, 16)
        outdatedFrame = f
    end
    outdatedFrame.body:SetText(string.format(L["The guild uses version %s, you have %s. Things may not work with the others "
        .. "(events, sign-ups, reserves).\n\n1. Open the CurseForge app, find Angry Owl Nest and click Update.\n"
        .. "2. Back in the game, type /reload (or log out and in)."], ns.Theme.Hex("success", v), ns.Theme.Hex("danger", tostring(ns.VERSION))))
    outdatedFrame:Show()
end

local function revokedNow() return ns.Rules and ns.Rules.MeRevoked and ns.Rules.MeRevoked() end

-- After a first-open step: the next one, or the welcome tips once.
function Window.Next()
    local gs, gp = Window.Gate()
    if gs then Window.Show(gs, gp)
    elseif ns.Welcome and ns.Welcome.Due() then
        Window.Show("character", "hub")
        ns.Welcome.Show()                    -- the tips, once
    else
        Window.Show("character", "hub")      -- User > My agenda (Kawa 2026-12-14)
    end
end

-- A section's landing page, when it is not its first tab (Kawa 2026-12-11:
-- the guild news is what people see first when they open the add-on).
-- Where a section opens (a page key, or a function giving one).
local LANDING = {
    guild = "news",                -- the guild news
    -- A friend not connected yet: the Connection page; then the events.
    friend = function() return ns.Guests and #ns.Guests.State().contacts == 0 and "connect" or "events" end,
    character = "hub",             -- My agenda: what is for me (Kawa 2026-12-14, was Guild > Home)
}
local function landing(sectionKey)
    local l = LANDING[sectionKey]
    if type(l) == "function" then l = l() end
    return l and findPage(sectionKey, l) and l or nil
end

-- Where the window opens: My agenda for members, the friend's events for friends.
function Window.HomePage()
    if Window.GuestOnly() then return "friend", nil, nil end
    return "character", "hub", nil
end

-- Open a section, at `pageKey` (default: the last one shown there, else its
-- landing page, else the first available), passing `args` to the page.
function Window.Show(sectionKey, pageKey, args)
    local guest = Window.GuestOnly()
    -- A friend of the guild: their menus only (the guild's pages say nothing to them).
    if guest and not Window.GUEST_SECTIONS[tostring(sectionKey)] then sectionKey, pageKey, args = "friend", nil, nil end
    if not guest and revokedNow() then Window.ShowRevoked(); return end
    local moved = pageKey and Window.MOVED[tostring(sectionKey) .. "/" .. pageKey]
    if moved then sectionKey, pageKey = moved:match("^(.-)/(.+)$") end
    -- Every other page waits for the step, the step's own section included
    -- (a click on Guild must not land on the news while the rules wait).
    local gs, gp = Window.Gate()
    if gs and (sectionKey ~= gs or pageKey ~= gp) then
        sectionKey, pageKey, args = gs, gp, nil
    end
    if not frame then frame = build() end
    -- A menu with nothing for this player (Officers for a member, a parked
    -- page): My agenda instead.
    if not firstOpen(sectionKey) then sectionKey, pageKey, args = Window.HomePage() end
    if not firstOpen(sectionKey) then return end
    if ns.Welcome then ns.Welcome.Hide() end     -- the tips close when a page is picked
    local sf = frame.sections[sectionKey]
    if not sf then return end
    pageKey = pageKey or current.page[sectionKey]
        or landing(sectionKey)
        or firstOpen(sectionKey)
    local def = pageKey and findPage(sectionKey, pageKey)
    if def and not visible(def) then
        pageKey = firstOpen(sectionKey)
        def = pageKey and findPage(sectionKey, pageKey)
    end
    if not def or def.soon then return end
    Window.LayoutNav(frame)
    layoutColumn(sf, sectionKey)

    for key, other in pairs(frame.sections) do other:SetShown(key == sectionKey) end
    for key, b in pairs(frame.nav) do b:SetSelected(key == sectionKey) end
    if sf.col then
        for key, b in pairs(sf.col.buttons) do b:SetSelected(key == pageKey) end
    end
    frame.thread:Link(frame.nav[sectionKey], sf.col and sf.col:IsShown() and sf.col.buttons[pageKey] or nil)
    local id = sectionKey .. "/" .. pageKey
    leaving(id)
    for k, pf in pairs(frame.built) do
        if k:find("^" .. sectionKey .. "/") then pf:SetShown(k == id) end
    end
    local pf = frame.built[id]
    if not pf then
        pf = CreateFrame("Frame", nil, sf.body)
        fitPage(pf, sf.body)
        frame.built[id] = pf
        run(def, "build", pf)
    end
    pf:Show()
    frame.pageThread:Link(nil, nil)          -- the page links its own first column again (LinkPage)
    if ns.Usage and Window.Current() ~= id then ns.Usage.Count(id) end
    current.section, current.page[sectionKey] = sectionKey, pageKey
    run(def, "show", pf, args)
    if not frame:IsShown() then openSize(frame) end
    frame:Show()
end

function Window.Toggle()
    if frame and frame:IsShown() then
        frame:Hide()
        return
    end
    if Window.GuestOnly() then
        if current.section == "encyclopedia" then Window.Show("encyclopedia")
        elseif ns.GuestView then ns.GuestView.Show(Window.Gate() and "rules" or nil) end
        return
    end
    if revokedNow() then Window.ShowRevoked(); return end
    if ns.Usage then ns.Usage.Count() end       -- one more opening (D48)
    local gs, gp = Window.Gate()
    if gs then
        Window.Show(gs, gp)                  -- the rules, then the week, until done
    elseif ns.Welcome and ns.Welcome.Due() then
        Window.Show("character", "hub")      -- then the tips, once
        ns.Welcome.Show()
    else
        if current.section then Window.Show(current.section) else Window.Show("character", "hub") end
    end
end

-- At login (D64, Kawa 2026-12-12): a member who has not accepted the guild
-- rules, or not saved the week, finds the window open on that step. Once per
-- step and session (closing it is allowed; every page stays locked anyway),
-- never in combat, never for players outside a guild.
Window.LOGIN_DELAY = 6          -- seconds after login: the guild roster has arrived
local autoOpened = {}
local loginOver = false         -- 3 minutes after login
function Window.AutoOpen()
    if Window.GuestOnly() then return false end
    local gs, gp = Window.Gate()
    if not gs then return false end
    local step = gs .. "/" .. gp
    -- Later in the session a raid comes due: a warning and the small card, never a window in the player's face.
    if gp == "mustdo" and loginOver then return false end
    if autoOpened[step] then return false end
    if Window.Current() == step then autoOpened[step] = true; return false end
    autoOpened[step] = true
    ns.OutOfCombat(function()
        if Window.Gate() then Window.Show(Window.Gate()) end
    end)
    return true
end

function Window._ResetAutoOpen(over) autoOpened, loginOver = {}, over == true end   -- tests

local function autoOpenSoon() ns.Coalesce("window.autoopen", 1, Window.AutoOpen) end

-- The area under the header (for panels over the page, such as the tips).
function Window.Content()
    if not frame then frame = build() end
    return frame.content
end

-- "section/page" of what is on screen, or nil.
-- The page being left gets its "leave" call (a gentle reminder, never a block).
leaving = function(nextId, cur)
    cur = cur or Window.Current()
    if not cur or cur == nextId then return end
    local sec, key = cur:match("^([^/]+)/(.*)$")
    local def = sec and findPage(sec, key)
    if def then run(def, "leave", frame.built[cur]) end
end

-- A page's first column (W.IconColumn) and its picked button: the gold thread
-- runs on from the picked page button (or the menu button when the section has
-- a single page) to it, so the whole picked path stays linked (docs/UI.md 4).
function Window.LinkPage(col, picked)
    if not (frame and col and current.section) then return end
    local id = current.section .. "/" .. (current.page[current.section] or "")
    local pf = frame.built[id]
    local p = col
    while p and p ~= pf do p = p.GetParent and p:GetParent() or nil end
    if not p then return end                 -- not the page on screen
    local sf = frame.sections[current.section]
    local from = sf and sf.col and sf.col:IsShown() and sf.col.buttons[current.page[current.section]]
        or frame.nav[current.section]
    frame.pageThread:Link(from, picked)
end

function Window.Current()
    if not (frame and frame:IsShown() and current.section) then return nil end
    return current.section .. "/" .. (current.page[current.section] or "")
end

-- The frame of the page on screen (for overlays such as the copy window).
function Window.CurrentFrame()
    local cur = Window.Current()
    return cur and frame.built[cur] or frame
end

-- Background transparency (Settings), applied live.
-- Settings > Window size: the whole window bigger or smaller (80 to 130 %).
function Window.SetScale(v)
    ns.Store.Settings().window.scale = v
    if frame then
        frame:SetScale(v)
        fit(frame)
        Window.Redraw()
    end
end

-- Full screen (the screen minus a small margin), or back to the size and
-- place the window had before.
function Window.ToggleFull()
    if not frame then return end
    local st = ns.Store.Settings().window
    if st.full then
        local b = st.full
        st.full = nil
        frame:ClearAllPoints()
        frame:SetSize(b.size[1], b.size[2])
        if b.point and b.point[1] then
            frame:SetPoint(b.point[1], UIParent, b.point[2] or b.point[1], b.point[3] or 0, b.point[4] or 0)
        else
            frame:SetPoint("CENTER")
        end
    else
        local point, _, rel, x, y = frame:GetPoint()
        st.full = { size = { math.floor(frame:GetWidth() + 0.5), math.floor(frame:GetHeight() + 0.5) },
            point = { point, rel, x, y } }
        frame:ClearAllPoints()
        frame:SetSize(Window.ScreenSize(frame:GetScale() or 1))
        frame:SetPoint("CENTER")
    end
    fit(frame)
    local point, _, rel, x, y = frame:GetPoint()
    st.point = { point, rel, x, y }
    st.size = { math.floor(frame:GetWidth() + 0.5), math.floor(frame:GetHeight() + 0.5) }
    Window.Redraw()
end

-- The size the window opens at (My settings, Kawa 2026-12-16): the last size
-- used (default), the smallest, or the largest (the whole screen, centred).
Window.OPEN_SIZES = { "last", "min", "max" }
openSize = function(f)
    local st = ns.Store.Settings().window
    if st.open == "min" then
        f:SetSize(Window.WIDTH, Window.HEIGHT)
    elseif st.open == "max" then
        f:ClearAllPoints()
        f:SetSize(Window.ScreenSize(f:GetScale() or 1))
        f:SetPoint("CENTER")
    else
        return
    end
    fit(f)
end
Window._OpenSize = function() if frame then openSize(frame) end end

-- /nest reset: normal scale, default size, centred (when the window is lost).
function Window.Reset()
    local st = ns.Store.Settings().window
    st.scale, st.size, st.point, st.full = 1, nil, nil, nil
    if frame then
        frame:SetScale(1)
        frame:ClearAllPoints()
        frame:SetSize(Window.DefaultSize(1))
        frame:SetPoint("CENTER")
        fit(frame)
        Window.Redraw()
    end
end

function Window.SetAlpha(a)
    ns.Store.Settings().window.alpha = a
    if frame and frame.bg then frame.bg:SetAlpha(a) end
end

function Window.Redraw()
    ns.Coalesce("window.redraw", 0.5, function()
        local cur = Window.Current()
        if not cur then return end
        Window.RefreshHeader()
        local section, key = cur:match("^([^/]+)/(.*)$")
        Window.LayoutNav(frame)                      -- the gold dots follow what is done
        if frame.sections[section] then layoutColumn(frame.sections[section], section) end
        local def = findPage(section, key)
        Window.redrawing = true                      -- same page again: long texts stay where they were scrolled
        if def then run(def, "show", frame.built[cur]) end
        Window.redrawing = nil
    end)
end

function Window:OnEnable()
    ns.Bus.On("Players.Changed", Window.Redraw)
    ns.Bus.On("Replica.Changed", Window.Redraw)
    ns.Bus.On("Rules.Changed", Window.RefreshHeader)
    ns.Bus.On("Guests.Changed", Window.RefreshHeader)
    ns.Bus.On("Guild.Changed", Window.RefreshHeader)   -- left the guild: the members' link goes at once
    ns.Bus.On("Economy.PricesChanged", Window.Redraw)
    -- A new resolution or UI scale: keep the window inside the screen.
    local function refit() if frame then fit(frame); Window.Redraw() end end
    ns.Bus.On("DISPLAY_SIZE_CHANGED", refit)
    ns.Bus.On("UI_SCALE_CHANGED", refit)
    ns.Bus.On("Professions.Updated", Window.Redraw)
    -- First-open steps (D64): open on them after login, and when they come
    -- back (the officers changed the rules, the guild became known later).
    ns.After(180, function() loginOver = true end)
    ns.After(Window.LOGIN_DELAY, function()
        Window.AutoOpen()
        ns.Bus.On("Guild.Changed", autoOpenSoon)
        ns.Bus.On("Charter.Changed", autoOpenSoon)
    end)
end

-- Revoked while the window is open: close it and show the notice (D84).
ns.Bus.On("Replica.Changed", function(_, kind)
    if (kind == "rules" or kind == "ban" or kind == "banmod") and frame and frame:IsShown() and revokedNow() then
        Window.ShowRevoked()
    end
end)

-- The gold thread again, after the page column scrolled (its picked button moved).
function Window.Relink()
    if not (frame and frame:IsShown() and current.section) then return end
    local sf = frame.sections[current.section]
    local b = sf and sf.col and sf.col:IsShown() and sf.col.buttons[current.page[current.section] or ""] or nil
    if b and sf.col.scroll then
        -- A button scrolled out of view: the thread stops at the menu button.
        local top, sTop, sBot = b:GetTop(), sf.col.scroll:GetTop(), sf.col.scroll:GetBottom()
        if top and sTop and sBot and (top > sTop + 1 or b:GetBottom() < sBot - 1) then b = nil end
    end
    frame.thread:Link(frame.nav[current.section], b)
end
