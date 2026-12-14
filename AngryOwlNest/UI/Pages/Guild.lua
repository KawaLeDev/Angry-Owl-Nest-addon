----------------------------------------------------------------------
-- Angry Owl Nest - Guild section
--   Roster     every player of the guild, with their sheets
--   Availability  UI/Pages/Availability.lua
--   Calendar   coming (with the Discord bot's sign-ups)
--   Officers   coming
----------------------------------------------------------------------
local _, ns = ...

local view
ns.Window.AddPage({ section = "guild", key = "roster", title = "Roster", order = 10, group = "People",
    build = function(f) view = ns.PlayerView.Create(f, { list = true }) end,
    show = function(_, args) view.Show(args) end })
