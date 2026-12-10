----------------------------------------------------------------------
-- Angry Owl Nest - Localization
-- Keys are the English text. A locale file fills ns.L for its language;
-- a missing key shows the English text.
----------------------------------------------------------------------
local _, ns = ...

local strings = {}
ns.L = setmetatable({}, {
    __index = function(_, key) return strings[key] or key end,
    __newindex = function() error("ns.L is read-only; use ns:AddLocale") end,
})

-- The add-on is in English only, whatever the client's language.
function ns:Language()
    return "enUS"
end

local pending = {}

-- A locale file calls this with its language and its table.
function ns:AddLocale(lang, t)
    pending[lang] = t
end

-- Called once the settings are readable (ADDON_LOADED).
function ns:ApplyLocale()
    for k in pairs(strings) do strings[k] = nil end
    local t = pending[self:Language()]
    if t then
        for k, v in pairs(t) do strings[k] = v end
    end
end
