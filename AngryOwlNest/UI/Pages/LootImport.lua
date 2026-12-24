----------------------------------------------------------------------
-- Angry Owl Nest - My hub > My loot & reserves > Import a list (D140)
--
-- For the organiser and the officers: soft reserves that pick-up players made
-- on a website (Modules/ReserveImport.lua). Top to bottom: the three steps and
-- the box to paste in, the players read from the list with what to check, and
-- the bar with "Save the list", always in view (docs/UI.md 4b).
-- It takes the place of the page until Back is clicked.
--   ns.LootImport.Build(page, onBack) -> view; view:Open(eventKey, at), view:Fill()
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local RI = ns.ReserveImport
local LootImport = {}
ns.LootImport = LootImport

local GAP, PAD = 10, 12

local STEPS = "1.  " .. L["On softres.it, pick the edition Forever, create your raid and give its link to the players. They write their full character name."]
    .. "\n2.  " .. L["When they are done, open that page, click Gargul (or CSV) and copy the text it shows."]
    .. "\n3.  " .. L["Click in the box below, press Ctrl+V, check the players, then Save the list."]

local function itemText(it)
    local name, icon = ns.LootList.ItemInfo(it.id)
    local text = "|T" .. tostring(icon) .. ":16:16|t " .. W.ItemLink(it.id, name)
    if it.off == "hard" then return text .. Theme.Hex("danger", " " .. L["(hard reserved: does not count)"]) end
    if it.off == "limit" then return text .. Theme.Hex("danger", " " .. L["(one too many: does not count)"]) end
    if it.unknown then return text .. Theme.Hex("danger", " " .. L["(not in this raid's loot list)"]) end
    return text
end

function LootImport.Build(page, onBack)
    local v = CreateFrame("Frame", nil, page)
    v:SetPoint("TOPLEFT", 0, 0)
    v:SetPoint("BOTTOMRIGHT", -8, 8)
    v:Hide()
    local st = {}                          -- { key, at, draft, err }

    -- The event, the steps and the box to paste in.
    local top = W.IconCard(v, "INV_Scroll_03", L["IMPORT SOFT RESERVES"])
    top:SetPoint("TOPLEFT")
    top:SetPoint("RIGHT")
    local back = W.Button(top, L["Back"], "ghost", function() onBack() end)
    back:SetSize(90, 24)
    back:SetPoint("TOPRIGHT", -PAD, -8)
    local site = W.Button(top, L["Copy softres.it"], "ghost", function()
        W.CopyWindow(nil, "softres.it", "https://softres.it", L["Ctrl+C to copy, then paste it in your web browser."])
    end)
    site:SetSize(120, 24)
    site:SetPoint("RIGHT", back, "LEFT", -8, 0)
    site.tooltip = L["The game cannot open a web page: copy the address and paste it in your web browser."]
    local event = W.Text(top, "small", "goldPale")
    event:SetPoint("TOPLEFT", PAD, -38)
    event:SetPoint("RIGHT", -PAD, 0)
    event:SetJustifyH("LEFT")
    event:SetWordWrap(false)
    local steps = W.Text(top, "body", "ink")
    steps:SetPoint("TOPLEFT", event, "BOTTOMLEFT", 0, -8)
    steps:SetPoint("RIGHT", -PAD, 0)
    steps:SetJustifyH("LEFT")
    steps:SetWordWrap(true)
    steps:SetText(STEPS)
    local paste = W.TextArea(top)
    paste:SetPoint("TOPLEFT", steps, "BOTTOMLEFT", 0, -8)
    paste:SetPoint("RIGHT", -PAD, 0)
    paste:SetHeight(54)
    local function size()
        top:SetHeight(38 + (event:GetStringHeight() or 12) + 8 + (steps:GetStringHeight() or 60) + 8 + 54 + PAD)
    end
    top:SetScript("OnSizeChanged", size)
    size()

    -- Save, never scrolled away.
    local bar
    bar = W.ActionBar(v, L["Save the list"], function(self)
        if not st.draft then return end
        local ok, err = RI.Save(st.key, st.draft, st.at)
        if ok then
            st.draft, st.err = nil, nil
            paste:SetText("")
            self:Confirm()
        end
        v:Fill()
        bar.state:SetText(ok and Theme.Hex("success", L["Saved: sent to the guild."]) or Theme.Hex("danger", L[err or "Could not save: try again."]))
    end)
    bar:SetPoint("BOTTOMLEFT")
    bar:SetPoint("RIGHT")
    local remove = W.Button(bar, L["Remove the list"], "ghost", function()
        local ok, err = RI.Remove(st.key, st.at)
        v:Fill()
        bar.state:SetText(ok and Theme.Hex("success", L["List removed: only the reserves made in the add-on count."]) or Theme.Hex("danger", L[err]))
    end)
    remove:SetSize(130, 28)
    remove:SetPoint("RIGHT", -10, 0)
    remove.tooltip = L["Takes the imported reserves out of this event. Reserves made in the add-on stay."]
    bar.state:ClearAllPoints()
    bar.state:SetPoint("LEFT", bar.save, "RIGHT", 12, 0)
    bar.state:SetPoint("RIGHT", remove, "LEFT", -10, 0)
    bar.state:SetJustifyH("LEFT")

    -- The players of the list.
    local card = W.Card(v)
    card:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -GAP)
    card:SetPoint("RIGHT")
    card:SetPoint("BOTTOM", bar, "TOP", 0, GAP)
    local sum = W.Text(card, "body", "goldPale")
    sum:SetPoint("TOPLEFT", PAD, -10)
    sum:SetPoint("RIGHT", -PAD, 0)
    sum:SetJustifyH("LEFT")
    sum:SetWordWrap(true)
    local list = W.List(card, 36, function(row)
        row.name = W.Text(row, "body")
        row.name:SetPoint("TOPLEFT", 4, -3)
        row.name:SetPoint("RIGHT", row, "LEFT", 260, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.word = W.Text(row, "small", "inkMuted", "RIGHT")
        row.word:SetPoint("TOPRIGHT", -4, -4)
        row.word:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
        row.word:SetWordWrap(false)
        row.items = W.Text(row, "small")
        row.items:SetPoint("BOTTOMLEFT", 4, 2)
        row.items:SetPoint("RIGHT", -4, 0)
        row.items:SetJustifyH("LEFT")
        row.items:SetWordWrap(false)
        W.EnableLinks(row)
    end, function(row, it)
        row.name:SetText(it.class and Theme.ClassText(it.class, it.name) or it.name)
        row.word:SetText(it.word and Theme.Hex(it.ok and "success" or it.badName and "danger" or "muted", L[it.word]) or "")
        local parts = {}
        for i, x in ipairs(it.items) do parts[i] = itemText(x) end
        row.items:SetText(table.concat(parts, "    "))
    end)
    list:SetPoint("TOPLEFT", sum, "BOTTOMLEFT", -4, -8)
    list:SetPoint("BOTTOMRIGHT", -8, 8)

    -- The line above the players: how many, and what the save will change.
    local function summary(ev, rows, draft)
        local reserves, bad, foreign = 0, 0, 0
        for _, r in ipairs(rows) do
            if r.bad then bad = bad + 1 end
            for _, it in ipairs(r.items) do
                reserves = reserves + 1
                if it.unknown then foreign = foreign + 1 end
            end
        end
        local text = string.format(L["%d players, %d reserves."], #rows, reserves) .. " "
            .. (bad > 0 and Theme.Hex("danger", string.format(L["%d to check, shown first."], bad)) or Theme.Hex("success", L["Nothing to check."]))
        if foreign * 2 > reserves then
            text = text .. "\n" .. Theme.Hex("danger", string.format(L["Most of these items do not drop in %s: is it the list of another raid?"],
                (ns.Loot.Get(ev.instance) or {}).n or "?"))
        end
        if draft then
            if (ev.reserves or 0) == 0 then
                text = text .. "\n" .. string.format(L["Soft reserves are off for this event: saving turns them on, %d each."], RI.LimitFor(ev, draft.players))
            end
            local more = 0
            for _, id in ipairs(draft.hr) do if not ns.Reserves.IsHard(ev, id) then more = more + 1 end end
            if more > 0 then text = text .. "\n" .. string.format(L["Saving also adds the website's %d hard reserve(s) to the event."], more) end
        end
        return text
    end

    function v:Fill()
        local ev = st.key and ns.Events.Get(st.key)
        if not ev or ev.cancelled or not ns.Events.CanEdit(ev) then onBack() return end
        event:SetText(ev.title .. "  -  " .. ns.Events.WhenServer(st.at or ev.at))
        local saved = RI.For(ev, st.at)
        local shown = st.draft or saved
        local rows = shown and RI.Check(ev, shown.players, st.draft and st.draft.hr) or {}
        if shown then sum:SetText(summary(ev, rows, st.draft))
        else sum:SetText(Theme.Hex("muted", L["No list imported yet. The players of the list show here as soon as you paste it."])) end
        list:SetItems(rows)
        bar.save:SetDisabled(not st.draft)
        remove:SetShown(saved ~= nil)
        if st.err then bar.state:SetText(Theme.Hex("danger", L[st.err]))
        elseif st.draft then bar.state:SetText(Theme.Hex("goldBright", L["Not saved yet: click Save the list."]))
        elseif saved then
            bar.state:SetText(Theme.Hex("muted", string.format(L["List saved by %s, %s."], ns.Players.CharInfo(saved.by).name or saved.by,
                ns.Events.WhenServer(saved.u))))
        else bar.state:SetText("") end
        size()
    end

    -- Read as soon as something is pasted: no button for it.
    function v:Read(text)
        if (text or ""):match("^%s*$") then st.draft, st.err = nil, nil
        else st.draft, st.err = RI.Read(text) end
        list.offset = 0
        self:Fill()
    end
    paste.box:SetScript("OnTextChanged", function(self, byUser)
        if not byUser then return end                 -- emptied by the add-on after a save
        ns.Coalesce("loot.import", 0.3, function() if v:IsShown() then v:Read(self:GetText()) end end)
    end)

    function v:Open(key, at)
        if st.key ~= key or st.at ~= at then
            st.key, st.at, st.draft, st.err = key, at, nil, nil
            paste:SetText("")
        end
        self:Show()
        self:Fill()
    end
    -- A list read but not saved.
    function v:Dirty() return st.draft ~= nil and st.key or nil end
    return v
end
