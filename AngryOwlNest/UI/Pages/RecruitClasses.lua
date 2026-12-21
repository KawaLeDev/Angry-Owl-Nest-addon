----------------------------------------------------------------------
-- Angry Owl Nest - Officers > Class recruitment (Kawa, 2026-12-21), officers only.
-- The 9 classes and their 3 specs: click a spec to open it (green tick) or
-- lock it (padlock), click a class to switch its 3 specs, then Save.
-- Friends of the guild see the result on their Recruitment page.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local R = ns.Recruitment

local ui = { draft = nil, dirty = false }
local FOOTER = 44
local HELP = "Click a spec to open or lock it, or a class for all 3, then Save."

local function fill()
    if not ui.grid then return end
    if not ui.dirty then ui.draft = R.Open() end
    local _, at, by = R.Open()
    ui.grid:Fill(ui.draft, L[HELP])
    if ui.dirty then
        ui.status:SetText(Theme.Hex("goldBright", L["Not saved yet: click Save."]))
    elseif at then
        local who = by and (by:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)) or "?"
        ui.status:SetText(Theme.Hex("muted", string.format(L["Saved %s by %s."], W.Ago(at), who)))
    else
        ui.status:SetText(Theme.Hex("muted", L["Never saved: friends of the guild see every spec locked."]))
    end
end

local function toggle(class, tree)
    local d = {}
    for k in pairs(ui.draft or {}) do d[k] = true end
    if tree then
        local code = R.Code(class, tree)
        d[code] = not d[code] or nil
    else
        local all = true
        for k = 1, 3 do if not d[R.Code(class, k)] then all = false end end
        for k = 1, 3 do d[R.Code(class, k)] = (not all) or nil end
    end
    ui.draft, ui.dirty = d, true
    fill()
end

local function setAll(open)
    local d = {}
    if open then
        for _, class in ipairs(R.CLASSES) do for k = 1, 3 do d[R.Code(class, k)] = true end end
    end
    ui.draft, ui.dirty = d, true
    fill()
end

local function build(page)
    ui.grid = ns.RecruitGrid.New(page, { title = L["CLASS RECRUITMENT"], editable = true, onToggle = toggle,
        footer = FOOTER })
    ui.grid:SetPoint("TOPLEFT", 16, -8)
    ui.grid:SetPoint("RIGHT", -16, 0)
    local c = ui.grid
    ui.save = W.Button(c, L["Save"], "primary", function()
        local ok, err = R.Save(ui.draft or {})
        if ok then
            ui.dirty = false
            ui.save:Confirm()
        else
            ui.status:SetText(Theme.Hex("danger", L[err or "?"]))
            return
        end
        fill()
    end)
    ui.save:SetSize(140, 30)
    ui.save:SetPoint("BOTTOMRIGHT", -12, 12)
    ui.openAll = W.Button(c, L["Open all"], "ghost", function() setAll(true) end)
    ui.openAll:SetSize(110, 26)
    ui.openAll:SetPoint("BOTTOMLEFT", 12, 14)
    ui.lockAll = W.Button(c, L["Lock all"], "ghost", function() setAll(false) end)
    ui.lockAll:SetSize(110, 26)
    ui.lockAll:SetPoint("LEFT", ui.openAll, "RIGHT", 6, 0)
    ui.status = W.Text(c, "small", "inkMuted")
    ui.status:SetPoint("LEFT", ui.lockAll, "RIGHT", 12, 0)
    ui.status:SetPoint("RIGHT", ui.save, "LEFT", -12, 0)
    ui.status:SetJustifyH("LEFT")
    ns.Bus.On("Recruitment.Changed", function() if page:IsShown() then fill() end end)
end

ns.Window.AddPage({ section = "officers", key = "classes", title = "Class recruitment", order = 20,
    visible = function() return R.CanEdit() end, build = build, show = fill })

-- Tests.
ns.RecruitClasses = { _Toggle = toggle, _SetAll = setAll, _Draft = function() return ui.draft end }
