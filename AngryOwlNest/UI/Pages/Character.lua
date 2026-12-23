----------------------------------------------------------------------
-- Angry Owl Nest - Me > My characters (redrawn 0.27.0, Kawa 2026-12-15)
--
--   column 3: my characters, one card of buttons (class icon + name),
--             linked by the gold thread from the page column
--   column 4: the picked character in cards: who it is (portrait, level,
--             race, class, item level, gold, rank), Tags (Main is a tag:
--             one character at most, optional), Professions (game icons,
--             like the craft pages), Gear (item links, enchants), and my
--             nickname. No grey/white two-column grid any more.
-- Guild > Roster still uses ns.PlayerView (the guild's players).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L, Util = ns.Theme, ns.Widgets, ns.L, ns.Util
local GR = ns.GuideReader
local CharPage = {}
ns.CharPage = CharPage

local ui = { char = nil }
local PAD = 14
local DETAIL_MAX = 760

-- Profession icons, like Guild > Recipes (Crafting.lua LINE_ICONS).
local PROF_ICONS = {
    [129] = "Spell_Holy_SealOfSacrifice", [164] = "Trade_BlackSmithing", [165] = "INV_Misc_ArmorKit_17",
    [171] = "Trade_Alchemy", [185] = "INV_Misc_Food_15", [186] = "Trade_Mining", [197] = "Trade_Tailoring",
    [202] = "Trade_Engineering", [333] = "Trade_Engraving", [182] = "Trade_Herbalism", [393] = "INV_Misc_Pelt_Wolf_01",
    [356] = "Trade_Fishing",
}

local SLOT_NAMES = {
    [1] = "HEADSLOT", [2] = "NECKSLOT", [3] = "SHOULDERSLOT", [5] = "CHESTSLOT", [6] = "WAISTSLOT",
    [7] = "LEGSSLOT", [8] = "FEETSLOT", [9] = "WRISTSLOT", [10] = "HANDSSLOT", [11] = "FINGER0SLOT",
    [12] = "FINGER1SLOT", [13] = "TRINKET0SLOT", [14] = "TRINKET1SLOT", [15] = "BACKSLOT",
    [16] = "MAINHANDSLOT", [17] = "SECONDARYHANDSLOT", [18] = "RANGEDSLOT", [19] = "TABARDSLOT",
}
-- Slots an enchant is expected on (for the "no enchant" mark).
local ENCHANTABLE = { [1] = true, [3] = true, [5] = true, [7] = true, [8] = true, [9] = true, [10] = true,
    [15] = true, [16] = true }

local function className(class)
    return (LOCALIZED_CLASS_NAMES_MALE and class and LOCALIZED_CLASS_NAMES_MALE[class]) or class or "?"
end

local function itemInfo(item)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get then return nil end
    local ok, name, _, quality, ilvl, _, _, _, _, _, icon = pcall(get, item)
    if not ok then return nil end
    return name, quality, ilvl, icon
end

-- The enchant on an item, read from the item's own tooltip. Bug (Kawa
-- 2026-12-15: some enchants showed, others not): the old reader remembered
-- "no enchant line" for good when the item was not loaded yet, and only knew
-- the "Enchanted: " line. Now: the game's enchant line type first, then the
-- prefix; nothing is remembered until the tooltip had the item's lines.
local enchantNames = {}
function CharPage.EnchantName(link)
    if not link then return nil end
    if enchantNames[link] then return enchantNames[link] end
    local get = C_TooltipInfo and C_TooltipInfo.GetHyperlink
    if not get then return nil end
    local ok, data = pcall(get, link)
    if not (ok and type(data) == "table" and type(data.lines) == "table") then return nil end
    local prefix = type(ENCHANTED_TOOLTIP_LINE) == "string" and ENCHANTED_TOOLTIP_LINE:match("^(.-)%%s") or "Enchanted: "
    local T = Enum and Enum.TooltipDataLineType
    local want = T and (T.ItemEnchantmentPermanent or T.ItemEnchantment)
    for _, line in ipairs(data.lines) do
        local text = type(line) == "table" and line.leftText
        if type(text) == "string" and Util.Readable(text) and text ~= "" then
            local typed = want ~= nil and line.type == want
            if typed or text:sub(1, #prefix) == prefix then
                local name = text:sub(1, #prefix) == prefix and text:sub(#prefix + 1) or text
                enchantNames[link] = name
                return name
            end
        end
    end
    return nil
end

local function myPlayer()
    local me = ns.Characters.Me()
    return me and ns.Players.OfChar(me.key) or nil
end

----------------------------------------------------------------------
-- Column 3: my characters
----------------------------------------------------------------------
local function fillChars()
    local p = myPlayer()
    local items = {}
    local main = ns.Store.Account().main
    for _, key in ipairs(p and p.chars or {}) do
        local info = ns.Players.CharInfo(key)
        local c = { Theme.ClassCoords(info.class) }
        items[#items + 1] = { key = key, name = info.name or key, icon = Theme.CLASS_ICONS,
            coords = #c == 4 and c or nil,
            tip = string.format(L["level %s"], tostring(info.level or "?")) .. "  " .. className(info.class)
                .. (key == main and ("\n" .. L["Main"]) or "") }
    end
    local found = false
    for _, it in ipairs(items) do if it.key == ui.char then found = true end end
    if not found then ui.char = (p and p.main) or (items[1] and items[1].key) end
    ui.col:Fill(items, ui.char)
end

----------------------------------------------------------------------
-- Column 4: the character, in cards
----------------------------------------------------------------------
local function mkCard(h)
    local c = CreateFrame("Frame", nil, ui.page)
    W.Box(c, "glass", "lineGold", "md")
    c:SetHeight(h or 60)
    return c
end

local function heading(c, text)
    local t = W.Text(c, "heading", "gold")
    t:SetPoint("TOPLEFT", PAD, -12)
    t:SetText(text)
    return t
end

local function buildHeader()
    local c = mkCard(150)
    c.portrait = c:CreateTexture(nil, "ARTWORK")
    c.portrait:SetSize(64, 64)
    c.portrait:SetPoint("TOPLEFT", PAD, -PAD)
    c.face = c:CreateTexture(nil, "ARTWORK", nil, 1)
    c.face:SetAllPoints(c.portrait)
    c.face:Hide()
    if c.CreateMaskTexture and c.face.AddMaskTexture then
        pcall(function()
            local m = c:CreateMaskTexture()
            m:SetAllPoints(c.face)
            m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            c.face:AddMaskTexture(m)
        end)
    end
    c.name = W.Text(c, "title", "gold")
    c.name:SetPoint("TOPLEFT", c.portrait, "TOPRIGHT", 14, -4)
    c.badge = W.Text(c, "label", "goldBright")
    c.badge:SetPoint("LEFT", c.name, "RIGHT", 10, 0)
    c.line = W.Text(c, "body", "ink")
    c.line:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -6)
    c.line2 = W.Text(c, "small", "inkMuted")
    c.line2:SetPoint("TOPLEFT", c.line, "BOTTOMLEFT", 0, -4)
    -- Small stat cards in a row (item level, gold, rank, where, add-on).
    c.stats = {}
    for i = 1, 4 do
        local s = CreateFrame("Frame", nil, c)
        W.Box(s, "panel", "line", "md")
        s:SetSize(150, 46)
        s:SetPoint("TOPLEFT", PAD + (i - 1) * 158, -88)
        s.k = W.Text(s, "label", "inkMuted")
        s.k:SetPoint("TOPLEFT", 10, -7)
        s.v = W.Text(s, "heading", "ink")
        s.v:SetPoint("TOPLEFT", s.k, "BOTTOMLEFT", 0, -3)
        s.v:SetPoint("RIGHT", -8, 0)
        s.v:SetJustifyH("LEFT")
        s.v:SetWordWrap(false)
        c.stats[i] = s
    end
    return c
end

local function fillHeader(c, key)
    local info = ns.Players.CharInfo(key)
    local me = ns.Characters.Me()
    if me and me.key == key and SetPortraitTexture and pcall(SetPortraitTexture, c.face, "player") then
        c.face:Show(); c.portrait:Hide()
    else
        c.face:Hide()
        c.portrait:SetTexture(Theme.CLASS_ICONS)
        c.portrait:SetTexCoord(Theme.ClassCoords(info.class))
        c.portrait:Show()
    end
    c.name:SetText(Theme.ClassText(info.class, info.name or key))
    c.badge:SetText(ns.Store.Account().main == key and ("|TInterface\\Icons\\INV_Crown_01:14:14|t " .. L["MAIN"]) or "")
    c.line:SetText(string.format(L["Level %s"], tostring(info.level or "?")) .. "  "
        .. (info.race and (info.race .. " ") or "") .. className(info.class))
    c.line2:SetText((info.online and Theme.Hex("success", L["online"]) .. (info.zone and ("  -  " .. info.zone) or "")
        or Theme.Hex("muted", L["offline"])) .. "  -  " .. string.format(L["updated %s"], W.Ago(info.updated)))
    local stats = {
        { L["ITEM LEVEL"], info.il and tostring(info.il) or "-" },
        { L["GOLD"], info.gold and ns.Economy.Money(info.gold) or Theme.Hex("muted", L["not shared"]) },
        { L["GUILD RANK"], info.rankName or (info.inGuild and "?" or L["not in the guild"]) },
        { L["ADD-ON"], info.hasAddon and Theme.Hex("success", L["installed"]) or Theme.Hex("muted", L["not installed"]) },
    }
    for i, s in ipairs(c.stats) do s.k:SetText(stats[i][1]); s.v:SetText(stats[i][2]) end
end

local function buildTags()
    local c = mkCard(150)
    heading(c, L["TAGS"])
    c.hint = W.Text(c, "small", "inkMuted")
    c.hint:SetPoint("TOPLEFT", PAD, -36)
    c.hint:SetPoint("RIGHT", -PAD, 0)
    c.hint:SetJustifyH("LEFT")
    c.hint:SetWordWrap(true)
    c.hint:SetText(L["What this character is for. Main (one at most, optional): the guild sees all your characters under its name."])
    c.btns = {}
    local list = { "main" }
    for _, t in ipairs(ns.Characters.TAGS) do list[#list + 1] = t end
    for i, tag in ipairs(list) do
        local b = W.Button(c, tag == "main" and L["Main"] or ns.Characters.TagLabel(tag), "ghost", function()
            if not ui.char then return end
            -- A pick (Kawa 2026-12-17): Save my character applies it.
            local d = ui.tagDraft
            if not (d and d.key == ui.char) then
                d = { key = ui.char, on = {} }
                for _, t in ipairs(ns.Characters.Tags(ui.char)) do d.on[t] = true end
                d.on.main = ns.Store.Account().main == ui.char
                ui.tagDraft = d
            end
            d.on[tag] = not d.on[tag] or nil
            d.dirty = true
            CharPage.Fill()
        end)
        b.tag = tag
        b:SetSize(124, 28)
        local col, row = (i - 1) % 5, math.floor((i - 1) / 5)
        b:SetPoint("TOPLEFT", PAD + col * 132, -66 - row * 36)
        c.btns[#c.btns + 1] = b
    end
    return c
end

local function fillTags(c, key)
    local on = {}
    local d = ui.tagDraft
    if d and d.key == key then
        on = d.on
    else
        ui.tagDraft = nil
        for _, t in ipairs(ns.Characters.Tags(key)) do on[t] = true end
        on.main = ns.Store.Account().main == key
    end
    for _, b in ipairs(c.btns) do
        local label = b.tag == "main" and L["Main"] or ns.Characters.TagLabel(b.tag)
        b.label:SetText(W.Tick(on[b.tag], label))
        b:SetBorderColor(on[b.tag] and "gold" or "line")
    end
end

-- My specs (Kawa 2026-12-17): pick 1 or 2 talent trees by hand, main spec first.
-- The roster's level 60 summary counts them. A pick is a draft; Save my character sends it.
local SPECS_H = 122
local function buildSpecs()
    local c = mkCard(SPECS_H)
    heading(c, L["SPECS (PICK 1 OR 2)"])
    c.hint = W.Text(c, "small", "inkMuted")
    c.hint:SetPoint("TOPLEFT", PAD, -36)
    c.hint:SetPoint("RIGHT", -PAD, 0)
    c.hint:SetJustifyH("LEFT")
    c.hint:SetWordWrap(true)
    c.hint:SetText(L["The first one you pick is your main spec: Guild > Roster counts its role."])
    c.btns = {}
    for i = 1, 3 do
        local b = W.Button(c, "", "ghost", function()
            if not ui.char then return end
            local d = ui.specDraft
            if not (d and d.key == ui.char) then
                d = { key = ui.char, list = ns.Characters.Specs(ui.char) }
                ui.specDraft = d
            end
            local out, had = {}, false
            for _, t in ipairs(d.list) do if t == i then had = true else out[#out + 1] = t end end
            if not had then
                out[#out + 1] = i
                if #out > ns.Characters.MAX_SPECS then table.remove(out, 1) end   -- the oldest pick drops
            end
            d.list, d.dirty = out, true
            CharPage.Fill()
        end)
        b:SetSize(160, 28)
        b:SetPoint("TOPLEFT", PAD + (i - 1) * 168, -60)
        b.tree = i
        c.btns[i] = b
    end
    c.state = W.Text(c, "small", "inkMuted")
    c.state:SetPoint("TOPLEFT", PAD, -98)
    return c
end

local function fillSpecs(c, key)
    local d = ui.specDraft
    if not (d and d.key == key) then ui.specDraft, d = nil, nil end
    local list = d and d.list or ns.Characters.Specs(key)
    local class = ns.Players.CharInfo(key).class
    local names = ns.Characters.TREE_NAMES[class or ""] or {}
    for i, b in ipairs(c.btns) do
        local pos
        for p, t in ipairs(list) do if t == i then pos = p end end
        local name = L[names[i] or "?"] or names[i] or "?"
        b.label:SetText(W.Tick(pos ~= nil, pos == 1 and #list > 1 and (name .. " " .. L["(main)"]) or name))
        b:SetBorderColor(pos and "gold" or "line")
        b:SetShown(names[i] ~= nil)
    end
    c.state:SetText(#list == 0 and Theme.Hex("muted", L["Not picked: the add-on reads your talents."]) or "")
end

local PROF_ROW = 50
local function buildProfs()
    local c = mkCard(80)
    heading(c, L["PROFESSIONS"])
    c.rows = {}
    for i = 1, 6 do
        local r = CreateFrame("Frame", nil, c)
        W.Box(r, "panel", "line", "md")
        r:SetHeight(PROF_ROW - 6)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(28, 28)
        r.icon:SetPoint("LEFT", 8, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.name = W.Text(r, "heading")
        r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, 0)
        r.rank = W.Text(r, "small", "inkMuted", "RIGHT")
        r.rank:SetPoint("TOPRIGHT", -10, -7)
        r.bar = W.Bar(r)
        r.bar:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 2)
        r.bar:SetPoint("RIGHT", -10, 0)
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        r.col, r.row = col, row
        c.rows[i] = r
    end
    c.empty = W.Text(c, "body", "inkMuted")
    c.empty:SetPoint("TOPLEFT", PAD, -40)
    c.empty:SetText(L["No professions known: log in on this character once."])
    return c
end

local function fillProfs(c, key, width)
    local profs = ns.Professions.Of(key) or {}
    local lines = ns.Util.SortedKeys(profs)
    local half = math.floor((width - 2 * PAD - 10) / 2)
    for i, r in ipairs(c.rows) do
        local line = lines[i]
        r:SetShown(line ~= nil)
        if line then
            local p = profs[line]
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", PAD + r.col * (half + 10), -40 - r.row * PROF_ROW)
            r:SetWidth(half)
            r.icon:SetTexture("Interface\\Icons\\" .. (PROF_ICONS[tonumber(line)] or "INV_Misc_QuestionMark"))
            r.name:SetText(ns.Professions.LineName(line))
            r.rank:SetText(string.format(L["%d / %d  -  %d recipes"], p.rank or 0, p.max or 0, p.count or 0))
            r.bar:SetValue((p.max or 0) > 0 and p.rank / p.max or 0)
        end
    end
    c.empty:SetShown(#lines == 0)
    local rows = math.max(1, math.ceil(math.min(#lines, 6) / 2))
    c:SetHeight(40 + (#lines == 0 and 30 or rows * PROF_ROW) + 6)
end

local GEAR_ROW = 34
local function buildGear()
    local c = mkCard(80)
    heading(c, L["GEAR"])
    c.ilvl = W.Text(c, "small", "goldPale", "RIGHT")
    c.ilvl:SetPoint("TOPRIGHT", -PAD, -14)
    c.rows = {}
    for i = 1, 18 do
        local r = CreateFrame("Button", nil, c)
        W.Box(r, "panel", "line", "md")
        r:SetHeight(GEAR_ROW - 4)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(24, 24)
        r.icon:SetPoint("LEFT", 4, 0)
        r.il = W.Text(r, "small", "goldPale", "RIGHT")
        r.il:SetPoint("TOPRIGHT", -8, -3)
        r.name = W.Text(r, "body")
        r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 1)
        r.name:SetPoint("RIGHT", r.il, "LEFT", -6, 0)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.ench = W.Text(r, "small", "inkMuted")
        r.ench:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, -1)
        r.ench:SetPoint("RIGHT", -8, 0)
        r.ench:SetJustifyH("LEFT")
        r.ench:SetWordWrap(false)
        r:SetScript("OnEnter", function(self)
            if not self.link then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            pcall(GameTooltip.SetHyperlink, GameTooltip, self.link)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r:SetScript("OnClick", function(self)
            if self.link and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(self.link) end
        end)
        c.rows[i] = r
    end
    c.empty = W.Text(c, "body", "inkMuted")
    c.empty:SetPoint("TOPLEFT", PAD, -40)
    c.empty:SetText(L["No gear shared by this character yet."])
    return c
end

local function fillGear(c, key, width)
    local info = ns.Players.CharInfo(key)
    local items = {}
    for _, slot in ipairs(ns.Characters.SLOTS) do
        local g = info.gear and info.gear[slot]
        if g then items[#items + 1] = { slot = slot, g = g, link = ns.Characters.ItemLink(g) } end
    end
    local half = math.floor((width - 2 * PAD - 10) / 2)
    local perCol = math.ceil(#items / 2)
    local missing = 0
    for i, r in ipairs(c.rows) do
        local it = items[i]
        r:SetShown(it ~= nil)
        r.link = it and it.link
        if it then
            local col = i <= perCol and 0 or 1
            local row = col == 0 and (i - 1) or (i - 1 - perCol)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", PAD + col * (half + 10), -40 - row * GEAR_ROW)
            r:SetWidth(half)
            local name, quality, ilvl, icon = itemInfo(it.link)
            r.icon:SetTexture(icon or 134400)
            local cr, cg, cb = Theme.QualityColor(quality or it.g.q)
            r.name:SetText(name or ("item " .. it.g.id))
            r.name:SetTextColor(cr, cg, cb)
            r.il:SetText(tostring(it.g.il or ilvl or ""))
            local slotName = _G[SLOT_NAMES[it.slot]] or ""
            if ENCHANTABLE[it.slot] then
                local en = it.g.e and CharPage.EnchantName(it.link)
                if not it.g.e then missing = missing + 1 end
                r.ench:SetText(Theme.Hex("muted", slotName .. "  ")
                    .. (it.g.e and Theme.Hex("success", en or L["enchanted"]) or Theme.Hex("danger", L["no enchant"])))
            else
                r.ench:SetText(Theme.Hex("muted", slotName))
            end
        end
    end
    c.empty:SetShown(#items == 0)
    c.ilvl:SetText(#items > 0 and ((info.il and string.format(L["item level %d"], info.il) or "")
        .. (missing > 0 and Theme.Hex("danger", "   " .. string.format(L["%d without enchant"], missing)) or "")) or "")
    c:SetHeight(40 + (#items == 0 and 30 or perCol * GEAR_ROW) + 8)
end

local function buildNick()
    local c = mkCard(92)
    heading(c, L["MY NICKNAME"])
    c.input = W.Input(c, L["What the guild calls you"], 220)
    c.input:SetPoint("TOPLEFT", PAD, -40)
    if c.input.SetMaxLetters then c.input:SetMaxLetters(ns.Characters.NICK_MAX) end
    c.input:SetScript("OnTextChanged", function(_, user)
        if user then ui.nickDraft = true; CharPage.SyncSave() end
    end)
    local h = W.Text(c, "small", "inkMuted")
    h:SetPoint("LEFT", c.input, "RIGHT", 12, 0)
    h:SetPoint("RIGHT", -PAD, 0)
    h:SetJustifyH("LEFT")
    h:SetWordWrap(true)
    h:SetText(L["Shown next to your characters in the roster and sign-ups."])
    return c
end

-- One Save for the tags, the specs and the nickname (Kawa 2026-12-23): in a bar
-- under the cards, which scroll; the bar does not.
local function buildSave(page)
    local bar = W.ActionBar(page, L["Save my character"], function(self)
        local t, sp = ui.tagDraft, ui.specDraft
        if t and t.dirty and t.key == ui.char then
            local wantMain = t.on.main == true
            if wantMain ~= (ns.Store.Account().main == t.key) then ns.Characters.SetMain(wantMain and t.key or nil) end
            local have = {}
            for _, x in ipairs(ns.Characters.Tags(t.key)) do have[x] = true end
            for _, x in ipairs(ns.Characters.TAGS) do
                if (have[x] or false) ~= (t.on[x] or false) then ns.Characters.ToggleTag(x, t.key) end
            end
        end
        if sp and sp.dirty and sp.key == ui.char then ns.Characters.SetSpecs(sp.key, sp.list) end
        if ui.nickDraft then ns.Characters.SetNick(ui.nick.input:GetText()) end
        ui.tagDraft, ui.specDraft, ui.nickDraft = nil, nil, nil
        if ui.nick.input.ClearFocus then ui.nick.input:ClearFocus() end
        self:Confirm()
        ui.state:SetText(Theme.Hex("success", L["Saved."]))
        CharPage.Fill()
    end)
    ui.save, ui.state = bar.save, bar.state
    return bar
end

function CharPage.SyncSave()
    local t, sp = ui.tagDraft, ui.specDraft
    local dirty = (t and t.dirty) or (sp and sp.dirty) or ui.nickDraft
    ui.save:SetDisabled(not dirty)
    if dirty then ui.state:SetText(Theme.Hex("goldBright", L["Not saved yet: click Save my character."])) end
end

-- Tags, specs and the small stat cards on the width there is: fewer per line in a
-- small window, never out of the card.
local function fitCards(width)
    local sw = math.min(150, math.floor((width - 2 * PAD - 24) / 4))
    for i, s in ipairs(ui.header.stats) do
        s:SetWidth(sw)
        s:SetPoint("TOPLEFT", PAD + (i - 1) * (sw + 8), -88)
    end
    local t = ui.tags
    local cols = math.max(2, math.min(5, math.floor((width - 2 * PAD + 8) / 132)))
    for i, b in ipairs(t.btns) do
        b:SetPoint("TOPLEFT", PAD + ((i - 1) % cols) * 132, -66 - math.floor((i - 1) / cols) * 36)
    end
    t.tagRows = math.ceil(#t.btns / cols)
    local bw = math.min(160, math.floor((width - 2 * PAD - 16) / 3))
    for i, b in ipairs(ui.specs.btns) do
        b:SetWidth(bw)
        b:SetPoint("TOPLEFT", PAD + (i - 1) * (bw + 8), -60)
    end
end

function CharPage.Fill()
    if not ui.col then return end
    fillChars()
    local key = ui.char
    ui.none:SetShown(key == nil)
    ui.stack:SetShown(key ~= nil)
    ui.bar:SetShown(key ~= nil)
    if not key then ui.thread:Link(nil, nil) return end
    local width = math.min(DETAIL_MAX, math.max(400, (ui.stack:GetWidth() or 0) - 22))
    fitCards(width)
    ui.stack:Begin()
    fillHeader(ui.header, key)
    ui.stack:Place(ui.header, 150)
    fillTags(ui.tags, key)
    ui.stack:Place(ui.tags, 66 + (ui.tags.tagRows or 2) * 36 + 4)
    fillSpecs(ui.specs, key)
    ui.stack:Place(ui.specs, SPECS_H)
    fillGear(ui.gear, key, width)
    ui.stack:Place(ui.gear, ui.gear:GetHeight())
    fillProfs(ui.profs, key, width)
    ui.stack:Place(ui.profs, ui.profs:GetHeight())
    if not ui.nickDraft and not ui.nick.input:HasFocus() then ui.nick.input:SetText(ns.Characters.Nick() or "") end
    ui.stack:Place(ui.nick, 92)
    ui.stack:Finish(ui.shownChar == key)
    ui.shownChar = key
    CharPage.SyncSave()
    CharPage.Link()
end

-- The gold thread: picked character -> its card, while the card is in view.
function CharPage.Link()
    local picked
    for _, b in ipairs(ui.col.buttons) do if b:IsShown() and b.key == ui.char then picked = b end end
    local top, sTop = ui.header:GetTop(), ui.stack:GetTop()
    local inView = not (top and sTop) or top <= sTop + 40
    ui.thread:Link(picked, inView and ui.header or nil)
end

local function build(page)
    ui.page = page
    ui.col = W.IconColumn(page, function(key)
        ui.char = key
        CharPage.Fill()
    end)
    ui.col:SetPoint("TOPLEFT", 0, 0)
    ui.col:SetPoint("BOTTOMLEFT", 0, 0)
    ui.stack = GR.Stack(page)
    ui.stack:SetPoint("TOPLEFT", ui.col, "TOPRIGHT", W.COL_GAP, 0)
    ui.bar = buildSave(page)
    ui.bar:SetPoint("BOTTOMLEFT", ui.col, "BOTTOMRIGHT", W.COL_GAP, 8)
    ui.stack:SetPoint("BOTTOMLEFT", ui.bar, "TOPLEFT", 0, 8)
    local function fit()
        local w = math.max(420, math.min(DETAIL_MAX + 22, (page:GetWidth() or 0) - (ui.col:GetWidth() or 0) - W.COL_GAP))
        ui.stack:SetWidth(w)
        ui.bar:SetWidth(w - 22)
    end
    page:HookScript("OnSizeChanged", function()
        fit()
        if ui.nick and page:IsVisible() then ns.Coalesce("chars.fit", 0.1, CharPage.Fill) end
    end)
    fit()
    ui.header = buildHeader()
    ui.tags = buildTags()
    ui.specs = buildSpecs()
    ui.gear = buildGear()
    ui.profs = buildProfs()
    ui.nick = buildNick()
    ui.thread = W.GoldThread(page)
    ui.none = W.Text(page, "body", "inkMuted")
    ui.none:SetPoint("TOPLEFT", ui.col, "TOPRIGHT", W.COL_GAP, -10)
    ui.none:SetText(L["Your characters show here once the add-on has seen them."])
    ui.stack:HookScript("OnVerticalScroll", function() ns.Coalesce("chars.thread", 0.05, CharPage.Link) end)
    local function redraw() if page:IsVisible() then ns.Coalesce("chars.page", 0.5, CharPage.Fill) end end
    ns.Bus.On("GET_ITEM_INFO_RECEIVED", redraw)
    ns.Bus.On("Replica.Changed", function(_, kind) if kind == "char" or kind == "prof" then redraw() end end)
end

ns.Window.AddPage({ section = "character", key = "mine", title = "My characters", order = 3,
    build = build, show = function(_, args)
        if args and args.char then ui.char = args.char end
        CharPage.Fill()
    end })
