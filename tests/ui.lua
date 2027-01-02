-- UI smoke test: builds the window and every sheet against stub frames, to catch Lua errors
-- (a nil field, a wrong argument count) in code that otherwise only runs in the game.
ROOT = "./"
dofile(ROOT .. "tests/mock.lua")
math.randomseed(3)

local calls = {}
local function stubObject(kind)
    local o = { _kind = kind, _shown = true, _w = 120, _h = 300, _text = "" }
    return setmetatable(o, { __index = function(t, k)
        -- Widget methods are CamelCase; any other missing field is nil, as on a real frame.
        if type(k) ~= "string" or not k:find("^%u") then return nil end
        local f = function(self, ...)
            calls[k] = (calls[k] or 0) + 1
            if k == "GetWidth" then return self._w end
            if k == "GetHeight" then return self._h end
            -- The real client fires OnSizeChanged right away when a size changes (v0.38.0 Calendar crash).
            if k == "SetWidth" or k == "SetHeight" or k == "SetSize" then
                local w, h = self._w, self._h
                if k == "SetWidth" then w = ... elseif k == "SetHeight" then h = ... else w, h = ... end
                -- A new frame is 0 x 0 in the game, so its first size always counts as a change.
                local changed = not rawget(self, "_sized") or w ~= self._w or h ~= self._h
                rawset(self, "_sized", true)
                self._w, self._h = w, h
                local sc = rawget(self, "_scripts")
                local fn = changed and sc and sc.OnSizeChanged
                if fn and not rawget(self, "_sizing") then
                    rawset(self, "_sizing", true)
                    local ok, err = pcall(fn, self, w, h)
                    rawset(self, "_sizing", nil)
                    if not ok then error(err, 0) end
                end
                return
            end
            if k == "GetStringWidth" then return #self._text * 6 end
            if k == "SetText" then self._text = tostring((...) or "") return end
            if k == "SetTexture" then rawset(self, "_tex", (...)) return end
            if k == "GetTexture" then return rawget(self, "_tex") end
            if k == "GetText" then return self._text end
            if k == "IsShown" then return self._shown end
            if k == "Show" then self._shown = true return end
            if k == "Hide" then self._shown = false return end
            if k == "SetShown" then self._shown = (...) and true or false return end
            if k == "CreateTexture" or k == "CreateFontString" or k == "CreateMaskTexture" then
                local o = stubObject(k)
                if k == "CreateTexture" then
                    local made = rawget(self, "_made") or {}
                    rawset(self, "_made", made)
                    made[#made + 1] = o
                end
                if k == "CreateFontString" then
                    local list = rawget(self, "_strings") or {}
                    rawset(self, "_strings", list)
                    list[#list + 1] = o
                end
                return o
            end
            -- The game refuses TexCoords on a texture that has a mask (dev90 bug on the User cards).
            if k == "SetMask" or k == "AddMaskTexture" then rawset(self, "_masked", true) return end
            if k == "SetTexCoord" and rawget(self, "_masked") then
                error("Texture:SetTexCoord(): can't set TexCoords on a texture used with a mask", 2)
            end
            if k == "GetPoint" then return "CENTER", nil, "CENTER", 0, 0 end
            if k == "GetEffectiveScale" then return 1 end
            if k == "GetCenter" then return 0, 0 end
            if k == "IsOwned" then return false end
            if k == "GetParent" then return rawget(self, "_parent") end
            if k == "SetParent" then rawset(self, "_parent", (...)) return end
            -- Anchors are kept for the design audit (docs/UI.md: no card docked at the bottom).
            if k == "SetPoint" then
                local pts = rawget(self, "_pts") or {}
                rawset(self, "_pts", pts)
                pts[#pts + 1] = (...)
                local an = rawget(self, "_anch") or {}
                rawset(self, "_anch", an)
                an[#an + 1] = { ... }
                return
            end
            if k == "SetAllPoints" then rawset(self, "_pts", { "TOPLEFT", "BOTTOMRIGHT" }) return end
            if k == "ClearAllPoints" then rawset(self, "_pts", {}); rawset(self, "_anch", {}) return end
            if k == "SetWordWrap" then rawset(self, "_wrap", (...) and true or false) return end
            if k == "SetScript" then
                local what, fn = ...
                local sc = rawget(self, "_scripts") or {}
                rawset(self, "_scripts", sc)
                sc[what] = fn
                return
            end
            if k == "HookScript" then return end
            return nil
        end
        rawset(t, k, f)
        return f
    end })
end

local W = World.new()
local tia = W:client("Tia Fil", { rank = 0 })
tia.profSlots = { 1 }
tia.profs = { { name = "Tailoring", rank = 300, max = 300, line = 197 } }
tia.spells = { [18560] = true, [18401] = true }
tia.cooldowns = { [18560] = { start = W.gt - 60, duration = 95 * 3600 } }
tia.gear = { [1] = "|cnIQ4:|Hitem:16921:2543::::::::60:::::1:12761|h[Halo]|h|r", [5] = "|Hitem:16923::::::::60:::|h[Robe]|h" }
local bob = W:client("Bob Doe", { rank = 3, class = "MAGE" })
W:run(120)

local env = tia.env
local frameCount = 0
env.CreateFrame = function(kind, name, parent)
    frameCount = frameCount + 1
    local f = stubObject(kind)
    rawset(f, "_parent", parent)
    f.events = {}
    function f:RegisterEvent(e) self.events[e] = true end
    if name then env[name] = f end
    table.insert(tia.frames, f)
    return f
end
env.UIParent = stubObject("UIParent")
env.UIParent._w, env.UIParent._h = 1920, 1080
env.Minimap = stubObject("Minimap")
env.GameTooltip = stubObject("GameTooltip")
env.UISpecialFrames = {}
env.GetCursorPosition = function() return 0, 0 end
env.SetPortraitTexture = function() end
env.CLASS_ICON_TCOORDS = { WARLOCK = { 0, 1, 0, 1 }, MAGE = { 0, 1, 0, 1 } }
env.RAID_CLASS_COLORS = { WARLOCK = { r = 0.5, g = 0.4, b = 0.8 }, MAGE = { r = 0.2, g = 0.7, b = 0.9 } }
env.LOCALIZED_CLASS_NAMES_MALE = { WARLOCK = "Démoniste", MAGE = "Mage" }
env.HEADSLOT, env.CHESTSLOT = "Tête", "Torse"
env.C_Item = { GetItemInfo = function(x) return "Objet", nil, 4, 62, nil, nil, nil, nil, nil, 1234 end,
    GetItemIconByID = function() return 1234 end, GetItemCount = function() return 1 end }
env.ChatFrame_OpenChat = function(text) chatOpened = text end
env.SlashCmdList = env.SlashCmdList

local ns = tia.ns
local errors = 0
-- Design audit (docs/UI.md): cards are boxes with the gold line; lists are W.List.
do
    local Wd = ns.Widgets
    local box, list, fit = Wd.Box, Wd.List, Wd.FitWidth
    Wd.Box = function(f, fill, border, ...)
        if border == "lineGold" then rawset(f, "_card", true) end
        return box(f, fill, border, ...)
    end
    Wd.List = function(...)
        local l = list(...)
        local at = debug.getinfo(2, "Sl")
        rawset(l, "_list", (at.short_src:match("[^/]+$") or "?") .. ":" .. at.currentline)
        return l
    end
    local column, input = Wd.IconColumn, Wd.Input
    Wd.IconColumn = function(...)
        local c = column(...)
        rawset(c, "_col", true)
        return c
    end
    Wd.Input = function(parent, hint, ...)
        local i = input(parent, hint, ...)
        rawset(i, "_input", tostring(hint))
        return i
    end
    local area = Wd.TextArea
    Wd.TextArea = function(...)
        local a = area(...)
        rawset(a, "_card", nil)       -- a text field, not a card
        return a
    end
    Wd.FitWidth = function(fs, ...)
        rawset(fs, "_fit", true)
        return fit(fs, ...)
    end
end
local origLog = ns.Log
ns.Log = function(level, fmt, ...)
    if level == "error" then
        errors = errors + 1
        print("ERROR " .. string.format(fmt, ...))
    end
    return origLog(level, fmt, ...)
end

ns.Minimap.Sync()
local function click(f, ...)
    local sc = rawget(f, "_scripts")
    if sc and sc.OnClick then sc.OnClick(f, ...) end
end
ns.Banlist.Add("Zog Gredin", "ninja", "a tout pris")
ns.Farm.AddGoal(12359, 100, "10% on the Senators")
ns.Farm.Record("Bob Doe", 12359, 10, "manual", "courrier")
ns.Farm.Record("Bob Doe", 0, 50000, "trade")
W:run(10)
-- Guild tabs in Kawa's order; the guild section lands on the news.
do
    local keys = {}
    for i, def in ipairs(ns.Window.Pages("guild")) do keys[i] = def.key end
    local order = table.concat(keys, ",")
    print("guild tabs: " .. order)
    if order ~= "news,calendar,charter,recruit,roster,teams,friends,banlist,kos,briefing,check,masterloot,farm,recipes,orders,market,donations" then
        errors = errors + 1
    end
    -- My hub (Kawa 2026-12-14): hub (with the week, 0.25.0), characters first.
    local me = {}
    for i, def in ipairs(ns.Window.Pages("character")) do me[i] = def.key end
    print("me tabs: " .. table.concat(me, ","))
    if table.concat(me, ",") ~= "hub,mine,loot,contribution,economy,tax,notepad,settings,feedback,mustdo" then errors = errors + 1 end
    local enc = {}
    -- Four labelled parts (Kawa 2026-12-17): changes & classes, dungeons & raids, craft, quests & items.
    for i, def in ipairs(ns.Window.Pages("encyclopedia")) do enc[i] = def.key end
    print("encyclopedia tabs: " .. table.concat(enc, ","))
    if table.concat(enc, ",") ~= "changes,mechanics,spells,macros,pets,dungeons,raids,professions,disenchant,camping,classquests,tier05,bags,reputation,invasions,useful" then errors = errors + 1 end
    -- PvP, Crafting, Feathers menus gone (D87): their pages moved or parked.
    for _, gone in ipairs({ "pvp", "raid", "crafting", "shop" }) do
        if #ns.Window.Pages(gone) > 0 then print("menu still has pages: " .. gone); errors = errors + 1 end
    end
end
-- First open (D64): at login the window opens by itself on the rules; even a
-- click on the Guild section stays on them.
ns.Store.Settings().welcomeSeen = false
ns.Window._ResetAutoOpen()
ns.MustDoCard._Reset()
local auto = ns.Window.AutoOpen()
local onRules = ns.Window.Current() == "guild/charter"
ns.Window.Show("guild")
local stillRules = ns.Window.Current() == "guild/charter"
print(string.format("login opens the rules: %s, Guild click stays on them: %s", tostring(auto and onRules), tostring(stillRules)))
if not (auto and onRules and stillRules) then errors = errors + 1 end
W:run(1)
print("charter to accept first: " .. tostring(ns.Charter.MustSign()))
if ns.Charter.MustSign() then
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and f.label._text == "I have read and accept the guild rules" then click(f) end
    end
else
    ns.Window.Show("guild")
end
-- D166 (Kawa 2027-01-02): then the spec, the usual week and the raids of the next 7 days; the window stays there.
-- First spec; the week is painted below, on the must-fill page; the raid after it.
local MD = ns.MustDo
W:run(1)
local function pressed(text)
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and f._shown ~= false and tostring(f.label._text):find(text, 1, true) == 1 then
            click(f); W:run(1); return true
        end
    end
    print("no button: " .. text); errors = errors + 1
end
local function onMust(step) return ns.Window.Current() == "character/mustdo" and MD.List()[1] == step end
local specFirst = onMust("spec")
ns.Window.Show("guild", "calendar"); ns.Window.Show("character", "settings")
local stays = onMust("spec")
pressed("Demonology"); pressed("Save my spec")
print(string.format("must fill in: spec first %s, no other page opens %s, saved %s, then the week %s", tostring(specFirst), tostring(stays),
    tostring(ns.Characters.Specs(ns.Characters.Me().key)[1] == 2), tostring(onMust("week"))))
if not (specFirst and stays and onMust("week")) or ns.Characters.Specs(ns.Characters.Me().key)[1] ~= 2 then errors = errors + 1 end
-- The card on the screen once the window is closed; neither in a fight.
env.AngryOwlNestWindow = env.AngryOwlNestWindow or ns.Window.Content():GetParent()
env.AngryOwlNestWindow:Hide(); W:run(20); ns.MustDoCard.Refresh()      -- (the mock's Hide fires no OnHide)
local cardOn = ns.MustDoCard.Shown()
local lockdown = env.InCombatLockdown
env.InCombatLockdown = function() return true end
local free = ns.Window.Gate() == nil
tia:event("PLAYER_REGEN_DISABLED")
local cardOff = not ns.MustDoCard.Shown()
env.InCombatLockdown = lockdown
tia:event("PLAYER_REGEN_ENABLED"); W:run(2)
print(string.format("reminder card: window closed %s, fight: gone %s and page free %s, after: back %s", tostring(cardOn), tostring(cardOff),
    tostring(free), tostring(ns.MustDoCard.Shown())))
if not (cardOn and cardOff and free and ns.MustDoCard.Shown()) then errors = errors + 1 end
ns.Window.Show("guild"); ns.MustDoCard.Refresh()
if ns.MustDoCard.Shown() then print("reminder card over the window"); errors = errors + 1 end
W:run(1)
local cells = 0
for _, f in ipairs(tia.frames) do if f.index and f.day and f._shown ~= false then cells = cells + 1 end end
print(string.format("the must-fill page holds the week: page %s, %d cells", tostring(ns.Window.Current()), cells))
if ns.Window.Current() ~= "character/mustdo" or cells < 7 * 24 then errors = errors + 1 end
local function clickSave()
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and f.label._text == "Save" and f._shown then click(f) end
    end
end
clickSave()
if ns.Availability.Filled() or not onMust("week") then print("empty week accepted"); errors = errors + 1 end
env.IsMouseButtonDown = function() return true end
for _, f in ipairs(tia.frames) do
    if f.index and f.day == 2 and f.hour == 20 then rawget(f, "_scripts").OnMouseDown(f) end
end
clickSave()
W:run(1)
print("week saved: " .. tostring(ns.Availability.Filled()))
if not ns.Availability.Filled() then errors = errors + 1 end
-- Nothing missing: My agenda (its week card: tests/layout.lua), then the tips once.
ns.Window.Show("character", "availability")
print("all filled in: " .. tostring(ns.Window.Current()))
if ns.Window.Current() ~= "character/hub" then errors = errors + 1 end
-- The pages below are tested one by one: the raids they post and the specs they clear must not take the window back (tested in tests/layout.lua).
MD.List = function() return {} end
local welcomeOk = ns.Welcome.Seen() and not ns.Welcome.Due()
print("tips open once after the rules: " .. tostring(welcomeOk))
if not welcomeOk then errors = errors + 1 end
-- No Guild > Welcome tab any more; the "?" button opens and closes the tips.
local welcomeTab = false
for _, def in ipairs(ns.Window.Pages("guild")) do if def.key == "welcome" then welcomeTab = true end end
ns.Window.Show("guild", "news")
local hiddenOnPick = not ns.Welcome.Shown()
local helpButton
for _, f in ipairs(tia.frames) do
    if f._kind == "Button" and f.tooltip == "Tips: how the addon works" then helpButton = f end
end
click(helpButton)
local helpOpens = ns.Welcome.Shown()
click(helpButton)
local helpCloses = not ns.Welcome.Shown()
print(string.format("no Welcome tab: %s, tips close on a page pick: %s, ? opens: %s, ? closes: %s",
    tostring(not welcomeTab), tostring(hiddenOnPick), tostring(helpOpens), tostring(helpCloses)))
if welcomeTab or not (hiddenOnPick and helpOpens and helpCloses) then errors = errors + 1 end
ns.Window.Show("guild", "news")
print("unlocked after the week: " .. tostring(ns.Window.Current() == "guild/news" and ns.Window.Gate() == nil))
if ns.Window.Current() ~= "guild/news" then errors = errors + 1 end
local opened = 0
local pageFrames = {}
for _, section in ipairs(ns.Window.SECTIONS) do
    for _, def in ipairs(ns.Window.Pages(section.key)) do
        if not def.soon then
            ns.Window.Show(section.key, def.key)
            opened = opened + 1
            W:run(1)
            pageFrames[ns.Window.CurrentFrame()] = section.key .. "/" .. def.key
        end
    end
end
-- Gold thread (docs/UI.md 4): 1 px, rounded turns that meet the straight parts.
do
    local page = env.CreateFrame("Frame")
    page.GetLeft = function() return 0 end
    page.GetTop = function() return 500 end
    local function at(l, r, cy)
        local f = env.CreateFrame("Button")
        f.GetRight = function() return r end
        f.GetLeft = function() return l end
        f.GetCenter = function() return (l + r) / 2, cy end
        return f
    end
    local th = ns.Widgets.GoldThread(page)
    local shown = 0
    th:Link(at(0, 100, 400), at(160, 300, 300))        -- down
    -- Count the visible textures made on the page (3 lines + 2 arcs).
    local made = rawget(page, "_made") or {}
    for _, x in ipairs(made) do if x._shown then shown = shown + 1 end end
    print("gold thread pieces shown going down: " .. shown)
    if shown ~= 5 then errors = errors + 1 end
end
-- Design audit (docs/UI.md 4-5): every list sits in a card; no card is docked at the bottom
-- (a bottom anchor without a top one).
do
    local function pageOf(f)
        local p = f
        while p do
            if pageFrames[p] then return pageFrames[p] end
            p = rawget(p, "_parent")
        end
    end
    local function inCard(f, stop)
        local p = f
        while p and p ~= stop do
            if rawget(p, "_card") then return true end
            p = rawget(p, "_parent")
        end
        return false
    end
    local found = {}
    for _, f in ipairs(tia.frames) do
        local page = pageOf(f)
        if page then
            local stop
            for pf, id in pairs(pageFrames) do if id == page then stop = pf end end
            local r1 = f.rows and f.rows[1]
            local rowCards = r1 and (rawget(r1, "_card") or r1.cards ~= nil)   -- rows are cards, or a grid of small cards
            if rawget(f, "_list") and not rowCards and not inCard(f, stop) then
                found[#found + 1] = page .. ": a list outside a card (" .. rawget(f, "_list") .. ")"
            end
            if rawget(f, "_card") and f._kind ~= "Button" and f.label == nil then   -- buttons may sit in a bar
                local top, bottom = false, false
                for _, pt in ipairs(rawget(f, "_pts") or {}) do
                    if type(pt) == "string" and pt:find("^TOP") then top = true end
                    if type(pt) == "string" and pt:find("^BOTTOM") then bottom = true end
                end
                if bottom and not top and not rawget(f, "actionBar") then found[#found + 1] = page .. ": a card docked at the bottom (" .. table.concat(rawget(f, "_pts"), ",") .. " " .. tostring(f._kind) .. ")" end
            end
        end
    end
    -- One gap between columns (docs/UI.md 4): a frame hung on a column's right side sits
    -- W.COL_GAP away (or one more column further); a page's first column starts at x = 0.
    local GAP, COLW = ns.Widgets.COL_GAP, ns.Widgets.ICON_COLUMN_W
    for _, f in ipairs(tia.frames) do
        local page = pageOf(f)
        if page then
            for _, a in ipairs(rawget(f, "_anch") or {}) do
                local rel, relPoint, x = a[2], a[3], a[4]
                if rawget(f, "_input") and type(x) == "number" then x = x - 6 end   -- its card (W.InCard) sits on the gap
                if type(rel) == "table" and rawget(rel, "_col") and type(relPoint) == "string" and relPoint:find("RIGHT$")
                    and type(a[1]) == "string" and a[1]:find("LEFT$") and type(x) == "number"
                    and (x - GAP) % (GAP + COLW) ~= 0 then
                    found[#found + 1] = page .. ": a column gap of " .. x .. " px (W.COL_GAP is " .. GAP .. ")"
                end
                if rawget(f, "_col") and pageFrames[rawget(f, "_parent")] and type(rel) == "number" and rel ~= 0 then
                    found[#found + 1] = page .. ": first column starts at x = " .. rel
                end
            end
            -- Search boxes and filters sit in a card too (Kawa 2026-12-14, Guild recipes).
            -- Officer forms (Officer tools) are not redrawn yet: officers only, Kawa 2026-12-14.
            if rawget(f, "_input") and not page:find("^officers/") then
                local stop
                for pf, id in pairs(pageFrames) do if id == page then stop = pf end end
                if not inCard(f, stop) then found[#found + 1] = page .. ": a text box outside a card (" .. rawget(f, "_input") .. ")" end
            end
        end
    end
    table.sort(found)
    print(string.format("design audit: %d finding(s)", #found))
    for _, line in ipairs(found) do print("  DESIGN " .. line) end
    errors = errors + #found
end
-- Click every sheet tab and every list row that was built.
for _, f in ipairs(tia.frames) do
    local label = f.label
    if f._kind == "Button" and type(label) == "table" then
        local t = label._text
        if t == "Professions" or t == "Economy" or t == "Gear" or t == "Contribution" or t == "Summary" or t == "Talents" then
            click(f); clicked = (clicked or 0) + 1
        end
    end
    if f.item ~= nil and rawget(f, "_scripts") and rawget(f, "_scripts").OnClick then
        click(f, "LeftButton"); rows = (rows or 0) + 1
    end
end
ns.Window.Show("guild", "recipes")
ns.Window.Show("guild", "roster", { char = "bob doe" })
ns.Window.Redraw()
W:run(2)
-- Report someone through the form, as a player would.
local function button(text)
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and f.label._text == text and f._shown then return f end
    end
end
env.SlashCmdList.ANGRYOWLNEST("ban Vil Lain")
local form
for _, f in ipairs(tia.frames) do if f._kind == "EditBox" and f._text == "Vil Lain" then form = f end end
local submit = button("Report")
click(submit)                                   -- no reason yet: refused, form stays
local stillOpen = ns.Banlist.Get("vil lain") == nil
click(button("Scam"))
click(submit)
local reported = ns.Banlist.Get("vil lain") ~= nil
print(string.format("ban form: name filled %s, refused without reason %s, reported %s",
    tostring(form ~= nil), tostring(stillOpen), tostring(reported)))
if not (form and stillOpen and reported) then errors = errors + 1 end
-- User > My characters: the Tags sheet sets the played character's tags (was User > Profile).
ns.Window.Show("character", "mine")
W:run(1)
local function tagButton(tag)
    for _, f in ipairs(tia.frames) do if f._kind == "Button" and f.tag == tag and f._shown then return f end end
end
local tagsTab = tagButton("main") ~= nil        -- Tags card on the page (0.27.0), Main is a tag
local hadRaider = false
for _, t in ipairs(ns.Characters.Tags()) do if t == "raider" then hadRaider = true end end
click(tagButton("raider"))
local pickOnly = true                             -- a pick alone is not saved (Kawa 2026-12-17)
for _, t in ipairs(ns.Characters.Tags()) do if t == "raider" then pickOnly = hadRaider end end
if not pickOnly then errors = errors + 1 end
for _, f in ipairs(tia.frames) do
    if f._kind == "Button" and type(f.label) == "table" and f.label._text == "Save my character" and f._shown then click(f) end
end
local hasRaider = false
for _, t in ipairs(ns.Characters.Tags()) do if t == "raider" then hasRaider = true end end
print(string.format("my characters: Tags sheet %s, Raider toggled %s", tostring(tagsTab ~= nil), tostring(hadRaider ~= hasRaider)))
if not (tagsTab and hadRaider ~= hasRaider) then errors = errors + 1 end
-- My characters > Specs (Kawa 2026-12-17): a pick, then Save my character.
do
    local me = ns.Characters.Me().key
    local function treeButton(i)
        for _, f in ipairs(tia.frames) do if f._kind == "Button" and f.tree == i and f._shown then return f end end
    end
    ns.Characters.SetSpecs(me, {})
    W:run(3)                                      -- "Saved" is over: the button has its name back
    click(treeButton(3))
    local pickOnly = #ns.Characters.Specs(me) == 0
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and f.label._text == "Save my character" and f._shown then click(f) end
    end
    local saved = ns.Characters.Specs(me)
    print(string.format("my specs: pick not saved %s, saved %s", tostring(pickOnly), tostring(saved[1])))
    if not (pickOnly and saved[1] == 3) then errors = errors + 1 end
    ns.Characters.SetSpecs(me, {})
end
-- The nickname waits for the same Save button (Kawa 2026-12-23: one Save, always on screen).
do
    W:run(3)
    local old, box = ns.Characters.Nick()
    for _, f in ipairs(tia.frames) do if rawget(f, "_input") == "What the guild calls you" then box = f end end
    if box then
        box:SetText("Owlet")
        local s = rawget(box, "_scripts")
        if s and s.OnTextChanged then s.OnTextChanged(box, true) end
    end
    local waits = ns.Characters.Nick() == old
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and f.label._text == "Save my character" then click(f) end
    end
    local saved = ns.Characters.Nick()
    print(string.format("my nickname: typed not saved %s, saved %s", tostring(waits), tostring(saved)))
    if not (waits and saved == "Owlet") then errors = errors + 1 end
    ns.Characters.SetNick(old or "")
end
-- Gear enchants (Kawa 2026-12-15: some showed, others not): typed line or "Enchanted:" prefix,
-- and an item not loaded yet is asked again later (never remembered as "none").
do
    local saved, savedEnum = env.C_TooltipInfo, env.Enum
    local loaded = false
    env.Enum = { TooltipDataLineType = { ItemEnchantmentPermanent = 15 } }
    env.C_TooltipInfo = { GetHyperlink = function(link)
        if link == "a" then
            if not loaded then return { lines = { { leftText = "Loading" } } } end
            return { lines = { { leftText = "Helm" }, { leftText = "+8 Stamina", type = 15 } } }
        end
        return { lines = { { leftText = "Sword" }, { leftText = "Enchanted: Crusader" } } }
    end }
    local first = ns.CharPage.EnchantName("a")
    loaded = true
    local second = ns.CharPage.EnchantName("a")
    local third = ns.CharPage.EnchantName("b")
    env.C_TooltipInfo, env.Enum = saved, savedEnum
    print(string.format("gear enchants: not loaded %s, typed %s, prefix %s", tostring(first), tostring(second), tostring(third)))
    if not (first == nil and second == "+8 Stamina" and third == "Crusader") then errors = errors + 1 end
end
-- Crafting > Guild recipes: profession buttons, the crafters on the right, the filters.
ns.Window.Show("guild", "recipes")
W:run(1)
click(button("Tailoring"))
local crewRow
for _, f in ipairs(tia.frames) do
    if type(f.item) == "table" and f.item.key == "tia fil" and f.item.tier and f._shown then crewRow = f end
end
if crewRow then click(crewRow, "LeftButton") end
local chip = false
for _, f in ipairs(tia.frames) do
    if f._kind == "Button" and type(f.label) == "table" and type(f.label._text) == "string"
        and f.label._text:find("Crafter: ", 1, true) and f._shown then chip = true end
end
click(button("Skill: any"))
local skillNext = button("Skill 0-74") ~= nil
click(button("I know it"))
print(string.format("guild recipes: crafter row %s, crafter filter %s, skill cycles %s",
    tostring(crewRow ~= nil), tostring(chip), tostring(skillNext)))
if not (crewRow and chip and skillNext) then errors = errors + 1 end
-- Encyclopedia > Spells and Macros: a class column of icon buttons (D63).
local classOk = true
for _, pageKey in ipairs({ "spells", "macros" }) do
    ns.Window.Show("encyclopedia", pageKey)
    W:run(1)
    local mage = button("Mage")
    click(mage)
    if not (mage and mage.selected) then classOk = false end
end
print("encyclopedia: class column picks Mage on Spells and Macros: " .. tostring(classOk))
if not classOk then errors = errors + 1 end
-- Macros and Hunter pets as cards (2026-12-14): a category card, a macro card, a family card.
do
    ns.Window.Show("encyclopedia", "macros")
    W:run(1)
    local catCard, macroCard
    for _, f in ipairs(tia.frames) do
        if f.key == "Control" and f.count and f._shown ~= false then catCard = f end      -- column 2 (D85)
    end
    if catCard then click(catCard) end
    for _, f in ipairs(tia.frames) do
        if type(f.item) == "table" and f.item.c == "Control" and f.item.t and f.sub and f._shown ~= false then macroCard = f end
    end
    if macroCard then click(macroCard) end
    ns.Window.Show("encyclopedia", "pets")
    W:run(1)
    local famCard
    for _, f in ipairs(tia.frames) do
        if type(f.item) == "table" and f.item.skills and #f.item.skills > 0 and f._shown ~= false then famCard = famCard or f end
    end
    if famCard then click(famCard); print("first pet family: " .. famCard.item.name .. ", " .. #famCard.item.skills .. " skills") end
    print(string.format("encyclopedia cards: category %s, macro %s, pet family %s",
        tostring(catCard ~= nil), tostring(macroCard ~= nil), tostring(famCard ~= nil)))
    if not (catCard and macroCard and famCard) then errors = errors + 1 end
end
-- Window: never bigger than the screen; full screen and back; /nest reset.
local win = env.AngryOwlNestWindow
local fitOk, fullOk, resetOk = false, false, false
if win then
    win:SetSize(5000, 4000)
    ns.Window.Fit()
    fitOk = win._w <= 1920 and win._h <= 1080
    win:SetSize(1200, 700)
    ns.Window.ToggleFull()
    local wasFull = win._w == 1904 and win._h == 1064
    ns.Window.ToggleFull()
    fullOk = wasFull and win._w == 1200 and win._h == 700
    win:SetSize(5000, 4000)
    env.SlashCmdList.ANGRYOWLNEST("reset")
    resetOk = win._w <= 1920 and win._h <= 1080 and ns.Store.Settings().window.scale == 1
end
print(string.format("window: kept inside the screen %s, full screen and back %s, /nest reset %s",
    tostring(fitOk), tostring(fullOk), tostring(resetOk)))
if not (fitOk and fullOk and resetOk) then errors = errors + 1 end
-- My hub > My economy (D164): every view opens, the filters answer, a source opens its lines, a run starts and stops.
do
    local LG, me = ns.Ledger, ns.Transport.MyKey()
    ns.Bus.Emit("Tax.Moved", "i", "loot", 12345)
    ns.Bus.Emit("Tax.Moved", "x", "repair", 300)
    LG._Add({ k = "iauction", v = 50000, s = "Copper Bar", n = 20 })
    LG._Crafted(2149)
    ns.Window.Show("character", "passive")           -- the old id still opens it
    W:run(3)
    local there = ns.Window.Current() == "character/economy"
    local seen = 0
    for _, v in ipairs({ "History", "Items", "Crafting", "Farm runs", "Overview" }) do
        local b = button(v)
        if b then click(b); W:run(1); seen = seen + 1 end
    end
    for _, p in ipairs({ "Today", "30 days", "All" }) do local b = button(p); if b then click(b); W:run(1); seen = seen + 1 end end
    click(button("Farm runs")); click(button("Start")); W:run(120)
    local going = ns.FarmRuns.Now()
    click(button("Stop")); W:run(3)
    local ran = going and going.seconds >= 119 and not ns.FarmRuns.Now() and #ns.FarmRuns.List({ days = 1, char = me }) == 1
    print(string.format("my economy: opens %s, views and periods %d, run %s", tostring(there), seen, tostring(ran)))
    if not (there and seen >= 8 and ran) then errors = errors + 1 end
end
-- Availability (in My agenda): paint three hours, save, look at the guild, export.
ns.Window.Show("character", "hub")
local painted = 0
env.IsMouseButtonDown = function() return true end
for _, f in ipairs(tia.frames) do
    if f.index and f.day == 5 and f.hour >= 20 and f.hour <= 22 then
        local sc = rawget(f, "_scripts")
        if f.hour == 20 then sc.OnMouseDown(f) else sc.OnEnter(f) end
        painted = painted + 1
    end
end
click(button("Save"))
local saved = ns.Availability.Mine().g
local friday = saved:sub(ns.Availability.Cell(5, 20), ns.Availability.Cell(5, 22))
click(button("Whole guild"))
for _, f in ipairs(tia.frames) do
    if f.index == ns.Availability.Cell(5, 21) then rawget(f, "_scripts").OnEnter(f) end
end
-- Availability and Donations both have one; since 0.29.0 they share ONE copy
-- window (the last click wins), so look right after each click.
local exported
local function lookExport()
    for _, f in ipairs(tia.frames) do
        if f._kind == "EditBox" and f._text:find("angry-owl-nest/export", 1, true) and f._text:find("\"availability\"", 1, true) then exported = true end
    end
end
for _, f in ipairs(tia.frames) do
    if f._kind == "Button" and type(f.label) == "table" and f.label._text == "Export (JSON)" then click(f); lookExport() end
end
print(string.format("availability: painted %d, saved friday 20-22h = %s, export shown %s", painted, friday, tostring(exported)))
if friday ~= "222" or not exported then errors = errors + 1 end
-- Calendar: post a dungeon with the buttons, as a player would.
local function clickAll(text)
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and f.label._text == text then click(f) end
    end
end
-- A button whose text holds a tick box in front of the words.
local function clickTick(text)
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and tostring(f.label._text):find(text, 1, true) then click(f) end
    end
end
env.date, env.time = os.date, os.time
local said = {}
env.SendChatMessage = function(text, channel) said[#said + 1] = channel .. ":" .. text end
local invited = {}
env.C_PartyInfo = { InviteUnit = function(name) invited[#invited + 1] = name end }
env.SlashCmdList.ANGRYOWLNEST("event")
clickAll("Dungeon")                  -- the filter and the kind
clickAll("Now")
-- Then 30 minutes later with the time arrows (the form has nothing to type, D86).
for _ = 1, 2 do
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and f.tooltip == "15 minutes later" and f._shown then click(f) end
    end
end
clickAll("5")
-- No "my role" in the form: posting does not sign up (D65).
clickAll("Post")
local fresh
for _, ev in ipairs(ns.Events.List()) do
    if ev.kind == "dungeon" and ev.max == 5 and ev.title:find("Dungeon") then fresh = ev end
end
local notSigned = fresh ~= nil and fresh.myAnswer == nil
print("posting does not sign the organiser up: " .. tostring(notSigned))
if not notSigned then errors = errors + 1 end
clickAll("Tank")                     -- the organiser signs up from the event, like everyone
-- Picks are not saved yet (Kawa 2026-12-17): Save my answer sends them.
local unsaved = true
for _, ev in ipairs(ns.Events.List()) do
    if ev.kind == "dungeon" and ev.max == 5 and ev.myAnswer and ev.title:find("Dungeon") then unsaved = false end
end
print("role pick alone is not saved: " .. tostring(unsaved))
if not unsaved then errors = errors + 1 end
clickAll("Save my answer")
local posted
for _, ev in ipairs(ns.Events.List()) do
    if ev.kind == "dungeon" and ev.max == 5 and ev.myRole == "tank" and ev.myAnswer == "yes" and ev.title:find("Dungeon") then posted = ev end
end
bob.ns.Events.Answer(posted and posted.key or "x#1", "yes", "heal")
W:run(30)
ns.Window.Show("guild", "calendar")
clickAll("Announce in guild chat")
for _, f in ipairs(tia.frames) do        -- click Bob in the list of who comes: one invitation
    if type(f.item) == "table" and f.item.who and f.item.who.key == "bob doe" then click(f) end
end
print(string.format("calendar: posted %s, announced %d, invited %s", tostring(posted ~= nil), #said, tostring(invited[1])))
if not (posted and #said == 1 and said[1]:find("^GUILD:") and invited[1] == "Bob-Doe") then errors = errors + 1 end

-- Half an hour later the officer confirms attendance: Bob marked absent with one click.
W:run(31 * 60)
ns.Window.Show("guild", "calendar")
ns.Window.Redraw()
W:run(1)
for _, f in ipairs(tia.frames) do
    if type(f.item) == "table" and f.item.who and f.item.who.key == "bob doe" then click(f) end
end
for _, f in ipairs(tia.frames) do
    if f._kind == "Button" and type(f.label) == "table" and f.label._text == "Confirm attendance (1)" then click(f) end
end
W:run(5)
local att = posted and ns.Attendance.Of(posted.key)
print(string.format("attendance: confirmed %s, present %s", tostring(att ~= nil), att and table.concat(att.present, ",") or "-"))
if not (att and #att.present == 1 and att.present[1] == "tia fil") then errors = errors + 1 end
-- D82: Raid kind -> pick the instance in a list: title, size and loot list follow.
env.SlashCmdList.ANGRYOWLNEST("event")
clickAll("Raid")
clickAll("Pick the raid")
local listed = false
for _, f in ipairs(tia.frames) do
    if type(f.item) == "table" and f.item.k == "OnyxiasLairNew" and f.size and f.text then listed = true; click(f); break end
end
clickAll(">")                        -- tomorrow (and 15 minutes later, and next month's view)
clickAll("Post")
local ony
for _, ev in ipairs(ns.Events.List()) do if ev.instance == "OnyxiasLairNew" then ony = ev end end
local instOk = listed and ony ~= nil and ony.max == 40 and ony.title:find("Onyxia's Lair", 1, true) ~= nil
print("event form instance picker: " .. tostring(instOk) .. " (listed " .. tostring(listed) .. ")")
if not instOk then errors = errors + 1 end
if ony then ns.Events.Cancel(ony.key) end

-- Shop: Tia (officer) adds a reward with the form, Bob asks, Tia delivers.
ns.Farm.Record("Bob Doe", 0, 200000)              -- Bob: 20 gold, 20 points
-- Rewards page parked since 0.21.0 (D87): the shop module itself still works.
local offerKey = ns.Shop.AddOffer({ title = "Flask of the Titans", price = 1250 })
W:run(30)
if offerKey then bob.ns.Shop.Ask(offerKey, "merci") end
W:run(30)
do
    local o = ns.Shop.Get(offerKey)
    for _, a in ipairs(o and o.asks or {}) do ns.Shop.Deliver(a.key, o.key) end
end
W:run(5)
local bobBal = ns.Shop.Balance(ns.Players.OfChar("bob doe").id)
print(string.format("shop: reward added %s, delivered, Bob's balance %s", tostring(offerKey ~= nil), tostring(bobBal)))
if not (offerKey and bobBal == 1250) then errors = errors + 1 end   -- 5 + 20 gold earlier, minus 12.5

-- Guild bank: Tia names Bob banker on the Officers page; Bob's bags show up.
ns.Window.Show("officers", "tools")
local bankerBox
for _, f in ipairs(tia.frames) do
    if f._kind == "EditBox" and rawget(f, "placeholder") == "Character name" then bankerBox = f end
end
if bankerBox then
    bankerBox:SetText("Bob Doe")
    clickAll("Add")
end
W:run(30)
bob.env.C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end,
    GetContainerItemInfo = function() return { itemID = 2589, stackCount = 33 } end,
}
bob.ns.Bank.ReadBags()
W:run(30)
ns.Window.Show("guild", "bank")
ns.Window.Redraw()
W:run(1)
print(string.format("bank: banker named %s, stock seen %d", tostring(ns.Rules.IsBanker("bob doe")), ns.Bank.Count(2589)))
if not (ns.Rules.IsBanker("bob doe") and ns.Bank.Count(2589) == 33) then errors = errors + 1 end

-- Roster rules: an officer clicks "Edit the roster rules" and lands in the charter editor.
ns.Window.Show("guild", "charter")
clickAll("Edit the roster rules")
local inEditor = ns.Window.Current() == "guild/charter"
print("roster rules: edit button opens the charter editor: " .. tostring(inEditor))
if not inEditor then errors = errors + 1 end
-- The friends of the guild rules are the third box of the same editor (D67).
local friendBox
for _, f in ipairs(tia.frames) do
    if f._kind == "EditBox" and f._text == ns.Charter.Friend().t then friendBox = f end
end
if friendBox then friendBox._text = "Friends: be on time." end
clickAll("Save (changed rules are accepted again)")
W:run(1)
local fOk = friendBox ~= nil and ns.Charter.Friend().t == "Friends: be on time." and not ns.Charter.MustSign()
print("charter editor: friends' rules saved, members not asked again: " .. tostring(fOk))
if not fOk then errors = errors + 1 end
ns.Window.Show("guild", "charter")
clickAll("Edit the roster rules")
clickAll("Cancel")
-- Who accepted the charter: on Guild > Officers, for officers.
ns.Window.Show("officers", "tools")
if not ns.Charter.CanEdit() then errors = errors + 1 end
ns.Window.Redraw()

-- User > Notepad: typed text is kept for the account, and shown again.
do
    ns.Window.Show("character", "notepad")
    local box = ns.Notepad.area and ns.Notepad.area.box
    local ok = false
    if box and rawget(box, "_scripts") and box._scripts.OnTextChanged then
        box._text = "farm 20 Felcloth"
        box._scripts.OnTextChanged(box, true)
        box._text = ""
        ns.Window.Show("guild", "news")
        ns.Window.Show("character", "notepad")
        ok = ns.Store.Account().notepad == "farm 20 Felcloth" and box._text == "farm 20 Felcloth"
    end
    print("notepad: saved as typed and shown again: " .. tostring(ok))
    if not ok then errors = errors + 1 end
end
-- Guides: Tia (officer) opens Onyxia, edits, saves.
ns.Window.Show("encyclopedia", "raids", { page = "onyxias-lair/onyxia" })
clickAll("Edit")
clickAll("Save")
W:run(5)
local onyx = ns.Guides.Get("onyxias-lair/onyxia")
print("guides: page saved by an officer: " .. tostring(onyx and onyx.at ~= nil))
if not (onyx and onyx.at) then errors = errors + 1 end
ns.Window.Show("encyclopedia", "dungeons")
clickAll("Proposals (0)")
-- Guide cards (D72): Barrow Deeps shows its bosses as tiles; a tile opens the boss page.
do
    clickAll("Cancel")
    ns.Window.Show("encyclopedia", "raids", { page = "barrow-deeps" })
    local tiles, chill = 0, nil
    for _, f in ipairs(tia.frames) do
        if type(f.boss) == "table" and f._shown then
            tiles = tiles + 1
            if f.boss.id == "barrow-deeps/chillhowl" then chill = f end
        end
    end
    if chill then click(chill) end
    local opened = chill ~= nil
    local boss = ns.Guides.Get("barrow-deeps/chillhowl")
    local dmg = ns.GuideReader.DamageText(boss.dmg, true)
    local secs = ns.GuideReader.Sections("Intro line.\n\nFIGHT DATA (Forever, 12 Dec 2026)\n- a\nTACTICS\nPhase 1: go.", "THE FIGHT")
    local ok = tiles >= 8 and opened and dmg:find("Frost", 1, true) ~= nil and #secs == 3
        and secs[2].title == "FIGHT DATA (Forever, 12 Dec 2026)" and secs[3].body == "Phase 1: go."
        and ns.Guides.Get("barrow-deeps").entrances[1].zone == "Winterspring"
    print(string.format("guide cards: %d boss tiles, boss opened, damage icons, %d text boxes: %s", tiles, #secs, tostring(ok)))
    if not ok then errors = errors + 1 end
    -- Hyjal boss page: a POSITIONS card shows the boss's own drawing (Media/Maps).
    ns.Window.Show("encyclopedia", "raids", { page = "hyjal-summit/bandalar" })
    local map
    for _, f in ipairs(tia.frames) do
        for _, t in ipairs(rawget(f, "_made") or {}) do
            if type(rawget(t, "_tex")) == "string" and rawget(t, "_tex"):find("Maps\\Hyjal%-bandalar") then map = t end
        end
    end
    local mapOk = map ~= nil and map._shown ~= false
    print("guide positions drawing on a Hyjal boss page: " .. tostring(mapOk))
    -- D153, D158: DO THIS = numbered steps, THE FIGHT = times, YOUR ROLE = boxes, doubts marked; the drawing opens in big.
    local GRd = ns.GuideReader
    local text = ns.Guides.Get("barrow-deeps/well-of-sorrow").o
    local boxes = GRd.Sections(text, "THE FIGHT")
    local steps = GRd.Rows(boxes[1].body, true)
    local data = GRd.Rows("- 0:16: first adds\n- Before: get ready", false, true)
    local roles = GRd.Roles(boxes[3].body)
    local doubt = GRd.Rows("- Not sure: a or b")[1]
    env.UIParent.GetHeight = env.UIParent.GetHeight or function() return 768 end
    GRd.ShowMap("Barrow-well-of-sorrow", "Well of Sorrow")
    local rowsOk = boxes[1].title == "DO THIS" and #steps == 4 and steps[4].mark == "4" and data[1].label == "0:16"
        and data[2].label == "Before" and #boxes == 4 and #roles == 3 and #roles[1].points > 0 and doubt.mark == "?" and doubt.text == "a or b"
        and env.AngryOwlNestMap and env.AngryOwlNestMap:IsShown()
    print("guide rows, steps and enlarged drawing: " .. tostring(rowsOk and true or false))
    if not rowsOk then errors = errors + 1 end
    if env.AngryOwlNestMap then env.AngryOwlNestMap:Hide() end
    if not mapOk then errors = errors + 1 end
    -- D136: every raid boss of the guides has its face, in the list, on the tiles and on its page.
    local drawn, faces, without = {}, 0, {}
    env.SetPortraitTextureFromCreatureDisplayID = function(tex, id) drawn[tex] = id; tex:SetTexture("face" .. id) end
    for _, inst in ipairs(ns.GuideData) do
        for _, b in ipairs(inst.bosses) do
            local _, display = ns.GuideReader.BossIds(b.name)
            if display then faces = faces + 1 else without[#without + 1] = b.name end
        end
    end
    ns.Window.Show("encyclopedia", "raids", { page = "barrow-deeps" })
    ns.Window.Show("encyclopedia", "raids", { page = "barrow-deeps/chillhowl" })
    local inList, onPage, stale = false, false, 0
    for _, f in ipairs(tia.frames) do
        local icon, pic = rawget(f, "icon"), rawget(f, "pic")
        if rawget(f, "key") == "barrow-deeps/chillhowl" and icon then inList = drawn[icon] == 141938 end
        if type(pic) == "table" and rawget(pic, "tex") and drawn[pic.tex] == 141938 then onPage = true end
        if rawget(f, "key") == "barrow-deeps" and icon and drawn[icon] then stale = stale + 1 end
    end
    local tex = env.CreateFrame("Frame"):CreateTexture()
    local unknown = ns.GuideReader.PaintBoss(tex, "Nobody Knows") == false
    local count = 0
    env.SetPortraitTextureFromCreatureDisplayID = function(x) count = count + 1; x:SetTexture("face") end
    ns.GuideReader.PaintBoss(tex, "Onyxia"); ns.GuideReader.PaintBoss(tex, "Onyxia")
    ns.Bus.Emit("PLAYER_ENTERING_WORLD"); ns.GuideReader.PaintBoss(tex, "Onyxia")
    local faceOk = faces >= 23 and #without == 0 and inList and onPage and stale == 0 and unknown and count == 2
    print(string.format("boss faces: %d (without: %s), list %s, page %s, redrawn only after a loading screen %s: %s", faces,
        table.concat(without, ", "), tostring(inList), tostring(onPage), tostring(count == 2), tostring(faceOk)))
    if not faceOk then errors = errors + 1 end
    -- Loot & reserves: a boss keeps its face when it moves to another row while scrolling.
    local row1, row2, kept = env.CreateFrame("Frame"), env.CreateFrame("Frame"), {}
    row1.icon, row2.icon, row1.bossFace, row2.bossFace = row1:CreateTexture(), row2:CreateTexture(), false, false
    local put = ns.LootFace(kept, row2, "Onyxia")
    local moved = ns.LootFace(kept, row1, "Onyxia") and ns.LootFace(kept, row2, nil) == false
    local lootOk = put and moved and kept.Onyxia._shown and kept.Onyxia:GetParent() == row1
        and ns.LootFace(kept, row1, "Nobody Knows") == false and not kept.Onyxia._shown
    print("loot page: boss faces follow their row, crown when unknown: " .. tostring(lootOk))
    if not lootOk then errors = errors + 1 end
    ns.GuideReader.ShowWindow("hyjal-summit/anara-chillwind")
    local gw = env.AngryOwlNestGuides ~= nil
    print("guides window (friends): " .. tostring(gw))
    if not gw then errors = errors + 1 end
    -- Esc > Options > AddOns: the Settings page in the game's options.
    local cat
    env.Settings = { RegisterCanvasLayoutCategory = function(frame, name) cat = { frame = frame, name = name } return cat end,
        RegisterAddOnCategory = function() end }
    local reg = ns.Options.Register()
    local sc = cat and rawget(cat.frame, "_scripts")
    if sc and sc.OnShow then sc.OnShow(cat.frame) end
    local optOk = reg and cat and cat.name == "Angry Owl Nest"
    print("options panel registered and drawn: " .. tostring(optOk))
    -- Encyclopedia > Professions: trainers and gathering boxes draw without error.
    ns.Window.Show("encyclopedia", "professions")
    for _, prof in ipairs({ "Mining", "Herbalism", "Skinning", "Fishing", "Leatherworking" }) do clickAll(prof) end
    local cg = ns.Window.Current() == "encyclopedia/professions"
    print("profession guides with trainers and gathering rules: " .. tostring(cg))
    if not cg then errors = errors + 1 end
    if not optOk then errors = errors + 1 end
end

-- /nest log opens the copy window with the log.
env.SlashCmdList.ANGRYOWLNEST("log")
local logShown = false
for _, f in ipairs(tia.frames) do
    if f._kind == "EditBox" and f._text:find("version ", 1, true) then logShown = true end
end
print("log window: " .. tostring(logShown))
if not logShown then errors = errors + 1 end

-- Input hint: hidden once there is text, even when a page set its own OnTextChanged.
local tb = ns.Widgets.Input(UIParent, "hint")
tb:SetScript("OnTextChanged", function() end)
tb:SetText("Bob Doe")
local hintHidden = tb.hint:IsShown() == false
tb:SetText("")
local hintBack = tb.hint:IsShown() ~= false
print("input hint: hidden with text " .. tostring(hintHidden) .. ", back when empty " .. tostring(hintBack))
if not (hintHidden and hintBack) then errors = errors + 1 end

-- The full export of this guild (it has a tailor) matches the contract.
env.date = os.date
local fx = io.open("/tmp/aonest-export-ui.json", "w")
fx:write((ns.Export.Text()))
fx:close()
local okx = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export-ui.json')); jsonschema.validate(d,s); p=d['sections']['professions']; "
    .. "assert p and p[0]['character']=='tia-fil' and len(p[0]['recipe_ids'])>0; e=d['sections']['events']; assert e and e[0]['kind']=='dungeon' and len(e[0]['going'])==2\"")
print("export with professions matches the contract: " .. tostring(okx == 0 or okx == true))
if not (okx == 0 or okx == true) then errors = errors + 1 end
-- Master loot (D80): a drop shows on the page with its detail, no error.
do
    local ML = ns.MasterLoot
    ML._Reset()
    ML._AddDrop(278212, "|cffa335ee|Hitem:278212|h[Mantle]|h|r", 4, "Boss")
    local okML, errML = pcall(ns.Window.Show, "raid", "masterloot", { item = 278212 })
    local okFill = okML and pcall(ML._Fill)
    print("master loot page with a drop: " .. tostring(okML and okFill) .. (okML and "" or (" " .. tostring(errML))))
    if not (okML and okFill) then errors = errors + 1 end
    -- 2026-12-13: names as a grid of buttons while the corpse is open.
    local saved = { ML.CanRun, ML.LootOpen, ML.Candidates }
    ML.CanRun, ML.LootOpen = function() return true end, function() return true end
    ML.Candidates = function() return { { index = 1, name = "Zed Roux" }, { index = 2, name = "Ana Costa" }, { index = 3, name = "Bob Doe" } } end
    local okGrid, errGrid = pcall(ML._Fill)
    ML.CanRun, ML.LootOpen, ML.Candidates = saved[1], saved[2], saved[3]
    print("master loot names grid: " .. tostring(okGrid) .. (okGrid and "" or (" " .. tostring(errGrid))))
    if not okGrid then errors = errors + 1 end
    ML._Reset()
end
-- Guild news (D56): unread news covers the panel when the Nest opens; Close marks it read.
local posted = ns.News.Post("Raid night", "Bring flasks.\n\nSee you at 9.")
ns.Store.Account().newsSeen = {}
local win = env.AngryOwlNestWindow
if win and win:IsShown() then ns.Window.Toggle() end
ns.Window.Toggle()
win = env.AngryOwlNestWindow
rawget(win, "_scripts").OnShow(win)          -- the stub's Show does not run OnShow
W:run(1)
local covered = ns.NewsView.Covering()
for _, f in ipairs(tia.frames) do
    if f._kind == "Button" and f.kind == "primary" and type(f.label) == "table" and f.label._text == "Close" then click(f) end
end
local newsOk = posted and covered and not ns.NewsView.Covering() and ns.News.Unread() == nil
print("news covers the panel until closed: " .. tostring(newsOk) .. " (posted " .. tostring(posted) .. ", covered " .. tostring(covered) .. ")")
if not newsOk then errors = errors + 1 end
-- Craft orders (D126): after the news, a second cover sums up the orders I can make; then
-- My agenda lists them.
do
    local O = ns.Orders
    bob.ns.Orders.Place(18560, 3, "for my bags")
    bob.ns.Orders.Place(18401)
    W:run(30)
    ns.Crafting.Invalidate()
    ns.Store.Account().newsSeen, ns.Store.Account().ordersSeen = {}, {}
    rawget(win, "_scripts").OnShow(win)
    local newsFirst = ns.NewsView.Covering() and not ns.OrdersView.Covering()
    local function close()
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and f.kind == "primary" and type(f.label) == "table" and f.label._text == "Close" and f._parent:IsShown() then
                click(f)
                return
            end
        end
    end
    close()
    local then2 = not ns.NewsView.Covering() and ns.OrdersView.Covering()
    local rows, links = 0, 0
    for _, f in ipairs(tia.frames) do
        if f.ws and f.take and f.item and f.name and f.name._text:find("Bob Doe", 1, true) then
            rows = rows + 1
            if f.name._text:find("|H", 1, true) then links = links + 1 end
        end
    end
    -- Take one: it stays in the panel, marked as mine.
    local taken
    for _, f in ipairs(tia.frames) do
        if not taken and f.ws and f.take and f.item and f.name and f.name._text:find("Bob Doe", 1, true) then taken = f.item.key; click(f.take) end
    end
    W:run(1)
    local stays = ns.OrdersView.Covering() and O.Get(taken).status == "taken"
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and f.label._text == "Close" and not ns.NewsView.Covering() and ns.OrdersView.Covering() then click(f) end
    end
    local closed = not ns.OrdersView.Covering()
    rawget(win, "_scripts").OnShow(win)
    local once = not ns.OrdersView.Covering()
    -- My agenda > MY ORDERS.
    O.Place(18560, 7)
    ns.Window.Show("character", "hub")
    W:run(1)
    local agenda = { mine = false, make = 0 }
    for _, f in ipairs(tia.frames) do
        local t = f._kind == "Button" and f._shown and type(f.text) == "table" and f.text._text
        if t and t:find("x7", 1, true) and t:find("waiting", 1, true) then agenda.mine = true end
        if t and t:find("for Bob Doe", 1, true) then agenda.make = agenda.make + 1 end
    end
    local ok = newsFirst and then2 and rows == 2 and links == 2 and stays and closed and once and agenda.mine and agenda.make == 2
    print(string.format("craft orders: news first %s, then the orders %s (%d rows, %d links), taken stays %s, closed %s, once %s, agenda %s/%d",
        tostring(newsFirst), tostring(then2), rows, links, tostring(stays), tostring(closed), tostring(once), tostring(agenda.mine), agenda.make))
    if not ok then errors = errors + 1 end
    O.Close(1)
    bob.ns.Orders.Close(1)
    bob.ns.Orders.Close(2)
    W:run(30)
end
-- D86 simplify: the left menu, hidden menus, officer-only pages.
do
    local shown = {}
    for _, sec in ipairs(ns.Window.SECTIONS) do if ns.Window.SectionShown(sec.key) then shown[#shown + 1] = sec.key end end
    local officerSees = table.concat(shown, ",")
    -- A member: same add-on, not an officer.
    local isOff = ns.Guild.IsOfficer
    ns.Guild.IsOfficer = function() return false end
    local member = {}
    for _, sec in ipairs(ns.Window.SECTIONS) do if ns.Window.SectionShown(sec.key) then member[#member + 1] = sec.key end end
    local leaderHidden, announceHidden = true, true
    for _, def in ipairs(ns.Window.Pages("guild")) do if def.key == "check" and ns.Window.PageVisible(def) then leaderHidden = false end end
    for _, def in ipairs(ns.Window.Pages("officers")) do if def.key == "announce" and ns.Window.PageVisible(def) then announceHidden = false end end
    ns.Window.Show("officers", "tools")                 -- nothing for a member there: Home
    local toHome = ns.Window.Current() == "character/hub"
    ns.Guild.IsOfficer = isOff
    -- Settings > Menus I use: untick Encyclopedia.
    clickAll("Settings")
    ns.Store.Settings().hiddenMenus = { encyclopedia = true }
    ns.Window.RefreshNav()
    local pvpHidden = not ns.Window.SectionShown("encyclopedia") and ns.Window.SectionShown("guild")
    ns.Store.Settings().hiddenMenus = nil
    ns.Window.RefreshNav()
    print(string.format("menus: officer %s | member %s | leader panel shown %s, announcements hidden %s, officers -> My agenda %s, Encyclopedia hidden %s",
        officerSees, table.concat(member, ","), tostring(not leaderHidden), tostring(announceHidden), tostring(toHome), tostring(pvpHidden)))
    -- D87: Me, Guild, Encyclopedia (+ Officers); the Leader panel is for every member.
    if officerSees ~= "character,guild,encyclopedia,officers"
        or table.concat(member, ",") ~= "character,guild,encyclopedia"
        or not (not leaderHidden and announceHidden and toHome and pvpHidden) then errors = errors + 1 end
end
-- The rules are signed once: when officers change them, members are told on Home, not blocked.
do
    local get = ns.Charter.Get
    local t = get()
    ns.Charter.Get = function() return { g = t.g, r = t.r, u = ns.Util.Now() + 999 } end
    local notBlocked = not ns.Charter.MustSign() and ns.Window.Gate() == nil and not ns.Charter.Accepted("g")
    local card = false
    for _, c in ipairs(ns.NewsView.ForYou()) do if c[2] == "THE GUILD RULES CHANGED" then card = true end end
    ns.Charter.Get = get
    print(string.format("changed rules: not blocking %s, Home card %s", tostring(notBlocked), tostring(card)))
    if not (notBlocked and card) then errors = errors + 1 end
end
-- Calendar month: Onyxia's head on its day; a click on a day sets the form's day.
do
    local now = ns.Util.Now()
    local key = ns.Events.Post({ kind = "raid", title = "Onyxia", at = now + 2 * 86400, max = 40, instance = "OnyxiasLairNew" })
    W:run(1)
    ns.Window.Show("guild", "calendar", { event = key })
    local onyIcon = false
    for _, f in ipairs(tia.frames) do
        if f.dayStart and f.icons and f.icons[1]._shown and tostring(f.icons[1].tex and f.icons[1].tex._tex or ""):find("Dragon_Black") then onyIcon = true end
    end
    env.SlashCmdList.ANGRYOWLNEST("event")
    local target = ns.Util.DayStart(now + 3 * 86400)
    local tooFar = ns.Util.DayStart(now + 70 * 86400)
    for _, f in ipairs(tia.frames) do if f.dayStart == target then click(f) end end
    local dayLabel
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and f.tooltip == "Click a day in the month, or use < and >. Up to 8 weeks ahead." then dayLabel = f.label._text end
    end
    local farRefused = true
    ns.Window.Show("guild", "calendar")
    -- a day past 8 weeks is refused (no wrap back to today)
    local before = dayLabel
    for _, f in ipairs(tia.frames) do if f.dayStart == tooFar then click(f); farRefused = false end end
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and f.tooltip == "Click a day in the month, or use < and >. Up to 8 weeks ahead." then dayLabel = f.label._text end
    end
    farRefused = farRefused or dayLabel == before
    local want = ns.Util.Day(target + 3600, true)
    print(string.format("calendar month: Onyxia icon %s, day click -> %s (want %s), past 8 weeks refused %s",
        tostring(onyIcon), tostring(before), want, tostring(farRefused)))
    if not (onyIcon and before == want and farRefused) then errors = errors + 1 end
    clickAll("Cancel")
    ns.Events.Cancel(key)
end
-- Weekly events show on every week of the month (Kawa 2026-12-14).
do
    local now = ns.Util.Now()
    local key = ns.Events.Post({ kind = "raid", title = "Weekly Ony", at = now + 3600, max = 40, instance = "OnyxiasLairNew", weekly = true })
    W:run(2)
    ns.Window.Show("guild", "calendar")
    local days = 0
    for _, f in ipairs(tia.frames) do
        if f.dayStart and f.tip and f.tip:find("Weekly Ony", 1, true) then days = days + 1 end
    end
    print("calendar: weekly event on " .. days .. " days")
    if days < 3 then errors = errors + 1 end
    -- My answer to this week is not shown on the next weeks (Kawa 2026-12-17:
    -- "I feel subscribed to everything").
    ns.Events.Answer(key, "yes", "dps")
    W:run(2)
    ns.Window.Show("guild", "calendar", { event = key })
    local ev = ns.Events.Get(key)
    local nextWeek = ev and ns.Events.Week(key, ev.at + ns.Events.WEEK)
    local own = ev and ev.myAnswer == "yes" and nextWeek and not nextWeek.myAnswer
    local rowsYes = 0
    for _, f in ipairs(tia.frames) do
        if type(f.item) == "table" and f.item.key == key and f._shown and f.mine and tostring(f.mine._text):find("You go", 1, true) then
            rowsYes = rowsYes + 1
        end
    end
    print(string.format("weekly answer stays on its week: %s, list rows saying You go: %d", tostring(own), rowsYes))
    if not (own and rowsYes == 1) then errors = errors + 1 end
    ns.Events.Cancel(key)
end
-- A click on a day opens that day's event on the right (bug Kawa 2026-12-17:
-- the card kept the event picked before).
do
    local now = ns.Util.Now()
    local k1 = ns.Events.Post({ kind = "dungeon", title = "Day one", at = now + 2 * 86400, max = 5 })
    local k2 = ns.Events.Post({ kind = "farm", title = "Day two", at = now + 4 * 86400, max = 5 })
    W:run(2)
    ns.Window.Show("guild", "calendar", { event = k1 })
    local d2 = ns.Util.DayStart(now + 4 * 86400)
    for _, f in ipairs(tia.frames) do if f.dayStart == d2 and f._shown then click(f) end end
    local picked = ns._CalendarPicked()
    local empty = ns.Util.DayStart(now + 5 * 86400)
    for _, f in ipairs(tia.frames) do if f.dayStart == empty and f._shown then click(f) end end
    local none = ns._CalendarPicked()
    print(string.format("day click opens that day's event: %s, empty day clears it: %s", tostring(picked == k2), tostring(none == nil)))
    if not (picked == k2 and none == nil) then errors = errors + 1 end
    ns.Events.Cancel(k1)
    ns.Events.Cancel(k2)
end
-- Roster level-60 summary (Kawa 2026-12-17): talent tree read from the game, card on the roster.
do
    env.GetNumTalentTabs = function() return 3 end
    env.GetTalentTabInfo = function(i) return 100 + i, ({ "Arms", "Fury", "Protection" })[i], "", "icon", ({ 5, 0, 31 })[i] end
    local newShape = ns.Characters.ReadSpec("WARRIOR")
    env.GetTalentTabInfo = function(i) return ({ "Holy", "Protection", "Retribution" })[i], "icon", ({ 31, 0, 20 })[i] end
    local oldShape = ns.Characters.ReadSpec("PALADIN")
    env.GetNumTalentTabs, env.GetTalentTabInfo = nil, nil
    -- Forever: one GetSpecializationInfo call per tree, points spent 7th; GetSpecialization stuck on 1.
    env.GetSpecialization = function() return 1 end
    env.C_SpecializationInfo = { GetSpecializationInfo = function(i)
        return 70 + i, ({ "Arms", "Fury", "Protection" })[i], "", "icon", nil, 1, ({ 5, 46, 0 })[i]
    end }
    local forever = ns.Characters.ReadSpec("WARRIOR")
    if not (forever and forever.p == "5/46/0") then print("points per tree: " .. tostring(forever and forever.p)); errors = errors + 1 end
    env.C_SpecializationInfo, env.GetSpecialization = nil, nil
    print("Forever tree read: " .. tostring(forever and forever.n) .. " " .. tostring(forever and forever.r))
    if not (forever and forever.n == "Fury" and forever.r == "dps" and forever.t == 2) then errors = errors + 1 end
    local r = ns.Players.Recap()
    ns.Window.Show("guild", "roster")
    W:run(1)
    local head
    local trees = 0
    for _, f in ipairs(tia.frames) do
        if f.tiles and f.head and not f.recruitGrid then
            head = f.head._text
            for _, t in ipairs(f.tiles) do trees = trees + #t.trees end
        end
    end
    print("roster summary: class cards with tree rows: " .. trees)
    if trees ~= 27 then errors = errors + 1 end
    local ok = newShape and newShape.r == "tank" and newShape.n == "Protection" and oldShape and oldShape.r == "heal"
        and type(r.chars) == "number" and head and head:find("LEVEL 60", 1, true) ~= nil
    print(string.format("roster summary: tree read %s/%s, card %s", tostring(newShape and newShape.n), tostring(oldShape and oldShape.n), tostring(head)))
    if not ok then errors = errors + 1 end
end
-- Officers > Class recruitment (Kawa 2026-12-21): click specs, a class, Save.
do
    ns.Window.Show("officers", "classes")
    W:run(1)
    local grid
    for _, f in ipairs(tia.frames) do
        if f.recruitGrid and f.head and f.head._text == "CLASS RECRUITMENT" then grid = f end
    end
    local saved = 0
    if grid then
        click(grid.tiles[1].trees[3])                 -- Warrior Protection
        click(grid.tiles[5])                          -- Priest: its 3 specs
        click(grid.tiles[5].trees[3])                 -- then Shadow locked again
        local before = not (ns.Recruitment.Open()).WARRIOR3          -- clicks alone save nothing
        for _, f in ipairs(tia.frames) do
            if rawget(f, "_parent") == grid and type(f.label) == "table" and f.label._text == "Save" then click(f) end
        end
        W:run(1)
        local set = ns.Recruitment.Open()
        for _ in pairs(set) do saved = saved + 1 end
        saved = before and set.WARRIOR3 and set.PRIEST1 and set.PRIEST2 and not set.PRIEST3 and saved or -saved
    end
    local shown = grid and grid.tiles[1].trees[3].open and not grid.tiles[1].trees[1].open
    print(string.format("class recruitment: officer grid %s, saved only on Save, %d open, ticks shown %s",
        tostring(grid ~= nil), saved, tostring(shown)))
    if not (grid and saved == 3 and shown) then errors = errors + 1 end
end
-- Discord links (Kawa 2026-12-17): officers save them, every page shows both in the header (D160).
do
    ns.Window.Show("officers", "tools")
    W:run(1)
    local okSet = ns.Rules.SetDiscord("discord.gg/owls", "discord.gg/owlfriends")
    ns.Window.Show("encyclopedia", "macros")
    W:run(1)
    local n = 0
    for _, f in ipairs(tia.frames) do
        if (f.url == "https://discord.gg/owls" or f.url == "https://discord.gg/owlfriends") and f._shown then n = n + 1 end
    end
    local shown = n == 2
    print("discord links in the header: " .. tostring(okSet) .. " " .. tostring(shown))
    if not (okSet and shown) then errors = errors + 1 end
    ns.Rules.SetDiscord("", "")
end
-- Calendar icons (Kawa 2026-12-18): a click on an event's icon opens that event; its list row glows.
do
    ns.Window.Show("guild", "calendar")
    local icon
    for _, f in ipairs(tia.frames) do
        if f.tex and f.ev and f.ev.key and f._shown and not icon then icon = f end
    end
    if icon then click(icon) end
    local sel = ns._CalendarPicked()
    local glow = 0
    for _, f in ipairs(tia.frames) do if f.glow and f.glow._shown and f.box and f.box._shown then glow = glow + 1 end end
    print(string.format("calendar icon click opens that event: %s, glowing rows: %d", tostring(icon ~= nil and sel == icon.ev.key), glow))
    if not (icon and sel == icon.ev.key and glow == 1) then errors = errors + 1 end
end
-- Out-of-date window (Kawa 2026-12-17).
do
    ns.Window.ShowOutdated("9.9.0")
    local f = env.AngryOwlNestOutdated
    local ok = f ~= nil and f._shown and tostring(f.body and f.body._text):find("9.9.0", 1, true) ~= nil
    print("out-of-date window: " .. tostring(ok))
    if not ok then errors = errors + 1 end
    if f then f:Hide() end
end
-- Edit an event: the form opens filled; Save keeps the day and changes the title.
do
    local now = ns.Util.Now()
    local key = ns.Events.Post({ kind = "raid", title = "Edit me", at = now + 2 * 86400, max = 40, instance = "OnyxiasLairNew" })
    W:run(2)
    ns.Window.Show("guild", "calendar", { event = key })
    clickAll("Edit event")
    local titleBox
    for _, f in ipairs(tia.frames) do if f._kind == "EditBox" and f._text == "Edit me" then titleBox = f end end
    if titleBox then titleBox._text = "Edited" end
    clickAll("Save")
    W:run(2)
    local ev = ns.Events.Get(key)
    local sameDay = ev and ns.Util.DayStart(ev.at) == ns.Util.DayStart(now + 2 * 86400)
    print(string.format("edit event: form filled %s, title %s, same day %s", tostring(titleBox ~= nil), tostring(ev and ev.title), tostring(sameDay)))
    if not (titleBox and ev and ev.title == "Edited" and sameDay) then errors = errors + 1 end
    ns.Events.Cancel(key)
    W:run(30)
end
-- Nickname (Kawa 2026-12-14): set on My characters, carried by the player, shared with the guild.
do
    ns.Characters.SetNick("  Kawa the Owl  ")
    W:run(30)
    local me = ns.Players.OfChar(ns.Transport.MyKey())
    local seen = bob.ns.Players.OfChar("tia fil")
    print(string.format("nickname: mine %s, Bob sees %s", tostring(me and me.nick), tostring(seen and seen.nick)))
    if not (me and me.nick == "Kawa the Owl" and seen and seen.nick == "Kawa the Owl") then errors = errors + 1 end
    ns.Window.Show("character", "mine")
end
-- My agenda: the To do cards (may be none) and MY EVENTS (events I said yes/maybe to).
do
    local cards = ns.NewsView.ForYou()
    for _, c in ipairs(cards) do
        if c[2] == "FILL IN YOUR WEEK" or c[2] == "NEXT EVENT" then errors = errors + 1 end
    end
    local mine, ok = ns.NewsView.MyEvents(8), true
    for i, ev in ipairs(mine) do
        if not (ev.myAnswer == "yes" or ev.myAnswer == "maybe") or (i > 1 and mine[i - 1].at > ev.at) then ok = false end
    end
    ns.Window.Show("character", "hub")
    W:run(1)
    print(string.format("my hub: to do cards %d, my events %d, sorted/mine %s", #cards, #mine, tostring(ok)))
    if not ok then errors = errors + 1 end
end
-- Soft reserves (Kawa 2026-12-14): a click on the picked MS takes it back; other
-- instances show no reserve buttons; a gentle card on leaving; the lock.
do
    local now = ns.Util.Now()
    local key = ns.Events.Post({ kind = "raid", title = "Ony SR", at = now + 86400, max = 40, instance = "OnyxiasLairNew", reserves = 1 })
    W:run(5)
    ns.Window.Show("raid", "loot", { event = key })
    local function rowFor(id)
        for _, f in ipairs(tia.frames) do
            if type(f.item) == "table" and f.item.id and (id == nil or f.item.id == id) and f.ms and f._shown then return f end
        end
    end
    local row = rowFor()
    local id = row.item.id
    local function save()
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and type(f.label) == "table" and (f.label._text == "Save my reserves" or f.restLabel == "Save my reserves") and f._shown then click(f) end
        end
    end
    click(row.ms)
    local unsaved = #ns.Reserves.Mine(key) == 0      -- a pick alone is not saved (Kawa 2026-12-17)
    save()
    local a = #ns.Reserves.Mine(key)
    if not unsaved then a = -1 end
    click(rowFor(id).ms)
    save()
    local b = #ns.Reserves.Mine(key)
    click(rowFor(id).os)
    save()
    local c = ns.Reserves.MineOs(key)[id] == true
    -- leaving with nothing reserved: one card; then with all reserved: none
    click(rowFor(id).os)
    save()
    local toasts = 0
    local show = ns.Toast.Show
    ns.Toast.Show = function() toasts = toasts + 1 end
    ns.Window.Show("guild", "news")
    ns.Window.Show("raid", "loot", { event = key })
    -- the lock: the organiser locks, nobody changes, unlock reopens
    local locked = ns.Reserves.SetLock(key, true) and ns.Reserves.Locked(ns.Events.Get(key))
    local refused = ns.Reserves.SetSpec(key, id, "ms") == false
    W:run(10)
    local bobSees = bob.ns.Reserves.Locked(bob.ns.Events.Get(key))
    ns.Reserves.SetLock(key, false)
    local reopened = ns.Reserves.SetSpec(key, id, "ms") == true
    ns.Window.Show("guild", "news")
    ns.Toast.Show = show
    print(string.format("soft reserve: MS %d, MS again %d, OS %s, leave card %d, locked %s refused %s Bob sees %s, reopened %s",
        a, b, tostring(c), toasts, tostring(locked), tostring(refused), tostring(bobSees), tostring(reopened)))
    if not (a == 1 and b == 0 and c and toasts == 1 and locked and refused and bobSees and reopened) then errors = errors + 1 end
    ns.Events.Cancel(key)
    -- the first boss pull locks the running event
    local k2 = ns.Events.Post({ kind = "raid", title = "Ony now", at = now + 60, max = 40, instance = "OnyxiasLairNew", reserves = 1 })
    W:run(2)
    ns.Reserves._OnPull()
    local pulled = ns.Reserves.Locked(ns.Events.Get(k2))
    print("soft reserve: boss pull locks " .. tostring(pulled))
    if not pulled then errors = errors + 1 end
    ns.Events.Cancel(k2)
end
-- My loot & reserves (D142): Coming events by raid then date, picks kept while looking at another
-- event, no reserve button in Loot tables, a table picked for an event without one.
do
    local now = ns.Util.Now()
    local function post(o) o.kind, o.max = o.kind or "raid", 40; return ns.Events.Post(o) end
    local late = post({ title = "Ony late", at = now + 3 * 86400, instance = "OnyxiasLairNew", reserves = 2 })
    local soon = post({ title = "Ony soon", at = now + 86400, instance = "OnyxiasLairNew", reserves = 2, weekly = true })
    local bare = post({ title = "Mystery night", at = now + 2 * 86400 })
    W:run(5)
    local function buttons(text)
        local n, last = 0, nil
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and f._shown and type(f.label) == "table" and f.label._text == text then n, last = n + 1, f end
        end
        return n, last
    end
    local function press(text) local _, b = buttons(text); if b then click(b) end return b ~= nil end
    local rows, group, sorted, ony, last = ns.LootList.EventRows(), nil, true, {}, nil
    for _, r in ipairs(rows) do
        if r.header then group, last = r.text, nil
        else
            if last and last > r.when then sorted = false end
            last = r.when
            if r.ev.key == late or r.ev.key == soon then ony[#ony + 1] = r end
            if r.ev.key == bare and group ~= "Other events" then sorted = false end
        end
    end
    local order = #ony == 3 and ony[1].ev.key == soon and ony[2].ev.key == late and ony[3].at ~= nil
    ns.Window.Show("character", "loot", { event = soon })
    local function item()
        for _, f in ipairs(tia.frames) do if type(f.item) == "table" and f.item.id and f.ms and f._shown and f.ms._shown then return f end end
    end
    local function open(key, at)
        for _, f in ipairs(tia.frames) do
            if f._shown and type(f.item) == "table" and f.item.ev and f.item.ev.key == key and f.item.at == at then click(f.btn) return true end
        end
    end
    local id = item().item.id
    click(item().ms)
    local went = open(late, nil)
    local clean = select(2, buttons("Save my reserves")).disabled
    local back = open(soon, nil)
    local kept = not select(2, buttons("Save my reserves")).disabled
    press("Loot tables")
    local browse = item() == nil
    press("Coming events")
    press("Save my reserves")
    local mine = ns.Reserves.Mine(soon)
    -- An event without its raid: the officer picks the loot table.
    ns.Window.Show("character", "loot", { event = bare })
    local asked = press("Pick the loot table")
    for _, f in ipairs(tia.frames) do if f._shown and type(f.item) == "table" and f.item.k == "OnyxiasLairNew" and f.btn then click(f.btn) end end
    local before = ns.Events.Get(bare).instance
    press("Save loot rules")
    local after = ns.Events.Get(bare).instance
    ns.Window.Show("guild", "news")
    local ok = sorted and order and went and clean and back and kept and mine[1] == id and #mine == 1 and asked and before == nil and after == "OnyxiasLairNew"
    print(string.format("my loot: by raid then date %s, weekly twice %s, picks kept %s, saved %s, tables read only %s, table picked %s: %s",
        tostring(sorted), tostring(order), tostring(clean and kept), tostring(mine[1] == id), tostring(browse), tostring(after), tostring(ok)))
    if not ok or not browse then errors = errors + 1 end
    for _, k in ipairs({ late, soon, bare }) do ns.Events.Cancel(k) end
    W:run(30)
end
-- Hard reserves (Kawa 2026-12-19): an officer picks HR on a member's raid, nothing
-- goes out before "Save loot rules"; then everyone sees it.
do
    local now = ns.Util.Now()
    local key = bob.ns.Events.Post({ kind = "raid", title = "Ony HR", at = now + 86400, max = 40, instance = "OnyxiasLairNew", reserves = 1 })
    W:run(10)
    ns.Window.Show("raid", "loot", { event = key, side = "rules" })
    local row
    for _, f in ipairs(tia.frames) do
        if not row and type(f.item) == "table" and f.item.id and f.hr and f.hr._shown then row = f end
    end
    local id = row and row.item.id
    if row then click(row.hr) end
    local unsaved = id ~= nil and not ns.Reserves.IsHard(ns.Events.Get(key), id)
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and (f.label._text == "Save loot rules" or f.restLabel == "Save loot rules") and f._shown then click(f) end
    end
    W:run(60)
    local saved = id ~= nil and ns.Reserves.IsHard(ns.Events.Get(key), id)
    local bobSees = id ~= nil and bob.ns.Reserves.IsHard(bob.ns.Events.Get(key), id)
    ns.Window.Show("guild", "news")
    print(string.format("officer HR on a member's raid: button %s, unsaved before Save %s, saved %s, organiser sees %s",
        tostring(row ~= nil), tostring(unsaved), tostring(saved), tostring(bobSees)))
    if not (row and unsaved and saved and bobSees) then errors = errors + 1 end
    bob.ns.Events.Cancel(key)
end
-- Master loot: no roll when the chat message does not go out.
do
    local saved = env.SendChatMessage
    env.SendChatMessage = function() error("refused") end
    local d = { id = 1, link = "[Thing]", state = "drop" }
    local can = ns.MasterLoot.CanRun
    ns.MasterLoot.CanRun = function() return true end
    local gc = env.IsInGroup
    env.IsInGroup = function() return true end
    local ok = ns.MasterLoot.StartRoll(d, "ms")
    env.SendChatMessage = function() end
    local d2 = { id = 2, link = "[Other]", state = "drop" }
    local ok2 = ns.MasterLoot.StartRoll(d2, "ms")
    if not (ok2 and d2.state == "rolling") then print("master loot: a working chat should start the roll"); errors = errors + 1 end
    d2.token = nil
    ns.MasterLoot.CanRun = can
    env.IsInGroup = gc
    env.SendChatMessage = saved
    print(string.format("master loot: roll refused when chat fails %s (state %s)", tostring(not ok), tostring(d.state)))
    if ok or d.state == "rolling" then errors = errors + 1 end
end
-- Guild > Friends of the guild (D134): one line per friend, a click unfolds the alts.
do
    local G, set = ns.Guests, ns.Store.Settings()
    G.Keep("rina vale", "Rina Vale", {}, "PRIEST", { lv = 60, ac = "abcdefgh", gg = "Night Watch" })
    G.Keep("tom vale", "Tom Vale", {}, "MAGE", { lv = 60, ac = "abcdefgh" })
    for i = 1, 10 do G.Keep("bank" .. i .. " vale", "Bank" .. i .. " Vale", {}, "WARRIOR", { lv = i, ac = "abcdefgh" }) end
    G.Keep("zed solo", "Zed Solo", {}, "ROGUE", { lv = 12, ac = "zzzzzzzz" })
    ns.Window.Show("guild", "friends")
    W:run(1)
    local function rows()
        local n, main = 0, nil
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and f._shown ~= false and type(f.item) == "table" and f.item.g and f.item.f then
                n = n + 1
                if f.item.main and f.item.f.key == "rina vale" then main = f end
            end
        end
        return n, main
    end
    local folded, main = rows()
    local others = main and main.others._text or ""
    if main then click(main) end
    local items = main and main:GetParent().items or {}
    local unfolded = #items
    clickTick("Level 60 only")
    local only = #(main and main:GetParent().items or {})
    clickTick("Level 60 only")
    if main then click(main) end
    local ok = folded == 2 and others:find("Tom Vale", 1, true) and others:find("10 other characters", 1, true)
        and not others:find("Bank", 1, true) and unfolded == 13 and only == 12 and set.friendsTop == false
    print(string.format("friends list: %d lines folded, %d unfolded, %d with Level 60 only: %s", folded, unfolded, only, tostring(ok ~= nil and ok)))
    if not ok then errors = errors + 1 end
end

-- Friend of the guild panel (/nest friend): built, an event picked and answered.
local gs = ns.Guests.State()
gs.guild, gs.at = "Other Guild", ns.Util.Now()
gs.events = { { k = "ana costa#1", kd = "raid", t = "Onyxia", at = ns.Util.Now() + 3600, max = 40, y = 3, m = 1,
    p = { { n = "Ana Costa", c = "WARRIOR", r = "tank" }, { n = "Gus Pug", r = "heal", f = true },
        { n = "Bob Doe", c = "MAGE", m = true } } } }
-- Friends' rules (D67) cover the panel until accepted.
gs.fc = { u = 5, t = "Be nice." }
gs.fsign = {}
-- Seen as a friend of the guild (0.29.0: the guild window with the friend menus only).
local savedGuestOnly = ns.Window.GuestOnly
ns.Window.GuestOnly = function() return true end
env.SlashCmdList.ANGRYOWLNEST("friend")
W:run(1)
local blocked = ns.Guests.Answer("ana costa#1", "yes") == false
clickAll("I have read and accept these rules")
local rulesOk = blocked and not ns.Guests.MustSign()
print("friend panel: rules first, accepted by the button: " .. tostring(rulesOk))
if not rulesOk then errors = errors + 1 end
for _, f in ipairs(tia.frames) do
    if type(f.item) == "table" and f.item.k == "ana costa#1" then click(f) end
end
for _, f in ipairs(tia.frames) do
    if f._kind == "Button" and type(f.label) == "table" and f.label._text == "Healer" then click(f) end
end
-- A pick alone is not saved (Kawa 2026-12-17): Save my answer sends it.
local pickNotSaved = ns.Guests.MyAnswer("ana costa#1") == nil
print("friend panel: pick alone not saved: " .. tostring(pickNotSaved))
if not pickNotSaved then errors = errors + 1 end
for _, f in ipairs(tia.frames) do
    if f._kind == "Button" and type(f.label) == "table" and f.label._text == "Save my answer" and f._shown ~= false then click(f) end
end
local ga = ns.Guests.MyAnswer("ana costa#1")

local listed = 0
for _, f in ipairs(tia.frames) do
    for _, x in ipairs(gs.events[1].p) do if f.item == x then listed = listed + 1 end end
end
print("friend panel: sign-up list rows shown: " .. listed)
local onRules = true
do
    local friendMenus = {}
    for _, def in ipairs(ns.Window.Pages("guild")) do if ns.Window.PageVisible(def) then friendMenus[#friendMenus + 1] = def.key end end
    print("friend window: guild pages visible to a friend: " .. #friendMenus .. ", page on screen " .. tostring(ns.Window.Current()))
    if #friendMenus > 0 then errors = errors + 1 end
end
local guestOk = onRules and env.AngryOwlNestWindow ~= nil and ga ~= nil and ga.s == "yes" and ga.r == "heal" and listed == 3
print("friend panel: built and answered: " .. tostring(guestOk))
if not guestOk then errors = errors + 1 end
-- Connection: "This is my main character" waits for the Save button (D134).
do
    ns.GuestView._Page("connect")
    W:run(1)
    local before = ns.Guests.MyMain()
    clickTick("This is my main character")
    local waits = ns.Guests.MyMain() == before
    clickAll("Save my specs")
    local ok = waits and ns.Guests.MyMain() == ns.Transport.MyKey()
    print("friend panel: my main character, on Save only: " .. tostring(ok))
    if not ok then errors = errors + 1 end
    ns.Characters.SetMain(nil)
end
-- Friend panel, new pages (0.27.0): post an event, apply.
do
    gs.contacts = { "Ana-Costa" }
    local G = ns.Guests
    local savedRefresh, savedIn = G.Refresh, ns.Guild.InGuild
    G.Refresh = function() return true end
    ns.Guild.InGuild = function() return false end        -- as a friend outside the guild
    ns.GuestView._Page("post")
    W:run(1)
    ns.GuestView._Title("Strat run")
    clickAll("Post")
    local posted = #G.MyEvents()
    ns.GuestView._Page("recruit")
    W:run(1)
    G.Apply("I heal on my priest every evening and love your raids.")
    ns.GuestView._Page("recruit")
    -- The specs the guild recruits, as the guild sent them (gev rc).
    gs.rc = { u = 1, o = { "MAGE2", "DRUID3" } }
    ns.GuestView._Page("recruit")
    W:run(1)
    local fgrid
    for _, f in ipairs(tia.frames) do
        if f.recruitGrid and f.head and f.head._text == "CLASSES WE RECRUIT" then fgrid = f end
    end
    local fOk = fgrid and fgrid.tiles[7].trees[2].open and fgrid.tiles[9].trees[3].open and not fgrid.tiles[1].trees[1].open
    print("friend panel: classes we recruit shown " .. tostring(fOk))
    if not fOk then errors = errors + 1 end
    ns.GuestView._Page("rules")
    ns.GuestView._Page("events")
    ns.GuestView._Page("connect")
    W:run(1)
    -- A friend reads every Encyclopedia page, like members; Guild and My hub stay closed.
    for _, def in ipairs(ns.Window.Pages("encyclopedia")) do
        if not def.soon and not def.parked then ns.Window.Show("encyclopedia", def.key); W:run(1) end
    end
    ns.Window.Show("guild", "calendar")
    print("friend window: Guild > Calendar for a friend opens " .. tostring(ns.Window.Current()))
    if not tostring(ns.Window.Current()):find("^friend/") then errors = errors + 1 end
    G.Refresh, ns.Guild.InGuild = savedRefresh, savedIn
    ns.Window.GuestOnly = savedGuestOnly
    local text = G.MyApplication()
    local ok = posted == 1 and text ~= nil
    print(string.format("friend panel: post page posted %d event, application kept %s", posted, tostring(text ~= nil)))
    if not ok then errors = errors + 1 end
end
-- Encyclopedia > Pets > Warlock demons: the Imp card shows how to get it, its skills as spell
-- links and the Grimoires as item links.
do
    ns.Window.Show("encyclopedia", "pets")
    W:run(1)
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and f.label._text == "Demons" then click(f) end
    end
    W:run(1)
    local body
    local seen = 0
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and f.label._text == "Demons" then seen = seen + 1 end
        for _, fs in ipairs(rawget(f, "_strings") or {}) do
            local t = rawget(fs, "_text")
            if type(t) == "string" and t:find("HOW TO GET IT", 1, true) and t:find("Grimoire", 1, true) then body = t end
        end
    end
    if seen == 0 then print("pets: no Demons button") end
    local ok = body ~= nil and body:find("Hquest:1485", 1, true) ~= nil and body:find("Hspell:3110", 1, true) ~= nil
        and body:find("Hitem:16302", 1, true) ~= nil and body:find("comes with the demon", 1, true) ~= nil
    print("pets: warlock demon card with quest, spell and grimoire links: " .. tostring(ok))
    if not ok or os.getenv("SHOW") then print(body) end
    if not ok then errors = errors + 1 end
end
-- Encyclopedia > Disenchanting: green weapons, item level 36-40 -> chance bars and
-- material links; every mode opens; Good to know names the Forever spell.
do
    ns.Window.Show("encyclopedia", "disenchant")
    W:run(1)
    local function bodyWith(word)
        for _, f in ipairs(tia.frames) do
            for _, fs in ipairs(rawget(f, "_strings") or {}) do
                local t = rawget(fs, "_text")
                if type(t) == "string" and t:find(word, 1, true) then return t end
            end
        end
    end
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and f.key == "weapon" then click(f) end
    end
    W:run(1)
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and f.key == 36 and f:IsShown() then click(f) end
    end
    W:run(1)
    local body = bodyWith("WHAT YOU GET")
    local ok = body ~= nil and body:find("Hitem:11135", 1, true) ~= nil and body:find("WHITE8X8", 1, true) ~= nil
        and body:find("75%", 1, true) ~= nil and body:find("EVERY LEVEL", 1, true) ~= nil
    for _, key in ipairs({ "armor", "blue", "purple", "rules" }) do
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and f.key == key then click(f) end
        end
        W:run(1)
        if key == "purple" then           -- one crystal at 61, "not confirmed" above (D165)
            local function bracket(lo)
                for _, f in ipairs(tia.frames) do
                    if f._kind == "Button" and f.key == lo and f:IsShown() then click(f) end
                end
                W:run(1)
                return bodyWith("WHAT YOU GET") or ""
            end
            local one, more = bracket(61), bracket(62)
            ok = ok and one:find("50 Ironfeather Leggings", 1, true) ~= nil and more:find("10-20", 1, true) ~= nil
                and more:find("Not confirmed on Forever", 1, true) ~= nil
            if os.getenv("SHOW") then print(one); print(more) end
        end
    end
    local rules = bodyWith("WHAT DECIDES THE RESULT")
    ok = ok and rules ~= nil and rules:find("Hspell:13262", 1, true) ~= nil and rules:find("Hitem:279985", 1, true) ~= nil
    print("disenchanting: weapon card with bars and links, rules card: " .. tostring(ok))
    if not ok or os.getenv("SHOW") then print(body); print(rules) end
    if not ok then errors = errors + 1 end
end
-- Encyclopedia > Camping (Kawa 2026-12-17): Alchemy shows 3 tier cards (object, buff, blueprint, boss and
-- drop chance as links); Cooking shows the 3 campfires (3/5/10 objects) then Cookie's Feast and Iron Oven.
do
    ns.Window.Show("encyclopedia", "camping")
    W:run(1)
    local function cardTexts()
        local all = {}
        for _, f in ipairs(tia.frames) do
            for _, fs in ipairs(rawget(f, "_strings") or {}) do
                local t = rawget(fs, "_text")
                if type(t) == "string" and f:IsShown() then all[#all + 1] = t end
            end
        end
        return table.concat(all, "\n")
    end
    local function pick(key)
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and f.key == key and f:IsShown() then click(f) end
        end
        W:run(1)
    end
    local rules = cardTexts()
    pick(171)
    local alch = cardTexts()
    pick(185)
    local cook = cardTexts()
    local ok = rules:find("HOW IT WORKS", 1, true) ~= nil
        and alch:find("Hitem:279956", 1, true) ~= nil and alch:find("Hitem:273085", 1, true) ~= nil
        and alch:find("Hitem:273112", 1, true) ~= nil and alch:find("Ras Frostwhisper", 1, true) ~= nil
        and alch:find("3.2%", 1, true) ~= nil and alch:find("TIER 3: ALCHEMY LABORATORY", 1, true) ~= nil
        and cook:find("Hitem:279974", 1, true) ~= nil and cook:find("10 camp objects", 1, true) ~= nil
        and cook:find("Hitem:273101", 1, true) ~= nil and cook:find("Hitem:279982", 1, true) ~= nil
    -- Every profession has 3 tiers with an object; tiers 2-3 have a blueprint and a boss.
    for _, p in ipairs(ns.CampingData.profs) do
        if #p.tiers ~= 3 then ok = false end
        for n, t in ipairs(p.tiers) do
            if not t.campfire and not (t.item and t.mats and #t.mats > 0) then ok = false end
            if n > 1 and not (t.bp and t.drops and #t.drops > 0 and t.does) then ok = false end
        end
    end
    print("camping: rules, alchemy tiers with blueprints and drops, cooking campfires: " .. tostring(ok))
    if not ok or os.getenv("SHOW") then print(alch); print(cook) end
    if not ok then errors = errors + 1 end
end
-- Encyclopedia > Elemental invasions (Kawa 2026-12-24): the rules say which numbers are Classic data; each
-- zone shows its boss, his loot and the materials as item links, the chances labelled Classic.
do
    ns.Window.Show("encyclopedia", "invasions")
    W:run(1)
    local function cardTexts()
        local all = {}
        for _, f in ipairs(tia.frames) do
            for _, fs in ipairs(rawget(f, "_strings") or {}) do
                local t = rawget(fs, "_text")
                if type(t) == "string" and f:IsShown() then all[#all + 1] = t end
            end
        end
        return table.concat(all, "\n")
    end
    local body = cardTexts()
    local ok = body:find("ABOUT THE NUMBERS", 1, true) ~= nil and body:find("Hitem:19268", 1, true) ~= nil
    for _, z in ipairs(ns.InvasionData.zones) do
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and f.key == z.key and f:IsShown() then click(f) end
        end
        W:run(1)
        body = cardTexts()
        if not body:find(z.boss:upper(), 1, true) or not body:find("BOSS LOOT (CLASSIC CHANCES)", 1, true)
            or (body:find("not yet seen in this zone", 1, true) == nil) ~= (z.key == "winterspring") then ok = false end
        for _, list in ipairs({ z.loot, z.mats }) do
            for _, it in ipairs(list) do
                if not body:find("Hitem:" .. it[1], 1, true) then ok = false end
            end
        end
    end
    print("elemental invasions: rules, 4 zones with boss, loot and materials: " .. tostring(ok))
    if not ok or os.getenv("SHOW") then print(body) end
    if not ok then errors = errors + 1 end
end
-- Encyclopedia > Game mechanics (Kawa 2026-12-23): every subject and every class draws its cards; the
-- resistance numbers follow the Forever formula; no broken text.
do
    ns.Window.Show("encyclopedia", "mechanics")
    W:run(1)
    local mp = ns.MechanicsPage
    local function cardTexts()
        local all = {}
        for _, f in ipairs(tia.frames) do
            for _, fs in ipairs(rawget(f, "_strings") or {}) do
                local t = rawget(fs, "_text")
                if type(t) == "string" and f:IsShown() then all[#all + 1] = t end
            end
        end
        return table.concat(all, "\n")
    end
    local function pick(key)
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and f.key == key and f:IsShown() then click(f) end
        end
        W:run(1)
        return cardTexts()
    end
    local ok = true
    local function want(key, ...)
        local text = pick(key)
        for _, s in ipairs({ ... }) do
            if not text:find(s, 1, true) then print("game mechanics " .. key .. ": missing " .. s); ok = false end
        end
        if text:find("nil", 1, true) then print("game mechanics " .. key .. ": nil in the text"); ok = false end
    end
    want("stats", "STRENGTH", "STAMINA")
    for _, c in ipairs(ns.Encyclopedia.CLASSES) do want(c, "AGILITY", "FOR EVERYONE") end
    want("ROGUE", "14.5", "old Classic data")
    want("armor", "17,265", "DAMAGE STOPPED BY ARMOR")
    want("resist", "998", "straight line", "HOW SURE IS THIS", "NOT A STRAIGHT LINE")
    want("hit", "17%", "GLANCING")
    want("defense", "440", "102.4%", "CRUSHING")
    want("pierce", "SPELL PIERCING", "5.7%")
    want("crit", "200%", "2.73")
    want("mana", "5 SECOND RULE")
    for key in pairs(mp.SHOW) do want(key) end
    print("game mechanics: 8 subjects, 9 classes: " .. tostring(ok))
    if not ok then errors = errors + 1 end
end
-- Encyclopedia > Reputation (Kawa 2026-12-18): the general rule card first, then a faction (Timbermaw)
-- shows its kill limit and its turn-ins. Every faction has at least one card with a title and a text.
do
    ns.Window.Show("encyclopedia", "reputation")
    W:run(1)
    local function cardTexts()
        local all = {}
        for _, f in ipairs(tia.frames) do
            for _, fs in ipairs(rawget(f, "_strings") or {}) do
                local t = rawget(fs, "_text")
                if type(t) == "string" and f:IsShown() then all[#all + 1] = t end
            end
        end
        return table.concat(all, "\n")
    end
    local rules = cardTexts()
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and f.key == "timbermaw" and f:IsShown() then click(f) end
    end
    W:run(1)
    local tm = cardTexts()
    local ok = rules:find("THE GENERAL RULE", 1, true) ~= nil and rules:find("HOW TO SAVE TIME", 1, true) ~= nil
        and tm:find("until Revered", 1, true) ~= nil and tm:find("Winterfall Spirit Beads", 1, true) ~= nil
    for _, f in ipairs(ns.ReputationData.factions) do
        if not (f.key and f.name and f.icon and f.cards and #f.cards > 0) then ok = false end
        for _, c in ipairs(f.cards or {}) do if not (c[1] and c[2] and #c[2] > 0) then ok = false end end
    end
    print("reputation: general rule, Timbermaw kill limit and turn-ins: " .. tostring(ok))
    if not ok or os.getenv("SHOW") then print(rules); print(tm) end
    if not ok then errors = errors + 1 end
end
-- Encyclopedia > Quest bags (Kawa 2026-12-15): the Thawpelt Sack card shows its slots, both factions'
-- turn-in quests as links, and the free bags that are no quest. Useful items = work in progress card.
do
    ns.Window.Show("encyclopedia", "bags")
    W:run(1)
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and f.key == "thawpelt" then click(f) end
    end
    W:run(1)
    local body
    for _, f in ipairs(tia.frames) do
        for _, fs in ipairs(rawget(f, "_strings") or {}) do
            local t = rawget(fs, "_text")
            if type(t) == "string" and t:find("Hquest:2440", 1, true) and t:find("FREE BAGS", 1, true) then body = t end
        end
    end
    local ok = body ~= nil and body:find("Hquest:2439", 1, true) ~= nil and body:find("14 slots", 1, true) ~= nil
        and body:find("Hitem:262801", 1, true) ~= nil
    for _, b in ipairs(ns.QuestBagData) do
        if b.slots < 12 then ok = false end
        for _, st in ipairs(b.steps) do if st.text:find("{[qis]:%d+:[^}]*$") then ok = false end end
    end
    ns.Window.Show("encyclopedia", "useful")
    W:run(1)
    local wip = false
    for _, f in ipairs(tia.frames) do
        for _, fs in ipairs(rawget(f, "_strings") or {}) do
            if rawget(fs, "_text") == "WORK IN PROGRESS" then wip = true end
        end
    end
    ok = ok and wip
    print("quest bags: thawpelt card with both factions' quests, extras; useful items work in progress: " .. tostring(ok))
    if not ok or os.getenv("SHOW") then print(body) end
    if not ok then errors = errors + 1 end
end
-- Encyclopedia > Tier 0.5 sets (Kawa 2026-12-24): opens on the player's class; every class and faction
-- gives full texts (no <word> left, no broken link), and the class steps differ.
do
    ns.Tier05Page.class = nil        -- an earlier test clicked class buttons on every page
    ns.Window.Show("encyclopedia", "tier05")
    W:run(1)
    local function cards()
        local all = {}
        for _, f in ipairs(tia.frames) do
            for _, fs in ipairs(rawget(f, "_strings") or {}) do
                local t = rawget(fs, "_text")
                if type(t) == "string" and f:IsShown() then all[#all + 1] = t end
            end
        end
        return table.concat(all, "\n")
    end
    local T, D = ns.Tier05Page, ns.Tier05Data
    local _, mine = env.UnitClass("player")
    local ok = T.class == mine
    for _, f in ipairs(tia.frames) do if f._kind == "Button" and f.key == "PALADIN" and f:IsShown() then click(f) end end
    W:run(1)
    local body = cards()
    ok = ok and T.class == "PALADIN" and body:find("SOULFORGE ARMOR", 1, true) ~= nil and body:find("Hquest:97411", 1, true) ~= nil
        and body:find("Hitem:279415", 1, true) ~= nil and body:find("Hquest:8989", 1, true) ~= nil and body:find("from Mokvar", 1, true) ~= nil
        and body:find("PART 4: HELM AND CHEST", 1, true) ~= nil and body:find("Hitem:226985", 1, true) ~= nil
    local n = 0
    for class, c in pairs(D.classes) do
        n = n + 1
        if #c.pieces ~= 8 or #c.bonus ~= 5 or c.first.boss == c.second.boss then ok = false; print("tier 0.5 data: " .. class) end
        for _, v in ipairs(c.versions) do if #v[3] ~= 8 then ok = false end end
        for _, faction in ipairs({ "Horde", "Alliance" }) do
            local words = T.Words(class, faction)
            local texts = { T.GetText(class), T.PrepareText(words), T.PiecesText(class) }
            for _, st in ipairs(D.stages) do texts[#texts + 1] = T.StageText(st, words) end
            local out = ns.Widgets.LinkText(table.concat(texts, "\n"))
            if out:find("<[%w_]+>") or out:find("[{}]") then ok = false; print("tier 0.5 text: " .. class .. " " .. faction) end
        end
    end
    -- Where the Tier 0 pieces drop agrees with the loot tables (Data/Loot.lua).
    local drops = {}
    for _, inst in ipairs(ns.LootData.instances) do
        for _, b in ipairs(inst.b) do
            for _, id in ipairs(b.i) do drops[id] = drops[id] or {}; table.insert(drops[id], { b.n, inst.n, b.t }) end
        end
    end
    for class, c in pairs(D.classes) do
        for _, p in ipairs(c.pieces) do
            for _, d in ipairs(drops[p[1]] or { { "nowhere", "?" } }) do
                local place = d[2]:gsub("^%a+ (Blackrock Spire)$", "%1")
                if not p[3]:find(place, 1, true) or not p[3]:find(d[3] and "trash" or d[1], 1, true) then
                    ok = false
                    print("tier 0 drop differs from the loot tables: " .. class .. " " .. p[2] .. ": " .. d[1] .. ", " .. d[2])
                end
            end
        end
    end
    ok = ok and n == 9 and not ns.Widgets.LinkText(table.concat(D.tips)):find("[{}]")
    print("tier 0.5 sets: 9 classes, both factions, class steps filled in: " .. tostring(ok))
    if not ok or os.getenv("SHOW") then print(body) end
    if not ok then errors = errors + 1 end
end
-- Encyclopedia > Class quests: the Charger card shows both factions' steps (Forsaken Charger
-- included), the materials as item links, and the reward as a spell link.
do
    ns.Window.Show("encyclopedia", "classquests")
    W:run(1)
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and f.key == "charger" then click(f) end
    end
    W:run(1)
    local body
    for _, f in ipairs(tia.frames) do
        for _, fs in ipairs(rawget(f, "_strings") or {}) do
            local t = rawget(fs, "_text")
            if type(t) == "string" and t:find("MATERIALS", 1, true) and t:find("Hquest:97185", 1, true) then body = t end
        end
    end
    local ok = body ~= nil and body:find("Hquest:7647", 1, true) ~= nil and body:find("Hspell:1296534", 1, true) ~= nil
        and body:find("Hitem:12360", 1, true) ~= nil
    print("class quests: charger card with both factions, mats and reward links: " .. tostring(ok))
    if not ok or os.getenv("SHOW") then print(body) end
    if not ok then errors = errors + 1 end
end
SlashCmdList = env.SlashCmdList
env.SlashCmdList.ANGRYOWLNEST("status")
W:run(2)
-- My settings > Opens at (Kawa 2026-12-16): the largest size fills the screen at the next opening.
do
    local wst = ns.Store.Settings().window
    wst.open = "max"
    env.AngryOwlNestWindow:Hide()
    ns.Window.Show("encyclopedia", "macros")
    local mw = ns.Window.ScreenSize(env.AngryOwlNestWindow:GetScale() or 1)
    local got = env.AngryOwlNestWindow:GetWidth()
    print(string.format("window opens at the largest size: %s (%d / %d)", tostring(got == mw), got or 0, mw or 0))
    if got ~= mw then errors = errors + 1 end
    wst.open = "last"
end
-- Guild farm marks (D106): bag halo, name plate stamp, mob tooltip, target toast.
do
    local ok, err = pcall(function()
        ns.Farm.AddGoal(7076, 5, "Burning Steppes")
        W:run(2)
        env.C_Container = { GetContainerItemID = function(bag, slot) return (bag == 0 and slot == 2) and 7076 or 2589 end }
        local bagFrame = stubObject("ContainerFrame1")
        rawset(bagFrame, "GetName", function() return "ContainerFrame1" end)
        rawset(bagFrame, "GetID", function() return 0 end)
        env.ContainerFrame1 = bagFrame
        local buttons = {}
        for i = 1, 3 do
            local b = stubObject("ItemButton")
            rawset(b, "_parent", bagFrame)
            rawset(b, "GetID", function() return i end)
            rawset(b, "_w", 37)
            env["ContainerFrame1Item" .. i] = b
            buttons[i] = b
        end
        ns.Bus._Dispatch("BAG_UPDATE_DELAYED")
        W:run(1)
        local marked = {}
        for i, b in ipairs(buttons) do
            for _, f in ipairs(tia.frames) do
                if rawget(f, "_parent") == b and f._shown then marked[i] = true end
            end
        end
        assert(marked[2] and not marked[1] and not marked[3], "halo only on the wanted item")
        -- Name plate: a creature that drops it.
        local plate = stubObject("NamePlate")
        env.C_NamePlate = { GetNamePlateForUnit = function() return plate end }
        env.UnitGUID = function() return "Creature-0-4170-0-17-7031-00005A1B2C" end
        ns.Bus._Dispatch("NAME_PLATE_UNIT_ADDED", "nameplate1")
        local mark
        for _, f in ipairs(tia.frames) do if rawget(f, "_parent") == plate then mark = f end end
        assert(mark and mark._shown, "stamp on the plate")
        local tex = rawget(mark, "_made") and mark._made[1] and rawget(mark._made[1], "_tex")
        assert(tex and tex:find("Mark", 1, true), "plate uses the stamp texture")
        -- Forbidden plate (instances): left alone.
        local fplate = stubObject("NamePlate")
        rawset(fplate, "IsForbidden", function() return true end)
        env.C_NamePlate.GetNamePlateForUnit = function() return fplate end
        ns.Bus._Dispatch("NAME_PLATE_UNIT_ADDED", "nameplate2")
        for _, f in ipairs(tia.frames) do assert(rawget(f, "_parent") ~= fplate, "forbidden plate touched") end
        -- Target: one toast per mob kind and session.
        local toasts = 0
        local show = ns.Toast.Show
        ns.Toast.Show = function() toasts = toasts + 1 end
        env.UnitIsDead = function() return false end
        env.UnitName = function() return "Obsidian Elemental" end
        ns.Bus._Dispatch("PLAYER_TARGET_CHANGED")
        ns.Bus._Dispatch("PLAYER_TARGET_CHANGED")
        ns.Toast.Show = show
        assert(toasts == 1, "one toast, got " .. toasts)
        -- Goal done: marks go away.
        env.C_NamePlate.GetNamePlateForUnit = function() return plate end
        local rok, rerr = ns.Farm.Record("Bob Doe", 7076, 5, "manual")
        assert(rok, "record: " .. tostring(rerr))
        W:run(5)
        assert(not mark._shown, "stamp gone once the goal is complete")
        ns.Bus._Dispatch("BAG_UPDATE_DELAYED")
        W:run(1)
        for _, f in ipairs(tia.frames) do
            if rawget(f, "_parent") == buttons[2] then assert(not f._shown, "halo gone once the goal is complete") end
        end
    end)
    print("farm marks: bag halo, plate stamp, forbidden plate skipped, one toast, cleared when done: " .. tostring(ok)
        .. (ok and "" or (" " .. tostring(err))))
    if not ok then errors = errors + 1 end
end
-- Edit the news (Kawa 2026-12-21): Edit this news fills the editor, Save the changes corrects it.
do
    local ok, err = pcall(function()
        assert(ns.News.Post("Raid", "Ony at 9"), "post")
        ns.News.MarkRead()
        ns.Window.Show("guild", "news")
        W:run(1)
        local edit = button("Edit this news")
        assert(edit, "Edit this news button")
        click(edit)
        local save = button("Save the changes")
        assert(save, "Save the changes button")
        local area
        for _, f in ipairs(tia.frames) do if f._kind == "EditBox" and f._text == "Ony at 9" then area = f end end
        assert(area, "editor filled with the post")
        area:SetText("Ony at 10")
        click(save)
        W:run(1)
        local n = ns.News.Get()
        assert(n.lines[1] == "Ony at 10" and n.edited, "corrected")
        assert(ns.News.Unread() == nil, "not unread again")
    end)
    print("news: edit and save the changes: " .. tostring(ok) .. (ok and "" or (" " .. tostring(err))))
    if not ok then errors = errors + 1 end
end
-- Guild > Market (Kawa 2026-12-21): shift-click an item into the box, Save, it is listed; Remove.
do
    local ok, err = pcall(function()
        ns.Window.Show("guild", "market")
        W:run(1)
        local box
        for _, f in ipairs(tia.frames) do
            if f._kind == "EditBox" and rawget(f, "placeholder") == "Shift-click an item from your bags here" then box = f end
        end
        assert(box, "item box")
        local save
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and type(f.label) == "table" and f.label._text == "Save" and f:GetParent() == box:GetParent() then save = f end
        end
        assert(save, "Save button")
        click(save)
        assert(#ns.Market.Mine() == 0, "empty box saves nothing")
        box:SetText("|cffffffff|Hitem:2589::::::::60|h[Linen Cloth]|h|r")
        click(save)
        W:run(1)
        assert(#ns.Market.Mine() == 1 and ns.Market.Mine()[1].item == 2589, "listed")
        assert((box:GetText() or "") == "", "box emptied after Save")
        local remove = button("Remove")
        assert(remove, "Remove button on my item")
        click(remove)
        W:run(1)
        assert(#ns.Market.Mine() == 0, "removed")
    end)
    print("market: shift-click item, Save, listed, Remove: " .. tostring(ok) .. (ok and "" or (" " .. tostring(err))))
    if not ok then errors = errors + 1 end
end
-- Kill on sight (Kawa 2026-12-21): red stamp over an enemy player on the list; reason buttons on the page.
do
    local ok, err = pcall(function()
        assert(ns.Kos.Add("Red Rogue", nil, "camp"), "add")
        W:run(1)
        local plate = stubObject("NamePlate")
        env.C_NamePlate = { GetNamePlateForUnit = function() return plate end }
        env.UnitIsPlayer = function() return true end
        env.UnitName = function() return "Red", "Rogue" end
        env.UnitGUID = function() return "Player-1-0000001" end
        ns.Bus._Dispatch("NAME_PLATE_UNIT_ADDED", "nameplate5")
        local stamp
        for _, f in ipairs(tia.frames) do
            if rawget(f, "_parent") == plate and f.tex then stamp = f end
        end
        assert(stamp and stamp._shown, "red stamp on the plate")
        env.UnitName = function() return "Nice", "Guy" end
        ns:Get("FarmMarksUI")._MarkKos("nameplate5")
        assert(not stamp._shown, "no stamp for a player not on the list")
        -- The page: pick a reason, Other shows the box.
        ns.Window.Show("guild", "kos")
        W:run(1)
        local other
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and type(f.label) == "table" and f.label._text == "Other" and f.reason == "other" then other = f end
        end
        assert(other, "Other button")
        click(other)
        assert(other.picked, "Other picked")
        ns.Kos.Withdraw("red rogue")
    end)
    print("kill on sight: red stamp on the plate, none for others, reason buttons: " .. tostring(ok)
        .. (ok and "" or (" " .. tostring(err))))
    if not ok then errors = errors + 1 end
end
-- Calendar: an event on a next-month day shown in the grid opens on a click (Kawa 2026-12-17).
do
    local now = ns.Util.Now()
    local t = os.date("*t", now)
    local nm = t.month == 12 and { t.year + 1, 1 } or { t.year, t.month + 1 }
    -- The first Monday-to-Sunday days after this month that the grid shows.
    local first = os.time({ year = nm[1], month = nm[2], day = 1, hour = 0 })
    local wday = os.date("*t", first).wday
    local key
    if wday ~= 2 then           -- the grid shows the start of next month (it ends on a Sunday)
        key = ns.Events.Post({ kind = "raid", title = "Onyxia next month", at = first + 20 * 3600 })
    end
    ns.Window.Show("guild", "calendar")
    local icon
    for _, f in ipairs(tia.frames) do if f.tex and f.ev and f.ev.key == key and f._shown then icon = f end end
    if icon then click(icon) end
    local sel = ns._CalendarPicked()
    local cell = icon and icon:GetParent()
    local cellOk = true
    if cell and cell.dayStart then
        ns._CalendarSelect(nil)
        click(cell)
        cellOk = ns._CalendarPicked() == key
    end
    print(string.format("next-month day: icon %s, icon click opens %s, day click opens %s", tostring(icon ~= nil),
        tostring(sel == key), tostring(cellOk)))
    if key and not (icon and sel == key and cellOk) then errors = errors + 1 end
end
-- Calendar: 3 icons at most per day, side by side, no overlap, "+N" (Kawa 2026-12-19).
do
    local fake = {}
    for k = 1, 4 do fake[k] = { key = "fake" .. k, kind = "dungeon", title = "Run " .. k, at = 0 } end
    local src = { on = function() return fake end, tip = function() return "" end, picked = function() return false end,
        month = { 2026, 12 } }
    local host = env.CreateFrame("Frame", nil, env.UIParent)
    local m = ns.CalendarMonth(host, function() end, src)
    m:Fill()
    local c = m.cells[10]
    local shown, xs = 0, {}
    for _, ic in ipairs(c.icons) do
        if ic._shown then
            shown = shown + 1
            local pt = rawget(ic, "_anch") and rawget(ic, "_anch")[1]
            xs[#xs + 1] = pt and pt[4] or 0
        end
    end
    local apart = true
    for k = 2, #xs do if xs[k] - xs[k - 1] < (c.icons[1]._w or 1) then apart = false end end
    local more = c.more._text
    print(string.format("calendar day with 4 events: %d icons, side by side %s, %s", shown, tostring(apart), tostring(more)))
    if not (shown == 3 and apart and more == "+1") then errors = errors + 1 end
end
-- Events to the linked Discord channel (D121): an officer ticks it, Save applies it, then an
-- answer saved in the Calendar also goes to the channel. Never before.
do
    env.C_GuildInfo.IsDiscordStreamSeparate = function() return true end
    local lines = {}
    env.SendChatMessage = function(text, channel) if channel == "GUILD_DISCORD" then lines[#lines + 1] = text end end
    local key = ns.Events.Post({ kind = "dungeon", title = "Discord test", at = ns.Util.Now() + 7200 })
    local function answer(role)
        ns.Window.Show("guild", "calendar", { event = key })
        W:run(1)
        clickAll(role)
        clickAll("Save my answer")
        W:run(1)
    end
    answer("Healer")
    local quiet = #lines == 0
    ns.Window.Show("officers", "tools")
    W:run(1)
    local box
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and (f.label._text or ""):find("linked Discord channel", 1, true) then box = f end
    end
    if box then click(box) end
    local picked = box and ns.Rules.Get().dl == false
    for _, f in ipairs(tia.frames) do
        if box and type(f.label) == "table" and f.label._text == "Save all changes" then click(f) end
    end
    W:run(1)
    local on = ns.Rules.Get().dl
    answer("DPS")
    local told = #lines == 2 and lines[1]:find("Discord test", 1, true) and lines[2]:find(";dps;yes;", 1, true) ~= nil
    print(string.format("Discord lines: none before %s, applied only on Save %s, sent after %s", tostring(quiet),
        tostring(picked and on), tostring(told)))
    if not (quiet and picked and on and told) then errors = errors + 1 end
end
-- Officers > Most viewed (D129): readable names, most viewed first, no player names.
do
    for _ = 1, 500 do bob.ns.Usage.Count("encyclopedia/raids") end
    bob.ns.Usage._Share(true)
    W:run(30)
    ns.Window.Show("officers", "usage")
    W:run(1)
    local first, named
    for _, f in ipairs(tia.frames) do
        if type(f.item) == "table" and f.item.views and f._shown then
            if f.item.rank == 1 then first = f.name._text end
            if (f.name._text or ""):find("Bob") then named = true end
        end
    end
    print("most viewed pages: first " .. tostring(first) .. ", player names " .. tostring(named or false))
    if not (first and first:find("Raids", 1, true) and first:find("Encyclopedia", 1, true) and not named) then errors = errors + 1 end
end
-- Officer tools: who may post is a pick too, applied by Save all changes (Kawa 2026-12-23).
do
    W:run(3)
    ns.Window.Show("officers", "tools")
    W:run(1)
    local function press(text)
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and type(f.label) == "table" and f.label._text == text then click(f); return true end
        end
    end
    local before = ns.Rules.Get().perm.farm
    local found = press("Farm : everyone")
    local waits = ns.Rules.Get().perm.farm == before
    press("Save all changes")
    local after = ns.Rules.Get().perm.farm
    print(string.format("officer tools: pick waits for Save %s, then %s", tostring(found and waits), tostring(after)))
    if not (found and waits and after == "officers") then errors = errors + 1 end
    ns.Rules.Edit(function(c) c.perm.farm = before end)
end
-- A raid over 2 days (Kawa 2026-12-23): posted with the buttons, answered once for both, then one part alone.
do
    ns.Window.Show("guild", "calendar", { post = true })
    W:run(1)
    local function two(text)
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and type(f.label) == "table" and (f.label._text or ""):find(text, 1, true) and f._shown then click(f); return true end
        end
    end
    local hiddenFirst = true
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and type(f.label) == "table" and (f.label._text or ""):find("Over 2 days", 1, true) and f._shown then hiddenFirst = false end
    end
    clickAll("Raid")
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and f.tooltip == "One day later" and f._shown then click(f) end
    end
    two("Over 2 days")
    clickAll("Post")
    W:run(1)
    local p1
    for _, ev in ipairs(ns.Events.List()) do if ev.part == 1 then p1 = ev end end
    local p2 = p1 and ns.Events.OtherPart(p1)
    if p2 then ns.Window.Show("guild", "calendar", { event = p1.key }) end
    clickAll("Healer")
    clickAll("Save my answer")
    W:run(1)
    local both = p2 and ns.Events.Get(p1.key).myRole == "heal" and ns.Events.Get(p2.key).myRole == "heal"
    W:run(3)                             -- the button says "Saved" for 2 s
    -- Part 2 alone: no.
    two("Part 2")
    local onTwo = p2 and ns._CalendarPicked() == p2.key
    two("I come to both parts")
    clickAll("Can't")
    clickAll("Save my answer")
    W:run(1)
    local alone = p2 and ns.Events.Get(p1.key).myAnswer == "yes" and ns.Events.Get(p2.key).myAnswer == "no"
    -- Bench (D125): the 4th answer.
    W:run(3)                             -- the button says "Saved" for 2 s
    clickAll("Bench")
    clickAll("Healer")                   -- the role keeps the bench
    clickAll("Save my answer")
    W:run(4)
    local bench = p2 and ns.Events.Get(p2.key).myAnswer == "bench"
    print("bench answer saved: " .. tostring(bench))
    if not bench then errors = errors + 1 end
    print(string.format("2-day raid: tick only for raids %s, posted %s, one answer for both %s, Part 2 opens %s, answered alone %s",
        tostring(hiddenFirst), tostring(p2 ~= nil), tostring(both), tostring(onTwo), tostring(alone)))
    if not (hiddenFirst and p2 and both and onTwo and alone) then errors = errors + 1 end
end
-- The raid leader picks among more sign-ups than seats (D124): nothing sent before Save the picks.
do
    local key = ns.Events.Post({ kind = "raid", title = "Pick test", at = ns.Util.Now() + 5 * 3600, max = 1 })
    ns.Events.Answer(key, "yes", "tank")
    bob.ns.Events._Invalidate()
    W:run(20)
    bob.ns.Events.Answer(key, "yes", "heal")
    W:run(20)
    ns.Window.Show("guild", "calendar", { event = key })
    W:run(1)
    local function press(text)
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and type(f.label) == "table" and (f.label._text or ""):find(text, 1, true) and f._shown then click(f); return true end
        end
    end
    local function pickRow(who)
        for _, f in ipairs(tia.frames) do
            if type(f.item) == "table" and f.item.who and f.item.who.key == who and f.item.status == nil then click(f); return true end
        end
    end
    local opened2 = press("Pick who comes (2 signed up)")
    local a, b = pickRow("bob doe"), pickRow("tia fil")        -- the second one: no seat left
    local before = ns.Events.Get(key).picks == false
    press("Save the picks")
    W:run(20)
    local ev = ns.Events.Get(key)
    local ok = ev.picks and ev.picked == 1 and ev.myPick == "res" and bob.ns.Events.Get(key).myPick == "in"
    print(string.format("raid picks: opened %s, rows %s, nothing before Save %s, saved %s", tostring(opened2), tostring(a and b),
        tostring(before), tostring(ok)))
    if not (opened2 and a and b and before and ok) then errors = errors + 1 end
end
-- Teams (D127): an officer builds one with the form, nothing is shared before Save the team; the
-- Calendar form then offers it, and the event shows for that team.
do
    local function press(text)
        for _, f in ipairs(tia.frames) do
            if f._kind == "Button" and type(f.label) == "table" and (f.label._text or ""):find(text, 1, true) and f._shown then click(f); return true end
        end
    end
    local function box(hint)
        for _, f in ipairs(tia.frames) do if f._kind == "EditBox" and rawget(f, "placeholder") == hint then return f end end
    end
    ns.Window.Show("guild", "teams")
    W:run(1)
    local opened2 = press("New team")
    box("Team name (e.g. Barrow Deeps 1)"):SetText("Team Night")
    press("Wed")
    local added = 0
    for _, who in ipairs({ "tia fil", "bob doe" }) do
        for _, f in ipairs(tia.frames) do
            if type(f.item) == "table" and f.item.key == who and f.info and f._shown then click(f); added = added + 1; break end
        end
    end
    local function rowOf(who)
        for _, f in ipairs(tia.frames) do
            if type(f.item) == "table" and f.item.p and f.item.p.key == who and f.move and f._shown then return f end
        end
    end
    local r = rowOf("bob doe")
    if r then click(r.move) end                    -- Bob: a reserve
    r = rowOf("tia fil")
    if r then click(r.role); click(r.role) end
    local before = #ns.Teams.All() == 0
    press("Save the team")
    W:run(20)
    local team = ns.Teams.All()[1]
    local saved = team and team.name == "Team Night" and team.days[1] == 3 and #team.players == 2 and team.of["bob doe"].reserve == true
    local shared = #bob.ns.Teams.All() == 1
    print(string.format("teams: form opened %s, %d added, nothing before Save %s, saved %s, shared %s", tostring(opened2), added,
        tostring(before), tostring(saved), tostring(shared)))
    if not (opened2 and added == 2 and before and saved and shared) then errors = errors + 1 end
    -- Post for the team from its page.
    clickAll("Post an event")
    W:run(1)
    local inForm = ns.Window.Current() == "guild/calendar"
    clickAll("Raid")
    press("Team: Team Night")                      -- the list opens: everyone, then the team
    local listed = 0
    for _, f in ipairs(tia.frames) do
        if type(f.item) == "table" and f._shown and f.size and (f.item.everyone or f.item.name == "Team Night") then listed = listed + 1 end
    end
    for _, f in ipairs(tia.frames) do
        if type(f.item) == "table" and f._shown and f.size and f.item.name == "Team Night" then click(f); break end
    end
    clickAll("Post")
    W:run(20)
    local ev
    for _, e in ipairs(ns.Events.List()) do if e.team and e.team.id == (team and team.id) then ev = e end end
    print(string.format("event for a team: form %s, list %d, posted %s, Bob sees the team %s", tostring(inForm), listed, tostring(ev ~= nil),
        tostring(ev and bob.ns.Events.Get(ev.key).team and true)))
    if not (inForm and listed == 2 and ev and bob.ns.Events.Get(ev.key).team) then errors = errors + 1 end
    -- Deleting takes two clicks.
    ns.Window.Show("guild", "teams")
    W:run(1)
    press("Edit team")
    press("Delete team")
    local kept = #ns.Teams.All() == 1
    press("Click again to delete")
    W:run(5)
    print(string.format("team deleted on the second click only: %s", tostring(kept and #ns.Teams.All() == 0)))
    if not (kept and #ns.Teams.All() == 0) then errors = errors + 1 end
    if ev then ns.Events.Cancel(ev.key) end
end
-- Every main button on screen without scrolling, at the smallest window and a big one (Kawa 2026-12-23).
-- Guild tax (D131): nothing applies before Save, on the member's page and on the officers' one.
do
    local T = ns.Tax
    local function press(what, nth)        -- nth: the same words on another page, built earlier
        nth = nth or 1
        for _, f in ipairs(tia.frames) do
            local sc = rawget(f, "_scripts")
            local t = type(f.label) == "table" and f.label._text
            if type(t) == "string" and t:find(what, 1, true) and sc and sc.OnClick and f._shown ~= false then
                nth = nth - 1
                if nth == 0 then sc.OnClick(f); return true end
            end
        end
    end
    ns.Window.Show("character", "tax")
    local had = press("I take part")
    local before = not T.Mine().answered
    press("Save my choice")
    local took = T.Mine().rate == 5 and T.Mine().auto == false
    ns.Window.Show("officers", "tax")
    press("Player trades")
    local kept = T.Counts("trade")
    press("Save for the guild", 2)          -- the first one is on Early sign-up
    W:run(20)
    local off = not T.Counts("trade") and T.Recommended() == 5 and select(2, T.Speech()) == false
    print(string.format("guild tax: button %s, nothing before Save %s, 5 %% saved %s, officers' tick waits %s, saved %s", tostring(had),
        tostring(before), tostring(took), tostring(kept), tostring(off)))
    if not (had and before and took and kept and off) then errors = errors + 1 end
end
-- Early sign-up bonus (D138): off until Save, then on; a step added and removed; the event says it.
do
    local EB = ns.EarlyBonus
    local function press(what)
        for _, f in ipairs(tia.frames) do
            local sc = rawget(f, "_scripts")
            local t = type(f.label) == "table" and f.label._text
            if type(t) == "string" and t:find(what, 1, true) and sc and sc.OnClick and f._shown ~= false then sc.OnClick(f); return true end
        end
    end
    ns.Window.Show("officers", "early")
    local had = press("Give the bonus")
    press("Add a step")
    local before = EB.Get().on == false and #EB.Get().t == 2
    press("Save for the guild")
    W:run(20)
    local on = EB.Get().on == true and #EB.Get().t == 3 and EB.Get().t[1].b == 5
    local key = ns.Events.Post({ kind = "raid", title = "Early raid", at = W.now + 9 * 86400 })
    ns.Window.Show("guild", "calendar", { event = key })
    local said = false
    for _, f in ipairs(tia.frames) do
        for _, v in pairs(f) do
            if type(v) == "table" and type(v._text) == "string" and v._text:find("+5 on your item rolls", 1, true) then said = true end
        end
    end
    print(string.format("early sign-up: button %s, nothing before Save %s, saved %s, event says it %s", tostring(had), tostring(before),
        tostring(on), tostring(said)))
    if not (had and before and on and said) then errors = errors + 1 end
    if key then ns.Events.Cancel(key) end
end
-- Small raid panel (D149): opens, closes, draws the check without errors.
do
    local ok, err = pcall(function()
        ns.RaidBar.Show()
        ns.RaidCheck.Start()
        ns.RaidBar.Toggle()
        ns.RaidBar.Toggle()
    end)
    print("small raid panel: " .. (ok and "ok" or tostring(err)))
    if not ok then errors = errors + 1 end
end
-- Shift-click = link in chat (D163), on the Forever client's own functions only (ChatFrameUtil): the old names are gone.
do
    local keep = { util = env.ChatFrameUtil, open = env.ChatFrame_OpenChat, mod = env.IsModifiedClick, item = env.C_Item.GetItemInfo,
        spell = env.C_Spell.GetSpellLink, Item = env.Item }
    local bad = 0
    local function expect(what, got, want)
        if got ~= want then bad = bad + 1; print("  link: " .. what .. ": got " .. tostring(got) .. ", want " .. tostring(want)) end
    end
    local chatOpen, inserted, openedWith, shift, cached, waiting = true, nil, nil, true, true, nil
    env.ChatFrame_OpenChat = nil
    env.ChatFrameUtil = {
        InsertLink = function(l) if chatOpen then inserted = l end return chatOpen end,
        OpenChat = function(l) openedWith = l end,
    }
    env.IsModifiedClick = function(k) return k == "CHATLINK" and shift end
    env.C_Item.GetItemInfo = function(x)
        local id = tostring(x):match("%d+")
        if cached then return "Item" .. id, "|cnIQ3:|Hitem:" .. id .. "::|h[Item" .. id .. "]|h|r", 3 end
    end
    env.C_Spell.GetSpellLink = function(id) return "|cffffd000|Henchant:" .. id .. "|h[Enchant]|h|r" end
    env.Item = { CreateFromItemID = function() return { ContinueOnItemLoad = function(_, fn) waiting = fn end } end }
    local function itemLink(id) return "|cnIQ3:|Hitem:" .. id .. "::|h[Item" .. id .. "]|h|r" end

    -- Guild recipes: every shown recipe and reagent row.
    ns.Window.Show("guild", "recipes")
    W:run(1)
    -- Drop the filters left by the checks above.
    for _, f in ipairs(tia.frames) do
        if f._kind == "Button" and f._shown and type(f.label) == "table" and tostring(f.label._text):find("^Crafter: ") then click(f) break end
    end
    if button("Skill 0-74") then
        click(button("I know it"))
        for _, t in ipairs({ "Skill 0-74", "Skill 75-149", "Skill 150-224", "Skill 225+" }) do click(button(t)) end
    end
    W:run(1)
    local itemRow, reagents = nil, 0
    for _, f in ipairs(tia.frames) do
        local it = f.item
        if f._kind == "Button" and f._shown and type(it) == "table" and it.id and ns.RecipeData.recipes[it.id] and f.who then
            inserted = nil
            click(f, "LeftButton")
            local item = ns.RecipeData.recipes[it.id][2]
            if item > 0 then itemRow = f; expect("recipe row", inserted, itemLink(item))
            else expect("enchant row", inserted, env.C_Spell.GetSpellLink(it.id)) end
        end
    end
    expect("a recipe row was found", itemRow ~= nil, true)
    if itemRow then
        local want = itemLink(ns.RecipeData.recipes[itemRow.item.id][2])
        inserted, shift = nil, false
        click(itemRow, "LeftButton")
        expect("plain click links nothing", inserted, nil)
        shift = true
        for _, f in ipairs(tia.frames) do
            if f._shown and type(f.item) == "table" and f.item.need and f.item.item then
                inserted = nil
                click(f, "LeftButton")
                expect("reagent row", inserted, itemLink(f.item.item))
                reagents = reagents + 1
            end
        end
        expect("reagent rows found", reagents > 0, true)
        chatOpen, openedWith = false, nil
        click(itemRow, "LeftButton")
        expect("no chat box open: opens with the link", openedWith, want)
        cached, openedWith = false, nil
        click(itemRow, "LeftButton")
        expect("item not loaded: nothing yet", openedWith, nil)
        cached = true
        if waiting then waiting() end
        expect("item loaded: link arrives", openedWith, want)
        chatOpen = true
    end
    -- A link inside a text: the game hands it over without its colour, the chat gets the real one.
    local fr = env.CreateFrame("Frame")
    ns.Widgets.EnableLinks(fr)
    local onLink = rawget(fr, "_scripts").OnHyperlinkClick
    onLink(fr, "item:14137", "|Hitem:14137|h[Robe]|h")
    expect("item in a text", inserted, itemLink(14137))
    onLink(fr, "spell:133:0", "|Hspell:133:0|h[Fireball]|h")
    expect("spell in a text", inserted, env.C_Spell.GetSpellLink(133))
    inserted, shift = nil, false
    onLink(fr, "item:14137", "|Hitem:14137|h[Robe]|h")
    expect("plain click on a link", inserted, nil)
    ns.Widgets.OpenChat("/w Bob-Doe ")
    expect("whisper buttons", openedWith, "/w Bob-Doe ")
    env.ChatFrameUtil, env.ChatFrame_OpenChat, env.IsModifiedClick = keep.util, keep.open, keep.mod
    env.C_Item.GetItemInfo, env.C_Spell.GetSpellLink, env.Item = keep.item, keep.spell, keep.Item
    print("shift-click links in chat: " .. (bad == 0 and "ok" or bad .. " wrong"))
    errors = errors + bad
end
errors = errors + dofile(ROOT .. "tests/layout.lua")
print(string.format("frames built: %d, pages opened: %d, tabs clicked: %d, rows clicked: %d, UI errors: %d", frameCount, opened, clicked or 0, rows or 0, errors))
os.exit(errors == 0 and 0 or 1)
