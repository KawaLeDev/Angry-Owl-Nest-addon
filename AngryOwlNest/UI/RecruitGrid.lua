----------------------------------------------------------------------
-- Angry Owl Nest - Class recruitment grid (Kawa, 2026-12-21)
-- One gold card: a small gold card per class (icon + name), then its 3
-- talent trees, each with its icon, short name and state: green tick =
-- the guild recruits it, padlock = locked. Same look as the roster's class
-- summary (Guild > Roster).
--
-- Officers > Class recruitment: editable (click a tree to open or lock it,
-- click the class to switch its 3 trees at once; Save on the page).
-- Friend of the guild > Recruitment: read only.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local RecruitGrid = {}
ns.RecruitGrid = RecruitGrid

RecruitGrid.TILE_H = 122
RecruitGrid.TOP = 36              -- the heading row above the tiles
local GAP = 6
local OPEN_ICON = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"
local LOCK_ICON = "|TInterface\\LFGFrame\\UI-LFG-ICON-LOCK:14:14|t"
RecruitGrid.OPEN_ICON, RecruitGrid.LOCK_ICON = OPEN_ICON, LOCK_ICON

local function className(class) return class:sub(1, 1) .. class:sub(2):lower() end

local function tip(owner, class, tree, open, editable)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    local title = Theme.ClassText(class, className(class))
    if tree then title = title .. "  " .. ns.Recruitment.SPECS[class][tree] end
    GameTooltip:SetText(title, 1, 1, 1)
    if tree then
        GameTooltip:AddLine(open and (OPEN_ICON .. " " .. L["We recruit this spec."])
            or (LOCK_ICON .. " " .. L["Locked: not recruiting this spec now."]), 1, 1, 1)
    end
    if editable then
        GameTooltip:AddLine(tree and L["Click to open or lock it."] or L["Click to switch its 3 specs at once."], 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end
local function hideTip(self) if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end

-- A card with `title`, one line under it, and the 9 class tiles.
-- opts.editable: clicks call opts.onToggle(class, tree) (tree nil = the whole class).
-- opts.footer: extra height under the tiles for the caller's buttons.
function RecruitGrid.New(host, opts)
    opts = opts or {}
    local c = W.Card(host)
    c.recruitGrid = true
    c.footer = opts.footer or 0
    c:SetHeight(RecruitGrid.Height(c.footer))
    c.head = W.Text(c, "heading", "gold")
    c.head:SetPoint("TOPLEFT", 12, -10)
    c.head:SetText(opts.title or L["CLASSES WE RECRUIT"])
    c.line = W.Text(c, "small", "inkMuted")
    c.line:SetPoint("LEFT", c.head, "RIGHT", 16, 0)       -- one line, beside the heading
    c.line:SetPoint("RIGHT", -12, 0)
    c.line:SetJustifyH("LEFT")
    c.line:SetWordWrap(false)
    c.tiles = {}
    for i, class in ipairs(ns.Recruitment.CLASSES) do
        local t = CreateFrame("Button", nil, c)
        t.class = class
        W.Box(t, "panel", "lineGold", "md")
        t.icon = W.ClassIcon(t, 24)
        t.icon:SetPoint("TOPLEFT", 6, -6)
        t.icon:SetClass(class)
        t.name = W.Text(t, "small", "ink")
        t.name:SetPoint("LEFT", t.icon, "RIGHT", 4, 0)
        t.name:SetPoint("RIGHT", -4, 0)
        t.name:SetJustifyH("LEFT")
        t.name:SetWordWrap(false)
        t.name:SetText(Theme.ClassText(class, L[className(class)]))
        t:SetScript("OnEnter", function(self) tip(self, class, nil, nil, opts.editable) end)
        t:SetScript("OnLeave", hideTip)
        if opts.editable then t:SetScript("OnClick", function() opts.onToggle(class, nil) end) end
        t.trees = {}
        for k = 1, 3 do
            local r = CreateFrame("Button", nil, t)
            r:SetHeight(24)
            r:SetPoint("TOPLEFT", 6, -36 - (k - 1) * 28)
            r:SetPoint("RIGHT", -6, 0)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(22, 22)
            r.icon:SetPoint("LEFT", 0, 0)
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.icon:SetTexture(ns.PlayerView.TreeIcon(class, k))
            r.state = W.Text(r, "small", "ink", "RIGHT")
            r.state:SetPoint("RIGHT", 0, 0)
            r.label = W.Text(r, "small", "inkMuted")
            r.label:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
            r.label:SetPoint("RIGHT", r.state, "LEFT", -2, 0)
            r.label:SetJustifyH("LEFT")
            r.label:SetWordWrap(false)
            r.label:SetText(((ns.Characters.TREE_SHORT or {})[class] or {})[k] or ns.Recruitment.SPECS[class][k])
            r:SetScript("OnEnter", function(self) tip(self, class, k, self.open, opts.editable) end)
            r:SetScript("OnLeave", hideTip)
            if opts.editable then r:SetScript("OnClick", function() opts.onToggle(class, k) end) end
            t.trees[k] = r
        end
        c.tiles[i] = t
    end
    -- 9 tiles across the card's width; narrow window: icons and ticks only.
    function c:Layout()
        local w = (self:GetWidth() or 600) - 24
        local tw = math.max(40, math.floor((w - 8 * GAP) / 9))
        for i, t in ipairs(self.tiles) do
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", self, "TOPLEFT", 12 + (i - 1) * (tw + GAP), -RecruitGrid.TOP)
            t:SetSize(tw, RecruitGrid.TILE_H)
            t.name:SetShown(tw >= 84)
            for _, r in ipairs(t.trees) do r.label:SetShown(tw >= 84) end
        end
    end
    -- set = { ["WARRIOR1"] = true } (open specs); nil = never set: everything locked, `line` says why.
    function c:Fill(set, line)
        local n = 0
        for _, t in ipairs(self.tiles) do
            local any = false
            for k, r in ipairs(t.trees) do
                local open = set and set[ns.Recruitment.Code(t.class, k)] or false
                r.open = open
                r.icon:SetDesaturated(not open)
                r.icon:SetAlpha(open and 1 or 0.5)
                r.label:SetTextColor(Theme.Color(open and "goldBright" or "inkMuted"))
                r.state:SetText(open and OPEN_ICON or LOCK_ICON)
                if open then any, n = true, n + 1 end
            end
            t:SetAlpha(any and 1 or 0.6)
        end
        self.line:SetText(line or (n > 0 and string.format(L["%s open: %d specs. %s locked: not recruiting now."],
            OPEN_ICON, n, LOCK_ICON) or L["Every spec is locked: the guild is not recruiting right now."]))
        return n
    end
    c:HookScript("OnSizeChanged", function(self) self:Layout() end)
    c:Layout()
    return c
end

function RecruitGrid.Height(footer) return RecruitGrid.TOP + RecruitGrid.TILE_H + 12 + (footer or 0) end
