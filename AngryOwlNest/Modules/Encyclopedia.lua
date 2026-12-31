----------------------------------------------------------------------
-- Angry Owl Nest - Encyclopedia (D54)
--
-- Kawa (2026-12-11): an in-game encyclopedia, in its own menu entry:
-- Spells (every class), Macros (every class), Hunter pets, and the Guides.
--
--   Spells   read from the game itself, never from a website: each client
--            reads its own class's spellbook (learned spells, and the
--            spells still to learn when the game lists them) and keeps it
--            account-wide, so every alt adds its class. A character shares
--            its list with the guild only when it knows a spell the guild
--            lacks for that class, so a few records cover all nine classes.
--            Names, icons, ranks and tooltips come from the player's game.
--   Macros   our own library (Data/Macros.lua), names swapped for the
--            player's game language; copy it, or make it in one click.
--   Pets     hunter pet skills and the beasts that teach them
--            (Data/PetSkills.lua, AllTheThings' MIT Forever data).
--
--   "book"  one record per character: { u, c = class file ("WARRIOR"), s = { id * 100 + level } }
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Replica = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Replica
local Enc = ns:Module("Encyclopedia", { deps = { "Replica", "Players" } })
ns.Encyclopedia = Enc

Enc.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
Enc.MAX_SPELLS = 300
Enc.SHARE_DELAY = 120            -- seconds after login: time for the guild's records to arrive
Enc.MACRO_MAX = 255

local S = Schema
Enc.SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), c = S.Text(12), s = S.List(S.Int(1, 2 ^ 31), Enc.MAX_SPELLS) })
Replica.Kind("book", { schema = Enc.SCHEMA, max = 800 })

local function call(fn, ...)
    if not fn then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
    return nil
end

----------------------------------------------------------------------
-- Spells: what the player's game says about a spell id
----------------------------------------------------------------------
function Enc.SpellName(id)
    local n = C_Spell and call(C_Spell.GetSpellName, id)
    if not n and C_Spell and C_Spell.GetSpellInfo then
        local info = call(C_Spell.GetSpellInfo, id)
        n = info and info.name
    end
    if not n and GetSpellInfo then n = call(GetSpellInfo, id) end
    return type(n) == "string" and n ~= "" and n or nil
end

-- A spell new in WoW Forever, id unknown: its name when this character
-- knows it (the game finds spellbook spells by their name).
function Enc.KnownSpellName(name)
    if not (C_Spell and C_Spell.GetSpellInfo) then return nil end
    local info = call(C_Spell.GetSpellInfo, name)
    local n = type(info) == "table" and info.name
    return type(n) == "string" and n ~= "" and n or nil
end

-- The icon of a macro: its first spell's, else a question mark.
function Enc.MacroIcon(m)
    local first = m.b:match("{([^}]+)}")
    local id = first and ns.MacroData.spells[first]
    if id and id > 0 then return Enc.SpellIcon(id) end
    if first and C_Spell and C_Spell.GetSpellTexture then
        local t = call(C_Spell.GetSpellTexture, first)
        if t then return t end
    end
    return 134400
end

function Enc.SpellIcon(id)
    return (C_Spell and call(C_Spell.GetSpellTexture, id)) or 134400   -- the question mark
end

function Enc.SpellRank(id)
    local r = C_Spell and call(C_Spell.GetSpellSubtext, id)
    return type(r) == "string" and r or ""
end

local function levelLearned(id)
    local lv = (C_Spell and call(C_Spell.GetSpellLevelLearned, id)) or call(GetSpellLevelLearned, id)
    lv = tonumber(lv) or 0
    return (lv >= 0 and lv <= 99) and math.floor(lv) or 0
end

local function encode(id, lv) return id * 100 + (lv or 0) end
local function decode(v) return math.floor(v / 100), v % 100 end
Enc._encode, Enc._decode = encode, decode

-- The spell ids of my class in the game's spellbook: { [id] = level }.
-- The first spellbook line ("General": racials, auto attack) is skipped.
function Enc.ReadSpellbook()
    local out = {}
    local SB = C_SpellBook
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    local types = Enum and Enum.SpellBookItemType
    if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookItemInfo then
        for line = 2, call(SB.GetNumSpellBookSkillLines) or 0 do
            local li = call(SB.GetSpellBookSkillLineInfo, line)
            if li and not li.offSpecID and not li.shouldHide then
                for i = li.itemIndexOffset + 1, li.itemIndexOffset + li.numSpellBookItems do
                    local it = call(SB.GetSpellBookItemInfo, i, bank)
                    local ok = it and it.spellID and (not types or it.itemType == types.Spell or it.itemType == types.FutureSpell)
                    if ok and Util.Readable(it.spellID) then out[it.spellID] = levelLearned(it.spellID) end
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
        for tab = 2, call(GetNumSpellTabs) or 0 do
            local _, _, offset, n = call(GetSpellTabInfo, tab)
            for i = (offset or 0) + 1, (offset or 0) + (n or 0) do
                local kind, id = call(GetSpellBookItemInfo, i, "spell")
                if (kind == "SPELL" or kind == "FUTURESPELL") and id then out[id] = levelLearned(id) end
            end
        end
    end
    return out
end

local function myClass()
    local _, class = UnitClass("player")
    return class
end

local function book()
    local a = Store.Account()
    if type(a.book) ~= "table" then a.book = {} end
    return a.book
end

-- Read my spellbook and keep it with what this account already knew of the class.
-- Returns my class and the list of ids the game showed now.
function Enc.Scan()
    local class = myClass()
    if not class then return nil end
    local now = Enc.ReadSpellbook()
    local b = book()
    b[class] = type(b[class]) == "table" and b[class] or {}
    for id, lv in pairs(now) do
        if not b[class][id] or (lv > 0 and b[class][id] ~= lv) then b[class][id] = lv end
    end
    return class, now
end

-- Every spell known for a class: { {id, lvl} }, by level then name.
function Enc.ClassSpells(class)
    local all = {}
    for id, lv in pairs(book()[class] or {}) do all[id] = lv end
    for _, rec in Replica.Each("book") do
        if rec.d and rec.d.c == class then
            for _, v in ipairs(rec.d.s) do
                local id, lv = decode(v)
                if not all[id] or (all[id] == 0 and lv > 0) then all[id] = lv end
            end
        end
    end
    local out = {}
    for id, lv in pairs(all) do out[#out + 1] = { id = id, lvl = lv, name = Enc.SpellName(id) or ("#" .. id) } end
    table.sort(out, function(a, b)
        if a.lvl ~= b.lvl then return a.lvl < b.lvl end
        return a.name < b.name
    end)
    return out
end

-- Share my class's list when it teaches the guild something new.
function Enc.Share()
    if InCombatLockdown and InCombatLockdown() then return false end
    local class, now = Enc.Scan()
    if not class or not next(now) then return false end
    local me = ns.Transport.MyKey()
    local known = {}
    for who, rec in Replica.Each("book") do
        if who ~= me and rec.d and rec.d.c == class then
            for _, v in ipairs(rec.d.s) do known[(decode(v))] = true end
        end
    end
    local list, new = {}, false
    for id, lv in pairs(now) do
        list[#list + 1] = encode(id, lv)
        if not known[id] then new = true end
    end
    if not new then return false end
    table.sort(list)
    while #list > Enc.MAX_SPELLS do table.remove(list) end
    local old = me and Replica.Get("book", me)
    if old and old.d and old.d.c == class and table.concat(old.d.s, ",") == table.concat(list, ",") then return false end
    local u = math.max(Util.Now(), (old and old.d and old.d.u or 0) + 1)
    return Replica.Publish("book", { u = u, c = class, s = list })
end

----------------------------------------------------------------------
-- Macros
----------------------------------------------------------------------
-- The text of a macro in the player's game language, and the spells the
-- game does not know ({} when all are fine).
function Enc.MacroText(m)
    local missing = {}
    local spells = ns.MacroData.spells
    local text = m.b:gsub("{([^}]+)}", function(name)
        local id = spells[name]
        local local_
        if id == 0 then local_ = Enc.KnownSpellName(name)   -- new in Forever: by name, from the spellbook
        else local_ = id and Enc.SpellName(id) end
        if not local_ then missing[#missing + 1] = name end
        return local_ or name
    end)
    return text, missing
end

-- The macros for a class (its own, then those for every class).
function Enc.Macros(class)
    local out = {}
    for _, m in ipairs(ns.MacroData.macros[class] or {}) do out[#out + 1] = m end
    for _, m in ipairs(ns.MacroData.macros.ALL) do out[#out + 1] = m end
    return out
end

-- Make (or update) the macro in the game's macro list, for this character.
-- Returns true, or nil and an error text.
function Enc.MakeMacro(m)
    if InCombatLockdown and InCombatLockdown() then return nil, "Not in combat." end
    local text, missing = Enc.MacroText(m)
    if #missing > 0 then return nil, "A spell of this macro is not in this game." end
    if #text > Enc.MACRO_MAX then return nil, "This macro is too long for the game." end
    if not CreateMacro then return nil, "The game refused." end
    local name = m.t:sub(1, 16)
    local idx = GetMacroIndexByName and call(GetMacroIndexByName, name) or 0
    local ok
    if idx and idx > 0 then
        ok = pcall(EditMacro, idx, name, "INV_MISC_QUESTIONMARK", text)
    else
        local nChar = 0
        if GetNumMacros then nChar = select(2, GetNumMacros()) or 0 end
        local maxChar = MAX_CHARACTER_MACROS or 18
        if nChar >= maxChar then return nil, "Your character's macro list is full." end
        ok = pcall(CreateMacro, name, "INV_MISC_QUESTIONMARK", text, true)
    end
    if not ok then return nil, "The game refused." end
    return true
end

-- /nest macros: every spell id of the library against the game (names must
-- match on an English client). Returns the lines to print.
function Enc.CheckMacros()
    local bad = {}
    for name, id in pairs(ns.MacroData.spells) do
        local n = id > 0 and Enc.SpellName(id) or Enc.KnownSpellName(name)
        if id == 0 and not n then n = name end     -- new Forever spell this character does not know: not checkable
        if not n then bad[#bad + 1] = name .. " (" .. id .. "): not in this game"
        elseif GetLocale and GetLocale() == "enUS" and n ~= name then bad[#bad + 1] = name .. " (" .. id .. "): the game says " .. n end
    end
    table.sort(bad)
    return bad
end

----------------------------------------------------------------------
-- Hunter pets
----------------------------------------------------------------------
-- Warnings under a rank, by spell id. Here and not in Data/PetSkills.lua, which is generated.
Enc.PET_WARNINGS = {
    -- Swipe rank 5. Player reports 24 Nov - 27 Dec 2026 (US forum 2427424, 2461689), no answer from Blizzard.
    [1264502] = "Ursius can lose this skill before you learn it (known bug, no fix from Blizzard yet): he is level 56, the skill needs 60. "
        .. "Once he is tamed: no flight, no hearthstone, no stable, no logout, no talent change. Use Swipe in fights until the chat says you learned it. "
        .. "Safer: Head Scratcher, level 60, keeps it. A quest makes him appear: if yours is done, ask a player who still has it.",
}

-- The pet skills matching a search (skill, family, beast or zone).
function Enc.PetSkills(text)
    local q = Util.Lower(text or "")
    local out = {}
    for _, sk in ipairs(ns.PetSkillData.skills) do
        local hit = q == "" or Util.Lower(sk.n):find(q, 1, true)
        if not hit then
            for _, r in ipairs(sk.r) do
                for _, b in ipairs(r.b) do
                    if Util.Lower(b):find(q, 1, true) then hit = true break end
                end
                if hit then break end
            end
        end
        if hit then out[#out + 1] = sk end
    end
    return out
end

----------------------------------------------------------------------
-- Warlock demons (Data/Demons.lua + Data/DemonSkills.lua, AllTheThings' MIT Forever data)
----------------------------------------------------------------------
-- The demons in summon order, each with .skillList = its skills (rank lists).
function Enc.Demons()
    if Enc.demons then return Enc.demons end
    local by = {}
    for _, sk in ipairs(ns.DemonSkillData.skills) do
        by[sk.d] = by[sk.d] or {}
        table.insert(by[sk.d], sk)
    end
    for _, d in ipairs(ns.DemonData) do d.skillList = by[d.skills or d.key] or {} end
    Enc.demons = ns.DemonData
    return Enc.demons
end

function Enc:OnEnable()
    local function later() ns.Coalesce("encyclopedia.share", 30, function() ns.OutOfCombat(Enc.Share) end) end
    ns.After(Enc.SHARE_DELAY + math.random(0, 60), function() ns.OutOfCombat(Enc.Share) end)   -- spread: two players of a class logging in together rarely both share
    Bus.On("LEARNED_SPELL_IN_TAB", later)
    Bus.On("PLAYER_LEVEL_UP", later)
    Bus.On("Replica.Changed", function(_, kind) if kind == "book" then Bus.Emit("Encyclopedia.Changed") end end)
end
