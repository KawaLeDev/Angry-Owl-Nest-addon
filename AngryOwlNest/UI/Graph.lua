----------------------------------------------------------------------
-- Angry Owl Nest - W.Graph: a curve in a card (Kawa 2026-12-23)
-- Black glass card: title, a readout line, the gold curve (its area lightly
-- filled) and, when there is one, an old curve as grey dashes. Hover: a line
-- follows the mouse and the readout tells the exact numbers. Drawn with plain
-- textures, laid out again when the card's size changes.
--   g:Draw{ icon, title, max = x at the right edge, step = x label step,
--           xName, top = y at the top (share), fn = f(x) -> share,
--           old = f(x), legend = { new, old }, read = f(x) -> text, start = x }
----------------------------------------------------------------------
local _, ns = ...
local Theme, W = ns.Theme, ns.Widgets

-- 17265 -> "17,265".
function W.Num(n)
    local s = tostring(math.floor(n + 0.5))
    while true do
        local k
        s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
        if k == 0 then return s end
    end
end

W.GRAPH_H = 300
local LEFT, RIGHT, TOP, BOTTOM = 52, 18, 84, 42
local COL = 3                       -- one column of the curve, in pixels

function W.Graph(parent)
    local g = W.Card(parent)
    g:EnableMouse(true)
    g.icon = g:CreateTexture(nil, "ARTWORK")
    g.icon:SetSize(20, 20)
    g.icon:SetPoint("TOPLEFT", 12, -10)
    g.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    g.head = W.Text(g, "heading", "gold")
    g.head:SetPoint("LEFT", g.icon, "RIGHT", 8, 0)
    g.head:SetPoint("RIGHT", -12, 0)
    g.read = W.Text(g, "body", "ink")
    g.read:SetPoint("TOPLEFT", 12, -38)
    g.read:SetPoint("RIGHT", -12, 0)
    g.legend = W.Text(g, "small", "ink")
    g.legend:SetPoint("TOPLEFT", 12, -58)
    g.legend:SetPoint("RIGHT", -12, 0)
    g.xName = W.Text(g, "small", "inkMuted", "CENTER")
    g.xName:SetPoint("BOTTOM", 0, 8)
    -- The drawing area.
    local plot = CreateFrame("Frame", nil, g)
    plot:SetPoint("TOPLEFT", LEFT, -TOP)
    plot:SetPoint("BOTTOMRIGHT", -RIGHT, BOTTOM)
    g.plot = plot

    local pools, used = {}, {}
    local function tex(kind, layer, color, alpha)
        pools[kind] = pools[kind] or {}
        used[kind] = (used[kind] or 0) + 1
        local t = pools[kind][used[kind]]
        if not t then
            t = plot:CreateTexture(nil, layer)
            t:SetTexture(Theme.WHITE)
            local r, gr, b = Theme.Color(color)
            t:SetVertexColor(r, gr, b, alpha or 1)
            pools[kind][used[kind]] = t
        end
        t:ClearAllPoints()
        t:Show()
        return t
    end
    local function label(i)
        pools.label = pools.label or {}
        local s = pools.label[i]
        if not s then s = W.Text(plot, "small", "inkMuted"); pools.label[i] = s end
        s:ClearAllPoints()
        s:Show()
        return s
    end
    local cursor = plot:CreateTexture(nil, "OVERLAY")
    cursor:SetTexture(Theme.WHITE)
    cursor:SetVertexColor(Theme.Color("goldBright"))
    cursor:SetWidth(1)

    -- The readout and its line at x.
    function g:At(x)
        local d = self.def
        if not d then return end
        x = math.max(0, math.min(d.max, x))
        self.x = x
        self.read:SetText(d.read(x))
        cursor:ClearAllPoints()
        cursor:SetPoint("BOTTOM", plot, "BOTTOMLEFT", x / d.max * (plot:GetWidth() or 0), 0)
        cursor:SetHeight(math.max(1, plot:GetHeight() or 1))
    end

    local function layout()
        local d = g.def
        local w, h = plot:GetWidth() or 0, plot:GetHeight() or 0
        if not d or w < 60 or h < 40 then return end
        for k in pairs(used) do used[k] = 0 end
        local n = 0
        -- Y: a quiet line and a percentage every 25 %.
        for pct = 0, math.floor(d.top * 100), 25 do
            local y = pct / 100 / d.top * h
            local line = tex("grid", "BACKGROUND", "inkMuted", pct == 0 and 0.6 or 0.2)
            line:SetPoint("BOTTOMLEFT", 0, y)
            line:SetSize(w, 1)
            n = n + 1
            local s = label(n)
            s:SetPoint("RIGHT", plot, "BOTTOMLEFT", -6, y)
            s:SetText(pct .. "%")
        end
        for x = 0, d.max, d.step do
            n = n + 1
            local s = label(n)
            s:SetPoint("TOP", plot, "BOTTOMLEFT", x / d.max * w, -4)
            s:SetText(W.Num(x))
        end
        local cols = math.floor(w / COL)
        local last, lastOld
        for i = 0, cols - 1 do
            local x = (i + 0.5) / cols * d.max
            local px = i * COL
            local y = d.fn(x) / d.top * h
            local area = tex("area", "BORDER", "gold", 0.16)
            area:SetPoint("BOTTOMLEFT", px, 0)
            area:SetSize(COL, math.max(1, y))
            local rise = y - (last or 0)
            local cap = tex("cap", "ARTWORK", "gold")
            cap:SetPoint("BOTTOMLEFT", px, math.max(0, y - math.max(2, rise)))
            cap:SetSize(COL, math.max(2, rise))
            last = y
            if d.old then
                local oy = d.old(x) / d.top * h
                local up = math.max(2, oy - (lastOld or oy))
                lastOld = oy
                if i % 4 < 2 then
                    local dash = tex("old", "ARTWORK", "inkMuted")
                    dash:SetPoint("BOTTOMLEFT", px, math.max(0, oy - up))
                    dash:SetSize(COL, up)
                end
            end
        end
        for kind, list in pairs(pools) do
            for i = (kind == "label" and n or used[kind] or 0) + 1, #list do list[i]:Hide() end
        end
        g:At(g.x or d.start or 0)
    end
    plot:SetScript("OnSizeChanged", layout)

    function g:Draw(def)
        if self.def ~= def then self.x = nil end
        self.def = def
        self.icon:SetTexture(def.icon)
        self.head:SetText(def.title)
        self.xName:SetText(def.xName)
        local swatch = "|T" .. Theme.WHITE .. ":3:18:0:0:8:8:0:8:0:8:%s|t  "
        self.legend:SetText(def.legend and (swatch:format("205:159:67") .. def.legend[1] .. "        "
            .. swatch:format("163:156:140") .. def.legend[2]) or "")
        layout()
    end
    g:SetScript("OnUpdate", function(self)
        if not self.def or not self:IsMouseOver() then return end
        local w, left = plot:GetWidth() or 0, plot:GetLeft()
        local scale = plot:GetEffectiveScale() or 1
        if w <= 0 or not left or scale <= 0 then return end
        local mx = (GetCursorPosition()) / scale - left
        if mx < -8 or mx > w + 8 or mx == self.mx then return end
        self.mx = mx
        self:At(mx / w * self.def.max)
    end)
    return g
end
