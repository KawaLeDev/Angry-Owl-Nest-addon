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
-- First open (Kawa, 2026-12-11): the guild rules, then the availability
-- week, and only then the rest (Window.Gate). The window opens by itself on
-- that step at login (Window.AutoOpen, D64). Players outside any guild get
-- the Friend of the guild panel instead (UI/GuestView.lua).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local Window = ns:Module("Window", { deps = { "Players", "Economy", "Crafting" } })
ns.Window = Window

Window.WIDTH, Window.HEIGHT = 980, 620
Window.SIDEBAR = 196
Window.SEAL = 168        -- the full guild seal, top of the sidebar
Window.HEADER = 56
Window.NAV_STEP = 48     -- from one sidebar section button to the next (34 high + 14 apart)

Window.SECTIONS = {
    { key = "guild", icon = "INV_Shirt_GuildTabard_01", title = "Guild" },          -- first, and what the window opens on (the news)
    { key = "character", icon = "INV_Misc_Head_Human_01", title = "User" },        -- what is yours: availability, characters, schedule
    { key = "crafting", icon = "Trade_BlackSmithing", title = "Crafting" },
    { key = "raid", icon = "INV_Misc_Head_Dragon_01", title = "PvE" },  -- was "Raid" (Kawa 2026-12-14); key kept
    { key = "pvp", icon = "Ability_DualWield", title = "PvP" },
    { key = "encyclopedia", icon = "INV_Misc_Book_09", title = "Encyclopedia" },  -- spells, macros, hunter pets, guides (D54)
    { key = "shop", icon = "INV_Misc_Coin_01", title = "Shop" },             -- the points chain: shop, contribution, donations (farm is under crafting)
    { key = "officers", icon = "INV_Crown_01", title = "Officers" },  -- officers: their tools; members: officer recruitment (Kawa 2026-12-13)
    -- Bottom group, stacked upwards: Settings at the very bottom, Banlist above it.
    { key = "settings", icon = "INV_Misc_Gear_01", title = "Settings", bottom = true },
    { key = "banlist", icon = "Spell_Holy_Silence", title = "Banlist", bottom = true },
}

local pages = {}          -- [section] = { def, ... } sorted by order
local frame
local current = { section = nil, page = {} }   -- page[section] = last page key

-- Sidebar layout for a sidebar height: { seal, button height, step, main top y,
-- bottom y } (pure, tested). Order of give: the seal shrinks to SEAL_MIN, then
-- the gaps, then the buttons (down to 26 high).
Window.SEAL_MIN, Window.NAV_FOOT = 72, 28
function Window.NavLayout(height, nMain, nBottom)
    local n = nMain + nBottom
    local top, sealGap = 10, 8
    local bh, gap = 34, 10
    local function need(h, g) return n * h + (n - 1) * g + g end     -- one extra gap between the groups
    local free = height - Window.NAV_FOOT - top - sealGap
    local seal = math.max(Window.SEAL_MIN, math.min(Window.SEAL, free - need(bh, gap)))
    local room = free - seal
    if room < need(bh, gap) then
        gap = math.max(4, math.floor((room - n * bh) / n))
        if room < need(bh, gap) then bh = math.max(26, math.floor((room - n * gap) / n)) end
    end
    local step = bh + gap
    local bottomY = Window.NAV_FOOT                    -- the last bottom button's lower edge
    local bottomTop = bottomY + nBottom * bh + (nBottom - 1) * gap   -- from the side's bottom
    local mainH = nMain * bh + (nMain - 1) * gap
    local zoneTop = top + seal + sealGap               -- from the side's top
    local zoneH = height - zoneTop - bottomTop
    local mainY = zoneTop + math.max(0, math.floor((zoneH - mainH) / 2))
    if zoneH - mainH < 2 * gap then mainY = zoneTop end
    return { seal = seal, bh = bh, step = step, mainY = mainY, bottomY = bottomY }
end

function Window.LayoutNav(f, height)
    height = height or (f.side and f.side:GetHeight())
    if not height or height <= 0 then height = Window.HEIGHT - 16 end
    local L_ = Window.NavLayout(height, #f.navMain, #f.navBottom)
    f.seal:SetSize(L_.seal, L_.seal)
    for i, b in ipairs(f.navMain) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f.side, "TOPLEFT", 12, -(L_.mainY + (i - 1) * L_.step))
        b:SetPoint("RIGHT", f.side, "RIGHT", -12, 0)
        b:SetHeight(L_.bh)
    end
    for i, b in ipairs(f.navBottom) do   -- stacked upwards: Settings at the very bottom
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", f.side, "BOTTOMLEFT", 12, L_.bottomY + (i - 1) * L_.step)
        b:SetPoint("RIGHT", f.side, "RIGHT", -12, 0)
        b:SetHeight(L_.bh)
    end
    return L_
end

function Window.AddPage(def)
    assert(def.section and def.key and def.title, "AddPage needs section, key and title")
    pages[def.section] = pages[def.section] or {}
    local list = pages[def.section]
    list[#list + 1] = def
    table.sort(list, function(a, b) return (a.order or 99) < (b.order or 99) end)
end

function Window.Pages(section) return pages[section] or {} end

-- A page with visible = function() ... end shows its tab only when it
-- returns true (Kawa 2026-12-14: hidden, not greyed, e.g. Officer tools).
local function visible(def)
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

-- Hidden tabs leave no gap: the visible ones are chained left to right.
local function layoutTabs(sf, sectionKey)
    if not sf.bar then return end
    local prev
    for _, def in ipairs(pages[sectionKey] or {}) do
        local t = sf.bar.tabs[def.key]
        if t then
            local on = visible(def)
            t:SetShown(on)
            if on then
                t:ClearAllPoints()
                if prev then t:SetPoint("LEFT", prev, "RIGHT", 4, 0) else t:SetPoint("LEFT", 0, 0) end
                t:SetPoint("BOTTOM", 0, 1)
                prev = t
            end
        end
    end
end

----------------------------------------------------------------------
-- Building
----------------------------------------------------------------------
-- Pages grow with the window up to PAGE_MAX wide; past that they stay
-- centred instead of sticking to the left (Kawa 2026-12-11).
-- Every page also keeps a margin from the header and the sides (Kawa: content
-- was crammed against the top and left).
Window.PAGE_MAX = 1280
Window.PAGE_INSET = { x = 10, top = 14, bottom = 6 }
local function fitPage(pf, body)
    local I = Window.PAGE_INSET
    local w = (body:GetWidth() or 0) - 2 * I.x
    pf:ClearAllPoints()
    if w <= Window.PAGE_MAX then
        pf:SetPoint("TOPLEFT", body, "TOPLEFT", I.x, -I.top)
        pf:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -I.x, I.bottom)
    else
        pf:SetPoint("TOP", body, "TOP", 0, -I.top)
        pf:SetPoint("BOTTOM", body, "BOTTOM", 0, I.bottom)
        pf:SetWidth(Window.PAGE_MAX)
    end
end

local function buildSectionFrame(f, section)
    local sf = CreateFrame("Frame", nil, f.content)
    sf:SetAllPoints()
    sf:Hide()
    local list = pages[section.key] or {}
    sf.frames = {}
    -- A tab bar only when there is more than one page.
    local top = 0
    if #list > 1 then
        local items = {}
        for _, def in ipairs(list) do
            items[#items + 1] = { key = def.key, text = L[def.title] .. (def.soon and ("  " .. Theme.Hex("muted", L["soon"])) or "") }
        end
        local bar = W.TabBar(sf, items, function(key) Window.Show(section.key, key) end)
        bar:SetPoint("TOPLEFT", 16, -10)
        bar:SetPoint("TOPRIGHT", -16, -10)
        for _, def in ipairs(list) do
            if def.soon then
                local t = bar.tabs[def.key]
                t:SetScript("OnClick", nil)
                t:SetAlpha(0.6)
            end
        end
        sf.bar = bar
        top = 46
    end
    local body = CreateFrame("Frame", nil, sf)
    body:SetPoint("TOPLEFT", 0, -top)
    body:SetPoint("BOTTOMRIGHT")
    body:SetScript("OnSizeChanged", function(self)
        for _, child in ipairs({ self:GetChildren() }) do fitPage(child, self) end
    end)
    sf.body = body
    return sf
end

-- The size the window opens at: a big command center, about 80 % of the
-- screen (D47), never below the designed size. Drag the corner to change it.
function Window.DefaultSize(scale)
    scale = scale or 1
    local sw = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 0
    local sh = UIParent and UIParent.GetHeight and UIParent:GetHeight() or 0
    local w = math.floor(math.min(2400, math.max(Window.WIDTH, sw * 0.8 / scale)))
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
    seal:SetPoint("TOP", 0, -10)
    seal:SetTexture(ns.Brand.seal)
    f.seal, f.side = seal, side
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
    help.tooltip = L["Tips: how the add-on works"]
    local hic = help:CreateTexture(nil, "ARTWORK")
    hic:SetSize(18, 18)
    hic:SetPoint("CENTER")
    hic:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    hic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    help.label:SetText("")
    f.helpButton = help
    -- Ideas and problems go to the officers (Settings > Feedback).
    local idea = W.Button(header, L["Feedback"], "ghost", function() Window.Show("settings", "feedback") end)
    idea:SetSize(96, 26)
    idea:SetPoint("RIGHT", help, "LEFT", -8, 0)
    idea.tooltip = L["An idea or a problem with the add-on? Tell the officers."]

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
        if not firstOpen(section.key) then
            b:SetDisabled(true)
            b.tooltip = L["Coming soon"]
        end
        f.nav[section.key] = b
        f.sections[section.key] = buildSectionFrame(f, section)
    end
    f.navMain, f.navBottom = mains, bottoms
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
        if ns.NewsView and not Window.Gate() then ns.NewsView.Check(f) end
    end)
    return f
end

function Window.RefreshHeader()
    if not frame then return end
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
-- nil when there is none. 1. accept the guild rules, 2. fill the week.
function Window.Gate()
    if ns.Charter and ns.Charter.MustSign() then return "guild", "charter" end
    if ns.Guild.InGuild() and ns.Availability and not ns.Availability.Filled() then
        return "character", "availability"
    end
    return nil
end

-- Only the Friend of the guild panel (events, sign-up lists, guides) when:
-- not in a guild at all, or connected as a friend of another guild while
-- nobody else in my own guild runs the add-on (Kawa 2026-12-14: friends must
-- not see every page greyed out, only what is for them).
function Window.GuestOnly()
    if not (IsInGuild and IsInGuild()) then return true end
    local gs = ns.Guests and ns.Guests.State()
    if not (gs and gs.guild) then return false end
    local mine = GetGuildInfo and GetGuildInfo("player")
    if mine and mine == gs.guild then return false end
    for _, p in pairs(ns.Players.All()) do
        if not p.mine then return false end     -- my guild uses the add-on too: the full window
    end
    return true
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
        b:SetText(L["The officers removed your access to the guild's add-on. Talk to an officer if you think it is a mistake."])
        local close = W.Button(f, L["Close"], "ghost", function() f:Hide() end)
        close:SetSize(120, 26)
        close:SetPoint("BOTTOM", 0, 14)
        revokedFrame = f
    end
    revokedFrame:Show()
end
local function revokedNow() return ns.Rules and ns.Rules.MeRevoked and ns.Rules.MeRevoked() end

-- After a first-open step: the next one, or the welcome tips once.
function Window.Next()
    local gs, gp = Window.Gate()
    if gs then Window.Show(gs, gp)
    elseif ns.Welcome and ns.Welcome.Due() then
        Window.Show("guild")
        ns.Welcome.Show()                    -- the tips, once
    end
end

-- A section's landing page, when it is not its first tab (Kawa 2026-12-11:
-- the guild news is what people see first when they open the add-on).
-- Where a section opens (a page key, or a function giving one).
local LANDING = {
    guild = "news",
    officers = "recruit",          -- Recruitment (applications) first; Officer tools only for officers (Kawa 2026-12-14)
}
local function landing(sectionKey)
    local l = LANDING[sectionKey]
    if type(l) == "function" then l = l() end
    return l and findPage(sectionKey, l) and l or nil
end

-- Open a section, at `pageKey` (default: the last one shown there, else its
-- landing page, else the first available), passing `args` to the page.
function Window.Show(sectionKey, pageKey, args)
    if Window.GuestOnly() and ns.GuestView then
        ns.GuestView.Show()
        return
    end
    if revokedNow() then Window.ShowRevoked(); return end
    -- Every other page waits for the step, the step's own section included
    -- (a click on Guild must not land on the news while the rules wait).
    local gs, gp = Window.Gate()
    if gs and (sectionKey ~= gs or pageKey ~= gp) then
        sectionKey, pageKey, args = gs, gp, nil
    end
    if not frame then frame = build() end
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
    layoutTabs(sf, sectionKey)

    for key, other in pairs(frame.sections) do other:SetShown(key == sectionKey) end
    for key, b in pairs(frame.nav) do b:SetSelected(key == sectionKey) end
    if sf.bar then
        for key, t in pairs(sf.bar.tabs) do t:SetSelected(key == pageKey) end
    end
    local id = sectionKey .. "/" .. pageKey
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
    if ns.Usage and Window.Current() ~= id then ns.Usage.Count(id) end
    current.section, current.page[sectionKey] = sectionKey, pageKey
    run(def, "show", pf, args)
    frame:Show()
end

function Window.Toggle()
    if Window.GuestOnly() and ns.GuestView then
        ns.GuestView.Toggle()
        return
    end
    if revokedNow() then Window.ShowRevoked(); return end
    if frame and frame:IsShown() then
        frame:Hide()
        return
    end
    if ns.Usage then ns.Usage.Count() end       -- one more opening (D48)
    local gs, gp = Window.Gate()
    if gs then
        Window.Show(gs, gp)                  -- the rules, then the week, until done
    elseif ns.Welcome and ns.Welcome.Due() then
        Window.Show("guild")                 -- then the tips, once
        ns.Welcome.Show()
    else
        Window.Show(current.section or "guild")
    end
end

-- At login (D64, Kawa 2026-12-12): a member who has not accepted the guild
-- rules, or not saved the week, finds the window open on that step. Once per
-- step and session (closing it is allowed; every page stays locked anyway),
-- never in combat, never for players outside a guild.
Window.LOGIN_DELAY = 6          -- seconds after login: the guild roster has arrived
local autoOpened = {}
function Window.AutoOpen()
    if Window.GuestOnly() then return false end
    local gs, gp = Window.Gate()
    if not gs then return false end
    local step = gs .. "/" .. gp
    if autoOpened[step] then return false end
    if Window.Current() == step then autoOpened[step] = true; return false end
    autoOpened[step] = true
    ns.OutOfCombat(function()
        if Window.Gate() then Window.Show(Window.Gate()) end
    end)
    return true
end

function Window._ResetAutoOpen() autoOpened = {} end   -- tests

local function autoOpenSoon() ns.Coalesce("window.autoopen", 1, Window.AutoOpen) end

-- The area under the header (for panels over the page, such as the tips).
function Window.Content()
    if not frame then frame = build() end
    return frame.content
end

-- "section/page" of what is on screen, or nil.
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
        local def = findPage(section, key)
        if def then run(def, "show", frame.built[cur]) end
    end)
end

function Window:OnEnable()
    ns.Bus.On("Players.Changed", Window.Redraw)
    ns.Bus.On("Replica.Changed", Window.Redraw)
    ns.Bus.On("Economy.PricesChanged", Window.Redraw)
    -- A new resolution or UI scale: keep the window inside the screen.
    local function refit() if frame then fit(frame); Window.Redraw() end end
    ns.Bus.On("DISPLAY_SIZE_CHANGED", refit)
    ns.Bus.On("UI_SCALE_CHANGED", refit)
    ns.Bus.On("Professions.Updated", Window.Redraw)
    -- First-open steps (D64): open on them after login, and when they come
    -- back (the officers changed the rules, the guild became known later).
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
