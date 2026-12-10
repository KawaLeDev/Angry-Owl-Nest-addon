----------------------------------------------------------------------
-- Angry Owl Nest - Character section
--   My characters  this account's player and every sheet
----------------------------------------------------------------------
local _, ns = ...

local view
ns.Window.AddPage({ section = "character", key = "mine", title = "My characters", order = 10,
    build = function(f) view = ns.PlayerView.Create(f, { mine = true }) end,
    show = function(_, args) view.Show(args) end })
