----------------------------------------------------------------------
-- Angry Owl Nest - Guild > Announcements (D61)
-- Left: the guild's ready-made messages. Right: the picked one; officers
-- edit it and send it with one click to Trade, General, LookingForGroup,
-- Say or Guild.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local A = ns.Announce
local ui = {}
local picked             -- index in A.List(), or nil for a new message
local LIST_W = 260

local function status(text, ok)
    ui.status:SetText(Theme.Hex(ok and "success" or "danger", text))
end

-- Typed and not saved yet (D64): a redraw keeps the typed text, and the
-- Send buttons wait for Save (they send the saved message).
local dirty = false

local function fillEditor(force)
    local m = picked and A.List()[picked]
    if force then dirty = false end
    if not dirty then
        ui.name:SetText(m and m.n or "")
        ui.text:SetText(m and m.t or "")
    end
    local officer = A.CanEdit()
    ui.save:SetShown(officer)
    ui.remove:SetShown(officer and m ~= nil)
    for _, b in ipairs(ui.send) do b:SetDisabled(not (officer and m) or dirty) end
    if dirty then ui.status:SetText(Theme.Hex("goldBright", L["Not saved yet: click Save before sending."])) end
    ui.who:SetText(officer and L["Sent only when you click, with your character's name."]
        or L["Only officers can change and send these messages."])
end

local function fill(force)
    local items = {}
    for i, m in ipairs(A.List()) do items[i] = { i = i, n = m.n, t = m.t } end
    if picked and not A.List()[picked] then picked = nil end
    if not picked and #items > 0 and not ui.creating then picked = 1 end
    ui.list:SetItems(items)
    ui.empty:SetShown(#items == 0)
    ui.new:SetShown(A.CanEdit())
    fillEditor(force)
end

local function build(page)
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", 0, 0)
    left:SetWidth(LIST_W)
    ui.new = W.Button(left, L["New message"], "ghost", function()
        picked, ui.creating = nil, true
        fillEditor(true)
    end)
    ui.new:SetPoint("TOPLEFT")
    ui.new:SetPoint("RIGHT")
    local ui_listCard = W.Card(left)          -- the list sits in a card (docs/UI.md 5)
    ui.list = W.List(ui_listCard, 46, function(row)
        row.bg = W.Box(row, "surfaceRaised", "line", "md")
        row.n = W.Text(row, "heading", "gold")
        row.n:SetPoint("TOPLEFT", 10, -6)
        row.n:SetPoint("RIGHT", -10, 0)
        row.n:SetJustifyH("LEFT")
        row.t = W.Text(row, "small", "inkMuted")
        row.t:SetPoint("BOTTOMLEFT", 10, 6)
        row.t:SetPoint("RIGHT", -10, 0)
        row.t:SetJustifyH("LEFT")
        row:SetScript("OnClick", function(self)
            if self.item then picked, ui.creating = self.item.i, false; fill(true) end
        end)
    end, function(row, it)
        row.n:SetText(it.n)
        row.t:SetText(it.t)
        row:SetBorderColor(it.i == picked and "gold" or "line")
    end)
    ui_listCard:SetPoint("TOPLEFT", ui.new, "BOTTOMLEFT", 0, -8)
    ui_listCard:SetPoint("BOTTOMRIGHT")
    ui.list:SetPoint("TOPLEFT", 8, -8)
    ui.list:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.empty = W.Text(left, "body", "inkMuted")
    ui.empty:SetPoint("TOPLEFT", ui.new, "BOTTOMLEFT", 0, -14)
    ui.empty:SetPoint("RIGHT")
    ui.empty:SetWordWrap(true)
    ui.empty:SetText(L["No message yet. Officers add the recruitment text here."])

    local right = W.Panel(page)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 16, 0)
    right:SetPoint("BOTTOMRIGHT")
    local head = W.Text(right, "title", "gold")
    head:SetPoint("TOPLEFT", 16, -14)
    head:SetText(L["Announcements"])
    local hint = W.Text(right, "small", "inkMuted")
    hint:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -4)
    hint:SetPoint("RIGHT", -16, 0)
    hint:SetWordWrap(true)
    hint:SetText(L["The guild's ready-made chat messages: recruitment, looking for players for an event... "
        .. "One click sends one, from any officer. The message named \"Recruitment\" also shows on the "
        .. "friends of the guild's Recruitment page."])
    ui.name = W.Input(right, L["Name (e.g. Recruitment)"])
    ui.name:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -12)
    ui.name:SetPoint("RIGHT", -16, 0)
    if ui.name.SetMaxLetters then ui.name:SetMaxLetters(A.NAME_MAX) end
    ui.text = W.TextArea(right, A.TEXT_MAX)
    ui.text:SetPoint("TOPLEFT", ui.name, "BOTTOMLEFT", 0, -8)
    ui.text:SetPoint("RIGHT", -16, 0)
    ui.text:SetHeight(96)
    ui.save = W.Button(right, L["Save"], "primary", function()
        local i, err = A.Save(picked, ui.name:GetText(), ui.text:GetText())
        if i then
            picked, ui.creating = i, false
            fill(true)
            status(L["Saved for every officer."], true)
        else
            status(L[err] or err)
            fill()
        end
    end)
    ui.save:SetSize(140, 28)
    ui.save:SetPoint("TOPLEFT", ui.text, "BOTTOMLEFT", 0, -8)
    ui.remove = W.Button(right, L["Delete"], "ghost", function()
        if picked and A.Remove(picked) then picked = nil; fill(true); status(L["Deleted."], true)
        else fill() end
    end)
    ui.remove:SetSize(110, 28)
    ui.remove:SetPoint("LEFT", ui.save, "RIGHT", 8, 0)

    local sendHead = W.Text(right, "label", "goldPale")
    sendHead:SetPoint("TOPLEFT", ui.save, "BOTTOMLEFT", 0, -18)
    sendHead:SetText(L["SEND TO"])
    ui.send = {}
    for n, t in ipairs(A.TARGETS) do
        local b = W.Button(right, L[t.label], "ghost", function()
            local ok, err = A.Send(picked, t.key)
            if ok then status(string.format(L["Sent to %s."], L[t.label]), true) else status(L[err] or err or "?") end
        end)
        b:SetSize(n == 3 and 150 or 96, 28)
        ui.send[n] = b
    end
    ui.who = W.Text(right, "small", "inkMuted")
    local function wrap()
        local lines = W.Wrap(ui.send, (right:GetWidth() or 0) - 32, 6, function(b) b:SetPoint("TOPLEFT", sendHead, "BOTTOMLEFT", 0, -6) end)
        ui.who:ClearAllPoints()
        ui.who:SetPoint("TOPLEFT", ui.send[1], "BOTTOMLEFT", 0, -10 - (lines - 1) * 34)
        ui.who:SetPoint("RIGHT", right, "RIGHT", -16, 0)
    end
    right:HookScript("OnSizeChanged", wrap)
    wrap()
    ui.who:SetWordWrap(true)
    ui.status = W.Text(right, "small", "inkMuted")
    ui.status:SetPoint("TOPLEFT", ui.who, "BOTTOMLEFT", 0, -8)
    ui.status:SetPoint("RIGHT", -16, 0)
    local function typing(_, user)
        if user and not dirty then dirty = true; fillEditor() end
    end
    ui.name:HookScript("OnTextChanged", typing)
    ui.text.box:HookScript("OnTextChanged", typing)
    ns.Bus.On("Announce.Changed", function() if page:IsShown() then fill() end end)
end

local function show()
    if not dirty then ui.status:SetText("") end
    fill()
end

-- Officers only (D86): members could read the messages but not send them.
ns.Window.AddPage({ section = "officers", key = "announce", title = "Announcements", order = 35,
    visible = function() return A.CanEdit() end, build = build, show = show })
