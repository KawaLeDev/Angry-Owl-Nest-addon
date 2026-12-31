----------------------------------------------------------------------
-- Angry Owl Nest - The roll card (D139)
-- A small gold card on the screen of every player who may roll, when the
-- master looter starts a roll: the item, the time left, one button per choice
-- and Pass. Nothing to open, nothing to type. The button makes the game's own
-- /roll. Drag it anywhere; its place is remembered. My settings > Loot turns it off.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local Card = {}
ns.RollCard = Card

Card.WIDTH, Card.HEIGHT = 380, 118
local frame

local LABEL = { sr = "Roll", free = "Roll", ms = "Main spec", os = "Off spec" }
local WHY = { sr = "You reserved it.", free = "Nobody reserved it: everyone can roll.",
    ms = "Main spec wins over off spec.", os = "Off spec roll." }

-- A movable frame that remembers its place in settings[key].
function Card.Movable(f, key, point, x, y)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rel, px, py = self:GetPoint()
        ns.Store.Settings()[key] = { p, rel, px, py }
    end)
    local at = ns.Store.Settings()[key]
    f:ClearAllPoints()
    if type(at) == "table" and type(at[1]) == "string" then
        f:SetPoint(at[1], UIParent, at[2] or at[1], tonumber(at[3]) or 0, tonumber(at[4]) or 0)
    else
        f:SetPoint(point, UIParent, point, x, y)
    end
end

-- A time bar: bar:Run(ends (GetTime), seconds), bar:Stop(). It empties by itself, red at the end.
function Card.TimeBar(parent)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(6)
    W.Box(bar, "surfaceSunken", "line", "sm")
    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetTexture(Theme.WHITE)
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMLEFT", 1, 1)
    bar.fill = fill
    function bar:Draw()
        local left = math.max(0, (self.ends or 0) - (GetTime and GetTime() or 0))
        local part = math.min(1, left / math.max(1, self.seconds or 1))
        fill:SetWidth(math.max(1, ((self:GetWidth() or 0) - 2) * part))
        fill:SetVertexColor(Theme.Color(left <= 5 and "danger" or "gold"))
        if self.onTick then self.onTick(math.ceil(left)) end
    end
    function bar:Run(ends, seconds) self.ends, self.seconds = ends, seconds; self:Show(); self:Draw() end
    bar:SetScript("OnUpdate", function(self, elapsed)
        self.acc = (self.acc or 0) + (elapsed or 0)
        if self.acc < 0.05 then return end
        self.acc = 0
        self:Draw()
    end)
    return bar
end

-- Hover = the game's tooltip, shift-click = link in chat, on any button. get() = id, link.
function Card.ItemButton(b, get)
    b:SetScript("OnEnter", function(self)
        local id, link = get()
        if not id then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        local ok = link and GameTooltip.SetHyperlink and pcall(GameTooltip.SetHyperlink, GameTooltip, link:match("|H(.-)|h") or link)
        if not ok and GameTooltip.SetItemByID then GameTooltip:SetItemByID(id) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    b:SetScript("OnClick", function()
        local id, link = get()
        if id then W.ShiftLink(link and link:match("item:[%-%d:]+") or id) end
    end)
end

local function build()
    local f = CreateFrame("Frame", "AngryOwlNestRollCard", UIParent)
    f:SetSize(Card.WIDTH, Card.HEIGHT)
    W.Box(f, "surface", "gold", "md")
    Card.Movable(f, "rollCardAt", "TOP", 0, -190)
    local item = CreateFrame("Button", nil, f)
    item:SetPoint("TOPLEFT", 12, -12)
    item:SetPoint("RIGHT", -44, 0)
    item:SetHeight(40)
    f.icon = item:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(40, 40)
    f.icon:SetPoint("LEFT")
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.name = W.Text(item, "title")
    f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 10, -2)
    f.name:SetPoint("RIGHT")
    f.why = W.Text(item, "body", "inkMuted")
    f.why:SetPoint("BOTTOMLEFT", f.icon, "BOTTOMRIGHT", 10, 2)
    f.why:SetPoint("RIGHT")
    Card.ItemButton(item, function()
        local r = ns.LootRolls.Current()
        if r then return r.item, r.link end
    end)
    -- The item takes the mouse: the card still drags by it.
    item:RegisterForDrag("LeftButton")
    item:SetScript("OnDragStart", function() f:StartMoving() end)
    item:SetScript("OnDragStop", function() local stop = f:GetScript("OnDragStop"); if stop then stop(f) end end)
    f.left = W.Text(f, "title", "gold", "RIGHT")
    f.left:SetPoint("TOPRIGHT", -12, -14)
    f.bar = Card.TimeBar(f)
    f.bar:SetPoint("TOPLEFT", 12, -60)
    f.bar:SetPoint("RIGHT", -12, 0)
    f.bar.onTick = function(n) f.left:SetText(n > 0 and tostring(n) or "") end
    f.buttons = {}
    for i = 1, 2 do
        local b = W.Button(f, "", "primary", function(self) ns.LootRolls.Roll(self.max) end)
        b:SetSize(120, 30)
        f.buttons[i] = b
    end
    f.pass = W.Button(f, L["Pass"], "ghost", function() ns.LootRolls.Pass() end)
    f.pass:SetSize(80, 30)
    f.pass:SetPoint("BOTTOMRIGHT", -12, 12)
    f.pass.tooltip = L["You don't want it. The roll ends sooner when everyone answered."]
    f.state = W.Text(f, "heading", "goldBright", "CENTER")
    f.state:SetPoint("BOTTOMLEFT", 12, 18)
    f.state:SetPoint("RIGHT", -12, 0)
    f:Hide()
    return f
end

function Card.Refresh()
    local r = ns.LootRolls.Current()
    if not r or (ns.Store.Settings().rollCard == false and not r.demo) then
        if frame then frame:Hide() end
        return
    end
    local new = not (frame and frame:IsShown() and frame.id == r.id)
    frame = frame or build()
    local f = frame
    f.id = r.id
    local name, icon, quality = ns.LootList.ItemInfo(r.item)
    f.icon:SetTexture(icon)
    f.name:SetText(name)
    f.name:SetTextColor(Theme.QualityColor(quality))
    f.why:SetText(L[WHY[r.mode] or ""])
    local open = not (r.rolled or r.over)
    local n = #r.buttons
    for i, b in ipairs(f.buttons) do
        local def = r.buttons[i]
        b:SetShown(open and def ~= nil)
        if def then
            b.max = def[2]
            b.label:SetText(L[LABEL[def[1]]])
            b:SetSize(n == 1 and 264 or 128, 30)
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", 12 + (i - 1) * 136, 12)
        end
    end
    f.pass:SetShown(open)
    f.state:SetShown(not open)
    if r.over then
        local me = r.winner and ns.MasterLoot.SameName(r.winner, ns.Transport.MyKey() or "")
        local roll = ns.MasterLoot.RollText(r.roll or 0, r.bonus)
        f.state:SetText(not r.winner and L["Nobody rolled."] or me and string.format(L["You win with %s!"], roll)
            or string.format(L["%s wins with %s."], r.winner, roll))
        f.left:SetText("")
        f.bar:Hide()
    else
        if r.rolled then
            f.state:SetText(r.rolled == true and L["Rolling..."] or string.format(L["You rolled %d. Waiting for the others..."], r.rolled))
        end
        f.bar:Run(r.endsAt, r.seconds)
    end
    f:Show()
    if new and PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_QUEST_LIST_COMPLETE or SOUNDKIT.READY_CHECK) end
end
function Card.Frame() return frame end

ns.Bus.On("LootRolls.Changed", function() W.Safe(Card.Refresh)() end)
ns.Bus.On("GET_ITEM_INFO_RECEIVED", function() if frame and frame:IsShown() then ns.Coalesce("rollcard", 0.2, Card.Refresh) end end)
