----------------------------------------------------------------------
-- Angry Owl Nest - views of the guild calendar
--   User > My schedule   the events I said "I'm in" or "Maybe" to
--   Raid > Raid events   every raid event
--   PvP > PvP events     every PvP event
--   PvP > Sightings      kill-on-sight enemies seen since I logged in
-- There is one calendar (Guild > Calendar): these pages only filter it.
-- Clicking an event opens it in the calendar (answer, details).
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local E = ns.Events

local KIND_COLOR = { dungeon = "gold", farm = "success", raid = "ember", pvp = "danger", other = "goldPale" }

local function eventList(parent)
    local list = W.List(parent, 44, function(row)
        row.bg = W.Surface(row, "surfaceRaised", "md")
        row.bg:SetAlpha(0.6)
        row.when = W.Text(row, "heading", "gold")
        row.when:SetPoint("TOPLEFT", 12, -6)
        row.when:SetWidth(190)
        row.kind = W.Text(row, "small")
        row.kind:SetPoint("BOTTOMLEFT", 12, 6)
        row.title = W.Text(row, "heading")
        row.title:SetPoint("TOPLEFT", 214, -6)
        row.title:SetPoint("RIGHT", -150, 0)
        row.sub = W.Text(row, "small", "inkMuted")
        row.sub:SetPoint("BOTTOMLEFT", 214, 6)
        row.sub:SetPoint("RIGHT", -150, 0)
        row.me = W.Text(row, "body", "ink", "RIGHT")
        row.me:SetPoint("RIGHT", -12, 0)
        row:SetScript("OnEnter", function(self) self.bg:SetAlpha(1) end)
        row:SetScript("OnLeave", function(self) self.bg:SetAlpha(0.6) end)
        row:SetScript("OnClick", function(self)
            if self.item then ns.Window.Show("guild", "calendar", { event = self.item.key }) end
        end)
    end, function(row, ev)
        row.when:SetText(E.When(ev.at))
        row.kind:SetText(Theme.Hex(KIND_COLOR[ev.kind] or "goldPale", L[ev.kind])
            .. (ev.cancelled and Theme.Hex("danger", "  " .. L["(cancelled)"]) or ""))
        row.title:SetText(ev.title)
        row.sub:SetText(string.format(ev.max and L["%d going / %d"] or L["%d going"], #ev.going, ev.max or 0)
            .. "  -  " .. ((ns.Players.CharInfo(ev.author) or {}).name or ev.author))
        local a = ev.myAnswer
        row.me:SetText(a == "yes" and Theme.Hex("success", L["yes"]) or a == "maybe" and Theme.Hex("gold", L["maybe"])
            or a == "no" and Theme.Hex("muted", L["no"]) or Theme.Hex("muted", L["not answered"]))
    end)
    return list
end

-- A page: a title line, a hint, and the events kept by `keep(ev)`.
local function eventPage(section, key, title, order, headline, empty, keep)
    local ui = {}
    local function fill()
        local out = {}
        for _, ev in ipairs(E.List()) do if keep(ev) then out[#out + 1] = ev end end
        ui.list:SetItems(out)
        ui.none:SetShown(#out == 0)
    end
    local function build(page)
        local head = W.Text(page, "heading", "gold")
        head:SetPoint("TOPLEFT", 16, -8)
        head:SetText(L[headline])
        local post = W.Button(page, L["Post an event"], "primary", function()
            ns.Window.Show("guild", "calendar", { post = true })
        end)
        post:SetSize(140, 26)
        post:SetPoint("TOPRIGHT", -16, -4)
        ui.list = eventList(page)
        ui.list:SetPoint("TOPLEFT", 16, -40)
        ui.list:SetPoint("BOTTOMRIGHT", -16, 12)
        ui.none = W.Text(page, "body", "inkMuted", "CENTER")
        ui.none:SetPoint("CENTER")
        ui.none:SetWidth(420)
        ui.none:SetWordWrap(true)
        ui.none:SetText(L[empty])
        ns.Bus.On("Events.Changed", function()
            if ns.Window.Current() == section .. "/" .. key then fill() end
        end)
    end
    ns.Window.AddPage({ section = section, key = key, title = title, order = order, build = build, show = fill })
end

eventPage("character", "schedule", "My schedule", 25,
    "The events you are going to (or maybe). Click one to open it in the calendar.",
    "Nothing planned. Answer an event in Guild > Calendar and it shows up here.",
    function(ev) return (ev.myAnswer == "yes" or ev.myAnswer == "maybe") and not ev.cancelled end)

eventPage("raid", "events", "Raid events", 7,
    "Every raid the guild has planned. Click one to answer it.",
    "No raid planned yet. Officers post them in Guild > Calendar.",
    function(ev) return ev.kind == "raid" end)

eventPage("pvp", "events", "PvP events", 20,
    "Every PvP event the guild has planned. Click one to answer it.",
    "No PvP event yet. Post one in Guild > Calendar (type PvP).",
    function(ev) return ev.kind == "pvp" end)

----------------------------------------------------------------------
-- PvP > Sightings
----------------------------------------------------------------------
local sg = {}
local function fillSightings()
    local list = ns.Kos.Sightings()
    sg.list:SetItems(list)
    sg.none:SetShown(#list == 0)
end

ns.Window.AddPage({ section = "pvp", key = "sightings", title = "Sightings", order = 30,
    build = function(page)
        local head = W.Text(page, "heading", "gold")
        head:SetPoint("TOPLEFT", 16, -8)
        head:SetText(L["Kill-on-sight enemies seen by the guild since you logged in."])
        sg.list = W.List(page, 40, function(row)
            row.bg = W.Surface(row, "surfaceRaised", "md")
            row.bg:SetAlpha(0.6)
            row.skull = row:CreateTexture(nil, "ARTWORK")
            row.skull:SetSize(18, 18)
            row.skull:SetPoint("LEFT", 10, 0)
            row.skull:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
            row.name = W.Text(row, "heading", "danger")
            row.name:SetPoint("TOPLEFT", 38, -5)
            row.name:SetPoint("RIGHT", -160, 0)
            row.where = W.Text(row, "small", "goldPale")
            row.where:SetPoint("BOTTOMLEFT", 38, 5)
            row.where:SetPoint("RIGHT", -160, 0)
            row.ago = W.Text(row, "small", "inkMuted", "RIGHT")
            row.ago:SetPoint("RIGHT", -12, 0)
            row.ago:SetWidth(150)
        end, function(row, s)
            row.name:SetText(s.name)
            row.where:SetText((s.zone or L["somewhere"]) .. "  -  " .. string.format(L["seen by %s"], s.byName or "?"))
            row.ago:SetText(W.Ago(s.at))
        end)
        sg.list:SetPoint("TOPLEFT", 16, -36)
        sg.list:SetPoint("BOTTOMRIGHT", -16, 12)
        sg.none = W.Text(page, "body", "inkMuted", "CENTER")
        sg.none:SetPoint("CENTER")
        sg.none:SetWidth(420)
        sg.none:SetWordWrap(true)
        sg.none:SetText(L["No sighting yet. When anyone in the guild comes across an enemy on the kill-on-sight list, it shows up here."])
        ns.Bus.On("Kos.Changed", function() if ns.Window.Current() == "pvp/sightings" then fillSightings() end end)
    end,
    show = fillSightings })
