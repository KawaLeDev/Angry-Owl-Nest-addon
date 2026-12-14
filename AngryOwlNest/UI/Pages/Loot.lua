----------------------------------------------------------------------
-- Angry Owl Nest - PvE > Loot & reserves (D78)
--
-- Left: every instance (Forever raids, new Forever dungeons, classic
-- dungeons). Right: its loot by boss, from AtlasLoot Classic Forever
-- (Modules/Loot.lua): game icon, item link (hover = the game's tooltip,
-- shift-click = link in chat), who reserved it.
-- With an event picked (top bar, or "Loot & reserves" in Calendar):
--   members    MS / OS on an item = reserve it main spec / off spec
--   organiser  soft reserves Off / 1 / 2 / 3, the instance, HR per item,
--              any other item (mats) by link; officers save the HR list as
--              the instance's default (filled in when an event is posted)
-- Friends of the guild reserve from their panel (ns.LootPicker below).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local R = ns.Reserves

local LEFT_W = 230
local I = "Interface\\Icons\\"
local LOCK_ICON = "|TInterface\\LFGFrame\\UI-LFG-ICON-LOCK:14:14|t "
local st = { inst = nil, event = nil, only = false }
local ui = {}

----------------------------------------------------------------------
-- Items
----------------------------------------------------------------------
local function itemInfo(id)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, link, quality, icon
    if get then
        local ok, n, l, q, _, _, _, _, _, _, tex = pcall(get, id)
        if ok then name, link, quality, icon = n, l, q, tex end
    end
    if not icon and C_Item and C_Item.GetItemIconByID then
        local ok, tex = pcall(C_Item.GetItemIconByID, id)
        if ok then icon = tex end
    end
    if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return name or string.format(L["Item #%d"], id), icon or (I .. "INV_Misc_QuestionMark"), quality, link
end

local function coloredName(id)
    local name, _, quality = itemInfo(id)
    local r, g, b = Theme.QualityColor(quality)
    return string.format("|cff%02x%02x%02x%s|r", (r or 1) * 255, (g or 1) * 255, (b or 1) * 255, name)
end

local function itemTooltip(owner, id, extra)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then GameTooltip:SetItemByID(id) else GameTooltip:SetText(itemInfo(id)) end
    for _, line in ipairs(extra or {}) do GameTooltip:AddLine(line, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function linkToChat(id)
    local _, _, _, link = itemInfo(id)
    if not link then return false end
    if ChatEdit_InsertLink and ChatEdit_InsertLink(link) then return true end
    if ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
    return true
end

local function parseItem(text)
    text = text or ""
    return tonumber(text:match("item:(%d+)")) or tonumber(text:match("^%s*(%d+)%s*$"))
end

----------------------------------------------------------------------
-- The item list (shared by the page and the friend picker)
-- ctx = { spec(id) -> "ms"|"os"|nil, setSpec(id, spec), who(id) -> list,
--         hard(id) -> bool, canReserve(), canHr(), toggleHr(id) }
----------------------------------------------------------------------
local function rowsFor(instKey, ctx, only, extra)
    local items = {}
    local inst = ns.Loot.Get(instKey)
    local listed = {}
    local function add(id)
        if only and not (ctx.hard(id) or #ctx.who(id) > 0 or ctx.spec(id)) then return end
        items[#items + 1] = { id = id }
    end
    -- Items reserved or hard reserved that are not in the loot table (mats...): on top.
    local others = {}
    for _, id in ipairs(extra or {}) do others[#others + 1] = id end
    if inst then
        for _, b in ipairs(inst.b) do for _, id in ipairs(b.i) do listed[id] = true end end
    end
    local head = false
    for _, id in ipairs(others) do
        if not listed[id] then
            if not head then
                items[#items + 1] = { header = true, text = L["Other items (mats, recipes...)"], icon = I .. "INV_Fabric_Silk_02" }
                head = true
            end
            listed[id] = true
            items[#items + 1] = { id = id }
        end
    end
    for _, b in ipairs(inst and inst.b or {}) do
        local n0 = #items
        items[#items + 1] = { header = true, text = b.n, icon = I .. (b.t and "INV_Misc_Bone_HumanSkull_01" or "INV_Misc_Head_Dragon_01") }
        for _, id in ipairs(b.i) do add(id) end
        if #items == n0 + 1 then items[#items] = nil end            -- nothing shown under this boss
    end
    return items
end

local function makeList(parent, ctxFn)
    local list
    list = W.List(parent, 34, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(26, 26)
        row.icon:SetPoint("LEFT", 6, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = W.Text(row, "body")
        row.name:SetPoint("TOPLEFT", 40, -3)
        row.name:SetPoint("RIGHT", -150, 0)
        row.name:SetJustifyH("LEFT")
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", 40, 3)
        row.sub:SetPoint("RIGHT", -150, 0)
        row.sub:SetJustifyH("LEFT")
        row.head = W.Text(row, "heading", "gold")
        row.head:SetPoint("LEFT", 40, 0)
        local function act(spec)
            return function(self)
                local it, ctx = self:GetParent().item, ctxFn()
                if not (it and it.id and ctx) then return end
                local cur = ctx.spec(it.id)
                -- The picked one again takes it back (not "cur == spec and nil or spec":
                -- in Lua that always gives spec, the 0.18 bug that kept the reserve).
                local new = spec
                if cur == spec then new = nil end
                local ok, err = ctx.setSpec(it.id, new)
                if not ok and err then ns.Print(L[err]) end
                list:Refresh()
            end
        end
        row.ms = W.Button(row, "MS", "ghost", act("ms"))
        row.ms:SetSize(40, 22)
        row.ms:SetPoint("RIGHT", -96, 0)
        row.ms.tooltip = L["Reserve it for your main spec. Click again to take it back."]
        row.os = W.Button(row, "OS", "ghost", act("os"))
        row.os:SetSize(40, 22)
        row.os:SetPoint("RIGHT", -52, 0)
        row.os.tooltip = L["Reserve it for your off spec: main spec reservers roll first."]
        row.hr = W.Button(row, "HR", "ghost", function(self)
            local it, ctx = self:GetParent().item, ctxFn()
            if it and it.id and ctx and ctx.canHr() then
                local ok, err = ctx.toggleHr(it.id)
                if not ok and err then ns.Print(L[err]) end
                list:Refresh()
            end
        end)
        row.hr:SetSize(40, 22)
        row.hr:SetPoint("RIGHT", -8, 0)
        row.hr.tooltip = L["Organiser: hard reserve this item (off roll for everyone)."]
        row:SetScript("OnEnter", function(self)
            if not (self.item and self.item.id) then return end
            self.bg:SetAlpha(0.5)
            itemTooltip(self, self.item.id, { Theme.Hex("muted", L["Shift-click: link in chat"]) })
        end)
        row:SetScript("OnLeave", function(self)
            self.bg:SetAlpha(0)
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
        row:SetScript("OnClick", function(self)
            if self.item and self.item.id and IsShiftKeyDown and IsShiftKeyDown() then linkToChat(self.item.id) end
        end)
    end, function(row, it)
        local ctx = ctxFn()
        local h = it.header == true
        row.head:SetShown(h)
        row.name:SetShown(not h)
        row.sub:SetShown(not h)
        if h then
            row.icon:SetTexture(it.icon)
            row.head:SetText((it.text or ""):upper())
            for _, b in ipairs({ row.ms, row.os, row.hr }) do b:Hide() end
            return
        end
        local _, icon = itemInfo(it.id)
        row.icon:SetTexture(icon)
        row.name:SetText(coloredName(it.id))
        local hard = ctx and ctx.hard(it.id)
        local sub
        if hard then
            sub = Theme.Hex("danger", L["Hard reserved"]) .. Theme.Hex("muted", "  " .. L["(off roll)"])
        else
            local who = ctx and ctx.who(it.id) or {}
            if #who > 0 then
                local names = {}
                for i, w in ipairs(who) do
                    names[i] = Theme.ClassText(w.class, w.name) .. (w.os[it.id] and Theme.Hex("muted", " (OS)") or "")
                        .. (w.guest and Theme.Hex("goldPale", "*") or "")
                end
                sub = Theme.Hex("goldPale", string.format(L["Reserved (%d): "], #who)) .. table.concat(names, ", ")
            else
                local where = ns.Sources and ns.Sources.Text(it.id, 1)
                sub = where and Theme.Hex("muted", where) or ""
            end
        end
        row.sub:SetText(sub)
        local canRes = ctx and ctx.canReserve() and not hard
        local spec = ctx and ctx.spec(it.id)
        row.ms:SetShown(canRes)
        row.os:SetShown(canRes)
        row.ms:SetBorderColor(spec == "ms" and "gold" or "line")
        row.os:SetBorderColor(spec == "os" and "gold" or "line")
        local canHr = ctx and ctx.canHr()
        row.hr:SetShown(canHr)
        row.hr:SetBorderColor(hard and "gold" or "line")
    end)
    return list
end
ns.LootList = { Make = makeList, Rows = rowsFor, ItemInfo = itemInfo, ParseItem = parseItem }

----------------------------------------------------------------------
-- The page
----------------------------------------------------------------------
-- Events with reserves (or mine, to set them up), soonest first.
local function reserveEvents()
    local out = {}
    for _, ev in ipairs(ns.Events.Shown()) do
        if not ev.cancelled and (R.On(ev) or (ev.mine and (ev.kind == "raid" or ev.kind == "dungeon" or ev.kind == "farm"))) then
            out[#out + 1] = ev
        end
    end
    return out
end

local function curEvent()
    local ev = st.event and ns.Events.Get(st.event)
    if ev and ev.cancelled then ev = nil end
    return ev
end

-- The list shows the event's buttons only on the event's own instance
-- (Kawa 2026-12-14: browsing another raid must not show my reserves there).
local function onEventInst(ev)
    return ev ~= nil and (not ev.instance or ev.instance == st.inst)
end

local function memberCtx()
    local ev = curEvent()
    return {
        spec = function(id)
            if not ev then return nil end
            for _, x in ipairs(R.Mine(ev.key)) do
                if x == id then return R.MineOs(ev.key)[id] and "os" or "ms" end
            end
            return nil
        end,
        setSpec = function(id, spec)
            if not ev then return false end
            return R.SetSpec(ev.key, id, spec)
        end,
        who = function(id) return ev and R.WhoFor(ev.key, id) or {} end,
        hard = function(id) return ev ~= nil and R.IsHard(ev, id) end,
        canReserve = function() return onEventInst(ev) and (ev.reserves or 0) > 0 and not R.Locked(ev) end,
        canHr = function() return onEventInst(ev) and ev.mine and not R.Locked(ev) end,
        toggleHr = function(id)
            if not (ev and ev.mine) then return false end
            local hr, found = {}, false
            for _, x in ipairs(ev.hr) do if x == id then found = true else hr[#hr + 1] = x end end
            if not found then
                if #hr >= ns.Events.HR_MAX then return false, "Too many hard reserves." end
                hr[#hr + 1] = id
            end
            return ns.Events.SetLoot(ev.key, { instance = ev.instance, reserves = ev.reserves, hr = hr })
        end,
    }
end

local function instanceRows()
    local items, last = {}, nil
    for _, inst in ipairs(ns.Loot.Instances()) do
        local group = inst.r and L["Raids"] or (inst.f and L["New Forever dungeons"] or L["Dungeons"])
        if group ~= last then
            items[#items + 1] = { header = true, text = group }
            last = group
        end
        items[#items + 1] = inst
    end
    return items
end

local function fill()
    if not ui.list then return end
    local ev = curEvent()
    if ev and ev.instance and not st.pickedByHand then st.inst = ev.instance end
    if not st.inst then st.inst = ns.Loot.Current() or (ns.Loot.Instances()[1] or {}).k end
    ui.instances:SetItems(instanceRows())
    local inst = ns.Loot.Get(st.inst)
    ui.title:SetText(inst and inst.n or "")
    ui.sub:SetText(inst and (inst.r and string.format(L["Raid, %d players"], inst.s) or L["Dungeon, 5 players"]) or "")
    -- Event bar.
    local evs = reserveEvents()
    if ev then
        local mineIds = R.Mine(ev.key)
        local mine = #mineIds
        local os = R.MineOs(ev.key)
        local names = {}
        for i, id in ipairs(mineIds) do names[i] = coloredName(id) .. (os[id] and Theme.Hex("muted", " (OS)") or "") end
        local locked = R.Locked(ev)
        local rules = (ev.reserves or 0) > 0 and string.format(L["%d soft reserve(s) each"], ev.reserves) or L["no soft reserve"]
        ui.event.label:SetText(L["Event: "] .. Theme.Hex("gold", ev.title) .. Theme.Hex("muted", "  " .. ns.Events.When(ev.at))
            .. (#evs > 1 and Theme.Hex("goldPale", "  " .. L["- change"]) or ""))
        ui.rules:SetText(rules .. (#ev.hr > 0 and ("  -  " .. string.format(L["%d hard reserved"], #ev.hr)) or "")
            .. ((ev.reserves or 0) > 0 and ("  -  " .. Theme.Hex("success", string.format(L["you: %d / %d"], mine, ev.reserves))) or "")
            .. (ev.instance and ev.instance ~= st.inst and ("  -  " .. Theme.Hex("danger",
                string.format(L["this event is for %s"], (ns.Loot.Get(ev.instance) or {}).n or "?"))) or "")
            .. (locked and ("  -  " .. LOCK_ICON .. Theme.Hex("danger", L["LOCKED"])) or "")
            .. (#names > 0 and ("\n" .. Theme.Hex("muted", L["My reserves: "]) .. table.concat(names, ", ")) or ""))
        ui.lock:SetShown(ns.Events.CanEdit(ev) and R.On(ev))
        ui.lock.label:SetText(locked and L["Unlock reserves"] or L["Lock reserves"])
    else
        ui.event.label:SetText(#evs > 0 and (L["Event: none (browse only)"] .. Theme.Hex("goldPale", "  " .. L["- pick one"]))
            or Theme.Hex("muted", L["No event with reserves. Post one in Guild > Calendar."]))
        ui.rules:SetText(Theme.Hex("muted", L["Pick an event to reserve. Reserves are optional: the organiser turns them on."]))
        ui.lock:Hide()
    end
    -- Organiser bar.
    local org = ev and ev.mine
    ui.org:SetShown(org == true)
    if org then
        for n, b in pairs(ui.srBtns) do b:SetBorderColor((ev.reserves or 0) == n and "gold" or "line") end
        ui.setInst:SetShown(ev.instance ~= st.inst)
        ui.setInst.label:SetText(string.format(L["Use %s for this event"], inst and inst.n or "?"))
    end
    ui.saveDefault:SetShown(org == true and R.CanEditDefaults() and ev.instance ~= nil)
    local ctx = memberCtx()
    ui.other:SetShown(ctx.canReserve() or ctx.canHr())
    ui.otherMs:SetShown(ctx.canReserve())
    ui.otherOs:SetShown(ctx.canReserve())
    ui.otherHr:SetShown(ctx.canHr())
    -- Items. Reserved items outside the loot table (mats...) only on the event's instance.
    local extra = {}
    if onEventInst(ev) then
        for _, id in ipairs(ev.hr) do extra[#extra + 1] = id end
        for id in pairs(R.Of(ev.key).byItem) do extra[#extra + 1] = id end
        table.sort(extra)
    end
    ui.list:SetItems(rowsFor(st.inst, memberCtx(), st.only, extra))
    ui.only:SetBorderColor(st.only and "gold" or "line")
    ui.only.label:SetText(W.Tick(st.only, L["Reserved only"]))
end

local function build(page)
    -- Left: instances.
    local left = W.Panel(page, "surfaceSunken")
    left:SetPoint("TOPLEFT", 0, -4)
    left:SetPoint("BOTTOMLEFT", 0, 8)
    left:SetWidth(LEFT_W)
    ui.instances = W.List(left, 24, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.text = W.Text(row, "body")
        row.text:SetPoint("LEFT", 10, 0)
        row.text:SetPoint("RIGHT", -6, 0)
        row.text:SetJustifyH("LEFT")
        row:SetScript("OnClick", function(self)
            if not self.item or self.item.header then return end
            st.inst = self.item.k
            st.pickedByHand = true
            ui.list.offset = 0
            fill()
        end)
    end, function(row, it)
        if it.header then
            row.text:SetText(Theme.Hex("gold", (it.text or ""):upper()))
            row.bg:SetAlpha(0)
            return
        end
        row.text:SetText(it.k == st.inst and Theme.Hex("goldBright", it.n) or it.n)
        row.bg:SetAlpha(it.k == st.inst and 1 or 0)
    end)
    ui.instances:SetPoint("TOPLEFT", 6, -8)
    ui.instances:SetPoint("BOTTOMRIGHT", -4, 8)

    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", W.COL_GAP, 0)
    right:SetPoint("BOTTOMRIGHT", -8, 8)

    -- Event card.
    local card = CreateFrame("Frame", nil, right)
    W.Box(card, "glass", "lineGold", "md")
    card:SetPoint("TOPLEFT")
    card:SetPoint("RIGHT")
    card:SetHeight(110)
    ui.event = W.Button(card, "", "ghost", function()
        local evs = reserveEvents()
        if #evs == 0 then return end
        local nxt = evs[1].key
        for i, e in ipairs(evs) do
            if e.key == st.event then nxt = evs[i + 1] and evs[i + 1].key or nil end
        end
        st.event, st.pickedByHand = nxt, false
        fill()
    end)
    ui.event:SetHeight(24)
    ui.event:SetPoint("TOPLEFT", 10, -8)
    ui.event:SetPoint("RIGHT", -10, 0)
    ui.event.label:SetJustifyH("LEFT")
    ui.event.tooltip = L["Click to pick another event."]
    -- Organiser: lock the reserves when the raid starts (also done at the first boss pull).
    ui.lock = W.Button(card, L["Lock reserves"], "ghost", function()
        local ev = curEvent()
        if not ev then return end
        local ok, err = R.SetLock(ev.key, not R.Locked(ev))
        if not ok and err then ns.Print(L[err]) end
        fill()
    end)
    ui.lock:SetSize(140, 24)
    ui.lock:SetPoint("TOPRIGHT", -10, -8)
    ui.lock.tooltip = L["Nobody can change their reserves while locked. The first boss pull locks them too."]
    ui.event:SetPoint("RIGHT", ui.lock, "LEFT", -8, 0)
    ui.rules = W.Text(card, "small", "goldPale")
    ui.rules:SetPoint("TOPLEFT", ui.event, "BOTTOMLEFT", 4, -6)
    ui.rules:SetPoint("RIGHT", -10, 0)
    ui.rules:SetJustifyH("LEFT")

    -- Organiser: soft reserves 0..3, SR+ (later), instance, default HR.
    ui.org = CreateFrame("Frame", nil, card)
    ui.org:SetPoint("BOTTOMLEFT", 10, 8)
    ui.org:SetPoint("RIGHT", -10, 0)
    ui.org:SetHeight(24)
    local lab = W.Text(ui.org, "label", "inkMuted")
    lab:SetPoint("LEFT")
    lab:SetText(L["SOFT RESERVES"])
    ui.srBtns = {}
    local prev = lab
    for n = 0, 3 do
        local b = W.Button(ui.org, n == 0 and L["Off"] or tostring(n), "ghost", function()
            local ev = curEvent()
            if ev and ev.mine then
                ns.Events.SetLoot(ev.key, { instance = ev.instance or st.inst, reserves = n, hr = ev.hr })
                fill()
            end
        end)
        b:SetSize(n == 0 and 40 or 28, 22)
        b:SetPoint("LEFT", prev, "RIGHT", 6, 0)
        ui.srBtns[n] = b
        prev = b
    end
    local plus = W.Button(ui.org, L["SR+ (coming later)"], "ghost")
    plus:SetSize(130, 22)
    plus:SetPoint("LEFT", prev, "RIGHT", 10, 0)
    plus:SetDisabled(true)
    plus.tooltip = L["SR+: a bonus on your next roll for each lost roll. Not ready yet: the rules are still being decided."]
    ui.setInst = W.Button(ui.org, "", "ghost", function()
        local ev = curEvent()
        if not (ev and ev.mine) then return end
        local hr = ev.hr
        if #hr == 0 then hr = R.DefaultHr(st.inst) end
        ns.Events.SetLoot(ev.key, { instance = st.inst, reserves = ev.reserves, hr = hr })
        st.pickedByHand = false
        fill()
    end)
    ui.setInst:SetHeight(22)
    ui.setInst:SetPoint("LEFT", plus, "RIGHT", 10, 0)
    ui.setInst:SetPoint("RIGHT")
    ui.saveDefault = W.Button(card, L["Save HR as default"], "ghost", function(self)
        local ev = curEvent()
        if not (ev and ev.instance) then return end
        local ok, err = R.SetDefaultHr(ev.instance, ev.hr)
        if ok then self:Confirm() elseif err then ns.Print(L[err]) end
    end)
    ui.saveDefault:SetSize(150, 22)
    ui.saveDefault:SetPoint("TOPRIGHT", -10, -10)
    ui.saveDefault.tooltip = L["Officers: this event's hard reserves become the default for this instance. New events for it start with them."]

    -- Other items: any link (mats, recipes not in the table).
    ui.other = W.Input(right, L["Other item: shift-click it or type its id"])
    ui.other:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 6, -14)
    ui.other:SetWidth(300)
    local function otherDo(what)
        return function()
            local id = parseItem(ui.other:GetText())
            local ev = curEvent()
            if not (id and ev) then return end
            local ok, err
            if what == "hr" then ok, err = memberCtx().toggleHr(id) else ok, err = R.SetSpec(ev.key, id, what) end
            if ok then ui.other:SetText("") elseif err then ns.Print(L[err]) end
            fill()
        end
    end
    ui.otherMs = W.Button(right, "MS", "ghost", otherDo("ms"))
    ui.otherMs:SetSize(40, 24)
    ui.otherMs:SetPoint("LEFT", ui.other, "RIGHT", 6, 0)
    ui.otherOs = W.Button(right, "OS", "ghost", otherDo("os"))
    ui.otherOs:SetSize(40, 24)
    ui.otherOs:SetPoint("LEFT", ui.otherMs, "RIGHT", 4, 0)
    ui.otherHr = W.Button(right, "HR", "ghost", otherDo("hr"))
    ui.otherHr:SetSize(40, 24)
    ui.otherHr:SetPoint("LEFT", ui.otherOs, "RIGHT", 4, 0)
    W.InCard(ui.other, 6, ui.otherHr, ui.otherMs, ui.otherOs)     -- the "other item" row in one small card
    ui.only = W.Button(right, "", "ghost", function()
        st.only = not st.only
        ui.list.offset = 0
        fill()
    end)
    ui.only:SetSize(130, 24)
    ui.only:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", 0, -8)
    if hooksecurefunc and ChatEdit_InsertLink then
        hooksecurefunc("ChatEdit_InsertLink", function(link)
            if ui.other:HasFocus() and type(link) == "string" and link:find("item:", 1, true) then ui.other:SetText(link) end
        end)
    end
    ui.other:HookScript("OnMouseDown", function(self)
        local kind, id = GetCursorInfo()
        if kind == "item" and id then self:SetText(tostring(id)); ClearCursor() end
    end)

    -- Title + list.
    ui.title = W.Text(right, "title", "gold")
    ui.title:SetPoint("TOPLEFT", ui.other, "BOTTOMLEFT", -6, -16)
    ui.sub = W.Text(right, "small", "inkMuted")
    ui.sub:SetPoint("LEFT", ui.title, "RIGHT", 10, 0)
    local credit = W.Text(right, "small", "muted", "RIGHT")
    credit:SetPoint("BOTTOMRIGHT", ui.title, "BOTTOMRIGHT", 0, 0)
    credit:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    credit:SetText(string.format(L["Loot data: %s (GPL)"], ns.Loot.Source()))
    local ui_listCard = W.Card(right)          -- the list sits in a card (docs/UI.md 5)
    ui.list = makeList(ui_listCard, memberCtx)
    ui_listCard:SetPoint("TOPLEFT", ui.title, "BOTTOMLEFT", 0, -8)
    ui_listCard:SetPoint("BOTTOMRIGHT")
    ui.list:SetPoint("TOPLEFT", 8, -8)
    ui.list:SetPoint("BOTTOMRIGHT", -8, 8)
end

-- Leaving the page with reserves left (Kawa 2026-12-14): a gentle card, never a block.
local function leave()
    local ev = curEvent()
    if not (ev and (ev.reserves or 0) > 0) or R.Locked(ev) or ev.at < ns.Util.Now() then return end
    local left = ev.reserves - #R.Mine(ev.key)
    if left <= 0 or st.nudged == ev.key then return end
    st.nudged = ev.key
    if ns.Toast then
        ns.Toast.Show(L["Soft reserve"], string.format(L["You have %d reserve(s) left for %s. Click to reserve now, or later."], left, ev.title),
            function() ns.Window.Show("character", "loot", { event = ev.key }) end)
    end
end

local function show(_, args)
    if args and args.event then
        st.event, st.pickedByHand = args.event, false
    elseif not curEvent() then
        -- The event running now, else the next one with reserves.
        local run = R.Running()
        st.event = run and run.key or nil
        if not st.event then
            for _, ev in ipairs(reserveEvents()) do
                if R.On(ev) then st.event = ev.key; break end
            end
        end
    end
    fill()
end

ns.Window.AddPage({ section = "character", key = "loot", title = "My loot & reserves", order = 4, build = build, show = show, leave = leave })

local function redraw()
    if ns.Window.Current and ns.Window.Current() == "character/loot" then ns.Coalesce("loot.page", 0.3, ns.Window.Redraw) end
end
ns.Bus.On("Reserves.Changed", redraw)
ns.Bus.On("Events.Changed", redraw)
ns.Bus.On("GET_ITEM_INFO_RECEIVED", redraw)

----------------------------------------------------------------------
-- Friend of the guild: a small window to reserve for one open event.
----------------------------------------------------------------------
local Picker = {}
ns.LootPicker = Picker
local pf
local pst = { key = nil }

local function guestEvent()
    for _, e in ipairs(ns.Guests.State().events) do if e.k == pst.key then return e end end
end

local function guestCtx()
    local e = guestEvent()
    local a = e and ns.Guests.MyAnswer(e.k)
    local function mine()
        local list, os = {}, {}
        for _, id in ipairs(a and a.sr or {}) do list[#list + 1] = id end
        for _, id in ipairs(a and a.so or {}) do os[id] = true end
        return list, os
    end
    return {
        spec = function(id)
            local list, os = mine()
            for _, x in ipairs(list) do if x == id then return os[id] and "os" or "ms" end end
            return nil
        end,
        setSpec = function(id, spec)
            if not e then return false end
            local list, os = mine()
            local out = {}
            for _, x in ipairs(list) do if x ~= id then out[#out + 1] = x end end
            os[id] = nil
            if spec then
                if #out >= (e.sr or 0) then
                    return false, string.format(L["You can reserve %d item(s) for this event: take one back first."], e.sr or 0)
                end
                out[#out + 1] = id
                if spec == "os" then os[id] = true end
            end
            return ns.Guests.Reserve(e.k, out, os)
        end,
        who = function() return {} end,
        hard = function(id)
            for _, x in ipairs(e and e.hr or {}) do if x == id then return true end end
            return false
        end,
        canReserve = function() return e ~= nil and (e.sr or 0) > 0 and not e.lk end,
        canHr = function() return false end,
        toggleHr = function() return false end,
    }
end

local function pfill()
    if not pf then return end
    local e = guestEvent()
    if not e then pf:Hide(); return end
    local a = ns.Guests.MyAnswer(e.k)
    local n = a and a.sr and #a.sr or 0
    pf.head:SetText(e.t)
    pf.rules:SetText(string.format(L["%d soft reserve(s) each"], e.sr or 0) .. "  -  "
        .. Theme.Hex("success", string.format(L["you: %d / %d"], n, e.sr or 0))
        .. ((not a or a.s == "no") and ("\n" .. Theme.Hex("danger", L["Sign up first (Yes or Maybe)."])) or ""))
    local extra = {}
    for _, id in ipairs(e.hr or {}) do extra[#extra + 1] = id end
    for _, id in ipairs(a and a.sr or {}) do extra[#extra + 1] = id end
    pf.list:SetItems(rowsFor(e.ins, guestCtx(), false, extra))
end

function Picker.Open(key)
    pst.key = key
    if not pf then
        pf = W.Panel(UIParent, "surface")
        pf:SetSize(560, 520)
        pf:SetPoint("CENTER", 0, 20)
        pf:SetFrameStrata("DIALOG")
        pf:EnableMouse(true)
        pf:SetMovable(true)
        pf:RegisterForDrag("LeftButton")
        pf:SetScript("OnDragStart", function(self) self:StartMoving() end)
        pf:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        local t = W.Text(pf, "title", "gold")
        t:SetPoint("TOPLEFT", 14, -12)
        t:SetText(L["Reserve loot"])
        local close = W.Button(pf, "X", "ghost", function() pf:Hide() end)
        close:SetSize(26, 24)
        close:SetPoint("TOPRIGHT", -10, -10)
        pf.head = W.Text(pf, "heading", "goldPale")
        pf.head:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -6)
        pf.rules = W.Text(pf, "small", "inkMuted")
        pf.rules:SetPoint("TOPLEFT", pf.head, "BOTTOMLEFT", 0, -4)
        pf.rules:SetPoint("RIGHT", -14, 0)
        pf.rules:SetJustifyH("LEFT")
        pf.list = makeList(pf, guestCtx)
        pf.list:SetPoint("TOPLEFT", 14, -86)
        pf.list:SetPoint("BOTTOMRIGHT", -14, 14)
    end
    pf:Show()
    pfill()
end

ns.Bus.On("Guests.Changed", function() if pf and pf:IsShown() then pfill() end end)
ns.Bus.On("GET_ITEM_INFO_RECEIVED", function() if pf and pf:IsShown() then ns.Coalesce("loot.picker", 0.3, pfill) end end)
