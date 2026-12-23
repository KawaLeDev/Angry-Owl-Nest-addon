----------------------------------------------------------------------
-- Angry Owl Nest - Professions and cooldowns
--
-- Professions and ranks come from GetProfessions/GetProfessionInfo, with no
-- window open. Known recipes come from IsPlayerSpell over the catalog in
-- Data/Recipes.lua (the approach GuildOS found in the beta, ADR-0022).
-- Cooldowns come from C_Spell.GetSpellCooldown, read out of combat.
--
-- Two records per character:
--   prof  { l = { [skillLine] = { r = rank, m = max, n = count, rc = { "..." } } } }
--   cd    { c = { [spellID] = readyAt } }   readyAt is server time, 0 = ready
-- Recipe lists travel as sorted ID deltas in base 36 ("rc"), in strings of
-- at most 1000 characters.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica
local Professions = ns:Module("Professions", { deps = { "Characters" } })
ns.Professions = Professions

local S = Schema
Professions.MAX_LINES = 6
Professions.MAX_RECIPES = 1500

Professions.PROF_SCHEMA = S.Obj({
    l = S.Map(S.Int(1, 9999), S.Obj({
        r = S.Int(0, 1000),
        m = S.Int(0, 1000),
        n = S.Int(0, Professions.MAX_RECIPES),
        rc = S.Opt(S.List(S.Str(1000, "^[0-9a-z,]*$"), 8)),
    }), Professions.MAX_LINES),
})
Professions.CD_SCHEMA = S.Obj({
    c = S.Map(S.Int(1, 99999999), S.Int(0, 2 ^ 40), 24),
})

Replica.Kind("prof", { schema = Professions.PROF_SCHEMA, max = 800 })
Replica.Kind("cd", { schema = Professions.CD_SCHEMA, max = 800 })

----------------------------------------------------------------------
-- Recipe lists: sorted IDs <-> base-36 deltas
----------------------------------------------------------------------
function Professions.EncodeIds(ids)
    local sorted = {}
    for i, v in ipairs(ids) do sorted[i] = v end
    table.sort(sorted)
    local parts, chunks, len, prev = {}, {}, 0, 0
    for _, v in ipairs(sorted) do
        local d = v - prev
        prev = v
        local s = ""
        repeat
            local r = d % 36
            s = ("0123456789abcdefghijklmnopqrstuvwxyz"):sub(r + 1, r + 1) .. s
            d = math.floor(d / 36)
        until d == 0
        if len + #s + 1 > 1000 then
            chunks[#chunks + 1] = table.concat(parts, ",")
            parts, len = {}, 0
        end
        parts[#parts + 1] = s
        len = len + #s + 1
    end
    if #parts > 0 then chunks[#chunks + 1] = table.concat(parts, ",") end
    return chunks
end

-- Back to a sorted list of IDs; nil when malformed or too long.
function Professions.DecodeIds(chunks)
    if type(chunks) ~= "table" then return nil end
    local out, prev = {}, 0
    for _, chunk in ipairs(chunks) do
        for s in chunk:gmatch("[^,]+") do
            local d = tonumber(s, 36)
            if not d or d < 0 then return nil end
            prev = prev + d
            out[#out + 1] = prev
            if #out > Professions.MAX_RECIPES then return nil end
        end
    end
    return out
end

----------------------------------------------------------------------
-- The catalog, indexed by line once
----------------------------------------------------------------------
local byLine
local function recipesOfLine(line)
    if not byLine then
        byLine = {}
        for id, r in pairs(ns.RecipeData and ns.RecipeData.recipes or {}) do
            local l = r[1]
            byLine[l] = byLine[l] or {}
            table.insert(byLine[l], id)
        end
        for _, list in pairs(byLine) do table.sort(list) end
    end
    return byLine[line] or {}
end
Professions.RecipesOfLine = recipesOfLine

-- The English name of a line (the client's own name is used when known).
function Professions.LineName(line)
    local info = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID
    if info then
        local ok, t = pcall(info, line)
        if ok and type(t) == "table" and type(t.professionName) == "string" and t.professionName ~= "" then
            return t.professionName
        end
    end
    local d = ns.RecipeData and ns.RecipeData.lines[line]
    return d and ns.L[d.en] or ("#" .. tostring(line))
end

----------------------------------------------------------------------
-- Reading my professions
----------------------------------------------------------------------
-- GetProfessions returns fixed places (two primaries, then the secondary
-- ones) with nil where nothing is learned: read by position.
function Professions.Scan()
    if not (GetProfessions and GetProfessionInfo) then return nil end
    local slots = { GetProfessions() }
    local lines, count = {}, 0
    for i = 1, 6 do
        local index = slots[i]
        if type(index) == "number" and Util.Readable(index) then
            local _, _, rank, maxRank, _, _, line = GetProfessionInfo(index)
            line = Util.Readable(line) and Util.Int(line, 1, 9999)
            if line and count < Professions.MAX_LINES then
                local known = {}
                if IsPlayerSpell then
                    for _, id in ipairs(recipesOfLine(line)) do
                        if IsPlayerSpell(id) then known[#known + 1] = id end
                    end
                end
                lines[line] = {
                    r = Util.Int(rank, 0, 1000) or 0,
                    m = Util.Int(maxRank, 0, 1000) or 0,
                    n = #known,
                    rc = Professions.EncodeIds(known),
                }
                count = count + 1
            end
        end
    end
    return { l = lines }
end

-- Seconds left from a (start, duration) pair, 0 when ready, nil when unreadable.
-- `start` is on the computer's own clock (GetTime: seconds since it was turned
-- on). A cooldown started before the last restart is older than that clock: the
-- game's 32-bit milliseconds wrap, so `start` comes back about 49.7 days in the
-- future (or negative). Bug Kawa 2026-12-23: a 4-day Mooncloth was wrong after a restart.
local WRAP = 2 ^ 32 / 1000
Professions.WRAP = WRAP
local function leftOf(start, duration)
    if not Util.Readable(start, duration) or not (Util.Finite(start) and Util.Finite(duration)) then return nil end
    if duration <= 1.5 or start == 0 then return 0 end     -- ready (or only the global cooldown)
    local now = GetTime()
    if start > now + 60 then start = start - WRAP end
    local left = start + duration - now
    return left > 0 and left or 0
end

-- Seconds until a spell is ready, or 0; nil when unreadable (combat).
local function spellLeft(spellID)
    local get = C_Spell and C_Spell.GetSpellCooldown
    if not get then return nil end
    local ok, info = pcall(get, spellID)
    if not ok or type(info) ~= "table" then return nil end
    return leftOf(info.startTime, info.duration)
end

-- Seconds until an item's use is ready. The Salt Shaker's cooldown belongs
-- to the item, not to a spell. Three spellings of the API exist; a client
-- may answer nothing on one of them, so the next one is tried (lesson from
-- Ultimate Profession Master).
local function itemLeft(itemID)
    local tries = {
        C_Container and C_Container.GetItemCooldown,
        C_Item and C_Item.GetItemCooldown,
        _G.GetItemCooldown,
    }
    for _, f in ipairs(tries) do
        if f then
            local ok, a, b = pcall(f, itemID)
            local start, duration = a, b
            if ok and type(a) == "table" then start, duration = a.startTime, a.duration end
            local left = ok and leftOf(start, duration)
            if left and left > 0 then return left end
        end
    end
    return 0
end
Professions._ItemLeft = itemLeft

local function knowsCooldown(spellID, data)
    if data.item then
        local count = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(data.item, true)) or 0
        return Util.Readable(count) and count > 0
    end
    return IsPlayerSpell and IsPlayerSpell(spellID) or false
end

function Professions.ScanCooldowns()
    local now = Util.Now()
    local out = {}
    for spellID, data in pairs(ns.CooldownData or {}) do
        if knowsCooldown(spellID, data) then
            local left
            if data.item then left = itemLeft(data.item) else left = spellLeft(spellID) end
            if left == nil then return nil end        -- try again out of combat
            out[spellID] = left > 0 and math.floor(now + left + 0.5) or 0
        end
    end
    return { c = out }
end

----------------------------------------------------------------------
-- Publishing
----------------------------------------------------------------------
local lastProf, lastCd

local function remember(field, value)
    local who = ns.Characters.Me()
    if not who then return end
    local c = Store.Account().chars[who.key]
    if c then c[field] = value end
end

function Professions.Update()
    -- Not ready to publish yet: read again later, or this change would be
    -- remembered as sent and never reach the guild.
    if not ns.Transport.MyKey() then return end
    local prof = Professions.Scan()
    if prof then
        remember("prof", prof)
        local text = ns.Codec.Encode(prof)
        if text ~= lastProf then
            lastProf = text
            Replica.Publish("prof", prof)
        end
    end
    local cd = Professions.ScanCooldowns()
    if cd then
        remember("cd", cd)
        local text = ns.Codec.Encode(cd)
        if text ~= lastCd then
            lastCd = text
            Replica.Publish("cd", cd)
        end
    end
    Bus.Emit("Professions.Updated")
end

----------------------------------------------------------------------
-- Reading anyone's
----------------------------------------------------------------------
-- A character's professions: { [line] = { rank, max, count, ids } } or nil.
function Professions.Of(charKey)
    local rec = Replica.Get("prof", charKey)
    local data = rec and rec.d
    if not data then
        local mine = Store.Account().chars[charKey]
        data = mine and mine.prof
    end
    if not data then return nil end
    local out = {}
    for line, p in pairs(data.l) do
        out[line] = { rank = p.r, max = p.m, count = p.n, ids = p.rc and Professions.DecodeIds(p.rc) or {} }
    end
    return out, rec and rec.c ~= false
end

-- A character's cooldowns: { [spellID] = readyAt } or nil.
function Professions.CooldownsOf(charKey)
    local rec = Replica.Get("cd", charKey)
    local data = rec and rec.d
    if not data then
        local mine = Store.Account().chars[charKey]
        data = mine and mine.cd
    end
    if not (data and data.c) then return nil end
    -- Versions before 0.43.0 share the wrapped time (see leftOf): put it right.
    local out, now = {}, Util.Now()
    for spellID, at in pairs(data.c) do
        local d = ns.CooldownData and ns.CooldownData[spellID]
        if d and at - now > d.hours * 3600 * 2 then at = math.max(0, math.floor(at - WRAP + 0.5)) end
        out[spellID] = at
    end
    return out
end

-- Who in the guild knows a recipe: { charKey, ... }.
function Professions.WhoKnows(recipeID)
    local out = {}
    for key, rec in Replica.Each("prof") do
        local r = ns.RecipeData.recipes[recipeID]
        local p = r and rec.d.l[r[1]]
        if p and p.rc then
            for _, id in ipairs(Professions.DecodeIds(p.rc) or {}) do
                if id == recipeID then out[#out + 1] = key break end
            end
        end
    end
    return out
end

function Professions:OnEnable()
    local function soon()
        ns.Coalesce("professions.update", 5, function() ns.OutOfCombat(Professions.Update) end)
    end
    ns.After(25, soon)
    Bus.On("SKILL_LINES_CHANGED", soon)
    Bus.On("NEW_RECIPE_LEARNED", soon)
    Bus.On("TRADE_SKILL_LIST_UPDATE", soon)
    Bus.On("BAG_UPDATE_COOLDOWN", function()
        ns.Coalesce("professions.cooldowns", 10, function() ns.OutOfCombat(Professions.Update) end)
    end)
    Bus.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
        if unit == "player" and Util.Readable(spellID) and ns.CooldownData and ns.CooldownData[spellID] then
            ns.After(2, soon)
        end
    end)
end
