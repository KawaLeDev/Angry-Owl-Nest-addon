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

-- The client's language, unless the player chose one in the settings.
function ns:Language()
    local s = ns.Store and ns.Store.IsOpen() and ns.Store.Settings()
    local lang = s and s.lang
    if type(lang) == "string" and lang ~= "auto" then return lang end
    return (GetLocale and GetLocale()) or "enUS"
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
