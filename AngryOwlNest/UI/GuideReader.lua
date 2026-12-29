----------------------------------------------------------------------
-- Angry Owl Nest - Raid and dungeon guides, as cards (D72, Kawa 2026-12-13)
--
-- One reader for Encyclopedia > Raids / Dungeons and for friends of the
-- guild (their own Guides window, opened from the Friend panel):
--
--   instance page:  BOSSES (portrait, name, damage icons, locked door),
--                   ENTRANCES (which way in leads to which boss), the text
--                   split into boxes at its CAPITAL headings, TIPS,
--                   HOTFIXES, GEAR, CONSUMABLES
--   boss page (the same on every raid boss, D153):
--                   a head box (portrait, damage icons with their words, five
--                   tiles: health, tanks, healers, kill time, enrage), DO THIS as big
--                   numbered steps, POSITIONS (own drawing), ABILITIES (one row each,
--                   by boss or phase, D157), THE FIGHT, YOUR ROLE, GOOD TO KNOW,
--                   WHAT THE GAME SHOWS, LAST CHANGES
--
-- Pictures come from the game itself, never from a website:
--   1. the boss's picture number (Data/BossPics.lua): the game draws its face
--      (SetPortraitTextureFromCreatureDisplayID), nobody has to meet it first
--   2. else its creature id: a 3D head (PlayerModel:SetCreature), once the
--      game knows the creature
--   3. else the game's Dungeon Journal, if this client has the boss
--   4. else a raid skull
-- Damage icons are spell icons of the game (frost = Frostbolt...), each with
-- its word next to it (icons are quick to read, the words keep the detail).
-- Until 0.46.0 the pictures waited for a guildmate to note the boss
-- (Modules/BossHealth.lua); the game hides boss health from add-ons,
-- so none was noted and no picture ever changed (D136).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local GuideReader = {}
ns.GuideReader = GuideReader

local ICON = "Interface\\Icons\\"
GuideReader.DAMAGE = {
    frost   = { icon = ICON .. "Spell_Frost_FrostBolt02", label = "Frost" },
    fire    = { icon = ICON .. "Spell_Fire_FlameBolt", label = "Fire" },
    arcane  = { icon = ICON .. "Spell_Nature_StarFall", label = "Arcane" },
    nature  = { icon = ICON .. "Spell_Nature_Lightning", label = "Nature" },
    poison  = { icon = ICON .. "Spell_Nature_CorrosiveBreath", label = "Poison" },
    shadow  = { icon = ICON .. "Spell_Shadow_ShadowBolt", label = "Shadow" },
    holy    = { icon = ICON .. "Spell_Holy_HolyBolt", label = "Holy" },
    melee   = { icon = ICON .. "INV_Sword_04", label = "Heavy melee" },
    adds    = { icon = ICON .. "Spell_Shadow_RaiseDead", label = "Adds" },
    charm   = { icon = ICON .. "Spell_Shadow_Charm", label = "Mind control" },
    unknown = { icon = ICON .. "INV_Misc_QuestionMark", label = "More not known yet" },
}
GuideReader.CARD_ICON = {
    bosses = ICON .. "INV_Crown_01",
    entrances = ICON .. "INV_Misc_Map_01",
    text = ICON .. "INV_Misc_Book_09",
    tips = ICON .. "INV_Misc_Note_01",
    hotfix = ICON .. "Trade_Engineering",
    gear = ICON .. "INV_Chest_Plate06",
    consumables = ICON .. "INV_Potion_24",
    game = ICON .. "INV_Misc_Spyglass_03",
    warning = ICON .. "INV_Misc_QuestionMark",
    door = ICON .. "INV_Misc_Key_03",
    map = ICON .. "INV_Misc_Map_01",
    abilities = ICON .. "INV_Misc_Book_11",
}
GuideReader.ROLE_ICON = { Tanks = ICON .. "INV_Shield_06", Healers = ICON .. "Spell_Holy_FlashHeal", Damage = ICON .. "INV_Sword_04" }
-- A text box's icon from the start of its title (else CARD_ICON.text).
GuideReader.SECTION_ICON = {
    { "DO THIS", ICON .. "INV_BannerPVP_01" }, { "LAST CHANGES", ICON .. "Trade_Engineering" },
    { "FIGHT DATA", ICON .. "INV_Misc_Spyglass_03" }, { "TACTICS", ICON .. "INV_Misc_Book_11" },
    { "HOW TO GET THERE", ICON .. "INV_Misc_Key_03" }, { "THE LOCKED DOOR", ICON .. "INV_Misc_Key_03" },
    { "DOOR STEPS", ICON .. "INV_Misc_Key_03" }, { "LAYOUT", ICON .. "INV_Misc_Map_01" },
    { "THE FIGHT", ICON .. "INV_Misc_PocketWatch_01" }, { "YOUR ROLE", ICON .. "INV_Misc_GroupLooking" },
    { "GOOD TO KNOW", ICON .. "INV_Misc_Note_01" },
    { "SUGGESTED ROUTE", ICON .. "INV_Misc_Map_01" }, { "NUMBERS", ICON .. "INV_Misc_Spyglass_03" },
}
-- The tags of an ability (Data/RaidCards.lua): what a player can do about it, and its colour.
GuideReader.TAGS = {
    I = { "Interrupt", "e0584f" }, M = { "Magic", "5a9be0" }, P = { "Poison", "5fae5a" }, C = { "Curse", "b07be0" },
    D = { "Disease", "b98a4e" }, T = { "Tranq. Shot", "e08a3a" }, G = { "Purge", "5a9be0" }, S = { "Tank swap", "d9c7a0" },
    B = { "Burst", "e8c15a" },
}
-- The tiles of a raid boss: health (Data/RaidCards.lua hp), then Data/Guides.lua t.facts, same order.
GuideReader.FACTS = {
    { label = "Health", icon = ICON .. "INV_Potion_54" },
    { label = "Tanks", icon = ICON .. "INV_Shield_06" },
    { label = "Healers", icon = ICON .. "Spell_Holy_FlashHeal" },
    { label = "Kill time", icon = ICON .. "INV_Misc_PocketWatch_01" },
    { label = "Enrage", icon = ICON .. "Ability_Warrior_InnerRage" },
}
-- Positions drawings (Data/Guides.lua boss t.map): 512x512 textures, the drawing fills the top 512x412.
GuideReader.MAP_DIR = "Interface\\AddOns\\AngryOwlNest\\Media\\Maps\\"
GuideReader.MAP_W, GuideReader.MAP_H, GuideReader.MAP_TEX = 512, 412, 512
local SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"

-- "|T...|t": a game icon inside a line of text, its border trimmed.
function GuideReader.Inline(path, size)
    size = size or 16
    return "|T" .. path .. ":" .. size .. ":" .. size .. ":0:0:64:64:5:59:5:59|t"
end

-- Damage icons, with or without their words: "[icon] Frost  [icon] Heavy melee".
function GuideReader.DamageText(list, words, size)
    local out = {}
    for _, k in ipairs(list or {}) do
        local d = GuideReader.DAMAGE[k]
        if d then out[#out + 1] = GuideReader.Inline(d.icon, size) .. (words and (" " .. L[d.label]) or "") end
    end
    return table.concat(out, words and "    " or " ")
end

-- Ability names written in CAPITALS stand out in pale gold.
function GuideReader.Highlight(text)
    return (text:gsub("(%u%u[%u%d '%-/]*%u)", function(w) return Theme.Hex("goldPale", w) end))
end

-- A text cut into boxes: a short line in capitals opens a new box with that
-- title ("THE LOCKED DOOR", "TACTICS"); what comes first gets `firstTitle`.
function GuideReader.Sections(text, firstTitle)
    local out, cur = {}, { title = firstTitle, lines = {} }
    local function push()
        local body = table.concat(cur.lines, "\n"):match("^%s*(.-)%s*$")
        if body ~= "" then out[#out + 1] = { title = cur.title, body = body } end
    end
    for line in ((text or "") .. "\n"):gmatch("(.-)\n") do
        local first = line:match("^(%S+)")
        local heading = #line <= 48 and first and (#first >= 3 or line == "DO THIS") and not line:find("^%s*%-")
            and not first:find("%l") and first:find("%u") and not line:find("[%.:]%s*$")
        if heading then
            push()
            cur = { title = line, lines = {} }
        else
            cur.lines[#cur.lines + 1] = line
        end
    end
    push()
    return out
end

-- The icon of a text box, from its title.
function GuideReader.SectionIcon(title)
    for _, s in ipairs(GuideReader.SECTION_ICON) do
        if (title or ""):sub(1, #s[1]) == s[1] then return s[2] end
    end
    return GuideReader.CARD_ICON.text
end

-- A text cut into rows, one per line: { text, mark, label }. mark: "-" a point, "?" a point the sources
-- disagree on, "1" a step ("1) ..." or "1. ..."), nil plain text. steps: number the points (DO THIS).
-- table: a short start before ": " becomes the row's label (FIGHT DATA, HOTFIXES).
function GuideReader.Rows(text, steps, table_)
    local out, n = {}, 0
    for line in ((text or "") .. "\n"):gmatch("(.-)\n") do
        line = line:match("^%s*(.-)%s*$")
        if line ~= "" then
            local row = { text = line }
            local num, rest = line:match("^(%d%d?)[%).]%s+(.+)$")
            local point = line:match("^%-%s+(.+)$")
            if num then
                row.mark, row.text = num, rest
            elseif point then
                row.mark, row.text = "-", point
                if steps then n = n + 1; row.mark = tostring(n) end
                local doubt = point:match("^Not sure:%s*(.+)$")
                if doubt then row.mark, row.text = "?", doubt end
            end
            if table_ and row.mark ~= "?" then
                local label, value = row.text:match("^(.-): (.+)$")
                if label and #label <= 36 and not label:find("%. ") then
                    row.label, row.text, row.mark = label, value, nil
                end
            end
            out[#out + 1] = row
        end
    end
    return out
end

----------------------------------------------------------------------
-- Boss pictures
----------------------------------------------------------------------
local journal                          -- [lower-case name] = { icon, display }, built once

local function journalLookup(name)
    if journal == nil then
        journal = {}
        if not (EJ_GetNumTiers and EJ_SelectTier and EJ_GetInstanceByIndex and EJ_GetEncounterInfoByIndex
            and EJ_GetCreatureInfo) then return nil end
        if InCombatLockdown and InCombatLockdown() then journal = nil return nil end
        pcall(function()
            local before = EJ_GetCurrentTier and EJ_GetCurrentTier()
            for tier = 1, math.min(EJ_GetNumTiers() or 0, 20) do
                EJ_SelectTier(tier)
                for _, raid in ipairs({ true, false }) do
                    for i = 1, 80 do
                        local instanceID = EJ_GetInstanceByIndex(i, raid)
                        if not instanceID then break end
                        if EJ_SelectInstance then EJ_SelectInstance(instanceID) end
                        for j = 1, 30 do
                            local ename, _, encounterID = EJ_GetEncounterInfoByIndex(j, instanceID)
                            if not ename then break end
                            local _, _, _, display, icon = EJ_GetCreatureInfo(1, encounterID)
                            if type(ename) == "string" then
                                journal[ns.Util.Lower(ename)] = { icon = icon, display = display }
                            end
                        end
                    end
                end
            end
            if before then EJ_SelectTier(before) end
        end)
    end
    return journal and journal[ns.Util.Lower(name or "")]
end
GuideReader._ResetJournal = function() journal = nil end

-- The creature id and picture number of a boss, by name (nil = unknown).
function GuideReader.BossIds(name)
    if type(name) ~= "string" then return nil end
    local d = ns.BossPicData and ns.BossPicData[ns.Util.Lower(name)]
    if d then return d[1], d[2] end
    local seen = ns.BossHealth and ns.BossHealth.Of(name)
    -- Above 2^30 = made from the name when the game hid the id, not a creature.
    if seen and seen.npc and seen.npc < 2 ^ 30 then return seen.npc end
end

-- The game may drop drawn faces on a loading screen or a resolution change: draw them again after one.
local epoch = 0
local function redrawFaces() epoch = epoch + 1 end
ns.Bus.On("PLAYER_ENTERING_WORLD", redrawFaces)
ns.Bus.On("DISPLAY_SIZE_CHANGED", redrawFaces)

-- Paint a boss's face on a texture. false = no face known (the texture is
-- left as it was). The same face is not drawn twice: it would blink.
function GuideReader.PaintBoss(tex, name)
    local _, display = GuideReader.BossIds(name)
    if not (display and SetPortraitTextureFromCreatureDisplayID) then tex.face = nil return false end
    if tex.face == display and tex.faceEpoch == epoch then return true end
    tex.face = nil
    tex:SetTexCoord(0, 1, 0, 1)
    if not pcall(SetPortraitTextureFromCreatureDisplayID, tex, display) or not tex:GetTexture() then return false end
    tex.face, tex.faceEpoch = display, epoch
    return true
end

-- A square boss picture. :SetBoss(page) picks the best source it can.
function GuideReader.Portrait(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    W.Box(f, "surfaceSunken", "goldDeep", "sm")
    local tex = f:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", 2, -2)
    tex:SetPoint("BOTTOMRIGHT", -2, 2)
    f.tex = tex
    local model
    function f:SetBoss(p)
        local name = p and p.name
        if model then model:Hide() end
        tex:Show()
        -- 1. Its face, drawn by the game.
        if GuideReader.PaintBoss(tex, name) then return end
        tex:SetTexCoord(0, 1, 0, 1)
        -- 2. Its 3D head, once the game knows the creature (the picture below shows until it is loaded).
        local npc = GuideReader.BossIds(name)
        if npc then
            if not model then
                local ok, m = pcall(CreateFrame, "PlayerModel", nil, f)
                if ok and m then
                    model = m
                    model:SetPoint("TOPLEFT", 2, -2)
                    model:SetPoint("BOTTOMRIGHT", -2, 2)
                    if model.SetScript then
                        pcall(model.SetScript, model, "OnModelLoaded", function() tex:Hide() end)
                    end
                end
            end
            if model and model.SetCreature and pcall(model.SetCreature, model, npc) then
                if model.SetPortraitZoom then pcall(model.SetPortraitZoom, model, 1) end
                model:Show()
            end
        end
        -- 3. The game's Dungeon Journal.
        local ej = name and journalLookup(name)
        if ej and ej.icon then
            tex:SetTexture(ej.icon)
            return
        elseif ej and ej.display and SetPortraitTextureFromCreatureDisplayID then
            if pcall(SetPortraitTextureFromCreatureDisplayID, tex, ej.display) then return end
        end
        -- 4. A raid skull.
        tex:SetTexture(SKULL)
    end
    return f
end

----------------------------------------------------------------------
-- The cards view
----------------------------------------------------------------------
local GAP = 10
local PAD = 12
local MARK_W = 28            -- the numbers and points at the left of a row
local TILE_H, TILE_GAP = 38, 8

-- One line of a card: a gold number or point, or a label, then the text. Rows belong to the card
-- (its links work on them) and are used again when the card is drawn for another page.
local function newRow(c)
    local r = {}
    r.band = c:CreateTexture(nil, "BACKGROUND", nil, 2)
    r.band:SetTexture(Theme.WHITE)
    local red, green, blue = Theme.Color("gold")
    r.band:SetVertexColor(red, green, blue, 0.07)
    r.point = c:CreateTexture(nil, "ARTWORK")
    r.point:SetTexture(Theme.WHITE)
    r.point:SetVertexColor(red, green, blue, 1)
    r.point:SetSize(5, 5)
    r.badge = CreateFrame("Frame", nil, c)
    r.badge:SetSize(20, 20)
    W.Box(r.badge, "surfaceRaised", "gold", "md")
    r.num = W.Text(r.badge, "heading", "goldBright", "CENTER")
    r.num:SetPoint("CENTER")
    r.label = W.Text(c, "body", "goldPale")
    r.text = W.Text(c, "body", "ink")
    for _, t in ipairs({ r.label, r.text }) do
        t:SetWordWrap(true)
        t:SetJustifyV("TOP")
        if t.SetSpacing then t:SetSpacing(2) end
    end
    return r
end

-- Draws rows from `top` down in a card `w` wide; returns the height they take, and if one has links.
-- labelW: the room of the labels, when they are all short (the times of THE FIGHT).
local function drawRows(c, rows, w, top, big, labelW)
    c.rows = c.rows or {}
    local inner, y, links = w - 2 * PAD, top, false
    local stacked = not labelW and inner < 380          -- narrow card: the label above its text, not beside it
    labelW = labelW or stacked and inner - 12 or math.min(180, math.floor(inner * 0.27))
    local banded = 0
    for i, d in ipairs(rows) do
        local r = c.rows[i]
        if not r then r = newRow(c); c.rows[i] = r end
        local x = d.label and (stacked and 6 or labelW + 10) or (d.mark and MARK_W or 0)
        r.text:SetFont(Theme.FONT_BODY, Theme.SIZE[big and "reading" or "body"], "")
        r.text:SetText(W.LinkText(GuideReader.Highlight(d.text)))
        links = links or W.HasLinks(r.text:GetText())
        r.text:SetWidth(inner - x - 6)
        r.label:SetText(d.label or "")
        r.label:SetWidth(labelW)
        local numbered = d.mark ~= nil and d.mark ~= "-"
        local lh = d.label and r.label:GetStringHeight() or 0
        local th = r.text:GetStringHeight() or 0
        if stacked and d.label then th = th + lh + 2 else th = math.max(th, lh) end
        local h = math.max(th, numbered and 20 or 0) + (d.label and 10 or 8)
        r.text:ClearAllPoints()
        -- A one-line text sits level with its number.
        local down = (numbered and th < 20) and math.floor((20 - th) / 2) or (stacked and d.label and lh + 2) or 0
        r.text:SetPoint("TOPLEFT", PAD + x + (d.label and 0 or 2), -(y + 4 + down))
        r.text:Show()
        r.label:ClearAllPoints()
        r.label:SetPoint("TOPLEFT", PAD + 6, -(y + 4))
        r.label:SetShown(d.label ~= nil)
        r.badge:ClearAllPoints()
        r.badge:SetPoint("TOPLEFT", PAD, -(y + 4))
        r.badge:SetShown(numbered)
        r.badge:SetBorderColor(d.mark == "?" and "inkMuted" or "gold")
        r.num:SetText(numbered and d.mark or "")
        r.num:SetTextColor(Theme.Color(d.mark == "?" and "inkMuted" or "goldBright"))
        r.point:ClearAllPoints()
        r.point:SetPoint("TOPLEFT", PAD + 8, -(y + 9))
        r.point:SetShown(d.mark == "-")
        banded = d.label and banded + 1 or 0
        r.band:ClearAllPoints()
        r.band:SetPoint("TOPLEFT", PAD, -y)
        r.band:SetSize(inner, h)
        r.band:SetShown(banded % 2 == 1)
        y = y + h
    end
    for i = #rows + 1, #c.rows do
        local r = c.rows[i]
        for _, part in ipairs({ r.band, r.point, r.badge, r.label, r.text }) do part:Hide() end
    end
    return y - top, links
end

-- view = GuideReader.Cards(parent, onPick): a scroll frame; view:Render(page)
-- draws a guide page, onPick(id) opens another one (a boss, its instance).
function GuideReader.Cards(parent, onPick)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(10, 10)
    scroll:SetScrollChild(child)
    local pools = { card = {}, tile = {}, group = {}, ability = {}, role = {} }
    local used = { card = 0, tile = 0, group = 0, ability = 0, role = 0 }
    local current, shownId

    -- The page keeps the room of the scroll bar on the right of this frame.
    local function width()
        local w = (scroll:GetWidth() or 0) - 2
        return w > 100 and w or 600
    end

    local function newCard()
        local c = CreateFrame("Frame", nil, child)
        c.box = W.Box(c, "glass", "lineGold", "md")
        c.icon = c:CreateTexture(nil, "ARTWORK")
        c.icon:SetSize(20, 20)
        c.icon:SetPoint("TOPLEFT", PAD, -PAD + 2)
        c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        c.head = W.Text(c, "heading", "gold")
        c.head:SetPoint("LEFT", c.icon, "RIGHT", 8, 0)
        c.head:SetPoint("RIGHT", -PAD, 0)
        c.body = W.Text(c, "body", "ink")
        c.body:SetWordWrap(true)
        c.body:SetJustifyV("TOP")
        if c.body.SetSpacing then c.body:SetSpacing(3) end
        W.EnableLinks(c)        -- spell/item/quest links in the text: hover = game tooltip
        c.pic = c:CreateTexture(nil, "ARTWORK")   -- positions drawing (POSITIONS card only)
        c.pic:Hide()
        c.zoom = CreateFrame("Button", nil, c)
        c.zoom:SetAllPoints(c.pic)
        c.zoom:SetScript("OnClick", W.Safe(function(self) GuideReader.ShowMap(self.map, self.title) end))
        c.zoom:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:SetText(L["Click to enlarge"])
            GameTooltip:Show()
        end)
        c.zoom:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        c.zoom:Hide()
        -- Raid leader, assistants, officers: the drawing on everyone's screen, before the pull (D158).
        c.share = GuideReader.ShareButton(c, "ghost", function() return current and current.id end)
        c.share:SetSize(120, 24)
        c.share:SetPoint("TOPRIGHT", -PAD, -PAD + 4)
        c.share:Hide()
        return c
    end

    -- A box: icon + title, then text (or room for tiles: extraH); pic = a positions drawing under the text;
    -- rows = the text as rows (GuideReader.Rows), big = the steps of DO THIS.
    local function card(y, icon, title, text, extraH, color, pic, rows, big, labelW)
        used.card = used.card + 1
        local c = pools.card[used.card]
        if not c then c = newCard(); pools.card[used.card] = c end
        local w = width()
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", 0, -y)
        c:SetWidth(w)
        c.icon:SetTexture(icon)
        c.head:SetText(title or "")
        c.head:SetTextColor(Theme.Color(color or "gold"))
        c.body:ClearAllPoints()
        c.body:SetPoint("TOPLEFT", PAD, -(PAD + 26))
        c.body:SetWidth(w - 2 * PAD)
        c.body:SetText(W.LinkText(text))
        c:SetBorderColor(big and "gold" or "lineGold")
        local rh, links = drawRows(c, rows or {}, w, PAD + 24, big, labelW)
        -- Mouse only on cards with links and no boss tiles (tiles stay clickable).
        W.LinksOn(c, (extraH or 0) == 0 and (links or W.HasLinks(c.body:GetText())))
        local th = rows and rh or ((text and text ~= "") and (c.body:GetStringHeight() or 0) or 0)
        local ph = 0
        if pic then
            -- Drawing at most its own size (512 px wide), never wider than the card.
            local pw = math.min(GuideReader.MAP_W, w - 2 * PAD)
            ph = math.floor(pw * GuideReader.MAP_H / GuideReader.MAP_W)
            c.pic:SetTexture(GuideReader.MAP_DIR .. pic)
            c.pic:SetTexCoord(0, 1, 0, GuideReader.MAP_H / GuideReader.MAP_TEX)
            c.pic:ClearAllPoints()
            c.pic:SetPoint("TOPLEFT", math.floor((w - pw) / 2), -(PAD + 26 + th + 8))
            c.pic:SetSize(pw, ph)
            c.pic:Show()
            c.zoom.map, c.zoom.title = pic, current and current.name
            ph = ph + 8
        else
            c.pic:Hide()
        end
        c.zoom:SetShown(pic ~= nil)
        -- Narrow: only the gold button under the page (UI/Pages/Guides.lua).
        local canShow = pic ~= nil and w >= 400 and ns.RaidCheck ~= nil and ns.RaidCheck.IsLeader()
        c.head:SetPoint("RIGHT", canShow and -(PAD + 128) or -PAD, 0)
        c.share:SetShown(canShow)
        local h = PAD + 26 + th + ph + (extraH or 0) + PAD
        c:SetHeight(h)
        c:Show()
        return c, y + h + GAP
    end

    local function newTile()
        local t = CreateFrame("Button", nil, child)
        t.bg = W.Box(t, "surfaceRaised", "line", "md")
        t.pic = GuideReader.Portrait(t, 44)
        t.pic:SetPoint("LEFT", 6, 0)
        t.name = W.Text(t, "body", "ink")
        t.name:SetPoint("TOPLEFT", t.pic, "TOPRIGHT", 8, -2)
        t.name:SetPoint("RIGHT", -6, 0)
        t.dmg = W.Text(t, "small", "inkMuted")
        t.dmg:SetPoint("BOTTOMLEFT", t.pic, "BOTTOMRIGHT", 8, 2)
        t.dmg:SetPoint("RIGHT", -6, 0)
        t:SetScript("OnEnter", function(self)
            if self.SetBorderColor then self:SetBorderColor("gold") end
            if GameTooltip and self.boss then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.boss.name)
                GameTooltip:AddLine(GuideReader.DamageText(self.boss.dmg, true, 14), 1, 1, 1)
                if self.boss.door then GameTooltip:AddLine(L["Behind the locked door"], 0.8, 0.7, 0.45) end
                GameTooltip:Show()
            end
        end)
        t:SetScript("OnLeave", function(self)
            if self.SetBorderColor then self:SetBorderColor("line") end
            if GameTooltip then GameTooltip:Hide() end
        end)
        t:SetScript("OnClick", W.Safe(function(self) if self.boss and onPick then onPick(self.boss.id) end end))
        t.SetBorderColor = function(self, color) if self.bg and self.bg.SetBorderColor then self.bg:SetBorderColor(color) end end
        return t
    end

    local function tile(x, y, w, h, i, b)
        used.tile = used.tile + 1
        local t = pools.tile[used.tile]
        if not t then t = newTile(); pools.tile[used.tile] = t end
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", x, -y)
        t:SetSize(w, h)
        t.boss = b
        t.name:SetText(i .. ". " .. b.name .. (b.door and ("  " .. GuideReader.Inline(GuideReader.CARD_ICON.door, 12)) or ""))
        t.name:SetTextColor(Theme.Color(b.o and "ink" or "inkMuted"))
        t.dmg:SetText(GuideReader.DamageText(b.dmg, false, 16))
        t.pic:SetBoss(b)
        t:Show()
    end

    local function bossGrid(y, p)
        local w = width()
        local inner = w - 2 * PAD
        local cols = math.max(1, math.floor((inner + 8) / 228))
        local tw = math.floor((inner - (cols - 1) * 8) / cols)
        local rows = math.ceil(#p.bosses / cols)
        local th = 58
        local c, nextY = card(y, GuideReader.CARD_ICON.bosses, string.format(L["BOSSES (%d)"], #p.bosses),
            nil, rows * th + (rows - 1) * 8 - 8)
        local _ = c
        for i, b in ipairs(p.bosses) do
            local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
            tile(PAD + col * (tw + 8), y + PAD + 26 + row * (th + 8), tw, th, i, b)
        end
        return nextY
    end

    local function bossName(inst, slug)
        for _, b in ipairs(inst.bosses) do
            if b.slug == slug or b.id == inst.id .. "/" .. slug then return b.name end
        end
        return slug
    end

    local function entrancesText(p)
        local parts = {}
        for _, e in ipairs(p.entrances) do
            local line = GuideReader.Inline(GuideReader.CARD_ICON.entrances, 14) .. " " .. Theme.Hex("gold", e.zone)
                .. (e.way and Theme.Hex("muted", "   " .. (e.way:find("%d") and ("/way " .. e.way) or e.way)) or "")
            if e.text then line = line .. "\n" .. e.text end
            if e.bosses and #e.bosses > 0 then
                local names = {}
                for i, slug in ipairs(e.bosses) do names[i] = Theme.Hex("goldPale", bossName(p, slug)) end
                line = line .. "\n" .. L["Leads to: "] .. table.concat(names, ", ")
            end
            parts[#parts + 1] = line
        end
        if p.entrancesNote then parts[#parts + 1] = Theme.Hex("muted", p.entrancesNote) end
        return table.concat(parts, "\n\n")
    end

    local function rowsCard(y, icon, title, text, steps, table_, labelW)
        local _
        _, y = card(y, icon, title, nil, nil, nil, nil, GuideReader.Rows(text, steps, table_), steps, labelW)
        return y
    end

    local function mapCard(y, p)
        local _
        _, y = card(y, GuideReader.CARD_ICON.map, L["POSITIONS"],
            Theme.Hex("muted", L["Our own drawing, seen from above, not to scale. Click it to enlarge."]), nil, nil, p.map)
        return y
    end

    -- A card that holds frames of its own (ability rows, role boxes): the next one of the pool, and where they start.
    local function frameCard(y, icon, title)
        local c = card(y, icon, title)
        return c, PAD + 28
    end

    local function pooled(kind, make, parentCard)
        local pool = pools[kind]
        used[kind] = used[kind] + 1
        local f = pool[used[kind]]
        if not f then f = make(); pool[used[kind]] = f end
        f:SetParent(parentCard)
        f:ClearAllPoints()
        f:Show()
        return f
    end

    local function wrapText(on, style, color)
        local t = W.Text(on, style, color)
        t:SetWordWrap(true)
        t:SetJustifyV("TOP")
        if t.SetSpacing then t:SetSpacing(2) end
        return t
    end

    -- One ability: icon, name, tags, who and when; then what it does, then what to do.
    local function newAbility()
        local r = CreateFrame("Button", nil, child)
        r.line = r:CreateTexture(nil, "BACKGROUND")
        r.line:SetTexture(Theme.WHITE)
        local red, green, blue = Theme.Color("gold")
        r.line:SetVertexColor(red, green, blue, 0.18)
        r.line:SetHeight(1)
        r.line:SetPoint("TOPLEFT", 8, 0)
        r.line:SetPoint("TOPRIGHT", -8, 0)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(30, 30)
        r.icon:SetPoint("TOPLEFT", 10, -8)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.name = W.Text(r, "heading", "goldPale")
        r.name:SetPoint("TOPLEFT", 50, -7)
        r.when = wrapText(r, "small", "inkMuted")
        r.what = wrapText(r, "body", "inkMuted")
        r.todo = wrapText(r, "body", "ink")
        -- The game's own tooltip of the spell; shift-click = its link in chat (docs/UI.md 7).
        r:SetScript("OnEnter", function(self)
            if not (GameTooltip and self.spell) then return end
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            if GameTooltip.SetSpellByID then pcall(GameTooltip.SetSpellByID, GameTooltip, self.spell) end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        r:SetScript("OnClick", function(self)
            if self.spell and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
                ChatEdit_InsertLink(W.SpellLink(self.spell, self.title))
            end
        end)
        return r
    end

    -- The game's icon of a spell, else the icon of its damage type.
    local function spellIcon(id, school)
        if id and C_Spell and C_Spell.GetSpellTexture then
            local ok, t = pcall(C_Spell.GetSpellTexture, id)
            if ok and t then return t end
        end
        return (GuideReader.DAMAGE[school] or GuideReader.DAMAGE.unknown).icon
    end

    -- Fills an ability row `w` wide; returns its height.
    local function fillAbility(r, a, w, first)
        r.spell, r.title = a.id, a.name
        r.line:SetShown(not first)
        r.icon:SetTexture(spellIcon(a.id, a.school))
        local name = a.name
        for _, k in ipairs(a.tags) do
            local t = GuideReader.TAGS[k]
            if t then name = name .. "  |cff" .. t[2] .. "[" .. L[t[1]] .. "]|r" end
        end
        r.name:SetText(name)
        r.when:SetText(a.when or "")
        local tw = w - 60
        -- Who and when: at the right of the name when both fit, else under it.
        local beside = (r.name:GetStringWidth() or 0) + (r.when:GetStringWidth() or 0) + 24 <= tw
        r.when:ClearAllPoints()
        local y = 7 + 17
        if beside then
            r.when:SetPoint("LEFT", r.name, "RIGHT", 12, 0)
            r.when:SetPoint("RIGHT", -10, 0)
            r.when:SetJustifyH("RIGHT")
        else
            r.when:SetJustifyH("LEFT")
            r.when:SetWidth(tw)
            r.when:SetPoint("TOPLEFT", 50, -y)
            y = y + (r.when:GetStringHeight() or 0) + 2
        end
        for _, part in ipairs({ { r.what, a.what }, { r.todo, a.todo and (Theme.Hex("gold", "> ") .. a.todo) } }) do
            part[1]:SetText(part[2] or "")
            part[1]:SetWidth(tw)
            part[1]:SetPoint("TOPLEFT", 50, -y)
            if part[2] and part[2] ~= "" then y = y + (part[1]:GetStringHeight() or 0) + 2 end
        end
        return math.max(y + 5, 46)
    end

    -- A boss of the fight, or a part of it: its name, its role, its aura.
    local function newGroup()
        local g = CreateFrame("Frame", nil, child)
        W.Box(g, "surfaceSunken", "line", "md")
        g.icon = g:CreateTexture(nil, "ARTWORK")
        g.icon:SetSize(30, 30)
        g.icon:SetPoint("TOPLEFT", 10, -9)
        g.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        g.name = W.Text(g, "title", "gold")
        g.name:SetPoint("TOPLEFT", 50, -7)
        g.name:SetPoint("RIGHT", -8, 0)
        g.role = wrapText(g, "small", "inkMuted")
        g.role:SetPoint("TOPLEFT", 50, -27)
        g.band = g:CreateTexture(nil, "BACKGROUND", nil, 2)
        g.band:SetTexture(Theme.WHITE)
        g.aura = wrapText(g, "body", "ink")
        return g
    end

    local function abilitiesCard(y, p)
        local c, top = frameCard(y, GuideReader.CARD_ICON.abilities, L["ABILITIES"])
        local w = width() - 2 * PAD
        local at = top
        for i, grp in ipairs(p.groups) do
            local g = pooled("group", newGroup, c)
            g:SetPoint("TOPLEFT", PAD, -at)
            g:SetWidth(w)
            local h = 2
            g.icon:SetShown(grp.name ~= nil)
            g.name:SetText(grp.name or "")
            g.role:SetText(grp.role or "")
            g.role:SetWidth(w - 60)
            if grp.name then
                g.icon:SetTexture(spellIcon(grp.icon))
                h = math.max(46, 27 + (g.role:GetStringHeight() or 0) + 8)
            end
            g.band:SetShown(grp.aura ~= nil)
            g.aura:SetShown(grp.aura ~= nil)
            if grp.aura then
                local color = grp.worst and "danger" or "gold"
                g.aura:SetText(Theme.Hex(color, L["AURA"]) .. "  " .. grp.aura
                    .. ((grp.auraDo or "") ~= "" and ("\n" .. Theme.Hex("gold", "> ") .. grp.auraDo) or ""))
                g.aura:SetWidth(w - 24)
                g.aura:SetPoint("TOPLEFT", 12, -(h + 6))
                local ah = (g.aura:GetStringHeight() or 0) + 12
                local red, green, blue = Theme.Color(color)
                g.band:SetVertexColor(red, green, blue, grp.worst and 0.22 or 0.1)
                g.band:ClearAllPoints()
                g.band:SetPoint("TOPLEFT", 2, -h)
                g.band:SetSize(w - 4, ah)
                h = h + ah
            end
            for j, a in ipairs(grp.rows) do
                local r = pooled("ability", newAbility, g)
                r:SetPoint("TOPLEFT", 0, -h)
                r:SetWidth(w)
                local rh = fillAbility(r, a, w, j == 1 and (grp.aura ~= nil or not grp.name))
                r:SetHeight(rh)
                h = h + rh
            end
            g:SetHeight(h + 2)
            at = at + h + 2 + (i < #p.groups and 8 or 0)
        end
        c:SetHeight(at + PAD)
        return y + at + PAD + GAP
    end

    -- YOUR ROLE: a short line without a point opens a box (Tanks, Healers, Damage), its points follow.
    function GuideReader.Roles(text)
        local out = {}
        for _, row in ipairs(GuideReader.Rows(text)) do
            if not row.mark then
                out[#out + 1] = { title = row.text, points = {} }
            else
                if #out == 0 then out[1] = { title = "", points = {} } end
                local pts = out[#out].points
                pts[#pts + 1] = row
            end
        end
        return out
    end

    local function newRole()
        local b = CreateFrame("Frame", nil, child)
        W.Box(b, "surfaceSunken", "line", "md")
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(18, 18)
        b.icon:SetPoint("TOPLEFT", 10, -8)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.title = W.Text(b, "heading", "goldPale")
        b.title:SetPoint("LEFT", b.icon, "RIGHT", 7, 0)
        b.title:SetPoint("RIGHT", -8, 0)
        return b
    end

    local function rolesCard(y, icon, title, text)
        local roles = GuideReader.Roles(text)
        local c, top = frameCard(y, icon, title)
        local w = width() - 2 * PAD
        local cols = #roles > 1 and w >= 540 and #roles <= 3 and #roles or 1
        local bw = math.floor((w - (cols - 1) * 8) / cols)
        local at, tallest, boxes = top, 0, {}
        for i, role in ipairs(roles) do
            local b = pooled("role", newRole, c)
            boxes[i] = b
            b:SetWidth(bw)
            b.title:SetText(role.title)
            b.icon:SetTexture(GuideReader.ROLE_ICON[role.title:match("^%a+") or ""] or GuideReader.CARD_ICON.text)
            local rh, links = drawRows(b, role.points, bw, 30)
            W.LinksOn(b, links)
            local h = 30 + rh + 6
            b:SetHeight(h)
            b:SetPoint("TOPLEFT", PAD + (cols > 1 and (i - 1) * (bw + 8) or 0), -at)
            if cols == 1 then at = at + h + (i < #roles and 8 or 0) else tallest = math.max(tallest, h) end
        end
        if cols > 1 then
            for _, b in ipairs(boxes) do b:SetHeight(tallest) end
            at = at + tallest
        end
        c:SetHeight(at + PAD)
        return y + at + PAD + GAP
    end

    -- The text in boxes. A boss's drawing, then its abilities, come right under DO THIS (first when the text has none).
    local function textCards(y, p, firstTitle)
        local secs, map = GuideReader.Sections(p.o, firstTitle), p.map
        local function is(sec, name) return (sec.title or ""):sub(1, #name) == name end
        local shown = false
        local function extras()
            if shown then return end
            shown = true
            if map then y = mapCard(y, p) end
            if p.groups and #p.groups > 0 then y = abilitiesCard(y, p) end
        end
        if not (secs[1] and is(secs[1], "DO THIS")) then extras() end
        for _, sec in ipairs(secs) do
            local icon = GuideReader.SectionIcon(sec.title)
            if is(sec, "YOUR ROLE") then
                y = rolesCard(y, icon, sec.title, sec.body)
            else
                local times = p.kind == "boss" and is(sec, "THE FIGHT") and p.groups ~= nil
                y = rowsCard(y, icon, sec.title, sec.body, is(sec, "DO THIS"),
                    times or is(sec, "FIGHT DATA") or is(sec, "LAST CHANGES"), times and 76 or nil)
            end
            extras()
        end
        return y
    end

    local function gameCard(y, p)
        local B = ns.BossHealth
        local b = B and B.Of(p.name)
        if not b then return y end      -- the game hides boss health: no empty card that promises it
        local lines = { string.format(L["Health %s"], B.Format(b.hp))
            .. (b.mp and b.mp > 0 and ("   " .. string.format(L["Mana %s"], B.Format(b.mp))) or "") }
        local what = {}
        if b.type then what[#what + 1] = b.type end
        if b.family then what[#what + 1] = b.family end
        if b.level then what[#what + 1] = b.level == -1 and L["level ??"] or string.format(L["level %d"], b.level) end
        if #what > 0 then lines[#lines + 1] = table.concat(what, ", ") end
        if #b.spells > 0 then
            local names = {}
            for i, id in ipairs(b.spells) do names[i] = B.SpellName(id) end
            lines[#lines + 1] = L["Seen casting: "] .. table.concat(names, ", ")
        end
        lines[#lines + 1] = Theme.Hex("muted", string.format(L["Noted by %s, %s."],
            (ns.Players.CharInfo(b.by) or {}).name or b.by, W.Ago(b.at)))
        local text = table.concat(lines, "\n")
        local _, ny = card(y, GuideReader.CARD_ICON.game, L["WHAT THE GAME SHOWS"], text)
        return ny
    end

    -- The head box of a boss page: picture, damage icons with words, door, way back.
    local head = CreateFrame("Frame", nil, child)
    head.box = W.Box(head, "glass", "lineGold", "md")
    head.pic = GuideReader.Portrait(head, 72)
    head.pic:SetPoint("TOPLEFT", PAD, -PAD)
    head.dmg = W.Text(head, "body", "ink")
    head.dmg:SetPoint("TOPLEFT", head.pic, "TOPRIGHT", 14, -4)
    head.dmg:SetPoint("RIGHT", -PAD, 0)
    head.dmg:SetWordWrap(true)
    head.note = W.Text(head, "small", "inkMuted")
    head.note:SetPoint("TOPLEFT", head.dmg, "BOTTOMLEFT", 0, -8)
    head.note:SetPoint("RIGHT", -PAD, 0)
    head.note:SetWordWrap(true)
    head.back = W.Button(head, "", "ghost", function() if current and current.parent and onPick then onPick(current.parent.id) end end)
    head.back:SetSize(200, 24)
    head.back:SetPoint("BOTTOMLEFT", head.pic, "BOTTOMRIGHT", 14, 0)
    head.tiles = {}
    for i, fact in ipairs(GuideReader.FACTS) do
        local t = CreateFrame("Frame", nil, head)
        W.Box(t, "surfaceRaised", "line", "md")
        t.icon = t:CreateTexture(nil, "ARTWORK")
        t.icon:SetSize(24, 24)
        t.icon:SetPoint("LEFT", 7, 0)
        t.icon:SetTexture(fact.icon)
        t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        t.value = W.Text(t, "heading", "ink")
        t.value:SetPoint("TOPLEFT", 38, -6)
        t.value:SetPoint("RIGHT", -4, 0)
        t.label = W.Text(t, "small", "inkMuted")
        t.label:SetPoint("BOTTOMLEFT", 38, 5)
        t.label:SetPoint("RIGHT", -4, 0)
        t.label:SetText(L[fact.label])
        head.tiles[i] = t
    end
    head:Hide()

    -- The tiles under the picture: one line, or two or three to a line when the card is narrow. Returns their height.
    local function factTiles(facts, hp, w)
        for i, t in ipairs(head.tiles) do t:SetShown(facts ~= nil and i <= #GuideReader.FACTS) end
        if not facts then return 0 end
        local room = w - 2 * PAD
        local cols = room >= 5 * 128 and 5 or room >= 3 * 128 and 3 or 2
        local tw = math.floor((w - 2 * PAD - (cols - 1) * TILE_GAP) / cols)
        for i, t in ipairs(head.tiles) do
            local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", PAD + col * (tw + TILE_GAP), -(PAD + 72 + TILE_GAP + row * (TILE_H + TILE_GAP)))
            t:SetSize(tw, TILE_H)
            -- Very narrow: the words keep the room, the picture goes.
            local x = tw >= 112 and 38 or 8
            t.icon:SetShown(x == 38)
            t.value:SetPoint("TOPLEFT", x, -6)
            t.label:SetPoint("BOTTOMLEFT", x, 5)
            local v
            if i == 1 then v = hp else v = facts[i - 1] end
            t.value:SetText(v or L["Not known yet"])
            t.value:SetTextColor(Theme.Color(v and "ink" or "inkMuted"))
        end
        return math.ceil(#head.tiles / cols) * (TILE_H + TILE_GAP)
    end

    function scroll:Render(p, warning)
        current = p
        for kind in pairs(used) do used[kind] = 0 end
        head:Hide()
        local y = 0
        if p then
            -- A boss page says it in one line of its head box, when there is room; else a red box.
            local roomy = width() >= 400
            if warning and not (p.kind == "boss" and roomy) then
                local _
                _, y = card(y, GuideReader.CARD_ICON.warning, L["UNVERIFIED"], warning, nil, "danger")
            end
            if p.kind == "boss" then
                head:ClearAllPoints()
                head:SetPoint("TOPLEFT", 0, -y)
                head:SetWidth(width())
                local headH = 72 + 2 * PAD + factTiles(p.facts, p.hp, width())
                head:SetHeight(headH)
                head.pic:SetBoss(p)
                head.dmg:SetText(p.dmg and #p.dmg > 0 and GuideReader.DamageText(p.dmg, true, 22)
                    or Theme.Hex("muted", L["Damage types not noted yet."]))
                head.note:SetText((p.door and (GuideReader.Inline(GuideReader.CARD_ICON.door, 14) .. " "
                    .. L["Behind the locked door"] .. "   ") or "")
                    .. (warning and Theme.Hex("danger", L["Not checked in game."]) .. " "
                        .. Theme.Hex("muted", L["Wrong? Propose a change."]) or ""))
                head.note:SetShown(roomy)
                head.back.label:SetText(p.parent and (L["Back to "] .. p.parent.name) or "")
                head.back:SetShown(p.parent ~= nil and roomy)
                head:Show()
                y = y + headH + GAP
                if p.o then
                    y = textCards(y, p, L["THE FIGHT"])
                else
                    local _
                    _, y = card(y, GuideReader.CARD_ICON.text, L["THE FIGHT"],
                        Theme.Hex("muted", L["No strategy yet. You can propose one: it is checked by an officer first."]))
                end
                y = gameCard(y, p)
                if p.changes then
                    y = rowsCard(y, GuideReader.SectionIcon("LAST CHANGES"), L["LAST CHANGES"], p.changes, false, true)
                end
            else
                if #p.bosses > 0 then y = bossGrid(y, p) end
                if p.entrances and #p.entrances > 0 then
                    local _
                    _, y = card(y, GuideReader.CARD_ICON.entrances,
                        L[p.entrancesTitle or "ENTRANCES"], entrancesText(p))
                end
                if p.o then
                    y = textCards(y, p, L["OVERVIEW"])
                elseif #p.bosses == 0 then
                    local _
                    _, y = card(y, GuideReader.CARD_ICON.text, L["OVERVIEW"],
                        Theme.Hex("muted", L["Nothing written yet. You can propose a text."]))
                end
                if p.tips then
                    y = rowsCard(y, GuideReader.CARD_ICON.tips, L["TIPS"], p.tips)
                end
                if p.hotfix then
                    y = rowsCard(y, GuideReader.CARD_ICON.hotfix, L["HOTFIXES"], p.hotfix, false, true)
                end
            end
            if p.g then
                y = rowsCard(y, GuideReader.CARD_ICON.gear, L["GEAR"], p.g)
            end
            if p.c then
                y = rowsCard(y, GuideReader.CARD_ICON.consumables, L["CONSUMABLES"], p.c)
            end
        end
        for kind, pool in pairs(pools) do
            for i = used[kind] + 1, #pool do pool[i]:Hide() end
        end
        child:SetWidth(width())
        child:SetHeight(math.max(10, y))
        local bar = scroll.ScrollBar
        if type(bar) == "table" and bar.SetShown then bar:SetShown(y > (scroll:GetHeight() or 0)) end
        -- The same page drawn again (a guildmate's news arrived, a new size) stays where it was scrolled.
        W.KeepScroll(self, y, p ~= nil and p.id == shownId)
        shownId = p and p.id
    end

    scroll:SetScript("OnSizeChanged", function(self)
        if current then self:Render(current, self.warning) end
    end)
    return scroll
end

----------------------------------------------------------------------
-- A positions drawing in big, over everything: a click or Escape closes it.
----------------------------------------------------------------------
local zoom
function GuideReader.ShowMap(map, title)
    if not map then return end
    if not zoom then
        zoom = CreateFrame("Button", "AngryOwlNestMap", UIParent)
        zoom:SetFrameStrata("FULLSCREEN_DIALOG")
        zoom:SetPoint("CENTER")
        W.Surface(zoom, "surface", "md")
        W.Border(zoom, "gold", "md")
        zoom.title = W.Text(zoom, "title", "gold")
        zoom.title:SetPoint("TOPLEFT", 16, -12)
        zoom.hint = W.Text(zoom, "small", "inkMuted")
        zoom.hint:SetPoint("TOPRIGHT", -16, -14)
        zoom.hint:SetText(L["Click to close"])
        zoom.pic = zoom:CreateTexture(nil, "ARTWORK")
        zoom.pic:SetPoint("TOPLEFT", 16, -38)
        zoom:SetScript("OnClick", function(self) self:Hide() end)
        table.insert(UISpecialFrames, "AngryOwlNestMap")
    end
    local h = math.min(700, math.floor((UIParent:GetHeight() or 768) * 0.8))
    local w = math.floor(h * GuideReader.MAP_W / GuideReader.MAP_H)
    zoom.pic:SetTexture(GuideReader.MAP_DIR .. map)
    zoom.pic:SetTexCoord(0, 1, 0, GuideReader.MAP_H / GuideReader.MAP_TEX)
    zoom.pic:SetSize(w, h)
    zoom:SetSize(w + 32, h + 54)
    zoom.title:SetText(title or "")
    zoom:Show()
end

----------------------------------------------------------------------
-- A drawing the raid leader shows to the group (Briefing.ShowMap, D158): a window anyone can move or close, a little
-- see-through, gone when a fight starts.
----------------------------------------------------------------------
local shared
GuideReader.SHARED_ALPHA = 0.9

local function buildShared()
    local f = CreateFrame("Frame", "AngryOwlNestSharedMap", UIParent)
    f:SetFrameStrata("DIALOG")      -- above the add-on's own window
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f:SetPoint("CENTER", 0, 40)
    W.Surface(f, "surface", "md")
    W.Border(f, "gold", "md")
    table.insert(UISpecialFrames, "AngryOwlNestSharedMap")
    local close = W.Button(f, "X", "ghost", function() f:Hide() end)
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -10, -9)
    f.title = W.Text(f, "title", "gold")
    f.title:SetPoint("TOPLEFT", 14, -9)
    f.title:SetPoint("RIGHT", close, "LEFT", -8, 0)
    f.by = W.Text(f, "small", "inkMuted")
    f.by:SetPoint("TOPLEFT", 14, -28)
    f.by:SetPoint("RIGHT", close, "LEFT", -8, 0)
    f.pic = f:CreateTexture(nil, "ARTWORK")
    f.pic:SetPoint("TOPLEFT", 14, -48)
    f:Hide()
    return f
end

-- "Show to raid": getId() = the boss page whose drawing goes on everyone's screen.
function GuideReader.ShareButton(on, kind, getId)
    local b = W.Button(on, L["Show to raid"], kind, function(self)
        local ok, why = ns.Briefing.ShowMap(getId())
        self:Confirm(ok and L["Shown"] or L[why or ""])
    end)
    b:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Show to raid"])
        GameTooltip:AddLine(L["Opens this boss's drawing on the screen of everyone in your group who has the add-on (0.53.0 "
            .. "or newer). They can move or close it. It closes by itself when a fight starts."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return b
end

function GuideReader.ShowShared(map, title, by)
    if not map then return end
    if not shared then shared = buildShared() end
    -- Half of the screen's height, at most the drawing's own size and a bit more.
    local h = math.max(240, math.min(480, math.floor((UIParent:GetHeight() or 768) * 0.5)))
    local w = math.floor(h * GuideReader.MAP_W / GuideReader.MAP_H)
    shared.pic:SetTexture(GuideReader.MAP_DIR .. map)
    shared.pic:SetTexCoord(0, 1, 0, GuideReader.MAP_H / GuideReader.MAP_TEX)
    shared.pic:SetSize(w, h)
    shared:SetSize(w + 28, h + 62)
    shared:SetAlpha(GuideReader.SHARED_ALPHA)
    shared.title:SetText(title or "")
    shared.by:SetText(by and string.format(L["Shown by %s. Drag to move it."], by) or L["Drag to move it."])
    shared:Show()
end

ns.Bus.On("PLAYER_REGEN_DISABLED", function() if shared then shared:Hide() end end)
ns.Bus.On("Briefing.Map", function(_, map, title, by) GuideReader.ShowShared(map, title, by) end)

----------------------------------------------------------------------
-- A plain stack of boxes for other guide pages (Crafting > Guides):
--   st = GuideReader.Stack(parent); st:Begin(); st:Card(icon, title, text, color); st:Finish()
----------------------------------------------------------------------
function GuideReader.Stack(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(10, 10)
    scroll:SetScrollChild(child)
    local pool, used, y = {}, 0, 0
    local titles, shownTitles = {}, nil
    local function width()
        local w = (scroll:GetWidth() or 0) - 22
        return w > 100 and w or 600
    end
    function scroll:Begin() used, y, titles = 0, 0, {} end
    function scroll:Card(icon, title, text, color)
        used = used + 1
        titles[used] = title or ""
        local c = pool[used]
        if not c then
            c = CreateFrame("Frame", nil, child)
            W.Box(c, "glass", "lineGold", "md")
            c.icon = c:CreateTexture(nil, "ARTWORK")
            c.icon:SetSize(20, 20)
            c.icon:SetPoint("TOPLEFT", PAD, -PAD + 2)
            c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            c.head = W.Text(c, "heading", "gold")
            c.head:SetPoint("LEFT", c.icon, "RIGHT", 8, 0)
            c.head:SetPoint("RIGHT", -PAD, 0)
            c.body = W.Text(c, "body", "ink")
            c.body:SetWordWrap(true)
            c.body:SetJustifyV("TOP")
            if c.body.SetSpacing then c.body:SetSpacing(3) end
            c.body:SetPoint("TOPLEFT", PAD, -(PAD + 26))
            W.EnableLinks(c)
            pool[used] = c
        end
        local w = width()
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", 0, -y)
        c:SetWidth(w)
        c.icon:SetTexture(icon)
        c.head:SetText(title or "")
        c.head:SetTextColor(Theme.Color(color or "gold"))
        c.body:SetWidth(w - 2 * PAD)
        c.body:SetText(W.LinkText(text))
        W.LinksOn(c, W.HasLinks(c.body:GetText()))
        local h = PAD + 26 + (c.body:GetStringHeight() or 0) + PAD
        c:SetHeight(h)
        c:Show()
        y = y + h + GAP
        return c
    end
    -- A frame of the page's own (a form...) in the flow, full width: it scrolls
    -- with the cards and never covers them (docs/UI.md 4).
    function scroll:Place(f, h)
        f:SetParent(child)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", 0, -y)
        f:SetWidth(width())
        f:SetHeight(h)
        f:Show()
        y = y + h + GAP
    end
    -- keep: the same content redrawn (a pick, new data) stays where it was scrolled; false = back to the top.
    -- Left out: it stays when the boxes are the same ones as before (same titles).
    function scroll:Finish(keep)
        for i = used + 1, #pool do pool[i]:Hide() end
        child:SetWidth(width())
        child:SetHeight(math.max(10, y))
        local bar = scroll.ScrollBar
        if type(bar) == "table" and bar.SetShown then bar:SetShown(y > (scroll:GetHeight() or 0)) end
        local now = table.concat(titles, "\n")
        if keep == nil then keep = now == shownTitles end
        shownTitles = now
        W.KeepScroll(self, y, keep)
    end
    return scroll
end

----------------------------------------------------------------------
-- Friends of the guild: the guides in a window of their own (Kawa,
-- 2026-12-13). Reading only: the shipped guides (and, for a player in
-- another guild, their own guild's notes).
----------------------------------------------------------------------
local win
local function buildWindow()
    local f = CreateFrame("Frame", "AngryOwlNestGuides", UIParent)
    f:SetSize(980, 640)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f:SetPoint("CENTER")
    W.Surface(f, "surface", "lg")
    W.Border(f, "goldDeep", "lg")
    table.insert(UISpecialFrames, "AngryOwlNestGuides")
    local title = W.Text(f, "display", "gold")
    title:SetPoint("TOPLEFT", 16, -12)
    title:SetText(L["Raid and dungeon guides"])
    local close = W.Button(f, "X", "ghost", function() f:Hide() end)
    close:SetSize(26, 26)
    close:SetPoint("TOPRIGHT", -10, -10)

    local st = { open = {} }
    f.st = st
    local list
    local function fill()
        local items = {}
        for _, kind in ipairs({ "raid", "dungeon" }) do
            items[#items + 1] = { header = true, text = kind == "raid" and L["RAIDS"] or L["DUNGEONS"] }
            for _, inst in ipairs(ns.Guides.Instances()) do
                if inst.kind == kind then
                    items[#items + 1] = inst
                    if st.open[inst.id] then for _, b in ipairs(inst.bosses) do items[#items + 1] = b end end
                end
            end
        end
        list:SetItems(items)
        local p = st.selected and ns.Guides.Get(st.selected)
        f.title2:SetText(p and p.name or "")
        local warn = p and p.unverified and (L["Notes gathered from the first kills and the game files ("]
            .. p.unverified .. L["). Check in game."]) or nil
        f.cards.warning = warn
        f.cards:Render(p, warn)
        f.empty:SetShown(p == nil)
    end
    f.Fill = fill
    local function pick(id)
        local p = ns.Guides.Get(id)
        if not p then return end
        if p.kind ~= "boss" then st.open[p.id] = true end
        st.selected = id
        fill()
    end
    list = W.List(f, 24, function(row)
        row.label = W.Text(row, "body")
        row.label:SetPoint("LEFT", 6, 0)
        row.label:SetPoint("RIGHT", -6, 0)
        row:SetScript("OnClick", function(self)
            local it = self.item
            if not it or it.header then return end
            if it.kind ~= "boss" then st.open[it.id] = not (st.selected == it.id and st.open[it.id]) end
            st.selected = it.id
            fill()
        end)
    end, function(row, it)
        if it.header then
            row.label:SetText(Theme.Hex("gold", it.text))
        elseif it.kind == "boss" then
            row.label:SetText("     " .. it.name)
        else
            row.label:SetText((st.open[it.id] and "- " or "+ ") .. it.name)
        end
        row.label:SetTextColor(Theme.Color(it.id and it.id == st.selected and "goldBright" or "ink"))
    end)
    list:SetPoint("TOPLEFT", 16, -52)
    list:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", 246, 16)
    f.title2 = W.Text(f, "title", "gold")
    f.title2:SetPoint("TOPLEFT", list, "TOPRIGHT", 16, 0)
    f.cards = GuideReader.Cards(f, pick)
    f.cards:SetPoint("TOPLEFT", f.title2, "BOTTOMLEFT", 0, -10)
    f.cards:SetPoint("BOTTOMRIGHT", -32, 16)
    f.empty = W.Text(f, "body", "inkMuted", "CENTER")
    f.empty:SetPoint("CENTER", f.cards, "CENTER")
    f.empty:SetText(L["Pick a raid or a dungeon on the left."])
    f:SetScript("OnShow", fill)
    f:Hide()
    return f
end

function GuideReader.ShowWindow(id)
    if not win then win = buildWindow() end
    if id then win.st.selected = id end
    win:Show()
    win.Fill()
end
