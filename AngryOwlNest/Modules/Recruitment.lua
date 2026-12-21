----------------------------------------------------------------------
-- Angry Owl Nest - Class recruitment (Kawa, 2026-12-21)
--
-- The officers open or lock each spec of each class (9 classes x 3 talent
-- trees) on Officers > Class recruitment. Friends of the guild see it on
-- their Recruitment page: which specs the guild is looking for, which are
-- locked.
--
--   "rcls"  officer record: { u = saved at, o = { "WARRIOR1", "PRIEST2", ... } }
--           o = the OPEN specs (class token + talent tree 1-3); every other
--           spec is locked. The newest record from an officer wins.
--
-- Friends get it in the "gev" answer (field rc, Modules/Guests.lua).
----------------------------------------------------------------------
local _, ns = ...
local Util, Schema, Bus, Replica, Guild = ns.Util, ns.Schema, ns.Bus, ns.Replica, ns.Guild
local Recruitment = ns:Module("Recruitment", { deps = { "Replica", "Characters" } })
ns.Recruitment = Recruitment

-- The classes of the game, in the game's order, and their 3 talent trees.
Recruitment.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
Recruitment.SPECS = ns.Characters.TREE_NAMES
Recruitment.MAX = 27              -- written; 40 accepted (a later version may add more)

local S = Schema
Recruitment.CODE = S.Str(16, "^%u+%d$")
Recruitment.LIST = S.List(Recruitment.CODE, 40)
Recruitment.SCHEMA = S.Obj({ u = S.Int(0, 2 ^ 40), o = Recruitment.LIST })
Replica.Kind("rcls", { schema = Recruitment.SCHEMA, max = 50 })

-- "WARRIOR", 1 -> "WARRIOR1"; and back. Only real classes and trees.
function Recruitment.Code(class, tree) return class .. tostring(tree) end
function Recruitment.Parse(code)
    if type(code) ~= "string" then return nil end
    local class, tree = code:match("^(%u+)(%d)$")
    tree = tonumber(tree)
    if class and Recruitment.SPECS[class] and tree and Recruitment.SPECS[class][tree] then return class, tree end
    return nil
end

-- A clean set { [code] = true } from any list (unknown codes dropped).
function Recruitment.ToSet(list)
    local set = {}
    for _, code in ipairs(type(list) == "table" and list or {}) do
        if Recruitment.Parse(code) then set[code] = true end
    end
    return set
end

-- A set back to a list, in the game's class order.
function Recruitment.ToList(set)
    local out = {}
    for _, class in ipairs(Recruitment.CLASSES) do
        for t = 1, 3 do
            local code = Recruitment.Code(class, t)
            if set and set[code] then out[#out + 1] = code end
        end
    end
    return out
end

-- The guild's choice: set of open specs, when it was saved, by whom (nil, nil when never set).
function Recruitment.Open()
    local best
    for _, rec in Replica.Each("rcls") do
        if Guild.IsOfficer(rec.a) and (not best or rec.d.u > best.d.u) then best = rec end
    end
    if not best then return {}, nil, nil end
    return Recruitment.ToSet(best.d.o), best.d.u, best.a
end

-- The open specs as a list (for friends and the export).
function Recruitment.OpenList()
    local set = Recruitment.Open()
    return Recruitment.ToList(set)
end

function Recruitment.CanEdit()
    local me = ns.Transport.MyKey()
    return me ~= nil and Guild.IsOfficer(me)
end

-- Officer: save the open specs (a set { [code] = true }).
function Recruitment.Save(set)
    if not Recruitment.CanEdit() then return nil, "Only officers can change the recruitment." end
    local d = Schema.Validate(Recruitment.SCHEMA, { u = Util.Now(), o = Recruitment.ToList(set) })
    if not d then return nil, "The recruitment could not be saved." end
    Replica.Publish("rcls", d)
    Bus.Emit("Recruitment.Changed")
    return true
end

Bus.On("Replica.Changed", function(_, kind)
    if kind == "rcls" then Bus.Emit("Recruitment.Changed") end
end)

-- Export section "recruitment" (Modules/Export.lua): the open specs.
ns.Export.Section("recruitment", function()
    local Json, list = ns.Json, ns.Json.Array()
    local set, at, by = Recruitment.Open()
    for _, code in ipairs(Recruitment.ToList(set)) do
        local class, tree = Recruitment.Parse(code)
        list[#list + 1] = { class = class, spec = Recruitment.SPECS[class][tree] }
    end
    return { open = list, saved_at = at and Json.Time(at) or Json.null,
        saved_by = by and (Util.Slug(by) or by) or Json.null }
end)
