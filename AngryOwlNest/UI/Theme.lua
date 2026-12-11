----------------------------------------------------------------------
-- Angry Owl Nest - Theme
-- Colours from Brand, fonts, sizes. Flat, black and gold: solid textures and
-- one-pixel lines, no art from the game's own frames (the player may use the
-- classic or the modern interface; ours looks the same on both).
----------------------------------------------------------------------
local _, ns = ...
local Theme = {}
ns.Theme = Theme

Theme.C = ns.Brand.colors
Theme.WHITE = "Interface\\Buttons\\WHITE8x8"

-- Fonts that ship with every client and have French accents.
Theme.FONT_DISPLAY = "Fonts\\MORPHEUS.TTF"   -- the closest to the design system's Cinzel
Theme.FONT_HEADING = "Fonts\\FRIZQT__.TTF"
Theme.FONT_BODY = "Fonts\\ARIALN.TTF"

Theme.SIZE = { display = 22, title = 16, heading = 13, body = 13, small = 11, label = 10,
    reading = 16 }   -- long texts to read (the charter), with more space between lines
Theme.PAD = { xs = 4, sm = 8, md = 12, lg = 16, xl = 24 }

function Theme.Color(name)
    local c = Theme.C[name] or Theme.C.ink
    return c[1], c[2], c[3], c[4]
end

-- Class colour for a class file ("WARLOCK"), as r, g, b.
function Theme.ClassColor(class)
    local c
    if C_ClassColor and C_ClassColor.GetClassColor and class then
        local ok, cc = pcall(C_ClassColor.GetClassColor, class)
        if ok then c = cc end
    end
    c = c or (RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class])
    if c then return c.r, c.g, c.b end
    return Theme.Color("ink")
end

-- "|cffRRGGBBtext|r" in a class colour.
function Theme.ClassText(class, text)
    local r, g, b = Theme.ClassColor(class)
    return string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, text or "")
end

function Theme.Hex(name, text)
    return "|cff" .. (ns.Brand.hex[name] or "ffffff") .. tostring(text) .. "|r"
end

-- Item quality colour, as r, g, b.
function Theme.QualityColor(q)
    if C_Item and C_Item.GetItemQualityColor and q then
        local ok, r, g, b = pcall(C_Item.GetItemQualityColor, q)
        if ok and r then return r, g, b end
    end
    local c = ITEM_QUALITY_COLORS and q and ITEM_QUALITY_COLORS[q]
    if c then return c.r, c.g, c.b end
    return Theme.Color("ink")
end

-- Class icon coordinates in the circles texture.
Theme.CLASS_ICONS = "Interface\\TargetingFrame\\UI-Classes-Circles"
function Theme.ClassCoords(class)
    local t = CLASS_ICON_TCOORDS and class and CLASS_ICON_TCOORDS[class]
    if t then return t[1], t[2], t[3], t[4] end
    return 0, 1, 0, 1
end
