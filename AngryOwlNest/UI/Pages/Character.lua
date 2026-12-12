----------------------------------------------------------------------
-- Angry Owl Nest - User > My characters
--   this account's player and every sheet, with a Tags sheet: pick a
--   character card, then what it is for (Raider, PvP, Crafter...).
--   The tags used to be a separate Profile page (merged 2026-12-12, D62).
----------------------------------------------------------------------
local _, ns = ...

local view
ns.Window.AddPage({ section = "character", key = "mine", title = "My characters", order = 10,
    build = function(f) view = ns.PlayerView.Create(f, { mine = true, tagging = true }) end,
    show = function(_, args) view.Show(args) end })
