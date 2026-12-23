----------------------------------------------------------------------
-- Angry Owl Nest - Guild > Teams (D127, Kawa 2026-12-23)
-- Left: the guild's teams. Right: the picked one: usual days and hours, its
-- players by role, its reserves. Officers: New team, Edit team (a form: name,
-- type, days, hours, players picked from the guild's list, one Save), Delete.
-- Hidden for members until the officers make a team.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local T = ns.Teams

local ui = {}
local st = { pick = nil, draft = nil, err = nil, search = "" }     -- draft: the team while an officer edits it
local I = "Interface\\Icons\\"
local TYPE_ICON = { pve = "INV_Misc_Head_Dragon_01", pvp = "Ability_DualWield", rp = "INV_Drink_05" }
local ROLE_ICON = { tank = I .. "INV_Shield_06", heal = I .. "Spell_Holy_FlashHeal", dps = I .. "INV_Sword_04" }
local ROLE_RANK = { tank = 1, heal = 2, dps = 3 }
local NEXT_ROLE = { tank = "heal", heal = "dps", dps = "tank" }
local STEP = 30                      -- minutes per click on the hours
local FORM_H = 176

local function icon(path, size)
    return "|T" .. path .. ":" .. size .. ":" .. size .. ":0:0:64:64:5:59:5:59|t"
end

-- A player of a team as shown: name in class colour, level, role, online.
local function describe(p)
    local info = ns.Players.CharInfo(p.key)
    if p.friend then
        for _, f in ipairs(ns.Guests.Friends()) do if f.key == p.key then info = { class = f.class, level = f.level } end end
        info.name = p.friend
    elseif not (info.name and info.name ~= p.key) then
        info.name = ns.Events._NameOf(p.key)
    end
    return info
end

local function countText(players)
    local c = T.Count(players)
    local function role(k, one, many)
        return icon(ROLE_ICON[k], 16) .. " " .. Theme.Hex("gold", tostring(c[k])) .. " " .. (c[k] == 1 and one or many)
    end
    return string.format(c.n == 1 and L["%d player"] or L["%d players"], c.n) .. "   "
        .. role("tank", L["Tank"], L["Tanks"]) .. "   " .. role("heal", L["Healer"], L["Healers"]) .. "   " .. role("dps", L["DPS"], L["DPS"])
        .. (c.reserves > 0 and Theme.Hex("muted", "   " .. string.format(L["+ %d in reserve"], c.reserves)) or "")
end

-- Rows of a list: PLAYERS by role, then RESERVES.
local function rowsOf(players)
    local main, res = {}, {}
    for _, p in ipairs(players) do
        local info = describe(p)
        local row = { p = p, name = info.name, class = info.class, level = info.level, online = info.online }
        if p.reserve then res[#res + 1] = row else main[#main + 1] = row end
    end
    local function byRole(a, b)
        local ra, rb = ROLE_RANK[a.p.role] or 4, ROLE_RANK[b.p.role] or 4
        if ra ~= rb then return ra < rb end
        return a.name < b.name
    end
    table.sort(main, byRole)
    table.sort(res, byRole)
    local out = { { header = string.format(L["PLAYERS (%d)"], #main) } }
    for _, x in ipairs(main) do out[#out + 1] = x end
    if #res > 0 then
        out[#out + 1] = { header = string.format(L["RESERVES (%d)"], #res) }
        for _, x in ipairs(res) do out[#out + 1] = x end
    end
    return out
end

----------------------------------------------------------------------
-- Filling the page
----------------------------------------------------------------------
local fill

local function dirtyText()
    if st.err then return Theme.Hex("danger", st.err) end
    if st.touched then return Theme.Hex("goldBright", L["Not saved yet: click Save the team."]) end
    return Theme.Hex("muted", L["Name it, add players from the right, then Save the team."])
end

local function touch()
    st.touched, st.err, st.sure = true, nil, nil
end

local function fillCandidates()
    local d = st.draft
    if not d then return end
    local inTeam, out = {}, {}
    for _, p in ipairs(d.players) do inTeam[p.key] = true end
    for _, c in ipairs(T.Candidates(d.type, st.search, d.id)) do
        if not inTeam[c.key] then out[#out + 1] = c end
    end
    ui.cands:SetItems(out)
    ui.noCand:SetShown(#out == 0)
end

local function fillForm()
    local d = st.draft
    if not d then return end
    for k, b in pairs(ui.types) do b:SetBorderColor(d.type == k and "gold" or "line") end
    for n, b in ipairs(ui.days) do b:SetBorderColor(d.days[n] and "gold" or "line") end
    local function clock(m) return m and ns.Util.HourText(math.floor(m / 60), m % 60) or L["not set"] end
    ui.from.label:SetText(clock(d.from))
    ui.to.label:SetText(clock(d.to))
    for _, b in ipairs({ ui.toLess, ui.to, ui.toMore, ui.noHour }) do b:SetDisabled(d.from == nil) end
    ui.formCount:SetText(countText(d.players))
    ui.status:SetText(dirtyText())
    ui.remove:SetShown(d.id ~= nil)
    ui.remove.label:SetText(st.sure and L["Click again to delete"] or L["Delete team"])
    ui.chosen:SetItems(rowsOf(d.players))
    fillCandidates()
end

local function fillView(team)
    ui.empty:SetShown(team == nil)
    ui.empty:SetText(T.CanEdit() and L["No team yet. Click New team to build one, such as Barrow Deeps 1 or Team Night."]
        or L["The officers have not made a team yet."])
    for _, f in ipairs({ ui.name, ui.when, ui.count, ui.players, ui.mine }) do f:SetShown(team ~= nil) end
    ui.edit:SetShown(team ~= nil and T.CanEdit())
    ui.post:SetShown(team ~= nil)
    if not team then return end
    ui.name:SetText(icon(I .. TYPE_ICON[team.type], 20) .. "  " .. team.name .. Theme.Hex("muted", "   " .. L[T.LABEL[team.type]]))
    ui.when:SetText(T.WhenText(team) or Theme.Hex("muted", L["No usual day or hour."]))
    ui.count:SetText(countText(team.players))
    local key = T.MyChar(team)
    ui.mine:SetText(key and Theme.Hex("success", string.format(T.Standing(team, key) == "res" and L["%s is a reserve of this team."]
        or L["%s is in this team."], ns.Players.CharInfo(key).name or key))
        or Theme.Hex("muted", L["You are not in this team: you can still sign up to its events, as a reserve."]))
    ui.players:SetItems(rowsOf(team.players))
end

fill = function()
    local teams = T.All()
    local team = T.Get(st.pick)
    if not team and not st.draft then
        -- My own team first, else the first one.
        for _, t in ipairs(teams) do if not team and T.MyChar(t) then team = t end end
        team = team or teams[1]
        st.pick = team and team.id or nil
    end
    local items = {}
    for _, t in ipairs(teams) do
        items[#items + 1] = { key = t.id, name = t.name, icon = I .. TYPE_ICON[t.type], count = T.Count(t.players).n,
            tip = (T.WhenText(t) or L[T.LABEL[t.type]]) .. (T.MyChar(t) and ("\n" .. L["Your team"]) or "") }
    end
    if T.CanEdit() then
        items[#items + 1] = { key = "new", name = L["New team"], icon = I .. "Spell_ChargePositive",
            tip = L["Build a team: a name, a type, players and reserves."] }
    end
    ui.col:Fill(items, st.draft and (st.draft.id or "new") or st.pick)
    ui.view:SetShown(st.draft == nil)
    ui.formPage:SetShown(st.draft ~= nil)
    if st.draft then fillForm() else fillView(team) end
end

-- Open the form: a team's copy, or an empty one.
local function edit(team)
    local d = { type = "pve", days = {}, players = {} }
    if team then
        d.id, d.u, d.name, d.type, d.from, d.to = team.id, team.u, team.name, team.type, team.from, team.to
        for _, n in ipairs(team.days) do d.days[n] = true end
        for i, p in ipairs(team.players) do d.players[i] = { key = p.key, role = p.role, reserve = p.reserve, friend = p.friend } end
    end
    st.draft, st.search = d, ""
    ui.nameBox:SetText(d.name or "")
    ui.search:SetText("")
    st.touched, st.err, st.sure = nil, nil, nil
    fill()
end

local function closeForm()
    st.draft, st.touched, st.err, st.sure = nil, nil, nil, nil
    fill()
end

local function onPick(key)
    if st.draft and st.touched then
        if key ~= (st.draft.id or "new") then
            st.err = L["Save the team or click Cancel first."]
            fillForm()
        end
        return
    end
    st.draft = nil
    if key == "new" then edit(nil) else st.pick = key; fill() end
end

local function save()
    local d = st.draft
    local days = {}
    for n = 1, 7 do if d.days[n] then days[#days + 1] = n end end
    local id, err = T.Save({ id = d.id, u = d.u, name = ui.nameBox:GetText(), type = d.type, days = days, from = d.from, to = d.to,
        players = d.players })
    if not id then st.err = L[err]; fillForm(); return end
    st.pick = id
    closeForm()
    if ns.Toast then ns.Toast.Show(L["Team saved"], L["The guild sees it in Guild > Teams. Choose it when you post an event."]) end
end

----------------------------------------------------------------------
-- Building the page
----------------------------------------------------------------------
local function nameRow(row)
    row.head = W.Text(row, "label", "goldPale")
    row.head:SetPoint("BOTTOMLEFT", 2, 4)
    row.name = W.Text(row, "body")
    row.name:SetPoint("LEFT", 2, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
end

local function smallButton(row, text, tip, fn)
    local b = W.Button(row, text, "ghost", function() if row.item and row.item.p then fn(row.item.p) end end)
    b:SetSize(24, 20)
    b.tooltip = tip
    b.label:ClearAllPoints()
    b.label:SetPoint("CENTER")
    return b
end

local function buildView(page)
    local v = W.Card(page)
    v:SetPoint("TOPLEFT", ui.col, "TOPRIGHT", W.COL_GAP, 0)
    v:SetPoint("BOTTOMRIGHT")
    ui.view = v
    ui.name = W.Text(v, "title", "gold")
    ui.name:SetPoint("TOPLEFT", 14, -14)
    ui.edit = W.Button(v, L["Edit team"], "ghost", function() edit(T.Get(st.pick)) end)
    ui.edit:SetSize(110, 26)
    ui.edit:SetPoint("TOPRIGHT", -12, -12)
    ui.when = W.Text(v, "heading", "goldPale")
    ui.when:SetPoint("TOPLEFT", ui.name, "BOTTOMLEFT", 0, -6)
    ui.count = W.Text(v, "body")
    ui.count:SetPoint("TOPLEFT", ui.when, "BOTTOMLEFT", 0, -8)
    ui.mine = W.Text(v, "small", "inkMuted")
    ui.mine:SetPoint("TOPLEFT", ui.count, "BOTTOMLEFT", 0, -8)
    ui.mine:SetPoint("RIGHT", -12, 0)
    ui.mine:SetJustifyH("LEFT")
    ui.post = W.Button(v, L["Post an event"], "primary", function()
        ns.Window.Show("guild", "calendar", { post = true, team = st.pick })
    end)
    ui.post:SetSize(140, 26)
    ui.post:SetPoint("TOPRIGHT", ui.edit, "BOTTOMRIGHT", 0, -8)
    ui.post.tooltip = L["Opens the Calendar's form, for this team, at its usual hour."]
    ui.players = W.List(v, 24, function(row)
        nameRow(row)
        row.name:SetPoint("RIGHT", -110, 0)
        row.role = W.Text(row, "small", "inkMuted", "RIGHT")
        row.role:SetPoint("RIGHT", -8, 0)
        row:SetScript("OnClick", function(self)
            local p = self.item and self.item.p
            if p and not p.friend then ns.Window.Show("guild", "roster", { char = p.key }) end
        end)
    end, function(row, it)
        row.head:SetText(it.header or "")
        row.name:SetText(it.header and "" or (Theme.ClassText(it.class, it.name) .. Theme.Hex("muted", "  " .. (it.level or "?"))
            .. (it.p.friend and Theme.Hex("goldPale", "  " .. L["(friend)"])
                or (it.online and Theme.Hex("success", "  " .. L["online"]) or ""))))
        local role = it.p and it.p.role
        row.role:SetText(role and (L[role] .. " " .. icon(ROLE_ICON[role], 16)) or "")
    end)
    ui.players:SetPoint("TOPLEFT", ui.mine, "BOTTOMLEFT", 0, -10)
    ui.players:SetPoint("BOTTOMRIGHT", -10, 10)
    ui.empty = W.Text(v, "body", "inkMuted", "CENTER")
    ui.empty:SetPoint("CENTER")
    W.FitWidth(ui.empty, 360)
    ui.empty:SetWordWrap(true)
end

-- The hours: < 8:00 PM > to < 11:00 PM >, 30 minutes a click.
local function stepHour(which, n)
    local d = st.draft
    if not d then return end
    if which == "from" then
        d.from = d.from and (d.from + n * STEP) % T.DAY or 20 * 60
    elseif d.from then
        d.to = ((d.to or d.from + 180 - n * STEP) + n * STEP) % T.DAY
    end
    touch()
    fillForm()
end

local function buildForm(page)
    local pg = CreateFrame("Frame", nil, page)
    pg:SetPoint("TOPLEFT", ui.col, "TOPRIGHT", W.COL_GAP, 0)
    pg:SetPoint("BOTTOMRIGHT")
    ui.formPage = pg
    local c = W.Card(pg)
    c:SetPoint("TOPLEFT")
    c:SetPoint("RIGHT")
    c:SetHeight(FORM_H)
    ui.nameBox = W.Input(c, L["Team name (e.g. Barrow Deeps 1)"])
    ui.nameBox:SetSize(230, 26)
    ui.nameBox:SetPoint("TOPLEFT", 12, -12)
    if ui.nameBox.SetMaxLetters then ui.nameBox:SetMaxLetters(T.NAME_MAX) end
    ui.nameBox:SetScript("OnTextChanged", function(self)
        if st.draft and (self:GetText() or "") ~= (st.draft.name or "") and not st.touched then
            touch()
            ui.status:SetText(dirtyText())
        end
    end)
    ui.types = {}
    local list = {}
    for _, k in ipairs(T.TYPES) do
        local b = W.Button(c, L[T.LABEL[k]], "ghost", function()
            st.draft.type = k
            touch()
            fillForm()
        end)
        b.tooltip = L["A character can be in one team of each type. Players with the matching tag are listed first."]
        ui.types[k] = b
        list[#list + 1] = b
    end
    W.Row(list, 180, 26, 6, function(b) b:SetPoint("LEFT", ui.nameBox, "RIGHT", 10, 0) end)

    local hint = W.Text(c, "label", "inkMuted")
    hint:SetPoint("TOPLEFT", ui.nameBox, "BOTTOMLEFT", 0, -10)
    hint:SetText(L["USUAL DAYS AND HOURS, SERVER TIME (OPTIONAL)"])
    ui.days = {}
    for n = 1, 7 do
        ui.days[n] = W.Button(c, L[T.DAYS[n]], "ghost", function()
            st.draft.days[n] = not st.draft.days[n] or nil
            touch()
            fillForm()
        end)
    end
    W.Row(ui.days, 420, 24, 4, function(b) b:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -4) end)
    local function arrow(text, which, n, tip)
        local b = W.Button(c, text, "ghost", function() stepHour(which, n) end)
        b.tooltip = tip
        return b
    end
    ui.fromLess = arrow("<", "from", -1, L["30 minutes earlier"])
    ui.from = arrow("", "from", 0, L["When the team usually starts. Click to set it."])
    ui.fromMore = arrow(">", "from", 1, L["30 minutes later"])
    ui.toLess = arrow("<", "to", -1, L["30 minutes earlier"])
    ui.to = arrow("", "to", 0, L["When it usually ends. Click to set it."])
    ui.toMore = arrow(">", "to", 1, L["30 minutes later"])
    ui.noHour = W.Button(c, L["No hour"], "ghost", function()
        st.draft.from, st.draft.to = nil, nil
        touch()
        fillForm()
    end)
    W.Row({ ui.fromLess, ui.from, ui.fromMore }, 150, 24, 4, function(b) b:SetPoint("TOPLEFT", ui.days[1], "BOTTOMLEFT", 0, -6) end)
    W.Row({ ui.toLess, ui.to, ui.toMore }, 150, 24, 4, function(b) b:SetPoint("LEFT", ui.fromMore, "RIGHT", 30, 0) end)
    for _, b in ipairs({ ui.fromLess, ui.fromMore, ui.toLess, ui.toMore }) do b:SetWidth(26) end
    for _, b in ipairs({ ui.from, ui.to }) do b:SetWidth(90) end
    local to = W.Text(c, "small", "inkMuted", "CENTER")
    to:SetPoint("LEFT", ui.fromMore, "RIGHT", 0, 0)
    to:SetWidth(30)
    to:SetText(L["to"])
    ui.noHour:SetSize(76, 24)
    ui.noHour:SetPoint("LEFT", ui.toMore, "RIGHT", 10, 0)

    ui.save = W.Button(c, L["Save the team"], "primary", save)
    ui.save:SetSize(130, 26)
    ui.save:SetPoint("TOPLEFT", ui.fromLess, "BOTTOMLEFT", 0, -8)
    ui.cancel = W.Button(c, L["Cancel"], "ghost", closeForm)
    ui.cancel:SetSize(80, 26)
    ui.cancel:SetPoint("LEFT", ui.save, "RIGHT", 6, 0)
    ui.remove = W.Button(c, L["Delete team"], "ghost", function()
        if not st.sure then st.sure = true; fillForm(); return end
        local ok, err = T.Remove(st.draft.id)
        if not ok then st.err, st.sure = L[err], nil; fillForm(); return end
        st.pick = nil
        closeForm()
    end)
    ui.remove:SetSize(150, 26)
    ui.remove:SetPoint("LEFT", ui.cancel, "RIGHT", 6, 0)
    ui.remove.tooltip = L["The team is removed for everyone. Its events stay, open to everyone."]
    ui.status = W.Text(c, "small", "inkMuted")
    ui.status:SetPoint("TOPLEFT", ui.save, "BOTTOMLEFT", 0, -7)
    ui.status:SetPoint("RIGHT", -12, 0)
    ui.status:SetJustifyH("LEFT")
    ui.status:SetWordWrap(false)

    -- Left: the team. Right: who can join.
    local a = W.Card(pg)
    a:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, -10)
    a:SetPoint("BOTTOMRIGHT", pg, "BOTTOM", -5, 0)
    ui.formCount = W.Text(a, "small")
    ui.formCount:SetPoint("TOPLEFT", 10, -10)
    ui.formCount:SetPoint("RIGHT", -8, 0)
    ui.formCount:SetJustifyH("LEFT")
    ui.formCount:SetHeight(32)
    ui.formCount:SetWordWrap(true)
    ui.chosen = W.List(a, 24, function(row)
        nameRow(row)
        row.name:SetPoint("RIGHT", -122, 0)
        row.out = smallButton(row, "X", L["Take out of the team"], function(p)
            for i, x in ipairs(st.draft.players) do if x == p then table.remove(st.draft.players, i) break end end
            touch()
            fillForm()
        end)
        row.out:SetPoint("RIGHT", -6, 0)
        row.move = smallButton(row, L["Reserve"], nil, function(p)
            p.reserve = not p.reserve
            touch()
            fillForm()
        end)
        row.move:SetWidth(56)
        row.move:SetPoint("RIGHT", row.out, "LEFT", -4, 0)
        row.role = smallButton(row, "", nil, function(p)
            p.role = NEXT_ROLE[p.role] or "tank"
            touch()
            fillForm()
        end)
        row.role:SetPoint("RIGHT", row.move, "LEFT", -4, 0)
    end, function(row, it)
        row.head:SetText(it.header or "")
        row.name:SetText(it.header and "" or Theme.ClassText(it.class, it.name))
        for _, b in ipairs({ row.out, row.move, row.role }) do b:SetShown(it.p ~= nil) end
        if not it.p then return end
        row.move:SetBorderColor(it.p.reserve and "gold" or "line")
        row.move.tooltip = it.p.reserve and L["Reserve of the team: click to give a seat."] or L["Has a seat: click to make this player a reserve."]
        row.role.label:SetText(it.p.role and icon(ROLE_ICON[it.p.role], 14) or "?")
        row.role.tooltip = string.format(L["Role: %s. Click to change it."], it.p.role and L[it.p.role] or "?")
    end)
    ui.chosen:SetPoint("TOPLEFT", ui.formCount, "BOTTOMLEFT", 0, -4)
    ui.chosen:SetPoint("BOTTOMRIGHT", -8, 8)

    local b = W.Card(pg)
    b:SetPoint("TOPLEFT", c, "BOTTOM", 5, -10)
    b:SetPoint("BOTTOMRIGHT")
    ui.search = W.Input(b, L["Search a name"])
    ui.search:SetPoint("TOPLEFT", 10, -10)
    ui.search:SetPoint("RIGHT", -10, 0)
    ui.search:SetScript("OnTextChanged", function(self)
        st.search = self:GetText() or ""
        if ui.cands and st.draft then ui.cands.offset = 0; ns.Coalesce("teams.search", 0.2, fillCandidates) end
    end)
    ui.cands = W.List(b, 24, function(row)
        nameRow(row)
        row.name:SetPoint("RIGHT", -96, 0)
        row.info = W.Text(row, "small", "inkMuted", "RIGHT")
        row.info:SetPoint("RIGHT", -6, 0)
        row.info:SetWidth(90)
        row.info:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            local x, d = self.item, st.draft
            if not (x and d) then return end
            if x.other then
                st.err = string.format(L["%s is already in %s. One team per type for each character."], x.name, x.other.name)
                fillForm()
                return
            end
            d.players[#d.players + 1] = { key = x.key, role = T.RoleOf(x.key), friend = x.friend, reserve = false }
            touch()
            fillForm()
        end)
    end, function(row, x)
        row.name:SetText(x.other and Theme.Hex("muted", x.name)
            or (Theme.Hex("success", "+ ") .. Theme.ClassText(x.class, x.name) .. Theme.Hex("muted", "  " .. (x.level or "?"))))
        row.info:SetText(x.other and string.format(L["in %s"], x.other.name) or (x.friend and Theme.Hex("goldPale", L["(friend)"]))
            or (x.tag and Theme.Hex("goldPale", ns.Characters.TagLabel(x.tag) or x.tag)) or (x.online and L["online"]) or "")
    end)
    ui.cands:SetPoint("TOPLEFT", ui.search, "BOTTOMLEFT", 0, -8)
    ui.cands:SetPoint("BOTTOMRIGHT", -8, 8)
    ui.noCand = W.Text(b, "small", "inkMuted", "CENTER")
    ui.noCand:SetPoint("CENTER", ui.cands, "CENTER")
    ui.noCand:SetText(L["Nobody found."])
end

local function build(page)
    ui.col = W.IconColumn(page, onPick)
    ui.col:SetPoint("TOPLEFT", 0, 0)
    ui.col:SetPoint("BOTTOMLEFT", 0, 0)
    buildView(page)
    buildForm(page)
    local function redraw() if ns.Window.Current() == "guild/teams" then fill() end end
    ns.Bus.On("Teams.Changed", redraw)
    ns.Bus.On("Players.Changed", function() ns.Coalesce("teams.players", 1, redraw) end)
end

local function show(_, args)
    if args and args.team and not st.draft then st.pick = args.team end
    if st.draft and not T.CanEdit() then st.draft = nil end      -- no longer an officer
    fill()
end

-- Leaving with a team not saved: a gentle reminder; the form keeps it.
local function leave()
    if st.draft and st.touched and ns.Toast then
        ns.Toast.Show(L["Team not saved"], L["You changed a team but did not click Save the team. Click to go back."],
            function() ns.Window.Show("guild", "teams") end)
    end
end

ns.Window.AddPage({ section = "guild", key = "teams", title = "Teams", order = 10.5, group = "People",
    visible = function() return T.CanEdit() or #T.All() > 0 end, build = build, show = show, leave = leave })
