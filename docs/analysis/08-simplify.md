# Simplify the add-on (plan, Kawa 2026-12-14, release 0.18.0)

From the fresh-eyes review of 0.17.0 (Kawa: "do every suggestion"; top rule: understood at first glance,
less to take in, favour removing over adding). One release.

## Menus (left menu: 10 buttons -> 7 for members, 8 for officers)
| Menu | Pages |
|---|---|
| Guild | Home (for you + news), Calendar, Roster, Friends of the guild, Bank, Charter, Banlist, Recruitment |
| User | My availability, My characters, My economy, My notepad |
| PvE | Loot & reserves, Master loot, Leader panel (leaders and officers only) |
| PvP | PvP roster, Kill on sight |
| Crafting | Guild recipes, Orders, Prices |
| Points (was Shop) | Guild points (was Contribution), Reward shop, Donations (Guild farm moved to Guild in 0.19.0) |
| Encyclopedia | unchanged |
| Officers (officers only) | Officer tools, Announcements, Access |
| Settings (bottom) | Settings, Feedback |

- Gone: My schedule, Raid events, PvP events (the Calendar has a **Mine** filter and kind filters),
  the Banlist menu and its "soon" Alliances tab, Roster rules and Raiding elsewhere as PvE pages
  (now inside Guild > Charter).
- Settings > **Menus I use**: members hide PvE, PvP, Crafting, Points or Encyclopedia. Guild, User and
  Settings always stay (calendar and availability are what everyone must use).

## Cascading navigation, step 2 (docs/analysis/07)
- The tab bar at the top of a menu becomes a **column of page buttons** (icon + word) right of the left
  menu, linked to it by the **gold thread**. Encyclopedia, whose pages have their own columns, gets a
  **compact** column (icons, name on hover) so the cards keep their room.

## Calendar
- A real **month grid**: < Month >, black day cells, the instance's icon on each event (Onyxia's head...),
  today in gold. Click a day: its events in the list card under the grid. Filters: All, Mine, Raid,
  Dungeon, Farm, PvP.
- **Post an event** form: the day is the day picked in the grid (< > to move a day, never wraps past
  8 weeks), the time has < > (15 min steps) and **Now**; no typing needed.

## Smaller fixes
- Officer-only things hidden from members: Leader panel, Settings Sync now and Export (JSON),
  the Officers menu (Recruitment moves to Guild; Announcements, which only officers can send, moves to Officers).
- First open: the guild rules, signed once (later changes: a Home card, not a block); the week is not forced
  (Home card + gold dot on User until filled).
- Dead "Guild > Officers" texts fixed. Every chat button uses one helper (`ns.Chat`): when the game refuses
  the message, the button says so; master loot no longer starts a roll whose message did not go out.
