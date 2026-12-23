-- Frames that know where they are: the tests' stand-in for the game's layout engine.
-- Anchors, sizes, scroll areas and text are resolved to real rectangles, so a test can tell whether a
-- button is visible at a given window size (Kawa 2026-12-23: Post was hidden under the scroll of its form).
-- Text widths are estimated from the font size: right to about 10 %.
local Frames = {}
local gen = 0                      -- goes up at each change: the rectangles are worked out again
local all, scripted = {}, {}
Frames.all = all

local M = {}
local meta = { __index = function(t, k)
    if M[k] then return M[k] end
    -- Any other widget method does nothing; a missing field is nil, as on a real frame.
    if type(k) == "string" and k:find("^%u") and not k:find("^ScrollBar") then return function() end end
end }
local function new(kind, parent)
    local o = setmetatable({ _kind = kind, _parent = parent, _shown = true, _anch = {}, _kids = {}, _regions = {},
        _text = "", _size = 13, _scroll = 0 }, meta)
    all[#all + 1] = o
    o._order = #all
    return o
end
local function touch() gen = gen + 1 end

local XS = { LEFT = "l", RIGHT = "r", TOPLEFT = "l", BOTTOMLEFT = "l", TOPRIGHT = "r", BOTTOMRIGHT = "r" }
local YS = { TOP = "t", BOTTOM = "b", TOPLEFT = "t", TOPRIGHT = "t", BOTTOMLEFT = "b", BOTTOMRIGHT = "b" }

----------------------------------------------------------------------
-- Text
----------------------------------------------------------------------
function Frames.Plain(s)
    return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", "")
        :gsub("|H.-|h", ""):gsub("|h", ""):gsub("|T.-|t", "##"))
end
local function charW(o) return o._size * ((o._font or ""):find("ARIALN") and 0.45 or 0.56) end
local function letters(s) return #(s:gsub("[\128-\191]", "")) end
local function naturalW(o)
    local w = 0
    for line in (Frames.Plain(o._text) .. "\n"):gmatch("(.-)\n") do w = math.max(w, letters(line) * charW(o)) end
    return w
end
local function textH(o, width)
    local n = 0
    for line in (Frames.Plain(o._text) .. "\n"):gmatch("(.-)\n") do
        local w = letters(line) * charW(o)
        n = n + ((o._wrap and width and width > 0) and math.max(1, math.ceil(w / width)) or 1)
    end
    if o._text == "" then return 0 end
    return n * o._size * 1.15 + (n - 1) * (o._spacing or 0)
end

----------------------------------------------------------------------
-- Rectangles: l, b, r, t (y goes up), or nil when not placed
----------------------------------------------------------------------
local function rect(o)
    if o._gen == gen then return o._rect end
    if o._busy then return nil end
    o._busy = true
    local res
    if o._root then
        res = { l = 0, b = 0, r = o._w, t = o._h }
    elseif o._scroller then
        local s = rect(o._scroller)
        if s then
            res = { l = s.l, t = s.t + o._scroller._scroll }
            local w = o._w or 0
            res.r = res.l + w
            res.b = res.t - (o._h or (o._multi and textH(o, w)) or 0)
        end
    else
        local e = {}
        for _, a in ipairs(o._anch) do
            local p = rect(a.rel)
            if p then
                local rx = XS[a.relPoint] and p[XS[a.relPoint]] or (p.l + p.r) / 2
                local ry = YS[a.relPoint] and p[YS[a.relPoint]] or (p.t + p.b) / 2
                -- Two anchors on one line: the first one counts (LEFT to an icon, then RIGHT of the card).
                local kx, ky = XS[a.point] or "cx", YS[a.point] or "cy"
                e[kx] = e[kx] or rx + a.x
                e[ky] = e[ky] or ry + a.y
            end
        end
        if next(e) then
            local isText = o._kind == "FontString"
            local w = (e.l and e.r) and e.r - e.l or o._w or (isText and naturalW(o)) or (e.cx and e.l and 2 * (e.cx - e.l))
                or (e.cx and e.r and 2 * (e.r - e.cx)) or 0
            local h = (e.t and e.b) and e.t - e.b or o._h or ((isText or o._multi) and textH(o, w)) or (e.cy and e.t and 2 * (e.t - e.cy))
                or (e.cy and e.b and 2 * (e.cy - e.b)) or 0
            local l = e.l or (e.r and e.r - w) or (e.cx - w / 2)
            local t = e.t or (e.b and e.b + h) or (e.cy + h / 2)
            res = { l = l, r = l + w, t = t, b = t - h }
        end
    end
    o._busy = nil
    o._gen, o._rect = gen, res
    return res
end
Frames.Rect = rect

function Frames.Visible(o)
    while o do
        if not o._shown then return false end
        o = o._parent
    end
    return true
end

----------------------------------------------------------------------
-- Scripts
----------------------------------------------------------------------
local function fire(o, what, ...)
    local fn, hooks = o._scripts and o._scripts[what], o._hooks and o._hooks[what]
    if fn then fn(o, ...) end
    for _, h in ipairs(hooks or {}) do h(o, ...) end
end
Frames.Fire = fire
function M.SetScript(o, what, fn)
    o._scripts = o._scripts or {}
    o._scripts[what] = fn
    scripted[o] = true
end
function M.GetScript(o, what) return o._scripts and o._scripts[what] end
function M.HookScript(o, what, fn)
    o._hooks = o._hooks or {}
    o._hooks[what] = o._hooks[what] or {}
    table.insert(o._hooks[what], fn)
    scripted[o] = true
end
local function ordered()
    local list = {}
    for o in pairs(scripted) do list[#list + 1] = o end
    table.sort(list, function(a, b) return a._order < b._order end)
    return list
end
local function visibility()
    for _, o in ipairs(ordered()) do
        if (o._scripts and (o._scripts.OnShow or o._scripts.OnHide)) or (o._hooks and (o._hooks.OnShow or o._hooks.OnHide)) then
            local v = Frames.Visible(o)
            if o._wasVisible ~= v then
                local first = o._wasVisible == nil
                o._wasVisible = v
                if v then fire(o, "OnShow") elseif not first then fire(o, "OnHide") end
            end
        end
    end
end
-- Tell the frames whose size changed, until nothing moves any more.
function Frames.Settle()
    for _ = 1, 8 do
        local moved = false
        for _, o in ipairs(ordered()) do
            if (o._scripts and o._scripts.OnSizeChanged or o._hooks and o._hooks.OnSizeChanged) and Frames.Visible(o) then
                local r = rect(o)
                if r then
                    local key = string.format("%.1f %.1f", r.r - r.l, r.t - r.b)
                    if key ~= o._lastSize then
                        o._lastSize = key
                        moved = true
                        fire(o, "OnSizeChanged", r.r - r.l, r.t - r.b)
                    end
                end
            end
        end
        if not moved then return end
    end
end

----------------------------------------------------------------------
-- Widget methods
----------------------------------------------------------------------
function M.SetSize(o, w, h) o._w, o._h = w, h; touch() end
function M.SetWidth(o, w) o._w = w; touch() end
function M.SetHeight(o, h) o._h = h; touch() end
function M.GetWidth(o) local r = rect(o); return r and r.r - r.l or o._w or 0 end
function M.GetHeight(o) local r = rect(o); return r and r.t - r.b or o._h or 0 end
function M.GetSize(o) return o:GetWidth(), o:GetHeight() end
function M.GetLeft(o) local r = rect(o); return r and r.l end
function M.GetRight(o) local r = rect(o); return r and r.r end
function M.GetTop(o) local r = rect(o); return r and r.t end
function M.GetBottom(o) local r = rect(o); return r and r.b end
function M.GetCenter(o) local r = rect(o); if r then return (r.l + r.r) / 2, (r.t + r.b) / 2 end end
function M.SetPoint(o, point, a, b, c, d)
    local rel, relPoint, x, y
    if type(a) == "number" then x, y = a, b
    elseif type(b) == "number" then rel, x, y = a, b, c
    else rel, relPoint, x, y = a, b, c, d end
    rel = rel or o._parent
    relPoint = relPoint or point
    assert(XS[point] or YS[point] or point == "CENTER", "bad point " .. tostring(point))
    assert(rel ~= o, "anchored to itself")
    local new_ = { point = point, rel = rel, relPoint = relPoint, x = x or 0, y = y or 0 }
    for i, an in ipairs(o._anch) do if an.point == point then o._anch[i] = new_; touch(); return end end
    o._anch[#o._anch + 1] = new_
    touch()
end
function M.SetAllPoints(o, rel)
    rel = type(rel) == "table" and rel or o._parent
    o._anch = {}
    o:SetPoint("TOPLEFT", rel, "TOPLEFT", 0, 0)
    o:SetPoint("BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0)
end
function M.ClearAllPoints(o) o._anch = {}; touch() end
function M.GetPoint(o)
    local a = o._anch[1]
    if a then return a.point, a.rel, a.relPoint, a.x, a.y end
end
function M.SetParent(o, p)
    if o._parent then for i, k in ipairs(o._parent._kids) do if k == o then table.remove(o._parent._kids, i) break end end end
    o._parent = p
    if p then p._kids[#p._kids + 1] = o end
    touch()
end
function M.GetParent(o) return o._parent end
function M.GetChildren(o) return unpack(o._kids) end
function M.Show(o) if not o._shown then o._shown = true; touch(); visibility() end end
function M.Hide(o) if o._shown then o._shown = false; touch(); visibility() end end
function M.SetShown(o, on) if on then o:Show() else o:Hide() end end
function M.IsShown(o) return o._shown end
function M.IsVisible(o) return Frames.Visible(o) end
function M.IsOwned() return false end
function M.GetScale() return 1 end
function M.GetEffectiveScale() return 1 end
function M.GetFrameLevel(o) return o._level or 1 end
function M.SetFrameLevel(o, n) o._level = n end
function M.SetFrameStrata(o, s) o._strata = s end
function M.SetAlpha(o, a) o._alpha = a end
function M.SetTexture(o, t) o._tex = t end
function M.SetVertexColor(o, r, g, b, a) o._color = { r, g, b, a } end
function M.SetTextColor(o, r, g, b) o._color = { r, g, b } end
function M.SetFont(o, f, size) o._font, o._size = f, size or 13; touch() end
function M.SetSpacing(o, n) o._spacing = n; touch() end
function M.SetWordWrap(o, on) o._wrap = on; touch() end
function M.SetJustifyH(o, j) o._just = j end
function M.SetMultiLine(o, on) o._multi, o._wrap = on, on; touch() end
function M.SetText(o, s)
    o._text = tostring(s or "")
    touch()
    if o._scripts and o._scripts.OnTextChanged then fire(o, "OnTextChanged", false) end
end
function M.GetText(o) return o._text end
function M.GetStringWidth(o) return naturalW(o) end
function M.GetStringHeight(o) return textH(o, o:GetWidth()) end
function M.SetScrollChild(o, c) c:SetParent(o); c._scroller = o; touch() end
function M.SetVerticalScroll(o, y) o._scroll = y; touch() end
function M.GetVerticalScroll(o) return o._scroll end
local function region(kind)
    return function(o)
        local r = new(kind, o)
        o._regions[#o._regions + 1] = r
        return r
    end
end
M.CreateTexture, M.CreateFontString, M.CreateMaskTexture = region("Texture"), region("FontString"), region("Mask")

function Frames.Create(kind, parent)
    local f = new(kind, parent)
    if parent then parent._kids[#parent._kids + 1] = f end
    return f
end
function Frames.Root(w, h)
    local r = new("Frame")
    r._root, r._w, r._h = true, w, h
    return r
end
return Frames
