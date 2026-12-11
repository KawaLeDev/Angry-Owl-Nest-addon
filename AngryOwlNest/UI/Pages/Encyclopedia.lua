----------------------------------------------------------------------
-- Angry Owl Nest - Encyclopedia > Spells, Macros, Hunter pets (D54)
-- (Encyclopedia > Raids and Dungeons are UI/Pages/Guides.lua.)
--   Spells       pick a class: every spell the guild's games have shown for it.
--   Macros       pick a class: our macros, in your game's language; copy or make.
--   Hunter pets  pet skills, ranks, and the beasts that teach them.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local Enc = ns.Encyclopedia

local LIST_W = 300

local function myClass()
    local _, c = UnitClass("player")
    return c
end

local function className(class)
    local names = LOCALIZED_CLASS_NAMES_MALE
    local n = names and names[class]
    return n or (class:sub(1, 1) .. class:sub(2):lower())
end

-- A row of nine class icons; onPick(class). :Select(class)
local function classPicker(parent, onPick)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(9 * 32, 30)
    bar.buttons = {}
    for i, class in ipairs(Enc.CLASSES) do
        local b = CreateFrame("Button", nil, bar)
        b:SetSize(30, 30)
        b:SetPoint("LEFT", (i - 1) * 32, 0)
        W.Box(b, "surfaceSunken", "line", "md")
        local icon = W.ClassIcon(b, 22)
        icon:SetPoint("CENTER")
        icon:SetClass(class)
        b:SetScript("OnClick", W.Safe(function() onPick(class) end))
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(className(class))
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        bar.buttons[class] = b
    end
    function bar:Select(class)
        for c, b in pairs(self.buttons) do b:SetBorderColor(c == class and "gold" or "line") end
    end
    return bar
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
    sp.picker:SetPoint("TOPLEFT", 16, -12)
    sp.search = W.Input(page, L["Search a spell"], 220)
    sp.search:SetPoint("LEFT", sp.picker, "RIGHT", 16, 0)
    sp.search:SetScript("OnTextChanged", function(self) sp.text = self:GetText() or ""; fillSpells() end)
    sp.title = W.Text(page, "heading", "gold")
    sp.title:SetPoint("TOPLEFT", sp.picker, "BOTTOMLEFT", 0, -12)
    local note = W.Text(page, "small", "inkMuted")
    note:SetPoint("TOPLEFT", sp.title, "BOTTOMLEFT", 0, -4)
    note:SetPoint("RIGHT", -16, 0)
    note:SetWordWrap(true)
    note:SetText(L["Read from the game: each member's add-on reads its own spellbook and the guild shares it. Hover a spell for its tooltip."])
    sp.list = W.List(page, 30, function(row)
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
    end, function(row, s)
        row.icon:SetTexture(Enc.SpellIcon(s.id))
        row.name:SetText(s.name)
        row.rank:SetText(Enc.SpellRank(s.id))
        row.lvl:SetText(s.lvl > 0 and string.format(L["Level %d"], s.lvl) or "")
    end)
    sp.list:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -10)
    sp.list:SetPoint("BOTTOMRIGHT", -16, 12)
    sp.empty = W.Text(page, "body", "inkMuted", "CENTER")
    sp.empty:SetPoint("CENTER", sp.list, "CENTER")
    sp.empty:SetWidth(420)
    sp.empty:SetWordWrap(true)
    sp.empty:SetText(L["No spell known yet for this class. It fills in by itself when a guildmate of this class logs in with the add-on (two minutes after login)."])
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
-- Macros
----------------------------------------------------------------------
local mc = { class = nil, selected = nil }

local function fillMacroDetail()
    local m = mc.selected
    local d = mc.detail
    d:SetShown(m ~= nil)
    mc.none:SetShown(m == nil)
    if not m then return end
    local text, missing = Enc.MacroText(m)
    d.title:SetText(m.t)
    d.cat:SetText(L[m.c] .. "  ·  " .. string.format(L["%d / %d characters"], #text, Enc.MACRO_MAX))
    d.desc:SetText(L[m.d])
    d.body:SetText(text)
    d.warn:SetText(#missing > 0 and Theme.Hex("danger", L["Not in this game: "] .. table.concat(missing, ", ")) or "")
    d.status:SetText("")
end

local function fillMacros()
    mc.picker:Select(mc.class)
    local items, last = {}, nil
    local function add(m, head)
        if head ~= last then items[#items + 1] = { header = true, text = head }; last = head end
        items[#items + 1] = m
    end
    for _, cat in ipairs({ "Core", "Healing", "Control", "Pet", "Utility" }) do
        for _, m in ipairs(ns.MacroData.macros[mc.class] or {}) do
            if m.c == cat then add(m, string.upper(L[m.c])) end
        end
    end
    for _, m in ipairs(ns.MacroData.macros.ALL) do add(m, L["EVERY CLASS"]) end
    mc.list:SetItems(items)
    fillMacroDetail()
end

local function buildMacros(page)
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 16, -12)
    left:SetPoint("BOTTOMLEFT", 16, 12)
    left:SetWidth(LIST_W)
    mc.picker = classPicker(left, function(c) mc.class = c; mc.selected = nil; fillMacros() end)
    mc.picker:SetPoint("TOPLEFT")
    mc.list = W.List(left, 26, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.label = W.Text(row, "body")
        row.label:SetPoint("LEFT", 8, 0)
        row.label:SetPoint("RIGHT", -8, 0)
        row:SetScript("OnClick", function(self)
            if self.item and not self.item.header then mc.selected = self.item; fillMacros() end
        end)
    end, function(row, it)
        if it.header then
            row.label:SetText(Theme.Hex("gold", it.text))
            row.bg:SetAlpha(0)
            return
        end
        local _, missing = Enc.MacroText(it)
        row.label:SetText(it.t)
        row.label:SetTextColor(Theme.Color(#missing > 0 and "inkMuted" or "ink"))
        row.bg:SetAlpha(it == mc.selected and 1 or 0)
    end)
    mc.list:SetPoint("TOPLEFT", mc.picker, "BOTTOMLEFT", 0, -10)
    mc.list:SetPoint("BOTTOMRIGHT")

    local panel = W.Panel(page, "surfaceRaised")
    panel:SetPoint("TOPLEFT", left, "TOPRIGHT", 12, 0)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    mc.none = W.Text(panel, "body", "inkMuted", "CENTER")
    mc.none:SetPoint("CENTER")
    mc.none:SetWidth(380)
    mc.none:SetWordWrap(true)
    mc.none:SetText(L["Pick a macro. Spell names are written in your game's language, so the macro works as it is."])
    local d = CreateFrame("Frame", nil, panel)
    d:SetPoint("TOPLEFT", 16, -14)
    d:SetPoint("BOTTOMRIGHT", -16, 12)
    mc.detail = d
    d.title = W.Text(d, "display", "gold")
    d.title:SetPoint("TOPLEFT")
    d.cat = W.Text(d, "small", "goldPale")
    d.cat:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -4)
    d.desc = W.Text(d, "body", "ink")
    d.desc:SetPoint("TOPLEFT", d.cat, "BOTTOMLEFT", 0, -10)
    d.desc:SetPoint("RIGHT")
    d.desc:SetWordWrap(true)
    local box = W.Panel(d, "surfaceSunken")
    box:SetPoint("TOPLEFT", d.desc, "BOTTOMLEFT", 0, -12)
    box:SetPoint("RIGHT")
    box:SetHeight(130)
    d.body = W.Text(box, "body", "ink")
    d.body:SetPoint("TOPLEFT", 10, -10)
    d.body:SetPoint("RIGHT", -10, 0)
    d.body:SetJustifyV("TOP")
    d.body:SetWordWrap(true)
    d.warn = W.Text(d, "small")
    d.warn:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -6)
    d.copy = W.Button(d, L["Copy"], "ghost", function()
        if not mc.selected then return end
        W.CopyWindow(page, mc.selected.t, (Enc.MacroText(mc.selected)),
            L["The macro is selected: Ctrl+C, then paste it in a new macro (Esc > Macros)."])
    end)
    d.make = W.Button(d, L["Make the macro"], "primary", function()
        if not mc.selected then return end
        local ok, err = Enc.MakeMacro(mc.selected)
        d.status:SetText(ok and Theme.Hex("success", L["Done: it is in your character's macros (Esc > Macros). Drag it to a bar."])
            or Theme.Hex("danger", L[err]))
    end)
    W.Row({ d.make, d.copy }, 300, 28, 8, function(b) b:SetPoint("TOPLEFT", d.warn, "BOTTOMLEFT", 0, -10) end)
    d.status = W.Text(d, "small")
    d.status:SetPoint("TOPLEFT", d.make, "BOTTOMLEFT", 0, -8)
    d.status:SetPoint("RIGHT")
    d.status:SetWordWrap(true)
    local tip = W.Text(d, "small", "inkMuted")
    tip:SetPoint("BOTTOMLEFT")
    tip:SetPoint("RIGHT")
    tip:SetWordWrap(true)
    tip:SetText(L["WoW Forever: one spell with a global cooldown per press, no rank needed (you cast your best rank), 255 characters at most."])
end

local function showMacros()
    mc.class = mc.class or myClass() or "WARRIOR"
    fillMacros()
end

----------------------------------------------------------------------
-- Hunter pets
----------------------------------------------------------------------
local pt = { text = "", selected = nil }

local function fillPetDetail()
    local sk = pt.selected
    pt.none:SetShown(sk == nil)
    pt.title:SetText(sk and sk.n or "")
    if not sk then pt.body:SetText(""); return end
    local parts = {}
    for _, r in ipairs(sk.r) do
        local head = Theme.Hex("gold", string.format(L["Rank %d"], r.rank))
            .. (r.lvl > 0 and Theme.Hex("muted", "  " .. string.format(L["hunter level %d"], r.lvl)) or "")
        local lines = { head }
        if #r.b == 0 then lines[#lines + 1] = Theme.Hex("muted", L["No beast known to teach it."]) end
        for _, b in ipairs(r.b) do lines[#lines + 1] = "  " .. b end
        if r.more > 0 then lines[#lines + 1] = Theme.Hex("muted", "  " .. string.format(L["and %d more"], r.more)) end
        parts[#parts + 1] = table.concat(lines, "\n")
    end
    pt.body:SetText(table.concat(parts, "\n\n"))
end

local function fillPets()
    local items = Enc.PetSkills(pt.text)
    pt.list:SetItems(items)
    fillPetDetail()
end

local function buildPets(page)
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 16, -12)
    left:SetPoint("BOTTOMLEFT", 16, 12)
    left:SetWidth(LIST_W - 60)
    local search = W.Input(left, L["Skill, beast, family or zone"])
    search:SetPoint("TOPLEFT")
    search:SetPoint("RIGHT")
    search:SetScript("OnTextChanged", function(self) pt.text = self:GetText() or ""; fillPets() end)
    pt.list = W.List(left, 26, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.label = W.Text(row, "body")
        row.label:SetPoint("LEFT", 8, 0)
        row.n = W.Text(row, "small", "inkMuted", "RIGHT")
        row.n:SetPoint("RIGHT", -8, 0)
        row:SetScript("OnClick", function(self) if self.item then pt.selected = self.item; fillPets() end end)
    end, function(row, sk)
        row.label:SetText(sk.n)
        row.n:SetText(string.format(L["%d ranks"], #sk.r))
        row.bg:SetAlpha(sk == pt.selected and 1 or 0)
    end)
    pt.list:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8)
    pt.list:SetPoint("BOTTOMRIGHT", 0, 20)
    local src = W.Text(left, "label", "inkMuted")
    src:SetPoint("BOTTOMLEFT")
    src:SetText(L["Data: AllTheThings (MIT), WoW Forever."])

    local panel = W.Panel(page, "surfaceRaised")
    panel:SetPoint("TOPLEFT", left, "TOPRIGHT", 12, 0)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    pt.none = W.Text(panel, "body", "inkMuted", "CENTER")
    pt.none:SetPoint("CENTER")
    pt.none:SetWidth(380)
    pt.none:SetWordWrap(true)
    pt.none:SetText(L["Pick a pet skill: its ranks, and the beasts that teach each rank (family, levels, zone). Tame one, use the skill, then teach it at the Beast Training."])
    pt.title = W.Text(panel, "display", "gold")
    pt.title:SetPoint("TOPLEFT", 16, -14)
    pt.body = W.ScrollText(panel, "body")
    pt.body:SetPoint("TOPLEFT", pt.title, "BOTTOMLEFT", 0, -12)
    pt.body:SetPoint("BOTTOMRIGHT", -30, 12)
end

ns.Window.AddPage({ section = "encyclopedia", key = "spells", title = "Spells", order = 10,
    build = buildSpells, show = showSpells })
ns.Window.AddPage({ section = "encyclopedia", key = "macros", title = "Macros", order = 20,
    build = buildMacros, show = showMacros })
ns.Window.AddPage({ section = "encyclopedia", key = "pets", title = "Hunter pets", order = 30,
    build = buildPets, show = fillPets })
