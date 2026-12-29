----------------------------------------------------------------------
-- Angry Owl Nest - The loot window of the master looter (D139)
--
-- Opens by itself, next to the game, when the master looter opens a corpse
-- with raid loot: no need to open the add-on (Kawa 2026-12-24). From top to bottom:
--   the items     one line each: who reserved it, and its Roll button
--   the picked    who may have it, the timer, the rolls as they come, best
--   item          first; click a name to choose somebody else
--   one bar       the next thing to do in gold: Roll, End the roll, Give to <winner>
-- The bar never scrolls away (docs/UI.md 4b). Drag the window anywhere; its place
-- is remembered. /nest loot opens it, /nest loot test shows an example.
-- Alt-click an item (loot window, bags) puts it in the list; Alt-right-click opens a
-- small menu on it: ask the raid to roll (D156). Items in the looter's bags stay on
-- the list with the time left to trade them (Modules/LootBags.lua).
-- The rules are in Modules/MasterLoot.lua.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local ML = ns.MasterLoot
local Loot = {}
ns.LootWindow = Loot

Loot.WIDTH = 440
Loot.ROWS = 5                       -- items seen at once, then the list scrolls
Loot.KEEP_GIVEN = 600               -- seconds an item given stays on the list
local ROW_H, HEAD_H, CARD_H, PAD = 48, 40, 300, 10
local RANK_H, NAMES = 24, 3         -- a line of the rolls; names per line of "Someone else"

local st = { pick = nil, to = nil, names = false, note = nil }
local ui = {}
local frame, fill

local function info(id) return ns.LootList.ItemInfo(id) end

local function itemName(id)
    local name, _, quality = info(id)
    local r, g, b = Theme.QualityColor(quality)
    return string.format("|cff%02x%02x%02x%s|r", (r or 1) * 255, (g or 1) * 255, (b or 1) * 255, name)
end

local BADGE = { hr = { "danger", "HR" }, sr = { "goldBright", "SR" }, free = { "muted", "Free" } }
local function badge(kind)
    local b = BADGE[kind] or BADGE.free
    return Theme.Hex(b[1], L[b[2]])
end

-- Names of the group in class colours (asked once per redraw).
local classes
local function named(name)
    if not classes then
        classes = {}
        for _, x in ipairs(ML.Group()) do classes[x.key] = x.class end
    end
    local d = st.pick
    if d and d.demo then for _, x in ipairs(d.demo.group) do classes[x.key] = x.class end end
    local shown = ns.Util.DisplayName(name) or tostring(name)
    local class = classes[ns.Util.CharKey(name) or ""]
    return class and Theme.ClassText(class, shown) or shown
end

-- "Bob Doe, Cid Roux (OS), Nina New (on trial, no loot)" or "".
local function reservers(d)
    local names = {}
    if d.demo then
        for _, n in pairs(d.demo.who or {}) do names[#names + 1] = named(n) end
        table.sort(names)
    else
        local ev = ns.Reserves.Running()
        for _, w in ipairs(ev and ns.Reserves.WhoFor(ev.key, d.id) or {}) do
            names[#names + 1] = Theme.ClassText(w.class, w.name) .. (w.os[d.id] and Theme.Hex("muted", " (OS)") or "")
                .. (not ns.Reserves.Here(w) and Theme.Hex("muted", " " .. L["(not in the group)"]) or "")
                .. (not w.guest and ns.Trial.Blocks(w.key) and Theme.Hex("danger", " " .. L["(on trial, no loot)"]) or "")
        end
    end
    return table.concat(names, ", ")
end
Loot.Reservers, Loot.Badge, Loot.ItemName = reservers, badge, itemName

-- Is it me?
local function isMe(name) return ML.SameName(name, ns.Transport.MyKey() or ns.Util.UnitName("player")) end

-- "1 hour 43 min to trade" for an item in my bags, or "".
local function timeText(d)
    if not d.bag or d.state == "given" then return "" end
    if d.gone then return L["no longer in your bags"] end
    return d.left and string.format(L["%s to trade"], d.left) or L["in your bags"]
end

-- What the list says under the name of an item.
function Loot.StateText(d)
    if ML.Queued(d) then return Theme.Hex("goldBright", string.format(L["Next in line: %d"], ML.Queued(d))) end
    if d.state == "given" then return Theme.Hex("success", L["Given to "]) .. named(d.winner or "?") end
    if d.pending then return Theme.Hex("goldPale", L["Giving to "]) .. named(d.pending) end
    if d.state == "rolling" then
        local n, of = ML.Answers(d)
        return Theme.Hex("goldBright", of and string.format(L["Rolling: %d of %d answered"], n, of) or string.format(L["Rolling: %d answered"], n))
    end
    if d.state == "rolled" then
        return d.winner and (Theme.Hex("goldBright", L["Won by "]) .. named(d.winner)) or Theme.Hex("muted", L["Nobody rolled."])
    end
    local kind = ML.Kind(d)
    if kind == "hr" then return Theme.Hex("muted", L["hard reserved"]) end
    local who = reservers(d)
    return who ~= "" and who or Theme.Hex("muted", L["nobody reserved it"])
end

-- Tonight's items: still to give first (newest corpse on top), then the ones just given.
local function listed()
    local open, given = {}, {}
    local drops = ML.Drops()
    for i, d in ipairs(drops) do
        if d.state ~= "given" then open[#open + 1] = { d = d, i = i }
        elseif ns.Util.Now() - (d.givenAt or d.at) < Loot.KEEP_GIVEN then given[#given + 1] = d end
    end
    table.sort(open, function(a, b)
        if a.d.at ~= b.d.at then return a.d.at > b.d.at end
        return a.i < b.i
    end)
    local out = {}
    for _, x in ipairs(open) do out[#out + 1] = x.d end
    for i = #given, 1, -1 do out[#out + 1] = given[i] end
    return out
end

-- Why the Roll buttons wait: another item is being rolled. nil when none is.
local function waitFor(d)
    local r = ML.Rolling()
    if not r or r == d then return nil end
    return string.format(ML.Queued(d) and L["%s is being rolled: this one starts by itself after it."]
        or L["%s is being rolled. Click Roll to put this one next."], (info(r.id)))
end

-- Why this player cannot use the buttons.
local function notMine()
    local name = ML.LooterName()
    if name then return string.format(L["%s is the master looter now: only they can use the buttons."], name) end
    return L["Only the master looter can use the buttons."]
end

local function choose(d)
    if st.pick ~= d then st.to, st.names, st.note = nil, false, nil end
    st.pick = d
end

-- Who the gold button gives it to: the name clicked, the winner, the only reserver left.
local function target(d)
    if st.to then return st.to end
    if d.failed then return d.failed end
    if d.state == "rolled" then return d.winner end
    if d.state == "open" then return ML.Only(d) end
    return nil
end

-- Run an action of Modules/MasterLoot; what went wrong shows in the window, in red.
local function act(ok, err)
    st.note = not ok and err and L[err] or nil
    if st.note then ML.Note("refused: %s", err) end
    fill()
    return ok
end

local function give()
    local d = st.pick
    if not d then return end
    local to = target(d)
    local how = ML.How(d)
    if how == "bag" then act(ML.MarkGiven(d, to)) else act(ML.Give(d, to)) end
end

----------------------------------------------------------------------
-- The buttons of the bar, for the state of the picked item
----------------------------------------------------------------------
local function buttonsFor(d)
    local out = {}
    local function add(text, primary, fn, tip, off)
        out[#out + 1] = { text = text, primary = primary, fn = fn, tip = tip, off = off }
    end
    if not d or d.state == "given" or d.pending then return out end
    if d.state == "rolling" then
        add(L["End the roll"], true, function() ML.EndRoll(d); fill() end, L["Takes the best roll so far."])
        add(string.format(L["+%d s"], ML.MORE_TIME), false, function() ML.MoreTime(d); fill() end)
        return out
    end
    local kind, to = ML.Kind(d), target(d)
    local wait = waitFor(d)
    if ML.Queued(d) then
        add(L["Take it out of the line"], true, function() act(ML.RollOrQueue(d)) end, wait)
        return out
    end
    local how, why = ML.How(d)
    local function roll(mode) return function() choose(d); st.to, st.names = nil, false; act(ML.RollOrQueue(d, mode)) end end
    if to and how == "bag" and not d.gone and isMe(to) then
        add(L["Keep it"], true, give, L["You won it: it stays in your bags."])
    elseif to and how == "bag" and not d.gone and ns.LootBags.TradeWith(to) then
        add(L["Put it in the trade"], true, function() act(ns.LootBags.PutInTrade(d)) end,
            L["Puts the item in the trade window. Then accept the trade as usual."])
    elseif to and how == "bag" and not d.gone and not d.told then
        add(string.format(L["Tell %s to come"], ns.Util.DisplayName(to) or to), true, function() act(ML.TellWinner(d, to)) end,
            L["Says in the group chat who gets it, and to trade with you."])
    elseif to then
        add(string.format(how == "bag" and L["Traded to %s"] or L["Give to %s"], ns.Util.DisplayName(to) or to), true, give,
            how == "bag" and L["The item is in your bags: trade it, then click here to note it."] or (why and L[why]) or nil, how == nil)
    end
    if kind == "hr" then
        if not to then
            add(d.announced and L["Announce again"] or L["Announce"], true, function() act(ML.Announce(d)) end,
                L["Tells the group that the item is hard reserved."])
        end
    elseif kind == "sr" then
        if ML.Only(d) == nil then
            add(d.state == "rolled" and L["Roll again"] or L["Roll"], not to, roll("sr"),
                wait or L["Announces the item and its reservers in the group: only they roll (main spec first)."])
        end
        -- The reservers do not want it, or nobody rolled: never stuck without a roll (D155).
        if not st.to and (d.state == "open" and ML.Only(d) or d.state == "rolled" and not d.winner) then
            add(L["Open roll"], false, roll("free"), wait or L["The reservers do not want it: one roll for everyone, /roll 100."])
        end
    else
        add(d.state == "rolled" and L["Roll again"] or L["Roll"], not to, roll("free"),
            wait or L["Nobody reserved it: one roll for everyone, /roll 100."])
        if not st.to then
            add(L["Main / off spec"], false, roll("ms"),
                wait or L["One roll: main spec /roll 100, off spec /roll 99. Main spec always wins."])
        end
    end
    add(st.names and L["Back"] or L["Someone else"], false, function()
        st.names = not st.names
        st.note = nil
        fill()
    end, not st.names and L["Pick any player: disenchanter, bank, a hard reserve..."] or nil)
    return out
end

----------------------------------------------------------------------
-- Fill
----------------------------------------------------------------------
-- What the buttons showed for this item, written when it changes (ML.Note).
local noted
local function note(d, bar, can)
    if not d or d.demo then return end
    local names = {}
    for i, def in ipairs(bar) do names[i] = def.text .. ((def.off or not can) and " (grey)" or "") end
    local r, how, why = ML.Rolling(), ML.How(d)
    local line = string.format("item %d, %s, %s | buttons: %s | mine %s, looter %s | %s | corpse %s%s%s", d.id, ML.Kind(d),
        d.pending and "giving" or d.state, #names > 0 and table.concat(names, ", ") or "none", tostring(can), tostring(ML.LooterName()),
        how or why or "?", ML.LootOpen() and "open" or "closed", r and r ~= d and ", rolling item " .. r.id or "",
        ML.Only(d) and ", only reserver " .. ML.Only(d) or "")
    if line ~= noted then noted = line; ML.Note("%s", line) end
end

local function fillDetail()
    local d = st.pick
    ui.empty:SetShown(d == nil)
    for _, f in ipairs(ui.parts) do f:SetShown(d ~= nil) end
    local can = d ~= nil and ML.CanRun(d)
    local bar = buttonsFor(d)
    W.Safe(note)(d, bar, can)
    if d then
        local kind = ML.Kind(d)
        local who = reservers(d)
        ui.title:SetText(itemName(d.id))
        ui.who:SetText(badge(kind) .. "  " .. (kind == "hr" and Theme.Hex("muted", L["Hard reserved: give it to the player it is kept for."])
            or who ~= "" and (Theme.Hex("muted", L["Reserved by "]) .. who) or Theme.Hex("muted", L["Nobody reserved it."])))
        -- The timer.
        local rolling = d.state == "rolling"
        ui.bar:SetShown(rolling)
        if rolling then ui.bar:Run(d.endsAt, d.seconds) else ui.left:SetText("") end
        -- The rolls, or every name.
        ui.ranks:SetShown(not st.names)
        ui.names:SetShown(st.names)
        if st.names then
            local first, rows = {}, {}
            for _, n in pairs(ML.Contenders(d) or {}) do first[#first + 1] = n end
            if d.winner then first[#first + 1] = d.winner end
            local list = {}
            for _, x in ipairs(ML.Receivers(d)) do
                local top = false
                for _, n in ipairs(first) do top = top or ML.SameName(n, x.name) end
                list[#list + 1] = { name = x.name, class = x.class, top = top, trial = not d.demo and ns.Trial.Blocks(x.name) }
            end
            table.sort(list, function(a, b)
                if a.top ~= b.top then return a.top end
                return a.name < b.name
            end)
            for i, x in ipairs(list) do
                local r = math.ceil(i / NAMES)
                rows[r] = rows[r] or {}
                table.insert(rows[r], x)
            end
            ui.names:SetItems(rows)
            ui.none:SetText(#rows == 0 and L["The game lists nobody for it."] or "")
        else
            local ranks = ML.Ranking(d)
            for i, r in ipairs(ranks) do r.at = i end
            for _, n in ipairs(d.trial or {}) do ranks[#ranks + 1] = { name = n, trial = true } end
            ui.ranks:SetItems(ranks)
            local only = ML.Only(d)
            ui.none:SetText(#ranks > 0 and "" or rolling and L["Waiting for the first roll..."]
                or d.state == "rolled" and L["Nobody rolled."]
                or only and string.format(L["%s is the only one who may have it: no roll needed."], ns.Util.DisplayName(only) or only)
                or d.state == "open" and kind ~= "hr" and L["The rolls show here."] or "")
        end
        -- One line above the bar: what is wrong, or what to do first.
        local how, why = ML.How(d)
        local hint = st.note and Theme.Hex("danger", st.note)
            or d.failed and Theme.Hex("danger", string.format(L["%s did not get it: bags full, or too far away?"], ns.Util.DisplayName(d.failed) or d.failed))
            or d.state == "given" and Loot.StateText(d) or d.pending and Loot.StateText(d)
            or not can and Theme.Hex("goldPale", notMine())
            or d.hidden and Theme.Hex("danger", L["The game hides the rolls from add-ons now: read them in the chat, then Someone else."])
            or waitFor(d) and Theme.Hex("goldPale", waitFor(d))
            or d.state ~= "rolling" and how == "bag" and Theme.Hex("goldPale", d.gone and L["No longer in your bags. Who has it? Click Traded to, or Someone else."]
                or (d.left and string.format(L["In your bags, %s left to trade."], d.left) or L["In your bags."]) .. " " .. L["Your trade is noted by itself."])
            or d.state ~= "rolling" and not how and target(d) and Theme.Hex("goldPale", L[why])
            or d.game and d.state == "rolled" and Theme.Hex("goldPale", L["Won with the game's own roll (Request Roll)."]) or ""
        ui.hint:SetText(hint)
    end
    for i, b in ipairs(ui.buttons) do
        local def = bar[i]
        b.def = def
        b.gold:SetShown(def ~= nil and def.primary)
        b.ghost:SetShown(def ~= nil and not def.primary)
        if def then
            local x = def.primary and b.gold or b.ghost
            x.label:SetText(def.text)
            x.tooltip = def.tip
            x.offTip = not can and notMine() or def.tip
            x:SetDisabled(def.off or not can)
        end
    end
    -- Side by side: the gold one takes what the others leave.
    local w = Loot.WIDTH - 2 * PAD - 20
    local side = 0
    for _, def in ipairs(bar) do if not def.primary then side = side + 104 + 6 end end
    local x = 10
    for i, b in ipairs(ui.buttons) do
        local def = bar[i]
        if def then
            local bw = def.primary and w - side or 104
            local f = def.primary and b.gold or b.ghost
            f:ClearAllPoints()
            f:SetSize(bw, 30)
            f:SetPoint("BOTTOMLEFT", x, 10)
            x = x + bw + 6
        end
    end
end

fill = function()
    if not (frame and frame:IsShown()) then return end
    classes = nil
    local rows = listed()
    -- The picked item is done or gone: on to the next one.
    local found = false
    for _, d in ipairs(rows) do if d == st.pick then found = true end end
    if not found then choose(rows[1]) end
    if st.pick and st.pick.state == "given" and rows[1] and rows[1].state ~= "given" then choose(rows[1]) end
    local n = math.max(1, math.min(Loot.ROWS, #rows))
    ui.list:SetHeight(n * ROW_H)
    frame:SetHeight(HEAD_H + n * ROW_H + 8 + CARD_H + PAD)
    ui.list:SetItems(rows)
    ui.none0:SetShown(#rows == 0)
    local ev = ns.Reserves.Running()
    local others = ML.OtherTools()
    local corpse = false
    for _, d in ipairs(rows) do corpse = corpse or (not d.demo and d.state ~= "given" and not d.bag and ML.OnCorpse(d.id)) end
    ui.take:SetShown(corpse and ML.IsLooter())
    ui.sub:SetText(ML.IsDemo() and Theme.Hex("goldPale", L["Example: nothing is sent"])
        or #others > 0 and Theme.Hex("goldPale", string.format(L["%s is on too: use one tool only"], others[1]))
        or ev and Theme.Hex("muted", ev.title .. (ns.Reserves.Locked(ev) and "" or L[" (reserves still open)"])) or "")
    fillDetail()
end
Loot.Refresh = function() fill() end

----------------------------------------------------------------------
-- Build
----------------------------------------------------------------------
local function build()
    local f = CreateFrame("Frame", "AngryOwlNestLoot", UIParent)
    f:SetSize(Loot.WIDTH, HEAD_H + ROW_H + 8 + CARD_H + PAD)
    W.Box(f, "surface", "gold", "md")
    ns.RollCard.Movable(f, "lootWindowAt", "TOPRIGHT", -280, -160)
    f:Hide()
    -- Title.
    local owl = f:CreateTexture(nil, "ARTWORK")
    owl:SetTexture(ns.Brand.emblem)
    owl:SetSize(26, 26)
    owl:SetPoint("TOPLEFT", 10, -7)
    local title = W.Text(f, "title", "gold")
    title:SetPoint("LEFT", owl, "RIGHT", 8, 0)
    title:SetText(L["Loot"])
    local close = W.Button(f, "X", "ghost", function() f:Hide() end)
    close:SetSize(26, 24)
    close:SetPoint("TOPRIGHT", -8, -8)
    ui.take = W.Button(f, L["Take all"], "ghost", function() act(ML.TakeAll()) end)
    ui.take:SetSize(76, 24)
    ui.take:SetPoint("RIGHT", close, "LEFT", -6, 0)
    ui.take.tooltip = L["Takes every item of the corpse in your bags: roll and trade them later, while the raid moves on."]
    ui.sub = W.Text(f, "small", "inkMuted", "RIGHT")
    ui.sub:SetPoint("LEFT", title, "RIGHT", 12, 0)
    ui.sub:SetPoint("RIGHT", ui.take, "LEFT", -10, 0)

    -- The items.
    ui.list = W.List(f, ROW_H, function(row)
        local c = CreateFrame("Frame", nil, row)
        c:SetPoint("TOPLEFT", 0, 0)
        c:SetPoint("BOTTOMRIGHT", 0, 6)
        W.Box(c, "glass", "lineGold", "md")
        row.box = c
        row.icon = c:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(30, 30)
        row.icon:SetPoint("LEFT", 6, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = W.Text(c, "body")
        row.name:SetPoint("TOPLEFT", 44, -5)
        row.name:SetPoint("RIGHT", -90, 0)
        row.sub = W.Text(c, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", 44, 5)
        row.sub:SetPoint("RIGHT", -90, 0)
        row.roll = W.Button(c, "", "primary", function()
            local d = row.item
            if not d then return end
            choose(d)
            st.to, st.names = nil, false
            act(ML.RollOrQueue(d))
        end)
        row.roll:SetSize(76, 26)
        row.roll:SetPoint("RIGHT", -8, 0)
        ns.RollCard.ItemButton(row, function() if row.item then return row.item.id, row.item.link end end)
        if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
        row:SetScript("OnClick", function(self, button)
            local d = self.item
            if not d then return end
            if button == "RightButton" then
                if d.state ~= "rolling" and not d.pending then ML.Remove(d) end
                return
            end
            if IsShiftKeyDown and IsShiftKeyDown() then
                local _, _, _, link = info(d.id)
                if link and not (ChatEdit_InsertLink and ChatEdit_InsertLink(link)) and ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
                return
            end
            choose(d)
            fill()
        end)
    end, function(row, d)
        local _, icon = info(d.id)
        local kind = ML.Kind(d)
        row.icon:SetTexture(icon)
        row.icon:SetAlpha(d.state == "given" and 0.5 or 1)
        row.name:SetText(itemName(d.id))
        local time = timeText(d)
        row.sub:SetText((time ~= "" and Theme.Hex(d.gone and "danger" or "goldPale", time) .. "  " or "") .. badge(kind) .. "  " .. Loot.StateText(d))
        row.box:SetBorderColor(d == st.pick and "goldBright" or "lineGold")
        -- One click from the list: nothing decided yet, and there is somebody to ask.
        local on = d.state == "open" and not d.pending and ML.CanRun(d) and not (kind == "sr" and ML.Only(d))
        row.roll:SetShown(on)
        local wait = kind ~= "hr" and waitFor(d) or nil
        row.roll.label:SetText(kind == "hr" and L["Announce"] or ML.Queued(d) and L["Undo"] or wait and L["Roll next"] or L["Roll"])
        row.roll.tooltip = wait
    end)
    ui.list:SetPoint("TOPLEFT", PAD, -HEAD_H)
    ui.list:SetPoint("RIGHT", -PAD, 0)
    ui.list:SetHeight(ROW_H)
    ui.none0 = W.Text(f, "body", "inkMuted", "CENTER")
    ui.none0:SetPoint("TOPLEFT", PAD, -HEAD_H - 14)
    ui.none0:SetPoint("RIGHT", -PAD, 0)
    ui.none0:SetText(L["Nothing yet: open a corpse as master looter, or Alt-click an item."])

    -- The picked item.
    local card = W.Card(f)
    card:SetPoint("BOTTOMLEFT", PAD, PAD)
    card:SetPoint("RIGHT", -PAD, 0)
    card:SetHeight(CARD_H)
    ui.empty = W.Text(card, "body", "inkMuted", "CENTER")
    ui.empty:SetPoint("CENTER")
    ui.empty:SetText(L["No item picked."])
    ui.title = W.Text(card, "title")
    ui.title:SetPoint("TOPLEFT", 12, -10)
    ui.title:SetPoint("RIGHT", -50, 0)
    ui.left = W.Text(card, "title", "gold", "RIGHT")
    ui.left:SetPoint("TOPRIGHT", -12, -10)
    ui.who = W.Text(card, "body")
    ui.who:SetPoint("TOPLEFT", 12, -32)
    ui.who:SetPoint("RIGHT", -12, 0)
    ui.who:SetHeight(32)
    ui.who:SetWordWrap(true)
    ui.who:SetJustifyV("TOP")
    ui.bar = ns.RollCard.TimeBar(card)
    ui.bar:SetPoint("TOPLEFT", 12, -68)
    ui.bar:SetPoint("RIGHT", -12, 0)
    ui.bar.onTick = function(n) ui.left:SetText(n > 0 and tostring(n) or "") end
    local area = CreateFrame("Frame", nil, card)
    area:SetPoint("TOPLEFT", 12, -82)
    area:SetPoint("BOTTOMRIGHT", -12, 68)
    ui.none = W.Text(area, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("LEFT")
    ui.none:SetPoint("RIGHT")
    ui.ranks = W.List(area, RANK_H, function(row)
        row.bg = W.Surface(row, "bronze", "sm")
        row.at = W.Text(row, "body", "inkMuted")
        row.at:SetPoint("LEFT", 8, 0)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", 32, 0)
        row.name:SetPoint("RIGHT", -150, 0)
        row.kind = W.Text(row, "small", "inkMuted", "RIGHT")
        row.kind:SetPoint("RIGHT", -90, 0)
        row.roll = W.Text(row, "heading", "ink", "RIGHT")
        row.roll:SetPoint("RIGHT", -8, 0)
        row:SetScript("OnEnter", function(self) self.bg:SetAlpha(1) end)
        row:SetScript("OnLeave", function(self) self.bg:SetAlpha(self.on and 0.8 or 0) end)
        row:SetScript("OnClick", function(self)
            local d, r = st.pick, self.item
            if not (d and r) or r.trial or d.state ~= "rolled" then return end
            st.to, st.note = r.name, nil
            fill()
        end)
    end, function(row, r)
        local d = st.pick
        local to = d and d.state == "rolled" and target(d)
        row.on = r.at == 1 and not to or (to and ML.SameName(to, r.name)) or false
        row.bg:SetAlpha(row.on and 0.8 or 0)
        row.at:SetText(r.trial and "" or tostring(r.at))
        row.name:SetText(named(r.name))
        row.kind:SetText(r.trial and "" or d and d.kind == "ms" and L[r.k == "ms" and "Main spec" or "Off spec"] or "")
        row.roll:SetText(r.trial and Theme.Hex("danger", L["on trial"]) or ML.RollText(r.n, r.b))
        row.roll:SetTextColor(Theme.Color(row.on and "goldBright" or "ink"))
    end)
    ui.ranks:SetAllPoints()
    ui.names = W.List(area, 28, function(row)
        row.cells = {}
        for i = 1, NAMES do
            local b = W.Button(row, "", "ghost", function(self)
                if not self.who then return end
                st.to, st.names, st.note = self.who, false, nil
                fill()
            end)
            b:SetSize(math.floor((Loot.WIDTH - 2 * PAD - 24 - 6 - 6 * (NAMES - 1)) / NAMES), 24)
            b:SetPoint("LEFT", (i - 1) * (b:GetWidth() + 6), 0)
            row.cells[i] = b
        end
    end, function(row, names)
        for i, b in ipairs(row.cells) do
            local x = names[i]
            b:SetShown(x ~= nil)
            b.who = x and x.name
            if x then
                local text = ns.Util.DisplayName(x.name) or x.name
                b.label:SetText((x.class and Theme.ClassText(x.class, text) or text) .. (x.trial and Theme.Hex("danger", " " .. L["(trial)"]) or ""))
                b:SetBorderColor(x.top and "gold" or "line")
                b:SetDisabled(x.trial == true)
            end
        end
    end)
    ui.names:SetAllPoints()
    ui.hint = W.Text(card, "small", "inkMuted")
    ui.hint:SetPoint("BOTTOMLEFT", 12, 48)
    ui.hint:SetPoint("RIGHT", -12, 0)
    ui.parts = { ui.title, ui.left, ui.who, ui.bar, area, ui.hint }
    -- The bar: each place holds a gold and a quiet button, one of them shown.
    ui.buttons = {}
    for i = 1, 4 do
        local slot = {}
        local function click() if slot.def then slot.def.fn() end end
        slot.gold = W.Button(card, "", "primary", click)
        slot.ghost = W.Button(card, "", "ghost", click)
        ui.buttons[i] = slot
    end
    return f
end

----------------------------------------------------------------------
-- Opening
----------------------------------------------------------------------
-- Does it open by itself on a corpse? For the game's master looter; a group
-- leader without master loot only during an event with reserves.
function Loot.Auto()
    if ns.Store.Settings().lootWindow == false or not ML.CanRun() then return false end
    return ML.IsLooter() or ns.Reserves.Running() ~= nil
end

function Loot.Open(d)
    frame = frame or build()
    if d then choose(d) end
    frame:Show()
    fill()
end
function Loot.Frame() return frame end

function Loot.Example()
    local ok, err = ML.Demo()
    if not ok then if err then ns.Print(L[err]) end return end
    Loot.Open(ML.Drops()[1])
    frame:SetScript("OnHide", function() ML.EndDemo() end)
end

ns.Bus.On("MasterLoot.Corpse", function()
    if not Loot.Auto() then return end
    if ML.IsDemo() then ML.EndDemo() end
    -- The first item still to give, unless a roll is running.
    if not ML.Rolling() then st.pick = nil end
    W.Safe(Loot.Open)()
end)
-- The time left to trade moves on while the window is open.
ns.Ticker(30, function() if frame and frame:IsShown() then ns.LootBags.Scan() end end)
local function redraw() if frame and frame:IsShown() then ns.Coalesce("loot.window", 0.05, W.Safe(function() fill() end)) end end
for _, e in ipairs({ "MasterLoot.Drops", "Reserves.Changed", "GET_ITEM_INFO_RECEIVED", "GROUP_ROSTER_UPDATE" }) do ns.Bus.On(e, redraw) end

-- Alt-click an item in the loot window, the bags or the chat: on the list, picked.
-- Alt-right-click: a small menu to ask the raid to roll. Never a plain right-click:
-- in the bags the game wears or uses the item, which ends its trade time.
-- Not when another loot add-on is on (Gargul uses the same click).
function Loot.BagMenu(d)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return Loot.Open(d) end
    local function run(mode) return W.Safe(function() Loot.Open(d); act(ML.RollOrQueue(d, mode)) end) end
    MenuUtil.CreateContextMenu(UIParent, function(_, root)
        root:CreateTitle((info(d.id)))
        if d.state ~= "rolling" and not ML.Queued(d) and ML.Kind(d) ~= "hr" then
            local kind = ML.Kind(d)
            root:CreateButton(ML.Rolling() and L["Ask to roll, after the roll that runs"] or L["Ask to roll"], run(kind == "sr" and "sr" or "free"))
            if kind == "free" then root:CreateButton(L["Ask to roll: main / off spec"], run("ms")) end
        end
        root:CreateButton(L["Open the loot window"], W.Safe(function() Loot.Open(d) end))
    end)
end

if hooksecurefunc and _G.HandleModifiedItemClick then
    hooksecurefunc("HandleModifiedItemClick", function(link)
        if not (IsAltKeyDown and IsAltKeyDown()) or (IsShiftKeyDown and IsShiftKeyDown()) then return end
        if type(link) ~= "string" or not ns.Util.Readable(link) or not ML.CanRun() or #ML.OtherTools() > 0 then return end
        local d = ML.AddLink(link)
        if not d then return end
        if d.bag then ns.LootBags.Scan() end
        local ok, button = pcall(function() return GetMouseButtonClicked and GetMouseButtonClicked() end)
        W.Safe(ok and button == "RightButton" and Loot.BagMenu or Loot.Open)(d)
    end)
end
