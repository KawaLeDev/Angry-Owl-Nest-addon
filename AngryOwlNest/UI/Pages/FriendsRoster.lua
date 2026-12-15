----------------------------------------------------------------------
-- Angry Owl Nest - Guild > Friends of the guild (D83, Kawa 2026-12-14)
-- Every friend of the guild who came by in the last 30 days: their own
-- guild, level, class, the 2 specs they play, how many of our events they
-- signed up to, and what they got in our raids (loot history).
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

local function fill()
    local q = ns.Util.Lower(ui.filter or "")
    local list = {}
    for _, f in ipairs(ns.Guests.Friends()) do
        if q == "" or ns.Util.Lower(f.name or f.key):find(q, 1, true) or ns.Util.Lower(f.guild or ""):find(q, 1, true) then
            list[#list + 1] = f
        end
    end
    ui.list:SetItems(list)
    ui.count:SetText(string.format(L["%d friends of the guild (last 30 days)"], #list))
    ui.none:SetShown(#list == 0)
end

local function build(page)
    local head = W.Text(page, "heading", "gold")
    head:SetPoint("TOPLEFT", 16, -8)
    head:SetText(L["Players outside the guild who sign up to our events with the add-on."])
    ui.search = W.Input(page, L["Search a name or a guild"], 220)
    ui.search:SetPoint("TOPRIGHT", -22, -10)
    ui.search:SetScript("OnTextChanged", function(self)
        ui.filter = self:GetText() or ""
        ns.Coalesce("friends.search", 0.3, fill)
    end)
    W.InCard(ui.search)
    ui.count = W.Text(page, "label", "inkMuted")
    ui.count:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -6)

    ui.list = W.List(page, 58, function(row)
        row.bg = W.Box(row, "glass", "lineGold", "md")
        row.icon = W.ClassIcon(row, 30)
        row.icon:SetPoint("LEFT", 12, 0)
        row.name = W.Text(row, "heading")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 12, 4)
        row.name:SetPoint("RIGHT", row, "CENTER", 40, 0)
        row.name:SetJustifyH("LEFT")
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
        row.sub:SetPoint("RIGHT", row, "CENTER", 40, 0)
        row.sub:SetJustifyH("LEFT")
        -- Officers: trust a friend to post raids (0.27.0, Kawa 2026-12-15).
        row.trust = W.Button(row, "", "ghost", function(self)
            local f = self:GetParent().item
            if not f then return end
            local ok, err = ns.Rules.SetTrustedFriend(f.key, not ns.Rules.TrustedFriend(f.key))
            if not ok then ns.Print(L[err] or err) end
            fill()
        end)
        row.trust:SetSize(150, 26)
        row.trust:SetPoint("RIGHT", -12, 0)
        row.trust.tooltip = L["Trusted friend: may post raids for the guild. Every friend posts the other kinds of events."]
        row.loot = W.Text(row, "small", "goldPale")
        row.loot:SetPoint("LEFT", row, "CENTER", 56, 0)
        row.loot:SetPoint("RIGHT", row.trust, "LEFT", -10, 0)
        row.loot:SetJustifyH("LEFT")
        row.loot:SetWordWrap(true)
        row:SetScript("OnEnter", function(self)
            local f = self.item
            if not f then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(f.name or f.key, 1, 1, 1)
            if #f.loot == 0 then GameTooltip:AddLine(L["No loot in our raids yet."], 0.7, 0.7, 0.7)
            else
                for i, e in ipairs(f.loot) do
                    if i > 12 then break end
                    GameTooltip:AddDoubleLine(itemName(e.item), W.Ago(e.at), 1, 0.82, 0.3, 0.7, 0.7, 0.7)
                end
            end
            GameTooltip:AddLine(L["Gear: inspect them in the game when they are near you."], 0.6, 0.6, 0.6, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    end, function(row, f)
        row.icon:SetClass(f.class)
        local trusted = ns.Rules.TrustedFriend(f.key)
        row.trust:SetShown(ns.Rules.CanEdit())
        row.trust.label:SetText(W.Tick(trusted, L["Trusted friend"]))
        row.name:SetText(Theme.ClassText(f.class, f.name or f.key)
            .. (f.guild and Theme.Hex("muted", "  <" .. f.guild .. ">") or Theme.Hex("muted", "  " .. L["no guild"])))
        local sub = (f.level and string.format(L["Level %d %s"], f.level, className(f.class)) or className(f.class))
        if #f.specs > 0 then sub = sub .. "  -  " .. table.concat(f.specs, " / ") end
        if trusted then sub = sub .. "  -  " .. Theme.Hex("goldPale", L["trusted: posts raids"]) end
        sub = sub .. "  -  " .. string.format(L["seen %s"], W.Ago(f.seen))
        row.sub:SetText(sub)
        local loot
        if #f.loot == 0 then loot = Theme.Hex("muted", L["No loot in our raids yet."])
        else
            local names = {}
            for i, e in ipairs(f.loot) do if i <= 3 then names[#names + 1] = itemName(e.item) end end
            loot = string.format(L["%d items in our raids: "], #f.loot) .. table.concat(names, ", ")
                .. (#f.loot > 3 and "..." or "")
        end
        row.loot:SetText(loot)
    end)
    ui.list:SetPoint("TOPLEFT", 16, -52)
    ui.list:SetPoint("BOTTOMRIGHT", -16, 12)
    ui.none = W.Text(page, "body", "inkMuted", "CENTER")
    ui.none:SetPoint("CENTER")
    W.FitWidth(ui.none, 460)
    ui.none:SetWordWrap(true)
    ui.none:SetText(L["No friend of the guild yet. Right-click a player > Invite as friend of the guild: once they connect, they show up here."])
    local function redraw() if ns.Window.Current() == "guild/friends" then ns.Coalesce("friends.page", 0.5, fill) end end
    ns.Bus.On("Replica.Changed", function(_, kind) if kind == "gst" or kind == "lh" or kind == "rules" then redraw() end end)
    ns.Bus.On("GET_ITEM_INFO_RECEIVED", redraw)
end

ns.Window.AddPage({ section = "guild", key = "friends", title = "Friends of the guild", order = 11, group = "People", build = build, show = fill })
