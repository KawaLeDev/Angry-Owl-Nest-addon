----------------------------------------------------------------------
-- Angry Owl Nest - PvE > Loot & reserves (D78)
--
-- Two entries (D142): "Coming events" (by raid, then by date) and "Loot
-- tables" (every raid and dungeon, to read). The loot by boss comes from
-- AtlasLoot Classic Forever (Modules/Loot.lua): game icon, item link (hover =
-- the game's tooltip, shift-click = link in chat), who reserved it.
-- With an event picked (the list, or "Loot & reserves" in Calendar):
--   members    MS / OS on an item = reserve it main spec / off spec
--   organiser  "Loot rules": soft reserves Off / 1 / 2 / 3, HR per item,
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
-- mode: "events" / "tables"; event, at: the picked one (at = a later week); inst: the
-- picked loot table; side: "mine" / "rules"; rd, ld: drafts; choosing: a table for an event
local st = { mode = "events", inst = nil, event = nil, at = nil, only = false, rd = {} }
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
        row.name:SetPoint("RIGHT", -8, 0)
        row.name:SetJustifyH("LEFT")
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", 40, 3)
        row.sub:SetPoint("RIGHT", -8, 0)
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
        row.ms:SetSize(36, 22)
        row.ms:SetPoint("RIGHT", -46, 0)
        row.ms.tooltip = L["Reserve it for your main spec. Click again to take it back."]
        row.os = W.Button(row, "OS", "ghost", act("os"))
        row.os:SetSize(36, 22)
        row.os:SetPoint("RIGHT", -6, 0)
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
            local extra = { Theme.Hex("muted", L["Shift-click: link in chat"]) }
            if self.who then table.insert(extra, 1, self.who) end        -- cut on a narrow row
            itemTooltip(self, self.item.id, extra)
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
        row.who = nil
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
                row.who = sub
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
        -- The texts take the room the buttons leave (never MS / OS and HR together).
        local room = canRes and -88 or canHr and -56 or -8
        row.name:SetPoint("RIGHT", room, 0)
        row.sub:SetPoint("RIGHT", room, 0)
        row.hr:SetBorderColor(hard and "gold" or "line")
    end)
    return list
end
ns.LootList = { Make = makeList, Rows = rowsFor, ItemInfo = itemInfo, ParseItem = parseItem }

----------------------------------------------------------------------
-- The page (D142, Kawa 2026-12-24): column 1 = Coming events / Loot tables.
-- Coming events: column 2 lists them by raid, then by date; a click opens
-- that event's card (pick, Save) with its loot under it. Loot tables: column 2
-- lists the raids and dungeons, the loot is there to read only.
----------------------------------------------------------------------
local WITH_LOOT = { raid = true, dungeon = true }

-- What the list says of one event: a short word and its colour.
local EV_STATE = {
    none = { "no reserves", "muted" }, hard = { "hard reserves", "muted" }, no = { "not coming", "muted" },
    locked = { "locked", "danger" }, done = { "all picked", "success" }, pick = { "%d to pick", "goldBright" },
    dirty = { "not saved yet", "goldBright" },
}

-- The event picked in the list, also while the loot tables are on screen.
local function pickedEvent()
    local ev = st.event and ns.Events.Get(st.event)
    if ev and ev.cancelled then ev = nil end
    return ev
end

-- The event on screen.
local function curEvent()
    if st.mode ~= "events" then return nil end
    return pickedEvent()
end

-- My picks wait for "Save my reserves" (Kawa 2026-12-17: nothing saves on a
-- click any more). One draft per event week, kept while I look at another
-- event; a draft nobody touched follows the saved reserves.
local function draftOf(ev, at)
    if at == ev.at then at = nil end
    local id = ev.key .. "@" .. tostring(at)
    local d = st.rd[id]
    if d and d.dirty then return d end
    d = { id = id, key = ev.key, at = at, list = {}, os = {}, dirty = false }
    for _, x in ipairs(R.Mine(ev.key, at)) do d.list[#d.list + 1] = x end
    for x in pairs(R.MineOs(ev.key, at)) do d.os[x] = true end
    st.rd[id] = d
    return d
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
    d = { hr = hr, sr = ev.reserves or 0, inst = ev.instance, dirty = false }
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
    local ok, err = ns.Events.Edit(ev.key, { instance = d.inst, reserves = d.sr, hr = d.hr })
    if ok then st.ld[ev.key] = nil end
    return ok, err
end
ns.LootList.SaveLoot = saveLoot             -- tests

-- The side of the event card on screen: "mine" (my reserves) or "rules" (the
-- organiser and the officers). One job at a time, so the card stays small.
local function sideOf(ev)
    if not ns.Events.CanEdit(ev) then return "mine" end
    return st.side or ((ev.reserves or 0) > 0 and "mine" or "rules")
end

-- The loot table on screen: the event's own, or the one picked in Loot tables.
local function shownInst()
    if st.mode ~= "events" then return st.inst end
    local ev = curEvent()
    return ev and (ns.Events.CanEdit(ev) and lootDraft(ev).inst or ev.instance) or nil
end

local function memberCtx()
    local ev = curEvent()
    local editor = ev ~= nil and ns.Events.CanEdit(ev)
    local rules = ev ~= nil and sideOf(ev) == "rules"
    return {
        spec = function(id)
            if not ev then return nil end
            local d = draftOf(ev, st.at)
            for _, x in ipairs(d.list) do
                if x == id then return d.os[id] and "os" or "ms" end
            end
            return nil
        end,
        setSpec = function(id, spec)
            if not ev then return false end
            if R.Locked(ev, st.at) then return false, "Reserves are locked: the raid has started." end
            if R.IsHard(ev, id) then return false, "This item is hard reserved." end
            local ok, err = pickInto(draftOf(ev, st.at), id, spec, ev.reserves)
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
        canReserve = function() return ev ~= nil and not rules and (ev.reserves or 0) > 0 and not R.Locked(ev, st.at) end,
        -- Officers may hard reserve while the raid runs (reserves locked): "inside a raid".
        canHr = function() return rules end,
        toggleHr = function(id)
            if not (ev and editor) then return false end
            local d = lootDraft(ev)
            local hr, found = {}, false
            for _, x in ipairs(d.hr) do if x == id then found = true else hr[#hr + 1] = x end end
            if not found then
                if #hr >= ns.Events.HR_MAX then return false, "Too many hard reserves." end
                hr[#hr + 1] = id
            end
            d.hr, d.dirty, st.lootSaid = hr, true, nil
            if ui.fillLoot then ui.fillLoot() end
            return true
        end,
    }
end

----------------------------------------------------------------------
-- Column 2: the coming events, or the instances
----------------------------------------------------------------------
local function eventState(ev, at)
    local max = ev.reserves or 0
    if draftOf(ev, at).dirty or (not at and lootDirty(ev)) then return "dirty" end
    if max == 0 then return #ev.hr > 0 and "hard" or "none" end
    if (ns.Events.Week(ev.key, at) or ev).myAnswer == "no" then return "no" end
    local left = max - #draftOf(ev, at).list
    if left <= 0 then return "done" end
    if R.Locked(ev, at) then return "locked" end
    return "pick", left
end

-- { header } and { ev, at } rows: raids by name, then dungeons, then the rest;
-- by date inside each. A weekly event with reserves shows this week and the next.
local function eventRows()
    local groups, order = {}, {}
    local function add(ev, at)
        local inst = ev.instance and ns.Loot.Get(ev.instance)
        local name = inst and inst.n or L["Other events"]
        local g = groups[name]
        if not g then
            g = { name = name, inst = inst, rank = inst and (inst.r and 1 or 2) or 3 }
            groups[name] = g
            order[#order + 1] = g
        end
        g[#g + 1] = { ev = ev, at = at, when = at or ev.at }
    end
    for _, ev in ipairs(ns.Events.Shown()) do
        if not ev.cancelled and (WITH_LOOT[ev.kind] or R.On(ev) or (ev.kind == "farm" and ns.Events.CanEdit(ev))) then
            local nxt = ev.at + ns.Events.WEEK
            add(ev)
            if ev.weekly and R.On(ev) then add(ev, nxt) end
            -- A later week opened from the Calendar.
            if ev.key == st.event and st.at and st.at > ev.at and not (R.On(ev) and st.at == nxt) then add(ev, st.at) end
        end
    end
    table.sort(order, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.name < b.name
    end)
    local out = {}
    for _, g in ipairs(order) do
        out[#out + 1] = { header = true, text = g.name, inst = g.inst }
        table.sort(g, function(a, b)
            if a.when ~= b.when then return a.when < b.when end
            return a.ev.key < b.ev.key
        end)
        for _, x in ipairs(g) do out[#out + 1] = x end
    end
    return out
end
ns.LootList.EventRows = eventRows           -- tests

-- The event that opens by itself: the one running, else the next with reserves, else the next.
local function firstEvent()
    local run = R.Running()
    if run then return run.key end
    local first, any
    for _, x in ipairs(eventRows()) do
        if x.ev and (not any or x.when < any.when) then any = x end
        if x.ev and (x.ev.reserves or 0) > 0 and (not first or x.when < first.when) then first = x end
    end
    first = first or any
    return first and first.ev.key or nil
end

local function dayText(t)
    local now = ns.Util.Now()
    if t <= now then return L["Running now"] end
    local d = ns.Util.DayStart(t)
    if d == ns.Util.DayStart(now) then return L["Today"] end
    if d == ns.Util.DayStart(now + 86400) then return L["Tomorrow"] end
    return ns.Util.Day(t, true)
end

-- The instances, in gold-labelled groups like the Guild menu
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

local function isPicked(it)
    if it.header then return false end
    if it.ev then return it.ev.key == st.event and it.at == st.at end
    return it.k == shownInst()
end

-- The gold thread: page column -> column 1 (IconColumn does it) -> the picked
-- row, while it is in view -> its card.
local function linkRows()
    if not ui.thread2 then return end
    local list = ui.events:IsShown() and ui.events or ui.instances
    local picked
    for _, row in ipairs(list.rows or {}) do
        if row:IsShown() and row.item and isPicked(row.item) then picked = row.btn end
    end
    local mode
    for _, b in ipairs(ui.modes.buttons) do if b.key == st.mode then mode = b end end
    ui.thread2:Link(mode, picked)
    ui.thread3:Link(picked, st.mode == "events" and ui.card or ui.listCard)
end

----------------------------------------------------------------------
-- Filling
----------------------------------------------------------------------
-- My reserves for the event, one line each, the free ones too.
local function myReservesText(ev)
    local d = draftOf(ev, st.at)
    local lines = {}
    for i = 1, ev.reserves or 0 do
        local id = d.list[i]
        if id then
            local name, icon = itemInfo(id)
            lines[i] = "|T" .. tostring(icon) .. ":16:16|t " .. W.ItemLink(id, name)
                .. (d.os[id] and Theme.Hex("muted", " (OS)") or "")
        else
            lines[i] = Theme.Hex("muted", R.Locked(ev, st.at) and L["Nothing reserved"] or L["Free: click MS or OS on an item below"])
        end
    end
    return table.concat(lines, "\n")
end

-- "1 of 2 picked, 1 left" + hard reserves + the lock.
local function statusText(ev)
    local max = ev.reserves or 0
    local out = Theme.Hex("muted", L["No soft reserve"])
    if max > 0 then
        local n = #draftOf(ev, st.at).list
        out = n >= max and Theme.Hex("success", string.format(L["%d of %d picked"], n, max))
            or Theme.Hex("goldBright", string.format(L["%d of %d picked, %d left"], n, max, max - n))
        if R.Locked(ev, st.at) then out = LOCK_ICON .. Theme.Hex("danger", L["Locked"]) .. "  " .. out end
    end
    if #ev.hr > 0 then out = out .. Theme.Hex("muted", "  -  " .. string.format(L["%d hard reserved"], #ev.hr)) end
    return out
end

local CARD_TOP, SIDES_H, RULES_H = 82, 34, 130
local function mineH(n) return 17 * n + 13 end         -- one line per reserve, no scroll bar

local function fillCard(ev)
    local card = ui.card
    ui.calendar:SetShown(not ev)
    ui.mine:Hide()
    ui.rules:Hide()
    ui.sideMine:SetShown(ev ~= nil and ns.Events.CanEdit(ev))
    ui.sideRules:SetShown(ev ~= nil and ns.Events.CanEdit(ev))
    if not ev then
        ui.evIcon:SetTexture(I .. "INV_Misc_Note_01")
        ui.evTitle:SetText(L["NO EVENT TO COME"])
        ui.evWhen:SetText(L["Raids and dungeons posted in the Calendar show here."])
        ui.status:SetText("")
        card:SetHeight(CARD_TOP + 24)
        return CARD_TOP + 24
    end
    ui.evIcon:SetTexture((ns.CalendarIcon and ns.CalendarIcon(ev)) or (I .. "INV_Misc_Note_01"))
    ui.evTitle:SetText(ev.title)
    ui.evWhen:SetText(ns.Events.WhenServer(st.at or ev.at) .. (ev.weekly and Theme.Hex("muted", ", " .. L["weekly"]) or ""))
    ui.status:SetText(statusText(ev))
    local editor, side = ns.Events.CanEdit(ev), sideOf(ev)
    local top = CARD_TOP + (editor and SIDES_H or 0)
    ui.sideMine:SetBorderColor(side == "mine" and "gold" or "line")
    ui.sideRules:SetBorderColor(side == "rules" and "gold" or "line")
    local h = top
    if side == "rules" then
        ui.rules:SetPoint("TOPLEFT", 12, -top)
        ui.rules:Show()
        h = top + RULES_H
        local locked = R.Locked(ev, st.at)
        ui.lock:SetShown(R.On(ev) and not st.at)
        ui.lock.label:SetText(locked and L["Unlock reserves"] or L["Lock reserves"])
        ui.saveDefault:SetShown(R.CanEditDefaults() and ev.instance ~= nil)
        ui.pickTable:SetShown(ev.instance == nil)
        ui.pickTable.label:SetText(st.choosing and L["Pick it on the left"] or L["Pick the loot table"])
        ui.fillLoot()
    elseif (ev.reserves or 0) > 0 then
        ui.mine:SetPoint("TOPLEFT", 12, -top)
        ui.mine:Show()
        ui.mineBox:SetHeight(mineH(ev.reserves))
        h = top + mineH(ev.reserves) + 42
    end
    card:SetHeight(h)
    ui.fillSave()
    return h
end

local function columnHeight()
    local h = math.max(80, (ui.page:GetHeight() or 0) - 8)
    local list, step, extra = ui.instances, W.NAV_H + W.NAV_GAP, 20
    if ui.events:IsShown() then list, step, extra = ui.events, ui.EV_STEP, 40 end
    ui.col:SetHeight(math.min(h, math.max(1, #list.items) * step + extra))
end

local function fill()
    if not ui.list then return end
    if not st.inst then st.inst = ns.Loot.Current() or (ns.Loot.Instances()[1] or {}).k end
    local events = st.mode == "events"
    local ev = curEvent()
    if ev and st.at and (not ev.weekly or st.at <= ev.at) then st.at = nil end
    if not ev or ev.instance or sideOf(ev) ~= "rules" then st.choosing = nil end
    ui.modes:Fill({
        { key = "events", name = L["Coming events"], icon = I .. "INV_Misc_Note_01", tip = L["Your raids and dungeons to come: pick your reserves."] },
        { key = "tables", name = L["Loot tables"], icon = I .. "INV_Misc_Bag_10", tip = L["What every raid and dungeon can drop."] },
    }, st.mode)
    -- Column 2.
    local showEvents = events and not st.choosing
    ui.events:SetShown(showEvents)
    ui.server:SetShown(showEvents)
    ui.instances:SetShown(not showEvents)
    local rows = showEvents and eventRows() or {}
    if showEvents then ui.events.items = rows else ui.instances.items = instanceRows() end
    ui.col:SetShown(not showEvents or #rows > 0)
    columnHeight()
    if showEvents then ui.events:Refresh() else ui.instances:Refresh() end
    ui.right:SetPoint("TOPLEFT", ui.col:IsShown() and ui.col or ui.modes, "TOPRIGHT", W.COL_GAP, 0)
    -- The event card, the Other item box, then the loot.
    ui.card:SetShown(events)
    local y = events and fillCard(ev) + 10 or 0
    local ctx = memberCtx()
    local other = ctx.canReserve() or ctx.canHr()
    ui.other:SetShown(other)
    if other then
        ui.other:SetPoint("TOPLEFT", ui.right, "TOPLEFT", 6, -(y + 6))   -- its parent is its small card
        ui.otherMs:SetShown(ctx.canReserve())
        ui.otherOs:SetShown(ctx.canReserve())
        ui.otherHr:SetShown(ctx.canHr())
        y = y + 46
    end
    local instKey = shownInst()
    local inst = ns.Loot.Get(instKey)
    local loot = not events or ev ~= nil
    ui.title:SetShown(loot)
    ui.sub:SetShown(loot)
    ui.listCard:SetShown(loot)
    ui.credit:SetShown(not events)
    ui.only:SetShown(events and ev ~= nil)
    if loot then
        ui.title:SetPoint("TOPLEFT", 0, -(y + 4))
        ui.listCard:SetPoint("TOPLEFT", 0, -(y + 30))
        ui.title:SetText(inst and inst.n or L["No loot table picked"])
        ui.sub:SetText(not events and inst and (inst.r and string.format(L["Raid, %d players"], inst.s) or L["Dungeon, 5 players"]) or "")
        -- Reserved items outside the loot table (mats...) on top.
        local extra = {}
        if ev then
            for _, id in ipairs(ev.hr) do extra[#extra + 1] = id end
            for _, id in ipairs(lootDraft(ev).hr) do extra[#extra + 1] = id end
            for _, id in ipairs(draftOf(ev, st.at).list) do extra[#extra + 1] = id end
            for id in pairs(R.Of(ev.key).byItem) do extra[#extra + 1] = id end
            table.sort(extra)
        end
        ui.list:SetItems(rowsFor(instKey, ctx, events and st.only, extra))
    end
    ui.only:SetBorderColor(st.only and "gold" or "line")
    ui.only.label:SetText(W.Tick(st.only, L["Reserved only"]))
    linkRows()
end

-- A click on an event of the list.
local function openEvent(key, at)
    if st.event ~= key or st.at ~= at then
        st.side, st.lootSaid = nil, nil
        ui.list.offset = 0
        ui.saveState:SetText("")
    end
    st.event, st.at, st.choosing = key, at, nil
    fill()
end

----------------------------------------------------------------------
-- Building
----------------------------------------------------------------------
local function buildColumns(page)
    ui.modes = W.IconColumn(page, function(key)
        st.mode, st.side, st.choosing = key, nil, nil
        ui.list.offset = 0
        if key == "events" and not pickedEvent() then st.event, st.at = firstEvent(), nil end
        fill()
    end)
    ui.modes:SetPoint("TOPLEFT", 0, 0)
    ui.modes:SetPoint("BOTTOMLEFT", 0, 8)

    local col = W.Panel(page, "surfaceSunken")
    col:SetPoint("TOPLEFT", ui.modes, "TOPRIGHT", W.COL_GAP, 0)
    col:SetWidth(W.ICON_COLUMN_W)
    ui.col = col

    -- The coming events: a raid's name, then a button per date.
    ui.EV_STEP = 46
    ui.server = W.Text(col, "small", "inkMuted")
    ui.server:SetPoint("TOPLEFT", 14, -10)
    ui.server:SetText(L["Hours are server time."])
    ui.events = W.List(col, ui.EV_STEP, function(row)
        row.btn = W.Button(row, "", "nav", function(self)
            local it = self:GetParent().item
            if it and it.ev then openEvent(it.ev.key, it.at) end
        end)
        local b = row.btn
        b:SetPoint("TOPLEFT", 0, 0)
        b:SetSize(W.NAV_W, ui.EV_STEP - 8)
        b.label:ClearAllPoints()
        b.label:SetPoint("TOPLEFT", 10, -5)
        b.label:SetPoint("RIGHT", -6, 0)
        b.label:SetJustifyH("LEFT")
        b.sub = W.Text(b, "small", "inkMuted")
        b.sub:SetPoint("BOTTOMLEFT", 10, 5)
        b.sub:SetPoint("RIGHT", -4, 0)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(18, 18)
        row.icon:SetPoint("BOTTOMLEFT", 2, 10)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.head = W.Text(row, "label", "gold")
        row.head:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.head:SetPoint("RIGHT", 0, 0)
    end, function(row, it)
        row.head:SetShown(it.header == true)
        row.icon:SetShown(it.header == true)
        row.btn:SetShown(not it.header)
        if it.header then
            row.head:SetText(it.text:upper())
            row.icon:SetTexture(it.inst and instIcon(it.inst) or (I .. "INV_Misc_Note_01"))
            return
        end
        local state, n = eventState(it.ev, it.at)
        local say = EV_STATE[state]
        row.btn.label:SetText(dayText(it.when))
        row.btn.sub:SetText(ns.Util.Clock(it.when) .. "  " .. Theme.Hex(say[2], string.format(L[say[1]], n or 0)))
        row.btn.tooltip = it.ev.title .. "\n" .. ns.Events.WhenServer(it.when)
        row.btn:SetSelected(isPicked(it))
    end)
    ui.events:SetPoint("TOPLEFT", 10, -28)
    ui.events:SetPoint("BOTTOMRIGHT", -4, 4)

    -- The instances (grouped, scrolls).
    ui.instances = W.List(col, W.NAV_H + W.NAV_GAP, function(row)
        row.btn = W.Button(row, "", "nav", function(self)
            local it = self:GetParent().item
            if not it or it.header then return end
            local ev = curEvent()
            if ev and st.choosing then           -- the loot table of an event that has none
                local d = lootDraft(ev)
                d.inst, d.dirty, st.choosing, st.lootSaid = it.k, true, nil, nil
            else
                st.inst = it.k
            end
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
        row.btn:SetSelected(isPicked(it))
    end)
    ui.instances:SetPoint("TOPLEFT", 10, -10)
    ui.instances:SetPoint("BOTTOMRIGHT", -4, 10)
    ui.thread2, ui.thread3 = W.GoldThread(page), W.GoldThread(page)
    for _, list in ipairs({ ui.events, ui.instances }) do
        local refresh = list.Refresh
        function list:Refresh(...)
            refresh(self, ...)
            if ui.list then linkRows() end
        end
    end
end

-- The card of the picked event: what and when, my picks and Save; the organiser
-- and the officers switch it to the loot rules.
local function buildCard(right)
    local card = W.Card(right)
    card:SetPoint("TOPLEFT")
    card:SetPoint("RIGHT")
    card:SetHeight(CARD_TOP + SIDES_H + RULES_H)
    ui.card = card
    ui.evIcon = card:CreateTexture(nil, "ARTWORK")
    ui.evIcon:SetSize(36, 36)
    ui.evIcon:SetPoint("TOPLEFT", 12, -12)
    ui.evIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ui.evTitle = W.Text(card, "heading", "gold")
    ui.evTitle:SetPoint("TOPLEFT", ui.evIcon, "TOPRIGHT", 10, -2)
    ui.evTitle:SetPoint("RIGHT", -12, 0)
    ui.evWhen = W.Text(card, "small", "inkMuted")
    ui.evWhen:SetPoint("TOPLEFT", ui.evTitle, "BOTTOMLEFT", 0, -5)
    ui.evWhen:SetPoint("RIGHT", -12, 0)
    ui.status = W.Text(card, "body", "ink")
    ui.status:SetPoint("TOPLEFT", 12, -58)
    ui.status:SetPoint("RIGHT", -12, 0)
    ui.calendar = W.Button(card, L["Open the Calendar"], "ghost", function() ns.Window.Show("guild", "calendar") end)
    ui.calendar:SetSize(150, 24)
    ui.calendar:SetPoint("TOPLEFT", 12, -(CARD_TOP - 12))
    local function side(key, text, tip)
        local b = W.Button(card, text, "ghost", function() st.side, st.choosing = key, nil; fill() end)
        b:SetSize(120, 24)
        b.tooltip = tip
        return b
    end
    ui.sideMine = side("mine", L["My reserves"], L["Pick the items you want."])
    ui.sideMine:SetPoint("TOPLEFT", 12, -CARD_TOP)
    ui.sideRules = side("rules", L["Loot rules"],
        L["Organiser and officers: soft reserves per player, hard reserves (HR), lock, import a list."])
    ui.sideRules:SetPoint("LEFT", ui.sideMine, "RIGHT", 8, 0)

    -- My reserves. Save (Kawa 2026-12-17): MS / OS clicks only pick.
    local mine = CreateFrame("Frame", nil, card)
    mine:SetPoint("RIGHT", -12, 0)
    mine:SetHeight(mineH(3) + 32)
    ui.mine = mine
    ui.mineBox = W.ScrollText(mine, "body")
    ui.mineBox:SetPoint("TOPLEFT")
    ui.mineBox:SetPoint("RIGHT")
    ui.mineBox:SetHeight(mineH(3))
    ui.mineBox:EnableLinks()
    ui.save = W.Button(mine, L["Save my reserves"], "primary", function(self)
        local ev = curEvent()
        if not ev then return end
        local d = draftOf(ev, st.at)
        local ok, err = R.Set(ev.key, d.list, nil, d.os, st.at)
        if ok then
            st.rd[d.id] = nil
            self:Confirm()
            ui.saveState:SetText(Theme.Hex("success", L["Saved."]))
        else
            ui.saveState:SetText(Theme.Hex("danger", L[err or "Could not save: try again."]))
        end
        fill()
    end)
    ui.save:SetSize(160, 26)
    ui.save:SetPoint("TOPRIGHT", ui.mineBox, "BOTTOMRIGHT", 0, -6)
    ui.save.tooltip = L["Sends your reserves to the guild."]
    ui.saveState = W.Text(mine, "small", "inkMuted")
    ui.saveState:SetPoint("RIGHT", ui.save, "LEFT", -8, 0)
    ui.saveState:SetPoint("LEFT")
    function ui.fillSave()
        local ev = curEvent()
        if not ev then return end
        local d = draftOf(ev, st.at)
        local open = (ev.reserves or 0) > 0 and not R.Locked(ev, st.at)
        ui.save:SetShown(open)
        ui.save:SetDisabled(not d.dirty)
        if d.dirty then ui.saveState:SetText(Theme.Hex("goldBright", L["Not saved yet"])) end
        ui.mineBox:SetText(myReservesText(ev))
        ui.status:SetText(statusText(ev))
        if ui.events:IsShown() then ui.events:Refresh() end
    end

    -- Loot rules (organiser or officer).
    local rules = CreateFrame("Frame", nil, card)
    rules:SetPoint("RIGHT", -12, 0)
    rules:SetHeight(RULES_H - 10)
    ui.rules = rules
    local lab = W.Text(rules, "label", "inkMuted")
    lab:SetPoint("TOPLEFT")
    lab:SetText(L["SOFT RESERVES PER PLAYER"])
    ui.srBtns = {}
    local prev
    for n = 0, 3 do
        local b = W.Button(rules, n == 0 and L["Off"] or tostring(n), "ghost", function()
            local ev = curEvent()
            if ev and ns.Events.CanEdit(ev) then
                local d = lootDraft(ev)
                d.sr, d.dirty, st.lootSaid = n, true, nil
                fill()
            end
        end)
        b:SetSize(n == 0 and 40 or 28, 22)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("TOPLEFT", 0, -16) end
        ui.srBtns[n] = b
        prev = b
    end
    local plus = W.Button(rules, L["SR+ (later)"], "ghost")
    plus:SetSize(90, 22)
    plus:SetPoint("LEFT", prev, "RIGHT", 10, 0)
    plus:SetDisabled(true)
    plus.tooltip = L["SR+: a bonus on your next roll for each lost roll. Not ready yet: the rules are still being decided."]
    -- Reserves made on a website, for players without the add-on (D140).
    ui.import = W.Button(rules, L["Import a list"], "ghost", function() ui.openImport() end)
    ui.import:SetSize(120, 24)
    ui.import:SetPoint("TOPLEFT", 0, -46)
    ui.import.tooltip = L["Pick-up players reserve on a website (softres.it). Paste its list here: their reserves count like the others."]
    -- Lock: when the raid starts (the first boss pull locks too).
    ui.lock = W.Button(rules, L["Lock reserves"], "ghost", function()
        local ev = curEvent()
        if not ev then return end
        local ok, err = R.SetLock(ev.key, not R.Locked(ev))
        if not ok and err then ns.Print(L[err]) end
        fill()
    end)
    ui.lock:SetSize(120, 24)
    ui.lock:SetPoint("LEFT", ui.import, "RIGHT", 8, 0)
    ui.lock.tooltip = L["Nobody can change their reserves while locked. The first boss pull locks them too."]
    -- One line above the buttons: not saved, saved, or who came from a website.
    ui.lootState = W.Text(rules, "small", "inkMuted")
    ui.lootState:SetPoint("TOPLEFT", 0, -75)
    ui.lootState:SetPoint("RIGHT")
    ui.saveDefault = W.Button(rules, L["Save HR as default"], "ghost", function(self)
        local ev = curEvent()
        if not (ev and ev.instance) then return end
        if lootDirty(ev) then ns.Print(L["Save the loot rules first."]); return end
        local ok, err = R.SetDefaultHr(ev.instance, ev.hr)
        if ok then self:Confirm() elseif err then ns.Print(L[err]) end
    end)
    ui.saveDefault:SetSize(130, 26)
    ui.saveDefault:SetPoint("TOPLEFT", 0, -93)
    ui.saveDefault.tooltip = L["Officers: this event's hard reserves become the default for this instance. New events for it start with them."]
    -- An event posted without its raid or dungeon: pick the loot table in column 2.
    ui.pickTable = W.Button(rules, L["Pick the loot table"], "ghost", function()
        st.choosing = not st.choosing or nil
        fill()
    end)
    ui.pickTable:SetSize(130, 26)
    ui.pickTable:SetPoint("TOPLEFT", 0, -93)
    ui.pickTable.tooltip = L["This event has no raid or dungeon yet: pick one, then click Save loot rules."]
    -- Save loot rules: soft reserves and hard reserves go out together (no click saves alone).
    ui.saveLoot = W.Button(rules, L["Save loot rules"], "primary", function(self)
        local ev = curEvent()
        if not (ev and lootDirty(ev)) then return end
        local ok, err = saveLoot(ev)
        if ok then
            self:Confirm()
            st.lootSaid = Theme.Hex("success", L["Saved."])
        else
            st.lootSaid = Theme.Hex("danger", L[err or "Could not save: try again."])
        end
        fill()
    end)
    ui.saveLoot:SetSize(110, 26)
    ui.saveLoot:SetPoint("TOPRIGHT", 0, -93)
    ui.saveLoot.tooltip = L["Sends the soft reserve count and the hard reserves (HR) of this event to the guild."]
    function ui.fillLoot()
        local ev = curEvent()
        if not (ev and ns.Events.CanEdit(ev)) then return end
        local d = lootDraft(ev)
        for n, b in pairs(ui.srBtns) do b:SetBorderColor(d.sr == n and "gold" or "line") end
        ui.saveLoot:SetDisabled(not d.dirty)
        ui.saveDefault:SetDisabled(d.dirty)
        local list = ns.ReserveImport.For(ev, st.at)
        ui.lootState:SetText(st.lootSaid or (d.dirty and Theme.Hex("goldBright", L["Not saved yet"]))
            or (list and Theme.Hex("success", string.format(L["%d players imported from a website."], #list.players)))
            or L["Click HR on an item to hard reserve it."])
        if ui.events:IsShown() then ui.events:Refresh() end
    end
end

local function build(page)
    ui.page = page
    st.mode = st.mode or "events"
    st.rd = st.rd or {}
    buildColumns(page)

    local right = CreateFrame("Frame", nil, page)
    ui.right = right
    right:SetPoint("TOPLEFT", ui.col, "TOPRIGHT", W.COL_GAP, 0)
    right:SetPoint("BOTTOMRIGHT", -8, 8)
    buildCard(right)

    -- Other items: any link (mats, recipes not in the table), in a small card.
    ui.other = W.Input(right, L["Other item: shift-click it or type its id"])
    ui.other:SetPoint("TOPLEFT", 6, -200)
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
    ui.otherHr:SetSize(84, 24)
    ui.otherHr:SetPoint("LEFT", ui.other, "RIGHT", 6, 0)
    W.InCard(ui.other, 6, ui.otherOs, ui.otherMs, ui.otherHr)     -- showing ui.other shows its card
    -- The item box gives way in a small window: its buttons stay in the page.
    local function fit() ui.other:SetWidth(math.max(110, math.min(300, (right:GetWidth() or 0) - 102))) end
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
    ui.title:SetPoint("TOPLEFT", 0, -240)
    ui.sub = W.Text(right, "small", "inkMuted")
    ui.sub:SetPoint("LEFT", ui.title, "RIGHT", 10, 0)
    ui.credit = W.Text(right, "small", "muted", "RIGHT")
    ui.credit:SetPoint("LEFT", ui.sub, "RIGHT", 12, 0)
    ui.credit:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    ui.credit:SetText(string.format(L["Loot data: %s (GPL)"], ns.Loot.Source()))
    local listCard = W.Card(right)          -- the list sits in a card (docs/UI.md 5)
    ui.listCard = listCard
    listCard:SetPoint("TOPLEFT", 0, -270)
    listCard:SetPoint("BOTTOMRIGHT")
    ui.only = W.Button(right, "", "ghost", function()
        st.only = not st.only
        ui.list.offset = 0
        fill()
    end)
    ui.only:SetSize(120, 24)
    ui.only:SetPoint("BOTTOMRIGHT", listCard, "TOPRIGHT", 0, 4)
    ui.list = makeList(listCard, memberCtx)
    ui.list:SetPoint("TOPLEFT", 8, -8)
    ui.list:SetPoint("BOTTOMRIGHT", -8, 8)
    page:HookScript("OnSizeChanged", function() columnHeight(); linkRows() end)

    -- "Import a list" takes the place of the page until Back.
    local function whole(on)
        for _, f in ipairs({ ui.modes, ui.col, right }) do f:SetShown(on) end
        if not on then
            ui.thread2:Link(nil, nil)
            ui.thread3:Link(nil, nil)
            if ns.Window.LinkPage then ns.Window.LinkPage(ui.modes, nil) end
        end
    end
    function ui.closeImport()
        ui.importView:Hide()
        whole(true)
    end
    ui.importView = ns.LootImport.Build(page, function() ui.closeImport(); fill() end)
    function ui.openImport()
        local ev = curEvent()
        if not ev then return end
        whole(false)
        ui.importView:Open(ev.key, st.at)
    end
end

-- The first event with picks or loot rules not saved: { key, at }, and which.
local function unsaved()
    for key, d in pairs(st.ld or {}) do
        if d.dirty and ns.Events.Get(key) then return key, nil, "rules" end
    end
    for _, d in pairs(st.rd or {}) do
        if d.dirty and ns.Events.Get(d.key) then return d.key, d.at, "mine" end
    end
end

-- Leaving the page with reserves left (Kawa 2026-12-14): a gentle card, never a block.
local function leave()
    local ev = pickedEvent()
    local importing = ui.importView and ui.importView:IsShown()
    if importing then ui.closeImport() end
    if not ns.Toast then return end
    if importing and ui.importView:Dirty() then
        local key, at = ui.importView:Dirty(), st.at
        ns.Toast.Show(L["List not saved"], L["You pasted a list of reserves but did not click Save the list. Click to go back."],
            function() ns.Window.Show("character", "loot", { event = key, at = at, import = true }) end)
        return
    end
    local key, at, what = unsaved()
    if key then
        local back = function() ns.Window.Show("character", "loot", { event = key, at = at, side = what }) end
        if what == "rules" then
            ns.Toast.Show(L["Loot rules not saved"], L["You changed hard reserves or soft reserves but did not click Save loot rules. Click to go back."], back)
        else
            ns.Toast.Show(L["Reserves not saved"], L["You picked items but did not click Save my reserves. Click to go back."], back)
        end
        return
    end
    if not (ev and (ev.reserves or 0) > 0) or R.Locked(ev) or ev.at < ns.Util.Now() then return end
    local left = ev.reserves - #R.Mine(ev.key)
    if left <= 0 or st.nudged == ev.key then return end
    st.nudged = ev.key
    ns.Toast.Show(L["Soft reserve"], string.format(L["You have %d reserve(s) left for %s. Click to reserve now, or later."], left, ev.title),
        function() ns.Window.Show("character", "loot", { event = ev.key }) end)
end

local function show(_, args)
    if ui.importView and ui.importView:IsShown() then
        if not args then ui.importView:Fill() return end        -- a redraw while importing
        ui.closeImport()
    end
    if args and args.event then
        local ev = ns.Events.Get(args.event)
        st.mode = "events"
        openEvent(ev and ev.key or args.event, args.at and ev and args.at > ev.at and args.at or nil)
        if args.side or args.import then st.side = args.side or "rules" end
    elseif not pickedEvent() then
        st.event, st.at = firstEvent(), nil
    end
    fill()
    -- Opened from elsewhere: bring the picked event into view.
    if args and args.event then
        local seen, idx
        for _, row in ipairs(ui.events.rows) do if row:IsShown() and row.item and isPicked(row.item) then seen = true end end
        for i, x in ipairs(ui.events.items) do if isPicked(x) then idx = i end end
        if idx and not seen then
            ui.events.offset = idx - 2
            ui.events:Refresh()
        end
    end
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
