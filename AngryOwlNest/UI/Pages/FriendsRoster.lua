----------------------------------------------------------------------
-- Angry Owl Nest - Guild > Friends of the guild (D83, Kawa 2026-12-14)
-- Every friend of the guild who came by in the last 30 days, ONE line per
-- person (D134, Kawa 2026-12-23): the main character (own guild, level, class,
-- the 2 specs they play), their other level 60s by name, what they got in our
-- raids (loot history, all characters). A click unfolds the other characters.
-- Gear: the add-on can only read gear by inspecting a player near you
-- (right-click > Inspect in the game); there is no armory for them here.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L

local ui = { filter = "" }

local function className(class)
    return (LOCALIZED_CLASS_NAMES_MALE and class and LOCALIZED_CLASS_NAMES_MALE[class]) or class or "?"
end

local function itemName(id)
    local name = ns.LootList and ns.LootList.ItemInfo and ns.LootList.ItemInfo(id)
    return name or ("item " .. tostring(id))
end

local function matches(f, q)
    return ns.Util.Lower(f.name or f.key):find(q, 1, true) ~= nil or ns.Util.Lower(f.guild or ""):find(q, 1, true) ~= nil
end

-- Rows: { g = friend, f = character shown, main = true } then, unfolded, { g, f } per other character.
local function fill()
    local q = ns.Util.Lower(ui.filter or "")
    local only = ns.Store.Settings().friendsTop == true
    local list, n, hidden = {}, 0, 0
    for _, g in ipairs(ns.Guests.FriendLines()) do
        local hit, alt = q == "", false
        for i, f in ipairs(g.chars) do
            if q ~= "" and matches(f, q) then hit = true; if i > 1 and not matches(g.main, q) then alt = true end end
        end
        if hit and only and not g.top then hidden = hidden + 1
        elseif hit then
            n = n + 1
            local open = #g.chars > 1 and (ui.open[g.main.key] or alt) or false     -- found by an alt's name: unfolded
            list[#list + 1] = { g = g, f = g.main, main = true, open = open }
            for i = 2, open and #g.chars or 1 do list[#list + 1] = { g = g, f = g.chars[i] } end
        end
    end
    ui.list:SetItems(list)
    ui.top.label:SetText(W.Tick(only, L["Level 60 only"]))
    ui.count:SetText(string.format(L["%d friends of the guild (last 30 days)"], n)
        .. (hidden > 0 and string.format(L[", %d hidden: no level 60"], hidden) or ""))
    ui.none:SetShown(#list == 0)
    ui.none:SetText((hidden > 0 or q ~= "") and L["No friend of the guild matches."]
        or L["No friend of the guild yet. Right-click a player > Invite as friend of the guild: once they connect, they show up here."])
end

-- "[+] Also level 60: Rina Vale, Tom Ash  -  8 more characters"
local function othersText(x)
    local tops, rest = {}, 0
    for i, f in ipairs(x.g.chars) do
        if i > 1 then
            if (f.level or 0) >= ns.Guests.TOP_LEVEL then tops[#tops + 1] = Theme.ClassText(f.class, f.name or f.key)
            else rest = rest + 1 end
        end
    end
    if #tops == 0 and rest == 0 then return "" end
    local out = {}
    if #tops > 0 then out[1] = Theme.Hex("muted", L["Also level 60: "]) .. table.concat(tops, ", ") end
    if rest > 0 then
        out[#out + 1] = Theme.Hex("goldPale", string.format(rest == 1 and L["%d other character"] or L["%d other characters"], rest))
    end
    return "|TInterface\\Buttons\\UI-" .. (x.open and "Minus" or "Plus") .. "Button-Up:14:14|t " .. table.concat(out, "  -  ")
end

-- Officers: a trusted friend posts raids. One tick per person: it covers the
-- main and the other level 60s; taken off, it goes from all their characters.
local function toggleTrust(g)
    local on = not g.trusted
    for i, f in ipairs(g.chars) do
        local has = ns.Rules.TrustedFriend(f.key) == true
        if (on and not has and (i == 1 or (f.level or 0) >= ns.Guests.TOP_LEVEL)) or (not on and has) then
            local ok, err = ns.Rules.SetTrustedFriend(f.key, on)
            if not ok then ns.Print(L[err] or err); break end
        end
    end
    fill()
end

local function build(page)
    ui.open = {}
    local head = W.Text(page, "heading", "gold")
    head:SetPoint("TOPLEFT", 16, -8)
    head:SetText(L["Players outside the guild who sign up to our events with the add-on."])
    ui.count = W.Text(page, "label", "inkMuted")
    ui.count:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -6)
    ui.search = W.Input(page, L["Search a name or a guild"], 220)
    ui.search:SetPoint("TOPLEFT", 22, -52)
    ui.search:SetScript("OnTextChanged", function(self)
        ui.filter = self:GetText() or ""
        ns.Coalesce("friends.search", 0.3, fill)
    end)
    -- A filter, not a choice to save (docs/UI.md 8): it acts at once and is remembered.
    ui.top = W.Button(page, "", "ghost", function()
        ns.Store.Settings().friendsTop = not ns.Store.Settings().friendsTop
        fill()
    end)
    ui.top:SetSize(150, 24)
    ui.top:SetPoint("LEFT", ui.search, "RIGHT", 10, 0)
    ui.top.tooltip = L["Shows only the friends who have at least one level 60 character."]
    W.InCard(ui.search, 6, ui.top)

    ui.list = W.List(page, 72, function(row)
        row.bg = W.Box(row, "glass", "lineGold", "md")
        row.icon = W.ClassIcon(row, 30)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("RIGHT", row, "CENTER", 40, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
        row.sub:SetPoint("RIGHT", row, "CENTER", 40, 0)
        row.sub:SetJustifyH("LEFT")
        row.sub:SetWordWrap(false)
        row.others = W.Text(row, "small")
        row.others:SetPoint("TOPLEFT", row.sub, "BOTTOMLEFT", 0, -4)
        row.others:SetPoint("RIGHT", row, "CENTER", 40, 0)
        row.others:SetJustifyH("LEFT")
        row.others:SetWordWrap(false)
        row.trust = W.Button(row, "", "ghost", function(self)
            local x = self:GetParent().item
            if x then toggleTrust(x.g) end
        end)
        row.trust:SetSize(150, 26)
        row.trust:SetPoint("RIGHT", -12, 0)
        row.trust.tooltip = L["Trusted friend: may post raids for the guild, with their main and their other level 60s. Every friend posts the other kinds of events."]
        row.loot = W.Text(row, "small", "goldPale")
        row.loot:SetPoint("LEFT", row, "CENTER", 56, 0)
        row.loot:SetPoint("RIGHT", row.trust, "LEFT", -10, 0)
        row.loot:SetJustifyH("LEFT")
        row.loot:SetWordWrap(true)
        row:SetScript("OnClick", function(self)
            local x = self.item
            if not (x and x.main and #x.g.chars > 1) then return end
            ui.open[x.g.main.key] = not x.open or nil
            fill()
        end)
        row:SetScript("OnEnter", function(self)
            local x = self.item
            if not x then return end
            local loot = x.main and x.g.loot or x.f.loot
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(x.f.name or x.f.key, 1, 1, 1)
            if #loot == 0 then GameTooltip:AddLine(L["No loot in our raids yet."], 0.7, 0.7, 0.7)
            else
                for i, e in ipairs(loot) do
                    if i > 12 then break end
                    GameTooltip:AddDoubleLine(itemName(e.item), W.Ago(e.at), 1, 0.82, 0.3, 0.7, 0.7, 0.7)
                end
            end
            if x.main and #x.g.chars > 1 then
                GameTooltip:AddLine(x.open and L["Click: hide the other characters."] or L["Click: show the other characters."], 0.6, 0.6, 0.6, true)
            end
            GameTooltip:AddLine(L["Gear: inspect them in the game when they are near you."], 0.6, 0.6, 0.6, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    end, function(row, x)
        local f, g = x.f, x.g
        local indent = x.main and 12 or 48              -- the other characters sit under their main
        local more = x.main and othersText(x) or ""
        row.icon:ClearAllPoints()
        row.icon:SetPoint("LEFT", indent, 0)
        row.icon:SetClass(f.class)
        row.name:SetPoint("TOPLEFT", row, "TOPLEFT", indent + 42, more ~= "" and -10 or -20)
        row.others:SetText(more)
        row.trust:SetShown(x.main == true and ns.Rules.CanEdit())
        row.trust.label:SetText(W.Tick(g.trusted, L["Trusted friend"]))
        row.name:SetText(Theme.ClassText(f.class, f.name or f.key)
            .. (f.guild and Theme.Hex("muted", "  <" .. f.guild .. ">") or Theme.Hex("muted", "  " .. L["no guild"])))
        local sub = (f.level and string.format(L["Level %d %s"], f.level, className(f.class)) or className(f.class))
        if #f.specs > 0 then sub = sub .. "  -  " .. table.concat(f.specs, " / ") end
        if x.main and g.trusted then sub = sub .. "  -  " .. Theme.Hex("goldPale", L["trusted: posts raids"]) end
        sub = sub .. "  -  " .. string.format(L["seen %s"], W.Ago(x.main and g.seen or f.seen))
        row.sub:SetText(sub)
        local list = x.main and g.loot or f.loot
        local loot = ""
        if #list == 0 and x.main then loot = Theme.Hex("muted", L["No loot in our raids yet."])
        elseif #list > 0 then
            local names = {}
            for i, e in ipairs(list) do if i <= 3 then names[#names + 1] = itemName(e.item) end end
            loot = string.format(L["%d items in our raids: "], #list) .. table.concat(names, ", ")
                .. (#list > 3 and "..." or "")
        end
        row.loot:SetText(loot)
    end)
    ui.list:SetPoint("TOPLEFT", 16, -92)
    ui.list:SetPoint("BOTTOMRIGHT", -16, 12)
    ui.none = W.Text(page, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("CENTER")
    W.FitWidth(ui.none, 460)
    ui.none:SetWordWrap(true)
    local function redraw() if ns.Window.Current() == "guild/friends" then ns.Coalesce("friends.page", 0.5, fill) end end
    ns.Bus.On("Replica.Changed", function(_, kind) if kind == "gst" or kind == "lh" or kind == "rules" then redraw() end end)
    ns.Bus.On("GET_ITEM_INFO_RECEIVED", redraw)
end

ns.Window.AddPage({ section = "guild", key = "friends", title = "Friends of the guild", order = 11, group = "People", build = build, show = fill })
