-- Every main button on screen without scrolling (Kawa 2026-12-23, docs/UI.md 4b).
-- Opens every page and every form at the smallest window and at a big one, as an officer, a member and a
-- friend of the guild, and works out where each gold button (Save, Post, Confirm...) really is.
-- Fails when one is outside the window, outside its card, cut by a scroll area, or under another control.
-- Run alone (lua5.1 tests/layout.lua) or by tests/ui.lua. The layout engine is tests/frames.lua.
ROOT = ROOT or "./"
dofile(ROOT .. "tests/mock.lua")
math.randomseed(3)

local problems, checked, screens, scrolled = {}, 0, 0, 0
local function problem(...) problems[#problems + 1] = string.format(...) end

-- One guild (officer Tia, members Bob and Ann); `who` looks at the add-on in a window of w x h.
local function look(who, w, h)
    local F = dofile(ROOT .. "tests/frames.lua")
    local world = World.new()
    local C = {
        tia = world:client("Tia Fil", { rank = 0 }),
        bob = world:client("Bob Doe", { rank = 3, class = "MAGE" }),
        ann = world:client("Ann Smith", { rank = 3, class = "PRIEST" }),
    }
    for _, c in pairs(C) do c.env.date, c.env.time = os.date, os.time end
    world:run(120)
    local me = C[who == "friend" and "tia" or who]
    local env, ns = me.env, me.ns

    -- Real rectangles instead of the mock's frames, for the player who looks.
    local root = F.Root(1920, 1080)
    env.UIParent = root
    env.CreateFrame = function(kind, name, parent)
        local f = F.Create(kind, parent)
        f.events = {}
        function f:RegisterEvent(e) self.events[e] = true end
        if name then env[name] = f end
        table.insert(me.frames, f)
        return f
    end
    env.Minimap = env.CreateFrame("Frame", nil, root)
    env.GameTooltip = env.CreateFrame("GameTooltip", nil, root)
    env.GameTooltip:Hide()
    env.UISpecialFrames = {}
    ns.MustDoCard._Reset()
    env.GetCursorPosition = function() return 0, 0 end
    env.SetPortraitTexture = function() end
    env.CLASS_ICON_TCOORDS = { WARLOCK = { 0, 1, 0, 1 }, MAGE = { 0, 1, 0, 1 }, PRIEST = { 0, 1, 0, 1 } }
    env.C_Item = { GetItemInfo = function() return "Some Long Item Name", nil, 4, 62, nil, nil, nil, nil, nil, 1234 end,
        GetItemIconByID = function() return 1234 end, GetItemCount = function() return 1 end }
    local log = ns.Log
    ns.Log = function(level, fmt, ...)
        if level == "error" then problem("%s %dx%d: %s", who, w, h, string.format(fmt, ...)) end
        return log(level, fmt, ...)
    end
    local box = ns.Widgets.Box
    ns.Widgets.Box = function(f, fill, border, ...)
        if border == "lineGold" then f._isCard = true end
        return box(f, fill, border, ...)
    end
    ns.Store.Settings().window.size = { w, h }

    local function pump()
        for _ = 1, 4 do F.Settle(); world:run(0.3) end
        F.Settle()
    end
    local function text(b) return type(b.label) == "table" and F.Plain(b.label._text) or "" end
    local function press(what)
        for _, f in ipairs(F.all) do
            if f._kind == "Button" and F.Visible(f) and text(f):find(what, 1, true) then
                F.Fire(f, "OnClick", "LeftButton")
                pump()
                return true
            end
        end
        problem("%s %dx%d: no button \"%s\"", who, w, h, what)
    end

    -- What of `b` can be seen: its rectangle cut by the scroll areas it is in. Second value: what cuts it.
    local function seen(b)
        local r = F.Rect(b)
        if not r then return nil, "has no place" end
        local out = { l = r.l, r = r.r, t = r.t, b = r.b }
        local cut
        local win = env.AngryOwlNestWindow
        local p = b._parent
        while p and p ~= root do
            local q = F.Rect(p)
            local why = p == win and "outside the window" or p._kind == "ScrollFrame" and "cut by the scroll area"
                or p._isCard and "outside its card"
            if q and why then
                if r.l < q.l - 1 or r.r > q.r + 1 or r.t > q.t + 1 or r.b < q.b - 1 then cut = cut or why end
                if p._kind == "ScrollFrame" then
                    out.l, out.r = math.max(out.l, q.l), math.min(out.r, q.r)
                    out.t, out.b = math.min(out.t, q.t), math.max(out.b, q.b)
                end
            end
            p = p._parent
        end
        return out, cut
    end
    local function popup(f)
        while f do
            if f._strata == "DIALOG" or f._strata == "FULLSCREEN_DIALOG" then return true end
            f = f._parent
        end
        return false
    end
    -- need: the button this screen is about must be there.
    local function check(name, need)
        pump()
        screens = screens + 1
        local controls, found, links = {}, false, 0
        for _, f in ipairs(F.all) do
            if (f._kind == "Button" and f.kind or f._kind == "EditBox") and F.Visible(f) then controls[#controls + 1] = f end
        end
        for _, b in ipairs(controls) do
            if need and text(b):find(need, 1, true) then found = true end
            if b.kind == "primary" or b.always then
                checked = checked + 1
                if b.always then links = links + 1 end
                local r, cut = seen(b)
                if cut then problem("%s %dx%d %s: \"%s\" %s", who, w, h, name, text(b), cut) end
                for _, o in ipairs(controls) do
                    local q = o ~= b and r and popup(o) == popup(b) and seen(o)
                    if q and q.r > q.l and q.t > q.b and q.l < r.r - 1 and q.r > r.l + 1 and q.b < r.t - 1 and q.t > r.b + 1 then
                        problem("%s %dx%d %s: \"%s\" and \"%s\" overlap", who, w, h, name, text(b), text(o))
                    end
                end
            end
        end
        -- The Discord links of the header, on every page (D160): two for members, one for friends.
        local win = env.AngryOwlNestWindow
        if who == "friend" and win and F.Visible(win) and win.discord.rows[1].url ~= "https://discord.gg/abc" then
            problem("friend %dx%d %s: not the friends' Discord link", w, h, name)
        end
        if win and F.Visible(win) and links ~= (who == "friend" and 1 or 2) then
            problem("%s %dx%d %s: %d Discord links in the header", who, w, h, name, links)
        end
        if win and F.Visible(win) then
            local s, d = F.Rect(win.sub), F.Rect(win.discord)
            if s and d and s.r > d.l then problem("%s %dx%d %s: the guild line runs under the Discord links", who, w, h, name) end
        end
        if need and not found then problem("%s %dx%d %s: \"%s\" is not on screen", who, w, h, name, need) end
    end
    local function show(...) ns.Window.Show(...); pump() end

    C.tia.ns.Rules.SetDiscord("discord.gg/owls", "discord.gg/owlfriends")
    world:run(10)
    ns.Charter.Accept()
    ns.Window.Show("guild", "charter")
    pump()
    press("I have read and accept the guild rules")
    -- What a member must fill in (D166): spec, week, and further down a raid.
    if who ~= "friend" then
        check("must fill in, spec", "Save my spec")
        press(who == "tia" and "Demonology" or "Fire"); press("Save my spec")
        check("must fill in, week", "Save")
        ns.Availability.Save(string.rep("2", ns.Availability.CELLS))
        ns.Window.Next(); pump()
        if ns.Window.Current() ~= "character/hub" then problem("%s: not on My agenda: %s", who, tostring(ns.Window.Current())) end
    end
    if who ~= "friend" then C.bob.ns.Charter.Accept() end

    -- The fullest event there is: 2 days, every week, for a team, with reserves and a long note.
    local now = ns.Util.Now()
    local officer = C.tia.ns
    local team = officer.Teams.Save({ name = "Barrow Deeps 1", type = "pve", days = { 1, 3 }, from = 1200, to = 1380,
        players = { { key = "bob doe", role = "dps" }, { key = "tia fil", role = "tank" } } })
    local raid = officer.Loot.Instances()[1].k
    local note = "Bring flasks and potions, and be there 15 minutes early for the summons please."
    local ev = officer.Events.Post({ kind = "raid", title = "Barrow Deeps, first try with everyone", at = now + 90000, max = 10,
        weekly = true, team = team, note = note, instance = raid, reserves = 2, at2 = now + 176400 })
    officer.Rules.SetDiscord("discord.gg/owls", "discord.gg/owlfriends")
    world:run(30)
    if who == "bob" then
        show("guild", "calendar"); check("must answer a raid", "Save my answers")
        if ns.Window.Current() ~= "character/mustdo" or #ns.MustDo.Raids() ~= 2 then
            problem("bob: the raid does not hold the window: %s, %d raids", tostring(ns.Window.Current()), #ns.MustDo.Raids())
        end
        press("I'm in"); press("Every week"); press("Save my answers"); check("must answer, the other raid", "Save my answers")
        press("Can't"); press("Save my answers")
        if ns.Window.Current() ~= "character/hub" then problem("bob: answered, still held: %s", tostring(ns.Window.Current())) end
    end
    for _, c in ipairs({ C.bob, C.ann }) do c.ns.Events.Answer(ev, "yes", "dps") end
    world:run(30)

    if who == "friend" then
        local gs = ns.Guests.State()
        gs.guild, gs.at, gs.dc, gs.contacts = "Angry Owl", now, "https://discord.gg/abc", { "Ana-Costa" }
        gs.events = { { k = "ana costa#1", kd = "raid", t = "Barrow Deeps, first try with everyone", at = now + 3600, max = 10,
            y = 1, m = 0, sr = 2, ins = raid, n = note, p = { { n = "Ana Costa", c = "WARRIOR", r = "tank" } } } }
        gs.fc, gs.fsign = { u = 5, t = string.rep("Be nice to each other and be on time. ", 60) }, {}
        gs.rc = { u = 1, o = { "MAGE2", "DRUID3" } }
        ns.Window.GuestOnly = function() return true end
        ns.Guests.Refresh = function() return true end
        ns.Guild.InGuild = function() return false end
        ns.Bus.Emit("Guild.Changed")
        ns.GuestView._Page("rules")
        check("rules to accept", "I have read and accept these rules")
        press("I have read and accept these rules")
        ns.GuestView._Page("events")
        pump()
        for _, f in ipairs(F.all) do
            if type(f.item) == "table" and f.item.k == "ana costa#1" and F.Visible(f) then F.Fire(f, "OnClick"); break end
        end
        check("events", "Save my answer")
        ns.LootPicker.Open("ana costa#1")
        check("reserve loot", "Save my reserves")
        ns.GuestView._Page("recruit")
        for _, f in ipairs(F.all) do
            if f._kind == "EditBox" and F.Visible(f) then f:SetText("I am a healer and I raid twice a week.") end
        end
        press("Apply"); check("rules before applying", "I accept, send my application")
        press("Back")
        for page, need in pairs({ availability = "Save", post = "Post", recruit = "Apply", connect = "Save my specs", rules = false }) do
            ns.GuestView._Page(page)
            check(page, need or nil)
        end
        return
    end

    ns.MustDo.Raids = function() return {} end       -- the other pages, one by one

    -- What was scrolled stays where it was when a guildmate's data arrives (the page is drawn again: Window.Redraw).
    local function staysPut(page)
        local set = {}
        for _, f in ipairs(F.all) do
            local area = f._scroller
            if area and area._kind == "ScrollFrame" and F.Visible(area) then
                local at = math.min(60, math.floor((f:GetHeight() or 0) - (area:GetHeight() or 0)))
                if at > 0 then area:SetVerticalScroll(at); set[area] = at end
            end
        end
        if not next(set) then return end
        ns.Bus.Emit("Replica.Changed", "bosshp")
        ns.Bus.Emit("Guild.Changed")
        for _ = 1, 3 do pump() end
        for f, at in pairs(set) do
            scrolled = scrolled + 1
            if F.Visible(f) and f:GetVerticalScroll() ~= at then
                problem("%s %dx%d %s: scrolled to %d, jumps to %s by itself", who, w, h, page, at, tostring(f:GetVerticalScroll()))
            end
        end
    end
    for _, section in ipairs({ "character", "guild", "officers", "encyclopedia" }) do
        for _, def in ipairs(ns.Window.Pages(section)) do
            if not def.soon and not def.parked and ns.Window.PageVisible(def) then
                show(section, def.key)
                check(section .. "/" .. def.key)
                if h == 620 then staysPut(section .. "/" .. def.key) end
            end
        end
    end
    -- The forms and cards behind a click.
    show("character", "hub"); check("my agenda", "Save")
    show("character", "mine"); check("my characters", "Save my character")
    show("character", "settings"); check("my settings", "Save settings")
    show("character", "tax"); check("my guild tax", "Save my choice"); check("my guild tax, pay", "Pay now")
    press("I take part"); check("my guild tax, answer picked", "Save my choice")
    do      -- My economy (D164): every view, with lines, a long name and a run going on
        local LG = ns.Ledger
        ns.Bus.Emit("Tax.Moved", "i", "loot", 1234567); ns.Bus.Emit("Tax.Moved", "i", "quest", 45600); ns.Bus.Emit("Tax.Moved", "x", "repair", 98700)
        LG._Add({ k = "iauction", v = 1500000, s = "Recipe: Transmute Something Very Long Indeed", n = 20, w = "Somebody Withalongname", z = "The Barrens" })
        LG._Crafted(2149)
        for view, need in pairs({ overview = "7 days", history = "Everything", items = "30 days", crafts = "Today" }) do
            show("character", "economy", { view = view }); check("my economy, " .. view, need ~= "Everything" and need or nil)
        end
        show("character", "economy", { view = "runs" }); check("my economy, farm runs", "Start")
        press("Start"); check("my economy, run going on", "Stop"); press("Stop"); check("my economy, run done", "Start")
    end
    show("character", "loot", { event = ev }); check("reserves", "Save my reserves")
    if who == "tia" then press("Loot rules"); check("loot rules", "Save loot rules"); press("Import a list"); check("import reserves", "Save the list"); press("Back") end
    press("Loot tables"); check("loot tables"); press("Coming events"); check("coming events", "Save my reserves")
    show("guild", "calendar", { event = ev }); check("event card", "Save my answer")
    -- Who withdrew, and when: on the event, for officers only (D156).
    local ev2 = officer.Events.Post({ kind = "raid", title = "Hyjal", at = now + 9 * 86400, max = 40, instance = raid, reserves = 2 })
    world:run(20)
    C.ann.ns.Events.Answer(ev2, "yes", "dps"); world:run(20)
    C.ann.ns.Events.Answer(ev2, "no"); world:run(20)
    show("guild", "calendar", { event = ev2 }); check("event card, somebody withdrew", "Save my answer")
    local dates = false
    for _, f in ipairs(F.all) do
        if type(f.item) == "table" and f.item.status == "out" and F.Visible(f) then
            dates = F.Plain(f.role._text):find("^in %u%l%l %d+, out %u%l%l %d+$") ~= nil
            F.Fire(f, "OnEnter"); F.Fire(f, "OnClick", "LeftButton")
        end
    end
    if dates ~= (who == "tia") then problem("%s %dx%d: withdrawals shown on the event: %s", who, w, h, tostring(dates)) end
    officer.Events.Cancel(ev2); world:run(20)
    show("guild", "calendar")
    press("Post an event"); check("event form", "Post")
    press(who == "tia" and "Raid" or "Dungeon"); check("event form, kind picked", "Post")
    ns.MasterLoot._AddDrop(278212, "|cffa335ee|Hitem:278212|h[Mantle]|h|r", 4, "Boss")
    ns.MasterLoot.CanRun = function() return true end
    show("guild", "masterloot"); check("master loot", "Open the loot window")
    if who == "tia" then
        -- The loot window and the roll card stand on their own, without the main window (D139).
        env.AngryOwlNestWindow:Hide()
        local ML, LW = ns.MasterLoot, ns.LootWindow
        for i = 1, 7 do ML._AddDrop(278200 + i, "|Hitem:" .. 278200 + i .. "|h[x]|h", 4, "Boss") end
        LW.Open(); check("loot window", "Roll")
        if #ML.Notes() == 0 or not ML.Notes()[1]:find("buttons: Roll", 1, true) then problem("%s: nothing in the loot log", who) end
        -- Another item is rolling: the button puts this one in line (D157).
        local rolling = ML.Rolling
        ML.Rolling = function() return ML.Drops()[3] end
        LW.Refresh(); check("loot window, another item rolls", "Roll next")
        ML.Rolling = rolling
        -- In the looter's bags, won, the trade window open or not.
        local bag = ML.Drops()[#ML.Drops()]
        bag.bag, bag.left, bag.state, bag.winner, bag.rolls = true, "1 hour 43 min", "rolled", "Bob Doe", { ["Bob Doe"] = { n = 88, b = 0, k = "free", i = 1 } }
        LW.Open(bag); check("loot window, in the bags", "Tell Bob Doe to come")
        bag.told = true; LW.Refresh(); check("loot window, told", "Traded to Bob Doe")
        bag.bag, bag.left, bag.state, bag.winner, bag.rolls, bag.told = nil, nil, "open", nil, nil, nil
        LW.Example(); check("loot window, example", "Roll")
        press("Roll"); check("loot window, rolling", "End the roll"); check("roll card", "Roll")
        world:run(12); check("loot window, winner", "Give to Ana Costa")
        press("Someone else"); check("loot window, names")
        press("Eli Stone"); check("loot window, somebody else picked", "Give to Eli Stone")
        press("Give to"); check("loot window, next item", "Give to Eli Stone")
        press("Give to"); press("Main / off spec"); check("roll card, two choices", "Off spec")
        press("Off spec"); check("roll card, rolled")
        env.AngryOwlNestLoot:Hide()
        pump()
        for _, d in ipairs(ML.Drops()) do if d.demo then problem("%s: the example is still there", who) end end
        ns.Window.Show("guild", "masterloot")
    end
    show("guild", "banlist"); press("Report a player"); check("banlist report", "Report")
    show("guild", "recipes")
    for _, f in ipairs(F.all) do
        if type(f.item) == "table" and f.item.id and F.Visible(f) then F.Fire(f, "OnClick"); break end
    end
    check("recipe", "Order")
    show("encyclopedia", "raids", { page = "hyjal-summit/bandalar" })
    check("raid guide", who == "tia" and "Edit" or "Propose a change")
    staysPut("raid guide")
    if who ~= "tia" then return end
    show("guild", "calendar", { event = ev })
    press("Edit Part 1"); check("event form, edit", "Save")
    show("guild", "calendar", { post = true, team = team }); check("event form for a team", "Post")
    show("guild", "calendar", { event = ev })
    press("Pick who comes"); check("pick who comes", "Save the picks")
    show("guild", "teams"); press("Edit team"); check("team form", "Save the team")
    show("guild", "donations"); press("Record a donation"); check("donation", "Record")
    show("guild", "farm"); press("Add a goal"); check("farm goal", "Post")
    show("guild", "news"); press("Write the news"); check("news form", "Post the news")
    show("guild", "charter"); press("Edit the charter"); check("charter form", "Save")
    C.bob.ns.Feedback.Send("Application (PvE officer): " .. string.rep("I led raids for years. ", 8))
    for i = 1, 8 do C.ann.ns.Feedback.Send("Idea number " .. i .. ": " .. string.rep("a longer text to wrap ", 6)) end
    world:run(30)
    show("officers", "inbox"); check("inbox, nobody picked")
    for _, key in ipairs({ "bob doe", "ann smith" }) do
        show("officers", "inbox", { person = key }); check("inbox, " .. key, "Send")
    end
    ns.Trial.Start("Bob Doe"); ns.Trial.Start("Ann Smith")
    show("officers", "trials"); check("trials, a person", "Save")
    press("Second week"); check("trials, decision picked", "Save")
    press("Rules shown before applying"); check("trials, rules", "Save the rules")
    show("officers", "tax"); check("guild tax rules", "Save for the guild")
    show("officers", "early"); check("early sign-up", "Save for the guild")
    press("Add a step"); press("Give the bonus"); check("early sign-up, picked", "Save for the guild")
    show("officers", "tools"); check("officer tools", "Save all changes")
    show("officers", "announce"); press("New message"); check("announcement form", "Save")
end

for _, who in ipairs({ "tia", "bob", "friend" }) do
    look(who, 1120, 620)
    look(who, 1690, 885)
end
for _, p in ipairs(problems) do print("  " .. p) end
print(string.format("main buttons visible without scrolling: %d screens, %d buttons, %d problems", screens, checked, #problems))
print(string.format("scrolled areas that stay in place when data arrives: %d checked", scrolled))
return #problems
