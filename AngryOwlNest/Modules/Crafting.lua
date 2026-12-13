----------------------------------------------------------------------
-- Angry Owl Nest - Crafting (who can make what)
--
-- An index over every guild member's "prof" record (and this account's own
-- characters), joined with the recipe catalog:
--   byRecipe  [recipeID] = { charKey, ... }
--   byLine    [line] = { [charKey] = { rank, max, count } }
--   byItem    [itemID] = { recipeID, ... }     (static, from the catalog)
--   usedIn    [itemID] = { recipeID, ... }     (static: recipes using it as a reagent)
-- Rebuilt lazily after a "prof" record or the roster changes. No network
-- traffic of its own: everything comes from records already replicated.
----------------------------------------------------------------------
local _, ns = ...
local Util, Bus, Guild, Replica, Store = ns.Util, ns.Bus, ns.Guild, ns.Replica, ns.Store
local Crafting = ns:Module("Crafting", { deps = { "Professions", "Players" } })
ns.Crafting = Crafting

-- Lines with nothing to craft (gathering) never show as crafting lines.
Crafting.GATHERING = { [182] = true, [186] = false, [393] = true, [356] = true }   -- Mining smelts: kept
Crafting.TIERS = { { 225, "Artisan" }, { 150, "Expert" }, { 75, "Journeyman" }, { 0, "Apprentice" } }

local index, dirty = nil, true
local static

local function recipes() return (ns.RecipeData and ns.RecipeData.recipes) or {} end

local function buildStatic()
    static = { byItem = {}, usedIn = {}, lineTotal = {} }
    for id, r in pairs(recipes()) do
        local line, item, reagents = r[1], r[2], r[5]
        static.lineTotal[line] = (static.lineTotal[line] or 0) + 1
        if item and item > 0 then
            static.byItem[item] = static.byItem[item] or {}
            table.insert(static.byItem[item], id)
        end
        if type(reagents) == "table" then
            for i = 1, #reagents, 2 do
                local rid = reagents[i]
                static.usedIn[rid] = static.usedIn[rid] or {}
                table.insert(static.usedIn[rid], id)
            end
        end
    end
end

-- The characters whose professions count: guild members, and this
-- account's characters in this guild.
local function eachProfile(fn)
    local seen = {}
    for key, rec in Replica.Each("prof") do
        if Guild.IsMember(key) and rec.d then
            seen[key] = true
            fn(key, rec.d)
        end
    end
    local guild = Guild.Name()
    for key, c in pairs(Store.Account().chars) do
        if not seen[key] and c.guild == guild and c.prof then fn(key, c.prof) end
    end
end

function Crafting.Build()
    if not static then buildStatic() end
    local byRecipe, byLine = {}, {}
    eachProfile(function(key, data)
        for line, p in pairs(data.l or {}) do
            byLine[line] = byLine[line] or {}
            byLine[line][key] = { rank = p.r, max = p.m, count = p.n }
            for _, id in ipairs(p.rc and ns.Professions.DecodeIds(p.rc) or {}) do
                local list = byRecipe[id]
                if not list then list = {}; byRecipe[id] = list end
                list[#list + 1] = key
            end
        end
    end)
    index = { byRecipe = byRecipe, byLine = byLine }
    dirty = false
    return index
end

local function idx()
    if dirty or not index then Crafting.Build() end
    return index
end

function Crafting.Invalidate() dirty = true end

----------------------------------------------------------------------
-- Names (cached: searching calls this for every recipe)
----------------------------------------------------------------------
local names = {}
function Crafting.RecipeName(id)
    local n = names[id]
    if n then return n end
    if C_Spell and C_Spell.GetSpellName then
        local ok, v = pcall(C_Spell.GetSpellName, id)
        if ok and type(v) == "string" then n = v end
    end
    if not n and C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, id)
        if ok and type(info) == "table" and type(info.name) == "string" then n = info.name end
    end
    if n then names[id] = n end
    return n or ("#" .. id)
end

function Crafting.Tier(rank)
    for _, t in ipairs(Crafting.TIERS) do
        if (rank or 0) >= t[1] then return t[2] end
    end
    return "Apprentice"
end

----------------------------------------------------------------------
-- Queries
----------------------------------------------------------------------
local function online(key)
    local m = Guild.Member(key)
    return m ~= nil and m.online == true
end

-- Crafters of a recipe: { { key, name, class, online, rank } }, online first,
-- then highest rank, then name.
function Crafting.CraftersOf(recipeID)
    local r = recipes()[recipeID]
    local list = idx().byRecipe[recipeID] or {}
    local out = {}
    for _, key in ipairs(list) do
        local info = ns.Players.CharInfo(key)
        local p = r and idx().byLine[r[1]] and idx().byLine[r[1]][key]
        out[#out + 1] = { key = key, name = info.name, class = info.class, online = online(key), rank = p and p.rank or 0 }
    end
    table.sort(out, function(a, b)
        if a.online ~= b.online then return a.online end
        if a.rank ~= b.rank then return a.rank > b.rank end
        return a.name < b.name
    end)
    return out
end

-- Crafting lines with their numbers, for the profession filter.
function Crafting.Lines()
    if not static then buildStatic() end
    local out = {}
    for line, total in pairs(static.lineTotal) do
        if not Crafting.GATHERING[line] then
            local crafters, top, known = 0, nil, 0
            for key, p in pairs(idx().byLine[line] or {}) do
                crafters = crafters + 1
                if not top or p.rank > top.rank then top = { key = key, rank = p.rank } end
            end
            for id, r in pairs(recipes()) do
                if r[1] == line and idx().byRecipe[id] then known = known + 1 end
            end
            out[#out + 1] = { line = line, name = ns.Professions.LineName(line), crafters = crafters,
                known = known, total = total, top = top }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Members with a line: { { key, name, class, online, rank, max, count, tier } },
-- highest rank first.
function Crafting.Crafters(line)
    local out = {}
    for key, p in pairs(idx().byLine[line] or {}) do
        local info = ns.Players.CharInfo(key)
        out[#out + 1] = { key = key, name = info.name, class = info.class, online = online(key),
            rank = p.rank, max = p.max, count = p.count, tier = Crafting.Tier(p.rank) }
    end
    table.sort(out, function(a, b)
        if a.rank ~= b.rank then return a.rank > b.rank end
        return a.name < b.name
    end)
    return out
end

-- Recipes matching a filter:
--   line     only this profession line
--   text     words in the recipe's name (any case)
--   online   only recipes someone online can make
--   nobody   only recipes nobody in the guild knows
--   crafter  only this character's recipes
--   mine     only recipes one of my characters knows
--   minSkill, maxSkill  only recipes learnt at this skill range (inclusive)
-- Returns { { id, line, item, count, skill, name, crafters, online } } by name.
function Crafting.Search(f)
    f = f or {}
    local q = f.text and f.text ~= "" and Util.Lower(f.text) or nil
    local out = {}
    local byRecipe = idx().byRecipe
    local mineSet
    if f.mine then
        mineSet = {}
        for key in pairs(Store.Account().chars or {}) do mineSet[key] = true end
        local me = ns.Characters and ns.Characters.Me()
        if me then mineSet[me.key] = true end
    end
    for id, r in pairs(recipes()) do
        local skill = r[4] or 0
        if (not f.line or r[1] == f.line) and not Crafting.GATHERING[r[1]]
            and (not f.minSkill or skill >= f.minSkill) and (not f.maxSkill or skill <= f.maxSkill) then
            local who = byRecipe[id]
            local n = who and #who or 0
            local keep = true
            if f.nobody then keep = (n == 0) elseif f.online or f.crafter or f.mine then keep = n > 0 end
            local on = 0
            if keep and n > 0 then
                local hasCrafter, isMine = not f.crafter, not f.mine
                for _, key in ipairs(who) do
                    if online(key) then on = on + 1 end
                    if key == f.crafter then hasCrafter = true end
                    if mineSet and mineSet[key] then isMine = true end
                end
                if f.online and on == 0 then keep = false end
                if not hasCrafter or not isMine then keep = false end
            end
            if keep then
                local name = Crafting.RecipeName(id)
                if not q or Util.Lower(name):find(q, 1, true) then
                    out[#out + 1] = { id = id, line = r[1], item = r[2], count = r[3], skill = r[4],
                        name = name, crafters = n, online = on }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return out
end

-- A recipe's reagents with what this character carries: { { item, need, have } }.
function Crafting.Reagents(recipeID)
    local r = recipes()[recipeID]
    local out = {}
    if not (r and type(r[5]) == "table") then return out end
    local count = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
    for i = 1, #r[5], 2 do
        local have = 0
        if count then
            local ok, n = pcall(count, r[5][i])
            if ok and Util.Readable(n) and Util.Finite(n) then have = n end
        end
        out[#out + 1] = { item = r[5][i], need = r[5][i + 1], have = have }
    end
    return out
end

-- What the reagents cost at the auction house now (Kawa 2026-12-13), from
-- the prices the add-on already knows (Economy.Price: typed prices, then
-- Auctionator or TSM, then the last price seen). Never guesses: a reagent
-- without a price goes in `unknown`.
--   { all = copper for every reagent, missing = copper for what the bags lack,
--     unknown = { itemID, ... }, rows = { [itemID] = unit price } }
function Crafting.MatsCost(recipeID)
    local out = { all = 0, missing = 0, unknown = {}, rows = {} }
    local Economy = ns.Economy
    for _, g in ipairs(Crafting.Reagents(recipeID)) do
        local p = Economy and Economy.Price and Economy.Price(g.item)
        if p then
            out.rows[g.item] = p
            out.all = out.all + p * g.need
            out.missing = out.missing + p * math.max(0, g.need - g.have)
        else
            out.unknown[#out.unknown + 1] = g.item
        end
    end
    return out
end

-- For an item tooltip: who can make it (at most `max` names, online first)
-- and how many more. Returns nil when nobody can.
function Crafting.ItemCrafters(itemID, max)
    if not static then buildStatic() end
    local ids = static.byItem[itemID]
    if not ids then return nil end
    local seen, all = {}, {}
    for _, id in ipairs(ids) do
        for _, c in ipairs(Crafting.CraftersOf(id)) do
            if not seen[c.key] then
                seen[c.key] = true
                all[#all + 1] = c
            end
        end
    end
    if #all == 0 then return nil end
    table.sort(all, function(a, b)
        if a.online ~= b.online then return a.online end
        if a.rank ~= b.rank then return a.rank > b.rank end
        return a.name < b.name
    end)
    local shown = {}
    for i = 1, math.min(max or 3, #all) do shown[i] = all[i] end
    return shown, #all - #shown
end

-- Recipes that use an item as a reagent (static).
-- The first recipe that makes an item, and how many it makes per craft.
function Crafting.RecipeOfItem(itemID)
    if not static then buildStatic() end
    local ids = static.byItem[itemID]
    if not ids then return nil end
    local r = recipes()[ids[1]]
    return ids[1], r and r[3] or 1
end

function Crafting.UsedIn(itemID)
    if not static then buildStatic() end
    return static.usedIn[itemID] or {}
end

function Crafting:OnEnable()
    Bus.On("Replica.Changed", function(_, kind) if kind == "prof" then dirty = true end end)
    Bus.On("Guild.Changed", function() dirty = true end)
    Bus.On("Professions.Updated", function() dirty = true end)
end
