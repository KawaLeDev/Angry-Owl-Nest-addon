----------------------------------------------------------------------
-- Angry Owl Nest - Characters
--
-- Reads the logged-in character (level, class, item level, gold, gear),
-- keeps every character of this account in the account-wide database, and
-- publishes the character's record ("char") to the guild.
--
-- The record names the account's other characters in this guild (`alts`).
-- Players.lua links two characters only when each one lists the other in its
-- own record: nobody can attach a character to someone else's account.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Store, Guild, Replica = ns.Util, ns.Schema, ns.Bus, ns.Store, ns.Guild, ns.Replica
local Characters = ns:Module("Characters", { deps = { "Replica" } })
ns.Characters = Characters

local S = Schema
local KEY = S.Str(64)
Characters.SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19 }   -- 4 is the shirt

Characters.GEAR = S.Obj({
    id = S.Int(1, 9999999),
    e = S.Opt(S.Int(1, 999999)),          -- enchant
    b = S.Opt(S.List(S.Int(1, 999999), 8)),   -- bonus ids (random suffixes on Forever)
    il = S.Opt(S.Int(1, 1000)),
    q = S.Opt(S.Int(0, 8)),
})

Characters.SCHEMA = S.Obj({
    acct = S.Str(16, "^%w+$"),
    name = S.Text(48),
    class = S.Str(16, "^%u+$"),
    race = S.Opt(S.Str(24, "^%w+$")),
    lvl = S.Int(1, 100),
    il = S.Opt(S.Int(0, 1000)),
    g = S.Opt(S.Int(0, 1e12)),             -- copper, only when the player shares it
    gear = S.Opt(S.Map(S.Int(1, 19), Characters.GEAR, 19)),
    alts = S.List(KEY, 24),
    main = S.Opt(KEY),
    nick = S.Opt(S.Text(24)),               -- what the guild calls this player (D86, 0.19.0)
    v = S.Opt(S.Str(16, "^[%w%.%-]+$")),    -- add-on version (officers see who should update)
    tags = S.Opt(S.List(S.Tag(), 16)),      -- THIS character's tags (Characters.TAGS); before 0.9: the player's
    -- The tags of every character of the account in this guild (key -> tags), so a
    -- player can tag an alt without logging it in. Only counted for the player's own
    -- linked characters (Modules/Players.lua).
    ct = S.Opt(S.Map(KEY, S.List(S.Tag(), 16), 25)),
    -- 0.31.0 on (Kawa 2026-12-17, roster summary): the talent tree with the most
    -- points (t = 1..3, n = its name) and the role it gives. Read by the add-on, nothing to fill in.
    -- 0.33.0 on: p = the points in each tree, "5/46/0" (shown in the roster's player Summary).
    sp = S.Opt(S.Obj({ t = S.Int(1, 4), n = S.Opt(S.Text(32)), r = S.Opt(S.Tag()), p = S.Opt(S.Str(16, "^[%d/]+$")) })),
    -- 0.32.0 on (Kawa 2026-12-17): the specs the player picked by hand on My characters,
    -- for every character of the account (key -> 1 or 2 talent trees, main spec first).
    -- The roster summary uses them before the talents read by the add-on (sp).
    cs = S.Opt(S.Map(KEY, S.List(S.Int(1, 3), 2), 25)),
})

-- Tags a player can put on themselves (User > My characters > Tags). The list may grow:
-- older versions accept any well-formed tag and show only the ones they know.
Characters.TAGS = { "raider", "pvp", "pve", "rp", "crafter", "farmer", "leveling", "casual" }
Characters.MAX_TAGS = 8

Replica.Kind("char", { schema = Characters.SCHEMA, max = 800 })

----------------------------------------------------------------------
-- Identity
----------------------------------------------------------------------
local me   -- { key, name }

function Characters.Me()
    if me then return me end
    if not UnitFullName then return nil end
    local first, surname = UnitFullName("player")
    if not (Util.Readable(first, surname) and type(first) == "string") then return nil end
    local name = (type(surname) == "string" and surname ~= "") and (first .. " " .. surname) or first
    me = { name = name, key = Util.Lower(name) }
    return me
end

----------------------------------------------------------------------
-- Reading the character
----------------------------------------------------------------------
-- item:ID:enchant:gem1:gem2:gem3:gem4:suffix:unique:level:spec:modifiers:context:numBonus:bonus...
function Characters.ParseItemLink(link)
    if type(link) ~= "string" then return nil end
    local body = link:match("item:([%-%d:]+)")
    if not body then return nil end
    local f = {}
    for field in (body .. ":"):gmatch("([^:]*):") do f[#f + 1] = field end
    local id = Util.Int(tonumber(f[1]), 1, 9999999)
    if not id then return nil end
    local out = { id = id }
    local e = Util.Int(tonumber(f[2]), 1, 999999)
    if e then out.e = e end
    local nb = Util.Int(tonumber(f[13]), 0, 16)
    if nb and nb > 0 then
        local b = {}
        for i = 14, math.min(13 + nb, 13 + 8) do
            local v = Util.Int(tonumber(f[i]), 1, 999999)
            if v then b[#b + 1] = v end
        end
        if #b > 0 then out.b = b end
    end
    return out
end

-- A link the client can show in a tooltip, rebuilt from a stored piece.
function Characters.ItemLink(g)
    if type(g) ~= "table" or not g.id then return nil end
    local bonus = ""
    if g.b and #g.b > 0 then bonus = #g.b .. ":" .. table.concat(g.b, ":") end
    return string.format("item:%d:%s:::::::::::%s", g.id, g.e and tostring(g.e) or "", bonus)
end

local function readGear()
    local gear, total, n = {}, 0, 0
    for _, slot in ipairs(Characters.SLOTS) do
        local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
        if link and Util.Readable(link) then
            local g = Characters.ParseItemLink(link)
            if g then
                local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
                if getInfo then
                    local _, _, quality, ilvl = getInfo(link)
                    if Util.Readable(quality, ilvl) then
                        g.q = Util.Int(quality, 0, 8)
                        g.il = Util.Int(ilvl, 1, 1000)
                    end
                end
                gear[slot] = g
                if g.il then total, n = total + g.il, n + 1 end
            end
        end
    end
    return gear
end

local function readItemLevel()
    if GetAverageItemLevel then
        local _, equipped = GetAverageItemLevel()
        if Util.Readable(equipped) and Util.Finite(equipped) then return math.floor(equipped + 0.5) end
    end
    return nil
end

-- This character's record, as it would be published.
-- The role each talent tree gives (classic tree order). Feral counts as tank:
-- most guilds use their bear druids there. Unknown classes: DPS.
Characters.TREE_ROLE = {
    WARRIOR = { "dps", "dps", "tank" }, PALADIN = { "heal", "tank", "dps" }, DRUID = { "dps", "tank", "heal" },
    PRIEST = { "heal", "heal", "dps" }, SHAMAN = { "dps", "dps", "heal" },
}
Characters.TREE_NAMES = {
    WARRIOR = { "Arms", "Fury", "Protection" }, PALADIN = { "Holy", "Protection", "Retribution" },
    HUNTER = { "Beast Mastery", "Marksmanship", "Survival" }, ROGUE = { "Assassination", "Combat", "Subtlety" },
    PRIEST = { "Discipline", "Holy", "Shadow" }, SHAMAN = { "Elemental", "Enhancement", "Restoration" },
    MAGE = { "Arcane", "Fire", "Frost" }, WARLOCK = { "Affliction", "Demonology", "Destruction" },
    DRUID = { "Balance", "Feral", "Restoration" },
}

-- Short tree names, for "Arms 5 - Fury 46 - Prot 0" (roster player Summary).
Characters.TREE_SHORT = {
    WARRIOR = { "Arms", "Fury", "Prot" }, PALADIN = { "Holy", "Prot", "Ret" }, HUNTER = { "BM", "MM", "Surv" },
    ROGUE = { "Assa", "Combat", "Sub" }, PRIEST = { "Disc", "Holy", "Shadow" }, SHAMAN = { "Ele", "Enh", "Resto" },
    MAGE = { "Arcane", "Fire", "Frost" }, WARLOCK = { "Affli", "Demo", "Destro" }, DRUID = { "Balance", "Feral", "Resto" },
}

-- My main talent tree, read from the game: the tree with the most points.
-- Forever 1.60.1 (Gethe/wow-ui-source branch `forever`, SpecializationInfoDocumentation,
-- checked 2026-12-17): no GetTalentTabInfo; C_SpecializationInfo.GetSpecializationInfo(i)
-- returns pointsSpent as its 7th value, one call per classic tree. GetSpecialization()
-- alone did not follow talent changes in game (Kawa, 2026-12-17), so it is only the
-- last resort when no tree reports points.
local function specInfo(i)
    local api = C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo or GetSpecializationInfo
    if not api then return nil end
    local ok, _, nm, _, _, role, _, pts = pcall(api, i)
    if not (ok and Util.Readable(nm, role, pts)) then return nil end
    role = (role == "TANK" and "tank") or (role == "HEALER" and "heal") or (role == "DAMAGER" and "dps") or nil
    return type(nm) == "string" and nm or nil, role, tonumber(pts) or 0
end

function Characters.ReadSpec(class)
    local best, bestPts
    local points = {}
    local function consider(i, nm, pts, role)
        points[i] = math.max(0, math.floor(pts))
        if pts > (bestPts or 0) then best, bestPts = { t = i, n = nm, r = role }, pts end
    end
    if GetNumTalentTabs and GetTalentTabInfo then
        local okN, n = pcall(GetNumTalentTabs)
        n = okN and tonumber(n) or 0
        for i = 1, math.min(n, 4) do
            local ok, r1, r2, r3, _, r5 = pcall(GetTalentTabInfo, i)
            if ok and Util.Readable(r1, r2, r3, r5) then
                -- Old shape: name, icon, points. Newer classic: id, name, description, icon, points.
                local nm, pts
                if type(r1) == "number" then nm, pts = r2, r5 else nm, pts = r1, r3 end
                consider(i, type(nm) == "string" and nm or nil, tonumber(pts) or 0)
            end
        end
    end
    if not best then
        for i = 1, 4 do
            local nm, role, pts = specInfo(i)
            if nm or pts then consider(i, nm, pts or 0, role) end
        end
    end
    if best and #points >= 2 then best.p = table.concat(points, "/", 1, math.min(#points, 3)) end
    if not best and GetSpecialization then
        local ok, i = pcall(GetSpecialization)
        if ok and type(i) == "number" and i >= 1 and i <= 4 then
            local nm, role = specInfo(i)
            best = { t = i, n = nm, r = role }
        end
    end
    if not best then return nil end
    local names = Characters.TREE_NAMES[class or ""]
    best.n = Util.CleanText(best.n or (names and names[best.t]) or "", 32)
    if best.n == "" then best.n = nil end
    best.r = best.r or ((Characters.TREE_ROLE[class or ""] or {})[best.t]) or "dps"
    return best
end

function Characters.Snapshot()
    local who = Characters.Me()
    if not who then return nil end
    local acct = Store.Account()
    local settings = Store.Settings()
    local _, class = UnitClass("player")
    local race
    if UnitRace then race = select(2, UnitRace("player")) end
    local level = UnitLevel and UnitLevel("player")
    if not Util.Readable(class, race, level) then return nil end
    local rec = {
        acct = acct.id,
        name = who.name,
        class = class,
        race = type(race) == "string" and race:gsub("[^%w]", "") or nil,
        lvl = Util.Int(level, 1, 100) or 1,
        il = readItemLevel(),
        alts = {},
        v = ns.VERSION,
        tags = Characters.Tags(who.key),
    }
    local okSp, sp = pcall(Characters.ReadSpec, class)
    if okSp and sp then rec.sp = sp end
    if settings.share.gold then
        local money = GetMoney and GetMoney()
        if Util.Readable(money) then rec.g = Util.Int(money, 0, 1e12) end
    end
    if settings.share.gear then rec.gear = readGear() end
    -- The account's other characters in this guild.
    local guild = Guild.Name()
    for key, c in pairs(acct.chars) do
        if key ~= who.key and c.guild == guild and #rec.alts < 24 then rec.alts[#rec.alts + 1] = key end
    end
    table.sort(rec.alts)
    local ct, any = { [who.key] = rec.tags }, #rec.tags > 0
    for _, key in ipairs(rec.alts) do
        ct[key] = Characters.Tags(key)
        if #ct[key] > 0 then any = true end
    end
    if any then rec.ct = ct end
    local cs, anySpec = {}, false
    for _, key in ipairs({ who.key, unpack(rec.alts) }) do
        local list = Characters.Specs(key)
        if #list > 0 then cs[key], anySpec = list, true end
    end
    if anySpec then rec.cs = cs end
    if type(acct.main) == "string" and (acct.main == who.key or acct.chars[acct.main]) then rec.main = acct.main end
    if type(acct.nick) == "string" and acct.nick ~= "" then rec.nick = acct.nick end
    return rec
end

-- Specs picked by hand (Kawa 2026-12-17, My characters): Store.Account().charSpecs[key]
-- = 1 or 2 talent trees (1..3), main spec first.
Characters.MAX_SPECS = 2
function Characters.Specs(key)
    local all = Store.Account().charSpecs
    local list = type(all) == "table" and all[key]
    local out, seen = {}, {}
    for _, t in ipairs(type(list) == "table" and list or {}) do
        t = tonumber(t)
        if t and t >= 1 and t <= 3 and t == math.floor(t) and not seen[t] and #out < Characters.MAX_SPECS then
            out[#out + 1], seen[t] = t, true
        end
    end
    return out
end

-- Save one of my characters' specs ({} clears them) and share them.
function Characters.SetSpecs(key, list)
    local acct = Store.Account()
    if not (key and (acct.chars[key] or (Characters.Me() and Characters.Me().key == key))) then return false end
    acct.charSpecs = type(acct.charSpecs) == "table" and acct.charSpecs or {}
    acct.charSpecs[key] = list
    acct.charSpecs[key] = Characters.Specs(key)
    if #acct.charSpecs[key] == 0 then acct.charSpecs[key] = nil end
    Characters.Update()
    return true
end

-- A talent tree as { t, n = its name, r = the role it gives }.
function Characters.SpecOf(class, t)
    local names = Characters.TREE_NAMES[class or ""]
    return { t = t, n = names and names[t], r = (Characters.TREE_ROLE[class or ""] or {})[t] or "dps" }
end

-- Keep this character in the account's list.
local function remember(rec)
    local who = Characters.Me()
    if not (who and rec) then return end
    local acct = Store.Account()
    local c = acct.chars[who.key] or {}
    c.name, c.class, c.level, c.il = rec.name, rec.class, rec.lvl, rec.il
    c.race, c.g = rec.race, rec.g
    c.gear = rec.gear
    c.guild = Guild.Name()
    c.last = Util.Now()
    acct.chars[who.key] = c
end

-- Read, remember and publish. `quiet`: remember only.
function Characters.Update(quiet)
    local rec = Characters.Snapshot()
    if not rec then return false end
    remember(rec)
    Bus.Emit("Characters.Updated")
    if quiet or not Guild.InGuild() then return true end
    return Replica.Publish("char", rec)
end

-- This account's characters: { [key] = { name, class, level, ... } }.
function Characters.Mine()
    return Store.Account().chars
end

local TAG_LABELS = { raider = "Raider", pvp = "PvP", pve = "PvE", rp = "RP", crafter = "Crafter", farmer = "Farmer",
    leveling = "Leveling", casual = "Casual" }
function Characters.TagLabel(t) return TAG_LABELS[t] and ns.L[TAG_LABELS[t]] or nil end

-- "Raider, PvP" for a list of tags (unknown ones, from newer versions, are skipped).
function Characters.TagText(tags)
    local out = {}
    for _, t in ipairs(tags or {}) do
        local label = Characters.TagLabel(t)
        if label then out[#out + 1] = label end
    end
    return table.concat(out, ", ")
end

-- Tags are per character (User > My characters > Tags): my PvP character, my crafter...
-- Stored in Store.Account().charTags[key]. Before 0.9 they were account-wide
-- (Store.Account().tags): the first read copies them onto every character.
local function tagStore()
    local acct = Store.Account()
    if type(acct.charTags) ~= "table" then
        acct.charTags = {}
        if type(acct.tags) == "table" and #acct.tags > 0 then
            for key in pairs(acct.chars or {}) do acct.charTags[key] = Util.Copy(acct.tags) end
            local who = Characters.Me()
            if who then acct.charTags[who.key] = Util.Copy(acct.tags) end
        end
        acct.tags = nil
    end
    return acct.charTags
end

local function clean(want)
    local out = {}
    if type(want) == "table" then
        local set = {}
        for _, t in ipairs(want) do set[t] = true end
        for _, t in ipairs(Characters.TAGS) do
            if set[t] and #out < Characters.MAX_TAGS then out[#out + 1] = t end
        end
    end
    return out
end

-- The tags of one of my characters (default: the one I play), in Characters.TAGS order.
function Characters.Tags(key)
    if not key then
        local who = Characters.Me()
        key = who and who.key
    end
    if not key then return {} end
    return clean(tagStore()[key])
end

-- Every tag of any of my characters (who an event "for raiders" alerts).
function Characters.AllTags()
    local set, out = {}, {}
    for _, tags in pairs(tagStore()) do for _, t in ipairs(tags) do set[t] = true end end
    local who = Characters.Me()
    for _, t in ipairs(Characters.Tags(who and who.key)) do set[t] = true end
    for _, t in ipairs(Characters.TAGS) do if set[t] then out[#out + 1] = t end end
    return out
end

-- Turn a tag on or off for one of my characters (default: the one I play), and share it.
function Characters.ToggleTag(tag, key)
    local known = false
    for _, t in ipairs(Characters.TAGS) do if t == tag then known = true end end
    if not known then return false end
    local who = Characters.Me()
    key = key or (who and who.key)
    if not key or (key ~= (who and who.key) and not Store.Account().chars[key]) then return false end
    local cur, out, had = Characters.Tags(key), {}, false
    for _, t in ipairs(cur) do
        if t == tag then had = true else out[#out + 1] = t end
    end
    if not had then out[#out + 1] = tag end
    tagStore()[key] = clean(out)
    Characters.Update()
    return true
end

-- The nickname the guild calls me (one per account, shared on every character).
Characters.NICK_MAX = 24
function Characters.Nick()
    local n = Store.Account().nick
    return type(n) == "string" and n ~= "" and n or nil
end
function Characters.SetNick(text)
    local n = tostring(text or ""):gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #n > Characters.NICK_MAX then n = n:sub(1, Characters.NICK_MAX) end
    Store.Account().nick = n ~= "" and n or nil
    Characters.Update()
    return true
end

function Characters.SetMain(key)
    local acct = Store.Account()
    if key ~= nil and not acct.chars[key] then return false end
    acct.main = key
    Characters.Update()
    return true
end

-- Forget one of this account's characters (deleted, renamed).
function Characters.Forget(key)
    local acct = Store.Account()
    local who = Characters.Me()
    if who and key == who.key then return false end
    acct.chars[key] = nil
    if acct.main == key then acct.main = nil end
    return true
end

----------------------------------------------------------------------
-- Events
----------------------------------------------------------------------
function Characters:OnEnable()
    Util.SetClientRealm(GetRealmName and GetRealmName())
    if Characters.Me() then ns.Transport._SetMyKey(Characters.Me().key) end
    ns.After(20, function() Characters.Update() end)
    local function soon() ns.Coalesce("characters.update", 10, function() ns.OutOfCombat(Characters.Update) end) end
    Bus.On("PLAYER_EQUIPMENT_CHANGED", soon)
    Bus.On("PLAYER_LEVEL_UP", soon)
    Bus.On("CHARACTER_POINTS_CHANGED", soon)          -- talents changed (classic event)
    Bus.On("PLAYER_TALENT_UPDATE", soon)
    -- Forever's talent frame works through the traits system (wow-ui-source `forever`).
    Bus.On("TRAIT_CONFIG_UPDATED", soon)
    Bus.On("ACTIVE_TALENT_GROUP_CHANGED", soon)
    Bus.On("PLAYER_SPECIALIZATION_CHANGED", soon)
    Bus.On("UNIT_INVENTORY_CHANGED", function(_, unit) if unit == "player" then soon() end end)
    Bus.On("PLAYER_MONEY", function()
        ns.Coalesce("characters.money", 120, function() ns.OutOfCombat(Characters.Update) end)
    end)
    Bus.On("PLAYER_LOGOUT", function() pcall(Characters.Update, true) end)
    Bus.On("Guild.Changed", function() ns.Coalesce("characters.guild", 5, function() Characters.Update(true) end) end)
end
