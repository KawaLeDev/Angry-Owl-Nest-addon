----------------------------------------------------------------------
-- Angry Owl Nest - Player view (a reusable component)
--
-- A player (characters grouped by account): their characters as chips and
-- the sheets Summary, Professions, Economy (the whole player), Gear,
-- Contribution. With `list`, a searchable list of the guild's players on the
-- left. Used by User > My characters, User > My economy and
-- Guild > Roster.
--
--   local view = ns.PlayerView.Create(frame, { list = true })
--   view.Show({ char = "ana costa" })      -- select a character's player
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L, Util = ns.Theme, ns.Widgets, ns.L, ns.Util
local PlayerView = {}
ns.PlayerView = PlayerView

local LIST_W = 250
local SHEET_MAX = 1000     -- the player card never gets wider than this
local ALL_TABS = {
    { key = "summary", text = "Summary" },
    { key = "tags", text = "Tags", only = "tagging" },   -- my characters only (was User > Profile, D62)
    { key = "professions", text = "Professions" },
    { key = "economy", text = "Economy" },
    { key = "gear", text = "Gear" },
    { key = "talents", text = "Talents" },               -- specs (Kawa 2026-12-17)
    -- "Contribution" tab hidden until the guild bank module exists (review 2026-12-14).
}

----------------------------------------------------------------------
-- Game data helpers
----------------------------------------------------------------------
local function spellName(id)
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, id)
        if ok and n then return n end
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, id)
        if ok and type(info) == "table" and info.name then return info.name end
    end
    return "#" .. tostring(id)
end

-- What a recipe row names: the crafted item, or the spell of an enchant.
local function recipeRef(id)
    local rec = id and ns.RecipeData.recipes[id]
    return rec and rec[2] > 0 and rec[2] or nil, id, id and spellName(id)
end

local function itemInfo(item)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get then return nil end
    local name, _, quality, ilvl, _, _, _, _, _, icon = get(item)
    return name, quality, ilvl, icon
end

-- The enchant's name, read from the item's own tooltip ("Enchanted: ..."),
-- or nil when the client cannot tell (then the row says "enchanted").
-- The enchant's name (shared reader, UI/Pages/Character.lua), or nil.
local function enchantName(link) return ns.CharPage and ns.CharPage.EnchantName(link) or nil end

local SLOT_NAMES = {
    [1] = "HEADSLOT", [2] = "NECKSLOT", [3] = "SHOULDERSLOT", [5] = "CHESTSLOT", [6] = "WAISTSLOT",
    [7] = "LEGSSLOT", [8] = "FEETSLOT", [9] = "WRISTSLOT", [10] = "HANDSSLOT", [11] = "FINGER0SLOT",
    [12] = "FINGER1SLOT", [13] = "TRINKET0SLOT", [14] = "TRINKET1SLOT", [15] = "BACKSLOT",
    [16] = "MAINHANDSLOT", [17] = "SECONDARYHANDSLOT", [18] = "RANGEDSLOT", [19] = "TABARDSLOT",
}
-- Slots an enchant is expected on (for the "unenchanted" mark).
local ENCHANTABLE = { [1] = true, [3] = true, [5] = true, [7] = true, [8] = true, [9] = true, [10] = true,
    [15] = true, [16] = true }

local function className(class)
    return (LOCALIZED_CLASS_NAMES_MALE and class and LOCALIZED_CLASS_NAMES_MALE[class]) or class or "?"
end

-- opts: list (bool: show the guild's players on the left), tabs (keys to show,
-- default all), mine (bool: always the player of this account), tagging (bool:
-- a Tags sheet to set the picked character's tags; my characters only).
local CARD_W, CARD_H = 180, 52

----------------------------------------------------------------------
-- Level-60 summary (Guild > Roster, Kawa 2026-12-17): how many level 60s,
-- tanks / healers / DPS, and per class its icon, count and talent trees.
----------------------------------------------------------------------
local RECAP_CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local ROLE_ICON = { tank = "Interface\\Icons\\INV_Shield_06", heal = "Interface\\Icons\\Spell_Holy_FlashHeal",
    dps = "Interface\\Icons\\INV_Sword_04" }
-- One icon per talent tree (classic tree order, the game's own spell icons). The game's
-- own spec icon is used instead when C_SpecializationInfo gives one for that class.
local I = "Interface\\Icons\\"
local TREE_ICON = {
    WARRIOR = { "Ability_Warrior_SavageBlow", "Ability_Warrior_InnerRage", "Ability_Warrior_DefensiveStance" },
    PALADIN = { "Spell_Holy_HolyBolt", "Spell_Holy_DevotionAura", "Spell_Holy_AuraOfLight" },
    HUNTER = { "Ability_Hunter_BeastTaming", "Ability_Marksmanship", "Ability_Hunter_SwiftStrike" },
    ROGUE = { "Ability_Rogue_Eviscerate", "Ability_BackStab", "Ability_Stealth" },
    PRIEST = { "Spell_Holy_WordFortitude", "Spell_Holy_HolyBolt", "Spell_Shadow_ShadowWordPain" },
    SHAMAN = { "Spell_Nature_Lightning", "Spell_Nature_LightningShield", "Spell_Nature_MagicImmunity" },
    MAGE = { "Spell_Holy_MagicalSentry", "Spell_Fire_FireBolt02", "Spell_Frost_FrostBolt02" },
    WARLOCK = { "Spell_Shadow_DeathCoil", "Spell_Shadow_Metamorphosis", "Spell_Shadow_RainOfFire" },
    DRUID = { "Spell_Nature_StarFall", "Ability_Racial_BearForm", "Spell_Nature_HealingTouch" },
}
local CLASS_ID = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }
function PlayerView.TreeIcon(class, t)
    local api = C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo
    if api and CLASS_ID[class] then
        local ok, _, _, _, icon = pcall(api, t, false, false, nil, nil, nil, CLASS_ID[class])
        if ok and (type(icon) == "number" or type(icon) == "string") and ns.Util.Readable(icon) then return icon end
    end
    local list = TREE_ICON[class]
    return list and (I .. list[t]) or (I .. "INV_Misc_QuestionMark")
end

-- Guild > Roster summary (Kawa 2026-12-18 redraw): one small gold card per class: its
-- icon, name and total, then its 3 talent trees, each with its icon, short name and count.
-- Hover a tree (or the class): who it is.
PlayerView.RECAP_H = 196
local RECAP_CARD_H, RECAP_GAP = 146, 6

local function namesTooltip(owner, class, d, tree)
    if not (d and GameTooltip) then return end
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    local title = Theme.ClassText(class, class:sub(1, 1) .. class:sub(2):lower())
    if tree then title = title .. "  " .. ((ns.Characters.TREE_NAMES[class] or {})[tree] or "") end
    GameTooltip:SetText(title, 1, 1, 1)
    local n = 0
    for _, x in ipairs(d.names) do
        if not tree or x.tree == tree then
            n = n + 1
            GameTooltip:AddLine(x.name .. "  " .. Theme.Hex("muted", x.spec or L["tree unknown"])
                .. (x.online and ("  " .. Theme.Hex("success", L["online"])) or ""), 1, 1, 1)
        end
    end
    if n == 0 then GameTooltip:AddLine(L["Nobody yet."], 0.6, 0.6, 0.6) end
    GameTooltip:Show()
end
local function hideTip(self) if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end

function PlayerView.Recap(host, ui)
    local c = W.Card(host)
    c:SetHeight(PlayerView.RECAP_H)
    c.head = W.Text(c, "heading", "gold")
    c.head:SetPoint("TOPLEFT", 12, -10)
    c.roles = W.Text(c, "body", "ink", "RIGHT")
    c.roles:SetPoint("TOPRIGHT", -12, -10)
    c.tiles = {}
    for i, class in ipairs(RECAP_CLASSES) do
        local t = CreateFrame("Button", nil, c)
        t.class = class
        W.Box(t, "panel", "lineGold", "md")              -- small gold card per class
        t.icon = W.ClassIcon(t, 24)
        t.icon:SetPoint("TOPLEFT", 6, -6)
        t.icon:SetClass(class)
        t.n = W.Text(t, "title", "gold", "RIGHT")
        t.n:SetPoint("TOPRIGHT", -6, -6)
        t.name = W.Text(t, "small", "ink")
        t.name:SetPoint("TOPLEFT", t.icon, "BOTTOMLEFT", 0, -3)
        t.name:SetPoint("RIGHT", -4, 0)
        t.name:SetJustifyH("LEFT")
        t.name:SetWordWrap(false)
        t.name:SetText(Theme.ClassText(class, class:sub(1, 1) .. class:sub(2):lower()))
        t:SetScript("OnEnter", function(self) namesTooltip(self, class, self.data) end)
        t:SetScript("OnLeave", hideTip)
        t.trees = {}
        for k = 1, 3 do
            local r = CreateFrame("Button", nil, t)
            r:SetHeight(24)
            r:SetPoint("TOPLEFT", 6, -48 - (k - 1) * 26)
            r:SetPoint("RIGHT", -6, 0)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(20, 20)
            r.icon:SetPoint("LEFT", 0, 0)
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.icon:SetTexture(PlayerView.TreeIcon(class, k))
            r.n = W.Text(r, "heading", "gold", "RIGHT")
            r.n:SetPoint("RIGHT", 0, 0)
            r.label = W.Text(r, "small", "inkMuted")
            r.label:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
            r.label:SetPoint("RIGHT", r.n, "LEFT", -2, 0)
            r.label:SetJustifyH("LEFT")
            r.label:SetWordWrap(false)
            r.label:SetText(((ns.Characters.TREE_SHORT or {})[class] or {})[k] or "")
            r:SetScript("OnEnter", function(self) namesTooltip(self, class, t.data, k) end)
            r:SetScript("OnLeave", hideTip)
            t.trees[k] = r
        end
        t.unknown = W.Text(t, "small", "inkMuted")
        t.unknown:SetPoint("BOTTOMLEFT", 6, 5)
        t.unknown:SetPoint("RIGHT", -6, 0)
        t.unknown:SetJustifyH("LEFT")
        c.tiles[i] = t
    end
    function c:Layout()
        local w = (self:GetWidth() or 600) - 24
        local tw = math.floor((w - 8 * RECAP_GAP) / 9)
        for i, t in ipairs(self.tiles) do
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", self, "TOPLEFT", 12 + (i - 1) * (tw + RECAP_GAP), -38)
            t:SetSize(tw, RECAP_CARD_H)
            for _, r in ipairs(t.trees) do r.label:SetShown(tw >= 84) end   -- narrow window: icon + count
        end
    end
    function c:Fill()
        local r = ns.Players.Recap()
        self.head:SetText(string.format(L["LEVEL 60: %d characters (%d players)"], r.chars, r.players))
        local function role(k, label)
            return "|T" .. ROLE_ICON[k] .. ":16:16:0:0:64:64:5:59:5:59|t " .. Theme.Hex("gold", tostring(r.roles[k])) .. " " .. label
        end
        self.roles:SetText(role("tank", L["Tanks"]) .. "    " .. role("heal", L["Healers"]) .. "    " .. role("dps", L["DPS"])
            .. (r.roles.unknown > 0 and Theme.Hex("muted", "    " .. string.format(L["%d not known yet"], r.roles.unknown)) or ""))
        for _, t in ipairs(self.tiles) do
            local d = r.classes[t.class]
            t.data = d
            t.n:SetText(tostring(d and d.n or 0))
            t:SetAlpha(d and 1 or 0.45)
            for k, row in ipairs(t.trees) do
                local n = d and d.trees[k] or 0
                row.n:SetText(n > 0 and tostring(n) or Theme.Hex("muted", "0"))
                row.icon:SetDesaturated(n == 0)
            end
            t.unknown:SetText(d and d.unknown > 0 and string.format(L["? %d not known"], d.unknown) or "")
        end
    end
    c:Layout()
    ui.recap = c
    return c
end

function PlayerView.Create(page, opts)
    opts = opts or {}
    local state = { player = nil, char = nil, tab = (opts.tabs and opts.tabs[1]) or "summary", filter = "",
        profLine = nil, recipeFilter = "", econAll = true }   -- econAll: Economy sheet = every character
    local ui = {}
    local view = { ui = ui, state = state }
    local LEFT = opts.list and (LIST_W + 16) or 16

    ----------------------------------------------------------------------
    -- Left: player list
    ----------------------------------------------------------------------
    local function buildList(host)
        local left = W.Panel(host, "surfaceSunken")
        ui.left = left
        left:SetPoint("TOPLEFT", 0, 0)
        left:SetPoint("BOTTOMLEFT", 0, 0)
        left:SetWidth(LIST_W)

        local search = W.Input(left, L["Search a character"])
        search:SetPoint("TOPLEFT", 10, -10)
        search:SetPoint("TOPRIGHT", -10, -10)
        search:SetScript("OnTextChanged", function(self)
            state.filter = self:GetText() or ""
            ns.Coalesce("players.search", 0.2, function() ui.list:SetItems(ns.Players.List(state.filter, state.tag)) end)
        end)

        -- Tag filter: one button cycles through "all" and each tag.
        local tagBtn = W.Button(left, "", "ghost", function(self)
            local tags = ns.Characters.TAGS
            local nextTag
            if not state.tag then nextTag = tags[1]
            else
                for i, t in ipairs(tags) do if t == state.tag then nextTag = tags[i + 1] end end
            end
            state.tag = nextTag
            self.label:SetText(L["Tag: "] .. (state.tag and ns.Characters.TagLabel(state.tag) or L["all"]))
            ui.list.offset = 0
            ui.list:SetItems(ns.Players.List(state.filter, state.tag))
            ui.count:SetText(string.format(L["%d players"], #ui.list.items))
        end)
        tagBtn:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -6)
        tagBtn:SetPoint("RIGHT", search, "RIGHT")
        tagBtn.label:SetText(L["Tag: "] .. L["all"])

        local count = W.Text(left, "label", "inkMuted")
        count:SetPoint("TOPLEFT", tagBtn, "BOTTOMLEFT", 2, -8)
        ui.count = count

        local list = W.List(left, 40, function(row)
            row.bg = W.Surface(row, "surfaceRaised", "md")
            row.bg:SetAlpha(0)
            row.icon = W.ClassIcon(row, 24)
            row.icon:SetPoint("LEFT", 8, 0)
            row.name = W.Text(row, "heading")
            row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 1)
            row.name:SetPoint("RIGHT", -40, 0)
            row.sub = W.Text(row, "small", "inkMuted")
            row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, -1)
            row.dot = row:CreateTexture(nil, "ARTWORK")
            row.dot:SetTexture(Theme.WHITE)
            row.dot:SetSize(6, 6)
            row.dot:SetPoint("RIGHT", -12, 0)
            row:SetScript("OnEnter", function(self) if self.item ~= state.player then self.bg:SetAlpha(0.5) end end)
            row:SetScript("OnLeave", function(self) if self.item ~= state.player then self.bg:SetAlpha(0) end end)
            row:SetScript("OnClick", function(self)
                state.player = self.item
                state.char = self.item.main
                ui.list:Refresh()
                ui.showPlayer()
            end)
        end, function(row, p)
            row.icon:SetClass(p.class)
            row.name:SetText(Theme.ClassText(p.class, p.name or p.id) .. (p.nick and Theme.Hex("goldPale", "  " .. p.nick) or ""))
            local n = #p.chars
            local tags = ns.Characters.TagText(p.tags)
            row.sub:SetText((ns.Trial.Active(p.id) and Theme.Hex("goldBright", L["On trial"] .. "  ") or "")
                .. (tags ~= "" and Theme.Hex("goldPale", tags)
                or string.format(n > 1 and L["%d characters - level %d"] or L["%d character - level %d"], n, p.level or 0)))
            row.dot:SetVertexColor(Theme.Color(p.online and "success" or "line"))
            local selected = state.player and state.player.id == p.id
            row.bg:SetAlpha(selected and 1 or 0)
        end)
        list:SetPoint("TOPLEFT", count, "BOTTOMLEFT", -12, -6)
        list:SetPoint("BOTTOMRIGHT", -4, 8)
        ui.list = list
    end

    ----------------------------------------------------------------------
    -- Right: the player
    ----------------------------------------------------------------------
    local tabs = {}
    local fillChips          -- the character cards (below), also redrawn on tab change

    local function sheetArea(host)
        -- One gold card holds the player (Kawa 2026-12-14: no card, and on a wide
        -- window the tabs and buttons drifted right). Anchored top-left, at most
        -- SHEET_MAX wide, so nothing runs away on resize.
        local right = CreateFrame("Frame", nil, host)
        -- Guild > Roster: the level-60 summary card on top, the player's card under it.
        -- It spans the list and the card (Kawa 2026-12-18): 9 class cards need the room.
        local recap = opts.list and PlayerView.Recap(host, ui) or nil
        if recap then
            recap:SetPoint("TOPLEFT", 0, -8)
            right:SetPoint("TOPLEFT", recap, "BOTTOMLEFT", LEFT, -10)
            if ui.left then
                ui.left:ClearAllPoints()
                ui.left:SetPoint("TOPLEFT", recap, "BOTTOMLEFT", 0, -10)
                ui.left:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 0, 0)
            end
        else
            right:SetPoint("TOPLEFT", LEFT, -8)
        end
        right:SetPoint("BOTTOM", 0, 8)
        local function width()
            local hw = host:GetWidth() or 0
            local w = hw - LEFT - 8
            right:SetWidth(math.max(300, math.min(SHEET_MAX, w)))
            if recap then recap:SetWidth(math.max(300, math.min(SHEET_MAX + LEFT, hw - 8))); recap:Layout() end
        end
        host:HookScript("OnSizeChanged", width)
        width()
        W.Box(right, "glass", "lineGold", "md")
        local inner = CreateFrame("Frame", nil, right)
        inner:SetPoint("TOPLEFT", 14, -12)
        inner:SetPoint("BOTTOMRIGHT", -14, 12)
        right = inner

        ui.title = W.Text(right, "title", "gold")
        ui.title:SetPoint("TOPLEFT", 0, 0)
        ui.subtitle = W.Text(right, "small", "inkMuted")
        ui.subtitle:SetPoint("TOPLEFT", ui.title, "BOTTOMLEFT", 0, -4)

        -- My nickname (Kawa 2026-12-14): what the guild calls me, shown with my characters.
        local chipsTop = ui.subtitle
        if opts.mine then
            local nl = W.Text(right, "label", "goldPale")
            nl:SetPoint("TOPLEFT", ui.subtitle, "BOTTOMLEFT", 0, -12)
            nl:SetText(L["MY NICKNAME"])
            ui.nick = W.Input(right, L["What the guild calls you"], 200)
            ui.nick:SetPoint("LEFT", nl, "RIGHT", 10, 0)
            if ui.nick.SetMaxLetters then ui.nick:SetMaxLetters(ns.Characters.NICK_MAX) end
            local save
            save = W.Button(right, L["Save"], "primary", function()
                ns.Characters.SetNick(ui.nick:GetText())
                save:Confirm()
                if ui.nick.ClearFocus then ui.nick:ClearFocus() end
                ui.showPlayer()
            end)
            save:SetSize(80, 24)
            save:SetPoint("LEFT", ui.nick, "RIGHT", 8, 0)
            local nh = W.Text(right, "small", "inkMuted")
            nh:SetPoint("LEFT", save, "RIGHT", 10, 0)
            nh:SetPoint("RIGHT")
            nh:SetJustifyH("LEFT")
            nh:SetText(L["Shown next to your characters in the roster and sign-ups."])
            chipsTop = nl
        end

        -- Character cards (portrait, name, level, tags), wrapped on rows
        local chips = CreateFrame("Frame", nil, right)
        chips:SetPoint("TOPLEFT", chipsTop, "BOTTOMLEFT", 0, -12)
        chips:SetPoint("RIGHT")
        chips:SetHeight(CARD_H)
        chips.buttons = {}
        ui.chips = chips

        local items = {}
        for _, t in ipairs(ALL_TABS) do
            local wanted = not opts.tabs
            for _, k in ipairs(opts.tabs or {}) do if k == t.key then wanted = true end end
            if t.only and not opts[t.only] then wanted = false end
            if wanted then items[#items + 1] = { key = t.key, text = L[t.text] } end
        end
        local bar, select = W.TabBar(right, items, function(key)
            state.tab = key
            if state.player then fillChips(state.player) end
            for k, t in pairs(tabs) do t.frame:SetShown(k == key) end
            if tabs[key] then tabs[key].fill() end
        end, "left")
        bar:SetPoint("TOPLEFT", chips, "BOTTOMLEFT", 0, -10)
        bar:SetPoint("RIGHT")
        ui.selectTab = select

        local body = CreateFrame("Frame", nil, right)
        body:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -12)
        body:SetPoint("BOTTOMRIGHT")
        ui.body = body
        return right
    end

    -- A character card: portrait (the live one for the character I play, the
    -- class crest for the others: the game draws portraits only for units it
    -- can see), name, level and class, tags. Gold outline when picked.
    local function card(parent)
        local b = CreateFrame("Button", nil, parent)
        b:SetSize(CARD_W, CARD_H)
        b.bg = W.Box(b, "panel", "line", "md")
        b.portrait = b:CreateTexture(nil, "ARTWORK")
        b.portrait:SetSize(CARD_H - 12, CARD_H - 12)
        b.portrait:SetPoint("LEFT", 6, 0)
        -- The live portrait sits in its own round-masked texture. The client
        -- refuses SetTexCoord on a masked texture, so the class crest (which
        -- needs TexCoords) and the live portrait never share a texture.
        b.face = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.face:SetAllPoints(b.portrait)
        b.face:Hide()
        if b.CreateMaskTexture and b.face.AddMaskTexture then
            pcall(function()
                local m = b:CreateMaskTexture()
                m:SetAllPoints(b.face)
                m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask",
                    "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
                b.face:AddMaskTexture(m)
            end)
        end
        b.name = W.Text(b, "heading")
        b.name:SetPoint("TOPLEFT", b.portrait, "TOPRIGHT", 8, -2)
        b.name:SetPoint("RIGHT", -6, 0)
        b.name:SetJustifyH("LEFT")
        b.sub = W.Text(b, "small", "inkMuted")
        b.sub:SetPoint("LEFT", b.portrait, "RIGHT", 8, 0)
        b.sub:SetPoint("RIGHT", -6, 0)
        b.sub:SetJustifyH("LEFT")
        b.tags = W.Text(b, "label", "goldPale")
        b.tags:SetPoint("BOTTOMLEFT", b.portrait, "BOTTOMRIGHT", 8, 2)
        b.tags:SetPoint("RIGHT", -6, 0)
        b.tags:SetJustifyH("LEFT")
        b:SetScript("OnEnter", function(self) if not self.picked then self:SetBorderColor("goldDeep") end end)
        b:SetScript("OnLeave", function(self) if not self.picked then self:SetBorderColor("line") end end)
        return b
    end

    local function setPortrait(b, key, class)
        local me = ns.Characters.Me()
        if me and me.key == key and SetPortraitTexture
            and pcall(SetPortraitTexture, b.face, "player") then
            b.face:Show()
            b.portrait:Hide()
            return
        end
        b.face:Hide()
        b.portrait:SetTexture(Theme.CLASS_ICONS)
        b.portrait:SetTexCoord(Theme.ClassCoords(class))
        b.portrait:Show()
    end

    fillChips = function(p)
        local chips = ui.chips
        for _, b in ipairs(chips.buttons) do b:Hide() end
        local width = chips:GetWidth()
        if not width or width < CARD_W then width = 4 * (CARD_W + 6) end
        local perRow = math.max(1, math.floor((width + 6) / (CARD_W + 6)))
        for i, key in ipairs(p.chars) do
            local info = ns.Players.CharInfo(key)
            local b = chips.buttons[i]
            if not b then
                b = card(chips)
                chips.buttons[i] = b
            end
            b.key = key
            setPortrait(b, key, info.class)
            b.name:SetText(Theme.ClassText(info.class, info.name))
            b.sub:SetText(string.format(L["level %s"], tostring(info.level or "?")) .. "  " .. className(info.class))
            -- My own cards read my tags directly: they change at once when I set them.
            b.tags:SetText(ns.Characters.TagText(opts.mine and ns.Characters.Tags(key) or (p.charTags or {})[key]))
            local col, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", col * (CARD_W + 6), -row * (CARD_H + 6))
            b:SetScript("OnClick", function(self)
                state.char = self.key
                state.econAll = false       -- the Economy sheet follows the picked card
                fillChips(p)
                if tabs[state.tab] then tabs[state.tab].fill() end
            end)
            b.picked = key == state.char and not (state.tab == "economy" and state.econAll and #p.chars > 1)
            b:SetBorderColor(b.picked and "gold" or "line")
            b.bg:SetVertexColor(Theme.Color(b.picked and "bronze" or "panel"))
            b:Show()
        end
        local rows = math.max(1, math.ceil(#p.chars / perRow))
        chips:SetHeight(rows * CARD_H + (rows - 1) * 6)
    end

    ----------------------------------------------------------------------
    -- Sheets
    ----------------------------------------------------------------------
    local function newSheet(key, buildFn, fillFn)
        local f = CreateFrame("Frame", nil, ui.body)
        f:SetAllPoints()
        f:Hide()
        tabs[key] = { frame = f, fill = function()
            if not (state.player and state.char) then return end
            local ok, err = pcall(fillFn, f, state.char, state.player)
            if not ok then ns.Log("error", "sheet %s: %s", key, tostring(err)) end
        end }
        buildFn(f)
    end

    -- Small cards of "label / value", two per row (uniformity pass 0.27.0:
    -- Kawa disliked the bare grey/white grid).
    -- Two columns of label/value boxes, 290 px wide at most, narrower on a small
    -- window (Kawa 2026-12-18: the card ran out of the window on the right).
    local function pairsGrid(f, n)
        f.labels, f.values, f.boxes = {}, {}, {}
        for i = 1, n do
            local box = CreateFrame("Frame", nil, f)
            W.Box(box, "panel", "line", "md")
            local l = W.Text(box, "label", "inkMuted")
            l:SetPoint("TOPLEFT", 10, -5)
            l:SetPoint("RIGHT", -10, 0)
            l:SetJustifyH("LEFT")
            l:SetWordWrap(false)
            local v = W.Text(box, "heading", "ink")
            v:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -3)
            v:SetPoint("RIGHT", -10, 0)
            v:SetJustifyH("LEFT")
            v:SetWordWrap(false)
            f.labels[i], f.values[i], f.boxes[i] = l, v, box
        end
        local function layout()
            local w = f:GetWidth() or 0
            local cw = w > 50 and math.min(290, math.floor((w - 10) / 2)) or 290
            for i, box in ipairs(f.boxes) do
                local col, rowIdx = (i - 1) % 2, math.floor((i - 1) / 2)
                box:ClearAllPoints()
                box:SetSize(cw, 40)
                box:SetPoint("TOPLEFT", col * (cw + 10), -rowIdx * 44)
            end
        end
        f:HookScript("OnSizeChanged", layout)
        layout()
    end

    local function buildSummary(f)
        pairsGrid(f, 10)
        f.note = W.Text(f, "small", "inkMuted")
        f.note:SetPoint("TOPLEFT", 0, -5 * 44 - 12)
        W.FitWidth(f.note, 560)
        f.note:SetWordWrap(true)
    end

    -- Specs (Kawa 2026-12-17): the ones the player picked on My characters, else the
    -- talent tree read by the add-on; and the points in each tree when known.
    local function specText(i, key)
        local manual = ns.Players.ManualSpecs(key, state.player and state.player.chars)
        local names = ns.Characters.TREE_NAMES[i.class or ""] or {}
        if #manual > 0 then
            local out = {}
            for _, t in ipairs(manual) do out[#out + 1] = L[names[t] or "?"] or names[t] or "?" end
            return table.concat(out, " / ") .. Theme.Hex("muted", "  " .. L["(picked)"])
        end
        local sp = type(i.spec) == "table" and i.spec or nil
        if sp and sp.n then return sp.n .. Theme.Hex("muted", "  " .. L["(talents)"]) end
        return Theme.Hex("muted", L["not known yet"])
    end
    local function pointsText(i)
        local sp = type(i.spec) == "table" and i.spec or nil
        if not (sp and type(sp.p) == "string") then return Theme.Hex("muted", L["not known yet"]) end
        local short = ns.Characters.TREE_SHORT[i.class or ""] or {}
        local out, n = {}, 0
        for pts in sp.p:gmatch("%d+") do
            n = n + 1
            out[n] = (short[n] and (Theme.Hex("goldPale", short[n]) .. " ") or "") .. pts
        end
        return table.concat(out, Theme.Hex("muted", "  -  "))
    end

    local function fillSummary(f, key)
        local i = ns.Players.CharInfo(key)
        local rows = {
            { L["Level"], tostring(i.level or "?") },
            { L["Class"], Theme.ClassText(i.class, className(i.class)) },
            { L["Item level"], i.il and tostring(i.il) or "-" },
            { L["Gold"], i.gold and ns.Economy.Money(i.gold) or Theme.Hex("muted", L["not shared"]) },
            { L["Guild rank"], i.rankName or (i.inGuild and "?" or L["not in the guild"]) },
            { L["Zone"], i.online and (i.zone or "?") or Theme.Hex("muted", L["offline"]) },
            { L["Addon"], i.hasAddon and Theme.Hex("success", L["installed"]) or Theme.Hex("muted", L["not installed"]) },
            { L["Updated"], W.Ago(i.updated) },
            { L["Source"], i.confirmed == false and Theme.Hex("danger", L["unconfirmed copy"]) or L["the character itself"] },
            { L["Race"], i.race or "-" },
        }
        for n, r in ipairs(rows) do
            f.labels[n]:SetText(r[1]:upper())
            f.values[n]:SetText(r[2])
        end
        f.note:SetText(i.confirmed == false and L["This copy was passed on by another member and is not confirmed yet: it will be once the character itself, or an officer, sends it."] or "")
    end

    -- Talents (Kawa 2026-12-17): the specs for now; more detail later.
    local function buildTalents(f)
        pairsGrid(f, 2)
        f.note = W.Text(f, "small", "inkMuted")
        f.note:SetPoint("TOPLEFT", 0, -44 - 12)
        W.FitWidth(f.note, 560)
        f.note:SetWordWrap(true)
        f.note:SetText(L["Players pick their specs on My characters. Otherwise the addon reads their talents."])
    end
    local function fillTalents(f, key)
        local i = ns.Players.CharInfo(key)
        local rows = { { L["Specs"], specText(i, key) }, { L["Talent points"], pointsText(i) } }
        for n, r in ipairs(rows) do
            f.labels[n]:SetText(r[1]:upper())
            f.values[n]:SetText(r[2])
        end
    end

    local function buildProfessions(f)
        f.lines = {}
        for n = 1, 6 do
            local b = CreateFrame("Button", nil, f)
            b:SetSize(200, 46)
            b:SetPoint("TOPLEFT", 0, -(n - 1) * 52)
            W.Box(b, "surfaceRaised", "line", "md")
            b.name = W.Text(b, "heading")
            b.name:SetPoint("TOPLEFT", 10, -8)
            b.rank = W.Text(b, "small", "inkMuted", "RIGHT")
            b.rank:SetPoint("TOPRIGHT", -10, -9)
            b.bar = W.Bar(b)
            b.bar:SetPoint("BOTTOMLEFT", 10, 10)
            b.bar:SetPoint("BOTTOMRIGHT", -10, 10)
            b:SetScript("OnClick", function(self)
                state.profLine = self.line
                tabs.professions.fill()
            end)
            f.lines[n] = b
        end
        f.empty = W.Text(f, "body", "inkMuted")
        f.empty:SetPoint("TOPLEFT", 0, 0)
        f.filter = W.Input(f, L["Filter recipes"])
        f.filter:SetPoint("TOPLEFT", 216, 0)
        f.filter:SetPoint("RIGHT")
        f.filter:SetScript("OnTextChanged", function(self)
            state.recipeFilter = ns.Util.Lower(self:GetText() or "")
            ns.Coalesce("players.recipes", 0.2, function() tabs.professions.fill() end)
        end)
        f.recipes = W.List(f, 22, function(row)
            row.text = W.Text(row, "body")
            row.text:SetPoint("LEFT", 6, 0)
            row.text:SetPoint("RIGHT", -6, 0)
            W.GameLink(row, function(self) return recipeRef(self.item) end)
        end, function(row, id)
            row.text:SetText(spellName(id))
        end)
        f.recipes:SetPoint("TOPLEFT", f.filter, "BOTTOMLEFT", 0, -8)
        f.recipes:SetPoint("BOTTOMRIGHT")
    end

    local function fillProfessions(f, key)
        local profs = ns.Professions.Of(key)
        for _, b in ipairs(f.lines) do b:Hide() end
        if not profs or not next(profs) then
            f.empty:SetText(L["No professions known: the character has not shared them yet."])
            f.empty:Show()
            f.filter:Hide()
            f.recipes:Hide()
            return
        end
        f.empty:Hide()
        f.filter:Show()
        f.recipes:Show()
        local lines = ns.Util.SortedKeys(profs)
        if not (state.profLine and profs[state.profLine]) then state.profLine = lines[1] end
        for n, line in ipairs(lines) do
            local b, p = f.lines[n], profs[line]
            if not b then break end
            b.line = line
            b.name:SetText(ns.Professions.LineName(line))
            b.rank:SetText(string.format("%d / %d  -  %d %s", p.rank, p.max, p.count, L["recipes"]))
            b.bar:SetValue(p.max > 0 and p.rank / p.max or 0)
            b:SetBorderColor(line == state.profLine and "gold" or "line")
            b:Show()
        end
        local ids, q = {}, state.recipeFilter
        for _, id in ipairs(profs[state.profLine].ids or {}) do
            if q == "" or ns.Util.Lower(spellName(id)):find(q, 1, true) then ids[#ids + 1] = id end
        end
        table.sort(ids, function(a, b) return spellName(a) < spellName(b) end)
        f.recipes:SetItems(ids)
    end

    local function buildEconomy(f)
        f.kicker = W.Text(f, "label", "inkMuted")
        f.kicker:SetPoint("TOPLEFT", 0, 0)
        -- Every character (the total), or the picked card only (D71).
        f.all = W.Button(f, L["All characters"], "ghost", function()
            state.econAll = true
            if state.player then fillChips(state.player) end
            tabs.economy.fill()
        end)
        f.all:SetSize(130, 24)
        f.all:SetPoint("TOPRIGHT", 0, 2)
        f.all.tooltip = L["The total of all your characters. Click a character card to see only that one."]
        f.total = W.Text(f, "display", "gold")
        f.total:SetPoint("TOPLEFT", f.kicker, "BOTTOMLEFT", 0, -6)
        f.week = W.Text(f, "small", "inkMuted")
        f.week:SetPoint("TOPLEFT", f.total, "BOTTOMLEFT", 0, -4)
        W.FitWidth(f.week, 420)
        f.week:SetWordWrap(true)
        f.nextK = W.Text(f, "label", "inkMuted")
        f.nextK:SetPoint("TOPLEFT", 440, 0)
        f.nextK:SetText(L["NEXT COOLDOWN"])
        f.next = W.Text(f, "title", "ink")
        f.next:SetPoint("TOPLEFT", f.nextK, "BOTTOMLEFT", 0, -6)
        f.nextWho = W.Text(f, "small", "inkMuted")
        f.nextWho:SetPoint("TOPLEFT", f.next, "BOTTOMLEFT", 0, -4)

        f.cdTitle = W.Text(f, "label", "inkMuted")
        f.cdTitle:SetPoint("TOPLEFT", 0, -92)
        f.cdTitle:SetText(L["YOUR COOLDOWNS"])
        f.rows = W.List(f, 26, function(row)
            row.who = W.Text(row, "body")
            row.who:SetPoint("LEFT", 0, 0)
            row.who:SetWidth(130)
            row.what = W.Text(row, "body")
            row.what:SetPoint("LEFT", 136, 0)
            row.what:SetWidth(170)
            row.bar = W.Bar(row)
            row.bar:SetPoint("LEFT", 312, 0)
            row.bar:SetWidth(90)
            row.left = W.Text(row, "small", "inkMuted")
            row.left:SetPoint("LEFT", 410, 0)
            row.left:SetWidth(70)
            row.gain = W.Text(row, "body", "gold", "RIGHT")
            row.gain:SetPoint("RIGHT", -4, 0)
            row.gain:SetWidth(150)
            W.GameLink(row, function(self) return recipeRef(self.item and self.item.spell) end)
        end, function(row, r)
            local now = Util.Now()
            local info = ns.Players.CharInfo(r.char)
            row.who:SetText(Theme.ClassText(info.class, info.name))
            row.what:SetText(spellName(r.spell))
            local d = ns.CooldownData[r.spell]
            local left = (r.readyAt and r.readyAt > now) and (r.readyAt - now) or 0
            row.bar:SetValue(1 - left / (d.hours * 3600))
            row.bar:SetColor(left == 0 and "success" or "gold")
            row.left:SetText(W.Duration(left))
            row.gain:SetText(r.perMonth and string.format(L["+%s / month"], ns.Economy.Money(r.perMonth, true))
                or Theme.Hex("muted", L["price missing"]))
        end)
        f.rows:SetPoint("TOPLEFT", f.cdTitle, "BOTTOMLEFT", 0, -6)
        f.rows:SetPoint("RIGHT")
        f.rows:SetHeight(26 * 5)

        f.moreTitle = W.Text(f, "label", "inkMuted")
        f.moreTitle:SetPoint("TOPLEFT", f.rows, "BOTTOMLEFT", 0, -14)
        f.moreTitle:SetText(L["TO EARN MORE: COOLDOWNS YOU DO NOT HAVE"])
        f.more = W.List(f, 24, function(row)
            row.what = W.Text(row, "body")
            row.what:SetPoint("LEFT", 0, 0)
            row.what:SetWidth(260)
            row.req = W.Text(row, "small", "inkMuted")
            row.req:SetPoint("LEFT", 270, 0)
            row.gain = W.Text(row, "body", "gold", "RIGHT")
            row.gain:SetPoint("RIGHT", -4, 0)
            W.GameLink(row, function(self) return recipeRef(self.item and self.item.spell) end)
        end, function(row, m)
            row.what:SetText(spellName(m.spell) .. (ns.CooldownData[m.spell].check and Theme.Hex("muted", " *") or ""))
            row.req:SetText(ns.Professions.LineName(m.line))
            row.gain:SetText(m.perMonth and ("+" .. ns.Economy.Money(m.perMonth, true)) or Theme.Hex("muted", L["price missing"]))
        end)
        f.more:SetPoint("TOPLEFT", f.moreTitle, "BOTTOMLEFT", 0, -6)
        f.more:SetPoint("BOTTOMRIGHT", 0, 22)
        f.note = W.Text(f, "label", "inkMuted")
        f.note:SetPoint("BOTTOMLEFT", 0, 0)
        f.note:SetPoint("RIGHT")
    end

    local function fillEconomy(f, key, player)
        local all = state.econAll or #player.chars < 2
        local e = ns.Economy.OfPlayer(all and player.chars or { key })
        f.kicker:SetText(all and L["ESTIMATED PASSIVE GOLD - ALL CHARACTERS"]
            or string.format(L["ESTIMATED PASSIVE GOLD - %s"], (ns.Players.CharInfo(key).name or key):upper()))
        f.all:SetShown(#player.chars > 1)
        f.all:SetBorderColor(all and "gold" or "line")
        f.total:SetText(string.format(L["~ %s per month"], ns.Economy.Money(e.total, true)))
        f.week:SetText(string.format(L["about %s a week, if every cooldown is used as soon as it is ready"],
            ns.Economy.Money(e.total * 7 / 30, true)))
        local now, nextRow = Util.Now(), nil
        for _, r in ipairs(e.rows) do
            if r.readyAt and (not nextRow or r.readyAt < nextRow.readyAt) then nextRow = r end
        end
        if nextRow then
            f.next:SetText(W.Duration((nextRow.readyAt or 0) - now))
            f.nextWho:SetText(spellName(nextRow.spell) .. "  -  " .. ns.Players.CharInfo(nextRow.char).name)
        else
            f.next:SetText("-")
            f.nextWho:SetText(L["no cooldown known"])
        end
        f.rows:SetItems(e.rows)
        f.more:SetItems(e.missing)
        f.note:SetText(L["Prices: Auctionator or TSM when installed. AH cut 5% included. * to be confirmed in game."])
    end

    local function buildGear(f)
        f.empty = W.Text(f, "body", "inkMuted")
        f.empty:SetPoint("TOPLEFT")
        f.list = W.List(f, 26, function(row)
            row.slot = W.Text(row, "small", "inkMuted")
            row.slot:SetPoint("LEFT", 0, 0)
            row.slot:SetWidth(110)
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(20, 20)
            row.icon:SetPoint("LEFT", 116, 0)
            -- Right to left: the enchant (right edge), the item level, then the
            -- name takes what is left, so nothing leaves the window.
            row.ench = W.Text(row, "small", "inkMuted", "RIGHT")
            row.ench:SetPoint("RIGHT", -8, 0)
            row.ench:SetWidth(200)
            row.il = W.Text(row, "body", "ink", "RIGHT")
            row.il:SetPoint("RIGHT", row.ench, "LEFT", -12, 0)
            row.il:SetWidth(40)
            row.name = W.Text(row, "body")
            row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
            row.name:SetPoint("RIGHT", row.il, "LEFT", -8, 0)
            row:SetScript("OnEnter", function(self)
                if not (self.item and self.item.link) then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink(self.item.link)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
            row:SetScript("OnClick", function(self)
                if self.item and self.item.link then W.ShiftLink(self.item.link:match("item:[%-%d:]+")) end
            end)
        end, function(row, it)
            row.slot:SetText(_G[SLOT_NAMES[it.slot]] or tostring(it.slot))
            local name, quality, ilvl, icon = itemInfo(it.link)
            row.icon:SetTexture(icon or 134400)
            local r, g, b = Theme.QualityColor(quality or it.g.q)
            row.name:SetText(name or ("item:" .. it.g.id))
            row.name:SetTextColor(r, g, b)
            row.il:SetText(tostring(it.g.il or ilvl or ""))
            if ENCHANTABLE[it.slot] then
                row.ench:SetText(it.g.e and Theme.Hex("success", enchantName(it.link) or L["enchanted"])
                    or Theme.Hex("danger", L["no enchant"]))
            else
                row.ench:SetText("")
            end
        end)
        f.list:SetPoint("TOPLEFT")
        f.list:SetPoint("BOTTOMRIGHT")
    end

    local function fillGear(f, key)
        local info = ns.Players.CharInfo(key)
        local items = {}
        for _, slot in ipairs(ns.Characters.SLOTS) do
            local g = info.gear and info.gear[slot]
            if g then items[#items + 1] = { slot = slot, g = g, link = ns.Characters.ItemLink(g) } end
        end
        f.empty:SetShown(#items == 0)
        f.empty:SetText(L["No gear shared by this character."])
        f.list:SetItems(items)
    end

    local function buildContribution(f)
        local t = W.Text(f, "heading", "gold")
        t:SetPoint("TOPLEFT")
        t:SetText(L["Guild contribution"])
        local d = W.Text(f, "body", "inkMuted")
        d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -8)
        W.FitWidth(d, 560)
        d:SetWordWrap(true)
        d:SetText(L["Coming with the guild bank module: deposits, withdrawals and contribution feathers, read by the officers' own clients so nobody can make them up."])
    end


    ----------------------------------------------------------------------
    -- Tags (my characters only): what the picked character is for
    ----------------------------------------------------------------------
    local tagButtons = {}
    local function buildTags(f)
        local t = W.Text(f, "heading", "gold")
        t:SetPoint("TOPLEFT")
        f.title = t
        local d = W.Text(f, "body", "inkMuted")
        d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -8)
        W.FitWidth(d, 600)
        d:SetWordWrap(true)
        d:SetText(L["Pick a character card above, then what it is for: your raider, your PvP character, your crafter... The guild sees it in the roster and can filter by tag."])
        local prev, rowStart
        for i, tag in ipairs(ns.Characters.TAGS) do
            local b = W.Button(f, ns.Characters.TagLabel(tag), "ghost", function()
                if not state.char then return end
                ns.Characters.ToggleTag(tag, state.char)
                if state.player then fillChips(state.player) end
                if tabs.tags then tabs.tags.fill() end
            end)
            b:SetSize(130, 30)
            if i == 1 then
                b:SetPoint("TOPLEFT", d, "BOTTOMLEFT", 0, -14)
                rowStart = b
            elseif (i - 1) % 4 == 0 then
                b:SetPoint("TOPLEFT", rowStart, "BOTTOMLEFT", 0, -8)
                rowStart = b
            else
                b:SetPoint("LEFT", prev, "RIGHT", 8, 0)
            end
            tagButtons[tag] = b
            prev = b
        end
    end
    local function fillTags(f, key)
        f.title:SetText(string.format(L["Tags of %s"], ns.Players.CharInfo(key).name or key))
        local on = {}
        for _, tag in ipairs(ns.Characters.Tags(key)) do on[tag] = true end
        for tag, b in pairs(tagButtons) do b:SetBorderColor(on[tag] and "gold" or "line") end
    end

    function ui.showPlayer()
        local p = state.player
        if not p then return end
        local main = ns.Players.CharInfo(p.main)
        ui.title:SetText(p.nick and (Theme.Hex("gold", p.nick) .. "   " .. Theme.ClassText(main.class, main.name))
            or Theme.ClassText(main.class, main.name))
        if ui.nick and not ui.nick:HasFocus() then ui.nick:SetText(ns.Characters.Nick() or "") end
        local n = #p.chars
        ui.subtitle:SetText(string.format(n > 1 and L["Player - %d characters - %s"] or L["Player - %d character - %s"], n,
            p.online and Theme.Hex("success", L["online"]) or L["offline"]))
        if not state.char then state.char = p.main end
        fillChips(p)
        if tabs[state.tab] then tabs[state.tab].fill() end
    end

    if opts.list then buildList(page) end
    sheetArea(page)
    newSheet("summary", buildSummary, fillSummary)
    if opts.tagging then newSheet("tags", buildTags, fillTags) end
    newSheet("professions", buildProfessions, fillProfessions)
    newSheet("economy", buildEconomy, fillEconomy)
    newSheet("gear", buildGear, fillGear)
    newSheet("talents", buildTalents, fillTalents)
    newSheet("contribution", buildContribution, function() end)
    ui.selectTab(state.tab)
    ns.Bus.On("GET_ITEM_INFO_RECEIVED", function()
        if page:IsVisible() then
            ns.Coalesce("playerview.items", 1, function() if tabs[state.tab] then tabs[state.tab].fill() end end)
        end
    end)

    -- args.char: show this character's player, on this character.
    function view.Show(args)
        if ui.recap then ui.recap:Fill() end
        if opts.list then
            local list = ns.Players.List(state.filter, state.tag)
            ui.list:SetItems(list)
            ui.count:SetText(string.format(L["%d players"], #list))
        end
        if args and args.char then
            state.player = ns.Players.OfChar(args.char)
            state.char = args.char
        elseif opts.mine then
            local me = ns.Characters.Me()
            state.player = me and ns.Players.OfChar(me.key) or nil
            if state.player and not state.char then state.char = state.player.main end
        elseif state.player then
            -- Keep the selection on the same person after a rebuild.
            state.player = ns.Players.OfChar(state.char or state.player.main) or state.player
        else
            for _, p in ipairs(ns.Players.List()) do if p.mine then state.player = p break end end
            state.player = state.player or ns.Players.List()[1]
            state.char = state.player and state.player.main
        end
        if opts.list then ui.list:Refresh() end
        ui.showPlayer()
    end
    return view
end
