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
--   + officers any other item (mats, recipes) by link, then "Save loot rules"
--              (Kawa 2026-12-19: every officer may hard reserve items for a
--              raid, also while it runs); officers save the HR list as the
--              instance's default (filled in when an event is posted);
--              "Import a list" = reserves made on a website (LootImport.lua)
-- Friends of the guild reserve from their panel (ns.LootPicker below).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local R = ns.Reserves

local I = "Interface\\Icons\\"
local LOCK_ICON = "|TInterface\\LFGFrame\\UI-LFG-ICON-LOCK:14:14|t "
local st = { inst = nil, event = nil, only = false }
local CARD_H = 184
local ORG_H = 96            -- the organiser's rows (import a list; soft reserves; Save loot rules)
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
        items[#items + 1] = { header = true, text = b.n, boss = not b.t, icon = I .. (b.t and "INV_Misc_Bone_HumanSkull_01" or "INV_Crown_01") }
        for _, id in ipairs(b.i) do add(id) end
        if #items == n0 + 1 then items[#items] = nil end            -- nothing shown under this boss
    end
    return items
end

-- The face of a boss on its header row, false when none is known (the crown
-- stays). Rows change item while scrolling, so each boss keeps one texture
-- that moves from row to row: drawing a face again would make it blink.
local function showFace(faces, row, name)
    if row.bossFace and row.bossFace.row == row then row.bossFace:Hide() end
    row.bossFace = nil
    if not name then return false end
    local tex = faces[name] or row:CreateTexture(nil, "ARTWORK")
    faces[name] = tex
    if not ns.GuideReader.PaintBoss(tex, name) then tex:Hide() return false end
    tex:SetParent(row)
    tex:ClearAllPoints()
    tex:SetAllPoints(row.icon)
    tex:Show()
    tex.row, row.bossFace = row, tex
    return true
end
ns.LootFace = showFace          -- tests

local function makeList(parent, ctxFn)
    local list
    local faces = {}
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
        row.hr.tooltip = L["Organiser and officers: hard reserve this item (off roll for everyone). Then click Save loot rules."]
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
        row.icon:SetShown(not showFace(faces, row, h and it.boss and it.text or nil))
        if h then
            row.icon:SetTexture(it.icon)
            row.head:SetText((it.text or ""):upper())
            for _, b in ipairs({ row.ms, row.os, row.hr }) do b:Hide() end
            return
        end
        local _, icon = itemInfo(it.id)
        row.icon:SetTexture(icon)
        local tbc = ns.Loot.Unconfirmed(it.id) and ("  " .. Theme.Hex("muted", "(" .. L["To be confirmed"] .. ")")) or ""
        row.name:SetText(coloredName(it.id) .. tbc)
        local hard = ctx and ctx.hard(it.id)
        local sub
        if hard then
            sub = Theme.Hex("danger", L["Hard reserved"]) .. Theme.Hex("muted", "  " .. L["(off roll)"])
                .. ((ctx.pending and ctx.pending(it.id)) and Theme.Hex("goldBright", "  " .. L["not saved yet"]) or "")
        elseif ctx and ctx.pending and ctx.pending(it.id) then
            sub = Theme.Hex("goldBright", L["Hard reserve removed: not saved yet"])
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
        if not ev.cancelled and (R.On(ev) or (ns.Events.CanEdit(ev) and (ev.kind == "raid" or ev.kind == "dungeon" or ev.kind == "farm"))) then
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

-- My picks wait for "Save my reserves" (Kawa 2026-12-17: nothing saves on a
-- click any more). One draft per event week; nil = nothing changed.
local function draftOf(ev)
    local id = ev.key .. "@" .. tostring(st.at)
    if st.rd and st.rd.id == id then return st.rd end
    local list, os = {}, {}
    for _, x in ipairs(R.Mine(ev.key, st.at)) do list[#list + 1] = x end
    for x in pairs(R.MineOs(ev.key, st.at)) do os[x] = true end
    st.rd = { id = id, list = list, os = os, dirty = false }
    return st.rd
end

-- The same checks as Reserves.SetSpec, on the draft.
local function pickInto(d, id, spec, max)
    local out = {}
    for _, x in ipairs(d.list) do if x ~= id then out[#out + 1] = x end end
    if spec then
        if #out >= (max or 0) then
            return false, string.format(L["You can reserve %d item(s) for this event: take one back first."], max or 0)
        end
        out[#out + 1] = id
    end
    d.list = out
    d.os[id] = spec == "os" or nil
    d.dirty = true
    return true
end

-- The loot rules (soft reserves per player, hard reserves) wait for "Save loot
-- rules" too: the organiser or any officer (Kawa 2026-12-19). One draft per
-- event; a draft nobody touched follows the saved rules.
local function lootDraft(ev)
    st.ld = st.ld or {}
    local d = st.ld[ev.key]
    if d and d.dirty then return d end
    local hr = {}
    for i, x in ipairs(ev.hr) do hr[i] = x end
    d = { hr = hr, sr = ev.reserves or 0, dirty = false }
    st.ld[ev.key] = d
    return d
end

local function lootDirty(ev)
    return ev ~= nil and st.ld ~= nil and st.ld[ev.key] ~= nil and st.ld[ev.key].dirty
end

local function draftHard(ev, id)
    for _, x in ipairs(lootDraft(ev).hr) do if x == id then return true end end
    return false
end

-- Sends the draft: the author's own event, or an officer's edit of it.
local function saveLoot(ev)
    local d = lootDraft(ev)
    local ok, err = ns.Events.Edit(ev.key, { instance = ev.instance or st.inst, reserves = d.sr, hr = d.hr })
    if ok then st.ld[ev.key] = nil end
    return ok, err
end
ns.LootList.SaveLoot = saveLoot             -- tests

local function memberCtx()
    local ev = curEvent()
    local editor = ev ~= nil and ns.Events.CanEdit(ev)
    return {
        spec = function(id)
            if not ev then return nil end
            local d = draftOf(ev)
            for _, x in ipairs(d.list) do
                if x == id then return d.os[id] and "os" or "ms" end
            end
            return nil
        end,
        setSpec = function(id, spec)
            if not ev then return false end
            if R.Locked(ev, st.at) then return false, "Reserves are locked: the raid has started." end
            if R.IsHard(ev, id) then return false, "This item is hard reserved." end
            local ok, err = pickInto(draftOf(ev), id, spec, ev.reserves)
            if ok and ui.fillSave then ui.fillSave() end
            return ok, err
        end,
        who = function(id) return ev and R.WhoFor(ev.key, id) or {} end,
        hard = function(id)
            if not ev then return false end
            if editor then return draftHard(ev, id) end
            return R.IsHard(ev, id)
        end,
        -- The organiser's / officer's pick differs from what the guild sees.
        pending = function(id)
            return editor and lootDirty(ev) and draftHard(ev, id) ~= R.IsHard(ev, id)
        end,
        canReserve = function() return onEventInst(ev) and (ev.reserves or 0) > 0 and not R.Locked(ev, st.at) end,
        -- Officers may hard reserve while the raid runs (reserves locked): "inside a raid".
        canHr = function() return onEventInst(ev) and editor end,
        toggleHr = function(id)
            if not (ev and editor) then return false end
            local d = lootDraft(ev)
            local hr, found = {}, false
            for _, x in ipairs(d.hr) do if x == id then found = true else hr[#hr + 1] = x end end
            if not found then
                if #hr >= ns.Events.HR_MAX then return false, "Too many hard reserves." end
                hr[#hr + 1] = id
            end
            d.hr, d.dirty = hr, true
            if ui.fillLoot then ui.fillLoot() end
            return true
        end,
    }
end

-- Column 1: the instances, in gold-labelled groups like the Guild menu
-- (Kawa 2026-12-15): Raids (one button each), New Forever dungeons, Dungeons.
local function instIcon(inst)
    if inst.r and ns.CalendarIcon then
        return (ns.CalendarIcon({ kind = "raid", instance = inst.k, title = inst.n }))
    end
    return I .. (inst.f and "INV_Misc_Key_14" or "INV_Misc_Key_13")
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

-- My reserves for the event, as item links with their icons.
local function myReservesText(ev)
    local d = draftOf(ev)
    local ids, os = d.list, d.os
    if #ids == 0 then
        return (ev.reserves or 0) > 0 and Theme.Hex("muted", L["None yet: click MS or OS on an item below."]) or ""
    end
    local parts = {}
    for i, id in ipairs(ids) do
        local _, icon = itemInfo(id)
        parts[i] = "|T" .. tostring(icon) .. ":16:16|t " .. W.ItemLink(id, (itemInfo(id)))
            .. (os[id] and Theme.Hex("muted", " (OS)") or "")
    end
    return table.concat(parts, "     ")
end

-- The gold thread: page column -> picked instance (when it is in view).
local function linkInst()
    if not ui.instances then return end
    local picked
    for _, row in ipairs(ui.instances.rows or {}) do
        if row:IsShown() and row.item and not row.item.header and row.item.k == st.inst then picked = row.btn end
    end
    if ns.Window.LinkPage then ns.Window.LinkPage(ui.instCol, picked) end
end

local function fill()
    if not ui.list then return end
    local ev = curEvent()
    if ev and ev.instance and not st.pickedByHand then st.inst = ev.instance end
    if not st.inst then st.inst = ns.Loot.Current() or (ns.Loot.Instances()[1] or {}).k end
    ui.instances:SetItems(instanceRows())
    linkInst()
    local inst = ns.Loot.Get(st.inst)
    ui.title:SetText(inst and inst.n or "")
    ui.sub:SetText(inst and (inst.r and string.format(L["Raid, %d players"], inst.s) or L["Dungeon, 5 players"]) or "")
    -- The event card.
    local evs = reserveEvents()
    ui.prev:SetShown(#evs > 1)
    ui.next:SetShown(#evs > 1)
    -- Weekly event: this week or a later week, each with its own reserves.
    if ev and (not ev.weekly or not st.at or st.at <= ev.at) then st.at = nil end
    ui.wkThis:SetShown(ev ~= nil and ev.weekly)
    ui.wkNext:SetShown(ev ~= nil and ev.weekly)
    if ev and ev.weekly then
        local nxt = ev.at + ns.Events.WEEK
        ui.wkThis.label:SetText(ns.Util.Day(ev.at, true))
        ui.wkNext.label:SetText(ns.Util.Day(nxt, true))
        ui.wkThis:SetBorderColor(not st.at and "gold" or "line")
        ui.wkNext:SetBorderColor(st.at == nxt and "gold" or "line")
    end
    if ev then
        local mine = #draftOf(ev).list
        local locked = R.Locked(ev, st.at)
        local rules = (ev.reserves or 0) > 0 and string.format(L["%d soft reserve(s) each"], ev.reserves) or L["no soft reserve"]
        ui.evIcon:SetTexture(ns.CalendarIcon and ns.CalendarIcon(ev) or (I .. "INV_Misc_Note_01"))
        ui.evTitle:SetText(ev.title)
        ui.evWhen:SetText(ns.Events.WhenServer(st.at or ev.at) .. (ev.weekly and Theme.Hex("muted", "  " .. L["every week: each week has its own reserves"]) or ""))
        ui.rules:SetText(rules .. (#ev.hr > 0 and ("  -  " .. string.format(L["%d hard reserved"], #ev.hr)) or "")
            .. ((ev.reserves or 0) > 0 and ("  -  " .. Theme.Hex("success", string.format(L["you: %d / %d"], mine, ev.reserves))) or "")
            .. (ev.instance and ev.instance ~= st.inst and ("  -  " .. Theme.Hex("danger",
                string.format(L["this event is for %s"], (ns.Loot.Get(ev.instance) or {}).n or "?"))) or "")
            .. (locked and ("  -  " .. LOCK_ICON .. Theme.Hex("danger", L["Locked: nobody can change reserves"])) or ""))
        ui.mineText:SetText(myReservesText(ev))
        ui.lock:SetShown(ns.Events.CanEdit(ev) and R.On(ev))
        ui.lock.label:SetText(locked and L["Unlock reserves"] or L["Lock reserves"])
    else
        ui.evIcon:SetTexture(I .. "INV_Misc_Note_01")
        ui.evTitle:SetText(#evs > 0 and L["No event picked (browse only)"] or L["No event with reserves"])
        ui.evWhen:SetText(#evs > 0 and L["Use the arrows to pick one."] or L["Post one in Guild > Calendar."])
        ui.rules:SetText(Theme.Hex("muted", L["Reserves are optional: the organiser turns them on."]))
        ui.mineText:SetText("")
        ui.lock:Hide()
    end
    -- Organiser / officer rows: soft reserves, then Save loot rules (Kawa 2026-12-19).
    local org = ev ~= nil and ns.Events.CanEdit(ev)
    ui.org:SetShown(org)
    ui.import:SetShown(org)
    ui.importHint:SetShown(org)
    if org then
        local list = ns.ReserveImport.For(ev, st.at)
        ui.importHint:SetText(list and Theme.Hex("success", string.format(L["%d players imported from a website."], #list.players))
            or L["For players without the add-on: they reserve on softres.it."])
    end
    ui.saveLoot:SetShown(org)
    ui.lootState:SetShown(org)
    ui.card:SetHeight(org and CARD_H + ORG_H or CARD_H)
    if org then ui.fillLoot() end
    ui.saveDefault:SetShown(org and R.CanEditDefaults() and ev.instance ~= nil)
    -- Buttons on the bottom row of the card, packed from the right, never on top of each other.
    local prev
    for _, b in ipairs({ ui.saveDefault, ui.lock }) do
        if b:IsShown() then
            b:ClearAllPoints()
            if prev then b:SetPoint("RIGHT", prev, "LEFT", -8, 0) else b:SetPoint("BOTTOMRIGHT", ui.card, "BOTTOMRIGHT", -12, 10) end
            prev = b
        end
    end
    local ctx = memberCtx()
    ui.other:SetShown(ctx.canReserve() or ctx.canHr())
    ui.otherMs:SetShown(ctx.canReserve())
    ui.otherOs:SetShown(ctx.canReserve())
    ui.otherHr:SetShown(ctx.canHr())
    -- Items. Reserved items outside the loot table (mats...) only on the event's instance.
    local extra = {}
    if onEventInst(ev) then
        for _, id in ipairs(ev.hr) do extra[#extra + 1] = id end
        if org then for _, id in ipairs(lootDraft(ev).hr) do extra[#extra + 1] = id end end
        for id in pairs(R.Of(ev.key).byItem) do extra[#extra + 1] = id end
        table.sort(extra)
    end
    ui.list:SetItems(rowsFor(st.inst, memberCtx(), st.only, extra))
    if ui.fillSave then
        if not (ev and draftOf(ev).dirty) then ui.saveState:SetText("") end
        ui.fillSave()
    end
    ui.only:SetBorderColor(st.only and "gold" or "line")
    ui.only.label:SetText(W.Tick(st.only, L["Reserved only"]))
end

local function stepEvent(dir)
    local evs = reserveEvents()
    if #evs == 0 then return end
    local idx = 0
    for i, e in ipairs(evs) do if e.key == st.event then idx = i end end
    idx = idx + dir
    if idx < 1 then idx = #evs elseif idx > #evs then idx = 1 end
    st.event, st.pickedByHand, st.at = evs[idx].key, false, nil
    fill()
end

local function build(page)
    -- Column 1: instances (grouped, scrolls).
    local STEP = W.NAV_H + W.NAV_GAP
    local col = W.Panel(page, "surfaceSunken")
    col:SetPoint("TOPLEFT", 0, 0)
    col:SetPoint("BOTTOMLEFT", 0, 8)
    col:SetWidth(W.ICON_COLUMN_W)
    ui.instCol = col
    ui.instances = W.List(col, STEP, function(row)
        row.btn = W.Button(row, "", "nav", function(self)
            local it = self:GetParent().item
            if not it or it.header then return end
            st.inst = it.k
            st.pickedByHand = true
            ui.list.offset = 0
            fill()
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
        b.label:SetPoint("RIGHT", -6, 0)
        b.label:SetJustifyH("LEFT")
        row.head = W.Text(row, "label", "gold")
        row.head:SetPoint("BOTTOMLEFT", 4, W.NAV_GAP + 2)
    end, function(row, it)
        row.head:SetShown(it.header == true)
        row.btn:SetShown(not it.header)
        if it.header then row.head:SetText((it.text or ""):upper()); return end
        row.btn.label:SetText(it.n)
        row.btn.icon:SetTexture(instIcon(it))
        row.btn.tooltip = it.n .. "\n" .. (it.r and string.format(L["Raid, %d players"], it.s) or L["Dungeon, 5 players"])
        row.btn:SetSelected(it.k == st.inst)
    end)
    ui.instances:SetPoint("TOPLEFT", 10, -10)
    ui.instances:SetPoint("BOTTOMRIGHT", -4, 10)
    local refresh = ui.instances.Refresh
    function ui.instances:Refresh(...)
        refresh(self, ...)
        linkInst()
    end

    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPLEFT", col, "TOPRIGHT", W.COL_GAP, 0)
    right:SetPoint("BOTTOMRIGHT", -8, 8)

    -- The event card (Kawa 2026-12-15: bigger, buttons that never overlap).
    local card = W.Card(right)
    card:SetPoint("TOPLEFT")
    card:SetPoint("RIGHT")
    card:SetHeight(CARD_H)
    ui.card = card
    ui.prev = W.Button(card, "<", "ghost", function() stepEvent(-1) end)
    ui.prev:SetSize(26, 26)
    ui.prev:SetPoint("TOPRIGHT", -44, -12)
    ui.prev.tooltip = L["Previous event"]
    ui.next = W.Button(card, ">", "ghost", function() stepEvent(1) end)
    ui.next:SetSize(26, 26)
    ui.next:SetPoint("TOPRIGHT", -12, -12)
    ui.next.tooltip = L["Next event"]
    -- Weekly events: pick the week (its reserves are its own; this week's carry over).
    ui.wkNext = W.Button(card, "", "ghost", function()
        local ev = curEvent()
        if ev then st.at = ev.at + ns.Events.WEEK; fill() end
    end)
    ui.wkNext:SetSize(90, 22)
    ui.wkNext:SetPoint("TOPRIGHT", -12, -52)
    ui.wkNext.tooltip = L["Next week: your reserves for that raid (this week's are copied until you change them)."]
    ui.wkThis = W.Button(card, "", "ghost", function() st.at = nil; fill() end)
    ui.wkThis:SetSize(90, 22)
    ui.wkThis:SetPoint("RIGHT", ui.wkNext, "LEFT", -6, 0)
    ui.wkThis.tooltip = L["This week's raid."]
    ui.evIcon = card:CreateTexture(nil, "ARTWORK")
    ui.evIcon:SetSize(36, 36)
    ui.evIcon:SetPoint("TOPLEFT", 12, -12)
    ui.evIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ui.evTitle = W.Text(card, "title", "gold")
    ui.evTitle:SetPoint("TOPLEFT", ui.evIcon, "TOPRIGHT", 10, 0)
    ui.evTitle:SetPoint("RIGHT", ui.prev, "LEFT", -10, 0)
    ui.evTitle:SetJustifyH("LEFT")
    ui.evWhen = W.Text(card, "small", "inkMuted")
    ui.evWhen:SetPoint("TOPLEFT", ui.evTitle, "BOTTOMLEFT", 0, -4)
    ui.evWhen:SetPoint("RIGHT", ui.prev, "LEFT", -10, 0)
    ui.evWhen:SetJustifyH("LEFT")
    ui.rules = W.Text(card, "small", "goldPale")
    ui.rules:SetPoint("TOPLEFT", ui.evIcon, "BOTTOMLEFT", 0, -10)
    ui.rules:SetPoint("RIGHT", -212, 0)          -- the week buttons sit on the right
    ui.rules:SetJustifyH("LEFT")
    local mineLab = W.Text(card, "label", "gold")
    mineLab:SetPoint("TOPLEFT", ui.rules, "BOTTOMLEFT", 0, -10)
    mineLab:SetText(L["MY RESERVES"])
    ui.mineBox = W.ScrollText(card, "body")
    ui.mineBox:SetPoint("TOPLEFT", mineLab, "BOTTOMLEFT", 0, -4)
    ui.mineBox:SetPoint("RIGHT", -12, 0)
    ui.mineBox:SetHeight(40)
    ui.mineBox:EnableLinks()
    ui.mineText = { SetText = function(_, t) ui.mineBox:SetText(t or "") end }
    -- Save my reserves (Kawa 2026-12-17): MS / OS clicks only pick.
    ui.save = W.Button(card, L["Save my reserves"], "primary", function(self)
        local ev = curEvent()
        if not ev then return end
        local d = draftOf(ev)
        local ok, err = R.Set(ev.key, d.list, nil, d.os, st.at)
        if ok then
            st.rd = nil
            self:Confirm()
            ui.saveState:SetText(Theme.Hex("success", L["Saved."]))
        else
            ui.saveState:SetText(Theme.Hex("danger", L[err or "Could not save: try again."]))
        end
        fill()
    end)
    ui.save:SetSize(160, 26)
    ui.save:SetPoint("TOPRIGHT", ui.mineBox, "BOTTOMRIGHT", 0, -4)
    ui.save.tooltip = L["Sends your reserves to the guild."]
    ui.saveState = W.Text(card, "small", "inkMuted", "RIGHT")
    ui.saveState:SetPoint("RIGHT", ui.save, "LEFT", -10, 0)
    function ui.fillSave()
        local ev = curEvent()
        local d = ev and draftOf(ev)
        local on = ev ~= nil and (ev.reserves or 0) > 0 and not R.Locked(ev, st.at)
        ui.save:SetShown(on)
        ui.saveState:SetShown(on)
        if not on then return end
        ui.save:SetDisabled(not d.dirty)
        if d.dirty then ui.saveState:SetText(Theme.Hex("goldBright", L["Not saved yet: click Save my reserves."])) end
        ui.mineText:SetText(myReservesText(ev))
    end
    -- Lock (organiser or officer): when the raid starts (the first boss pull locks too).
    ui.lock = W.Button(card, L["Lock reserves"], "ghost", function()
        local ev = curEvent()
        if not ev then return end
        local ok, err = R.SetLock(ev.key, not R.Locked(ev))
        if not ok and err then ns.Print(L[err]) end
        fill()
    end)
    ui.lock:SetSize(140, 24)
    ui.lock.tooltip = L["Nobody can change their reserves while locked. The first boss pull locks them too."]
    ui.saveDefault = W.Button(card, L["Save HR as default"], "ghost", function(self)
        local ev = curEvent()
        if not (ev and ev.instance) then return end
        if lootDirty(ev) then ns.Print(L["Save the loot rules first."]); return end
        local ok, err = R.SetDefaultHr(ev.instance, ev.hr)
        if ok then self:Confirm() elseif err then ns.Print(L[err]) end
    end)
    ui.saveDefault:SetSize(150, 24)
    ui.saveDefault.tooltip = L["Officers: this event's hard reserves become the default for this instance. New events for it start with them."]
    -- Organiser: soft reserves 0..3 (SR+ later), on the bottom row, left.
    ui.org = CreateFrame("Frame", nil, card)
    ui.org:SetPoint("BOTTOMLEFT", 12, 10 + 24 + 8)
    ui.org:SetSize(330, 24)
    -- Reserves made on a website, for players without the add-on (D140).
    ui.import = W.Button(card, L["Import a list"], "ghost", function() ui.openImport() end)
    ui.import:SetSize(120, 24)
    ui.import:SetPoint("BOTTOMLEFT", ui.org, "TOPLEFT", 0, 8)
    ui.import.tooltip = L["Pick-up players reserve on a website (softres.it). Paste its list here: their reserves count like the others."]
    ui.importHint = W.Text(card, "small", "inkMuted")
    ui.importHint:SetPoint("LEFT", ui.import, "RIGHT", 10, 0)
    ui.importHint:SetPoint("RIGHT", card, "RIGHT", -12, 0)
    ui.importHint:SetJustifyH("LEFT")
    ui.importHint:SetWordWrap(false)
    local lab = W.Text(ui.org, "label", "inkMuted")
    lab:SetPoint("LEFT")
    lab:SetText(L["SOFT RESERVES"])
    ui.srBtns = {}
    local prev = lab
    for n = 0, 3 do
        local b = W.Button(ui.org, n == 0 and L["Off"] or tostring(n), "ghost", function()
            local ev = curEvent()
            if ev and ns.Events.CanEdit(ev) then
                local d = lootDraft(ev)
                d.sr, d.dirty = n, true
                fill()
            end
        end)
        b:SetSize(n == 0 and 40 or 28, 22)
        b:SetPoint("LEFT", prev, "RIGHT", 6, 0)
        ui.srBtns[n] = b
        prev = b
    end
    local plus = W.Button(ui.org, L["SR+ (later)"], "ghost")
    plus:SetSize(90, 22)
    plus:SetPoint("LEFT", prev, "RIGHT", 10, 0)
    plus:SetDisabled(true)
    plus.tooltip = L["SR+: a bonus on your next roll for each lost roll. Not ready yet: the rules are still being decided."]
    -- Save loot rules: soft reserves and hard reserves go out together (no click saves alone).
    ui.saveLoot = W.Button(card, L["Save loot rules"], "primary", function(self)
        local ev = curEvent()
        if not (ev and lootDirty(ev)) then return end
        local ok, err = saveLoot(ev)
        if ok then
            self:Confirm()
            ui.lootState:SetText(Theme.Hex("success", L["Saved: sent to the guild."]))
        else
            ui.lootState:SetText(Theme.Hex("danger", L[err or "Could not save: try again."]))
        end
        fill()
    end)
    ui.saveLoot:SetSize(150, 24)
    ui.saveLoot:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 12, 10)
    ui.saveLoot.tooltip = L["Sends the soft reserve count and the hard reserves (HR) of this event to the guild."]
    ui.lootState = W.Text(card, "small", "inkMuted")
    ui.lootState:SetPoint("LEFT", plus, "RIGHT", 12, 0)
    ui.lootState:SetPoint("RIGHT", card, "RIGHT", -12, 0)
    ui.lootState:SetJustifyH("LEFT")
    function ui.fillLoot()
        local ev = curEvent()
        if not (ev and ns.Events.CanEdit(ev)) then return end
        local d = lootDraft(ev)
        for n, b in pairs(ui.srBtns) do b:SetBorderColor(d.sr == n and "gold" or "line") end
        ui.saveLoot:SetDisabled(not d.dirty)
        ui.saveDefault:SetDisabled(d.dirty)
        if d.dirty then
            ui.lootState:SetText(Theme.Hex("goldBright", L["Not saved yet: click Save loot rules."]))
        elseif not ev.mine then
            ui.lootState:SetText(Theme.Hex("muted", L["Officer: you change the organiser's loot rules."]))
        else
            ui.lootState:SetText("")
        end
    end

    -- Other items: any link (mats, recipes not in the table), in a small card.
    ui.other = W.Input(right, L["Other item: shift-click it or type its id"])
    ui.other:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 6, -16)
    ui.other:SetWidth(300)
    local function otherDo(what)
        return function()
            local id = parseItem(ui.other:GetText())
            local ev = curEvent()
            if not (id and ev) then return end
            local ok, err
            if what == "hr" then ok, err = memberCtx().toggleHr(id) else ok, err = memberCtx().setSpec(id, what) end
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
    W.InCard(ui.other, 6, ui.otherHr, ui.otherMs, ui.otherOs)     -- showing ui.other shows its card
    ui.only = W.Button(right, "", "ghost", function()
        st.only = not st.only
        ui.list.offset = 0
        fill()
    end)
    ui.only:SetSize(130, 24)
    ui.only:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", 0, -16)
    -- The item box gives way in a small window: MS, OS and HR stay clear of Reserved only.
    local function fit() ui.other:SetWidth(math.max(110, math.min(300, (right:GetWidth() or 0) - 296))) end
    right:HookScript("OnSizeChanged", fit)
    fit()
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
    ui.title:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -60)
    ui.sub = W.Text(right, "small", "inkMuted")
    ui.sub:SetPoint("LEFT", ui.title, "RIGHT", 10, 0)
    local credit = W.Text(right, "small", "muted", "RIGHT")
    credit:SetPoint("LEFT", ui.sub, "RIGHT", 12, 0)
    credit:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    credit:SetWordWrap(false)
    credit:SetText(string.format(L["Loot data: %s (GPL)"], ns.Loot.Source()))
    local listCard = W.Card(right)          -- the list sits in a card (docs/UI.md 5)
    ui.list = makeList(listCard, memberCtx)
    listCard:SetPoint("TOPLEFT", ui.title, "BOTTOMLEFT", 0, -8)
    listCard:SetPoint("BOTTOMRIGHT")
    ui.list:SetPoint("TOPLEFT", 8, -8)
    ui.list:SetPoint("BOTTOMRIGHT", -8, 8)

    -- "Import a list" takes the place of the page until Back.
    function ui.closeImport()
        ui.importView:Hide()
        col:Show()
        right:Show()
    end
    ui.importView = ns.LootImport.Build(page, function() ui.closeImport(); fill() end)
    function ui.openImport()
        local ev = curEvent()
        if not ev then return end
        col:Hide()
        right:Hide()
        if ns.Window.LinkPage then ns.Window.LinkPage(col, nil) end
        ui.importView:Open(ev.key, st.at)
    end
end

-- Leaving the page with reserves left (Kawa 2026-12-14): a gentle card, never a block.
local function leave()
    local ev = curEvent()
    local importing = ui.importView and ui.importView:IsShown()
    if importing then ui.closeImport() end
    if importing and ui.importView:Dirty() and ns.Toast then
        local key, at = ui.importView:Dirty(), st.at
        ns.Toast.Show(L["List not saved"], L["You pasted a list of reserves but did not click Save the list. Click to go back."],
            function() ns.Window.Show("character", "loot", { event = key, at = at, import = true }) end)
        return
    end
    if lootDirty(ev) and ns.Toast then
        ns.Toast.Show(L["Loot rules not saved"], L["You changed hard reserves or soft reserves but did not click Save loot rules. Click to go back."],
            function() ns.Window.Show("character", "loot", { event = ev.key }) end)
        return
    end
    if ev and st.rd and st.rd.dirty and ns.Toast then
        ns.Toast.Show(L["Reserves not saved"], L["You picked items but did not click Save my reserves. Click to go back."],
            function() ns.Window.Show("character", "loot", { event = ev.key }) end)
        return
    end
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
    if ui.importView and ui.importView:IsShown() then
        if not args then ui.importView:Fill() return end        -- a redraw while importing
        ui.closeImport()
    end
    if args and args.event then
        st.event, st.pickedByHand, st.at = args.event, false, args.at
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
    if args and args.import then ui.openImport() end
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

local function guestDraft(e)
    if pst.d and pst.d.id == e.k then return pst.d end
    local a = ns.Guests.MyAnswer(e.k)
    local list, os = {}, {}
    for _, id in ipairs(a and a.sr or {}) do list[#list + 1] = id end
    for _, id in ipairs(a and a.so or {}) do os[id] = true end
    pst.d = { id = e.k, list = list, os = os, dirty = false }
    return pst.d
end

local function guestCtx()
    local e = guestEvent()
    return {
        spec = function(id)
            if not e then return nil end
            local d = guestDraft(e)
            for _, x in ipairs(d.list) do if x == id then return d.os[id] and "os" or "ms" end end
            return nil
        end,
        setSpec = function(id, spec)
            if not e then return false end
            if e.lk then return false, "Reserves are locked: the raid has started." end
            local ok, err = pickInto(guestDraft(e), id, spec, e.sr)
            if ok and pf and pf.fillSave then pf.fillSave() end
            return ok, err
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
    local n = #guestDraft(e).list
    pf.head:SetText(e.t)
    pf.rules:SetText(string.format(L["%d soft reserve(s) each"], e.sr or 0) .. "  -  "
        .. Theme.Hex("success", string.format(L["you: %d / %d"], n, e.sr or 0))
        .. ((not a or a.s == "no") and ("\n" .. Theme.Hex("danger", L["Sign up first (Yes or Maybe)."])) or ""))
    local extra = {}
    for _, id in ipairs(e.hr or {}) do extra[#extra + 1] = id end
    for _, id in ipairs(a and a.sr or {}) do extra[#extra + 1] = id end
    pf.list:SetItems(rowsFor(e.ins, guestCtx(), false, extra))
    pf.fillSave()
end

function Picker.Open(key)
    if pst.key ~= key then pst.d = nil end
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
        pf.list:SetPoint("BOTTOMRIGHT", -14, 52)
        pf.save = W.Button(pf, L["Save my reserves"], "primary", function(self)
            local e = guestEvent()
            if not e then return end
            local d = guestDraft(e)
            local ok, err = ns.Guests.Reserve(e.k, d.list, d.os)
            if ok then
                pst.d = nil
                self:Confirm()
                pf.state:SetText(Theme.Hex("success", L["Saved: sent to the guild."]))
            else
                pf.state:SetText(Theme.Hex("danger", L[err or "Could not save: try again."]))
            end
            pfill()
        end)
        pf.save:SetSize(160, 28)
        pf.save:SetPoint("BOTTOMRIGHT", -14, 14)
        pf.state = W.Text(pf, "small", "inkMuted", "RIGHT")
        pf.state:SetPoint("RIGHT", pf.save, "LEFT", -10, 0)
        pf.state:SetPoint("LEFT", 14, 0)
        function pf.fillSave()
            local e = guestEvent()
            local d = e and guestDraft(e)
            pf.save:SetDisabled(not (d and d.dirty))
            if d and d.dirty then pf.state:SetText(Theme.Hex("goldBright", L["Not saved yet: click Save my reserves."])) end
        end
    end
    pf:Show()
    pfill()
end

ns.Bus.On("Guests.Changed", function() if pf and pf:IsShown() then pfill() end end)
ns.Bus.On("GET_ITEM_INFO_RECEIVED", function() if pf and pf:IsShown() then ns.Coalesce("loot.picker", 0.3, pfill) end end)
