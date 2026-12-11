----------------------------------------------------------------------
-- Angry Owl Nest - Guild > Welcome
-- Shown once, right after the guild rules and the availability week (and once to members
-- who accepted them before this page existed). Four short tips, in the
-- charter's black and gold. It stays in Guild > Welcome to read again.
----------------------------------------------------------------------
local _, ns = ...
local W, L = ns.Widgets, ns.L
local Welcome = {}
ns.Welcome = Welcome

-- Every tip must stay true to the code: check it when a feature changes.
Welcome.TIPS = {
    { "Open the Nest",
      "Type /nest or click the owl on the minimap. Drag the owl to move it." },
    { "Nothing else to fill in",
      "The add-on reads your gear and professions by itself and shares them with the guild. "
        .. "Log in each of your characters once so they all appear. Opening a profession window refreshes your recipes at once." },
    { "Open the guild bank now and then",
      "Each visit shares its stock, so everyone sees what the guild owns." },
    { "Right-click a player",
      "Report to the banlist, or Add to kill on sight for an enemy. Something wrong? Type /nest log and send it to an officer." },
}

function Welcome.Seen()
    return ns.Store.Settings().welcomeSeen == true
end

-- The window opens here once: after the rules, before anything else.
function Welcome.Due()
    return not Welcome.Seen() and not (ns.Window.Gate and ns.Window.Gate())
end

local function build(page)
    local r = CreateFrame("Frame", nil, page)
    r:SetPoint("TOPLEFT", 40, -6)
    r:SetPoint("BOTTOMRIGHT", -40, 10)
    local owl = r:CreateTexture(nil, "ARTWORK")
    owl:SetTexture(ns.Brand.emblem)
    owl:SetSize(56, 56)
    owl:SetPoint("TOP")
    local title = W.Text(r, "display", "gold", "CENTER")
    title:SetPoint("TOP", owl, "BOTTOM", 0, -4)
    title:SetText(L["Welcome to the Nest"])
    local banner = W.Text(r, "small", "goldPale", "CENTER")
    banner:SetPoint("TOP", title, "BOTTOM", 0, -4)
    banner:SetPoint("LEFT")
    banner:SetPoint("RIGHT")
    banner:SetText(L["Four things to know, and the add-on does the rest."])
    local rule = W.Rule(r, "gold")
    rule:SetPoint("TOP", banner, "BOTTOM", 0, -10)
    rule:SetWidth(420)

    local go = W.Button(r, L["Enter the Nest"], "primary", function()
        ns.Window.Show("guild", "roster")
    end)
    go:SetSize(240, 34)
    go:SetPoint("BOTTOM")

    local box = CreateFrame("Frame", nil, r)
    W.Box(box, "surface", "goldDeep", "md")
    box:SetPoint("TOP", rule, "BOTTOM", 0, -12)
    box:SetPoint("LEFT", 60, 0)
    box:SetPoint("RIGHT", -60, 0)
    box:SetPoint("BOTTOM", go, "TOP", 0, 14)
    local lines = {}
    for i, tip in ipairs(Welcome.TIPS) do
        lines[#lines + 1] = ns.Theme.Hex("gold", i .. ".  " .. L[tip[1]]) .. "\n" .. L[tip[2]]
    end
    local text = W.ScrollText(box, "body", "CENTER")
    text:SetPoint("TOPLEFT", 28, -20)
    text:SetPoint("BOTTOMRIGHT", -40, 20)
    text:SetText(table.concat(lines, "\n\n"))
end

local function show()
    ns.Store.Settings().welcomeSeen = true
end

ns.Window.AddPage({ section = "guild", key = "welcome", title = "Welcome", order = 15,
    build = build, show = show })
