----------------------------------------------------------------------
-- Angry Owl Nest - Profession guides: what to craft now (Kawa, 2026-12-13)
--
-- Forever moved the skill-up colours, so no written route is right for
-- long. Instead, when a player opens a profession window, the add-on notes
-- the recipes the game colours orange (always a point) or yellow (usually
-- one), with how many the bags can make now. Crafting > Guides shows that
-- list for each of my characters' professions. Nothing to click, nothing
-- shared with the guild (it is only useful to the player).
--
-- Read from C_TradeSkillUI (modern client API, present on Forever's
-- Interface 16001 client): GetAllRecipeIDs, GetRecipeInfo (relativeDifficulty
-- 0 orange, 1 yellow, 2 green, 3 grey), GetBaseProfessionInfo. Unverified in
-- game on 1.60.1: every call is guarded and the page says when nothing was
-- read yet.
----------------------------------------------------------------------
local _, ns = ...
local Util, Bus, Store = ns.Util, ns.Bus, ns.Store
local ProfGuides = ns:Module("ProfGuides", { deps = { "Professions" } })
ns.ProfGuides = ProfGuides

ProfGuides.KEEP = 30        -- recipes kept per profession (orange first, then yellow)
ProfGuides.COLORS = { [0] = "orange", [1] = "yellow", [2] = "green", [3] = "grey" }
local NAMED = { optimal = 0, medium = 1, easy = 2, trivial = 3 }

local function me()
    local n = UnitName and UnitName("player")
    return Util.Readable(n) and n or "me"
end

-- Notes for every character of the account: [char] = { [line] = { at, rank, max, list } }.
function ProfGuides.All()
    local a = Store.Account()
    a.skillups = type(a.skillups) == "table" and a.skillups or {}
    return a.skillups
end

function ProfGuides.Of(line, char)
    local mine = ProfGuides.All()[char or me()]
    return mine and mine[line]
end

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok then return a end
end

-- Which skill line the open window shows: from its recipes (Data/Recipes.lua),
-- else by name.
local function lineOf(ids, info)
    local data = ns.RecipeData and ns.RecipeData.recipes or {}
    for _, id in ipairs(ids) do
        if data[id] then return data[id][1] end
    end
    if type(info) == "table" and type(info.professionName) == "string" then
        for line, d in pairs(ns.RecipeData and ns.RecipeData.lines or {}) do
            if d.en == info.professionName then return line end
        end
    end
end

-- Read the open profession window. Returns the line noted, or nil.
function ProfGuides.Read()
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return nil end
    local ids = call(T.GetAllRecipeIDs)
    if type(ids) ~= "table" or #ids == 0 then return nil end
    local info = call(T.GetBaseProfessionInfo)
    local line = lineOf(ids, info)
    if not line then return nil end
    local list = {}
    for _, id in ipairs(ids) do
        local r = call(T.GetRecipeInfo, id)
        if type(r) == "table" and r.learned and Util.Readable(r.name) then
            local d = r.relativeDifficulty
            if type(d) ~= "number" then d = NAMED[r.difficulty] end
            if d == 0 or d == 1 then
                list[#list + 1] = { id = id, n = r.name, d = d,
                    can = type(r.numAvailable) == "number" and r.numAvailable or 0,
                    ups = type(r.numSkillUps) == "number" and r.numSkillUps or nil, icon = r.icon }
            end
        end
    end
    table.sort(list, function(a, b)
        if a.d ~= b.d then return a.d < b.d end
        if (a.can > 0) ~= (b.can > 0) then return a.can > 0 end
        return a.n < b.n
    end)
    while #list > ProfGuides.KEEP do list[#list] = nil end
    local rank, max
    if type(info) == "table" then
        rank = Util.Readable(info.skillLevel) and info.skillLevel or nil
        max = Util.Readable(info.maxSkillLevel) and info.maxSkillLevel or nil
    end
    local all = ProfGuides.All()
    all[me()] = all[me()] or {}
    all[me()][line] = { at = Util.Now(), rank = rank, max = max, list = list }
    Bus.Emit("ProfGuides.Changed", line)
    return line
end

-- The next trainer step for a rank / max: text key and the cap.
function ProfGuides.NextStep(rank, max)
    if not (rank and max) or max <= 0 then return nil end
    if max >= 300 and rank >= 300 then return "done" end
    if rank >= max then return "train" end
    return "grow"
end

function ProfGuides:OnEnable()
    local function soon() ns.Coalesce("profguides.read", 2, function() ns.OutOfCombat(ProfGuides.Read) end) end
    Bus.On("TRADE_SKILL_SHOW", soon)
    Bus.On("TRADE_SKILL_LIST_UPDATE", soon)
end
