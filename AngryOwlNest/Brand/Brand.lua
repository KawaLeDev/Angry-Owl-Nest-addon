----------------------------------------------------------------------
-- Angry Owl Nest - Brand
--
-- Everything that makes this addon Angry Owl's and not another guild's:
-- names, colours and emblem. A guild forking the project changes this file
-- and the locales, nothing else.
--
-- Colours come from the official guild logo (docs/design/angry-owl-logo.png),
-- as measured in docs/UI.md ("Owl Sigil"): Seal Black, Owl Gold, Antique Gold,
-- Bronze Shadow, Pale Gold, Highlight Gold, Ember Red. Text greys and the
-- line colour are the design system's Night theme.
----------------------------------------------------------------------
local _, ns = ...

local function hex(h, a)
    return { tonumber(h:sub(2, 3), 16) / 255, tonumber(h:sub(4, 5), 16) / 255, tonumber(h:sub(6, 7), 16) / 255, a or 1 }
end

ns.Brand = {
    title = "Angry Owl Nest",
    short = "Nest",
    guild = "Angry Owl",
    slash = { "/nest", "/aon" },
    emblem = "Interface\\AddOns\\AngryOwlNest\\Media\\Emblem",   -- the owl alone (small sizes)
    seal = "Interface\\AddOns\\AngryOwlNest\\Media\\Seal",       -- the whole seal (large sizes)
    ornament = "◆",

    colors = {
        surface       = hex("#0a0908"),   -- Seal Black
        surfaceRaised = hex("#1b1712"),   -- warm black (was a cold grey-blue #17161a, Kawa 2026-12-11)
        surfaceSunken = hex("#050506"),
        glass         = hex("#0a0908", 0.6), -- black glass: guide cards (docs/UI.md)
        line          = hex("#4a3b1f"),   -- fine dim-gold lines (Kawa 2026-12-11: golden borders)
        panel         = hex("#ab7d2b", 0.07), -- gold glass: side panels see through to the window
        lineGold      = hex("#ab7d2b", 0.7),  -- panel outlines
        ink           = hex("#f2ecdd"),
        inkMuted      = hex("#a39c8c"),
        gold          = hex("#cd9f43"),   -- Owl Gold: titles, key numbers, primary buttons
        goldBright    = hex("#fce193"),   -- Highlight Gold: hover, focus
        goldDeep      = hex("#ab7d2b"),   -- Antique Gold: borders, quiet gold
        bronze        = hex("#6c4f1c"),   -- Bronze Shadow: fills behind gold
        goldPale      = hex("#cfb674"),   -- Pale Gold: secondary gold text
        ember         = hex("#9b2c1f"),   -- Ember Red: alert fills and borders only
        onGold        = hex("#14110a"),
        danger        = hex("#e0574c"),
        success       = hex("#6dba65"),
        rare          = hex("#3d8ef0"),
        epic          = hex("#b565f2"),
        legendary     = hex("#ff8000"),
    },
    hex = {
        gold = "cd9f43",
        goldBright = "fce193",
        goldPale = "cfb674",
        muted = "a39c8c",
        ink = "f2ecdd",
        danger = "e0574c",
        success = "6dba65",
    },
}
