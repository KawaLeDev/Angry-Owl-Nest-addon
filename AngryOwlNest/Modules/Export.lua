----------------------------------------------------------------------
-- Angry Owl Nest - Export: the contract with the outside world
--
-- The add-on cannot reach the internet. It hands its data out in one
-- versioned JSON format (contracts/export-1.schema.json):
--   * copy and paste: Settings > Export everything, or a page's Export button;
--   * a file: at logout the full export is written into the SavedVariables
--     (AngryOwlNestDB.export), where a companion program can read it and send
--     it to the Discord bot or the website.
--
-- Envelope (never changes within version 1):
--   { format = "angry-owl-nest/export", version = 1, addon_version, guild,
--     exported_at, exported_by (slug), sections = { <name> = ... } }
--
-- Each feature module declares its own section:
--   ns.Export.Section("banlist", function() return ... end)
-- so a new feature never edits this file. Rules for sections:
--   * only data the guild already shares in game (nothing private);
--   * characters are identified by their slug ("ana-costa"), the same key as
--     the Discord bot (Util.Slug);
--   * times are ISO 8601 UTC strings (Json.Time);
--   * new fields may be added; existing fields keep their meaning. A breaking
--     change means version 2.
----------------------------------------------------------------------
local _, ns = ...
local Json, Util, Bus, Store, Guild = ns.Json, ns.Util, ns.Bus, ns.Store, ns.Guild
local Export = ns:Module("Export", { deps = { "Players" } })
ns.Export = Export

Export.FORMAT = "angry-owl-nest/export"
Export.VERSION = 1

local sections, order = {}, {}

-- Register a section: fn() returns plain tables (arrays via Json.Array).
function Export.Section(name, fn)
    assert(type(name) == "string" and name:find("^[a-z_]+$"), "section name")
    if not sections[name] then order[#order + 1] = name end
    sections[name] = fn
end

function Export.Sections()
    local out = {}
    for i, n in ipairs(order) do out[i] = n end
    table.sort(out)
    return out
end

-- The export as a Lua table. `only`: a list of section names, or nil for all.
function Export.Build(only)
    local me = ns.Transport.MyKey()
    local out = {
        format = Export.FORMAT, version = Export.VERSION, addon_version = ns.VERSION,
        guild = Guild.Name() or Json.null, exported_at = Json.Time(Util.Now()),
        exported_by = me and Util.Slug(me) or Json.null, sections = {},
    }
    local wanted = only or Export.Sections()
    for _, name in ipairs(wanted) do
        local fn = sections[name]
        if fn then
            local ok, data = pcall(fn)
            if ok then out.sections[name] = data
            else ns.Log("error", "export %s: %s", name, tostring(data)) end
        end
    end
    return out
end

-- The export as JSON text, and how many sections it holds.
function Export.Text(only)
    local t = Export.Build(only)
    local n = 0
    for _ in pairs(t.sections) do n = n + 1 end
    return Json.Encode(t), n
end

----------------------------------------------------------------------
-- Core sections: players and professions (other modules add theirs)
----------------------------------------------------------------------
Export.Section("players", function()
    local list = Json.Array()
    for _, p in pairs(ns.Players.All()) do
        local chars = Json.Array()
        for _, key in ipairs(p.chars) do
            local info = ns.Players.CharInfo(key)
            if info.inGuild or info.mine then
                chars[#chars + 1] = {
                    name = info.name, slug = Util.Slug(key), class = info.class or Json.null,
                    race = info.race or Json.null, level = info.level or Json.null,
                    item_level = info.il or Json.null, rank = info.rankName or Json.null,
                    has_addon = info.hasAddon == true,
                    tags = Json.Array(),
                }
                for i, t in ipairs((p.charTags or {})[key] or {}) do chars[#chars].tags[i] = t end
            end
        end
        if #chars > 0 then
            local tags = Json.Array()
            for i, t in ipairs(p.tags or {}) do tags[i] = t end
            list[#list + 1] = { name = p.name, main = p.main and Util.Slug(p.main) or Json.null, characters = chars,
                tags = tags }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end)

Export.Section("professions", function()
    local list = Json.Array()
    for _, p in pairs(ns.Players.All()) do
        for _, key in ipairs(p.chars) do
            local profs = ns.Professions.Of(key)
            for line, pr in pairs(profs or {}) do
                local ids = Json.Array()
                for i, id in ipairs(pr.ids or {}) do ids[i] = id end
                list[#list + 1] = {
                    character = Util.Slug(key), line = line, name = ns.Professions.LineName(line) or Json.null,
                    rank = pr.rank or Json.null, max = pr.max or Json.null, recipe_ids = ids,
                }
            end
        end
    end
    table.sort(list, function(a, b)
        if a.character ~= b.character then return a.character < b.character end
        return a.line < b.line
    end)
    return list
end)

function Export:OnEnable()
    -- At logout, leave the full export in the SavedVariables for a companion.
    Bus.On("PLAYER_LOGOUT", function()
        if not (Store.Settings().exportFile and Guild.InGuild()) then return end
        local ok, text = pcall(Export.Text)
        local db = _G.AngryOwlNestDB
        if ok and type(db) == "table" then
            db.export = { written_at = Util.Now(), guild = Guild.Name(), json = text }
        end
    end)
end
