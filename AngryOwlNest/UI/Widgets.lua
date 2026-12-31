----------------------------------------------------------------------
-- Angry Owl Nest - Widgets
-- The few building blocks every section uses. All flat: a fill, a one-pixel
-- border, text. Nothing here knows about guild data.
----------------------------------------------------------------------
local _, ns = ...
local Theme = ns.Theme
local W = {}
ns.Widgets = W

local WHITE = Theme.WHITE

-- A solid fill on a frame.
function W.Fill(frame, color, layer)
    local t = frame:CreateTexture(nil, layer or "BACKGROUND")
    t:SetTexture(WHITE)
    t:SetVertexColor(Theme.Color(color))
    t:SetAllPoints()
    return t
end

----------------------------------------------------------------------
-- Rounded shapes. A white rounded square (Media/Round*.tga) or its 1-pixel
-- outline (Media/Ring*.tga), stretched with texture slicing so the corners
-- keep their size. Radius: "sm" 4, "md" 8, "lg" 16. Falls back to square
-- corners if the client has no slicing, or if the player turned them off.
----------------------------------------------------------------------
local RADIUS = { sm = 4, md = 8, lg = 16 }
local MEDIA = "Interface\\AddOns\\AngryOwlNest\\Media\\"

function W.Rounded()
    local s = ns.Store and ns.Store.Settings and ns.Store.Settings()
    return not (s and s.round == false)
end

local function slice(t, file, r)
    if not (W.Rounded() and t.SetTextureSliceMargins) then return false end
    t:SetTexture(MEDIA .. file .. r .. ".tga")
    t:SetTextureSliceMargins(r, r, r, r)
    local mode = Enum and Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched
    if mode and t.SetTextureSliceMode then t:SetTextureSliceMode(mode) end
    return true
end

-- A rounded fill (or square, see above).
function W.Surface(frame, color, radius, layer)
    local t = frame:CreateTexture(nil, layer or "BACKGROUND")
    if not slice(t, "Round", RADIUS[radius or "md"] or 8) then t:SetTexture(WHITE) end
    t:SetVertexColor(Theme.Color(color))
    t:SetAllPoints()
    return t
end

-- A rounded fill with its outline: the look of every panel, button and field.
-- frame:SetBorderColor(name) recolours the outline.
function W.Box(frame, fill, border, radius)
    local bg = W.Surface(frame, fill, radius)
    W.Border(frame, border, radius)
    return bg
end

-- A one-pixel border around a frame. Rounded when `radius` is given.
function W.Border(frame, color, radius)
    if radius then
        local t = frame:CreateTexture(nil, "BORDER")
        if slice(t, "Ring", RADIUS[radius] or 8) then
            t:SetVertexColor(Theme.Color(color or "line"))
            t:SetAllPoints()
            function frame:SetBorderColor(name) t:SetVertexColor(Theme.Color(name)) end
            return { t }
        end
        t:Hide()
    end
    local edges = {}
    local function line(p1, p2, horizontal)
        local t = frame:CreateTexture(nil, "BORDER")
        t:SetTexture(WHITE)
        t:SetVertexColor(Theme.Color(color or "line"))
        t:SetPoint(p1)
        t:SetPoint(p2)
        if horizontal then t:SetHeight(1) else t:SetWidth(1) end
        edges[#edges + 1] = t
    end
    line("TOPLEFT", "TOPRIGHT", true)
    line("BOTTOMLEFT", "BOTTOMRIGHT", true)
    line("TOPLEFT", "BOTTOMLEFT", false)
    line("TOPRIGHT", "BOTTOMRIGHT", false)
    function frame:SetBorderColor(name)
        for _, e in ipairs(edges) do e:SetVertexColor(Theme.Color(name)) end
    end
    return edges
end

-- A panel: gold glass (see-through, gold tint) with a fine gold outline,
-- rounded (Kawa 2026-12-11). "surfaceRaised" panels get the glass too.
function W.Panel(parent, color)
    local f = CreateFrame("Frame", nil, parent)
    if color == nil or color == "surfaceRaised" then color = "panel" end
    f.bg = W.Box(f, color, "lineGold", "md")
    return f
end

-- A card (docs/UI.md 5): black glass with the thin gold line, for a list or a block
-- that would otherwise float on the bare page. Put the content 8 px inside it.
function W.Card(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.bg = W.Box(f, "glass", "lineGold", "md")
    return f
end

-- The page's one Save, in a thin card that stays under the scroll area (docs/UI.md 4b, Kawa
-- 2026-12-23): what is above scrolls, the bar never does. bar.save, bar.state (the text beside it).
-- Anchor the scroll area's bottom to the bar's top, so nothing slides under it.
function W.ActionBar(parent, text, onClick)
    local bar = W.Card(parent)
    bar:SetHeight(46)
    bar.actionBar = true
    bar.save = W.Button(bar, text, "primary", onClick)
    bar.save:SetSize(170, 28)
    bar.save:SetPoint("LEFT", 10, 0)
    bar.state = W.Text(bar, "small", "inkMuted")
    bar.state:SetPoint("LEFT", bar.save, "RIGHT", 12, 0)
    bar.state:SetPoint("RIGHT", -10, 0)
    return bar
end

-- A card with its game icon and title (same look as GuideReader.Stack:Card), for forms in a Stack.
function W.IconCard(parent, icon, title)
    local c, pad = W.Card(parent), 12
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(20, 20)
    c.icon:SetPoint("TOPLEFT", pad, -pad + 2)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.icon:SetTexture("Interface\\Icons\\" .. icon)
    c.title = W.Text(c, "heading", "gold")
    c.title:SetPoint("LEFT", c.icon, "RIGHT", 8, 0)
    c.title:SetText(title)
    return c
end

-- [-]  5 %  [+] : a picker, never a text box (docs/UI.md 4). step(dir) is called on a click.
function W.Stepper(parent, step)
    local p = { minus = W.Button(parent, "-", "ghost", function() step(-1) end),
        value = W.Text(parent, "title", "goldBright", "CENTER"),
        plus = W.Button(parent, "+", "ghost", function() step(1) end) }
    p.minus:SetSize(24, 24)
    p.plus:SetSize(24, 24)
    p.value:SetWidth(70)
    p.value:SetPoint("LEFT", p.minus, "RIGHT", 2, 0)
    p.plus:SetPoint("LEFT", p.value, "RIGHT", 2, 0)
    return p
end

-- A cover over the whole window until its Close button is clicked (guild news D56, orders
-- D126): owl, small heading, big title (f.title), gold line (f.rule), f.close.
function W.Cover(win, kickerText, onClose)
    local f = CreateFrame("Frame", nil, win)
    f:SetPoint("TOPLEFT", 8, -8)
    f:SetPoint("BOTTOMRIGHT", -8, 8)
    f:SetFrameLevel((win:GetFrameLevel() or 1) + 60)
    f:EnableMouse(true)                       -- the panel underneath cannot be clicked
    if f.EnableMouseWheel then f:EnableMouseWheel(true) end
    W.Box(f, "surface", "gold", "lg")
    local owl = f:CreateTexture(nil, "ARTWORK")
    owl:SetTexture(ns.Brand.emblem)
    owl:SetSize(64, 64)
    owl:SetPoint("TOP", 0, -24)
    local kicker = W.Text(f, "label", "goldPale", "CENTER")
    kicker:SetPoint("TOP", owl, "BOTTOM", 0, -6)
    kicker:SetText(kickerText)
    f.title = W.Text(f, "display", "gold", "CENTER")
    f.title:SetPoint("TOP", kicker, "BOTTOM", 0, -6)
    f.title:SetPoint("LEFT", 40, 0)
    f.title:SetPoint("RIGHT", -40, 0)
    f.rule = W.Rule(f, "gold")
    f.rule:SetPoint("TOP", f.title, "BOTTOM", 0, -12)
    f.rule:SetWidth(420)
    f.close = W.Button(f, ns.L["Close"], "primary", function()
        f:Hide()
        onClose()
    end)
    f.close:SetSize(240, 34)
    f.close:SetPoint("BOTTOM", 0, 24)
    f:Hide()
    return f
end

-- Put a control (a search box, or a row of controls from `first` to `last`)
-- in a small card hugging it, `pad` px around (docs/UI.md 5, Kawa 2026-12-14).
-- The controls move into the card; showing or hiding `first` shows or hides
-- the whole card. Anchor the controls first, then call this.
function W.InCard(first, pad, last, ...)
    pad = pad or 6
    local parent = first:GetParent()
    local c = W.Card(parent)
    c:SetPoint("TOPLEFT", first, "TOPLEFT", -pad, pad)
    c:SetPoint("BOTTOMRIGHT", last or first, "BOTTOMRIGHT", pad, -pad)
    if c.SetFrameLevel and parent and parent.GetFrameLevel then c:SetFrameLevel(parent:GetFrameLevel() or 1) end
    for _, f in ipairs({ first, last, ... }) do f:SetParent(c) end
    function first:Show() c:Show() end
    function first:Hide() c:Hide() end
    function first:SetShown(on) c:SetShown(on) end
    first.card = c
    return c
end

-- A tick box in front of a button text (docs/UI.md 8): the game's own check box
-- textures, the same look everywhere instead of "[x]" typed in the text.
local TICK_ON = "|TInterface\\Buttons\\UI-CheckBox-Check:16:16|t "
local TICK_OFF = "|TInterface\\Buttons\\UI-CheckBox-Up:16:16|t "
function W.Tick(on, text) return (on and TICK_ON or TICK_OFF) .. (text or "") end

-- Work in progress (Kawa 2026-12-15, docs/UI.md 8): ONE icon for everything
-- not finished yet: a page, a menu entry, a column button. W.WipIcon(size) is
-- the inline icon for a text; W.WorkInProgress(parent, text) the gold card a
-- page shows instead of its content; IconColumn items take `wip = true`.
W.WIP_ICON = "Interface\\Icons\\INV_Misc_Wrench_01"

-- The guild's Discord links in the window's header, so on every page (Kawa 2026-12-31, D160):
-- icon, then one line per link with its own "Copy link" (an addon cannot open a web page).
-- block:Fill(lines): lines = { { label = "Members", url = link or nil, tip = "..." }, ... };
-- a line without a link is left out. No link at all: the block hides.
W.DISCORD_ICON = "Interface\\Icons\\INV_Letter_15"
W.DISCORD_W, W.DISCORD_ROW = 400, 24
function W.DiscordLinks(parent)
    local c = CreateFrame("Frame", nil, parent)
    c:SetSize(W.DISCORD_W, W.DISCORD_ROW)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(20, 20)
    c.icon:SetPoint("LEFT", 0, 0)
    c.icon:SetTexture(W.DISCORD_ICON)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.rows = {}
    local function row(i)
        local r = c.rows[i]
        if r then return r end
        r = CreateFrame("Frame", nil, c)
        r:SetHeight(W.DISCORD_ROW)
        r:SetPoint("TOPLEFT", 28, -(i - 1) * W.DISCORD_ROW)
        r:SetPoint("RIGHT", 0, 0)
        r.label = W.Text(r, "small", "gold")
        r.label:SetPoint("LEFT", 0, 0)
        r.label:SetWidth(104)
        r.label:SetJustifyH("LEFT")
        r.label:SetWordWrap(false)
        r.copy = W.Button(r, ns.L["Copy link"], "ghost", function()
            if not r.url then return end
            W.CopyWindow(nil, ns.L["Guild Discord"] .. ": " .. (r.labelText or ""), r.url,
                ns.L["The link is selected: Ctrl+C to copy it, then paste it in your web browser or in Discord (Join a server)."])
        end)
        r.copy:SetSize(84, 22)
        r.copy:SetPoint("RIGHT", 0, 0)
        r.copy.always = true                        -- tests/layout.lua: on screen on every page
        r.link = W.Text(r, "small", "goldPale")
        r.link:SetPoint("LEFT", r.label, "RIGHT", 6, 0)
        r.link:SetPoint("RIGHT", r.copy, "LEFT", -8, 0)
        r.link:SetJustifyH("LEFT")
        r.link:SetWordWrap(false)
        c.rows[i] = r
        return r
    end
    function c:Fill(lines)
        local n = 0
        for _, l in ipairs(lines or {}) do
            if l.url then
                n = n + 1
                local r = row(n)
                r.url, r.labelText, r.copy.tooltip = l.url, l.label, l.tip
                r.label:SetText(l.label or "")
                r.link:SetText((l.url:gsub("^https://", "")))
                r:Show()
            end
        end
        for i = n + 1, #self.rows do self.rows[i]:Hide() end
        self:SetHeight(math.max(1, n) * W.DISCORD_ROW)
        self:SetShown(n > 0)
    end
    c:Hide()
    return c
end
function W.WipIcon(size)
    size = size or 14
    return "|T" .. W.WIP_ICON .. ":" .. size .. ":" .. size .. ":0:0:64:64:5:59:5:59|t"
end
-- A bar inside a text: gold part = pct (0-100), dark part = the rest, always
-- the same total width so the bars line up. color = "r:g:b" for another fill.
W.TEXT_BAR_W = 140
function W.TextBar(pct, color)
    local all = W.TEXT_BAR_W
    local fill = math.min(all, math.floor(all * pct / 100 + 0.5))
    if pct > 0 and fill < 2 then fill = 2 end
    local out = ""
    if fill > 0 then out = "|TInterface\\Buttons\\WHITE8X8:10:" .. fill .. ":0:0:8:8:0:8:0:8:" .. (color or "205:159:67") .. "|t" end
    if all - fill > 0 then out = out .. "|TInterface\\Buttons\\WHITE8X8:10:" .. (all - fill) .. ":0:0:8:8:0:8:0:8:58:50:38|t" end
    return out
end

function W.WorkInProgress(parent, text)
    local c = W.Card(parent)
    c:SetHeight(84)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(32, 32)
    c.icon:SetPoint("TOPLEFT", 14, -14)
    c.icon:SetTexture(W.WIP_ICON)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.title = W.Text(c, "heading", "gold")
    c.title:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 10, 0)
    c.title:SetText(ns.L["WORK IN PROGRESS"])
    c.text = W.Text(c, "body", "ink")
    c.text:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -4)
    c.text:SetPoint("RIGHT", -14, 0)
    c.text:SetJustifyH("LEFT")
    c.text:SetWordWrap(true)
    function c:SetText(t) self.text:SetText(t or "") end
    c:SetText(text)
    return c
end

-- A horizontal rule that fades out at both ends (Media/Rule.tga), softer
-- than a hard line. Anchor it like any texture.
function W.Rule(parent, color)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetTexture(W.Rounded() and (MEDIA .. "Rule.tga") or WHITE)
    t:SetVertexColor(Theme.Color(color or "line"))
    t:SetHeight(1)
    return t
end

-- Text. style: "display" | "title" | "heading" | "body" | "small" | "label"
function W.Text(parent, style, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    local font = (style == "display") and Theme.FONT_DISPLAY
        or ((style == "title" or style == "heading" or style == "label") and Theme.FONT_HEADING)
        or Theme.FONT_BODY
    fs:SetFont(font, Theme.SIZE[style] or Theme.SIZE.body, "")
    fs:SetTextColor(Theme.Color(color or "ink"))
    fs:SetJustifyH(justify or "LEFT")
    fs:SetJustifyV("MIDDLE")
    fs:SetWordWrap(false)
    return fs
end

-- A button. kind: "primary" (gold) | "ghost" (outlined) | "nav" (sidebar)
function W.Button(parent, text, kind, onClick)
    kind = kind or "ghost"
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(kind == "nav" and W.NAV_H or 24)
    -- Every button is a rounded box. Nav buttons (the sidebar): dark box, white
    -- centred text; hovered or selected, the outline and the text turn gold.
    local bg = W.Box(b, (kind == "primary" and "gold") or (kind == "nav" and "surface") or "surfaceRaised",
        (kind == "primary" and "goldBright") or (kind == "nav" and "bronze") or "line", "md")
    if kind == "nav" then bg:SetAlpha(0.75) end
    local label = W.Text(b, kind == "nav" and "heading" or "body", kind == "primary" and "onGold" or "ink", "CENTER")
    label:SetPoint("LEFT", 8, 0)
    label:SetPoint("RIGHT", -8, 0)
    label:SetText(text)
    b.label, b.bg, b.kind = label, bg, kind
    -- Ghost buttons used as choices: a page marks the chosen one with
    -- SetBorderColor("gold"). That colour is remembered, so the hover
    -- outline never wipes it when the mouse leaves, and the chosen one also
    -- gets a bronze fill and bright gold text: it reads as picked at once.
    if kind ~= "nav" and kind ~= "primary" then
        local paint = b.SetBorderColor
        b.paintBorder, b.rest = paint, "line"
        function b:SetBorderColor(name)
            self.rest = name
            paint(self, name)
            local on = name == "gold"
            self.picked = on
            self.bg:SetVertexColor(Theme.Color(on and "bronze" or "surfaceRaised"))
            if not self.disabled then self.label:SetTextColor(Theme.Color(on and "goldBright" or "ink")) end
        end
    end
    b:SetScript("OnEnter", function(self)
        if self.disabled then
            -- Why it is grey, when the page says so (D155).
            if self.offTip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.offTip, 1, 1, 1, 1, true)
                GameTooltip:Show()
            end
            return
        end
        if self.kind == "primary" then self.bg:SetVertexColor(Theme.Color("goldBright"))
        elseif self.paintBorder then self.paintBorder(self, "gold")
        else self:SetBorderColor("gold") end
        if self.tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.tooltip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        if self.kind == "primary" then self.bg:SetVertexColor(Theme.Color("gold"))
        elseif self.kind == "nav" then if not self.selected then self:SetBorderColor("bronze") end
        elseif self.paintBorder then self.paintBorder(self, self.rest or "line")
        else self:SetBorderColor("line") end
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    b:SetScript("OnClick", function(self, ...)
        if self.disabled then return end
        if onClick then W.Safe(onClick)(self, ...) end
    end)
    function b:SetSelected(on)
        self.selected = on
        if self.kind == "nav" then
            self.bg:SetVertexColor(Theme.Color(on and "surfaceRaised" or "surface"))
            self.bg:SetAlpha(on and 1 or 0.75)
            self:SetBorderColor(on and "gold" or "bronze")
            self.label:SetTextColor(Theme.Color(on and "gold" or "ink"))
        elseif self.kind == "tab" then
            self.underline:SetShown(on)
            self.label:SetTextColor(Theme.Color(on and "gold" or "inkMuted"))
        end
    end
    function b:SetDisabled(off)
        self.disabled = off
        self.label:SetTextColor(Theme.Color((self.kind == "primary" and "onGold") or (off and "inkMuted")
            or (self.picked and "goldBright") or "ink"))
        self:SetAlpha(off and 0.6 or 1)
    end
    -- Save buttons confirm (D64): the label reads "Saved" for 2 seconds.
    function b:Confirm(msg)
        if not self.restLabel then self.restLabel = self.label:GetText() end
        self.label:SetText(msg or (ns.L and ns.L["Saved"]) or "Saved")
        self.confirmN = (self.confirmN or 0) + 1
        local n = self.confirmN
        ns.After(2, function()
            if self.confirmN == n and self.restLabel then
                self.label:SetText(self.restLabel)
                self.restLabel = nil
            end
        end)
    end
    return b
end

-- A tab: text with a gold underline when selected.
function W.Tab(parent, text, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(28)
    b.kind = "tab"
    local label = W.Text(b, "heading", "inkMuted", "CENTER")
    label:SetPoint("CENTER")
    label:SetText(text)
    b.label = label
    b:SetWidth(math.max(60, label:GetStringWidth() + 24))
    local u = b:CreateTexture(nil, "ARTWORK")
    u:SetTexture(WHITE)
    u:SetVertexColor(Theme.Color("gold"))
    u:SetHeight(2)
    u:SetPoint("BOTTOMLEFT", 6, 0)
    u:SetPoint("BOTTOMRIGHT", -6, 0)
    u:Hide()
    b.underline = u
    b:SetScript("OnEnter", function(self) if not self.selected then self.label:SetTextColor(Theme.Color("ink")) end end)
    b:SetScript("OnLeave", function(self) if not self.selected then self.label:SetTextColor(Theme.Color("inkMuted")) end end)
    b:SetScript("OnClick", function(self) if onClick then onClick(self) end end)
    function b:SetSelected(on)
        self.selected = on
        self.underline:SetShown(on)
        self.label:SetTextColor(Theme.Color(on and "gold" or "inkMuted"))
    end
    return b
end

-- A row of tabs; returns the bar and a function to select by key.
-- Tabs look like the sidebar buttons (dark box, gold when picked), spaced
-- and centred over the page (docs/UI.md, Kawa 2026-12-14). Hidden tabs
-- (t:Hide()) leave no gap: call bar:Layout() after showing or hiding one.
W.TAB_GAP = 10                       -- = W.NAV_GAP
-- align = "left" keeps the tabs at the left edge (inside a card); default: centred.
function W.TabBar(parent, items, onSelect, align)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(W.NAV_H + 2)
    local tabs, order = {}, {}
    local function select(key)
        for k, t in pairs(tabs) do t:SetSelected(k == key) end
        bar.selected = key
        if onSelect then onSelect(key) end
    end
    local natural = {}
    for _, item in ipairs(items) do
        local t = W.Button(bar, item.text, "nav", function() select(item.key) end)
        t:SetHeight(W.NAV_H)
        natural[item.key] = math.max(90, math.floor((t.label:GetStringWidth() or 60) + 40))
        t:SetWidth(natural[item.key])
        tabs[item.key] = t
        order[#order + 1] = item.key
    end
    bar.tabs = tabs
    -- Centre the visible tabs; too many for the width: shrink them evenly.
    function bar:Layout()
        local vis, total = {}, 0
        for _, k in ipairs(order) do
            local t = tabs[k]
            if t:IsShown() then vis[#vis + 1] = k; total = total + natural[k] end
        end
        if #vis == 0 then return end
        local w = self:GetWidth() or 0
        local gaps = W.TAB_GAP * (#vis - 1)
        local cut = (w > 100 and total + gaps > w) and math.ceil((total + gaps - w) / #vis) or 0
        local used = gaps
        for _, k in ipairs(vis) do used = used + math.max(60, natural[k] - cut) end
        local x = (align ~= "left" and w > used) and math.floor((w - used) / 2) or 0
        for _, k in ipairs(vis) do
            local t = tabs[k]
            local tw = math.max(60, natural[k] - cut)
            t:ClearAllPoints()
            t:SetWidth(tw)
            t:SetPoint("LEFT", self, "LEFT", x, 0)
            x = x + tw + W.TAB_GAP
        end
    end
    bar:SetScript("OnSizeChanged", function(self) self:Layout() end)
    bar:Layout()
    return bar, select
end

-- An edit box with a placeholder.
function W.Input(parent, placeholder, width)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetAutoFocus(false)
    box:SetHeight(24)
    if width then box:SetWidth(width) end
    box:SetFont(Theme.FONT_BODY, Theme.SIZE.body, "")
    box:SetTextColor(Theme.Color("ink"))
    box:SetTextInsets(8, 8, 0, 0)
    W.Box(box, "surfaceSunken", "line", "md")
    local hint = W.Text(box, "body", "inkMuted")
    hint:SetPoint("LEFT", 8, 0)
    hint:SetPoint("RIGHT", -8, 0)           -- a long hint is cut, never drawn past the box
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(false)
    hint:SetText(placeholder or "")
    box.placeholder = placeholder
    box:SetScript("OnEditFocusGained", function(self) self:SetBorderColor("gold") end)
    box:SetScript("OnEditFocusLost", function(self) self:SetBorderColor("line") end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    -- The grey hint hides as soon as there is text. Pages may set their own
    -- OnTextChanged later: SetScript is wrapped so the hint keeps working.
    local setScript = box.SetScript
    box.SetScript = function(self, name, fn)
        if name == "OnTextChanged" then
            return setScript(self, name, function(b, ...)
                hint:SetShown((b:GetText() or "") == "")
                if fn then return fn(b, ...) end
            end)
        end
        return setScript(self, name, fn)
    end
    box:SetScript("OnTextChanged", nil)
    local setText = box.SetText
    box.SetText = function(self, text)
        setText(self, text)
        hint:SetShown((text or "") == "")
    end
    box.hint = hint
    return box
end

-- A progress bar (0..1).
function W.Bar(parent, color)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(6)
    W.Surface(f, "surfaceSunken", "sm")
    local fill = f:CreateTexture(nil, "ARTWORK")
    if not slice(fill, "Round", 4) then fill:SetTexture(WHITE) end
    fill:SetVertexColor(Theme.Color(color or "gold"))
    fill:SetPoint("TOPLEFT")
    fill:SetPoint("BOTTOMLEFT")
    fill:SetWidth(1)
    function f:SetValue(v)
        v = math.max(0, math.min(1, v or 0))
        local w = self:GetWidth()
        fill:SetWidth(math.max(1, w * v))
        fill:SetShown(v > 0)
    end
    function f:SetColor(name) fill:SetVertexColor(Theme.Color(name)) end
    return f
end

-- A small engraved badge.
function W.Badge(parent, text, color)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(16)
    W.Box(f, "surfaceSunken", color or "goldDeep", "sm")
    local t = W.Text(f, "label", color == "danger" and "danger" or "gold", "CENTER")
    t:SetPoint("CENTER")
    function f:SetText(s)
        t:SetText(s)
        self:SetWidth(t:GetStringWidth() + 12)
    end
    f:SetText(text or "")
    return f
end

-- A column of icon buttons on the left of a page (like the left menu), one
-- per choice: Crafting > Guild recipes (professions), Encyclopedia > Spells
-- and Macros (classes). onPick(key).
--   col:Fill(items, selectedKey)
--   item = { key, name, icon (texture path or file id), coords = { l, r, t, b }
--            (default: trims the icon border), count (small number on the right),
--            tip (hover text under the name), dim (greyed: nothing in it yet) }
-- One size for every navigation button (Kawa 2026-12-14, docs/UI.md): left menu,
-- category columns and tabs: 160 x 32, "heading" text, 10 px apart.
W.NAV_W, W.NAV_H, W.NAV_GAP = 160, 32, 10
-- One gap between two columns everywhere (Kawa 2026-12-14): left menu card ->
-- page column -> page columns -> detail card. Room for the gold thread too.
W.COL_GAP = 20
W.ICON_COLUMN_W = W.NAV_W + 20       -- 10 px margin each side
function W.IconColumn(parent, onPick, width)
    local STEP, H = W.NAV_H + W.NAV_GAP, W.NAV_H      -- from one button to the next; button height
    -- The frame callers anchor fills the page height; the dark panel inside
    -- it ends just below the last button (Kawa 2026-12-13).
    local box = CreateFrame("Frame", nil, parent)
    box:SetWidth(width or W.ICON_COLUMN_W)
    local panel = W.Panel(box, "surfaceSunken")
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("TOPRIGHT")
    panel:SetHeight(20)
    box.panel = panel
    box.buttons, box.items = {}, {}

    local function button(i)
        local b = box.buttons[i]
        if b then return b end
        b = W.Button(panel, "", "nav", function(self) onPick(self.key) end)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(22, 22)
        b.icon:SetPoint("LEFT", 8, 0)
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
        b.label:SetPoint("RIGHT", -24, 0)
        b.label:SetJustifyH("LEFT")
        b.count = W.Text(b, "small", "inkMuted", "RIGHT")
        b.count:SetPoint("RIGHT", -8, 0)
        box.buttons[i] = b
        return b
    end

    -- Spread the buttons down the column; tighter when the window is short.
    local function layout()
        local n = #box.items
        if n == 0 then panel:SetHeight(20) return end
        local h = box:GetHeight() or 0
        local step = STEP
        if h > 0 then step = math.max(28, math.min(STEP, math.floor((h - 20) / n))) end
        local bh = math.min(H, step - 6)
        for i, b in ipairs(box.buttons) do
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 10, -10 - (i - 1) * step)
            b:SetPoint("RIGHT", -10, 0)
            b:SetHeight(bh)
        end
        panel:SetHeight(10 + (n - 1) * step + bh + 10)
    end
    box:SetScript("OnSizeChanged", layout)

    function box:Fill(items, selected)
        local picked
        self.items = items
        for _, b in ipairs(self.buttons) do b:Hide() end
        for i, it in ipairs(items) do
            local b = button(i)
            b.key = it.key
            b.label:SetText(it.name)
            -- it.paint(texture) draws the picture itself (a boss's face); false = use the icon.
            local painted = it.paint and it.paint(b.icon)
            if not painted then
                b.icon.face = nil
                b.icon:SetTexture(it.icon)
                local c = it.coords or { 0.08, 0.92, 0.08, 0.92 }
                b.icon:SetTexCoord(c[1], c[2], c[3], c[4])
            end
            if b.icon.SetDesaturated then b.icon:SetDesaturated(it.dim == true and not painted) end
            b.count:SetText(it.wip and W.WipIcon(14) or (it.count and it.count > 0 and tostring(it.count)) or "")
            b.tooltip = it.tip and (it.name .. "\n" .. it.tip) or nil
            b:SetSelected(it.key == selected)
            if it.dim and it.key ~= selected then b.label:SetTextColor(Theme.Color("inkMuted")) end
            b:Show()
            if it.key == selected then picked = b end
        end
        layout()
        -- The page's first column hangs on the page column by the gold thread
        -- (docs/UI.md 4: the whole picked path is linked). Inner columns
        -- (box.inner = true) are linked by their page.
        if not self.inner and ns.Window and ns.Window.LinkPage then ns.Window.LinkPage(self, picked) end
    end
    return box
end

-- The gold thread is as thin as a card or button border (Kawa 2026-12-14).
W.THREAD_W = 1

-- A thin gold elbow line from the picked button of column 1 to the picked
-- button of column 2. thread:Link(a, b) draws it (or hides it). `page` is
-- any frame that holds both columns (the window for the left menu).
function W.GoldThread(page)
    local t, th = {}, {}
    local function tex()
        local x = page:CreateTexture(nil, "OVERLAY")
        x:SetTexture(WHITE)
        x:SetVertexColor(Theme.Color("gold"))
        if x.SetSnapToPixelGrid then x:SetSnapToPixelGrid(false); x:SetTexelSnappingBias(0) end   -- 1 px stays sharp
        x:Hide()
        return x
    end
    for i = 1, 3 do t[i] = tex() end
    -- The two turns are rounded like the borders (Kawa 2026-12-14): a quarter of
    -- the 8 px ring (Media/Ring8.tga, 64 x 64, the arc in its 8 px corners).
    local corner = {}
    for i = 1, 2 do
        corner[i] = tex()
        corner[i]:SetTexture(MEDIA .. "Ring8.tga")
    end
    local Q = 8 / 64
    local QUARTER = {              -- texcoords left, right, top, bottom of each quarter
        tr = { 1 - Q, 1, 0, Q }, bl = { 0, Q, 1 - Q, 1 }, br = { 1 - Q, 1, 1 - Q, 1 }, tl = { 0, Q, 0, Q },
    }
    local function draw(a, b)
        for _, x in ipairs(t) do x:Hide() end
        for _, x in ipairs(corner) do x:Hide() end
        if not (a and b and a:IsShown() and b:IsShown()) then return end
        local pl, pt = page:GetLeft(), page:GetTop()
        local ax, bx = a:GetRight(), b:GetLeft()
        local _, ay = a:GetCenter()
        local _, by = b:GetCenter()
        if not (pl and pt and ax and bx and ay and by) or bx <= ax then return end
        local mx = math.floor((ax + bx) / 2)
        local L = W.THREAD_W
        -- place(texture, left x, top y, width, height), in screen units (y goes up).
        local function place(x, left, top, w, h)
            x:ClearAllPoints()
            x:SetPoint("TOPLEFT", page, "TOPLEFT", left - pl, top - pt)
            x:SetSize(math.max(1, w), math.max(1, h))
            x:Show()
        end
        local dy = math.abs(ay - by)
        local R = W.Rounded() and math.floor(math.min(8, dy / 2, mx - ax, bx - mx)) or 0
        if R < 2 then                                  -- straight, or square turns
            place(t[1], ax, ay, mx - ax + L, L)
            place(t[2], mx, math.max(ay, by), L, dy + L)
            place(t[3], mx, by, bx - mx, L)
            return
        end
        local function arc(x, q, left, top)
            local c = QUARTER[q]
            x:SetTexCoord(c[1], c[2], c[3], c[4])
            place(x, left, top, R, R)
        end
        place(t[1], ax, ay, mx + L - R - ax, L)
        place(t[3], mx + R, by, bx - mx - R, L)
        if by < ay then                                -- going down: right->down, then down->right
            arc(corner[1], "tr", mx + L - R, ay)
            place(t[2], mx, ay - R, L, (ay - R) - (by - L + R))
            arc(corner[2], "bl", mx, by - L + R)
        else                                           -- going up: right->up, then up->right
            arc(corner[1], "br", mx + L - R, ay - L + R)
            place(t[2], mx, by - R, L, (by - R) - (ay - L + R))
            arc(corner[2], "tl", mx, by)
        end
    end
    -- Positions settle after the layout pass: draw now and once more just after.
    function th:Link(a, b)
        self.a, self.b = a, b
        pcall(draw, a, b)
        ns.After(0.05, function() pcall(draw, self.a, self.b) end)
    end
    return th
end

-- A wrapped text never wider than its box (docs/UI.md 4, Kawa 2026-12-14: fixed
-- widths ran out of their cards on resize). At most maxW wide, else the width
-- of its parent minus a margin, re-measured whenever the parent is resized.
function W.FitWidth(fs, maxW, margin)
    margin = margin or 24
    local host = fs:GetParent()
    local function fit()
        local w = host and host.GetWidth and host:GetWidth() or 0
        if w and w > margin + 40 then fs:SetWidth(math.max(40, math.min(maxW, w - margin)))
        else fs:SetWidth(maxW) end
    end
    if host and host.HookScript then host:HookScript("OnSizeChanged", fit) end
    fit()
    return fs
end

-- A class icon (round).
function W.ClassIcon(parent, size)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size or 20, size or 20)
    t:SetTexture(Theme.CLASS_ICONS)
    function t:SetClass(class)
        if class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class] then
            self:SetTexture(Theme.CLASS_ICONS)
            self:SetTexCoord(Theme.ClassCoords(class))
            self:Show()
        else
            self:Hide()
        end
    end
    return t
end

----------------------------------------------------------------------
-- A read-only text window (macros, exports): the text is selected, ready for
-- Ctrl+C. Since 0.29.0 (Kawa 2026-12-16: Copy on a macro opened a huge
-- see-through gold window, unreadable over the cards) it is ONE solid black
-- dialog centred on the screen, above everything, sized to its text.
-- `page` is kept for old callers; it is not the parent any more.
----------------------------------------------------------------------
W.COPY_W, W.COPY_MIN_H, W.COPY_MAX_H = 560, 170, 520
local copyWindow
function W.CopyWindow(_, title, text, hint)
    local f = copyWindow
    if not f then
        f = CreateFrame("Frame", "AngryOwlNestCopy", UIParent)
        f:SetFrameStrata("DIALOG")
        f:SetToplevel(true)
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        f:SetPoint("CENTER")
        W.Box(f, "surface", "gold", "lg")                 -- opaque black, gold line
        table.insert(UISpecialFrames, "AngryOwlNestCopy")  -- Escape closes it
        f.title = W.Text(f, "title", "gold")
        f.title:SetPoint("TOPLEFT", 16, -14)
        f.title:SetPoint("RIGHT", -130, 0)
        f.title:SetJustifyH("LEFT")
        f.hint = W.Text(f, "small", "goldPale")
        f.hint:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
        f.hint:SetPoint("RIGHT", -130, 0)
        f.hint:SetJustifyH("LEFT")
        f.hint:SetWordWrap(true)
        local close = W.Button(f, ns.L["Close"], "ghost", function() f:Hide() end)
        close:SetSize(100, 26)
        close:SetPoint("TOPRIGHT", -14, -14)
        local well = CreateFrame("Frame", nil, f)       -- the text, in a sunken box
        W.Box(well, "surfaceSunken", "line", "md")
        well:SetPoint("TOPLEFT", 14, -68)
        well:SetPoint("BOTTOMRIGHT", -14, 14)
        local scroll = CreateFrame("ScrollFrame", nil, well, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 8, -8)
        scroll:SetPoint("BOTTOMRIGHT", -28, 8)
        local box = CreateFrame("EditBox", nil, scroll)
        box:SetMultiLine(true)
        box:SetAutoFocus(false)
        if box.SetMaxLetters then box:SetMaxLetters(0) end
        box:SetFont(Theme.FONT_BODY, Theme.SIZE.body, "")
        box:SetTextColor(Theme.Color("ink"))
        box:SetWidth(W.COPY_W - 14 * 2 - 8 - 28)
        box:SetScript("OnEscapePressed", function() f:Hide() end)
        scroll:SetScrollChild(box)
        f.box = box
        copyWindow = f
    end
    text = tostring(text or "")
    local lines = 1
    for _ in text:gmatch("\n") do lines = lines + 1 end
    lines = lines + math.floor(#text / 70)                -- long lines wrap
    f:SetSize(W.COPY_W, math.max(W.COPY_MIN_H, math.min(W.COPY_MAX_H, 68 + 16 + lines * 16 + 14)))
    f.title:SetText(title or "")
    f.hint:SetText(hint or ns.L["The text is selected: Ctrl+C to copy, then paste it where you want (Discord, a file, Claude)."])
    f.box:SetText(text)
    f:Show()
    f.box:SetFocus()
    f.box:HighlightText()
    return f
end

----------------------------------------------------------------------
-- A virtual list: a fixed pool of rows, a mouse wheel and a thin bar.
--   local list = W.List(parent, rowHeight, makeRow(row), fillRow(row, item, index))
--   list:SetItems(items)
----------------------------------------------------------------------
function W.List(parent, rowHeight, makeRow, fillRow)
    local f = CreateFrame("Frame", nil, parent)
    f:EnableMouseWheel(true)
    f.rows, f.items, f.offset = {}, {}, 0
    local track = CreateFrame("Frame", nil, f)
    track:SetWidth(3)
    track:SetPoint("TOPRIGHT", 0, 0)
    track:SetPoint("BOTTOMRIGHT", 0, 0)
    local thumb = track:CreateTexture(nil, "ARTWORK")
    thumb:SetTexture(WHITE)
    thumb:SetVertexColor(Theme.Color("goldDeep"))
    thumb:SetWidth(3)

    local function visible() return math.max(1, math.floor(f:GetHeight() / rowHeight)) end

    function f:Refresh()
        local n = visible()
        for i = #self.rows + 1, n do
            local row = CreateFrame("Button", nil, self)
            row:SetHeight(rowHeight)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * rowHeight)
            row:SetPoint("RIGHT", -6, 0)
            makeRow(row)
            local click = row.GetScript and row:GetScript("OnClick")
            if click then row:SetScript("OnClick", W.Safe(click)) end
            self.rows[i] = row
        end
        local maxOffset = math.max(0, #self.items - n)
        self.offset = math.max(0, math.min(self.offset, maxOffset))
        for i, row in ipairs(self.rows) do
            local item = (i <= n) and self.items[self.offset + i] or nil
            if item then
                row.item = item
                fillRow(row, item, self.offset + i)
                row:Show()
            else
                row.item = nil
                row:Hide()
            end
        end
        if maxOffset > 0 then
            local h = track:GetHeight()
            local th = math.max(16, h * n / #self.items)
            thumb:SetHeight(th)
            thumb:ClearAllPoints()
            thumb:SetPoint("TOP", 0, -(h - th) * self.offset / maxOffset)
            track:Show()
        else
            track:Hide()
        end
    end

    function f:SetItems(items)
        self.items = items or {}
        self:Refresh()
    end

    f:SetScript("OnMouseWheel", function(self, delta)
        self.offset = self.offset - delta * 3
        self:Refresh()
    end)
    f:SetScript("OnSizeChanged", function(self) self:Refresh() end)
    return f
end

-- Run a click handler so a bug never shows the game's error popup: it is
-- logged (/nest debug) and reported once per session in the chat frame.
local warnedError
function W.Safe(fn)
    return function(...)
        local args, n = { ... }, select("#", ...)
        local ok, err = xpcall(function() return fn(unpack(args, 1, n)) end,
            function(e) return tostring(e) .. "\n" .. (debugstack and debugstack(2) or "") end)
        if not ok then
            ns.Log("error", "click: %s", err)
            if not warnedError then
                warnedError = true
                ns.Print(ns.L["Something went wrong (it was logged). Type /nest log and send the text to an officer."])
            end
        end
    end
end

-- After a scroll area was filled again (`height` = its content): keep = stay where the reader was, else back to
-- the top. Pages are drawn again each time a guildmate's data arrives (Window.Redraw), many times a minute in a
-- raid: going to the top each time made a long page unreadable (Kawa 2026-12-29).
function W.KeepScroll(scroll, height, keep)
    if not scroll.SetVerticalScroll then return end
    if not keep then scroll:SetVerticalScroll(0) return end
    local room = math.max(0, height - (scroll:GetHeight() or 0))
    if (scroll:GetVerticalScroll() or 0) > room then scroll:SetVerticalScroll(room) end
end

-- Read-only text that scrolls (mouse wheel). :SetText(text)
function W.ScrollText(parent, style, justify, centerV)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(10, 10)
    scroll:SetScrollChild(child)
    local text = W.Text(child, style or "body", "ink", justify)
    text:SetPoint("TOPLEFT")
    text:SetWordWrap(true)
    if style == "reading" and text.SetSpacing then text:SetSpacing(6) end
    text:SetJustifyV("TOP")
    scroll.text = text
    -- Short text: no scroll bar (nothing to scroll), and centred top to
    -- bottom when centerV is set.
    local function fit()
        local w = (scroll:GetWidth() or 0)
        if w > 0 then
            child:SetWidth(w)
            text:SetWidth(w - 4)
        end
        local th, sh = (text:GetStringHeight() or 0), (scroll:GetHeight() or 0)
        local fits = sh > 0 and th + 12 <= sh
        local top = (centerV and fits) and math.floor((sh - th) / 2) or 0
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", 0, -top)
        child:SetHeight(th + 12 + top)
        local bar = scroll.ScrollBar
        if type(bar) == "table" and bar.SetShown then bar:SetShown(not fits) end
    end
    scroll:SetScript("OnSizeChanged", fit)
    function scroll:SetText(t)
        local same = self.shown == (t or "")
        self.shown = t or ""
        text:SetText(self.shown)
        fit()
        W.KeepScroll(self, child:GetHeight() or 0, same or (ns.Window and ns.Window.redrawing))
    end
    -- In-game links in the text (W.SpellLink...): hover = the game's tooltip,
    -- shift-click = put the link in chat (docs/UI.md: hyperlinks wherever we can).
    -- Links (item, spell, quest) in the text always work: hover, shift-click.
    function scroll:EnableLinks() W.EnableLinks(child) end
    W.EnableLinks(child)
    return scroll
end

----------------------------------------------------------------------
-- Links in chat (D163): the ONE place that talks to the chat box. The Forever
-- client's own functions are ChatFrameUtil.InsertLink / OpenChat; the old
-- ChatEdit_InsertLink / ChatFrame_OpenChat are fallbacks the game can switch
-- off (CVar loadDeprecationFallbacks). Nothing is sent: the player presses Enter.
----------------------------------------------------------------------
function W.OpenChat(text)
    local open = (type(ChatFrameUtil) == "table" and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
    if open then open(text) end
end

-- The game's "link in chat" click: shift-click, or the player's own key for it.
function W.IsLinkClick()
    return (IsModifiedClick and IsModifiedClick("CHATLINK")) or (IsShiftKeyDown and IsShiftKeyDown()) or false
end

-- Our own item fields: a shift-click on any item (bags, chat, our lists) fills
-- the one that has the focus. The game itself only calls ChatFrameUtil.InsertLink.
local linkBoxes, boxTook = {}, false
local function onInsertLink(link)
    if type(link) ~= "string" or not link:find("item:", 1, true) then return end
    for _, box in ipairs(linkBoxes) do
        if box:HasFocus() then box:SetText(link); boxTook = true end
    end
end
if hooksecurefunc then
    if type(ChatFrameUtil) == "table" and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", onInsertLink) end
    if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", onInsertLink) end
end
function W.LinkBox(box) linkBoxes[#linkBoxes + 1] = box end

-- Put a link in the open chat box; no chat box open: open it with the link in it.
function W.ToChat(link)
    if type(link) ~= "string" or link == "" then return end
    local insert = (type(ChatFrameUtil) == "table" and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
    boxTook = false
    if insert and insert(link) then return end
    if not boxTook then W.OpenChat(link) end
end

-- An item (id or "item:..." string) in chat, always with the game's own link: the
-- chat refuses home-made ones. Not loaded yet: ask the game, link it when it comes.
function W.ItemToChat(item)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local id = tonumber(item) or tonumber(tostring(item):match("item:(%d+)"))
    if not (get and id and id > 0) then return end
    local function gameLink()
        local ok, _, link = pcall(get, item)
        return ok and type(link) == "string" and link or nil
    end
    local link = gameLink()
    if link then return W.ToChat(link) end
    if not (type(Item) == "table" and Item.CreateFromItemID) then return end
    local asked = ns.Util.Now()
    Item:CreateFromItemID(id):ContinueOnItemLoad(function()
        local late = gameLink()
        if late and ns.Util.Now() - asked <= 3 then W.ToChat(late) end     -- too late: the player moved on
    end)
end

function W.SpellToChat(id, name)
    local ok, link = false, nil
    if C_Spell and C_Spell.GetSpellLink then ok, link = pcall(C_Spell.GetSpellLink, id) end
    if not (ok and type(link) == "string" and link:find("|H", 1, true)) then link = W.SpellLink(id, name) end
    W.ToChat(link)
end

-- In a click handler: true when it was a "link in chat" click (and the link is on its way).
function W.ShiftLink(item, spell, name)
    if not W.IsLinkClick() then return false end
    if item and item ~= 0 then W.ItemToChat(item) elseif spell then W.SpellToChat(spell, name) else return false end
    return true
end

-- A row or button that names an item or a spell: hover = the game's tooltip,
-- shift-click = link in chat. get(self) = item id or nil, spell id, name.
function W.GameTip(owner, item, spell, anchor)
    if not (GameTooltip and ((item and item ~= 0) or spell)) then return end
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    local ok
    if item and item ~= 0 then ok = pcall(GameTooltip.SetItemByID, GameTooltip, item)
    elseif GameTooltip.SetSpellByID then ok = pcall(GameTooltip.SetSpellByID, GameTooltip, spell)
    else ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "spell:" .. spell) end
    if ok then GameTooltip:Show() else GameTooltip:Hide() end
end
function W.GameLink(b, get, anchor)
    b:SetScript("OnEnter", function(self)
        local item, spell = get(self)
        W.GameTip(self, item, spell, anchor)
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("OnClick", function(self) W.ShiftLink(get(self)) end)
end

-- A link clicked inside a text: the text the game hands over has lost its colour
-- and the chat refuses that, so ask the game for the real link again.
function W.HyperlinkToChat(link, text)
    local kind, id = tostring(link):match("^(%a+):(%d+)")
    if kind == "item" then return W.ItemToChat(link) end
    if kind == "spell" then return W.SpellToChat(tonumber(id), text and text:match("|h%[(.-)%]|h")) end
    if kind == "quest" and GetQuestLink then
        local ok, quest = pcall(GetQuestLink, tonumber(id))
        if ok and type(quest) == "string" then return W.ToChat(quest) end
    end
    if text and not text:find("|c", 1, true) and GetFixedLink then text = GetFixedLink(text) end
    W.ToChat(text)
end

-- In-game links in any text of `frame` (W.SpellLink, W.ItemLink...): hover =
-- the game's own tooltip, shift-click = put the link in chat (docs/UI.md:
-- hyperlinks wherever we can). Safe to call twice.
function W.EnableLinks(frame)
    if not frame or not frame.SetHyperlinksEnabled or frame.aonLinks then return end
    frame.aonLinks = true
    frame:EnableMouse(true)
    frame:SetHyperlinksEnabled(true)
    frame:SetScript("OnHyperlinkEnter", function(f, link)
        if not GameTooltip then return end
        GameTooltip:SetOwner(f, "ANCHOR_CURSOR")
        pcall(GameTooltip.SetHyperlink, GameTooltip, link)
        GameTooltip:Show()
    end)
    frame:SetScript("OnHyperlinkLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    frame:SetScript("OnHyperlinkClick", function(_, link, linkText)
        if W.IsLinkClick() then W.HyperlinkToChat(link, linkText) end
    end)
end

function W.HasLinks(text) return type(text) == "string" and text:find("|H", 1, true) ~= nil end

-- Turn the links of a pooled card on or off (its mouse too, so a card
-- without links never catches clicks meant for what is under it).
function W.LinksOn(frame, on)
    W.EnableLinks(frame)
    if frame.SetHyperlinksEnabled then frame:SetHyperlinksEnabled(on and true or false) end
    if frame.EnableMouse then frame:EnableMouse(on and true or false) end
end

-- A spell as an in-game link: "[Name]" in the game's spell blue; hover shows
-- the spell's own tooltip in a W.ScrollText with :EnableLinks(). `name` is a
-- fallback when the game does not know the id (yet).
function W.SpellLink(id, name)
    id = tonumber(id)
    if not id or id <= 0 then return name or "?" end
    local ok, game = false, nil
    if C_Spell and C_Spell.GetSpellName then ok, game = pcall(C_Spell.GetSpellName, id) end
    if not ok or type(game) ~= "string" then game = nil end
    return string.format("|cff71d5ff|Hspell:%d:0|h[%s]|h|r", id, game or name or ("Spell " .. id))
end

-- An item as an in-game link (hover = the item's tooltip, shift-click = chat).
-- Uses the game's own link once the item is cached; `name` is the fallback.
function W.ItemLink(id, name)
    id = tonumber(id)
    if not id or id <= 0 then return name or "?" end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if get then
        local ok, game, link = pcall(get, id)
        if ok and type(link) == "string" and type(game) == "string" then return link end
    end
    return string.format("|cffffffff|Hitem:%d|h[%s]|h|r", id, name or ("Item " .. id))
end

-- A quest as an in-game link, in quest yellow (hover = the game's quest tooltip).
function W.QuestLink(id, name, level)
    id = tonumber(id)
    if not id or id <= 0 then return name or "?" end
    return string.format("|cffffff00|Hquest:%d:%d|h[%s]|h|r", id, tonumber(level) or 0, name or ("Quest " .. id))
end

-- Text with {q:ID:Name} {i:ID:Name} {s:ID:Name} tokens -> quest, item, spell links.
function W.LinkText(text, level)
    return (tostring(text or ""):gsub("{([qis]):(%d+):([^}]*)}", function(kind, id, name)
        if kind == "q" then return W.QuestLink(id, name, level) end
        if kind == "i" then return W.ItemLink(id, name) end
        return W.SpellLink(id, name)
    end))
end

-- A multi-line input that scrolls. :GetText(), :SetText(text), .box (the EditBox).
function W.TextArea(parent, maxLetters)
    local frame = W.Panel(parent, "surfaceSunken")
    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -6)
    scroll:SetPoint("BOTTOMRIGHT", -28, 6)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    if box.SetMaxLetters then box:SetMaxLetters(maxLetters or 0) end
    box:SetFont(Theme.FONT_BODY, Theme.SIZE.body, "")
    box:SetTextColor(Theme.Color("ink"))
    box:SetWidth(300)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    scroll:SetScrollChild(box)
    scroll:SetScript("OnSizeChanged", function(self) box:SetWidth(math.max(50, (self:GetWidth() or 300) - 4)) end)
    -- Click anywhere in the box to type.
    frame:EnableMouse(true)
    frame:SetScript("OnMouseDown", function() box:SetFocus() end)
    frame.box = box
    function frame:GetText() return box:GetText() end
    function frame:SetText(t) box:SetText(t or "") end
    return frame
end

-- Lay buttons out in one row of equal width filling `width` pixels (whole
-- pixels; the last one takes the rest). The first is placed with
-- first:SetPoint(...) by the caller's `place(frame)`, the others follow it.
function W.Row(frames, width, height, gap, place)
    gap = gap or 6
    local n = #frames
    local w = math.floor((width - gap * (n - 1)) / n)
    for i, f in ipairs(frames) do
        f:ClearAllPoints()
        f:SetSize(i == n and (width - (w + gap) * (n - 1)) or w, height)
        if i == 1 then place(f) else f:SetPoint("LEFT", frames[i - 1], "RIGHT", gap, 0) end
    end
    return frames[1]
end

-- Buttons one after the other, on as many lines as `width` needs: none runs out
-- of its card at the smallest window. place(first) anchors the first one.
-- Returns the number of lines.
function W.Wrap(frames, width, gap, place)
    gap = gap or 6
    local x, lines, first = 0, 1, frames[1]
    for i, f in ipairs(frames) do
        local w = f:GetWidth() or 0
        f:ClearAllPoints()
        if i == 1 then place(f)
        elseif x + w > width then
            f:SetPoint("TOPLEFT", first, "BOTTOMLEFT", 0, -gap)
            first, x, lines = f, 0, lines + 1
        else f:SetPoint("LEFT", frames[i - 1], "RIGHT", gap, 0) end
        x = x + w + gap
    end
    return lines
end

-- Seconds as "2 j 16 h" / "3 h 05" / "12 min".
function W.Duration(seconds)
    local L = ns.L
    if not seconds or seconds <= 0 then return L["Ready"] end
    local d = math.floor(seconds / 86400)
    local h = math.floor(seconds / 3600) % 24
    local m = math.floor(seconds / 60) % 60
    if d > 0 then return string.format(L["%dd %dh"], d, h) end
    if h > 0 then return string.format(L["%dh %02d"], h, m) end
    return string.format(L["%d min"], math.max(1, m))
end

-- "3 days ago" style text for a server time.
function W.Ago(t)
    local L = ns.L
    if not t then return L["never"] end
    local s = ns.Util.Now() - t
    if s < 120 then return L["just now"] end
    if s < 7200 then return string.format(L["%d min ago"], math.floor(s / 60)) end
    if s < 172800 then return string.format(L["%d h ago"], math.floor(s / 3600)) end
    return string.format(L["%d days ago"], math.floor(s / 86400))
end
