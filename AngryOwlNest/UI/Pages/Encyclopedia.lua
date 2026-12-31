----------------------------------------------------------------------
-- Angry Owl Nest - Encyclopedia > Spells, Macros, Hunter pets (D54)
-- Spells and Macros: a class column on the left, as in Guild recipes (D63).
-- (Encyclopedia > Raids and Dungeons are UI/Pages/Guides.lua.)
--   Spells       pick a class: every spell the guild's games have shown for it.
--   Macros       pick a class: our macros, in your game's language; copy or make.
--   Hunter pets  pet skills, ranks, and the beasts that teach them.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local Enc = ns.Encyclopedia
local GR = ns.GuideReader

local function myClass()
    local _, c = UnitClass("player")
    return c
end

local function className(class)
    local names = LOCALIZED_CLASS_NAMES_MALE
    local n = names and names[class]
    return n or (class:sub(1, 1) .. class:sub(2):lower())
end

-- The class column on the left: one icon button per class, the game's own
-- class icons (W.IconColumn, the same as Crafting > Guild recipes). :Select(class)
local function classPicker(parent, onPick)
    local col = W.IconColumn(parent, onPick)
    col:SetPoint("TOPLEFT", 0, 0)
    col:SetPoint("BOTTOMLEFT", 0, 0)
    function col:Select(class)
        local items = {}
        for _, c in ipairs(Enc.CLASSES) do
            local l, r, t, b = Theme.ClassCoords(c)
            items[#items + 1] = { key = c, name = className(c), icon = Theme.CLASS_ICONS, coords = { l, r, t, b } }
        end
        self:Fill(items, class)
    end
    return col
end

local function spellTooltip(self)
    if not (self.item and self.item.id) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(self.item.id) else GameTooltip:SetText(self.item.name) end
    GameTooltip:Show()
end

----------------------------------------------------------------------
-- Spells
----------------------------------------------------------------------
local sp = { class = nil, text = "" }

local function fillSpells()
    sp.picker:Select(sp.class)
    local q = ns.Util.Lower(sp.text)
    local items = {}
    for _, s in ipairs(Enc.ClassSpells(sp.class)) do
        if q == "" or ns.Util.Lower(s.name):find(q, 1, true) then items[#items + 1] = s end
    end
    sp.list:SetItems(items)
    sp.title:SetText(Theme.ClassText(sp.class, className(sp.class)) .. "  "
        .. Theme.Hex("muted", string.format(L["%d spells"], #items)))
    sp.empty:SetShown(#items == 0)
end

local function buildSpells(page)
    sp.picker = classPicker(page, function(c) sp.class = c; fillSpells() end)
    sp.search = W.Input(page, L["Search a spell"], 220)
    sp.search:SetPoint("TOPLEFT", sp.picker, "TOPRIGHT", W.COL_GAP + 6, -6)
    sp.search:SetScript("OnTextChanged", function(self) sp.text = self:GetText() or ""; fillSpells() end)
    W.InCard(sp.search)
    sp.title = W.Text(page, "heading", "gold")
    sp.title:SetPoint("TOPLEFT", sp.search, "BOTTOMLEFT", -6, -18)
    local note = W.Text(page, "small", "inkMuted")
    note:SetPoint("TOPLEFT", sp.title, "BOTTOMLEFT", 0, -4)
    note:SetPoint("RIGHT", -16, 0)
    note:SetWordWrap(true)
    note:SetText(L["Read from the game: each member's addon reads its own spellbook and the guild shares it. Hover a spell for its tooltip."])
    local sp_listCard = W.Card(page)          -- the list sits in a card (docs/UI.md 5)
    sp.list = W.List(sp_listCard, 30, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(24, 24)
        row.icon:SetPoint("LEFT", 4, 0)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.rank = W.Text(row, "small", "inkMuted")
        row.rank:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
        row.lvl = W.Text(row, "small", "goldPale", "RIGHT")
        row.lvl:SetPoint("RIGHT", -8, 0)
        row:SetScript("OnEnter", spellTooltip)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnClick", function(self) if self.item then W.ShiftLink(nil, self.item.id, self.item.name) end end)
    end, function(row, s)
        row.icon:SetTexture(Enc.SpellIcon(s.id))
        row.name:SetText(s.name)
        row.rank:SetText(Enc.SpellRank(s.id))
        row.lvl:SetText(s.lvl > 0 and string.format(L["Level %d"], s.lvl) or "")
    end)
    sp_listCard:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -10)
    sp_listCard:SetPoint("BOTTOMRIGHT", -16, 12)
    sp.list:SetPoint("TOPLEFT", 8, -8)
    sp.list:SetPoint("BOTTOMRIGHT", -8, 8)
    sp.empty = W.Text(page, "body", "inkMuted", "CENTER")
    sp.empty:SetPoint("CENTER", sp.list, "CENTER")
    W.FitWidth(sp.empty, 420)
    sp.empty:SetWordWrap(true)
    sp.empty:SetText(L["No spell known yet for this class. It fills in by itself when a guildmate of this class logs in with the addon (two minutes after login)."])
    ns.Bus.On("Encyclopedia.Changed", function()
        if ns.Window.Current() == "encyclopedia/spells" then fillSpells() end
    end)
end

local function showSpells()
    sp.class = sp.class or myClass() or "WARRIOR"
    if Enc.Scan then pcall(Enc.Scan) end
    fillSpells()
end

----------------------------------------------------------------------
-- Drill-down columns (docs/UI.md, Kawa 2026-12-14): column 1 picks (class,
-- pet family), column 2 lists what it holds (macro categories, pet skills),
-- a thin gold thread links the two picks, column 3 shows the items.
----------------------------------------------------------------------
local COL2_W = W.ICON_COLUMN_W          -- same size as every nav column (docs/UI.md)
local THREAD_GAP = W.COL_GAP          -- one gap between columns (docs/UI.md 4)

local GoldThread = W.GoldThread        -- the drill-down gold thread (UI/Widgets.lua)

local function pickedButton(col, key)
    for _, b in ipairs(col.buttons or {}) do if b:IsShown() and b.key == key then return b end end
end

----------------------------------------------------------------------
-- Macros: classes -> categories -> macro cards; the picked macro opens
-- right under its card (text, Make, Copy). Nothing docked at the bottom.
----------------------------------------------------------------------
local mc = { class = nil, selected = nil, cat = nil }
local EVERY = "Every class"
local CARD_H, CARD_MIN_W, MGAP, DETAIL_MIN = 54, 220, 6, 130     -- detail: at least the buttons' height
local ACT_W = 170                -- the detail card's action column (Make + ?, Copy, result)

local function macrosOf(class, cat)
    local out = {}
    if cat == EVERY then
        for _, m in ipairs(ns.MacroData.macros.ALL) do out[#out + 1] = m end
        return out
    end
    for _, m in ipairs(ns.MacroData.macros[class] or {}) do if m.c == cat then out[#out + 1] = m end end
    return out
end

local function catIcon(cat)
    if cat == EVERY then return "Interface\\Icons\\INV_Misc_Book_09" end
    return "Interface\\Icons\\" .. (ns.MacroData.CATEGORY_ICONS[cat] or "INV_Misc_QuestionMark")
end

local function fillMacroDetail()
    local m = mc.selected
    local d = mc.detail
    d:SetShown(m ~= nil)
    if not m then return end
    local text, missing = Enc.MacroText(m)
    d.icon:SetTexture(Enc.MacroIcon(m))
    d.title:SetText(m.t .. Theme.Hex("muted", "   " .. string.format(L["%d / %d characters"], #text, Enc.MACRO_MAX)))
    d.desc:SetText(L[m.d])
    d.body:SetText(text)
    d.warn:SetText(#missing > 0 and Theme.Hex("danger", L["Not in this game: "] .. table.concat(missing, ", ")) or "")
    d.status:SetText("")
end

-- The detail card's height for a card width w, measured from its texts
-- (Kawa 2026-12-14: a fixed height let a long text spill over the cards below).
-- Left: icon + title, the description, the macro text box; right: the buttons.
local function detailHeight(w)
    local d = mc.detail
    local right = ACT_W + 24                 -- the action column + 12 px each side
    local tw = math.max(120, w - 12 - 28 - 10 - right)
    d.desc:SetWidth(tw)
    d.body:SetWidth(math.max(100, w - 12 - right - 16))
    local descH = d.desc:GetStringHeight() or 14
    local bodyH = d.body:GetStringHeight() or 60
    local boxTop = math.max(10 + 28, 10 + 21 + descH) + 10
    d.box:ClearAllPoints()
    d.box:SetPoint("TOPLEFT", 12, -boxTop)
    d.box:SetPoint("RIGHT", -right, 0)
    d.box:SetHeight(bodyH + 14)
    return math.max(DETAIL_MIN, boxTop + bodyH + 14 + 26)
end

-- Lay the macro cards out in rows; the detail card goes right under the
-- row of the picked macro, the rows after it move down.
local function layoutMacros()
    local box = mc.cardsBox
    -- Calm resizing: the cards keep a fixed top-left anchor and at most 3 per row.
    local w = math.min((mc.scroll:GetWidth() or 0) - 24, 3 * 280 + 2 * MGAP)
    if w < CARD_MIN_W then w = CARD_MIN_W end
    box:SetWidth(w)
    local cols = math.max(1, math.floor((w + MGAP) / (CARD_MIN_W + MGAP)))
    local cw = math.floor((w - MGAP * (cols - 1)) / cols)
    local list = mc.list or {}
    local DETAIL_H = mc.selected and detailHeight(w) or DETAIL_MIN
    local y, pickedRow = 0, nil
    for i, c in ipairs(mc.cards) do
        local m = list[i]
        c:SetShown(m ~= nil)
        if m then
            local r, col = math.floor((i - 1) / cols), (i - 1) % cols
            if col == 0 and i > 1 then
                y = y + CARD_H + MGAP
                if pickedRow == r - 1 then y = y + DETAIL_H + MGAP end
            end
            c:ClearAllPoints()
            c:SetSize(cw, CARD_H)
            c:SetPoint("TOPLEFT", col * (cw + MGAP), -y)
            if m == mc.selected then pickedRow = r end
        end
    end
    local bottom = #list > 0 and (y + CARD_H + MGAP) or 0
    mc.detail:ClearAllPoints()
    if pickedRow then
        local top = (pickedRow + 1) * (CARD_H + MGAP)
        mc.detail:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -top)
        mc.detail:SetPoint("RIGHT", box, "RIGHT")
        mc.detail:SetHeight(DETAIL_H)
        if pickedRow == math.floor((#list - 1) / cols) then bottom = bottom + DETAIL_H + MGAP end
    end
    box:SetHeight(math.max(10, bottom))
    -- Just opened low in the list: scroll so the whole detail card shows.
    if mc.reveal and pickedRow and mc.scroll.SetVerticalScroll then
        mc.reveal = false
        local top = (pickedRow + 1) * (CARD_H + MGAP)
        local view = mc.scroll:GetHeight() or 0
        local cur = mc.scroll:GetVerticalScroll() or 0
        if view > 0 and top + DETAIL_H > cur + view then
            if mc.scroll.UpdateScrollChildRect then mc.scroll:UpdateScrollChildRect() end
            mc.scroll:SetVerticalScroll(math.max(0, math.min(top + DETAIL_H - view + MGAP, bottom - view)))
        end
    end
    mc.linkCard()
end

-- The gold thread goes on to the open macro card (docs/UI.md 4: the whole
-- picked path, column 2 -> column 3), while that card is in view.
function mc.linkCard()
    -- To the open detail card (full width, its left edge on the column gap), so the
    -- thread never runs under another macro card (Kawa 2026-12-14).
    local card = mc.selected and mc.detail:IsShown() and mc.detail or nil
    local inView = false
    if card then
        local top, bottom = card.GetTop and card:GetTop(), card.GetBottom and card:GetBottom()
        local sTop, sBottom = mc.scroll:GetTop(), mc.scroll:GetBottom()
        -- the middle of the card is where the thread arrives
        local mid = top and bottom and (top + bottom) / 2
        inView = mid and sTop and sBottom and mid <= sTop - 4 and mid >= sBottom + 4 or false
    end
    mc.thread2:Link(pickedButton(mc.catCol, mc.cat), inView and card or nil)
end

local function macroCard(i)
    local c = mc.cards[i]
    if c then return c end
    c = CreateFrame("Button", nil, mc.cardsBox)
    W.Box(c, "glass", "line", "md")
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(32, 32)
    c.icon:SetPoint("LEFT", 10, 0)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.name = W.Text(c, "heading")
    c.name:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 10, 2)
    c.name:SetPoint("RIGHT", -8, 0)
    c.name:SetJustifyH("LEFT")
    c.sub = W.Text(c, "small", "inkMuted")
    c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3)
    c.sub:SetPoint("RIGHT", -8, 0)
    c.sub:SetJustifyH("LEFT")
    c.sub:SetWordWrap(false)
    c:SetScript("OnEnter", function(self) self:SetBorderColor("gold") end)
    c:SetScript("OnLeave", function(self) self:SetBorderColor(self.item == mc.selected and "gold" or "line") end)
    c:SetScript("OnClick", function(self)
        if not self.item then return end
        mc.selected = (mc.selected ~= self.item) and self.item or nil      -- a second click closes it
        mc.reveal = mc.selected ~= nil
        mc.fillCards()
    end)
    mc.cards[i] = c
    return c
end

function mc.fillCards()
    local list = mc.list or {}
    for i, m in ipairs(list) do
        local c = macroCard(i)
        c.item = m
        c.icon:SetTexture(Enc.MacroIcon(m))
        local _, missing = Enc.MacroText(m)
        c.name:SetText(m.t)
        c.name:SetTextColor(Theme.Color(#missing > 0 and "inkMuted" or "ink"))
        c.sub:SetText(L[m.d])
        c:SetBorderColor(m == mc.selected and "gold" or "line")
    end
    for i = #list + 1, #mc.cards do mc.cards[i].item = nil end
    fillMacroDetail()
    layoutMacros()
end

local function fillMacros()
    mc.picker:Select(mc.class)
    local cats = {}
    for _, cat in ipairs(ns.MacroData.CATEGORIES) do
        local n = #macrosOf(mc.class, cat)
        if n > 0 then cats[#cats + 1] = { key = cat, name = L[cat], icon = catIcon(cat), count = n } end
    end
    cats[#cats + 1] = { key = EVERY, name = L[EVERY], icon = catIcon(EVERY), count = #macrosOf(mc.class, EVERY) }
    local ok = false
    for _, c in ipairs(cats) do if c.key == mc.cat then ok = true end end
    if not ok then mc.cat = cats[1].key end
    mc.catCol:Fill(cats, mc.cat)
    mc.list = macrosOf(mc.class, mc.cat)
    local still = false
    for _, m in ipairs(mc.list) do if m == mc.selected then still = true end end
    if not still then mc.selected = nil end
    mc.fillCards()
    mc.thread:Link(pickedButton(mc.picker, mc.class), pickedButton(mc.catCol, mc.cat))
end

local function buildMacros(page)
    mc.cards = {}
    mc.thread = GoldThread(page)
    mc.thread2 = GoldThread(page)
    mc.picker = classPicker(page, function(c) mc.class = c; mc.selected = nil; fillMacros() end)
    mc.catCol = W.IconColumn(page, function(cat) mc.cat = cat; mc.selected = nil; fillMacros() end, COL2_W)
    mc.catCol.inner = true
    mc.catCol:SetPoint("TOPLEFT", mc.picker, "TOPRIGHT", THREAD_GAP, 0)
    mc.catCol:SetPoint("BOTTOMLEFT", mc.picker, "BOTTOMRIGHT", THREAD_GAP, 0)

    mc.scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    mc.scroll:SetPoint("TOPLEFT", mc.catCol, "TOPRIGHT", W.COL_GAP, 0)
    mc.scroll:SetPoint("BOTTOMRIGHT", -26, 8)
    mc.cardsBox = CreateFrame("Frame", nil, mc.scroll)
    mc.cardsBox:SetSize(400, 10)
    mc.scroll:SetScrollChild(mc.cardsBox)
    mc.scroll:SetScript("OnSizeChanged", function() layoutMacros() end)
    mc.scroll:HookScript("OnVerticalScroll", function() mc.linkCard() end)

    -- The picked macro: under its card, full width of the cards.
    local d = CreateFrame("Frame", nil, mc.cardsBox)
    W.Box(d, "glass", "lineGold", "md")
    d:Hide()
    mc.detail = d
    d.icon = d:CreateTexture(nil, "ARTWORK")
    d.icon:SetSize(28, 28)
    d.icon:SetPoint("TOPLEFT", 12, -10)
    d.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    d.title = W.Text(d, "title", "gold")
    d.title:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", 10, 0)
    d.title:SetPoint("RIGHT", -(ACT_W + 24), 0)
    d.title:SetJustifyH("LEFT")
    d.desc = W.Text(d, "small", "ink")
    d.desc:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -3)      -- width set by detailHeight()
    d.desc:SetJustifyH("LEFT")
    d.desc:SetWordWrap(true)
    d.make = W.Button(d, L["Make the macro"], "primary", function()
        if not mc.selected then return end
        local ok, err = Enc.MakeMacro(mc.selected)
        d.status:SetText(ok and Theme.Hex("success", L["Done: it is in your character's macros (Esc > Macros). Drag it to a bar."])
            or Theme.Hex("danger", L[err]))
    end)
    -- The actions: one column on the right, its own width (Kawa 2026-12-16: the
    -- buttons ran into the macro text). Make + ?, then Copy, then the result.
    d.rules = W.Button(d, "?", "ghost")
    d.rules:SetSize(28, 28)
    d.rules:SetPoint("TOPRIGHT", -12, -10)
    d.make:SetSize(ACT_W - 28 - 6, 28)
    d.make:SetPoint("RIGHT", d.rules, "LEFT", -6, 0)
    d.rules.tooltip = L["WOW FOREVER MACRO RULES"] .. "\n" .. L["One spell with a global cooldown per press. No rank needed: you cast your best rank (re-drag a spell "
        .. "from the spellbook after training). 255 characters at most. Shift/Ctrl/Alt pick another spell where the text says so."]
        .. "\n\n" .. L["Our own macros. Ideas cross-checked with kami-labs.fr (Kami, French, WoW Forever macros) and the game's macro rules."]
    d.copy = W.Button(d, L["Copy"], "ghost", function()
        if not mc.selected then return end
        W.CopyWindow(page, mc.selected.t, (Enc.MacroText(mc.selected)),
            L["The macro is selected: Ctrl+C, then paste it in a new macro (Esc > Macros)."])
    end)
    d.copy:SetSize(ACT_W, 28)
    d.copy:SetPoint("TOPRIGHT", d.rules, "BOTTOMRIGHT", 0, -6)
    d.status = W.Text(d, "small")
    d.status:SetPoint("TOPRIGHT", d.copy, "BOTTOMRIGHT", 0, -6)
    d.status:SetWidth(ACT_W)
    d.status:SetWordWrap(true)
    d.status:SetJustifyH("RIGHT")
    local box = CreateFrame("Frame", nil, d)      -- placed by detailHeight()
    W.Box(box, "surfaceSunken", "line", "md")
    d.box = box
    d.body = W.Text(box, "body", "ink")
    d.body:SetPoint("TOPLEFT", 8, -7)
    d.body:SetJustifyV("TOP")
    d.body:SetJustifyH("LEFT")
    d.body:SetWordWrap(true)
    d.warn = W.Text(d, "small")
    d.warn:SetPoint("BOTTOMLEFT", 12, 6)
end

local function showMacros()
    mc.class = mc.class or myClass() or "WARRIOR"
    fillMacros()
end

----------------------------------------------------------------------
-- Hunter pets (Kawa 2026-12-14, drill-down since 0.24.0): every pet family as a button with
-- its game icon; click one: the skills it can learn (spell icons), the ranks
-- and which beasts of that family teach them. "Skills" shows the old view,
-- one skill and every beast that teaches it.
----------------------------------------------------------------------
local pt = { mode = "families", family = nil, skill = nil, text = "" }

-- Families whose game icon we know (Ability_Hunter_Pet_*); others use Beast Taming.
local FAMILY_ICON = {
    Bat = "Bat", Bear = "Bear", Boar = "Boar", ["Carrion Bird"] = "Vulture", Cat = "Cat", Crab = "Crab",
    Crocolisk = "Crocolisk", Gorilla = "Gorilla", Hyena = "Hyena", Owl = "Owl", Raptor = "Raptor",
    Scorpid = "Scorpid", Spider = "Spider", Tallstrider = "TallStrider", Turtle = "Turtle",
    ["Wind Serpent"] = "WindSerpent", Wolf = "Wolf",
}
local function familyIcon(f)
    local k = FAMILY_ICON[f]
    return "Interface\\Icons\\" .. (k and ("Ability_Hunter_Pet_" .. k) or "Ability_Hunter_BeastTaming")
end

local function spellIcon(id)
    local t = Enc.SpellIcon and Enc.SpellIcon(id)
    return t or "Interface\\Icons\\Ability_Hunter_BeastTraining"
end

-- family -> { name, skills = { { sk, ranks = { { rank, lvl, beasts = {...} } } } } }, built once.
local families
local function buildFamilies()
    if families then return families end
    local by = {}
    for _, sk in ipairs(ns.PetSkillData.skills) do
        for _, r in ipairs(sk.r) do
            for _, b in ipairs(r.b) do
                local name, fam, rest = b:match("^(.-) %(([^,]+), (.*)%)$")
                if fam then
                    local f = by[fam]
                    if not f then f = { name = fam, skills = {}, idx = {} }; by[fam] = f end
                    local e = f.idx[sk.n]
                    if not e then e = { sk = sk, ranks = {}, ridx = {} }; f.idx[sk.n] = e; f.skills[#f.skills + 1] = e end
                    local re = e.ridx[r.rank]
                    if not re then re = { rank = r.rank, lvl = r.lvl, id = r.id, beasts = {} }; e.ridx[r.rank] = re; e.ranks[#e.ranks + 1] = re end
                    re.beasts[#re.beasts + 1] = name .. Theme.Hex("muted", " (" .. rest .. ")")
                end
            end
        end
    end
    families = {}
    for _, f in pairs(by) do
        table.sort(f.skills, function(a, b) return a.sk.n < b.sk.n end)
        for _, e in ipairs(f.skills) do table.sort(e.ranks, function(a, b) return a.rank < b.rank end) end
        families[#families + 1] = f
    end
    table.sort(families, function(a, b) return a.name < b.name end)
    return families
end

local function skillText(ranks, name)
    local parts = {}
    for _, r in ipairs(ranks) do
        -- Each rank is the game's own spell link: hover shows what it does.
        local head = W.SpellLink(r.id, (name or "") .. " " .. string.format(L["Rank %d"], r.rank))
            .. ((r.lvl or 0) > 0 and Theme.Hex("muted", "  " .. string.format(L["hunter level %d"], r.lvl)) or "")
        local lines = { head }
        local beasts = r.beasts or r.b or {}
        if #beasts == 0 then lines[#lines + 1] = Theme.Hex("muted", L["No beast known to teach it."]) end
        for _, b in ipairs(beasts) do lines[#lines + 1] = "  " .. b end
        if (r.more or 0) > 0 then lines[#lines + 1] = Theme.Hex("muted", "  " .. string.format(L["and %d more"], r.more)) end
        local warning = Enc.PET_WARNINGS[r.id]
        if warning then lines[#lines + 1] = "  " .. Theme.Hex("danger", L["Warning:"]) .. " " .. L[warning] end
        parts[#parts + 1] = table.concat(lines, "\n")
    end
    return table.concat(parts, "\n\n")
end

-- Warlock demons (Kawa 2026-12-14): same layout as the hunter pets. A demon:
-- how to get it (quest links), then every skill, every rank as a spell link,
-- the warlock level and the Grimoire (item link) that teaches it.
local function demonIcon(d)
    return spellIcon(d.spell)
end

local function demonText(d)
    local lines = { W.SpellLink(d.spell, d.name) .. Theme.Hex("muted", "  " .. string.format(L["warlock level %d"], d.lvl)) }
    lines[#lines + 1] = ""
    lines[#lines + 1] = Theme.Hex("gold", L["HOW TO GET IT"])
    for _, h in ipairs(d.how) do lines[#lines + 1] = W.LinkText(h, d.lvl) end
    if #d.skillList > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = Theme.Hex("gold", L["SKILLS"])
        for _, sk in ipairs(d.skillList) do
            local first = sk.r[1] and sk.r[1].id
            lines[#lines + 1] = ""
            lines[#lines + 1] = GR.Inline(spellIcon(first), 18) .. " " .. W.SpellLink(first, sk.n)
            for _, r in ipairs(sk.r) do
                local label = r.rank > 0 and (sk.n .. " " .. string.format(L["Rank %d"], r.rank)) or sk.n
                local how = r.item > 0
                    and (Theme.Hex("muted", string.format(L["warlock level %d"], r.lvl) .. ", ") .. W.ItemLink(r.item, "Grimoire of " .. sk.n .. (r.rank > 0 and (" (Rank " .. r.rank .. ")") or "")))
                    or Theme.Hex("muted", L["comes with the demon"])
                lines[#lines + 1] = "  " .. W.SpellLink(r.id, label) .. "  " .. how
            end
        end
        local faction = UnitFactionGroup and UnitFactionGroup("player")
        local where = ns.DemonTrainers[faction] or (ns.DemonTrainers.Horde .. "; " .. ns.DemonTrainers.Alliance)
        lines[#lines + 1] = ""
        lines[#lines + 1] = Theme.Hex("muted", string.format(L["Grimoires are sold by Demon Trainers: %s. Use one while the demon is out to teach it."], where))
    end
    return table.concat(lines, "\n")
end

local function fillPetDetail()
    local text, title, icon = nil, "", nil
    if pt.mode == "demons" then
        local d = pt.demon
        if d then title, icon, text = d.name, demonIcon(d), demonText(d) end
    elseif pt.mode == "families" then
        local f = pt.family
        if f then
            title, icon = f.name, familyIcon(f.name)
            local blocks = {}
            for _, e in ipairs(f.skills) do
                local id = e.ranks[1] and e.ranks[1].id
                blocks[#blocks + 1] = GR.Inline(spellIcon(id), 18) .. " " .. W.SpellLink(id, e.sk.n)
                    .. "\n" .. skillText(e.ranks, e.sk.n)
            end
            text = #blocks > 0 and table.concat(blocks, "\n\n\n") or L["No skill known for this family."]
        end
    elseif pt.skill then
        title, icon = pt.skill.n, spellIcon(pt.skill.r[1] and pt.skill.r[1].id)
        local first = pt.skill.r[1] and pt.skill.r[1].id
        text = GR.Inline(spellIcon(first), 18) .. " " .. W.SpellLink(first, pt.skill.n) .. "\n" .. skillText(pt.skill.r, pt.skill.n)
    end
    pt.none:SetText(pt.mode == "demons" and L["Pick a demon: how to get it, then every skill and rank, the warlock level and the Grimoire that teaches it."]
        or L["Pick a pet family: the skills it can learn, their ranks, and which beasts teach them (levels, zone). Tame one, use the skill, then teach it at the Beast Training."])
    pt.none:SetShown(text == nil)
    pt.title:SetText(title)
    pt.icon:SetShown(icon ~= nil)
    if icon then pt.icon:SetTexture(icon) end
    pt.body:SetText(text or "")
end

-- Companions, drill-down (docs/UI.md 4, Kawa 2026-12-14): column 1 = Beasts /
-- Beast training (the beast skills) / Demons, column 2 = one column of menu-size buttons (scrolls),
-- the gold thread between the two picks, then the gold card.
local PET_MODES = {
    { key = "families", name = "Beasts", icon = "Interface\\Icons\\Ability_Hunter_BeastTaming" },
    { key = "skills", name = "Beast training", icon = "Interface\\Icons\\Ability_Hunter_BeastTraining" },
    { key = "demons", name = "Demons", icon = "Interface\\Icons\\Spell_Shadow_SummonImp" },
    -- Kawa 2026-12-15: cats, frogs... researched (knowledge/items/vanity-pets-forever.md), built later.
    { key = "vanity", name = "Vanity pets", icon = "Interface\\Icons\\INV_Box_PetCarrier_01", wip = true },
}

local function petPicked(it)
    if it.spell then return it == pt.demon elseif it.skills then return it == pt.family end
    return it == pt.skill
end

-- The thread from the picked mode to the picked row, while that row is in view.
local function linkPets()
    local row
    for _, r in ipairs(pt.list.rows) do
        if r:IsShown() and r.item and petPicked(r.item) then row = r.btn end
    end
    pt.thread:Link(pickedButton(pt.modeCol, pt.mode), row)
end

local function fillPets()
    local modes = {}
    for _, m in ipairs(PET_MODES) do modes[#modes + 1] = { key = m.key, name = L[m.name], icon = m.icon, wip = m.wip } end
    pt.modeCol:Fill(modes, pt.mode)
    local items
    local vanity = pt.mode == "vanity"         -- work in progress: only its card shows
    pt.wip:SetShown(vanity)
    pt.listCard:SetShown(not vanity)
    pt.panel:SetShown(not vanity)
    pt.src:SetShown(not vanity)
    if vanity then
        pt.search:SetShown(false)
        pt.thread:Link(pickedButton(pt.modeCol, pt.mode), pt.wip)
        return
    end
    if pt.mode == "demons" then
        items = Enc.Demons()
        pt.demon = pt.demon or items[1]
    elseif pt.mode == "families" then
        items = buildFamilies()
        pt.family = pt.family or items[1]
    else
        items = Enc.PetSkills(pt.text)
        pt.skill = pt.skill or items[1]
    end
    pt.search:SetShown(pt.mode == "skills")
    pt.listCard:ClearAllPoints()       -- under the search box when it shows
    pt.listCard:SetPoint("TOPLEFT", pt.modeCol, "TOPRIGHT", THREAD_GAP, pt.mode == "skills" and -46 or 0)
    pt.listCard:SetPoint("BOTTOMLEFT", pt.modeCol, "BOTTOMRIGHT", THREAD_GAP, 0)
    pt.listCard:SetWidth(COL2_W)
    pt.list:SetItems(items)
    fillPetDetail()
    linkPets()
end

local function buildPets(page)
    pt.thread = GoldThread(page)
    pt.modeCol = W.IconColumn(page, function(key) pt.mode = key; fillPets() end)
    pt.modeCol:SetPoint("TOPLEFT", 0, 0)
    pt.modeCol:SetPoint("BOTTOMLEFT", 0, 0)
    local src = W.Text(page, "label", "inkMuted", "RIGHT")
    src:SetPoint("BOTTOMRIGHT", -16, 12)
    src:SetText(L["Data: AllTheThings (MIT), WoW Forever."])
    pt.src = src
    -- Search (Beast training only): above column 2.
    pt.search = W.Input(page, L["Skill, beast, family or zone"], COL2_W - 12)
    pt.search:SetPoint("TOPLEFT", pt.modeCol, "TOPRIGHT", THREAD_GAP + 6, -6)
    pt.search:SetScript("OnTextChanged", function(self) pt.text = self:GetText() or ""; if pt.mode == "skills" then fillPets() end end)
    W.InCard(pt.search)                -- its card is exactly as wide as column 2

    -- Column 2: one column of menu-size buttons in a dark panel, scrolling.
    local STEP = W.NAV_H + W.NAV_GAP
    pt.listCard = W.Panel(page, "surfaceSunken")
    pt.list = W.List(pt.listCard, STEP, function(row)
        row.btn = W.Button(row, "", "nav", function(self)
            local it = self.item
            if not it then return end
            if it.spell then pt.demon = it elseif it.skills then pt.family = it else pt.skill = it end
            pt.list:Refresh()
            fillPetDetail()
        end)
        row.btn:SetPoint("TOPLEFT", 0, 0)
        row.btn:SetSize(W.NAV_W, W.NAV_H)
        local b = row.btn
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(22, 22)
        b.icon:SetPoint("LEFT", 8, 0)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
        b.label:SetPoint("RIGHT", -24, 0)
        b.label:SetJustifyH("LEFT")
        b.count = W.Text(b, "small", "inkMuted", "RIGHT")
        b.count:SetPoint("RIGHT", -8, 0)
    end, function(row, it)
        local b = row.btn
        b.item = it
        if it.spell then             -- a warlock demon
            b.icon:SetTexture(demonIcon(it))
            b.label:SetText(it.name)
            b.count:SetText(tostring(it.lvl))
            b.tooltip = string.format(L["Warlock level %d"], it.lvl)
        elseif it.skills then        -- a family
            b.icon:SetTexture(familyIcon(it.name))
            b.label:SetText(it.name)
            b.count:SetText(tostring(#it.skills))
            b.tooltip = string.format(L["%d skills"], #it.skills)
        else                         -- a skill
            b.icon:SetTexture(spellIcon(it.r[1] and it.r[1].id))
            b.label:SetText(it.n)
            b.count:SetText(tostring(#it.r))
            b.tooltip = string.format(L["%d ranks"], #it.r)
        end
        b:SetSelected(petPicked(it))
    end)
    pt.list:SetPoint("TOPLEFT", 10, -10)
    pt.list:SetPoint("BOTTOMRIGHT", -4, 10)
    -- Re-draw the thread after a scroll or a pick (rows move).
    local refresh = pt.list.Refresh
    function pt.list:Refresh(...)
        refresh(self, ...)
        if pt.thread then linkPets() end
    end
    local panel = CreateFrame("Frame", nil, page)
    W.Box(panel, "glass", "lineGold", "md")
    panel:SetPoint("TOPLEFT", pt.modeCol, "TOPRIGHT", THREAD_GAP + COL2_W + W.COL_GAP, 0)
    panel:SetPoint("BOTTOMRIGHT", -8, 30)        -- the data credit sits under it
    pt.panel = panel
    pt.wip = W.WorkInProgress(page, L["Vanity pets are coming: every cat, frog, owl, whelpling and other little companion on Forever, and how to get it (vendor, drop, quest, profession, event)."])
    pt.wip:SetPoint("TOPLEFT", pt.modeCol, "TOPRIGHT", THREAD_GAP, 0)
    pt.wip:SetWidth(520)
    pt.wip:Hide()
    pt.none = W.Text(panel, "body", "inkMuted", "CENTER")
    pt.none:SetPoint("CENTER")
    W.FitWidth(pt.none, 380)
    pt.none:SetWordWrap(true)
    pt.none:SetText(L["Pick a pet family: the skills it can learn, their ranks, and which beasts teach them (levels, zone). Tame one, use the skill, then teach it at the Beast Training."])
    pt.icon = panel:CreateTexture(nil, "ARTWORK")
    pt.icon:SetSize(36, 36)
    pt.icon:SetPoint("TOPLEFT", 16, -14)
    pt.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    pt.title = W.Text(panel, "display", "gold")
    pt.title:SetPoint("LEFT", pt.icon, "RIGHT", 10, 0)
    pt.body = W.ScrollText(panel, "body")
    pt.body:SetPoint("TOPLEFT", pt.icon, "BOTTOMLEFT", 0, -12)
    pt.body:SetPoint("BOTTOMRIGHT", -30, 12)
    pt.body:EnableLinks()        -- hover a skill or a rank: the game's tooltip (Kawa 2026-12-14)
    local hint = W.Text(panel, "small", "inkMuted", "RIGHT")
    hint:SetPoint("TOPRIGHT", -16, -16)
    hint:SetText(L["Hover a skill for its effect. Shift-click to link it."])
end

----------------------------------------------------------------------
-- Class quests (Kawa 2026-12-14): class mount quest lines (Felsteed,
-- Dreadsteed, Warhorse, Charger). A column of quest lines on the left, the
-- picked line in a gold card: steps (quests as game links, your faction
-- first), materials (item links) and gold. Data/ClassQuests.lua.
----------------------------------------------------------------------
local cq = { key = nil }

local function questLine(key)
    for _, q in ipairs(ns.ClassQuestData) do if q.key == key then return q end end
end

local function order0(mine) return mine == "Alliance" and "Alliance" or "Horde" end

local function classQuestText(q)
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    local order = { order0(mine), order0(mine) == "Alliance" and "Horde" or "Alliance" }
    local lines = { Theme.ClassText(q.class, className(q.class)) .. Theme.Hex("muted", "  " .. string.format(L["level %d"], q.lvl))
        .. "   " .. L["Reward:"] .. " " .. W.SpellLink(q.spell, q.name)
        .. (q.hspell and (Theme.Hex("muted", " " .. L["(Alliance)"] .. ", ") .. W.SpellLink(q.hspell, q.hname or q.name) .. Theme.Hex("muted", " " .. L["(Undead)"])) or "") }
    lines[#lines + 1] = ""
    local hasFaction = false
    for _, st in ipairs(q.steps) do if st.faction then hasFaction = true end end
    lines[#lines + 1] = Theme.Hex("gold", hasFaction and string.format(L["%s STEPS"], order0(mine):upper()) or L["STEPS"])

    local n = 0
    local function add(st)
        n = n + 1
        lines[#lines + 1] = n .. ". " .. W.LinkText(st.text, q.lvl)
    end
    for _, st in ipairs(q.steps) do if st.faction == nil or st.faction == order[1] then add(st) end end
    local other = false
    for _, st in ipairs(q.steps) do if st.faction == order[2] then other = true end end
    if other then
        lines[#lines + 1] = ""
        lines[#lines + 1] = Theme.Hex("gold", string.format(L["%s STEPS"], order[2]:upper()))
        n = 0
        for _, st in ipairs(q.steps) do if st.faction == order[2] then add(st) end end
    end
    if q.mats then
        lines[#lines + 1] = ""
        lines[#lines + 1] = Theme.Hex("gold", L["MATERIALS"])
        for _, m in ipairs(q.mats) do lines[#lines + 1] = "  " .. m[2] .. " x " .. W.ItemLink(m[1], m[3]) end
    end
    if q.gold_note then
        lines[#lines + 1] = ""
        lines[#lines + 1] = Theme.Hex("gold", L["GOLD"]) .. "  " .. q.gold_note
    end
    return table.concat(lines, "\n")
end

local function fillClassQuests()
    local items = {}
    for _, q in ipairs(ns.ClassQuestData) do
        items[#items + 1] = { key = q.key, name = q.name, icon = spellIcon(q.spell), count = q.lvl,
            tip = className(q.class) .. ", " .. string.format(L["level %d"], q.lvl) }
    end
    cq.key = cq.key or items[1].key
    cq.col:Fill(items, cq.key)
    local q = questLine(cq.key)
    cq.icon:SetTexture(spellIcon(q.spell))
    cq.title:SetText(q.name)
    cq.body:SetText(classQuestText(q))
end

local function buildClassQuests(page)
    cq.col = W.IconColumn(page, function(key) cq.key = key; fillClassQuests() end)
    cq.col:SetPoint("TOPLEFT", 0, 0)
    cq.col:SetPoint("BOTTOMLEFT", 0, 0)
    local panel = CreateFrame("Frame", nil, page)
    W.Box(panel, "glass", "lineGold", "md")
    panel:SetPoint("TOPLEFT", cq.col, "TOPRIGHT", W.COL_GAP, 0)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    cq.icon = panel:CreateTexture(nil, "ARTWORK")
    cq.icon:SetSize(36, 36)
    cq.icon:SetPoint("TOPLEFT", 16, -14)
    cq.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cq.title = W.Text(panel, "display", "gold")
    cq.title:SetPoint("LEFT", cq.icon, "RIGHT", 10, 0)
    local src = W.Text(panel, "small", "inkMuted", "RIGHT")
    src:SetPoint("TOPRIGHT", -16, -16)
    src:SetText(L["Hover a quest, spell or item for its tooltip. Data: AllTheThings (MIT), WoW Forever."])
    cq.body = W.ScrollText(panel, "body")
    cq.body:SetPoint("TOPLEFT", cq.icon, "BOTTOMLEFT", 0, -12)
    cq.body:SetPoint("BOTTOMRIGHT", -30, 12)
    cq.body:EnableLinks()
end

ns.Window.AddPage({ section = "encyclopedia", key = "spells", title = "Spells", order = 2, group = "Changes & classes",
    build = buildSpells, show = showSpells })
ns.Window.AddPage({ section = "encyclopedia", key = "macros", title = "Macros", order = 3, group = "Changes & classes",
    build = buildMacros, show = showMacros })
ns.Window.AddPage({ section = "encyclopedia", key = "pets", title = "Companions", order = 4, group = "Changes & classes",   -- key kept (Kawa 2026-12-14: "Pets" -> Companions)
    build = buildPets, show = fillPets })
ns.Window.AddPage({ section = "encyclopedia", key = "classquests", title = "Class quests", order = 30, group = "Quests & items",
    build = buildClassQuests, show = fillClassQuests })
