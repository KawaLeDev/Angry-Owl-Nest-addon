----------------------------------------------------------------------
-- Angry Owl Nest - Points > Guild points and Officers > Officer tools
--   Contribution  everyone's guild points (gifts and event attendance, valued
--             by the officers' rules), and how they were earned.
--   Officers  the guild rules (point values), editable by officers and
--             readable by all; an overview of who runs which add-on version,
--             and (officers only) who accepted the charter.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local P, R = ns.Points, ns.Rules

local DETAIL_W = 310
local OFFICER_TIPS = "Guild > Guild farm: post what to farm.\n"
    .. "Feathers > Donations: record gifts (after a trade to you, the add-on asks).\n"
    .. "Guild > Banlist: clear a name for the whole guild.\nMe > My settings: export everything for the Discord bot."

local function itemName(id)
    if id == ns.Farm.GOLD then return L["Gold"], "Interface\\Icons\\INV_Misc_Coin_01" end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, icon
    if get then
        local ok, n, _, _, _, _, _, _, _, _, tex = pcall(get, id)
        if ok then name, icon = n, tex end
    end
    if not icon and C_Item and C_Item.GetItemIconByID then
        local ok, tex = pcall(C_Item.GetItemIconByID, id)
        if ok then icon = tex end
    end
    return name or string.format(L["Item #%d"], id), icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- "2.5" -> 250 hundredths; nil when not a number >= 0.
local function hundredths(text)
    local v = tonumber((tostring(text or ""):gsub(",", ".")))
    if not v or v < 0 or v > 1000000 then return nil end
    return math.floor(v * 100 + 0.5)
end

----------------------------------------------------------------------
-- Economy > Points
----------------------------------------------------------------------
local ps = { selected = nil }
local pui = {}

local function fillPlayer()
    local d = pui.detail
    local pl = ps.selected and P.Of(ps.selected)
    d.empty:SetShown(not pl)
    d.content:SetShown(pl ~= nil)
    if not pl then return end
    d.name:SetText(Theme.ClassText(pl.class, pl.name))
    d.sub:SetText(string.format(L["#%d  -  %s feathers: %s from %d gifts, %s from %d events"], pl.rank, P.Format(pl.points),
        P.Format(pl.fromGifts), pl.gifts, P.Format(pl.fromEvents), pl.attended)
        .. (pl.lostRolls > 0 and string.format(L[", %s from %d lost reserve rolls"], P.Format(pl.fromReserves), pl.lostRolls) or "")
        .. "\n" .. string.format(L["Balance to spend in the shop: %s"], P.Format(ns.Shop.Balance(pl.id))))
    local rows = {}
    for _, e in ipairs(pl.events) do rows[#rows + 1] = { event = e, points = e.points } end
    for id, b in pairs(pl.byItem) do rows[#rows + 1] = { item = id, count = b.count, points = b.points } end
    table.sort(rows, function(a, b) return a.points > b.points end)
    d.items:SetItems(rows)
end

local function fillPoints()
    local list = P.List()
    pui.list:SetItems(list)
    pui.none:SetShown(#list == 0)
    fillPlayer()
end

local function buildPoints(page)
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -4)
    left:SetPoint("BOTTOMRIGHT", -(DETAIL_W + 20), 8)
    -- Work in progress (Kawa 2026-12-14): no point values shown; the guild
    -- wants to reward helping it and asks members for ideas.
    local wip = CreateFrame("Frame", nil, left)
    wip:SetPoint("TOPLEFT")
    wip:SetPoint("RIGHT")
    wip:SetHeight(62)
    W.Box(wip, "glass", "lineGold", "md")
    local wicon = wip:CreateTexture(nil, "ARTWORK")
    wicon:SetSize(28, 28)
    wicon:SetPoint("TOPLEFT", 12, -10)
    wicon:SetTexture(W.WIP_ICON)              -- the one Work in progress icon (docs/UI.md 8)
    wicon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local wt = W.Text(wip, "heading", "gold")
    wt:SetPoint("TOPLEFT", wicon, "TOPRIGHT", 10, 0)
    wt:SetText(L["WORK IN PROGRESS"])
    local idea = W.Button(wip, L["Suggest an idea"], "primary", function() ns.Window.Show("character", "feedback") end)
    idea:SetSize(140, 26)
    idea:SetPoint("RIGHT", -12, 0)
    idea.tooltip = L["Your idea goes to the officers (Officers > Inbox)."]
    local wx = W.Text(wip, "small", "ink")
    wx:SetPoint("TOPLEFT", wt, "BOTTOMLEFT", 0, -3)
    wx:SetPoint("RIGHT", idea, "LEFT", -10, 0)
    wx:SetWordWrap(true)
    wx:SetJustifyH("LEFT")
    wx:SetText(L["The guild wants to reward everyone who helps it: farming, helping members, crafting, attunements... How? Your ideas are welcome."])
    local pui_listCard = W.Card(left)          -- the list sits in a card (docs/UI.md 5)
    pui.list = W.List(pui_listCard, 36, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.rank = W.Text(row, "heading", "goldDeep", "RIGHT")
        row.rank:SetPoint("LEFT", 4, 0)
        row.rank:SetWidth(30)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("LEFT", row.rank, "RIGHT", 12, 0)
        row.n = W.Text(row, "small", "inkMuted", "RIGHT")
        row.n:SetPoint("RIGHT", -110, 0)
        row.pts = W.Text(row, "title", "gold", "RIGHT")
        row.pts:SetPoint("RIGHT", -10, 0)
        row:SetScript("OnEnter", function(self) if self.item.id ~= ps.selected then self.bg:SetAlpha(0.5) end end)
        row:SetScript("OnLeave", function(self) if self.item.id ~= ps.selected then self.bg:SetAlpha(0) end end)
        row:SetScript("OnClick", function(self)
            ps.selected = self.item.id
            pui.list:Refresh()
            fillPlayer()
        end)
    end, function(row, pl)
        row.rank:SetText("#" .. pl.rank)
        row.name:SetText(Theme.ClassText(pl.class, pl.name) .. (pl.mine and Theme.Hex("muted", "  " .. L["(you)"]) or ""))
        row.n:SetText(string.format(pl.gifts > 1 and L["%d gifts"] or L["%d gift"], pl.gifts))
        row.pts:SetText(P.Format(pl.points))
        row.bg:SetAlpha((pl.id == ps.selected or pl.mine) and (pl.id == ps.selected and 1 or 0.35) or 0)
    end)
    pui_listCard:SetPoint("TOPLEFT", 0, -72)
    pui_listCard:SetPoint("BOTTOMRIGHT")
    pui.list:SetPoint("TOPLEFT", 8, -8)
    pui.list:SetPoint("BOTTOMRIGHT", -8, 8)
    pui.none = W.Text(left, "body", "inkMuted", "CENTER")
    pui.none:SetPoint("CENTER", pui.list, "CENTER")
    W.FitWidth(pui.none, 380)
    pui.none:SetWordWrap(true)
    pui.none:SetText(L["No feathers yet. They come from gifts (Guild > Donations) and confirmed event attendance (Guild > Calendar)."])

    local panel = W.Panel(page, "surfaceRaised")
    panel:SetPoint("TOPRIGHT", -8, -4)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)
    panel:SetWidth(DETAIL_W)
    local d = CreateFrame("Frame", nil, panel)
    d:SetAllPoints()
    pui.detail = d
    d.empty = W.Text(d, "body", "inkMuted", "CENTER")
    d.empty:SetPoint("CENTER")
    W.FitWidth(d.empty, DETAIL_W - 40)
    d.empty:SetWordWrap(true)
    d.empty:SetText(L["Pick a player to see how they earned their feathers."])
    local c = CreateFrame("Frame", nil, d)
    c:SetPoint("TOPLEFT", 12, -12)
    c:SetPoint("BOTTOMRIGHT", -12, 12)
    d.content = c
    d.name = W.Text(c, "title")
    d.name:SetPoint("TOPLEFT")
    d.sub = W.Text(c, "small", "inkMuted")
    d.sub:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -4)
    d.items = W.List(c, 30, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetPoint("LEFT")
        row.what = W.Text(row, "body")
        row.what:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.what:SetPoint("RIGHT", -70, 0)
        row.pts = W.Text(row, "heading", "gold", "RIGHT")
        row.pts:SetPoint("RIGHT", -6, 0)
    end, function(row, x)
        if x.event then
            row.icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
            row.what:SetText(L[x.event.kind] .. " : " .. x.event.title)
        else
            local name, icon = itemName(x.item)
            row.icon:SetTexture(icon)
            row.what:SetText(x.item == ns.Farm.GOLD and ns.Economy.Money(x.count) or string.format("%d x %s", x.count, name))
        end
        row.pts:SetText(P.Format(x.points))
    end)
    d.items:SetPoint("TOPLEFT", d.sub, "BOTTOMLEFT", 0, -12)
    d.items:SetPoint("BOTTOMRIGHT")
end

----------------------------------------------------------------------
-- Officers > Officer tools
----------------------------------------------------------------------
local oui = {}

local function versionsText()
    local total, with, byVersion, old = 0, 0, {}, {}
    for key in ns.Guild.Each() do
        total = total + 1
        local info = ns.Players.CharInfo(key)
        if info.hasAddon then
            with = with + 1
            local v = info.version or "< 0.6"
            byVersion[v] = (byVersion[v] or 0) + 1
            if v ~= ns.VERSION then old[#old + 1] = info.name end
        end
    end
    local parts = {}
    for v, n in pairs(byVersion) do parts[#parts + 1] = string.format("%s : %d", v, n) end
    table.sort(parts)
    local text = string.format(L["%d of %d characters have the add-on."], with, total) .. "\n"
        .. string.format(L["Versions: %s"], #parts > 0 and table.concat(parts, ", ") or "-")
    if #old > 0 then
        table.sort(old)
        text = text .. "\n" .. string.format(L["To update: %s"], table.concat(old, ", ", 1, math.min(#old, 12))
            .. (#old > 12 and (" +" .. (#old - 12)) or ""))
    end
    return text
end

-- Who accepted the charter (officers only; Guild > Charter, Raid roster rules stays clean).
local function charterText()
    local noGuild, roster = {}, {}
    for _, x in ipairs(ns.Charter.Signatures()) do
        if not x.g then noGuild[#noGuild + 1] = x.name end
        if x.r then roster[#roster + 1] = x.name end
    end
    local function names(t)
        if #t == 0 then return "-" end
        return table.concat(t, ", ", 1, math.min(#t, 12)) .. (#t > 12 and (" +" .. (#t - 12)) or "")
    end
    table.sort(roster)
    return string.format(L["Guild rules not accepted yet (%d): %s"], #noGuild, names(noGuild)) .. "\n"
        .. string.format(L["Roster rules accepted (%d): %s"], #roster, names(roster))
end

-- A typed value waits for its Save button: a redraw (guild data arriving)
-- must not put the saved value back over it (D64).
local function typed(box)
    box:HookScript("OnTextChanged", function(self, user) if user then self.typed = true end end)
    return box
end
local function put(box, text)
    if not box.typed then box:SetText(text) end
end

local function fillOfficers()
    local r = R.Get()
    local can = R.CanEdit()
    oui.who:SetText(r.author and string.format(L["Last changed by %s, %s"],
        (ns.Players.CharInfo(r.author) or {}).name or r.author, W.Ago(r.at)) or L["Default rules (no officer has changed them yet)."])
    put(oui.gold, P.Format(r.pts.gold))
    put(oui.item, P.Format(r.pts.item))
    put(oui.bonus, P.Format(r.pts.bonus))
    local rows = {}
    for id, v in pairs(r.pts.items) do rows[#rows + 1] = { item = id, value = v } end
    table.sort(rows, function(a, b) return a.item < b.item end)
    oui.items:SetItems(rows)
    for _, f in ipairs(oui.editOnly) do f:SetShown(can) end
    oui.readOnly:SetShown(not can)
    local text = versionsText()
    if ns.Charter.CanEdit() then text = text .. "\n\n" .. charterText() end
    oui.versions:SetText(text)
    oui.versions:SetHeight(math.min(170, math.max(80, (oui.versions:GetStringHeight() or 0) + 4)))
    oui.bankers:SetItems(r.bankers)
    put(oui.discord, r.dc or "")
    put(oui.discordF, r.df or "")
    if oui.tell.pick == nil then oui.tell.label:SetText(W.Tick(r.dl, L["Send events and sign-ups to the linked Discord channel"])) end
    for k, b in pairs(oui.perm) do
        local who = r.perm[k] == "officers" and L["officers"] or L["everyone"]
        b.label:SetText(L[k] .. " : " .. who)
        b:SetDisabled(not can)
        put(oui.eventPts[k], P.Format(r.pts.event[k] or 0))
    end
    oui.err:SetText("")
end

local function buildOfficers(page)
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 16, -8)
    left:SetPoint("BOTTOMLEFT", 16, 8)
    left:SetWidth(400)
    oui.editOnly = {}
    local h = W.Text(left, "heading", "gold")
    h:SetPoint("TOPLEFT")
    h:SetText(L["Feather values"])
    oui.who = W.Text(left, "small", "inkMuted")
    oui.who:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -4)
    oui.readOnly = W.Text(left, "small", "goldPale")
    oui.readOnly:SetPoint("TOPLEFT", oui.who, "BOTTOMLEFT", 0, -2)
    oui.readOnly:SetText(L["Only officers can change these values. Everyone can read them."])

    local function field(label, y)
        local t = W.Text(left, "body")
        t:SetPoint("TOPLEFT", 0, y)
        t:SetText(label)
        local box = typed(W.Input(left, "0", 80))
        box:SetPoint("TOPLEFT", 260, y + 4)
        return box
    end
    oui.gold = field(L["Feathers per gold piece"], -62)
    oui.item = field(L["Feathers per item not listed"], -92)
    oui.bonus = field(L["Farm list multiplier (1 = none)"], -122)
    local save
    save = W.Button(left, L["Save the values"], "primary", function()
        local g, i, b = hundredths(oui.gold:GetText()), hundredths(oui.item:GetText()), hundredths(oui.bonus:GetText())
        if not (g and i and b and b >= 100 and b <= 1000) then oui.err:SetText(L["Invalid value."]); return end
        local ok, err = R.Edit(function(c) c.pts.gold, c.pts.item, c.pts.bonus = g, i, b end)
        if not ok then oui.err:SetText(L[err]); return end
        oui.gold.typed, oui.item.typed, oui.bonus.typed = nil, nil, nil
        save:Confirm()
    end)
    save:SetWidth(170)
    save:SetPoint("TOPLEFT", 0, -156)
    oui.editOnly[#oui.editOnly + 1] = save
    oui.err = W.Text(left, "small", "danger")
    oui.err:SetPoint("LEFT", save, "RIGHT", 10, 0)

    local h2 = W.Text(left, "label", "inkMuted")
    h2:SetPoint("TOPLEFT", 0, -196)
    h2:SetText(L["ITEMS WITH THEIR OWN VALUE"])
    local addItem = W.Input(left, L["Drop an item, shift-click it, or its ID"])
    addItem:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -6)
    addItem:SetWidth(230)
    addItem:SetScript("OnReceiveDrag", function(self)
        local kind, id = GetCursorInfo()
        if kind == "item" and id then self:SetText(tostring(id)); ClearCursor() end
    end)
    local addValue = W.Input(left, L["feathers"], 70)
    addValue:SetPoint("LEFT", addItem, "RIGHT", 6, 0)
    local add = W.Button(left, L["Add"], "ghost", function()
        local text = addItem:GetText() or ""
        local id = tonumber(text:match("item:(%d+)")) or tonumber(text:match("^%s*(%d+)%s*$"))
        local v = hundredths(addValue:GetText())
        if not (id and v) then oui.err:SetText(L["Pick an item."]); return end
        local ok, err = R.Edit(function(c) c.pts.items[id] = v end)
        if not ok then oui.err:SetText(L[err]); return end
        addItem:SetText("")
        addValue:SetText("")
    end)
    add:SetWidth(80)
    add:SetPoint("LEFT", addValue, "RIGHT", 6, 0)
    for _, f in ipairs({ addItem, addValue, add }) do oui.editOnly[#oui.editOnly + 1] = f end

    local oui_itemsCard = W.Card(left)          -- the list sits in a card (docs/UI.md 5)
    oui.items = W.List(oui_itemsCard, 28, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
        row.icon:SetPoint("LEFT")
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.name:SetPoint("RIGHT", -110, 0)
        row.v = W.Text(row, "heading", "gold", "RIGHT")
        row.v:SetPoint("RIGHT", -34, 0)
        row.del = W.Button(row, "x", "ghost", function()
            local x = row.item
            if x then R.Edit(function(c) c.pts.items[x.item] = nil end) end
        end)
        row.del:SetSize(22, 20)
        row.del:SetPoint("RIGHT")
    end, function(row, x)
        local name, icon = itemName(x.item)
        row.icon:SetTexture(icon)
        row.name:SetText(name)
        row.v:SetText(P.Format(x.value))
        row.del:SetShown(R.CanEdit())
    end)
    oui_itemsCard:SetPoint("TOPLEFT", addItem, "BOTTOMLEFT", 0, -10)
    oui_itemsCard:SetPoint("RIGHT")
    oui_itemsCard:SetPoint("BOTTOM")
    oui.items:SetPoint("TOPLEFT", 8, -8)
    oui.items:SetPoint("BOTTOMRIGHT", -8, 8)

    -- Right: overview
    local right = W.Panel(page, "surfaceRaised")
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 24, 0)
    right:SetPoint("BOTTOMRIGHT", -16, 8)
    local h3 = W.Text(right, "heading", "gold")
    h3:SetPoint("TOPLEFT", 14, -12)
    h3:SetText(L["Add-on in the guild"])
    oui.versions = W.Text(right, "small", "ink")
    oui.versions:SetPoint("TOPLEFT", h3, "BOTTOMLEFT", 0, -8)
    oui.versions:SetPoint("RIGHT", -14, 0)
    oui.versions:SetWordWrap(true)
    oui.versions:SetJustifyV("TOP")
    oui.versions:SetHeight(80)
    -- Who may post each kind of event.
    local hp = W.Text(right, "heading", "gold")
    hp:SetPoint("TOPLEFT", oui.versions, "BOTTOMLEFT", 0, -12)
    hp:SetText(L["Events: who may post, feathers per attendance"])
    oui.perm, oui.eventPts = {}, {}
    local prevP
    for _, k in ipairs(ns.Events.KINDS) do
        local b = W.Button(right, "", "ghost", function()
            R.Edit(function(c) c.perm[k] = (R.Get().perm[k] == "officers") and "all" or "officers" end)
        end)
        b:SetHeight(22)
        if prevP then b:SetPoint("TOPLEFT", prevP, "BOTTOMLEFT", 0, -4) else b:SetPoint("TOPLEFT", hp, "BOTTOMLEFT", 0, -6) end
        b:SetPoint("RIGHT", -84, 0)
        local box = typed(W.Input(right, "0", 62))
        box:SetPoint("LEFT", b, "RIGHT", 6, 0)
        box:SetHeight(22)
        oui.perm[k], oui.eventPts[k] = b, box
        oui.editOnly[#oui.editOnly + 1] = box
        prevP = b
    end
    local saveEv
    saveEv = W.Button(right, L["Save the attendance feathers"], "ghost", function()
        local values = {}
        for k, box in pairs(oui.eventPts) do
            local v = hundredths(box:GetText())
            if not v then oui.err:SetText(L["Invalid value."]); return end
            values[k] = v
        end
        local ok, err = R.Edit(function(c) for k, v in pairs(values) do c.pts.event[k] = v end end)
        if not ok then oui.err:SetText(L[err]); return end
        for _, box in pairs(oui.eventPts) do box.typed = nil end
        saveEv:Confirm()
    end)
    saveEv:SetHeight(22)
    saveEv:SetPoint("TOPLEFT", prevP, "BOTTOMLEFT", 0, -6)
    saveEv:SetPoint("RIGHT", -14, 0)
    oui.editOnly[#oui.editOnly + 1] = saveEv
    prevP = saveEv
    local h4 = W.Text(right, "heading", "gold")
    h4:SetPoint("TOPLEFT", prevP, "BOTTOMLEFT", 0, -12)
    h4:SetText(L["Officer tools"])
    local tips = W.Text(right, "small", "inkMuted")
    tips:SetPoint("TOPLEFT", h4, "BOTTOMLEFT", 0, -8)
    tips:SetPoint("RIGHT", -14, 0)
    tips:SetWordWrap(true)
    tips:SetJustifyV("TOP")
    tips:SetHeight(52)
    tips:SetText(L[OFFICER_TIPS])

    -- The guild's Discord invite link (Kawa 2026-12-17): members see it on My agenda,
    -- friends of the guild on their Connection page. Saved only on Save.
    local hd = W.Text(right, "heading", "gold")
    hd:SetPoint("TOPLEFT", tips, "BOTTOMLEFT", 0, -6)
    hd:SetText(L["Discord links (members, friends of the guild)"])
    oui.discord = typed(W.Input(right, L["Members: https://discord.gg/..."]))
    oui.discord:SetPoint("TOPLEFT", hd, "BOTTOMLEFT", 0, -6)
    oui.discord:SetPoint("RIGHT", -84, 0)
    oui.discordF = typed(W.Input(right, L["Friends of the guild: https://discord.gg/..."]))
    oui.discordF:SetPoint("TOPLEFT", oui.discord, "BOTTOMLEFT", 0, -4)
    oui.discordF:SetPoint("RIGHT", -84, 0)
    local saveDc
    saveDc = W.Button(right, L["Save"], "primary", function()
        local ok, err = R.SetDiscord(oui.discord:GetText(), oui.discordF:GetText(), oui.tell.pick)
        if not ok then oui.err:SetText(L[err] or err); return end
        oui.discord.typed, oui.discordF.typed, oui.tell.pick = nil, nil, nil
        saveDc:Confirm()
    end)
    saveDc:SetPoint("TOPLEFT", oui.discord, "TOPRIGHT", 6, 0)
    saveDc:SetPoint("BOTTOMLEFT", oui.discordF, "BOTTOMRIGHT", 6, 0)
    saveDc:SetPoint("RIGHT", -14, 0)
    oui.editOnly[#oui.editOnly + 1] = oui.discord
    oui.editOnly[#oui.editOnly + 1] = oui.discordF
    oui.editOnly[#oui.editOnly + 1] = saveDc
    oui.saveDc = saveDc
    -- Events for the guild's Discord bot (D121): picked here, applied by Save like the links.
    oui.tell = W.Button(right, "", "ghost", function(self)
        local on = self.pick
        if on == nil then on = R.Get().dl end
        self.pick = not on
        self.label:SetText(W.Tick(self.pick, L["Send events and sign-ups to the linked Discord channel"]))
    end)
    oui.tell:SetHeight(22)
    oui.tell:SetPoint("TOPLEFT", oui.discordF, "BOTTOMLEFT", 0, -4)
    oui.tell:SetPoint("RIGHT", -14, 0)
    oui.tell.tooltip = L["For the guild's Discord bot. When a member saves an answer or posts an event, one line also goes to the Discord channel linked to the guild. Then click Save."]
    oui.editOnly[#oui.editOnly + 1] = oui.tell

    -- Banker characters: their bags and bank count as guild stock (Guild > Guild bank).
    local hb = W.Text(right, "heading", "gold")
    hb:SetPoint("TOPLEFT", oui.tell, "BOTTOMLEFT", 0, -10)
    hb:SetText(L["Banker characters"])
    local addBanker = W.Input(right, L["Character name"])
    addBanker:SetPoint("TOPLEFT", hb, "BOTTOMLEFT", 0, -6)
    addBanker:SetPoint("RIGHT", -84, 0)
    local addB = W.Button(right, L["Add"], "ghost", function()
        local name, key = ns.Banlist.CleanName(addBanker:GetText())
        if not key then oui.err:SetText(L["Enter a character name."]); return end
        if R.IsBanker(key) then return end
        local ok, err = R.Edit(function(c) c.bankers[#c.bankers + 1] = name end)
        if ok then addBanker:SetText("") else oui.err:SetText(L[err]) end
    end)
    addB:SetPoint("LEFT", addBanker, "RIGHT", 6, 0)
    addB:SetPoint("RIGHT", -14, 0)
    oui.editOnly[#oui.editOnly + 1] = addBanker
    oui.editOnly[#oui.editOnly + 1] = addB
    oui.bankers = W.List(right, 24, function(row)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT")
        row.name:SetPoint("RIGHT", -30, 0)
        row.del = W.Button(row, "x", "ghost", function()
            local who = row.item
            R.Edit(function(c)
                for i, n in ipairs(c.bankers) do if n == who then table.remove(c.bankers, i); break end end
            end)
        end)
        row.del:SetSize(22, 20)
        row.del:SetPoint("RIGHT")
    end, function(row, name)
        row.name:SetText(name)
        row.del:SetShown(R.CanEdit())
    end)
    oui.bankers:SetPoint("TOPLEFT", addBanker, "BOTTOMLEFT", 0, -6)
    oui.bankers:SetPoint("BOTTOMRIGHT", -14, 10)
end

-- Guild points (contribution): a guild currency earned by giving and by coming
-- to guild events; not PvP honor. Lives in the Guild section.
ns.Window.AddPage({ section = "character", key = "contribution", title = "My feathers", order = 5,      -- first: what you have (D86)
    build = buildPoints, show = fillPoints })
ns.Window.AddPage({ section = "officers", key = "tools", title = "Officer tools", order = 30,
    visible = function() return ns.Rules.CanEdit() end,      -- hidden, not greyed, for members (Kawa 2026-12-14)
    build = buildOfficers, show = fillOfficers })
for _, ev in ipairs({ "Points.Changed", "Rules.Changed" }) do
    ns.Bus.On(ev, function()
        local cur = ns.Window.Current and ns.Window.Current()
        if cur == "character/contribution" or cur == "officers/tools" then ns.Window.Redraw() end
    end)
end
