----------------------------------------------------------------------
-- Angry Owl Nest - Profession guides (Encyclopedia > Professions)
--
-- Kawa (2026-12-13): the guides sit in the Encyclopedia with raids,
-- dungeons, spells and macros; Horde only; no recipe colours and no
-- "what to craft now" list (everyone knows the colours). The page shows the
-- player's skill, the next trainer step and WHERE the trainers are
-- (Data/ProfGuides.lua). Nothing is shared with the guild.
----------------------------------------------------------------------
local _, ns = ...
local Store = ns.Store
local ProfGuides = ns:Module("ProfGuides", { deps = { "Professions" } })
ns.ProfGuides = ProfGuides

-- The next trainer step for a rank / max: "grow", "train" or "done".
function ProfGuides.NextStep(rank, max)
    if not (rank and max) or max <= 0 then return nil end
    if max >= 300 and rank >= 300 then return "done" end
    if rank >= max then return "train" end
    return "grow"
end

-- The trainer text for a skill line (Horde), or nil.
function ProfGuides.Trainers(line)
    local t = ns.ProfGuideData and ns.ProfGuideData.trainers
    return t and t[line]
end

function ProfGuides:OnEnable()
    -- The old "what to craft now" notes (D75) are no longer shown: free them.
    local a = Store.Account()
    if a.skillups ~= nil then a.skillups = nil end
end
