----------------------------------------------------------------------
-- Angry Owl Nest - PvE > Master loot (D80)
--
-- Left:   tonight's drops, filled by itself when the master looter opens a
--         corpse (HR / SR / free, who reserved it, given or not).
-- Right:  the drop picked: roll buttons (reservers, or main spec then off
--         spec), live rolls, "Give to <winner>" and the group's names
--         (GiveMasterLoot, only while the corpse is open).
-- Bottom: the guild's loot history (kept 8 weeks), searchable by player
--         or item; officers change how long it is kept or clear it.
-- Everyone can read it; only the master looter (or the leader when there
-- is no master looter) can press the buttons.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local ML = ns.MasterLoot

local LEFT_W = 360
local I = "Interface\\Icons\\"
local st = { pick = nil, filter = "" }
local ui = {}

local function info(id) return ns.LootList.ItemInfo(id) end

local function coloredName(id)
    local name, _, quality = info(id)
    local r, g, b = Theme.QualityColor(quality)
    return string.format("|cff%02x%02x%02x%s|r", (r or 1) * 255, (g or 1) * 255, (b or 1) * 255, name)
end

local KIND_TEXT = { hr = "HR", sr = "SR", ms = "MS", os = "OS", free = "OS" }
local function kindText(k)
    if k == "hr" then return Theme.Hex("danger", "HR") end
    if k == "sr" then return Theme.Hex("goldBright", "SR") end
    return Theme.Hex("muted", L[KIND_TEXT[k] or "Free"])
end

local function reserversText(d)
    local ev = ns.Reserves.Running()
    if not ev then return "" end
    local names = {}
    for _, w in ipairs(ns.Reserves.WhoFor(ev.key, d.id)) do
        names[#names + 1] = Theme.ClassText(w.class, w.name) .. (w.os[d.id] and Theme.Hex("muted", " (OS)") or "")
            .. (not w.guest and ns.Trial.Blocks(w.key) and Theme.Hex("danger", " " .. L["(on trial, no loot)"]) or "")
    end
    return table.concat(names, ", ")
end

local function shortName(n) return ns.Util.Lower((tostring(n):match("^([^%-]+)")) or tostring(n)) end

-- Class of a group member by name (out of combat; nil if the game hides it).
local function classOf(name)
    if not UnitClass then return nil end
    local ok, _, class = pcall(UnitClass, (tostring(name):match("^([^%-]+)")) or name)
    if ok and type(class) == "string" and ns.Util.Readable(class) then return class end
    return nil
end

-- A grid of name buttons that reflows with the card's width (Kawa 2026-12-13:
-- names were hard to find in the old one-column list).
local NAME_W, NAME_H, NAME_GAP = 150, 28, 6
local function NameGrid(parent, onPick)
    local g = CreateFrame("Frame", nil, parent)
    g.buttons, g.items = {}, {}
    local function button(i)
        local b = g.buttons[i]
        if b then return b end
        b = CreateFrame("Button", nil, g)
        W.Box(b, "glass", "line", "sm")
        b.text = W.Text(b, "body")
        b.text:SetPoint("LEFT", 8, 0)
        b.text:SetPoint("RIGHT", -6, 0)
        b.text:SetJustifyH("LEFT")
        b:SetScript("OnEnter", function(self) self:SetBorderColor("gold") end)
        b:SetScript("OnLeave", function(self) self:SetBorderColor(self.item and self.item.top and "gold" or "line") end)
        b:SetScript("OnClick", function(self) if self.item then onPick(self.item) end end)
        g.buttons[i] = b
        return b
    end
    function g:Layout()
        local w = self:GetWidth() or 0
        local cols = math.max(1, math.floor((w + NAME_GAP) / (NAME_W + NAME_GAP)))
        local bw = cols > 1 and math.floor((w - NAME_GAP * (cols - 1)) / cols) or math.max(NAME_W, w)
        for i, b in ipairs(self.buttons) do
            local it = self.items[i]
            b:SetShown(it ~= nil)
            if it then
                local r, c = math.floor((i - 1) / cols), (i - 1) % cols
                b:ClearAllPoints()
                b:SetSize(bw, NAME_H)
                b:SetPoint("TOPLEFT", c * (bw + NAME_GAP), -r * (NAME_H + NAME_GAP))
            end
        end
    end
    function g:SetItems(items)
        self.items = items
        for i, it in ipairs(items) do
            local b = button(i)
            b.item = it
            local class = classOf(it.name)
            b.text:SetText((class and Theme.ClassText(class, it.name) or it.name)
                .. (it.trial and Theme.Hex("danger", " " .. L["(trial)"]) or ""))
            b:SetBorderColor(it.top and "gold" or "line")
        end
        self:Layout()
    end
    g:SetScript("OnSizeChanged", function(self) self:Layout() end)
    return g
end

local function picked()
    for _, d in ipairs(ML.Drops()) do if d == st.pick then return d end end
    return nil
end

local function itemRow(row)
    row.bg = W.Surface(row, "surfaceRaised", "md")
    row.bg:SetAlpha(0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(26, 26)
    row.icon:SetPoint("LEFT", 6, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.name = W.Text(row, "body")
    row.name:SetPoint("TOPLEFT", 40, -3)
    row.name:SetPoint("RIGHT", -8, 0)
    row.name:SetJustifyH("LEFT")
    row.sub = W.Text(row, "small", "inkMuted")
    row.sub:SetPoint("BOTTOMLEFT", 40, 3)
    row.sub:SetPoint("RIGHT", -8, 0)
    row.sub:SetJustifyH("LEFT")
    row:SetScript("OnEnter", function(self)
        local id = self.item and (self.item.id or self.item.item)
        if not id then return end
        self.bg:SetAlpha(0.5)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetItemByID then GameTooltip:SetItemByID(id) else GameTooltip:SetText(info(id)) end
        GameTooltip:AddLine(Theme.Hex("muted", L["Shift-click: link in chat"]))
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self)
        self.bg:SetAlpha(self.item and self.item == st.pick and 1 or 0)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
end

local function shiftLink(id)
    local _, _, _, link = info(id)
    if link and IsShiftKeyDown and IsShiftKeyDown() then
        if not (ChatEdit_InsertLink and ChatEdit_InsertLink(link)) and ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
        return true
    end
    return false
end

----------------------------------------------------------------------
-- Fill
----------------------------------------------------------------------
local function fillDetail()
    local d = picked()
    local can = ML.CanRun()
    ui.detail.empty:SetShown(d == nil)
    for _, f in ipairs(ui.detail.parts) do f:SetShown(d ~= nil) end
    if not d then
        for _, b in ipairs(ui.buttons) do b:Hide() end
        ui.cands:SetItems({})
        return
    end
    local _, icon = info(d.id)
    ui.detail.icon:SetTexture(icon)
    ui.detail.name:SetText(coloredName(d.id))
    local kind = ML.KindOf(d.id)
    local res = reserversText(d)
    ui.detail.kind:SetText(kindText(kind) .. "  " .. (kind == "hr" and Theme.Hex("muted", L["hard reserved: give it to the player who should get it"])
        or res ~= "" and (L["Reserved by "] .. res) or Theme.Hex("muted", L["nobody reserved it: OS roll for everyone"])))
    -- Status: rolls and winner.
    local status
    if d.state == "given" then
        status = Theme.Hex("success", string.format(L["Given to %s"], d.winner or "?"))
    elseif d.state == "rolling" or d.state == "rolled" then
        local list = {}
        for name, r in pairs(d.rolls or {}) do list[#list + 1] = { name = name, r = r } end
        table.sort(list, function(a, b)
            local x, y = a.r.n + a.r.b, b.r.n + b.r.b
            if x ~= y then return x > y end
            return a.r.i < b.r.i
        end)
        local parts = {}
        for i, r in ipairs(list) do
            if i > 8 then break end
            -- "Ana 88 + 5 = 93": the early sign-up bonus shows (D138).
            local text = r.name .. " " .. (r.r.b > 0 and string.format("%d + %d = %d", r.r.n, r.r.b, r.r.n + r.r.b) or r.r.n)
            parts[#parts + 1] = i == 1 and Theme.Hex("goldBright", text) or text
        end
        local head = d.state == "rolling"
            and string.format(L["%s roll: %d s left. "], L[KIND_TEXT[d.kind] or "MS"], math.max(0, (d.ends or 0) - ns.Util.Now()))
            or string.format(L["%s roll over. "], L[KIND_TEXT[d.kind] or "MS"])
        status = head .. (#parts > 0 and table.concat(parts, ", ") or Theme.Hex("muted", L["no roll yet"]))
        if d.trial then
            status = status .. "  " .. Theme.Hex("danger", string.format(L["Not counted, on trial: %s"], table.concat(d.trial, ", ")))
        end
    else
        status = Theme.Hex("muted", L["Not given yet."])
    end
    ui.detail.status:SetText(status)
    -- Buttons.
    local contenders = ML.Contenders(d)
    local nCont = 0
    for _ in pairs(contenders or {}) do nCont = nCont + 1 end
    local open = d.state ~= "given"
    ui.rollSr:SetShown(open and kind == "sr" and nCont > 1)
    ui.rollMs:SetShown(open and kind ~= "hr" and not (kind == "sr" and nCont > 0) and d.state ~= "rolling")
    ui.rollOs:SetShown(open and kind ~= "hr" and not (kind == "sr" and nCont > 0) and d.state ~= "rolling")
    ui.endRoll:SetShown(open and d.state == "rolling")
    local single
    if kind == "sr" and nCont == 1 then for _, name in pairs(contenders) do single = name end end
    local winner = single or (d.state == "rolled" and d.winner) or nil
    ui.give:SetShown(open and winner ~= nil)
    ui.give.target = winner
    if winner then ui.give.label:SetText(string.format(L["Give to %s"], winner)) end
    for _, b in ipairs(ui.buttons) do b:SetDisabled(not can) end
    ui.wrapButtons()
    -- Candidates (the game's list, only while the corpse is open): reservers
    -- and the roll winner first (gold border), then A to Z.
    local cands = {}
    if open and can and ML.LootOpen() then
        local first = {}
        for _, name in pairs(contenders or {}) do first[shortName(name)] = true end
        if winner then first[shortName(winner)] = true end
        for _, c in ipairs(ML.Candidates(d.id)) do
            cands[#cands + 1] = { name = c.name, top = first[shortName(c.name)] or false,
                trial = ns.Trial.Blocks(c.name) }
        end
        table.sort(cands, function(a, b)
            if a.top ~= b.top then return a.top end
            return a.name < b.name
        end)
    end
    ui.cands:SetItems(cands)
    ui.candsHint:SetText(Theme.Hex("muted", not open and "" or not can and L["Only the master looter can give loot."]
        or ML.LootOpen() and (#cands > 0 and L["Or click a name to give it:"] or L["The game lists nobody for it (master loot off?)."])
        or L["Open the corpse to give it."]))
end

local function fill()
    if not ui.drops then return end
    local can = ML.CanRun()
    local unit = ML.LooterUnit()
    local ev = ns.Reserves.Running()
    ui.state:SetText(can and Theme.Hex("success", unit and L["You are the master looter."] or L["You lead the group."])
        or Theme.Hex("muted", unit and L["Only the master looter can use the buttons. You can watch."]
            or L["No master loot in your group. Group leader: set Master Looter in the loot options."]))
    local others = ML.OtherTools()
    if #others > 0 then
        ui.state:SetText(ui.state:GetText() .. "  " .. Theme.Hex("goldPale", string.format(
            L["%s is on too: announce each item with one tool only."], table.concat(others, ", "))))
    end
    local locked = ev and ns.Reserves.Locked(ev)
    ui.event:SetText(ev and (string.format(L["Event: %s"], ev.title)
        .. (locked and ("  -  " .. Theme.Hex("danger", L["reserves LOCKED"])) or ("  -  " .. Theme.Hex("muted", L["reserves open"]))))
        or Theme.Hex("muted", L["No event with reserves running: every item is a free roll."]))
    ui.lock:SetShown(ns.Events.CanEdit(ev))
    ui.lock.label:SetText(locked and L["Unlock reserves"] or L["Lock reserves"])
    -- Drops.
    local rows = {}
    local drops = ML.Drops()
    for i = #drops, 1, -1 do rows[#rows + 1] = drops[i] end
    ui.drops:SetItems(rows)
    ui.dropsEmpty:SetShown(#rows == 0)
    fillDetail()
    -- History.
    local f = ns.Util.Lower(st.filter or "")
    local hist = {}
    for _, e in ipairs(ML.History()) do
        local name = info(e.item)
        if f == "" or ns.Util.Lower(e.winner):find(f, 1, true) or ns.Util.Lower(name or ""):find(f, 1, true) then
            hist[#hist + 1] = e
        end
    end
    ui.hist:SetItems(hist)
    local set = ML.Settings()
    ui.histTitle:SetText(string.format(L["LOOT HISTORY (kept %d days)"], set.keep))
    local officer = ML.IsOfficer()
    ui.keep:SetShown(officer)
    ui.clear:SetShown(officer)
end
ML._Fill = fill

----------------------------------------------------------------------
-- Build
----------------------------------------------------------------------
local function build(page)
    -- Top card: who runs the loot.
    local top = CreateFrame("Frame", nil, page)
    W.Box(top, "glass", "lineGold", "md")
    top:SetPoint("TOPLEFT", 8, -4)
    top:SetPoint("RIGHT", -8, 0)
    top:SetHeight(48)
    local crest = top:CreateTexture(nil, "ARTWORK")
    crest:SetSize(30, 30)
    crest:SetPoint("LEFT", 10, 0)
    crest:SetTexture(I .. "INV_Misc_Bag_10_Black")
    crest:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ui.state = W.Text(top, "body")
    ui.state:SetPoint("TOPLEFT", 50, -8)
    ui.state:SetPoint("RIGHT", -10, 0)
    ui.state:SetJustifyH("LEFT")
    ui.event = W.Text(top, "small", "goldPale")
    ui.lock = W.Button(top, L["Lock reserves"], "ghost", function()
        local ev = ns.Reserves.Running()
        if not ev then return end
        local ok, err = ns.Reserves.SetLock(ev.key, not ns.Reserves.Locked(ev))
        if not ok and err then ns.Print(L[err]) end
        fill()
    end)
    ui.lock:SetSize(140, 24)
    ui.lock:SetPoint("BOTTOMRIGHT", -10, 6)
    ui.lock.tooltip = L["Nobody can change their reserves while locked. The first boss pull locks them too."]
    ui.event:SetPoint("BOTTOMLEFT", 50, 8)
    ui.event:SetPoint("RIGHT", ui.lock, "LEFT", -8, 0)
    ui.event:SetJustifyH("LEFT")

    -- Left: tonight's drops.
    local left = W.Panel(page, "surfaceSunken")
    left:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -10)
    left:SetWidth(LEFT_W)
    left:SetHeight(360)
    -- Grows with the window (Kawa 2026-12-13: "bigger, more responsive"):
    -- ~60% of the page for drops + names, the rest for the history (min 200).
    local function resize(_, w, h)
        h = tonumber(h) or 0
        if h > 0 then left:SetHeight(math.max(300, math.min(h - 48 - 10 - 200, math.floor(h * 0.62)))) end
        w = tonumber(w) or 0
        if w > 0 then left:SetWidth(math.max(300, math.min(420, math.floor(w * 0.32)))) end
    end
    page:HookScript("OnSizeChanged", resize)
    resize(page, page:GetWidth(), page:GetHeight())
    local lt = W.Text(left, "heading", "gold")
    lt:SetPoint("TOPLEFT", 10, -8)
    lt:SetText(L["TONIGHT'S DROPS"])
    ui.dropsEmpty = W.Text(left, "small", "muted")
    ui.dropsEmpty:SetPoint("TOPLEFT", 10, -34)
    ui.dropsEmpty:SetPoint("RIGHT", -10, 0)
    ui.dropsEmpty:SetJustifyH("LEFT")
    ui.dropsEmpty:SetText(L["Nothing yet. Drops appear here when the master looter opens a corpse."])
    -- One card per drop (Kawa 2026-12-15): click the card to see it on the
    -- right; its gold button announces it in the group and starts the roll
    -- (reservers only when soft reserved, else an OS roll for everyone).
    ui.drops = W.List(left, 62, function(row)
        local c = CreateFrame("Frame", nil, row)
        c:SetPoint("TOPLEFT", 2, -2)
        c:SetPoint("BOTTOMRIGHT", -2, 4)
        W.Box(c, "glass", "lineGold", "md")
        row.cardBox = c
        row.icon = c:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(34, 34)
        row.icon:SetPoint("LEFT", 8, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = W.Text(c, "body")
        row.name:SetPoint("TOPLEFT", 50, -8)
        row.name:SetPoint("RIGHT", -96, 0)
        row.name:SetJustifyH("LEFT")
        row.sub = W.Text(c, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", 50, 8)
        row.sub:SetPoint("RIGHT", -96, 0)
        row.sub:SetJustifyH("LEFT")
        row.roll = W.Button(c, L["Roll"], "primary", function(self)
            local d = self:GetParent():GetParent().item
            if not d then return end
            st.pick = d
            local ok, err = ML.Announce(d)
            if not ok and err then ns.Print(L[err]) end
            fill()
        end)
        row.roll:SetSize(80, 26)
        row.roll:SetPoint("RIGHT", -8, 0)
        row:SetScript("OnEnter", function(self)
            local id = self.item and self.item.id
            if not id then return end
            self.cardBox:SetBorderColor("goldBright")
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if GameTooltip.SetItemByID then GameTooltip:SetItemByID(id) else GameTooltip:SetText(info(id)) end
            GameTooltip:AddLine(Theme.Hex("muted", L["Shift-click: link in chat"]))
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function(self)
            self.cardBox:SetBorderColor(self.item and self.item == st.pick and "gold" or "lineGold")
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
        row:SetScript("OnClick", function(self)
            if not self.item then return end
            if shiftLink(self.item.id) then return end
            st.pick = self.item
            fill()
        end)
    end, function(row, d)
        local _, icon = info(d.id)
        row.icon:SetTexture(icon)
        row.name:SetText(coloredName(d.id))
        local kind = ML.KindOf(d.id)
        local tail
        if d.state == "given" then tail = Theme.Hex("success", string.format(L["given to %s"], d.winner or "?"))
        elseif d.state == "rolling" then tail = Theme.Hex("goldBright", L["rolling..."])
        elseif d.state == "rolled" then tail = Theme.Hex("goldBright", string.format(L["won by %s"], d.winner or "?"))
        else tail = kind == "free" and Theme.Hex("muted", L["no reserve"]) or reserversText(d) end
        row.sub:SetText(kindText(kind) .. (d.boss and Theme.Hex("muted", "  " .. d.boss) or "") .. "  " .. tail)
        row.cardBox:SetBorderColor(d == st.pick and "gold" or "lineGold")
        local open = d.state ~= "given" and d.state ~= "rolling"
        row.roll:SetShown(open and ML.CanRun())
        row.roll.label:SetText(kind == "hr" and L["Announce"] or (d.state == "rolled" and L["Reroll"]) or L["Roll"])
        row.roll.tooltip = kind == "sr" and L["Announces the item and its reservers in the group: only they roll (main spec first)."]
            or kind == "hr" and L["Announces that the item is hard reserved."]
            or L["Nobody reserved it: announces an OS roll for everyone (/roll 100, 30 seconds)."]
    end)
    ui.drops:SetPoint("TOPLEFT", 4, -30)
    ui.drops:SetPoint("BOTTOMRIGHT", -4, 6)

    -- Right: the drop picked.
    local card = CreateFrame("Frame", nil, page)
    W.Box(card, "glass", "lineGold", "md")
    card:SetPoint("TOPLEFT", left, "TOPRIGHT", W.COL_GAP, 0)
    card:SetPoint("BOTTOM", left, "BOTTOM")
    card:SetPoint("RIGHT", -8, 0)
    ui.detail = { parts = {} }
    local dt = ui.detail
    dt.empty = W.Text(card, "body", "muted", "CENTER")
    dt.empty:SetPoint("CENTER")
    dt.empty:SetText(L["Pick a drop on the left."])
    dt.icon = card:CreateTexture(nil, "ARTWORK")
    dt.icon:SetSize(36, 36)
    dt.icon:SetPoint("TOPLEFT", 12, -12)
    dt.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    dt.name = W.Text(card, "title")
    dt.name:SetPoint("TOPLEFT", dt.icon, "TOPRIGHT", 10, 0)
    dt.name:SetPoint("RIGHT", -12, 0)
    dt.name:SetJustifyH("LEFT")
    dt.kind = W.Text(card, "small", "inkMuted")
    dt.kind:SetPoint("TOPLEFT", dt.name, "BOTTOMLEFT", 0, -4)
    dt.kind:SetPoint("RIGHT", -12, 0)
    dt.kind:SetJustifyH("LEFT")
    dt.status = W.Text(card, "body")
    dt.status:SetPoint("TOPLEFT", dt.icon, "BOTTOMLEFT", 0, -12)
    dt.status:SetPoint("RIGHT", -12, 0)
    dt.status:SetJustifyH("LEFT")
    local function act(fn)
        return function()
            local d = picked()
            if not d then return end
            local ok, err = fn(d)
            if not ok and err then ns.Print(L[err]) end
            fill()
        end
    end
    ui.rollSr = W.Button(card, L["Start roll (reservers)"], "primary", act(function(d) return ML.StartRoll(d, "sr") end))
    ui.rollSr.tooltip = L["Posts the item and its reservers in the group: only they roll (main spec first)."]
    ui.rollMs = W.Button(card, L["MS roll (/roll 100)"], "primary", act(function(d) return ML.StartRoll(d, "ms") end))
    ui.rollMs.tooltip = L["Posts a main spec roll in the group. Rolls are read for 30 seconds."]
    ui.rollOs = W.Button(card, L["OS roll (/roll 99)"], "ghost", act(function(d) return ML.StartRoll(d, "os") end))
    ui.rollOs.tooltip = L["Posts an off spec roll in the group, after nobody wanted it main spec."]
    ui.endRoll = W.Button(card, L["End roll now"], "ghost", act(function(d) ML.EndRoll(d); return true end))
    ui.give = W.Button(card, "", "primary", act(function(d) return ML.Give(d, ui.give.target) end))
    ui.give.tooltip = L["Gives the item from the open corpse (master loot)."]
    ui.buttons = { ui.rollSr, ui.rollMs, ui.rollOs, ui.endRoll, ui.give }
    for _, b in ipairs(ui.buttons) do b:SetSize(170, 28) end
    ui.btnAnchor = CreateFrame("Frame", nil, card)
    ui.btnAnchor:SetSize(1, 28)
    ui.btnAnchor:SetPoint("TOPLEFT", dt.status, "BOTTOMLEFT", 0, -12)
    -- Only the buttons shown, side by side, on 2 lines when the card is narrow.
    function ui.wrapButtons()
        local shown = {}
        for _, b in ipairs(ui.buttons) do if b:IsShown() then shown[#shown + 1] = b end end
        local lines = #shown > 0 and W.Wrap(shown, (card:GetWidth() or 0) - 24, 6,
            function(b) b:SetPoint("TOPLEFT", ui.btnAnchor, "TOPLEFT") end) or 1
        ui.btnAnchor:SetHeight(lines * 34 - 6)
    end
    card:HookScript("OnSizeChanged", ui.wrapButtons)
    ui.candsHint = W.Text(card, "small", "muted")
    ui.candsHint:SetPoint("TOPLEFT", ui.btnAnchor, "BOTTOMLEFT", 0, -12)
    ui.candsHint:SetPoint("RIGHT", -12, 0)
    ui.candsHint:SetJustifyH("LEFT")
    ui.cands = NameGrid(card, function(item)
        local d = picked()
        if not d then return end
        local ok, err = ML.Give(d, item.name)
        if not ok and err then ns.Print(L[err]) end
        fill()
    end)
    ui.cands:SetPoint("TOPLEFT", ui.candsHint, "BOTTOMLEFT", 0, -4)
    ui.cands:SetPoint("BOTTOMRIGHT", -12, 8)
    for _, f in ipairs({ dt.icon, dt.name, dt.kind, dt.status, ui.candsHint, ui.cands }) do dt.parts[#dt.parts + 1] = f end

    -- Bottom: loot history.
    ui.histTitle = W.Text(page, "heading", "gold")
    ui.histTitle:SetPoint("TOPLEFT", left, "BOTTOMLEFT", 2, -14)
    ui.search = W.Input(page, L["Search a player or an item"])
    ui.search:SetWidth(240)
    ui.search:SetPoint("LEFT", ui.histTitle, "RIGHT", 20, 0)
    ui.search:SetScript("OnTextChanged", function(self)
        st.filter = self:GetText() or ""
        ns.Coalesce("ml.search", 0.3, fill)
    end)
    W.InCard(ui.search)
    ui.clear = W.Button(page, L["Clear history"], "ghost", function(self)
        if self.armed then
            self.armed = nil
            local ok, err = ML.SetKeep(ML.Settings().keep, true)
            if ok then self:Confirm() elseif err then ns.Print(L[err]) end
            self.label:SetText(L["Clear history"])
            fill()
        else
            self.armed = true
            self.label:SetText(L["Click again to clear"])
            ns.After(4, function() if self.armed then self.armed = nil; self.label:SetText(L["Clear history"]) end end)
        end
    end)
    ui.clear:SetSize(150, 24)
    ui.clear:SetPoint("RIGHT", page, "RIGHT", -8, 0)
    ui.clear:SetPoint("TOP", ui.search, "TOP")
    ui.clear.tooltip = L["Officers: hide everything given until now, for the whole guild."]
    ui.keep = W.Button(page, L["Keep: change"], "ghost", function()
        local steps = { 14, 28, 56, 91, 182 }
        local cur, nxt = ML.Settings().keep, steps[1]
        for i, n in ipairs(steps) do if n == cur then nxt = steps[i + 1] or steps[1] end end
        local ok, err = ML.SetKeep(nxt)
        if not ok and err then ns.Print(L[err]) end
        fill()
    end)
    ui.keep:SetSize(130, 24)
    ui.keep:SetPoint("RIGHT", ui.clear, "LEFT", -6, 0)
    local function fitSearch()
        ui.search:SetWidth(math.max(100, math.min(240, (page:GetWidth() or 0) - 330 - (ui.histTitle:GetStringWidth() or 0))))
    end
    page:HookScript("OnSizeChanged", fitSearch)
    fitSearch()
    ui.keep.tooltip = L["Officers: how long the history is kept (2, 4, 8, 13 or 26 weeks). Click to change."]
    local ui_histCard = W.Card(page)          -- the list sits in a card (docs/UI.md 5)
    ui.hist = W.List(ui_histCard, 34, function(row)
        itemRow(row)
        row:SetScript("OnClick", function(self) if self.item then shiftLink(self.item.item) end end)
    end, function(row, e)
        local _, icon = info(e.item)
        row.icon:SetTexture(icon)
        row.name:SetText(coloredName(e.item) .. "  " .. Theme.Hex("goldPale", e.winner) ..
            (e.roll and Theme.Hex("muted", e.bonus and string.format(L["  (rolled %d + %d early sign-up)"], e.roll, e.bonus)
                or string.format(L["  (rolled %d)"], e.roll)) or ""))
        local where = e.boss and e.instance and (e.boss .. ", " .. e.instance) or e.boss or e.instance or ""
        row.sub:SetText(kindText(e.kind) .. "  " .. Theme.Hex("muted", W.Ago(e.at) .. (where ~= "" and ("  " .. where) or "")))
        row.bg:SetAlpha(0)
    end)
    ui_histCard:SetPoint("TOPLEFT", ui.histTitle, "BOTTOMLEFT", -2, -10)
    ui_histCard:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.hist:SetPoint("TOPLEFT", 8, -8)
    ui.hist:SetPoint("BOTTOMRIGHT", -8, 8)
end

local function show(_, args)
    if args and args.item then
        for i = #ML.Drops(), 1, -1 do
            local d = ML.Drops()[i]
            if d.id == args.item then st.pick = d; break end
        end
    end
    if not picked() then
        local drops = ML.Drops()
        st.pick = drops[#drops]
    end
    fill()
end

ns.Window.AddPage({ section = "guild", key = "masterloot", title = "Master loot", order = 21, group = "Raid leading", build = build, show = show })

local function redraw()
    if ns.Window.Current and ns.Window.Current() == "guild/masterloot" then ns.Coalesce("masterloot.page", 0.3, fill) end
end
ns.Bus.On("MasterLoot.Drops", redraw)
ns.Bus.On("MasterLoot.Changed", redraw)
ns.Bus.On("Reserves.Changed", redraw)
ns.Bus.On("GET_ITEM_INFO_RECEIVED", redraw)
-- The roll countdown.
local tick = CreateFrame("Frame")
local acc = 0
tick:SetScript("OnUpdate", function(_, el)
    acc = acc + el
    if acc < 1 then return end
    acc = 0
    local d = ML._rolling()
    if d then redraw() end
end)
