# Cascading-columns navigation (plan, Kawa 2026-12-14)

Kawa's idea: the whole add-on browses like the Macros page. Left menu -> a column of the section's pages ->
(when the page has a hierarchy) a column of its categories -> a column of sub-categories -> the item cards.

## Rules (also in docs/UI.md §4)
- At most **3 columns** on screen. Older levels fold into a small gold **breadcrumb** at the top
  (Encyclopedia > Macros > Paladin); each part is clickable and goes back to that level.
- Columns have a **fixed width** (172 px, 190 px for categories) and a fixed top-left anchor. Only the last
  column (the cards) reflows on resize, with a max width, so resizing feels calm.
- A thin **gold thread** links the picked button of one column to the picked button of the next.

## Build order (one release each, each tested in game before the next)
1. Done in 0.17.0: Macros (class -> category -> cards), left menu anchored at the top, nav-style tabs.
2. **Done in 0.18.0 (D86)**. Section pages as column 2: replace the top tab bar by a column of page buttons next to the left menu
   (Window.lua: buildSectionFrame + Window.Show). Breadcrumb in the header. About 2 h.
3. Pages with a category column (Spells, Macros, Guild recipes, Professions, Game Changes) fold the left
   menu into the breadcrumb so only 3 columns show. About 2 h.
4. Check every page at the smallest window (980 x 620) and full screen; screenshots from Kawa.

Risk: every page moves 200 px to the right in step 2; pages that are already tight (Calendar, PvE > Master
loot) need a look. That is why it is its own release.
