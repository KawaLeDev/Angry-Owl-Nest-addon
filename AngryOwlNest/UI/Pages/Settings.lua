----------------------------------------------------------------------
-- Angry Owl Nest - Settings section
-- What this character shares, the minimap button, item tooltips, and a
-- short "About" card. The same page is drawn in the game's own options
-- (Esc > Options > AddOns > Angry Owl Nest, UI/Options.lua).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local ui = { diags = {}, officerOnly = {} }

-- Nothing here applies on a click (Kawa 2026-12-17: "we need a validate
-- button, people need to understand"): ticks and cycle buttons only pick; the
-- page's Save settings button applies every pick at once and says "Saved".
-- `pend` = the page's picks: [widget] = apply function.
local function toggle(parent, text, get, set, pend)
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
    function b:Value() if self.has then return self.value end return get() == true end
    function b:Sync() mark:SetShown(self:Value()) end
    b:SetScript("OnClick", function(self)
        self.has, self.value = true, not self:Value()
        pend[self] = function() set(self.value); self.has = nil end
        self:Sync()
        if pend.changed then pend.changed() end
    end)
    b:Sync()
    return b
end


-- One card per group (docs/UI.md 5): title in capitals, content 12 px inside.
local PAD, ROW, GAP = 12, 22, 6
local function card(parent, title, w, h)
    local c = W.Card(parent)
    c:SetSize(w, h)
    local t = W.Text(c, "heading", "gold")
    t:SetPoint("TOPLEFT", PAD, -PAD)
    t:SetText(string.upper(title))
    c.title = t
    return c
end
local function stack(c, items, first)
    local prev, gap = c.title, first or 10
    for _, it in ipairs(items) do
        it:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -gap)
        prev, gap = it, GAP
    end
    return prev
end
local function height(n, extra) return PAD + 16 + 10 + n * ROW + math.max(0, n - 1) * GAP + (extra or 0) + PAD end

local function build(page)
    local s = ns.Store.Settings()
    local CW = 340
    local pend = {}

    -- SAVE: one button for the whole page, the state next to it.
    local save = W.Button(page, L["Save settings"], "primary")
    save:SetSize(160, 30)
    save:SetPoint("TOPLEFT", 20, -12)
    local state = W.Text(page, "small", "inkMuted")
    state:SetPoint("LEFT", save, "RIGHT", 12, 0)
    local function changed()
        local n = 0
        for k in pairs(pend) do if type(k) == "table" then n = n + 1 end end
        save:SetDisabled(n == 0)
        state:SetText(n > 0 and Theme.Hex("goldBright", L["Not saved yet: click Save settings."])
            or L["Tick what you want, then click Save settings."])
    end
    pend.changed = changed
    save:SetScript("OnClick", function(self)
        if self.disabled then return end
        local list = {}
        for k, fn in pairs(pend) do if type(k) == "table" then list[#list + 1] = fn; pend[k] = nil end end
        for _, fn in ipairs(list) do W.Safe(fn)() end
        self:Confirm()
        changed()
        state:SetText(Theme.Hex("success", L["Saved."]))
    end)
    changed()

    -- SHARING.
    local share = card(page, L["Sharing"], CW, height(2, 0))
    share:SetPoint("TOPLEFT", save, "BOTTOMLEFT", 0, -12)
    stack(share, {
        toggle(share, L["Share my gold with the guild"],
            function() return s.share.gold end, function(v) s.share.gold = v; ns.Characters.Update() end, pend),
        toggle(share, L["Share my gear with the guild"],
            function() return s.share.gear end, function(v) s.share.gear = v; ns.Characters.Update() end, pend),
    }, 10)

    -- INTERFACE.
    local alpha, scale
    local STEPS = { 1, 0.9, 0.8, 0.7 }               -- background opacity, one button cycles
    alpha = W.Button(page, "", "ghost", function()
        local cur, nextA = alpha.want or s.window.alpha or 0.9, STEPS[1]
        for i, a in ipairs(STEPS) do
            if math.abs(a - cur) < 0.01 then nextA = STEPS[i % #STEPS + 1] end
        end
        alpha.want = nextA
        pend[alpha] = function() ns.Window.SetAlpha(nextA); alpha.want = nil end
        alpha.label:SetText(string.format(L["Background opacity: %d%%"], math.floor(nextA * 100 + 0.5)))
        changed()
    end)
    local SCALES = { 0.8, 0.9, 1, 1.1, 1.2, 1.3 }   -- window size; dragging the corner works too
    scale = W.Button(page, "", "ghost", function()
        local cur, nextS = scale.want or s.window.scale or 1, 1
        for i, v in ipairs(SCALES) do
            if math.abs(v - cur) < 0.01 then nextS = SCALES[i % #SCALES + 1] end
        end
        scale.want = nextS
        pend[scale] = function() ns.Window.SetScale(nextS); scale.want = nil end
        scale.label:SetText(string.format(L["Window size: %d%%"], math.floor(nextS * 100 + 0.5)))
        changed()
    end)
    -- The size it opens at (Kawa 2026-12-16): last used, smallest, largest; one button cycles.
    local OPEN_LABEL = { last = "Opens at: the last size used", min = "Opens at: the smallest size", max = "Opens at: the largest size" }
    local openBtn
    openBtn = W.Button(page, "", "ghost", function()
        local list, cur, nxt = ns.Window.OPEN_SIZES, openBtn.want or s.window.open or "last", "last"
        for i, v in ipairs(list) do if v == cur then nxt = list[i % #list + 1] end end
        openBtn.want = nxt
        pend[openBtn] = function() s.window.open = nxt; openBtn.want = nil end
        openBtn.label:SetText(L[OPEN_LABEL[nxt]])
        changed()
    end)
    local inter = card(page, L["Interface"], CW, height(11, 0))
    inter:SetPoint("TOPLEFT", share, "BOTTOMLEFT", 0, -10)
    alpha:SetParent(inter)
    scale:SetParent(inter)
    alpha:SetSize(220, ROW)
    scale:SetSize(220, ROW)
    alpha.label:SetText(string.format(L["Background opacity: %d%%"], math.floor((s.window.alpha or 0.9) * 100 + 0.5)))
    scale.label:SetText(string.format(L["Window size: %d%%"], math.floor((s.window.scale or 1) * 100 + 0.5)))
    scale.tooltip = L["Or drag the bottom-right corner of the window; double-click it to go back to the big default size."]
    openBtn:SetParent(inter)
    openBtn:SetSize(220, ROW)
    openBtn.label:SetText(L[OPEN_LABEL[s.window.open or "last"] or OPEN_LABEL.last])
    openBtn.tooltip = L["The size of the window each time you open the add-on. The largest fills the screen."]
    stack(inter, {
        toggle(inter, L["Minimap button"],
            function() return not s.minimap.hide end,
            function(v) s.minimap.hide = not v; if ns.Minimap then ns.Minimap.Sync() end end, pend),
        toggle(inter, L["Guild crafters in item tooltips"],
            function() return s.tooltips end, function(v) s.tooltips = v end, pend),
        toggle(inter, L["Guild farm marks on mobs and in bags"],
            function() return s.farmMarks ~= false end,
            function(v) s.farmMarks = v; ns.Bus.Emit("FarmMarks.Changed") end, pend),
        toggle(inter, L["Banlist warnings (tooltip, group, whispers)"],
            function() return s.banAlerts end, function(v) s.banAlerts = v end, pend),
        toggle(inter, L["Kill on sight: alert, sound, guild sightings"],
            function() return s.kos ~= false end, function(v) s.kos = v end, pend),
        toggle(inter, L["Kill on sight: warning sound"],
            function() return s.kosSound ~= false end, function(v) s.kosSound = v end, pend),
        toggle(inter, L["Alerts for crafting orders and market asks"],
            function() return s.orderAlerts ~= false end, function(v) s.orderAlerts = v end, pend),
        toggle(inter, L["Rounded corners (after /reload)"],
            function() return s.round ~= false end, function(v) s.round = v end, pend),
        alpha, scale, openBtn,
    })

    -- MENUS I USE (D86): a member hides the menus they never open, so the
    -- add-on stays small for them. My hub, Guild and Officers always stay.
    local toggles = {}
    local menus = card(page, L["Menus I use"], CW, 0)
    menus:SetPoint("TOPLEFT", share, "TOPRIGHT", 10, 0)
    local hmh = W.Text(menus, "small", "inkMuted")
    hmh:SetWordWrap(true)
    hmh:SetJustifyH("LEFT")
    hmh:SetWidth(CW - 2 * PAD)
    hmh:SetText(L["Untick a menu you never use: it leaves the left menu. My hub, Guild and Officers always stay."])
    toggles[1] = hmh
    for _, sec in ipairs(ns.Window.SECTIONS) do
        if not sec.core then
            local key = sec.key
            toggles[#toggles + 1] = toggle(menus, L[sec.title],
                function() return not (type(s.hiddenMenus) == "table" and s.hiddenMenus[key]) end,
                function(v)
                    if type(s.hiddenMenus) ~= "table" then s.hiddenMenus = {} end
                    s.hiddenMenus[key] = (not v) or nil
                    ns.Window.RefreshNav()
                end, pend)
        end
    end
    stack(menus, toggles, 4)
    menus:SetHeight(height(#toggles - 1, 30))

    -- LOOT (D139): the windows that open by themselves, and the timer of the rolls I start.
    local loot = card(page, L["Loot"], CW, height(4, 0))
    loot:SetPoint("TOPLEFT", menus, "BOTTOMLEFT", 0, -10)
    local timer
    timer = W.Button(loot, "", "ghost", function()
        local list, cur, nxt = ns.MasterLoot.ROLL_TIMES, timer.want or ns.MasterLoot.RollTime(), nil
        for i, v in ipairs(list) do if v == cur then nxt = list[i % #list + 1] end end
        timer.want = nxt or ns.MasterLoot.ROLL_TIME
        local v = timer.want
        pend[timer] = function() s.lootTimer = v; timer.want = nil end
        timer.label:SetText(string.format(L["Roll timer: %d seconds"], v))
        changed()
    end)
    timer:SetSize(220, ROW)
    timer.label:SetText(string.format(L["Roll timer: %d seconds"], ns.MasterLoot.RollTime()))
    timer.tooltip = L["For the rolls you start as master looter."]
    stack(loot, {
        toggle(loot, L["Master looter: loot window on a corpse"],
            function() return s.lootWindow ~= false end, function(v) s.lootWindow = v end, pend),
        toggle(loot, L["Card to roll with one click"],
            function() return s.rollCard ~= false end, function(v) s.rollCard = v end, pend),
        toggle(loot, L["Pass by itself on items my class cannot use"],
            function() return s.rollUsable ~= false end, function(v) s.rollUsable = v end, pend),
        timer,
    })

    -- ABOUT: version and credits for everyone; message counts and the
    -- export only for officers (members have nothing to sync or export, D86).
    local about = W.Card(page)
    about:SetPoint("TOPLEFT", loot, "BOTTOMLEFT", 0, -10)
    about:SetPoint("BOTTOM", page, "BOTTOM", 0, 16)
    about:SetWidth(CW)
    local h3 = W.Text(about, "heading", "gold")
    h3:SetPoint("TOPLEFT", PAD, -PAD)
    h3:SetText(string.upper(L["About"]))
    local sync = W.Button(about, L["Sync now"], "ghost", function() SlashCmdList.ANGRYOWLNEST("sync") end)
    sync:SetSize(110, ROW)
    sync:SetPoint("TOPLEFT", h3, "BOTTOMLEFT", 0, -10)
    -- Everything the guild shares, in the format the Discord bot reads (contracts/).
    local export = W.Button(about, L["Export everything (JSON)"], "ghost", function()
        W.CopyWindow(page, L["Export everything (JSON)"], (ns.Export.Text()),
            L["For the Discord bot or the website. Also written to the SavedVariables at logout."])
    end)
    export:SetSize(190, ROW)
    export:SetPoint("LEFT", sync, "RIGHT", 8, 0)
    ui.officerOnly[#ui.officerOnly + 1] = sync
    ui.officerOnly[#ui.officerOnly + 1] = export
    local diag = W.Text(about, "small", "inkMuted")
    diag:SetPoint("TOPLEFT", h3, "BOTTOMLEFT", 0, -10)
    diag:SetPoint("RIGHT", -PAD, 0)
    diag:SetWordWrap(true)
    diag:SetJustifyH("LEFT")
    diag:SetJustifyV("TOP")
    ui.diags[#ui.diags + 1] = { text = diag, h3 = h3, sync = sync }
    -- Two columns that fit the page (340 px each at most).
    local function fit()
        local w = math.max(240, math.min(CW, math.floor(((page:GetWidth() or 0) - 20 - 10) / 2)))
        for _, c in ipairs({ share, inter, menus, loot, about }) do c:SetWidth(w) end
        hmh:SetWidth(w - 2 * PAD)
    end
    page:HookScript("OnSizeChanged", fit)
    fit()
end

local function show()
    local st = ns.Protocol.Stats()
    local dropped = 0
    for _, n in pairs(st.dropped) do dropped = dropped + n end
    local officer = ns.Rules.CanEdit()
    local lines = {
        string.format("%s %s", ns.Brand.title, ns.VERSION),
        string.format(L["Guild: %s, %d members"], ns.Guild.Name() or "-", ns.Guild.Count()),
    }
    local tech = {
        string.format(L["Officer ranks: 0 to %d"], ns.Guild.OfficerMaxRank()),
        string.format(L["Messages: %d received, %d accepted, %d refused"], st.received, st.accepted, dropped),
        string.format(L["Waiting to send: %d"], ns.Transport.Pending()),
        string.format(L["Recipe catalog: build %s"], ns.RecipeData and ns.RecipeData.build or "?"),
    }
    if officer then for _, l in ipairs(tech) do lines[#lines + 1] = l end end
    lines[#lines + 1] = L["Credits: loot tables AtlasLoot Classic Forever by Sliccer, fork of AtlasLootClassic by Hoizame (GPL v2); "]
            .. L["raid guides partly adapted from Classic WoW Forever (classicwowforever.com, CC BY 4.0); "]
            .. L["recipe catalog GuildOS (MIT); item sources AllTheThings (MIT). License: GPL v2 or later. Built with Claude Code by Anthropic."]
    if ns.Transport.readOnly then lines[#lines + 1] = L["This account cannot send addon messages (trial account): read only."] end
    for _, d in ipairs(ui.diags) do
        d.text:SetText(table.concat(lines, "\n"))
        -- Officers: the two buttons sit under the title, the text under them.
        d.text:ClearAllPoints()
        d.text:SetPoint("TOPLEFT", officer and d.sync or d.h3, "BOTTOMLEFT", 0, -10)
        d.text:SetPoint("RIGHT", -PAD, 0)
    end
    for _, b in ipairs(ui.officerOnly) do b:SetShown(officer) end
end

-- For the game's options panel (UI/Options.lua): the same page, same saves.
ns.SettingsPage = { Build = build, Refresh = function() W.Safe(show)() end }

ns.Window.AddPage({ section = "character", key = "settings", title = "My settings", order = 40, group = "Notes & settings", build = build, show = show })

