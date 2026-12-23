----------------------------------------------------------------------
-- Angry Owl Nest - Officers > Most viewed (D129, Kawa 2026-12-23): which
-- pages the guild opens. Guild totals from the counts of Modules/Usage.lua:
-- views and how many players, never who. Pages nobody opened come last.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local ui = {}

local function rows(totals)
    local out = {}
    for _, sec in ipairs(ns.Window.SECTIONS) do
        if sec.key ~= "friend" then                       -- friends of the guild are not counted
            for _, def in ipairs(ns.Window.Pages(sec.key)) do
                if not (def.soon or def.parked or def.wip) then
                    local id = sec.key .. "/" .. def.key
                    out[#out + 1] = { id = id, section = L[sec.title], title = L[def.title],
                        views = totals.views[id] or 0, players = totals.players[id] or 0 }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.views ~= b.views then return a.views > b.views end
        return a.id < b.id
    end)
    for i, x in ipairs(out) do x.rank = i end
    return out
end

local function fill()
    local totals, players, opens = ns.Usage.Totals()
    local list = rows(totals)
    ui.top = math.max(1, list[1] and list[1].views or 1)
    ui.sum:SetText(string.format(L["%d players counted, window opened %d times"], players, opens))
    ui.list:SetItems(list)
end

local function build(page)
    local c = W.Card(page)
    c:SetPoint("TOPLEFT", 0, -4)
    c:SetPoint("BOTTOMRIGHT", -8, 8)
    local h = W.Text(c, "heading", "gold")
    h:SetPoint("TOPLEFT", 12, -10)
    h:SetText(L["MOST VIEWED PAGES"])
    ui.sum = W.Text(c, "small", "goldPale", "RIGHT")
    ui.sum:SetPoint("TOPRIGHT", -14, -12)
    local hint = W.Text(c, "small", "inkMuted")
    hint:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6)
    hint:SetPoint("RIGHT", -14, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText(L["Totals for the whole guild, without names. My agenda opens first, so it gets many views by itself."])
    ui.list = W.List(c, 30, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
        row.icon:SetPoint("LEFT", 2, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.n = W.Text(row, "small", "inkMuted", "RIGHT")
        row.n:SetPoint("RIGHT", -12, 0)
        row.n:SetWidth(150)
        row.bar = W.Bar(row)
        row.bar:SetPoint("RIGHT", row.n, "LEFT", -10, 0)
        row.bar:SetWidth(120)
        row.name = W.Text(row, "body")
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.name:SetPoint("RIGHT", row.bar, "LEFT", -10, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
    end, function(row, x)
        row.icon:SetTexture("Interface\\Icons\\" .. (ns.Window.PAGE_ICON[x.id] or "INV_Misc_Note_01"))
        row.name:SetText(x.title .. Theme.Hex("muted", "  " .. x.section))
        row.bar:SetValue(x.views / ui.top)
        row.n:SetText(x.views == 0 and Theme.Hex("muted", L["not opened yet"])
            or Theme.Hex("goldBright", string.format(x.views == 1 and L["%d view"] or L["%d views"], x.views)) .. "  "
                .. string.format(x.players == 1 and L["%d player"] or L["%d players"], x.players))
    end)
    ui.list:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -10)
    ui.list:SetPoint("BOTTOMRIGHT", -10, 10)
    ns.Bus.On("Replica.Changed", function(_, kind)
        if kind == "use" and ns.Window.Current() == "officers/usage" and page:IsVisible() then
            ns.Coalesce("usage.page", 1, fill)
        end
    end)
end

ns.Window.AddPage({ section = "officers", key = "usage", title = "Most viewed", order = 50,
    visible = function() return ns.Rules.CanEdit() end, build = build, show = fill })
