----------------------------------------------------------------------
-- Angry Owl Nest - Rolls on every raider's screen (D139)
--
-- When the master looter starts a roll (Modules/MasterLoot.lua), their add-on
-- also tells the group's add-ons, so each player who may roll gets a card with
-- the buttons (UI/RollCard.lua). The roll itself stays the game's own /roll,
-- read from the chat: players without the add-on roll by hand and count the same.
--
--   "lroll"  looter -> group: { n = roll id, i = item, l = "item:..." (the exact
--            version of it), m = sr | free | ms | os, s = seconds, w = who may
--            roll (absent: everyone) }. The same id again: the timer changed.
--   "lrend"  looter -> group: the roll is over { n, w = winner, r = roll, b = bonus }.
--   "lpass"  player -> looter (whisper): I pass { n }.
--
-- Pick-up players and friends of the guild hear them too (open kinds, group
-- channel). A roll is believed only from the player who runs the loot of my
-- own group; a pass counts only for the player who sent it. Nothing is stored.
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus = ns.Util, ns.Schema, ns.Bus
local Rolls = ns:Module("LootRolls", { deps = { "Protocol", "MasterLoot", "Trial" } })
ns.LootRolls = Rolls

Rolls.RESULT = 5                   -- seconds the result stays on screen
Rolls.GRACE = 3                    -- seconds the card waits for the result after the timer

local S = Schema
local ID = S.Str(12, "^%w+$")
Rolls.START = S.Obj({ n = ID, i = S.Int(1, 2 ^ 31 - 1), l = S.Opt(S.Str(160, "^item:[%-%d:]+$")), m = S.Tag(),
    s = S.Int(1, 600), w = S.Opt(S.List(S.Text(48), 40)) })
Rolls.END = S.Obj({ n = ID, w = S.Opt(S.Text(48)), r = S.Opt(S.Int(0, 1000)), b = S.Opt(S.Int(0, 100)) })
Rolls.PASS = S.Obj({ n = ID })

-- The buttons of a roll: { { kind, max } }, or nil for a mode this version does not know.
local BUTTONS = { sr = { { "sr", 100 } }, free = { { "free", 100 } }, os = { { "os", 99 } }, ms = { { "ms", 100 }, { "os", 99 } } }

local current                      -- { id, item, link, mode, buttons, seconds, endsAt, looter, demo, rolled, passed, over, winner, roll, bonus }
function Rolls.Current() return current end

local function clock() return GetTime and GetTime() or 0 end
local function changed() Bus.Emit("LootRolls.Changed", current) end

local function groupChannel()
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil
end

----------------------------------------------------------------------
-- Items my class cannot use (D150): no card, an automatic pass
----------------------------------------------------------------------
-- Highest armor type per class (Armor subclass: 1 cloth, 2 leather, 3 mail, 4 plate)
-- and the other armor subclasses it may use (6 shield, 7 libram, 8 idol, 9 totem).
Rolls.ARMOR = { MAGE = 1, PRIEST = 1, WARLOCK = 1, ROGUE = 2, DRUID = 2, HUNTER = 3, SHAMAN = 3, WARRIOR = 4, PALADIN = 4 }
Rolls.ARMOR_EXTRA = { WARRIOR = { [6] = true }, PALADIN = { [6] = true, [7] = true }, SHAMAN = { [6] = true, [9] = true },
    DRUID = { [8] = true } }
-- Weapon subclasses each class can learn (Classic rules, as on Forever): 0 1H axe, 1 2H axe, 2 bow, 3 gun,
-- 4 1H mace, 5 2H mace, 6 polearm, 7 1H sword, 8 2H sword, 10 staff, 13 fist, 15 dagger, 16 thrown,
-- 18 crossbow, 19 wand. 14 (misc) and 20 (fishing pole) are for everyone.
local function set(list) local t = {} for _, v in ipairs(list) do t[v] = true end return t end
Rolls.WEAPONS = {
    WARRIOR = set({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 }),
    PALADIN = set({ 0, 1, 4, 5, 6, 7, 8 }),
    HUNTER = set({ 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 }),
    ROGUE = set({ 2, 3, 4, 7, 13, 15, 16, 18 }),
    PRIEST = set({ 4, 10, 15, 19 }),
    SHAMAN = set({ 0, 1, 4, 5, 10, 13, 15 }),
    MAGE = set({ 7, 10, 15, 19 }),
    WARLOCK = set({ 7, 10, 15, 19 }),
    DRUID = set({ 4, 5, 10, 13, 15 }),
}
local ARMOR_CLASS, WEAPON_CLASS = 4, 2

local function myClass()
    if not UnitClass then return nil end
    local ok, _, file = pcall(UnitClass, "player")
    return ok and Util.Readable(file) and file or nil
end

-- "Classes: Warrior, Paladin" in the item's tooltip (tier pieces, class books): does it name mine?
local function classLineAllows(id)
    local get = C_TooltipInfo and C_TooltipInfo.GetItemByID
    if not get then return true end
    local ok, data = pcall(get, id)
    if not (ok and type(data) == "table" and type(data.lines) == "table") then return true end
    local okN, _, mine = pcall(UnitClass, "player")
    local prefix = (type(ITEM_CLASSES_ALLOWED) == "string" and ITEM_CLASSES_ALLOWED:gsub("%%s", "") or "Classes: ")
    for _, line in ipairs(data.lines) do
        local text = line.leftText
        if Util.Readable(text) and type(text) == "string" and text:sub(1, #prefix) == prefix then
            if not (okN and type(mine) == "string") then return true end
            return text:find(mine, #prefix + 1, true) ~= nil
        end
    end
    return true
end

-- Can my class use this item? Armor and weapons by type, class-only items by their
-- "Classes:" line; tokens, recipes, materials and anything unknown: yes.
function Rolls.CanUse(id, class)
    class = class or myClass()
    if not (class and Rolls.ARMOR[class] and id) then return true end
    local get = C_Item and C_Item.GetItemInfoInstant
    if get then
        local ok, _, _, _, equip, _, classID, sub = pcall(get, id)
        if ok and Util.Readable(classID, sub) and type(classID) == "number" and type(sub) == "number" then
            if classID == ARMOR_CLASS then
                local cloak = equip == "INVTYPE_CLOAK"
                if not cloak and sub >= 1 and sub <= 4 and sub > Rolls.ARMOR[class] then return false end
                if sub >= 6 and sub <= 9 and not (Rolls.ARMOR_EXTRA[class] or {})[sub] then return false end
            elseif classID == WEAPON_CLASS then
                if sub ~= 14 and sub ~= 20 and not Rolls.WEAPONS[class][sub] then return false end
            end
        end
    end
    return classLineAllows(id)
end

----------------------------------------------------------------------
-- On my screen
----------------------------------------------------------------------
local function forMe(who)
    local me = Util.UnitName("player")
    local full = ns.Transport.MyKey() or me
    if ns.Trial.Blocks(full) then return false end
    if not who then return true end
    for _, name in ipairs(who) do if ns.MasterLoot.SameName(name, full) then return true end end
    return false
end

-- Take the card away once the result has been seen, or when none comes.
local function closing(r)
    local at = r.closeAt or (r.endsAt + Rolls.GRACE)
    ns.After(math.max(0.1, at - clock()), function()
        if current ~= r then return end
        if clock() >= (r.closeAt or (r.endsAt + Rolls.GRACE)) - 0.1 then current = nil; changed() else closing(r) end
    end)
end

local function open(o)
    if current and current.id == o.id then
        current.endsAt, current.seconds = clock() + o.left, math.max(o.seconds, o.left)
        changed()
        return
    end
    o.buttons = BUTTONS[o.mode]
    if not o.buttons then return end
    o.endsAt = clock() + o.left
    current = o
    closing(o)
    changed()
end

local function over(id, winner, roll, bonus)
    local r = current
    if not r or r.id ~= id then return end
    r.over, r.winner, r.roll, r.bonus, r.closeAt = true, winner, roll, bonus, clock() + Rolls.RESULT
    changed()
    closing(r)
end

-- My click: the game's own roll, seen by the whole group.
function Rolls.Roll(max)
    local r = current
    if not r or r.rolled or r.passed or r.over then return false end
    if r.demo then
        r.rolled = math.random(1, max)
        changed()
        ns.MasterLoot.DemoRoll(r.rolled, max)
        return true
    end
    r.rolled, r.max = true, max              -- the number comes with the game's line
    if not RandomRoll or not pcall(RandomRoll, 1, max) then
        r.rolled = nil
        ns.Print(ns.L["The game refused the roll: type /roll %d."], max)
        return false
    end
    changed()
    return true
end

function Rolls.Pass()
    local r = current
    if not r or r.rolled or r.passed or r.over then return false end
    r.passed = true
    if r.looter then
        ns.Protocol.Send("lpass", { n = r.id }, { channel = "WHISPER", target = r.looter, priority = "alert" })
    elseif not r.demo then
        ns.MasterLoot.Passed(r.id, ns.Transport.MyKey())
    end
    current = nil
    changed()
    return true
end

-- My own number, from the game's line.
function Rolls._OnSystem(text)
    local r = current
    if not (r and r.rolled == true and type(text) == "string" and Util.Readable(text)) then return end
    local name, n, lo, hi = text:match(ns.Reserves._rollPattern())
    if not name or tonumber(lo) ~= 1 or tonumber(hi) ~= r.max then return end
    if not ns.MasterLoot.SameName(name, ns.Transport.MyKey() or Util.UnitName("player")) then return end
    r.rolled = tonumber(n)
    changed()
end

----------------------------------------------------------------------
-- The looter's side: tell the group
----------------------------------------------------------------------
local function started(_, d)
    local who
    if d.who then
        who = {}
        for _, name in pairs(d.who) do if #who < 40 then who[#who + 1] = Util.CleanText(name, 48) end end
        table.sort(who)
    end
    local left = math.max(1, math.floor(d.ends - Util.Now() + 0.5))
    local channel = groupChannel()
    if not d.demo and channel then
        local l = type(d.link) == "string" and d.link:match("|H(item:[%-%d:]+)") or nil
        ns.Protocol.Send("lroll", { n = d.rollId, i = d.id, l = l and #l <= 160 and l or nil, m = d.kind, s = left, w = who },
            { channel = channel, priority = "alert" })
    end
    -- The looter is a raider too.
    if d.demo or forMe(who) then
        open({ id = d.rollId, item = d.id, link = d.link, mode = d.kind, seconds = d.seconds, left = left, demo = d.demo ~= nil })
    end
end

local function ended(_, d)
    local w = d.winner and Util.CleanText(Util.DisplayName(d.winner) or d.winner, 48) or nil
    local b = (d.bonus or 0) > 0 and d.bonus or nil
    local channel = groupChannel()
    if not d.demo and channel then
        ns.Protocol.Send("lrend", { n = d.rollId, w = w, r = d.roll, b = b }, { channel = channel, priority = "alert" })
    end
    over(d.rollId, w, d.roll, b)
end

----------------------------------------------------------------------
-- Heard from the looter
----------------------------------------------------------------------
local function onStart(msg)
    local x = msg.data
    if not ns.MasterLoot.RunsLoot(msg.senderKey) then return end
    -- Held back during a boss fight, or slow: only the time that is left.
    local left = x.s - math.max(0, Util.Now() - msg.stamp)
    if left < 1 or not forMe(x.w) then return end
    -- Not for my class: pass at once, no card (My settings can turn this off).
    if ns.Store.Settings().rollUsable ~= false and not Rolls.CanUse(x.i) then
        ns.Protocol.Send("lpass", { n = x.n }, { channel = "WHISPER", target = msg.replyTo, priority = "alert" })
        return
    end
    open({ id = x.n, item = x.i, link = x.l and ("|H" .. x.l .. "|h[item]|h") or nil, hyper = x.l, mode = x.m, seconds = x.s,
        left = left, looter = msg.replyTo })
end

function Rolls:OnInitialize()
    local GROUP = { RAID = true, PARTY = true }
    ns.Protocol.Register("lroll", { channels = GROUP, authority = "any", open = true, schema = Rolls.START, handler = onStart })
    ns.Protocol.Register("lrend", { channels = GROUP, authority = "any", open = true, schema = Rolls.END, handler = function(msg)
        if ns.MasterLoot.RunsLoot(msg.senderKey) then over(msg.data.n, msg.data.w, msg.data.r, msg.data.b) end
    end })
    ns.Protocol.Register("lpass", { channels = { WHISPER = true }, authority = "any", open = true, schema = Rolls.PASS,
        handler = function(msg) ns.MasterLoot.Passed(msg.data.n, msg.sender) end })
end

function Rolls:OnEnable()
    Bus.On("MasterLoot.RollStarted", started)
    Bus.On("MasterLoot.RollEnded", ended)
    Bus.On("CHAT_MSG_SYSTEM", function(_, text) pcall(Rolls._OnSystem, text) end)
end

function Rolls._Reset() current = nil end
