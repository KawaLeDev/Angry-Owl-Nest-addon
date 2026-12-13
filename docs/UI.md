# Art direction (the reference for every screen)

Decided once here (Kawa, 2026-12-13). Later redraws **apply** this page; they do not invent a new look.
Change this page first if the direction changes, then redraw.

## The look
- **Black glass**: dark, slightly see-through backgrounds (`surface` #0a0908, window opacity setting).
  Gold-glass side panels (`panel`).
- **Gold for what matters**: titles and key numbers in Owl Gold (#cd9f43); ability names, names to remember
  and secondary highlights in Pale Gold (#cfb674); borders in Antique Gold (#ab7d2b).
- **Cards**: small boxes with rounded corners and a thin gold border (`W.Box(f, "glass", "lineGold", "md")`: black at 60 %, never a gold fill).
  Use them often to separate subjects: one card = one subject (Bosses, Tips, Hotfixes, Gear...).
  Each card: a game icon + a title in capitals, then the text.
- **Game icons**: icons from the game itself (`Interface\Icons\...`, class crests, raid marks), never art from a
  website. Icons make a page quick to read; they never replace the words: the detail stays next to the icon
  (an icon with its label, or the label in the tooltip). Don't overdo it: one icon per card title, per row,
  or per fact (damage type, profession, class).
- **Colour meanings**: green = done / yes, red (danger) = alert only, muted grey = secondary or "not known yet".
- Fonts: Morpheus for big titles, Friz Quadrata for headings, Arial Narrow for text (all ship with the game).

## Reusable pieces
- `W.Box`, `W.Panel`, `W.Border`: boxes and outlines.
- `ns.GuideReader.Stack(parent)`: a scrolling column of cards (`:Begin()`, `:Card(icon, title, text)`, `:Finish()`).
- `ns.GuideReader.Inline(path, size)`: a game icon inside a line of text.
- `ns.GuideReader.DAMAGE`: damage-type icons (frost snowflake bolt, fireball, arcane, nature, poison, shadow,
  holy, heavy melee sword, adds, mind control, unknown).
- `W.IconColumn`: a left column of icon buttons to pick a category (class, profession).

## Work rule
1. The direction is decided here, once, with care.
2. A redraw of a screen only applies this page: cards, icons, gold highlights. No new style per screen.
3. Redraw a screen only when Kawa asks for that screen (2026-12-13: only the raid and dungeon guides, and the
   Encyclopedia > Professions and Macros pages, the Officers recruitment page and the Calendar week strip use the cards so far).
4. Always keep the text detail next to an icon.
