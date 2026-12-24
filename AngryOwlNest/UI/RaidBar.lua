----------------------------------------------------------------------
-- Angry Owl Nest - Small raid panel (D149, Kawa 2026-12-24)
--
-- A small movable window for the raid leader and assistants (and officers),
-- without opening the add-on: Ready check, Pull in 10, Check buffs, Raid
-- briefing, and the result of the buff check in a few lines (who lacks a
-- flask, food, a class buff, a repair; who could not be checked).
--
-- Opens with /nest raid, the "Small raid panel" button of the Leader panel,
-- and by itself when a ready check starts while I lead or assist: the check
-- then runs by itself (RaidCheck.Start, out of combat).
-- Uses Modules/RaidCheck.lua and Modules/Briefing.lua; nothing of its own.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local RC, BR = ns.RaidCheck, ns.Briefing

local Bar = {}
ns.RaidBar = Bar
Bar.WIDTH = 330
Bar.REFRESH = 5

local f

local function names(list)
    local out = {}
    for _, r in ipairs(list) do out[#out + 1] = Theme.ClassText(r.class, r.name) end
    return table.concat(out, ", ")
end

-- The check's result in a few lines, or a hint when none ran yet.
function Bar.Lines()
    local list, waiting = RC.Results()
    if not list then return { Theme.Hex("muted", L["Click Check buffs, or start a ready check: the check runs by itself."]) } end
    local flask, food, repair, unknown, byBuff = {}, {}, {}, {}, {}
    local order = {}
    for _, r in ipairs(list) do
        if not (r.answered or r.scanned) then
            unknown[#unknown + 1] = r
        else
            if not r.flask then flask[#flask + 1] = r end
            if not r.fed then food[#food + 1] = r end
            if r.answered and (r.durability or 100) < RC.LOW_DURABILITY then repair[#repair + 1] = r end
            for _, label in ipairs(r.missing or {}) do
                if not byBuff[label] then byBuff[label] = {}; order[#order + 1] = label end
                table.insert(byBuff[label], r)
            end
        end
    end
    local lines = {}
    local function add(label, rows)
        if #rows > 0 then lines[#lines + 1] = Theme.Hex("danger", label) .. " " .. names(rows) end
    end
    for _, label in ipairs(order) do add(string.format(L["No %s:"], L[label]), byBuff[label]) end
    add(L["No flask:"], flask)
    add(L["Not fed:"], food)
    add(L["Repair:"], repair)
    if #lines == 0 and #unknown < #list then lines[1] = Theme.Hex("success", L["Everyone checked is ready."]) end
    if #unknown > 0 then
        lines[#lines + 1] = Theme.Hex("muted", L["Not checked (too far, or no add-on):"]) .. " " .. names(unknown)
    end
    if waiting then lines[#lines + 1] = Theme.Hex("muted", L["Waiting for answers..."]) end
    return lines
end

local function fill()
    if not (f and f:IsShown()) then return end
    f.text:SetText(table.concat(Bar.Lines(), "\n"))
    f:SetHeight(96 + math.max(16, f.text:GetStringHeight() or 16))
end

local function build()
    f = CreateFrame("Frame", "AngryOwlNestRaidBar", UIParent)
    f:SetWidth(Bar.WIDTH)
    W.Box(f, "glass", "lineGold", "md")
    ns.RollCard.Movable(f, "raidBar", "TOPLEFT", 40, -200)
    f.title = W.Text(f, "heading", "gold")
    f.title:SetPoint("TOPLEFT", 12, -10)
    f.title:SetText(L["RAID"])
    local close = W.Button(f, "x", "ghost", function() f:Hide() end)
    close:SetSize(22, 20)
    close:SetPoint("TOPRIGHT", -6, -6)
    local ready = W.Button(f, L["Ready check"], "primary", function()
        if not BR.ReadyCheck() then f.text:SetText(Theme.Hex("danger", L["Ready check not available."])) end
    end)
    local pull = W.Button(f, L["Pull in 10"], "ghost", function()
        if not BR.Pull(BR.PULL) then f.text:SetText(Theme.Hex("danger", L["Pull timer not available."])) end
    end)
    W.Row({ ready, pull }, Bar.WIDTH - 24, 24, 6, function(b) b:SetPoint("TOPLEFT", 12, -34) end)
    local check = W.Button(f, L["Check buffs"], "ghost", function()
        local ok, why = RC.Start()
        if not ok then f.text:SetText(Theme.Hex("danger", L[why] or why)) end
        fill()
    end)
    local brief = W.Button(f, L["Raid briefing"], "ghost", function() ns.Window.Show("guild", "briefing") end)
    W.Row({ check, brief }, Bar.WIDTH - 24, 24, 6, function(b) b:SetPoint("TOPLEFT", 12, -62) end)
    f.text = W.Text(f, "small", "ink")
    f.text:SetPoint("TOPLEFT", 12, -94)
    f.text:SetWidth(Bar.WIDTH - 24)
    f.text:SetJustifyH("LEFT")
    f.text:SetJustifyV("TOP")
    f.text:SetWordWrap(true)
    if f.text.SetSpacing then f.text:SetSpacing(3) end
    f:SetScript("OnShow", fill)
    f:Hide()
end

-- Buffs read again every few seconds while the panel is open (out of combat).
local ticking = false
local function tick()
    if not (f and f:IsShown()) then ticking = false; return end
    RC.Rescan()
    ns.After(Bar.REFRESH, tick)
end

function Bar.Show()
    if not f then build() end
    f:Show()
    fill()
    if not ticking then ticking = true; ns.After(Bar.REFRESH, tick) end
end

function Bar.Toggle()
    if f and f:IsShown() then f:Hide() else Bar.Show() end
end

-- Do I lead or assist the group (not only an officer)?
local function leading()
    for _, fn in ipairs({ UnitIsGroupLeader, UnitIsGroupAssistant }) do
        local ok, v = pcall(fn, "player")
        if ok and v == true then return true end
    end
    return false
end

ns.Bus.On("RaidCheck.Changed", fill)
-- A ready check (mine or another assistant's): run the check and show the panel.
ns.Bus.On("READY_CHECK", function()
    if not leading() or (InCombatLockdown and InCombatLockdown()) then return end
    ns.OutOfCombat(function()
        RC.Start()
        Bar.Show()
    end)
end)
