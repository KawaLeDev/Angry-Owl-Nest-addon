----------------------------------------------------------------------
-- Angry Owl Nest - Disenchanting (Encyclopedia > Disenchanting, Kawa 2026-12-15)
-- Reads Data/Disenchant.lua: what an item turns into, by quality, item level
-- and (greens only) armor or weapon. Reference only: no record, nothing shared.
--   DE.Brackets(kind)        kind = "armor" | "weapon" | "blue" | "purple"
--   DE.Results(kind, row)    { { id, pct, min, max }, ... } (biggest chance first)
--   DE.Average(results)      expected count of each material per item
--   DE.ForItem(quality, classID, itemLevel) -> kind, row, results (nil if it can't)
----------------------------------------------------------------------
local _, ns = ...
local DE = {}
ns.Disenchant = DE

local D = ns.DisenchantData

function DE.Brackets(kind)
    if kind == "armor" or kind == "weapon" then return D.GREEN end
    if kind == "blue" then return D.BLUE end
    if kind == "purple" then return D.PURPLE end
    return {}
end

function DE.Results(kind, row)
    if not row then return {} end
    if row.r then return row.r end
    local p = row[kind]
    if not p then return {} end
    local out = {
        { row.dust[1], p[1], row.dust[2], row.dust[3] },
        { row.ess[1], p[2], row.ess[2], row.ess[3] },
    }
    if row.shard and p[3] > 0 then out[#out + 1] = { row.shard, p[3], 1, 1 } end
    table.sort(out, function(a, b) return a[2] > b[2] end)
    return out
end

-- Average number of each material for ONE item: chance x middle of the range.
function DE.Average(results)
    local out = {}
    for _, r in ipairs(results) do
        out[#out + 1] = { r[1], r[2] / 100 * (r[3] + r[4]) / 2 }
    end
    return out
end

function DE.Mat(id)
    local m = D.MATS[id]
    return m and m[1] or ("Item " .. tostring(id)), m and m[2], m and m[3]
end

local function find(list, lvl)
    for _, row in ipairs(list) do if lvl >= row.lo and lvl <= row.hi then return row end end
end

-- quality: 2 green, 3 blue, 4 purple. classID: 2 weapon, 4 armor (the game's item classes).
function DE.ForItem(quality, classID, itemLevel)
    if type(itemLevel) ~= "number" or (classID ~= 2 and classID ~= 4) then return nil end
    local kind
    if quality == 2 then kind = classID == 2 and "weapon" or "armor"
    elseif quality == 3 then kind = "blue"
    elseif quality == 4 then kind = "purple"
    else return nil end
    local row = find(DE.Brackets(kind), itemLevel)
    if not row then return nil end
    return kind, row, DE.Results(kind, row)
end
