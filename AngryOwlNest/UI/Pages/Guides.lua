----------------------------------------------------------------------
-- Angry Owl Nest - Encyclopedia > Raids and Encyclopedia > Dungeons
-- (one "Guides" page until Kawa split it, 2026-12-11; Raid > Guides before D54).
-- Two pages made by the same code: each lists only its own kind.
-- Left: raids (or dungeons), click one to see its bosses, with a search.
-- Right: the page (facts or strategy, gear, consumables). Members propose a
-- change; officers edit directly, add a boss or a dungeon, and review the
-- members' proposals.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local G = ns.Guides

local LIST_W = 250

-- The kind ("raid" or "dungeon") of a page, a boss taking its instance's kind.
local function kindOf(p)
    if not p then return nil end
    if p.kind == "boss" then return p.parent and p.parent.kind end
    return p.kind
end

local function makePage(KIND, KEY)
local PATH = "encyclopedia/" .. KEY
local st = { selected = nil, open = {}, text = "", mode = "read", edit = nil }
local ui = {}

local function kindLabel(p)
    if p.kind == "raid" then return string.format(L["Raid, %d players"], p.size or 0) end
    if p.kind == "dungeon" then return L["Dungeon"] end
    return L["Boss"]
end

----------------------------------------------------------------------
-- Reading
----------------------------------------------------------------------
local function pageText(p)
    local parts = {}
    if p.o then parts[#parts + 1] = p.o
    elseif p.kind == "boss" then parts[#parts + 1] = Theme.Hex("muted", L["No strategy yet. You can propose one: it is checked by an officer first."])
    else parts[#parts + 1] = Theme.Hex("muted", L["Nothing written yet. You can propose a text."]) end
    if p.kind ~= "boss" and #p.bosses > 0 then
        local names = {}
        for i, b in ipairs(p.bosses) do names[i] = i .. ". " .. b.name end
        parts[#parts + 1] = Theme.Hex("gold", L["BOSSES"]) .. "\n" .. table.concat(names, "\n")
    end
    if p.kind == "boss" and ns.BossHealth then
        -- Its real health, noted by a guildmate who targeted it (Modules/BossHealth.lua).
        local B = ns.BossHealth
        local b = B.Of(p.name)
        if b then
            local lines = { string.format(L["Health %s"], B.Format(b.hp))
                .. (b.mp and b.mp > 0 and ("   " .. string.format(L["Mana %s"], B.Format(b.mp))) or "") }
            local what = {}
            if b.type then what[#what + 1] = b.type end
            if b.family then what[#what + 1] = b.family end
            if b.level then what[#what + 1] = b.level == -1 and L["level ??"] or string.format(L["level %d"], b.level) end
            if #what > 0 then lines[#lines + 1] = table.concat(what, ", ") end
            if #b.spells > 0 then
                local names = {}
                for i, id in ipairs(b.spells) do names[i] = B.SpellName(id) end
                lines[#lines + 1] = L["Seen casting: "] .. table.concat(names, ", ")
            end
            lines[#lines + 1] = Theme.Hex("muted", string.format(L["Noted by %s, %s."],
                (ns.Players.CharInfo(b.by) or {}).name or b.by, W.Ago(b.at)))
            parts[#parts + 1] = Theme.Hex("gold", L["WHAT THE GAME SHOWS"]) .. "\n" .. table.concat(lines, "\n")
        else
            parts[#parts + 1] = Theme.Hex("gold", L["WHAT THE GAME SHOWS"]) .. "\n"
                .. Theme.Hex("muted", L["Not seen yet: target the boss out of combat and the add-on notes it."])
        end
    end
    if p.g then parts[#parts + 1] = Theme.Hex("gold", L["GEAR"]) .. "\n" .. p.g end
    if p.c then parts[#parts + 1] = Theme.Hex("gold", L["CONSUMABLES"]) .. "\n" .. p.c end
    return table.concat(parts, "\n\n")
end

local setMode   -- defined below

local function fillRead()
    local r = ui.read
    local p = G.Get(st.selected)
    r.empty:SetShown(not p)
    r.content:SetShown(p ~= nil)
    if not p then return end
    r.title:SetText(p.name)
    local sub = { kindLabel(p) }
    if p.parent then sub[#sub + 1] = p.parent.name end
    if p.level then sub[#sub + 1] = string.format(L["level %s"], p.level) end
    if p.where then sub[#sub + 1] = p.where end
    r.sub:SetText(table.concat(sub, "  -  "))
    r.by:SetText(p.at and Theme.Hex("muted", string.format(L["Written by %s, %s"],
        (ns.Players.CharInfo(p.by) or {}).name or p.by, W.Ago(p.at)))
        or (p.builtin and Theme.Hex("muted", L["Text shipped with the add-on."]) or ""))
    local warn = p.unverified and (Theme.Hex("ember", L["UNVERIFIED: notes gathered from the first kills and the game files ("]
        .. p.unverified .. L["). Check in game; propose a fix if it is wrong."]) .. "\n\n") or ""
    r.body:SetText(warn .. pageText(p))
    local officer = G.CanEdit()
    r.edit.label:SetText(officer and L["Edit"] or L["Propose a change"])
    r.addBoss:SetShown(p.kind ~= "boss")
    r.remove:SetShown(officer)
    local n = #G.Proposals()
    r.review:SetShown(officer)
    r.review.label:SetText(string.format(L["Proposals (%d)"], n))
end

----------------------------------------------------------------------
-- The left list (instances, and the bosses of the open one)
----------------------------------------------------------------------
local function fillList()
    local items = {}
    for _, inst in ipairs(G.Search(st.text)) do
        if inst.kind == KIND then
            items[#items + 1] = inst
            if st.open[inst.id] or st.text ~= "" then
                for _, b in ipairs(inst.bosses) do items[#items + 1] = b end
            end
        end
    end
    ui.list:SetItems(items)
end

local function refresh()
    fillList()
    if st.mode == "read" then fillRead() end
end

----------------------------------------------------------------------
-- Editing (officer: saves; member: proposes)
----------------------------------------------------------------------
-- st.edit = { pageId, kind, parent, isNew, proposal }
local function openEditor(edit, fields)
    st.edit = edit
    local e = ui.editor
    e.title:SetText(edit.proposal and L["Proposal to review"] or (edit.isNew and (edit.kind == "boss" and L["New boss"]
        or L["New dungeon or raid"]) or L["Edit the page"]))
    e.from:SetText(edit.proposal and string.format(L["From %s, %s. Fix it if needed, then approve."],
        edit.proposal.byName, W.Ago(edit.proposal.at)) or (G.CanEdit() and "" or L["An officer checks it before the guild sees it."]))
    e.name:SetText(fields.n or "")
    e.text:SetText(fields.o or "")
    e.gear:SetText(fields.g or "")
    e.cons:SetText(fields.c or "")
    e.err:SetText("")
    e.kindRaid:SetShown(edit.isNew and edit.kind ~= "boss")
    e.kindDungeon:SetShown(edit.isNew and edit.kind ~= "boss")
    e.save.label:SetText(edit.proposal and L["Approve"] or (G.CanEdit() and L["Save"] or L["Send the proposal"]))
    e.reject:SetShown(edit.proposal ~= nil)
    setMode("edit")
end

local function syncKind()
    local e = ui.editor
    e.kindRaid:SetBorderColor(st.edit and st.edit.kind == "raid" and "gold" or "line")
    e.kindDungeon:SetBorderColor(st.edit and st.edit.kind == "dungeon" and "gold" or "line")
end

local function saveEditor()
    local e, ed = ui.editor, st.edit
    local fields = { n = e.name:GetText(), o = e.text:GetText(), g = e.gear:GetText(), c = e.cons:GetText() }
    local id = ed.pageId
    if ed.isNew then
        id = G.NewId(fields.n, ed.kind == "boss" and ed.parent or nil)
        if not id then e.err:SetText(L["Give it a name."]); return end
        if G.Get(id) then e.err:SetText(L["That page already exists."]); return end
    end
    local ok, err
    if ed.proposal then ok, err = G.Approve(ed.proposal, fields)
    elseif G.CanEdit() then ok, err = G.Save(id, fields, ed.kind, ed.parent)
    else ok, err = G.Propose(id, fields, ed.kind, ed.parent) end
    if not ok then e.err:SetText(L[err or "Unknown page."]); return end
    if not G.CanEdit() then ns.Print(L["Proposal sent: an officer will check it."]) end
    if G.Get(id) then st.selected = id end
    setMode(ed.proposal and "review" or "read")
end

----------------------------------------------------------------------
-- Proposals (officers)
----------------------------------------------------------------------
local function fillReview()
    local list = G.Proposals()
    ui.review.list:SetItems(list)
    ui.review.none:SetShown(#list == 0)
end

setMode = function(mode)
    st.mode = mode
    ui.read:SetShown(mode == "read")
    ui.editor:SetShown(mode == "edit")
    ui.review:SetShown(mode == "review")
    if mode == "read" then fillRead() elseif mode == "review" then fillReview() else syncKind() end
    fillList()
end

----------------------------------------------------------------------
local function build(page)
    -- Left
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 8, -4)
    left:SetPoint("BOTTOMLEFT", 8, 8)
    left:SetWidth(LIST_W)
    local search = W.Input(left, KIND == "raid" and L["Search a raid or boss"] or L["Search a dungeon or boss"])
    search:SetPoint("TOPLEFT")
    search:SetPoint("RIGHT")
    search:HookScript("OnTextChanged", function(self)
        st.text = self:GetText() or ""
        fillList()
    end)
    local addInst = W.Button(left, KIND == "raid" and L["Add a raid"] or L["Add a dungeon"], "ghost", function()
        openEditor({ kind = KIND, isNew = true }, {})
    end)
    addInst:SetHeight(26)
    addInst:SetPoint("BOTTOMLEFT")
    addInst:SetPoint("RIGHT")
    ui.list = W.List(left, 26, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0)
        row.label = W.Text(row, "body")
        row.label:SetPoint("LEFT", 8, 0)
        row.label:SetPoint("RIGHT", -30, 0)
        row.n = W.Text(row, "small", "inkMuted", "RIGHT")
        row.n:SetPoint("RIGHT", -6, 0)
        row:SetScript("OnEnter", function(self) if self.item and not self.item.header then self.bg:SetAlpha(0.5) end end)
        row:SetScript("OnLeave", function(self)
            self.bg:SetAlpha(self.item and self.item.id == st.selected and 1 or 0)
        end)
        row:SetScript("OnClick", function(self)
            local it = self.item
            if not it or it.header then return end
            if it.kind ~= "boss" then st.open[it.id] = not (st.selected == it.id and st.open[it.id]) end
            st.selected = it.id
            setMode("read")
        end)
    end, function(row, it)
        if it.header then
            row.label:SetText(Theme.Hex("gold", it.text))
            row.n:SetText("")
            row.bg:SetAlpha(0)
            return
        end
        if it.kind == "boss" then
            row.label:SetText("     " .. it.name)
            row.label:SetTextColor(Theme.Color(it.o and "ink" or "inkMuted"))
            row.n:SetText("")
        else
            row.label:SetText((st.open[it.id] and "- " or "+ ") .. it.name)
            row.label:SetTextColor(Theme.Color("ink"))
            row.n:SetText(#it.bosses > 0 and tostring(#it.bosses) or "")
        end
        row.bg:SetAlpha(it.id == st.selected and 1 or 0)
    end)
    ui.list:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8)
    ui.list:SetPoint("BOTTOMRIGHT", addInst, "TOPRIGHT", 0, 8)

    -- Right
    local panel = W.Panel(page, "surfaceRaised")
    panel:SetPoint("TOPLEFT", left, "TOPRIGHT", 12, 0)
    panel:SetPoint("BOTTOMRIGHT", -8, 8)

    -- Read
    local r = CreateFrame("Frame", nil, panel)
    r:SetAllPoints()
    ui.read = r
    r.empty = W.Text(r, "body", "inkMuted", "CENTER")
    r.empty:SetPoint("CENTER")
    r.empty:SetWidth(380)
    r.empty:SetWordWrap(true)
    r.empty:SetText(L["Pick a raid or a dungeon. Everything here is readable without leaving the game."])
    local c = CreateFrame("Frame", nil, r)
    c:SetPoint("TOPLEFT", 16, -14)
    c:SetPoint("BOTTOMRIGHT", -16, 12)
    r.content = c
    r.title = W.Text(c, "display", "gold")
    r.title:SetPoint("TOPLEFT")
    r.title:SetPoint("RIGHT")
    r.sub = W.Text(c, "small", "goldPale")
    r.sub:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -4)
    r.sub:SetPoint("RIGHT")
    r.by = W.Text(c, "small", "inkMuted")
    r.by:SetPoint("TOPLEFT", r.sub, "BOTTOMLEFT", 0, -2)
    r.edit = W.Button(c, "", "primary", function()
        local p = G.Get(st.selected)
        if p then openEditor({ pageId = p.id, kind = p.kind, parent = p.parent and p.parent.id },
            { n = p.name, o = p.o, g = p.g, c = p.c }) end
    end)
    r.addBoss = W.Button(c, L["Add a boss"], "ghost", function()
        local p = G.Get(st.selected)
        if p then openEditor({ kind = "boss", parent = p.id, isNew = true }, {}) end
    end)
    r.review = W.Button(c, "", "ghost", function() setMode("review") end)
    r.remove = W.Button(c, L["Remove"], "ghost", function()
        local p = G.Get(st.selected)
        if not p then return end
        if r.remove.armed ~= p.id then
            r.remove.armed = p.id
            r.remove.label:SetText(L["Click again to remove"])
            return
        end
        r.remove.armed = nil
        r.remove.label:SetText(L["Remove"])
        if G.Remove(p.id) then st.selected = p.parent and p.parent.id or nil end
        setMode("read")
    end)
    W.Row({ r.edit, r.addBoss, r.review, r.remove }, 460, 28, 6, function(b) b:SetPoint("BOTTOMLEFT") end)
    r.body = W.ScrollText(c, "body")
    r.body:SetPoint("TOPLEFT", r.by, "BOTTOMLEFT", 0, -12)
    r.body:SetPoint("RIGHT", -22, 0)
    r.body:SetPoint("BOTTOM", r.edit, "TOP", 0, 12)

    -- Editor
    local e = CreateFrame("Frame", nil, panel)
    e:SetPoint("TOPLEFT", 16, -14)
    e:SetPoint("BOTTOMRIGHT", -16, 12)
    e:Hide()
    ui.editor = e
    e.title = W.Text(e, "title", "gold")
    e.title:SetPoint("TOPLEFT")
    e.from = W.Text(e, "small", "goldPale")
    e.from:SetPoint("TOPLEFT", e.title, "BOTTOMLEFT", 0, -4)
    e.from:SetPoint("RIGHT")
    local function label(text, anchor, y)
        local l = W.Text(e, "label", "inkMuted")
        l:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, y or -10)
        l:SetText(text)
        return l
    end
    local ln = label(L["NAME"], e.from)
    e.name = W.Input(e, L["Name"])
    e.name:SetPoint("TOPLEFT", ln, "BOTTOMLEFT", 0, -4)
    e.name:SetWidth(260)
    e.kindRaid = W.Button(e, L["Raid"], "ghost", function() if st.edit then st.edit.kind = "raid"; syncKind() end end)
    e.kindDungeon = W.Button(e, L["Dungeon"], "ghost", function() if st.edit then st.edit.kind = "dungeon"; syncKind() end end)
    e.kindRaid:SetSize(90, 24)
    e.kindRaid:SetPoint("LEFT", e.name, "RIGHT", 10, 0)
    e.kindDungeon:SetSize(90, 24)
    e.kindDungeon:SetPoint("LEFT", e.kindRaid, "RIGHT", 6, 0)
    local lt = label(L["TEXT: what to know, the strategy"], e.name)
    e.cancel = W.Button(e, L["Cancel"], "ghost", function()
        setMode(st.edit and st.edit.proposal and "review" or "read")
    end)
    e.reject = W.Button(e, L["Reject"], "ghost", function()
        if st.edit and st.edit.proposal then G.Reject(st.edit.proposal) end
        setMode("review")
    end)
    e.save = W.Button(e, "", "primary", saveEditor)
    W.Row({ e.cancel, e.reject, e.save }, 420, 30, 8, function(b) b:SetPoint("BOTTOMLEFT") end)
    e.err = W.Text(e, "small", "danger")
    e.err:SetPoint("BOTTOMLEFT", e.cancel, "TOPLEFT", 0, 8)
    e.err:SetPoint("RIGHT")
    e.cons = W.TextArea(e, G.SHORT_MAX)
    e.cons:SetPoint("BOTTOMLEFT", e.err, "TOPLEFT", 0, 8)
    e.cons:SetPoint("RIGHT")
    e.cons:SetHeight(52)
    local lc = W.Text(e, "label", "inkMuted")
    lc:SetPoint("BOTTOMLEFT", e.cons, "TOPLEFT", 0, 4)
    lc:SetText(L["CONSUMABLES (potions, flasks, food...)"])
    e.gear = W.TextArea(e, G.SHORT_MAX)
    e.gear:SetPoint("BOTTOMLEFT", lc, "TOPLEFT", 0, 8)
    e.gear:SetPoint("RIGHT")
    e.gear:SetHeight(52)
    local lg = W.Text(e, "label", "inkMuted")
    lg:SetPoint("BOTTOMLEFT", e.gear, "TOPLEFT", 0, 4)
    lg:SetText(L["GEAR (resistances, items to bring...)"])
    e.text = W.TextArea(e, G.TEXT_MAX)
    e.text:SetPoint("TOPLEFT", lt, "BOTTOMLEFT", 0, -4)
    e.text:SetPoint("RIGHT")
    e.text:SetPoint("BOTTOM", lg, "TOP", 0, 10)

    -- Proposals
    local v = CreateFrame("Frame", nil, panel)
    v:SetPoint("TOPLEFT", 16, -14)
    v:SetPoint("BOTTOMRIGHT", -16, 12)
    v:Hide()
    ui.review = v
    local vt = W.Text(v, "title", "gold")
    vt:SetPoint("TOPLEFT")
    vt:SetText(L["Proposals from members"])
    local back = W.Button(v, L["Back"], "ghost", function() setMode("read") end)
    back:SetSize(100, 26)
    back:SetPoint("TOPRIGHT")
    v.list = W.List(v, 44, function(row)
        row.bg = W.Surface(row, "surface", "md")
        row.page = W.Text(row, "heading")
        row.page:SetPoint("TOPLEFT", 10, -6)
        row.page:SetPoint("RIGHT", -110, 0)
        row.by = W.Text(row, "small", "inkMuted")
        row.by:SetPoint("BOTTOMLEFT", 10, 6)
        row.open = W.Button(row, L["Review"], "ghost", function()
            local p = row.item
            if p then openEditor({ pageId = p.d.p, kind = p.d.k, parent = p.d.i, proposal = p, isNew = p.page == nil },
                { n = p.d.n or (p.page and p.page.name), o = p.d.o, g = p.d.g, c = p.d.c }) end
        end)
        row.open:SetSize(96, 26)
        row.open:SetPoint("RIGHT", -8, 0)
    end, function(row, p)
        row.page:SetText((p.page and p.page.name or (p.d.n or p.d.p))
            .. (p.page and "" or Theme.Hex("success", "  " .. L["(new)"])))
        row.by:SetText(string.format(L["by %s, %s"], p.byName, W.Ago(p.at)))
    end)
    v.list:SetPoint("TOPLEFT", vt, "BOTTOMLEFT", 0, -14)
    v.list:SetPoint("BOTTOMRIGHT")
    v.none = W.Text(v, "body", "inkMuted", "CENTER")
    v.none:SetPoint("CENTER")
    v.none:SetText(L["No proposal waiting."])

    ns.Bus.On("BossHealth.Changed", function()
        if ns.Window.Current() == PATH and st.mode ~= "review" then refresh() end
    end)
    ns.Bus.On("Guides.Changed", function()
        if ns.Window.Current() == PATH then
            if st.mode == "review" then fillReview() end
            refresh()
        end
    end)
end

local function show(_, args)
    if args and args.page and kindOf(G.Get(args.page)) == KIND then st.selected = args.page end
    if kindOf(G.Get(st.selected)) ~= KIND then st.selected = nil end
    if st.mode ~= "edit" then setMode(st.mode == "review" and "review" or "read") end
end

return build, show
end

do
    local build, show = makePage("raid", "raids")
    ns.Window.AddPage({ section = "encyclopedia", key = "raids", title = "Raids", order = 40, build = build, show = show })
    build, show = makePage("dungeon", "dungeons")
    ns.Window.AddPage({ section = "encyclopedia", key = "dungeons", title = "Dungeons", order = 50, build = build, show = show })
end
