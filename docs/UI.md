# UI rule book (art direction and screen rules)

The one reference for how every screen looks and behaves. Kawa gave these rules one at a time
(2026-12-10 to 2026-12-13); this page merges them. Later redraws **apply** this page; they do not
invent a new look. If the direction changes, change this page first, then redraw.

## 0. First rule: understood at first glance (Kawa 2026-12-14)
- **User comfort comes first.** A player who opens a page must understand how to use it at once, without
  reading help. If they don't, they skip it, and the addon is only useful when everyone uses it.
- So: one obvious thing to click first, the result right next to the click, short labels, icons with words,
  no hidden steps. When in doubt, choose the simpler screen.

## 0b. Menus and navigation (design research, Kawa 2026-12-14)
Taken from interface design references (NN/g, Unity, UX Collective; notes in project file
reviews/hud-menu-design-advice.md). They decide where a page goes and what it shows.
1. **Few top menus that never overlap.** Each menu name fits only one kind of thing: My hub (mine), Guild (ours),
   Encyclopedia (reference), Officers (officers only). A page that fits two menus is a sign to rethink.
2. **Flat, not deep.** Any page at most 3 clicks from the left menu. A long page column is split into small
   groups under gold labels (Home, People, Raid leading, Craft...).
3. **Specific names.** A label says what is inside ("Loot & reserves"), never "Other", "Misc" or "Tools".
   A menu name is a clear noun ("My hub", Kawa 2026-12-14: never a bare "Me").
4. **Most used first.** Order by importance and how often it changes. My hub: My agenda, My characters, then
   the rest. The window opens on My hub > My agenda (0.25.0, Kawa), top to bottom in one scroll: one big
   availability card (My usual week / Whole guild, server time, brushes, Save), **MY EVENTS** (the events I said
   Going, Maybe or Bench to, soonest first, click = Calendar), **MY ORDERS** (crafting: I ordered / I can make, 4 lines each), then a short **To do** list (rules changed, events to
   answer, reserves left to pick). It never copies a page of the same column (no feathers card).
5. **Show information where it is used.** Details go in a tooltip on hover; numbers only for those who act on
   them (e.g. message counts only for officers). A parked feature leaves no button, toggle or text behind.
6. **Every click answers at once** with a visible change (highlight, gold thread). A **choice** (answer, role,
   tag, setting, reserve) is only picked until the gold **Save** button is clicked (D98, Kawa 2026-12-17).
7. **One meaning per colour, icon and word.** Gold = picked, green = done, red = alert, the lock = locked; the
   same button word for the same action ("Save", "Post", "Close", "Cancel"); tick boxes are the game's own
   check box (`W.Tick`), never "[x]" typed in the text.

## 1. Language and words
- **English only**: addon UI, data texts, docs (Kawa 2026-12-10). No translations, no locale switch.
- Always "addon", one word, never with a hyphen (Kawa 2026-12-29).
- Short, plain sentences. Name buttons and pages exactly as the game shows them.
- Times in 12 h (`8:30 PM`), dates in English (`Dec 11`) (D40). Every date and hour is server time, said next to
  it ("9:00 PM server time") (D68, D133).

## 2. Colours (Brand.lua, Theme.lua)
| Use | Token | Value |
|---|---|---|
| Window background, black glass | `surface` | #0a0908, window opacity setting |
| Cards | `glass` | #0a0908 at **60 %** (never a gold fill) |
| Card and panel borders | `lineGold` | Antique Gold #ab7d2b at 70 % |
| Titles, key numbers, primary buttons | `gold` | Owl Gold #cd9f43 |
| Names to remember, secondary highlights | `goldPale` | Pale Gold #cfb674 |
| Hover, focus, "picked" | `goldBright` | #fce193 |
| Body text / secondary text | `ink` / `inkMuted` | #f2ecdd / #a39c8c |
| Done, yes, live | `success` | #6dba65 |
| Alerts only | `danger` / `ember` | #e0574c / #9b2c1f |

- Green = done or yes. Red = alert only. Grey = secondary or "not known yet".
- Player names in their class colour wherever a class is known.

## 3. Fonts and sizes (Theme.SIZE)
- Morpheus for big titles (`display` 22), Friz Quadrata for headings (`title` 16, `heading` 13),
  Arial Narrow for text (`body` 13, `small` 11, `label` 10), `reading` 16 for long texts (charter, news).
  All ship with the game.
- Card titles are in CAPITALS, in `heading` gold.

## 4. Layout and spacing
- **The whole picked path is linked by the gold thread** (global rule, Kawa 2026-12-14): from the left menu
  through every column to the last one, one gold link from the picked button of each column to the picked
  button of the next (1-2-3-4...), with no break, however many columns. The player always sees the full tree
  path. Encyclopedia > Macros: the thread goes on from the category to the open macro card.
  Encyclopedia > Companions (was Pets): column 1 Beasts / Beast training / Demons, column 2 one column of
  menu-size buttons (scrolls; the thread follows the picked one while it is in view), then the gold card.
  Never a 2-column grid of buttons.
- **The thread only runs in the gap between columns**: it is drawn under the cards, so it must never cross one.
  To reach an item card inside a grid, link to its open detail card (full width, left edge on the gap).
  A detail card's height comes from its text, never a fixed height.
- **The thread is thin and rounded** (Kawa 2026-12-14): 1 px, as thin as a card or button border
  (`W.THREAD_W`); where it turns, the corner is rounded like the borders (a quarter of `Media/Ring8.tga`, 8 px
  radius, smaller when the columns are close; square when Rounded corners is off).
- **One gap between columns, everywhere** (Kawa 2026-12-14): `W.COL_GAP` = 20 px from the left menu card to the
  page column, from the page column to the page, between two columns of a page, and from the last column to its
  card. A page's first column starts at x = 0 (the page inset already is the gap). Cards side by side keep 10 px.
  **Checked automatically** (tests/ui.lua design audit).
- Every page keeps a margin: 14 px from the header, `W.COL_GAP` from the sides (`Window.PAGE_INSET`).
  Pages grow with the window up to 1200 px wide, then stop, packed on the left next to the page column
  (`Window.PAGE_MAX`; centring them opened a gap between the columns on a full-screen window).
- Cards: 12 px inner padding, 10 px between cards (`GuideReader` PAD / GAP).
- Buttons: 24 px high, rounded, same width inside one row.
- **Navigation buttons, one size everywhere** (Kawa 2026-12-14): left menu, category columns
  (`W.IconColumn`) and tabs are `nav` buttons **160 x 32 px**, `heading` text, **10 px** apart
  (`W.NAV_W`, `W.NAV_H`, `W.NAV_GAP`). Left menu 184 px wide, a category column 180 px.
- To pick a category (class, profession, instance, area), use **one** pattern: a left column of icon
  buttons, `W.IconColumn`. Its dark panel ends below the last button.
- **Drill-down columns** for any hierarchy (Kawa 2026-12-14, first on Encyclopedia > Macros):
  column 1 = `W.IconColumn` (e.g. classes), column 2 = another `W.IconColumn` with what the pick holds
  (e.g. Core, Leveling, Tank, Control, PvP), a thin **gold thread** (2 px elbow line) from the picked
  button of column 1 to the picked button of column 2, column 3 = small item cards. Clicking an item card
  opens its detail card **right under that card** (text, Copy...), the next cards move down; a second
  click closes it. Never dock a detail box to the bottom of the window (tried, Kawa: a mistake).
- **Cascading navigation** (direction approved by Kawa 2026-12-14, built step by step, see
  docs/analysis/07-cascading-navigation.md): left menu -> column of pages -> categories -> cards, at most 3
  columns visible, older levels in a gold clickable breadcrumb. Columns have fixed widths and a fixed top-left
  anchor; only the last column reflows on resize (calm resizing). The left menu stays anchored at the top.
- **Page column** (step 2, built in 0.18.0, D86): a menu's pages are `nav` buttons with a game icon and the
  page name, in a column right of the left menu, linked to the picked menu button by the gold thread. Every
  menu uses the full column (Kawa 2026-12-14: the icons-only "compact" column of Encyclopedia was confusing).
  One page only, or a first-open step: no column.
- A page only an officer may use is **hidden** for others (`visible` in `Window.AddPage`), never greyed.
- **Left menu** (Kawa 2026-12-14): the guild seal on top, then the menu buttons inside a black card with the thin
  gold line (`f.navCard`, buttons 8 px inside it). The card ends 8 px after the last button, never at the
  window's bottom. The space above the seal equals the space between the seal and that card
  (`Window.SEAL_GAP`, 12 px).
- Header, top right, from right to left: close `X`, full screen, `?` (tips), gear (My hub > My settings), Feedback, then the
  guild's Discord links with **Copy link** (every page, D160; one line for members, one for friends of the guild).
  No Settings button in the left menu (Kawa 2026-12-14).
- **Text always wraps inside its card** (Kawa 2026-12-14): a wrapped text is anchored LEFT and RIGHT to its
  card, or sized with `W.FitWidth(text, maxWidth)` (never wider than its parent, re-measured on resize).
  Never a bare fixed `SetWidth` on a wrapped text.
- **Anchor top-left**: a card or form keeps its top-left place and its own height when the window grows; only
  lists and scroll areas take the extra height. Never anchor a form card to the bottom of the page.
- **No card docked at the bottom** (Kawa 2026-12-14, Recruitment): cards and forms flow top-down in one
  scroll area (`GuideReader.Stack`, `:Place(frame, h)` for a form), so a small window scrolls instead of
  overlapping. Only a thin action bar may sit at the bottom, and only when nothing can slide under it
  (`W.ActionBar`, or the bar of the Calendar's event form: §4b rule 8).
- **Anchor to the left**: cards, columns and tab bars pack from the left (next to the previous column); only
  the last area takes the extra width. Pages stop growing at `Window.PAGE_MAX` (1200 px), packed on the left.
- **Few menus** (D87): My hub, Guild, Encyclopedia for members, plus Officers for officers. A page for officers or
  leaders only is hidden; a menu with nothing for the player is hidden; members hide menus they never use in
  My hub > My settings > Menus I use. Parked pages (`def.parked`) are gone from every menu.
- **Calendar**: a month grid of black glass day cells; each event shows as its game icon (the raid's own icon
  first), details in the tooltip and in the list card under the month.
- **Pickers instead of typing**: dates and times use < > buttons (and the mouse wheel), never a text box.
- The window always fits the screen (`Window.Fit`); `/nest reset` brings it back.

## 4b. Responsive layout (Kawa 2026-12-19)
The window goes from `Window.WIDTH x Window.HEIGHT` (1120 x 620) up to the whole screen. Every page must look right
at both ends. Rules:
1. **Anchor to the container, never to the window.** Put things on the edges or the centre of their own card or
   cell (`SetPoint("CENTER", cell, ...)`, `TOPLEFT` of the card...). No offset counted from the window or the page.
2. **Sizes come from the parent**, with a min and a max: `width = clamp(min, max, parent width - padding)`.
   Read the real size (`GetWidth()` / `GetHeight()`), not a size worked out before the window settled.
3. **Lay out again when the size changes**: every block that places children by hand hooks `OnSizeChanged`
   (its own frame, not only the page's).
4. **Fixed sizes stay fixed** (icons, nav buttons 160 x 32): centre them in the space they get; only shrink an
   icon when it would not fit the cell.
5. **Too many items for the space**: wrap to the next line, then "+N", or scroll (mouse wheel). Never draw past the
   card's edge.
6. Text that can be long: one line with `SetWordWrap(false)` and a right anchor, or `W.FitWidth` when it wraps.
7. Test a change at the smallest window and at full screen before calling it done. `tests/layout.lua` measures it
   (real rectangles, `tests/frames.lua`): add every new form to it.
8. **The main button is always visible, without scrolling** (Kawa 2026-12-23): Save, Post, Confirm, Apply... on every
   page and card, at every window size from 1120 x 620. Two ways only: the button is above what scrolls, or it sits in
   a bar that does not scroll while the fields scroll above it. One Save per page when its cards scroll
   (`W.ActionBar`), with the "Not saved yet" line beside it. Nothing covers it, and it never leaves its card.
9. A row of buttons that does not fit goes on a second line (`W.Wrap`).

Kawa can add rules here: one line each, with the date.

## 5. Cards (the main look)
- **Every group of information sits inside a card** (global rule, Kawa 2026-12-14). No list, grid or block of
  text floats on the bare page: lists, item grids, detail panels and forms each get their own card.
  Lists go in `W.Card(parent)` with the list 8 px inside, unless each row is itself a card.
  A search box or a row of filters sits in a small card too (`W.InCard(first, pad, last, ...)`), above the list
  card (Guild recipes: search + filters card, then the recipes card). Officer tool forms: not redrawn yet. **Checked
  automatically**: tests/ui.lua "design audit" fails on a list or a text box outside a card, a card docked at the
  bottom, or a column gap other than `W.COL_GAP`.
- A card = one subject (Bosses, Tips, Hotfixes, Gear, one game change...). Use them to separate content.
- Look: black glass 60 % + thin gold border + rounded corners: `W.Box(f, "glass", "lineGold", "md")`.
- Inside: one game icon + a title in capitals, then the text.
- Build them with `ns.GuideReader.Stack(parent)` (`:Begin()`, `:Card(icon, title, text, color)`, `:Finish()`).
  The optional `color` tints the title (e.g. status colours), never the box.

## 5b. Boss cards: THE STANDARD for every guide (Kawa 2026-12-29, D158)
Kawa loved this card and wants the same for every guide from now on: raids, and dungeon bosses when their guide is written. One page that scrolls,
no left / right split. Always this order:
1. **Head box**: face, damage icons, five tiles (Health, Tanks, Healers, Kill time, Enrage; "Not known yet" when no source gives it).
2. **DO THIS**: 4 numbered lines of at most 120 letters, 16 px, bright gold border. The Raid briefing starts from them.
3. **POSITIONS**: our own drawing. **Show to raid** on it and, in gold, in the button bar under the page (always on screen, D159).
4. **ABILITIES**: one dark box per boss of the fight (or per phase), its role under its name, its **aura first** (red band when it is the dangerous one).
   Then **one row per ability**: the spell's own icon, its name as the game shows it, a tag (Interrupt, Magic, Poison, Curse, Disease, Tranq. Shot,
   Purge, Tank swap, Burst), on the right who it hits and when, a grey line for what it does, a white line "> " for what to do. Hover = the game's tooltip,
   Shift-click = link in chat. Every ability has its row; nothing is described in two places.
5. **THE FIGHT**: by time or by health, the moment on the left. No description of an ability here, only what the raid does.
6. **YOUR ROLE**: Tanks (n), Healers (n), Damage: three boxes side by side, stacked when narrow.
7. **GOOD TO KNOW**: what to bring, tricks, quests, "Not sure:" when the sources disagree.
8. **LAST CHANGES**: Blizzard's hotfixes on this boss.
- Text: `Data/RaidCards.lua` (format in its header), read by `Guides.Abilities`, drawn by `UI/GuideReader.lua`. `tests/run.lua` checks the format of all cards.
- An officer's Edit replaces the text (DO THIS, THE FIGHT, YOUR ROLE, GOOD TO KNOW); health, abilities and last changes come with the addon.
- Drawings: `tools/draw_raid_maps.py`, then `tools/make_raid_maps.py`. Room on the first line, fight in the middle, one key sentence and the
  legend at the bottom. Gold disc = boss, blue shield = tank, green cross = healer, red M / R = melee / ranged, purple diamond = add,
  red dashes = danger, green dashes = good spot, gold arrow = move. Only facts written on the boss card. A new boss needs its drawing and tiles.

## 6. Game icons
- Only icons from the game itself (`Interface\Icons\...`, class crests, raid marks), never art from a website.
- Use them where they make information quick to grasp: menu buttons, card titles, category columns,
  facts (damage type, profession, class, raid in the calendar).
- **Always keep the words next to the icon** (or in its tooltip). An icon never replaces the text.
- Don't overdo it: one icon per card title, per row or per fact.
- Shared sets: `GuideReader.CARD_ICON` (card titles), `GuideReader.DAMAGE` (damage types),
  `GuideReader.Inline(path, size)` (an icon inside a line of text).

## 7. Hyperlinks (standing rule, Kawa 2026-12-13)
- Wherever the addon names an item, spell, recipe or quest, show it as the **game's own link** whenever
  the id is known: hover = game tooltip, shift-click = link in chat.
- Hovering an item anywhere shows the game's full tooltip (enchants included).
- When the id is not known yet (e.g. text summaries), plain text is fine; add ids when we have them.

## 8. Behaviour
- **Saving** (D98, Kawa 2026-12-17, replaces D64): nothing saves on a click. Picks and typed text sit in a
  draft; one gold Save-type button ("Save my answer", "Save settings"...) sends them, `button:Confirm()` shows
  "Saved" for 2 s, and a line next to it says "Not saved yet" or "Saved". Leaving with unsaved picks shows a
  card. Navigation, filters and opening things are not choices: they act at once. Only exception: My notepad
  saves as you type.
- **Members do (almost) nothing** (D29): no manual entries, no sync button. The addon reads the game.
  Three exceptions, asked until filled in (D166): spec, usual week, an answer to the raids of the next 7 days.
- Nothing goes to chat without a click (Blizzard policy).
- Chosen ghost buttons show it: gold border, bronze fill, bright gold text.
- Tips for players live behind the `?` button; keep `Welcome.TIPS` true to the code.
- **Work in progress** (Kawa 2026-12-15): anything not finished yet (a page, a menu entry, a column
  button, a fact we could not confirm) shows the ONE wrench icon `W.WIP_ICON` (INV_Misc_Wrench_01), never
  another picture or wording. Page: `AddPage{ wip = true }` puts the icon on its page-column button.
  Column button: IconColumn item `wip = true`. Page content: `W.WorkInProgress(parent, text)` = gold card
  "WORK IN PROGRESS" + one line on what is coming. Inside a text: `W.WipIcon(size)`.

## 9. Reusable pieces
- `W.Card(parent)`: a card frame (glass + thin gold line). `W.IconCard(parent, icon, title)`: the same with its icon and title.
  `W.Stepper(parent, step)`: [-] value [+]. `W.Tick(on, text)`: a tick box in a button text.
- `W.WorkInProgress(parent, text)`, `W.WipIcon(size)`, `W.WIP_ICON`: the work in progress card and icon (8).
- `W.Box`, `W.Panel`, `W.Border`: boxes and outlines. `W.Button` (`ghost`, `primary`, `nav`).
- `ns.GuideReader.Stack(parent)`: a scrolling column of cards. `ns.GuideReader.Cards`: raid and dungeon guides.
- `W.Graph(parent)`: a curve in a card with a hover readout (UI/Graph.lua). `W.TextBar(pct, color)`: a bar inside a text.
  Green arrows inside a text: `Media/ArrowUp`, `Media/ArrowDown` (Encyclopedia > Game mechanics).
- `W.IconColumn`: the left column to pick a category. `W.ClassIcon`: a round class icon.
- `W.GoldThread(frame)` (the gold thread) and the macro card layout in `UI/Pages/Encyclopedia.lua`: the drill-down pattern.

## 10. Work rule
1. The direction is decided here, once, with care.
2. A redraw of a screen only applies this page: cards, icons, gold highlights. No new style per screen.
3. Redraw a screen only when Kawa asks for that screen. Card screens so far: raid and dungeon guides,
   Encyclopedia > Professions, Macros (drill-down), Companions (drill-down), Tier 0.5 sets, Disenchanting (drill-down) and Game Changes, the tips (`?`), Guild > Recruitment,
   Officers > Inbox (people, then the conversation in bubbles: theirs on the left, officers on the right),
   My hub > My loot & reserves (Coming events / Loot tables, then the event's card, D142), the Loot window and the roll card (own windows, D139), the Calendar month, My hub > My agenda (To do cards), My hub > My settings (one card per group),
   My hub > My economy (views, then a fixed filter card with the cards or the list under it, D164).
4. Always keep the text detail next to an icon.
5. Every row that names an item or a spell: hover = the game's tooltip, shift-click = link in chat (`W.GameLink` / `W.ShiftLink`, D163).
