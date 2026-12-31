----------------------------------------------------------------------
-- Angry Owl Nest - My hub > My economy (D164, Kawa 2026-12-31)
-- Column = five views; on the right the filters (never scroll), then the view:
--   Overview    gold now, earned, spent, the graph, where it comes from and
--               goes, by character, by zone
--   History     every line, by kind, with a search box
--   Items       item by item: sold, bought, what is left of it
--   Crafting    what I crafted (materials against what it is worth) and the
--               profession cooldowns with their gold per month
--   Farm runs   Start / Pause / Stop and gold per hour; dungeons by themselves
-- One filter for all: period and character. Data: Modules/Ledger.lua, FarmRuns.lua.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local Util, Ledger, Runs, GR = ns.Util, ns.Ledger, ns.FarmRuns, ns.GuideReader

local ICON = "Interface\\Icons\\"
local PAD, ROW = 12, 22
local QUESTION = ICON .. "INV_Misc_QuestionMark"

local VIEWS = {
    { key = "overview", name = "Overview", icon = "INV_Misc_Coin_02", tip = "Your gold, what you earned and spent, day by day." },
    { key = "history", name = "History", icon = "INV_Misc_Note_01", tip = "Every sale, purchase, craft... line by line." },
    { key = "items", name = "Items", icon = "INV_Misc_Bag_10", tip = "Item by item: what you sold, what you bought, what is left." },
    { key = "crafts", name = "Crafting", icon = "Trade_BlackSmithing", tip = "What your crafts cost and what they are worth. Your profession cooldowns." },
    { key = "runs", name = "Farm runs", icon = "INV_Misc_PocketWatch_01", tip = "Gold per hour of your farms and dungeons." },
}
local PERIODS = { { 1, "Today" }, { 7, "7 days" }, { 30, "30 days" }, { Ledger.ALL, "All" } }
local KINDS = { all = "Everything", sold = "Sales", bought = "Purchases", craft = "Crafts", loot = "Looted coins", quest = "Quest rewards",
    people = "Trades and mail", costs = "Repairs, training, flights", guild = "Guild bank", other = "Other" }

-- One name, one icon and one History filter per source ("i" = in, "x" = out).
local SOURCE = {
    iloot = { "Looted coins", "INV_Misc_Coin_01", "loot" }, iquest = { "Quest rewards", "INV_Misc_Note_02", "quest" },
    ivendor = { "Vendor sales", "INV_Misc_Bag_10", "sold" }, iauction = { "Auction sales", "INV_Hammer_15", "sold" },
    itrade = { "Player trades", "INV_Misc_GroupLooking", "people" }, imail = { "Mail from players", "INV_Letter_15", "people" },
    iother = { "Other", "INV_Misc_QuestionMark", "other" }, iguild = { "Taken from the guild bank", "INV_Shirt_GuildTabard_01", "guild" },
    xrepair = { "Repairs", "Trade_BlackSmithing", "costs" }, xbuy = { "Vendor purchases", "INV_Misc_Bag_08", "bought" },
    xauction = { "Auction purchases and fees", "INV_Hammer_15", "bought" }, xtrain = { "Training and talents", "INV_Misc_Book_11", "costs" },
    xflight = { "Flights", "Ability_Hunter_EagleEye", "costs" }, xtrade = { "Player trades", "INV_Misc_GroupLooking", "people" },
    xmail = { "Mail sent and postage", "INV_Letter_15", "people" }, xother = { "Other", "INV_Misc_QuestionMark", "other" },
    xguild = { "Put in the guild bank", "INV_Shirt_GuildTabard_01", "guild" }, craft = { "Crafted", "Trade_BlackSmithing", "craft" },
}
-- What a History line says when no item is known, and next to the item when there is one.
local VERB = { ivendor = "Sold to a vendor", iauction = "Sold at the auction house", xbuy = "Bought from a vendor",
    xauction = "Bought at the auction house", craft = "Crafted" }
local FLAG = { dep = "Auction deposit", back = "Auction bid given back", undo = "Bought back from the vendor" }

local st = { view = "overview", days = 7, char = nil, kind = "all", text = "", best = false }
local ui = {}
local fill

local function money(copper) return ns.Economy.Money(copper) end
-- "+12g 40s" green, "-3g" white: the sign says it, the colour helps.
local function signed(copper)
    if copper > 0 then return Theme.Hex("success", "+" .. money(copper)) end
    return money(copper)
end
local function filter() return { days = st.days, char = st.char, kind = st.kind, text = st.text } end
local function charText(key)
    local info = ns.Players.CharInfo(key) or {}
    return Theme.ClassText(info.class, info.name or key)
end
local function inner(frame) return math.max(200, (frame:GetWidth() or 0)) end

----------------------------------------------------------------------
-- Pieces
----------------------------------------------------------------------
-- [<] what is picked [>] : a picker for lists longer than a row of buttons.
local function cycler(parent, width, step)
    local p = W.Stepper(parent, step)
    p.minus.label:SetText("<")
    p.plus.label:SetText(">")
    p.value:SetWidth(width)
    p.value:SetFont(Theme.FONT_BODY, Theme.SIZE.body, "")
    p.value:SetWordWrap(false)
    return p
end

local function cycle(list, now, dir)
    local at = 1
    for i, v in ipairs(list) do if v == now then at = i end end
    return list[(at - 1 + dir) % #list + 1]
end

-- Rows made once and filled again: rows:Get(i) -> a button with icon, name, sub (right, grey) and value (right).
local function rowPool(parent, onClick)
    local rows = {}
    function rows:Get(i)
        local r = self[i]
        if r then r:Show(); return r end
        r = CreateFrame("Button", nil, parent)
        r:SetHeight(ROW)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetPoint("LEFT", 0, 0)
        r.value = W.Text(r, "body", "ink", "RIGHT")
        r.value:SetPoint("RIGHT", 0, 0)
        r.sub = W.Text(r, "small", "inkMuted", "RIGHT")
        r.sub:SetPoint("RIGHT", -104, 0)
        r.name = W.Text(r, "body", "ink")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
        r.name:SetWordWrap(false)
        r.bar = W.Bar(r, "gold")
        r.bar:Hide()
        if onClick then
            r:SetScript("OnClick", W.Safe(function(b) onClick(b.data) end))
            r:SetScript("OnEnter", function(b)
                b.name:SetTextColor(Theme.Color("goldBright"))
                if b.tip and GameTooltip then
                    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
                    GameTooltip:SetText(b.tip, 1, 1, 1, 1, true)
                    GameTooltip:Show()
                end
            end)
            r:SetScript("OnLeave", function(b)
                b.name:SetTextColor(Theme.Color("ink"))
                if GameTooltip then GameTooltip:Hide() end
            end)
        end
        self[i] = r
        return r
    end
    function rows:Rest(from) for i = from, #self do self[i]:Hide() end end
    return rows
end

----------------------------------------------------------------------
-- The graph: earned above the line, spent below it
----------------------------------------------------------------------
local PLOT_H = 110
local function graph(parent)
    local c = W.IconCard(parent, "INV_Misc_Spyglass_03", L["DAY BY DAY"])
    c.legend = W.Text(c, "small", "ink", "RIGHT")
    c.legend:SetPoint("TOPRIGHT", -PAD, -14)
    local swatch = "|T" .. Theme.WHITE .. ":8:8:0:0:8:8:0:8:0:8:%s|t "
    c.legend:SetText(swatch:format("109:186:101") .. L["Earned"] .. "     " .. swatch:format("171:125:43") .. L["Spent"])
    c.read = W.Text(c, "body", "inkMuted")
    c.read:SetPoint("TOPLEFT", PAD, -38)
    c.read:SetPoint("RIGHT", -PAD, 0)
    c.read:SetWordWrap(false)
    local plot = CreateFrame("Frame", nil, c)
    plot:SetPoint("TOPLEFT", PAD, -60)
    plot:SetPoint("RIGHT", -PAD, 0)
    plot:SetHeight(PLOT_H)
    c.plot, c.cols = plot, {}
    local base = plot:CreateTexture(nil, "ARTWORK")
    base:SetTexture(Theme.WHITE)
    base:SetVertexColor(Theme.Color("inkMuted"))
    base:SetHeight(1)
    local function bar(col, color)
        local t = col:CreateTexture(nil, "ARTWORK")
        t:SetTexture(Theme.WHITE)
        t:SetVertexColor(Theme.Color(color))
        return t
    end
    local function column(i)
        local col = c.cols[i]
        if col then col:Show(); return col end
        col = CreateFrame("Frame", nil, plot)
        col:EnableMouse(true)
        col.hover = col:CreateTexture(nil, "BACKGROUND")
        col.hover:SetTexture(Theme.WHITE)
        col.hover:SetVertexColor(Theme.Color("panel"))
        col.hover:SetAllPoints()
        col.hover:Hide()
        col.up, col.down = bar(col, "success"), bar(col, "goldDeep")
        col.label = W.Text(col, "label", "inkMuted", "CENTER")
        col.label:SetPoint("TOP", col, "BOTTOM", 0, -3)
        col:SetScript("OnEnter", function(self) self.hover:Show(); c.read:SetText(self.text) end)
        col:SetScript("OnLeave", function(self) self.hover:Hide(); c.read:SetText(c.rest) end)
        c.cols[i] = col
        return col
    end
    function c:Draw(bars, width)
        local up, down = 0, 0
        for _, b in ipairs(bars) do up, down = math.max(up, b.income), math.max(down, b.spent) end
        local top = math.max(1, up + down)
        local zero = math.floor(down / top * (PLOT_H - 2))              -- height of the line above the bottom
        base:ClearAllPoints()
        base:SetPoint("BOTTOMLEFT", 0, zero)
        base:SetPoint("BOTTOMRIGHT", 0, zero)
        c.rest = up + down > 0 and L["Hover a bar for its numbers."] or L["Nothing yet in this period. Play, and it fills by itself."]
        c.read:SetText(c.rest)
        local step = width / #bars
        local w = math.max(3, math.min(24, step - 2))
        local every = math.max(1, math.ceil(46 / step))                 -- a date under every nth bar
        for i, b in ipairs(bars) do
            local col = column(i)
            col:ClearAllPoints()
            col:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", (i - 1) * step, 0)
            col:SetSize(step, PLOT_H)
            local h1, h2 = b.income / top * (PLOT_H - 2), b.spent / top * (PLOT_H - 2)
            col.up:ClearAllPoints()
            col.up:SetPoint("BOTTOM", col, "BOTTOM", 0, zero + 1)
            col.up:SetSize(w, math.max(1, h1))
            col.up:SetShown(b.income > 0)
            col.down:ClearAllPoints()
            col.down:SetPoint("TOP", col, "BOTTOM", 0, zero)
            col.down:SetSize(w, math.max(1, h2))
            col.down:SetShown(b.spent > 0)
            local name = Util.Day(b.at)
            if b.month then name = name:match("^%a+") end
            col.label:SetText((#bars - i) % every == 0 and name or "")
            col.text = Theme.Hex("goldBright", b.month and name or Util.Day(b.at, true)) .. "     " .. string.format(L["Earned %s"], money(b.income))
                .. "     " .. string.format(L["Spent %s"], money(b.spent)) .. "     " .. string.format(L["Difference %s"], money(b.income - b.spent))
        end
        for i = #bars + 1, #c.cols do c.cols[i]:Hide() end
        c.title:SetText(bars[1] and bars[1].month and L["MONTH BY MONTH"] or L["DAY BY DAY"])
    end
    return c
end

----------------------------------------------------------------------
-- Overview
----------------------------------------------------------------------
local function toHistory(kind) st.view, st.kind, st.text = "history", kind, ""; ui.search:SetText(""); fill() end

local function buildOverview(page)
    local s = GR.Stack(page)
    ui.overview = s
    -- Four numbers.
    local t = W.Card(s)
    ui.tiles = t
    for i, def in ipairs({ { "gold", "GOLD NOW" }, { "income", "EARNED" }, { "spent", "SPENT" }, { "net", "DIFFERENCE" } }) do
        local k = W.Text(t, "label", "inkMuted")
        k:SetText(L[def[2]])
        local v = W.Text(t, "title", "goldBright")
        v:SetWordWrap(false)
        t[i] = { key = def[1], k = k, v = v }
    end
    t.note = W.Text(t, "small", "inkMuted")
    t.note:SetPoint("TOPLEFT", PAD, -58)
    t.note:SetPoint("RIGHT", -PAD, 0)
    t.note:SetWordWrap(true)
    t.note:SetJustifyV("TOP")
    ui.graph = graph(s)
    ui.from = W.IconCard(s, "INV_Misc_Coin_01", L["WHERE IT COMES FROM"])
    ui.to = W.IconCard(s, "INV_Misc_Bag_08", L["WHERE IT GOES"])
    ui.who = W.IconCard(s, "INV_Misc_GroupLooking", L["BY CHARACTER"])
    ui.zones = W.IconCard(s, "INV_Misc_Map_01", L["COINS AND QUESTS BY ZONE"])
    local click = function(kind) toHistory(kind) end
    ui.from.rows, ui.to.rows = rowPool(ui.from, click), rowPool(ui.to, click)
    ui.who.rows = rowPool(ui.who, function(key) st.char = st.char ~= key and key or nil; fill() end)
    ui.zones.rows = rowPool(ui.zones)
    for _, c in ipairs({ ui.from, ui.to, ui.who, ui.zones }) do
        c.none = W.Text(c, "body", "inkMuted")
        c.none:SetPoint("TOPLEFT", PAD, -38)
        c.none:SetText(L["Nothing yet in this period."])
    end
end

-- A card of rows with a bar for each one's share. list = { { icon, name, v, text, sub, data, tip, texture, coords } }.
-- Returns its height.
local function barCard(c, list, width, noBars)
    local most = 0
    for _, x in ipairs(list) do most = math.max(most, x.v or 0) end
    c.none:SetShown(#list == 0)
    local w = width - 2 * PAD
    local barW = noBars and 0 or math.floor(w * 0.28)
    for i, x in ipairs(list) do
        local r = c.rows:Get(i)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", PAD, -36 - (i - 1) * ROW)
        r:SetWidth(w)
        r.icon:SetTexture(x.texture or ICON .. x.icon)
        local k = x.coords or { 0.08, 0.92, 0.08, 0.92 }
        r.icon:SetTexCoord(k[1], k[2], k[3], k[4])
        r.name:SetText(x.name)
        r.value:SetText(x.text)
        r.value:SetWidth(100)
        r.sub:SetText(x.sub or "")
        r.name:SetWidth(math.max(60, w - 22 - 104 - barW - 8 - (x.sub and 150 or 0)))
        r.bar:SetShown(not noBars)
        if not noBars then
            r.bar:ClearAllPoints()
            r.bar:SetPoint("RIGHT", r, "RIGHT", -104, 0)
            r.bar:SetWidth(barW)
            r.bar:SetValue(most > 0 and (x.v or 0) / most or 0)
        end
        r.data, r.tip = x.data, x.tip
    end
    c.rows:Rest(#list + 1)
    return 36 + math.max(1, #list) * ROW + PAD - 4
end

local function sources(side, totals)
    local list = {}
    for k, v in pairs(totals) do
        local d = SOURCE[side .. k]
        if d and v > 0 then
            list[#list + 1] = { icon = d[2], name = L[d[1]], v = v, text = money(v), data = d[3], tip = L["Click to see the lines."] }
        end
    end
    table.sort(list, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.name < b.name end)
    return list
end

local function fillOverview()
    local s, sum = ui.overview, Ledger.Summary(filter())
    local w = inner(s) - 22
    s:Begin()
    -- The four numbers.
    local each = math.floor((w - 2 * PAD) / 4)
    for i, t in ipairs(ui.tiles) do
        t.k:ClearAllPoints()
        t.k:SetPoint("TOPLEFT", PAD + (i - 1) * each, -PAD)
        t.v:ClearAllPoints()
        t.v:SetPoint("TOPLEFT", PAD + (i - 1) * each, -PAD - 16)
        t.v:SetWidth(each - 6)
        t.v:SetText(t.key == "gold" and sum.unknown > 0 and sum.gold == 0 and "?" or money(sum[t.key]))
    end
    local notes = {}
    if sum.unknown > 0 then
        notes[#notes + 1] = string.format(L["Gold of %d character(s) not known yet: log in with them once."], sum.unknown)
    end
    if (sum.guild.i or 0) + (sum.guild.x or 0) > 0 then
        notes[#notes + 1] = string.format(L["Guild bank (not counted above): %s put in, %s taken out."], money(sum.guild.x), money(sum.guild.i))
    end
    ui.tiles.note:SetWidth(w - 2 * PAD)
    ui.tiles.note:SetText(table.concat(notes, "\n"))
    s:Place(ui.tiles, 58 + (#notes > 0 and (ui.tiles.note:GetStringHeight() or 0) + PAD or 0))
    ui.graph:Draw(sum.bars, w - 2 * PAD)
    s:Place(ui.graph, 60 + PLOT_H + 28)
    s:Place(ui.from, barCard(ui.from, sources("i", sum.i), w))
    s:Place(ui.to, barCard(ui.to, sources("x", sum.x), w))
    local chars = {}
    for _, c in ipairs(sum.chars) do
        local l, r, t, b = Theme.ClassCoords(c.class)
        chars[#chars + 1] = { texture = Theme.CLASS_ICONS, coords = { l, r, t, b }, name = Theme.ClassText(c.class, c.name),
            text = c.gold and money(c.gold) or Theme.Hex("muted", L["not known yet"]),
            sub = Theme.Hex("success", "+" .. ns.Economy.Money(c.income, c.income >= 10000)) .. "   -" .. ns.Economy.Money(c.spent, c.spent >= 10000),
            data = c.key, tip = st.char == c.key and L["Click to see all your characters again."] or L["Click to see only this character."] }
    end
    s:Place(ui.who, barCard(ui.who, chars, w, true))
    local zones = {}
    for i = 1, math.min(8, #sum.zones) do
        local z = sum.zones[i]
        zones[i] = { icon = "INV_Misc_Map_01", name = z.name, v = z.v, text = money(z.v) }
    end
    s:Place(ui.zones, barCard(ui.zones, zones, w))
    s:Finish(true)
end

----------------------------------------------------------------------
-- Lists: History, Items, past runs (two lines each: what, then the details)
----------------------------------------------------------------------
local function makeRow(row)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(26, 26)
    row.icon:SetPoint("LEFT", 2, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.value = W.Text(row, "body", "ink", "RIGHT")
    row.value:SetPoint("TOPRIGHT", -6, -5)
    row.value:SetWidth(130)
    row.sub = W.Text(row, "small", "inkMuted", "RIGHT")
    row.sub:SetPoint("BOTTOMRIGHT", -6, 5)
    row.sub:SetWidth(170)
    row.sub:SetWordWrap(false)
    row.name = W.Text(row, "body", "ink")
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
    row.name:SetPoint("RIGHT", row.value, "LEFT", -6, 0)
    row.name:SetWordWrap(false)
    row.more = W.Text(row, "small", "inkMuted")
    row.more:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 0)
    row.more:SetPoint("RIGHT", row.sub, "LEFT", -6, 0)
    row.more:SetWordWrap(false)
    row.line = row:CreateTexture(nil, "BACKGROUND")
    row.line:SetTexture(Theme.WHITE)
    row.line:SetVertexColor(Theme.Color("line"))
    row.line:SetHeight(1)
    row.line:SetPoint("BOTTOMLEFT")
    row.line:SetPoint("BOTTOMRIGHT")
    W.GameLink(row, function(self) return self.itemId end)     -- hover = tooltip, shift-click = link in chat (D163)
end

-- The grey text on the right takes only the room it needs, the details get the rest.
local function setSub(row, text)
    row.sub:SetText(text)
    row.sub:SetWidth(text == "" and 1 or math.min(170, (row.sub:GetStringWidth() or 0) + 6))
end

local function setItem(row, id, fallback)
    row.itemId = id
    local icon
    if id then
        local ok, tex = pcall(function() return C_Item.GetItemIconByID(id) end)
        icon = ok and tex or nil
    end
    row.icon:SetTexture(icon or fallback)
end

local function itemName(id, name)
    local link = id and W.ItemLink(id, name)
    return link or name
end

local function listCard(page, title, fillRow)
    local c = W.Card(page)
    c.head = W.Text(c, "small", "inkMuted")
    c.head:SetPoint("TOPLEFT", PAD, -10)
    c.head:SetPoint("RIGHT", -PAD, 0)
    c.head:SetWordWrap(false)
    c.none = W.Text(c, "body", "inkMuted")
    c.none:SetPoint("TOPLEFT", PAD, -36)
    c.none:SetPoint("RIGHT", -PAD, 0)
    c.none:SetWordWrap(true)
    c.none:SetText(title)
    c.list = W.List(c, 38, makeRow, fillRow)
    c.list:SetPoint("TOPLEFT", 8, -28)
    c.list:SetPoint("BOTTOMRIGHT", -8, 8)
    function c:Put(items)
        self.none:SetShown(#items == 0)
        self.list:SetItems(items)
    end
    return c
end

local function when(t)
    return (ns.Tax.DayKey(t) == ns.Tax.DayKey() and L["Today"] or Util.Day(t)) .. " " .. Util.Clock(t)
end

local function fillLine(row, e)
    local r = e.row
    local d = SOURCE[r.k] or SOURCE.iother
    local id = Ledger.ItemId(r)
    setItem(row, id, ICON .. d[2])
    local n = (r.n or 1) > 1 and Theme.Hex("goldPale", " x" .. r.n) or ""
    local what = FLAG[r.f] or VERB[r.k]
    local bits = { when(r.t) }
    if r.k == "craft" then
        row.name:SetText(itemName(id, Ledger.CraftName(r)) .. n)
        row.value:SetText(Theme.Hex("muted", r.o and "~ " .. money(r.o) or "?"))
        setSub(row, (r.m or 0) > 0 and string.format(L["materials ~ %s"], money(r.m)) or "")
        bits[#bits + 1] = L["Crafted"]
    else
        if r.s then
            row.name:SetText(itemName(id, r.s) .. n)
            bits[#bits + 1] = what and L[what]
        else row.name:SetText(L[what or d[1]]) end
        row.value:SetText(signed(r.v))
        setSub(row, (r.n or 1) > 1 and string.format(L["%s each"], money(math.abs(r.v) / r.n)) or "")
    end
    if r.w then bits[#bits + 1] = r.w end
    if r.z then bits[#bits + 1] = r.z end
    if not st.char then bits[#bits + 1] = charText(e.char) end
    row.more:SetText(table.concat(bits, "  -  "))
end

local function fillHistory()
    local rows = Ledger.Rows(filter())
    local up, down = 0, 0
    for _, e in ipairs(rows) do
        local v = e.row.v or 0
        if v > 0 then up = up + v else down = down - v end
    end
    ui.history.head:SetText(string.format(L["%d lines"], #rows) .. "     " .. Theme.Hex("success", "+" .. money(up)) .. "     -" .. money(down)
        .. (st.days > Ledger.KEEP_DAYS and "     " .. string.format(L["The last %d days are kept line by line."], Ledger.KEEP_DAYS) or ""))
    ui.history:Put(rows)
end

local function fillItemRow(row, it)
    setItem(row, it.id, QUESTION)
    row.name:SetText(itemName(it.id, it.name))
    row.value:SetText(signed(it.net))
    setSub(row, "")
    local bits = {}
    if it.inV ~= 0 then bits[#bits + 1] = string.format(L["Sold %d for %s"], it.inN, money(it.inV)) end
    if it.outV ~= 0 then bits[#bits + 1] = string.format(L["Bought %d for %s"], it.outN, money(it.outV)) end
    row.more:SetText(table.concat(bits, "  -  "))
end

local function fillItems()
    local items = Ledger.Items(filter())
    local net = 0
    for _, it in ipairs(items) do net = net + it.net end
    ui.items.head:SetText(string.format(L["%d items"], #items) .. "     " .. string.format(L["Sold less bought: %s"], signed(net)) .. "     "
        .. L["Auction cut taken off, deposits not included."])
    ui.items:Put(items)
end

----------------------------------------------------------------------
-- Crafting
----------------------------------------------------------------------
local function spellName(id)
    local ok, name = pcall(function() return C_Spell.GetSpellName(id) end)
    return ok and name or ("spell:" .. id)
end

local function fillCrafts()
    local s = ui.crafts
    local list, total = Ledger.Crafts(filter())
    s:Begin()
    local lines = {}
    if #list == 0 then
        lines[1] = Theme.Hex("muted", L["Nothing crafted in this period. Craft something: it is written down by itself."])
    else
        lines[1] = string.format(L["%d made. Materials ~ %s, worth ~ %s: %s"], total.n, money(total.mats), money(total.worth), signed(total.worth - total.mats))
        lines[2] = ""
    end
    for i, c in ipairs(list) do
        if i > 40 then break end
        local name = c.id and W.ItemLink(c.id, c.name) or W.SpellLink(c.recipe, c.name)
        local text = c.unknown and Theme.Hex("muted", L["price missing"])
            or string.format(L["materials ~ %s, worth ~ %s: %s"], money(c.mats), money(c.worth), signed(c.worth - c.mats))
        lines[#lines + 1] = name .. Theme.Hex("goldPale", " x" .. c.n) .. "   " .. text
    end
    s:Card(ICON .. "Trade_BlackSmithing", L["WHAT I CRAFTED"], table.concat(lines, "\n"))

    -- The profession cooldowns (the first My economy, D71).
    local keys = {}
    for _, c in ipairs(Ledger.Chars()) do if not st.char or st.char == c.key then keys[#keys + 1] = c.key end end
    local e = ns.Economy.OfPlayer(keys)
    lines = {}
    local now = Util.Now()
    if #e.rows > 0 then
        lines[1] = string.format(L["~ %s per month, if every cooldown is used as soon as it is ready."], Theme.Hex("goldBright", money(e.total)))
        lines[2] = ""
    else lines[1] = Theme.Hex("muted", L["None of these characters has a profession cooldown (Mooncloth, transmutes, Salt Shaker)."]) end
    for _, r in ipairs(e.rows) do
        local left = r.readyAt and r.readyAt > now and r.readyAt - now or 0
        lines[#lines + 1] = W.SpellLink(r.spell, spellName(r.spell)) .. "   " .. charText(r.char) .. "   "
            .. Theme.Hex(left == 0 and "success" or "muted", W.Duration(left)) .. "   "
            .. (r.perMonth and string.format(L["%s / month"], signed(r.perMonth)) or Theme.Hex("muted", L["price missing"]))
    end
    if #e.missing > 0 and not st.char then
        lines[#lines + 1] = ""
        lines[#lines + 1] = Theme.Hex("gold", L["Cooldowns you do not have"])
        for _, m in ipairs(e.missing) do
            lines[#lines + 1] = W.SpellLink(m.spell, spellName(m.spell)) .. "   " .. Theme.Hex("muted", ns.Professions.LineName(m.line)) .. "   "
                .. (m.perMonth and string.format(L["%s / month"], signed(m.perMonth)) or Theme.Hex("muted", L["price missing"]))
        end
    end
    s:Card(ICON .. "INV_Misc_PocketWatch_02", L["PROFESSION COOLDOWNS"], table.concat(lines, "\n"))
    s:Card(ICON .. "INV_Misc_Coin_04", L["HOW IT IS WORKED OUT"], L["Estimates, never counted as gold earned."]
        .. " " .. L["Prices come from Auctionator or TradeSkillMaster on the day you craft; without one of them, most prices are missing."]
        .. " " .. L["The auction cut (5%) is taken off. An item nobody lists counts at its vendor price."])
    s:Finish()
end

----------------------------------------------------------------------
-- Farm runs
----------------------------------------------------------------------
local function clockText(seconds)
    seconds = math.floor(seconds)
    if seconds >= 3600 then return string.format("%d:%02d:%02d", math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60) end
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function fillRunCard()
    local c, r = ui.run, Runs.Now()
    c.start:SetShown(not r)
    c.pause:SetShown(r ~= nil)
    c.stop:SetShown(r ~= nil)
    if not r then
        c.text:SetText(L["No run going on."])
        c.more:SetText(L["Click Start before you farm. Dungeons and raids start by themselves."])
        return
    end
    c.pause.label:SetText(r.paused and L["Resume"] or L["Pause"])
    c.text:SetText(r.place .. "   " .. Theme.Hex(r.paused and "muted" or "goldBright", clockText(r.seconds)) .. (r.paused and "   " .. Theme.Hex("muted", L["paused"]) or ""))
    c.more:SetText(string.format(L["Coins %s, loot ~ %s (%d items)"], money(r.coin), money(r.loot), r.items) .. "   "
        .. string.format(L["%s per hour"], Theme.Hex("goldBright", money(r.hour))))
end

local function buildRuns(page)
    local c = W.IconCard(page, "INV_Misc_PocketWatch_01", L["THIS RUN"])
    ui.run = c
    c:SetHeight(92)
    c.start = W.Button(c, L["Start"], "primary", function() Runs.Start() end)
    c.stop = W.Button(c, L["Stop"], "primary", function() Runs.Stop() end)
    c.pause = W.Button(c, L["Pause"], "ghost", function() local r = Runs.Now(); if r then Runs.Pause(not r.paused) end end)
    for _, b in ipairs({ c.start, c.stop, c.pause }) do b:SetSize(80, 26) end
    c.start:SetPoint("TOPRIGHT", -PAD, -10)
    c.stop:SetPoint("TOPRIGHT", -PAD, -10)
    c.pause:SetPoint("RIGHT", c.stop, "LEFT", -8, 0)
    c.text = W.Text(c, "title", "ink")
    c.text:SetPoint("TOPLEFT", PAD, -42)
    c.text:SetPoint("RIGHT", -PAD, 0)
    c.text:SetWordWrap(false)
    c.more = W.Text(c, "body", "inkMuted")
    c.more:SetPoint("TOPLEFT", PAD, -66)
    c.more:SetPoint("RIGHT", -PAD, 0)
    c.more:SetWordWrap(false)
    local wait = 0
    c:SetScript("OnUpdate", function(_, dt)
        wait = wait + (dt or 0)
        if wait >= 1 then wait = 0; fillRunCard() end
    end)
    ui.runs = listCard(page, L["No run in this period yet."], function(row, r)
        row.itemId = nil
        row.icon:SetTexture(ICON .. (r.auto and "INV_Misc_Key_13" or "INV_Misc_Herb_07"))
        row.name:SetText(r.place .. "   " .. Theme.Hex("muted", W.Duration(r.seconds)))
        row.value:SetText(Theme.Hex("goldBright", string.format(L["%s / hour"], ns.Economy.Money(r.hour))))
        setSub(row, string.format(L["coins only: %s / hour"], ns.Economy.Money(r.coinHour)))
        row.more:SetText(when(r.at) .. "  -  " .. string.format(L["coins %s, loot ~ %s"], money(r.coin), money(r.loot))
            .. (st.char and "" or "  -  " .. charText(r.char)))
    end)
    ui.sort = W.Button(ui.runs, L["Best first"], "ghost", function() st.best = not st.best; fill() end)
    ui.sort:SetSize(84, 20)
    ui.sort:SetPoint("TOPRIGHT", -8, -5)
end

local function fillRuns()
    fillRunCard()
    ui.sort:SetBorderColor(st.best and "gold" or "line")
    local list = Runs.List(filter(), st.best)
    ui.runs.head:SetText(string.format(L["%d runs. Loot is an estimate, not gold earned."], #list))
    ui.runs:Put(list)
end

----------------------------------------------------------------------
-- The page
----------------------------------------------------------------------
local function picked(col)
    for _, b in ipairs(col.buttons or {}) do if b:IsShown() and b.key == st.view then return b end end
end

local function charKeys()
    local keys = { "" }
    for _, c in ipairs(Ledger.Chars()) do keys[#keys + 1] = c.key end
    return keys
end

function fill()
    if not ui.col then return end
    local items = {}
    for _, v in ipairs(VIEWS) do items[#items + 1] = { key = v.key, name = L[v.name], icon = ICON .. v.icon, tip = L[v.tip] } end
    ui.col:Fill(items, st.view)
    ui.thread:Link(picked(ui.col), ui.hook)
    for i, p in ipairs(PERIODS) do ui.period[i]:SetBorderColor(st.days == p[1] and "gold" or "line") end
    ui.char.value:SetText(st.char and charText(st.char) or L["All characters"])
    local history, search = st.view == "history", st.view == "history" or st.view == "items"
    ui.kind.value:SetText(L[KINDS[st.kind]])
    for _, b in pairs({ ui.kind.minus, ui.kind.value, ui.kind.plus }) do b:SetShown(history) end
    ui.search:SetShown(search)
    ui.search:ClearAllPoints()
    ui.search:SetPoint("LEFT", history and ui.kind.plus or ui.char.plus, "RIGHT", 10, 0)
    ui.search:SetPoint("RIGHT", ui.filters, "RIGHT", -PAD, 0)
    local body = { overview = ui.overview, history = ui.history, items = ui.items, crafts = ui.crafts, runs = ui.runs }
    for key, f in pairs(body) do f:SetShown(key == st.view) end
    ui.run:SetShown(st.view == "runs")
    if st.view == "overview" then fillOverview() elseif st.view == "history" then fillHistory() elseif st.view == "items" then fillItems()
    elseif st.view == "crafts" then fillCrafts() else fillRuns() end
end

local function build(page)
    ui.thread = W.GoldThread(page)
    ui.col = W.IconColumn(page, function(key) st.view = key; fill() end)
    ui.col:SetPoint("TOPLEFT", 0, 0)
    ui.col:SetPoint("BOTTOMLEFT", 0, 0)

    local f = W.Card(page)
    ui.filters = f
    f:SetPoint("TOPLEFT", ui.col, "TOPRIGHT", W.COL_GAP, 0)
    f:SetPoint("RIGHT", -8, 0)
    f:SetHeight(76)
    ui.hook = CreateFrame("Frame", nil, f)            -- where the gold thread meets the card
    ui.hook:SetSize(1, 1)
    ui.hook:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -24)
    ui.period = {}
    for i, p in ipairs(PERIODS) do
        local b = W.Button(f, L[p[2]], "ghost", function() st.days = p[1]; fill() end)
        b:SetSize(74, 24)
        if i == 1 then b:SetPoint("TOPLEFT", PAD, -10) else b:SetPoint("LEFT", ui.period[i - 1], "RIGHT", 6, 0) end
        ui.period[i] = b
    end
    ui.char = cycler(f, 104, function(dir)
        local key = cycle(charKeys(), st.char or "", dir)
        st.char = key ~= "" and key or nil
        fill()
    end)
    ui.char.minus:SetPoint("TOPLEFT", PAD, -42)
    ui.kind = cycler(f, 100, function(dir) st.kind = cycle(Ledger.KINDS, st.kind, dir); fill() end)
    ui.kind.minus:SetPoint("LEFT", ui.char.plus, "RIGHT", 10, 0)
    ui.search = W.Input(f, L["Search"])
    ui.search:SetScript("OnTextChanged", function(box)
        local text = box:GetText() or ""
        if text == st.text then return end
        st.text = text
        if st.view == "history" then fillHistory() elseif st.view == "items" then fillItems() end
    end)

    buildOverview(page)
    ui.history = listCard(page, L["Nothing here yet. Sell, buy, craft or loot: it is written down by itself."], fillLine)
    ui.items = listCard(page, L["No item bought or sold in this period."], fillItemRow)
    ui.crafts = GR.Stack(page)
    buildRuns(page)
    ui.run:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -10)
    ui.run:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    for _, v in ipairs({ ui.history, ui.items, ui.runs }) do
        v:SetPoint("TOPLEFT", v == ui.runs and ui.run or f, "BOTTOMLEFT", 0, -10)
        v:SetPoint("BOTTOMRIGHT", -8, 8)
    end
    for _, v in ipairs({ ui.overview, ui.crafts }) do
        v:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -10)
        v:SetPoint("BOTTOMRIGHT", 14, 8)
        v:HookScript("OnSizeChanged", function() ns.Coalesce("ledger.size", 0.2, function() if page:IsVisible() then fill() end end) end)
    end
    -- New lines while I look: not more than once every 2 seconds, and only this page.
    ns.Bus.On("Ledger.Changed", function()
        if ns.Window.Current() == "character/economy" and page:IsVisible() then
            ns.Coalesce("ledger.page", 2, function() if page:IsVisible() then fill() end end)
        end
    end)
end

local function show(_, args)
    if type(args) == "table" and args.view then st.view = args.view end
    fill()
end

ns.Window.AddPage({ section = "character", key = "economy", title = "My economy", order = 5.5, build = build, show = show })
