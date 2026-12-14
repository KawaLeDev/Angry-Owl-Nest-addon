----------------------------------------------------------------------
-- Angry Owl Nest - Settings section
-- What this character shares, the minimap button, item tooltips, and a
-- short diagnostic. The same page is drawn in the game's own options
-- (Esc > Options > AddOns > Angry Owl Nest, UI/Options.lua).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local ui = { diags = {}, officerOnly = {} }

local function toggle(parent, text, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(22)
    local box = CreateFrame("Frame", nil, b)
    box:SetSize(16, 16)
    box:SetPoint("LEFT")
    W.Box(box, "surfaceSunken", "goldDeep", "sm")
    local mark = box:CreateTexture(nil, "ARTWORK")
    mark:SetTexture(Theme.WHITE)
    if W.Rounded() and mark.SetTextureSliceMargins then
        mark:SetTexture("Interface\\AddOns\\AngryOwlNest\\Media\\Round4.tga")
        mark:SetTextureSliceMargins(4, 4, 4, 4)
    end
    mark:SetVertexColor(Theme.Color("gold"))
    mark:SetPoint("TOPLEFT", 4, -4)
    mark:SetPoint("BOTTOMRIGHT", -4, 4)
    local label = W.Text(b, "body")
    label:SetPoint("LEFT", box, "RIGHT", 8, 0)
    label:SetText(text)
    b:SetWidth(label:GetStringWidth() + 30)
    function b:Sync() mark:SetShown(get() == true) end
    b:SetScript("OnClick", function(self) set(not get()); self:Sync() end)
    b:Sync()
    return b
end


local function build(page)
    local s = ns.Store.Settings()
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 20, -16)
    left:SetPoint("BOTTOMLEFT", 20, 16)
    left:SetWidth(300)

    local h1 = W.Text(left, "heading", "gold")
    h1:SetPoint("TOPLEFT")
    h1:SetText(L["Sharing"])
    -- No Save button on this page: every click is saved at once (D64).
    local hint = W.Text(left, "small", "inkMuted")
    hint:SetPoint("LEFT", h1, "RIGHT", 12, 0)
    hint:SetText(L["Saved as soon as you click."])
    local t1 = toggle(left, L["Share my gold with the guild"],
        function() return s.share.gold end, function(v) s.share.gold = v; ns.Characters.Update() end)
    t1:SetPoint("TOPLEFT", h1, "BOTTOMLEFT", 0, -10)
    local t2 = toggle(left, L["Share my gear with the guild"],
        function() return s.share.gear end, function(v) s.share.gear = v; ns.Characters.Update() end)
    t2:SetPoint("TOPLEFT", t1, "BOTTOMLEFT", 0, -6)

    local h2 = W.Text(left, "heading", "gold")
    h2:SetPoint("TOPLEFT", t2, "BOTTOMLEFT", 0, -24)
    h2:SetText(L["Interface"])
    local t3 = toggle(left, L["Minimap button"],
        function() return not s.minimap.hide end,
        function(v) s.minimap.hide = not v; if ns.Minimap then ns.Minimap.Sync() end end)
    t3:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -10)
    local t4 = toggle(left, L["Guild crafters in item tooltips"],
        function() return s.tooltips end, function(v) s.tooltips = v end)
    t4:SetPoint("TOPLEFT", t3, "BOTTOMLEFT", 0, -6)
    local t5 = toggle(left, L["Banlist warnings (tooltip, group, whispers)"],
        function() return s.banAlerts end, function(v) s.banAlerts = v end)
    t5:SetPoint("TOPLEFT", t4, "BOTTOMLEFT", 0, -6)
    local t5b = toggle(left, L["Kill on sight: alert, sound, guild sightings"],
        function() return s.kos ~= false end, function(v) s.kos = v end)
    t5b:SetPoint("TOPLEFT", t5, "BOTTOMLEFT", 0, -6)
    local t5c = toggle(left, L["Crafting orders: tell me about new orders and their progress"],
        function() return s.orderAlerts ~= false end, function(v) s.orderAlerts = v end)
    t5c:SetPoint("TOPLEFT", t5b, "BOTTOMLEFT", 0, -6)
    local t6 = toggle(left, L["Rounded corners (after /reload)"],
        function() return s.round ~= false end, function(v) s.round = v end)
    t6:SetPoint("TOPLEFT", t5c, "BOTTOMLEFT", 0, -6)

    -- Background transparency: one button cycles 100 / 90 / 80 / 70 %.
    local STEPS = { 1, 0.9, 0.8, 0.7 }
    local alpha
    alpha = W.Button(left, "", "ghost", function()
        local cur, nextA = s.window.alpha or 0.9, STEPS[1]
        for i, a in ipairs(STEPS) do
            if math.abs(a - cur) < 0.01 then nextA = STEPS[i % #STEPS + 1] end
        end
        ns.Window.SetAlpha(nextA)
        alpha.label:SetText(string.format(L["Background opacity: %d%%"], math.floor(nextA * 100 + 0.5)))
    end)
    alpha:SetWidth(220)
    alpha:SetPoint("TOPLEFT", t6, "BOTTOMLEFT", 0, -10)
    alpha.label:SetText(string.format(L["Background opacity: %d%%"], math.floor((s.window.alpha or 0.9) * 100 + 0.5)))

    -- Window size: one button cycles 80 to 130 %. (Drag the corner to make it bigger.)
    local SCALES = { 0.8, 0.9, 1, 1.1, 1.2, 1.3 }
    local scale
    scale = W.Button(left, "", "ghost", function()
        local cur, nextS = s.window.scale or 1, 1
        for i, v in ipairs(SCALES) do
            if math.abs(v - cur) < 0.01 then nextS = SCALES[i % #SCALES + 1] end
        end
        ns.Window.SetScale(nextS)
        scale.label:SetText(string.format(L["Window size: %d%%"], math.floor(nextS * 100 + 0.5)))
    end)
    scale:SetWidth(220)
    scale:SetPoint("TOPLEFT", alpha, "BOTTOMLEFT", 0, -6)
    scale.label:SetText(string.format(L["Window size: %d%%"], math.floor((s.window.scale or 1) * 100 + 0.5)))
    scale.tooltip = L["Or drag the bottom-right corner of the window; double-click it to go back to the big default size."]

    local h3 = W.Text(left, "heading", "gold")
    h3:SetPoint("TOPLEFT", scale, "BOTTOMLEFT", 0, -24)
    h3:SetText(L["Diagnostic"])
    local diag = W.Text(left, "small", "inkMuted")
    diag:SetPoint("TOPLEFT", h3, "BOTTOMLEFT", 0, -10)
    diag:SetWidth(290)
    diag:SetWordWrap(true)
    diag:SetJustifyV("TOP")
    ui.diags[#ui.diags + 1] = diag
    local sync = W.Button(left, L["Sync now"], "ghost", function() SlashCmdList.ANGRYOWLNEST("sync") end)
    sync:SetWidth(140)
    sync:SetPoint("BOTTOMLEFT", 0, 0)
    -- Everything the guild shares, in the format the Discord bot reads (contracts/).
    local export = W.Button(left, L["Export everything (JSON)"], "ghost", function()
        W.CopyWindow(page, L["Export everything (JSON)"], (ns.Export.Text()),
            L["For the Discord bot or the website. Also written to the SavedVariables at logout."])
    end)
    export:SetWidth(200)
    export:SetPoint("LEFT", sync, "RIGHT", 8, 0)
    -- Officer tools (D86): members have nothing to sync or export by hand.
    ui.officerOnly[#ui.officerOnly + 1] = sync
    ui.officerOnly[#ui.officerOnly + 1] = export

    -- Menus I use (D86): a member hides the menus they never open, so the
    -- add-on stays small for them. Me, Guild and Officers always stay.
    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 40, 0)
    right:SetWidth(300)
    right:SetHeight(300)
    local hm = W.Text(right, "heading", "gold")
    hm:SetPoint("TOPLEFT")
    hm:SetText(L["Menus I use"])
    local hmh = W.Text(right, "small", "inkMuted")
    hmh:SetPoint("TOPLEFT", hm, "BOTTOMLEFT", 0, -4)
    hmh:SetWidth(300)
    hmh:SetWordWrap(true)
    hmh:SetText(L["Untick a menu you never use: it leaves the left menu. Me, Guild and Officers always stay."])
    local prev = hmh
    for _, sec in ipairs(ns.Window.SECTIONS) do
        if not sec.core then
            local key = sec.key
            local t = toggle(right, L[sec.title],
                function() return not (type(s.hiddenMenus) == "table" and s.hiddenMenus[key]) end,
                function(v)
                    if type(s.hiddenMenus) ~= "table" then s.hiddenMenus = {} end
                    s.hiddenMenus[key] = (not v) or nil
                    ns.Window.RefreshNav()
                end)
            t:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, prev == hmh and -10 or -6)
            prev = t
        end
    end
end

local function show()
    local st = ns.Protocol.Stats()
    local dropped = 0
    for _, n in pairs(st.dropped) do dropped = dropped + n end
    local lines = {
        string.format("%s %s", ns.Brand.title, ns.VERSION),
        string.format(L["Guild: %s, %d members"], ns.Guild.Name() or "-", ns.Guild.Count()),
        string.format(L["Officer ranks: 0 to %d"], ns.Guild.OfficerMaxRank()),
        string.format(L["Messages: %d received, %d accepted, %d refused"], st.received, st.accepted, dropped),
        string.format(L["Waiting to send: %d"], ns.Transport.Pending()),
        string.format(L["Recipe catalog: build %s"], ns.RecipeData and ns.RecipeData.build or "?"),
        "",
        L["Credits: loot tables AtlasLoot Classic Forever by Sliccer, fork of AtlasLootClassic by Hoizame (GPL v2); "]
            .. L["recipe catalog GuildOS (MIT); item sources AllTheThings (MIT). License: GPL v2 or later. Built with Claude Code by Anthropic."],
    }
    if ns.Transport.readOnly then lines[#lines + 1] = L["This account cannot send addon messages (trial account): read only."] end
    for _, d in ipairs(ui.diags) do d:SetText(table.concat(lines, "\n")) end
    local officer = ns.Rules.CanEdit()
    for _, b in ipairs(ui.officerOnly) do b:SetShown(officer) end
end

-- For the game's options panel (UI/Options.lua): the same page, same saves.
ns.SettingsPage = { Build = build, Refresh = function() W.Safe(show)() end }

ns.Window.AddPage({ section = "character", key = "settings", title = "My settings", order = 40, group = "Other", build = build, show = show })

