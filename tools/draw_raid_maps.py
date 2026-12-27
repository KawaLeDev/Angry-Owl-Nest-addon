"""Draws the 23 raid positions drawings, all in one style (docs/UI.md 5b).

  python3 tools/draw_raid_maps.py && python3 tools/make_raid_maps.py

Writes docs/raids/maps/<Raid>-<boss>.svg (our own drawings, top view, not to scale).
Every drawing has the same three parts: the room on the first line, the fight in the
middle, one key sentence and the legend at the bottom. One meaning per shape and colour:
gold disc = boss, blue shield = tank, green cross = healer, red M / R = melee / ranged,
purple diamond = add, red dashes = danger, green dashes = good spot, gold arrow = move.
Facts come from the boss cards (Data/Guides.lua), nothing else.
"""
import html
import math
import os

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "docs", "raids", "maps")
W, H = 360, 290
GOLD, TANK, HEAL, DPS, ADD = "#cd9f43", "#4a90e2", "#6dba65", "#e05050", "#b07ce0"
BAD, GOOD, ICE = "#e04848", "#6dba65", "#9fd8ef"
INK, MUTE, WARN = "#f2ecdd", "#a39c8c", "#ffb9b0"
FLOOR = {"stone": ("#25211a", "#15130f"), "water": ("#1b3a54", "#0f2233"), "snow": ("#33434d", "#1a242b"),
         "green": ("#1e3826", "#101f15"), "lava": ("#35201a", "#1b110e"), "fel": ("#243018", "#131a0e")}


class Map:
    """One drawing. Coordinates: 360 wide, the fight between y 26 and y 236."""

    def __init__(self, name, room, key, floor="stone"):
        self.name, self.room, self.key, self.floor, self.p, self.top = name, room, key, floor, [], []

    def add(self, x):
        self.p.append(x)

    # The room: a round or a square one, always the same gold line.
    def round(self, x=180, y=131, r=104):
        self.add(f'<circle cx="{x}" cy="{y}" r="{r}" fill="url(#floor)" stroke="{GOLD}" stroke-width="1.6"/>')

    def square(self, x=20, y=28, w=320, h=206):
        self.add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="14" fill="url(#floor)" stroke="{GOLD}" stroke-width="1.6"/>')

    def thing(self, x, y, w, h, label=None, rx=5):      # a statue, a door, a tree, a nest...
        self.add(f'<rect x="{x - w / 2}" y="{y - h / 2}" width="{w}" height="{h}" rx="{rx}" fill="#3d3527" stroke="#8a7446"/>')
        if label:
            self.text(x, y + 3.5, label, MUTE)

    def ring(self, x, y, r, color=GOLD):                # a distance or a group, not a danger
        self.add(f'<circle cx="{x}" cy="{y}" r="{r}" fill="none" stroke="{color}" stroke-width="1.3" stroke-dasharray="4 3"/>')

    def zone(self, x, y, r, label=None, color=BAD):
        self.add(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{color}" fill-opacity="0.26" stroke="{color}" stroke-width="1.3" stroke-dasharray="4 3"/>')
        if label:
            self.text(x, y + 3.5, label, INK)

    def cone(self, x, y, tx, ty, w=0.45):
        a, n = math.atan2(ty - y, tx - x), math.hypot(tx - x, ty - y)
        p = [(x + n * math.cos(a + d), y + n * math.sin(a + d)) for d in (-w, w)]
        self.add(f'<path d="M{x},{y} L{p[0][0]:.0f},{p[0][1]:.0f} A{n:.0f},{n:.0f} 0 0 1 {p[1][0]:.0f},{p[1][1]:.0f} Z" '
                 f'fill="{BAD}" fill-opacity="0.26" stroke="{BAD}" stroke-width="1.3" stroke-dasharray="4 3"/>')

    def arrow(self, x1, y1, x2, y2, color=GOLD, dash=False, bend=0):
        d = ' stroke-dasharray="4 3"' if dash else ""
        mx, my = (x1 + x2) / 2 - (y2 - y1) * bend, (y1 + y2) / 2 + (x2 - x1) * bend
        a = math.atan2(y2 - my, x2 - mx)
        head = " ".join(f"{x2 + 9 * math.cos(a + t):.1f},{y2 + 9 * math.sin(a + t):.1f}" for t in (math.pi - 0.45, math.pi + 0.45))
        bx, by = x2 - 7 * math.cos(a), y2 - 7 * math.sin(a)
        self.add(f'<path d="M{x1},{y1} Q{mx:.1f},{my:.1f} {bx:.1f},{by:.1f}" fill="none" stroke="{color}" stroke-width="2"{d}/>'
                 f'<polygon points="{x2},{y2} {head}" fill="{color}"/>')

    # Who stands where. kind: B boss, T tank, H healer, M melee, R ranged, A add.
    def who(self, kind, *pts, label=None):
        for x, y in pts:
            self.top.append(token(kind, x, y, label))

    def text(self, x, y, t, color=INK, anchor="middle", size=9.5, bold=False):
        self.top.append(text(x, y, t, color, anchor, size, bold))

    def note(self, x, y, lines, color=INK, anchor="middle"):
        for i, t in enumerate(lines):
            self.text(x, y + i * 11.5, t, color, anchor)

    def svg(self):
        a, b = FLOOR[self.floor]
        out = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" font-family="Inter,Segoe UI,Arial,sans-serif" '
               f'role="img" aria-label="{html.escape(self.name, quote=True)}: positions">'
               f'<defs><radialGradient id="floor"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></radialGradient></defs>'
               f'<rect width="{W}" height="{H}" fill="#0e0d0b"/>', text(180, 17, self.room, MUTE)]
        out += self.p + self.top
        out.append(text(180, 252, self.key, GOLD, size=10.5, bold=True))
        out.append(f'<line x1="14" y1="260.5" x2="346" y2="260.5" stroke="{GOLD}" stroke-opacity="0.35"/>')
        x = 18
        for kind, word, step in (("B", "Boss", 46), ("T", "Tank", 45), ("H", "Healer", 52), ("M", "Melee", 48),
                                 ("R", "Ranged", 55), ("A", "Add", 38)):
            out.append(f'<g transform="translate({x},275) scale(0.72)">{token(kind, 0, 0)}</g>')
            out.append(text(x + 10, 278.5, word, INK, "start", 9))
            x += step
        out.append(f'<circle cx="{x}" cy="275" r="6" fill="{BAD}" fill-opacity="0.26" stroke="{BAD}" stroke-width="1.2" stroke-dasharray="3 2"/>')
        out.append(text(x + 10, 278.5, "Danger", INK, "start", 9))
        return "".join(out) + "</svg>\n"


def text(x, y, t, color=INK, anchor="middle", size=9.5, bold=False):
    b = ' font-weight="700"' if bold else ""
    return (f'<text x="{x}" y="{y}" fill="{color}" font-size="{size}" text-anchor="{anchor}"{b} stroke="#0b0a09" '
            f'stroke-width="2.6" stroke-linejoin="round" paint-order="stroke">{html.escape(t, quote=True)}</text>')


def token(kind, x, y, label=None):
    line = 'stroke="#0b0a09" stroke-width="1.5"'

    def letter(t, size):
        return (f'<text x="{x}" y="{y + size * 0.36:.1f}" fill="#0b0a09" font-size="{size}" font-weight="700" '
                f'text-anchor="middle">{t}</text>')
    if kind == "B":
        t = label or "B"
        return (f'<circle cx="{x}" cy="{y}" r="16" fill="{GOLD}" fill-opacity="0.28"/>'
                f'<circle cx="{x}" cy="{y}" r="12.5" fill="{GOLD}" {line}/>' + letter(t, 12 if len(t) == 1 else 9.5))
    if kind == "T":
        return (f'<path d="M{x},{y - 10} L{x + 9},{y - 7} V{y + 1} Q{x + 8},{y + 8} {x},{y + 11} Q{x - 8},{y + 8} {x - 9},{y + 1} '
                f'V{y - 7} Z" fill="{TANK}" {line}/>' + letter(label or "T", 10))
    if kind == "H":
        return (f'<circle cx="{x}" cy="{y}" r="8.8" fill="{HEAL}" {line}/>'
                f'<path d="M{x - 1.6},{y - 5} h3.2 v3.4 h3.4 v3.2 h-3.4 v3.4 h-3.2 v-3.4 h-3.4 v-3.2 h3.4 Z" fill="#0b0a09"/>')
    if kind == "A":
        t = label or "A"
        return (f'<path d="M{x},{y - 11} L{x + 11},{y} L{x},{y + 11} L{x - 11},{y} Z" fill="{ADD}" {line}/>'
                + letter(t, 9.5 if len(t) == 1 else 7.5))
    return f'<circle cx="{x}" cy="{y}" r="8.8" fill="{DPS}" {line}/>' + letter(label or kind, 10)


MAPS = {}


def new(file, name, room, key, floor="stone"):
    MAPS[file] = Map(name, room, key, floor)
    return MAPS[file]


# ---------------------------------------------------------------- Barrow Deeps
m = new("Barrow-chillhowl", "Chillhowl", "frozen cavern, elementals along the walls", "Squall pulls in: run out, come back after the Smash", "snow")
m.square()
m.zone(70, 72, 30, "old ice")
m.who("B", (165, 72)); m.who("T", (165, 46)); m.who("M", (143, 88), (187, 88))
m.arrow(192, 48, 268, 48); m.note(274, 66, ["after a Smash: tank", "20-30 yd on"], GOLD)
m.ring(165, 72, 42, BAD); m.text(238, 104, "Smash: 20 yd", WARN)
m.who("R", (75, 160), (120, 172), (215, 168), (265, 150)); m.who("H", (95, 200), (240, 200))
m.arrow(165, 118, 165, 170); m.text(165, 184, "run 20+ yd out", GOLD)
m.text(165, 224, "5-8 yd apart: a stalagmite hits 2 players")

m = new("Barrow-elder-tangleclaw", "Elder Tangleclaw", "root cave (totem places are examples)", "Totems first: Fire, Wind, Water, Earth", "green")
m.square()
m.who("B", (180, 100)); m.who("T", (180, 72)); m.who("M", (158, 114), (202, 114))
for (x, y), t in zip([(80, 70), (280, 70), (80, 150), (280, 150)], ["1", "2", "3", "4"]):
    m.who("A", (x, y), label=t)
m.note(80, 90, ["Fire"], ADD); m.note(280, 90, ["Wind"], ADD); m.note(80, 170, ["Water"], ADD); m.note(280, 170, ["Earth"], ADD)
m.who("R", (130, 160), (180, 170), (230, 160)); m.who("H", (148, 200), (212, 200))
m.arrow(134, 104, 96, 80); m.arrow(226, 104, 264, 80)
m.ring(300, 208, 14, ICE); m.who("R", (300, 208)); m.note(232, 224, ["bubble: break it"], ICE)
m.text(90, 224, "12 yd apart if you can", INK)

m = new("Barrow-khalith-the-dreadspinner", "Khalith the Dreadspinner", "spider lair: the webs along the walls slow you", "Chased? Small circles around Arrax")
m.square()
m.add(f'<rect x="28" y="36" width="304" height="190" rx="9" fill="none" stroke="{BAD}" stroke-width="7" stroke-opacity="0.22"/>')
m.who("B", (180, 122), label="Arr"); m.who("T", (180, 94)); m.who("M", (160, 138), (200, 138))
m.ring(180, 122, 52, GOLD); m.who("R", (222, 92)); m.who("A", (252, 132), label="Kh"); m.arrow(248, 118, 234, 100, ADD)
m.arrow(212, 80, 146, 84, GOLD, bend=0.3)
m.note(292, 128, ["Khalith: slow", "her all fight"], ADD); m.note(94, 78, ["run this way"], GOLD)
m.who("R", (110, 150), (130, 178), (232, 178)); m.who("H", (160, 192), (200, 192))
m.text(180, 220, "webs: stay off the walls", WARN)

m = new("Barrow-well-of-sorrow", "Well of Sorrow", "he never moves, fungal monsters around: kill them first", "Always someone in melee. Pool = stacks gone", "water")
m.square()
m.who("B", (180, 92)); m.who("T", (180, 64)); m.who("M", (156, 80), (204, 80))
for x, y in [(110, 146), (180, 156), (250, 146)]:
    m.zone(x, y, 19, None, GOOD); m.who("A", (x, y))
m.text(180, 190, "3 Tears, killed 10 yd apart: 1 green pool each", HEAL)
m.who("R", (60, 90), (60, 160), (300, 90), (300, 160)); m.who("H", (90, 206), (270, 206))
m.arrow(72, 158, 90, 150)
m.ring(60, 90, 24, BAD); m.note(60, 54, ["Power: 8 yd", "from everyone"], WARN)
m.arrow(192, 146, 196, 118, ADD, True); m.text(236, 126, "tank taunts them", TANK)

m = new("Barrow-amethrax", "Amethrax", "cavern with purple crystals", "After each big crystal: 25-40 yd along the wall")
m.round()
m.who("B", (180, 66)); m.who("T", (180, 40)); m.cone(180, 66, 180, 30, 0.6)
m.who("M", (160, 84), (180, 90), (200, 84)); m.who("R", (146, 116), (180, 122), (214, 116)); m.who("H", (164, 144), (196, 144))
m.zone(103, 98, 27, "crystal"); m.zone(112, 176, 27, "crystal")
m.arrow(234, 72, 264, 134, GOLD, bend=-0.16)
m.note(312, 78, ["next spot", "along the wall"], GOLD)
m.note(44, 60, ["25 yd burn,", "stays all fight"], WARN); m.note(256, 34, ["Breaker: tank only"], WARN)
m.who("T", (218, 62)); m.note(304, 52, ["2nd tank taunts"], TANK)
m.text(200, 180, "raid on the inner side"); m.text(200, 192, "behind him")

m = new("Barrow-del-lynar-songwood", "Del'lynar Songwood", "square room, a marker on each of the 4 walls", "Advance: run to the OPPOSITE wall")
m.square()
m.who("B", (180, 118)); 
m.who("M", (128, 112), (116, 124), (128, 136)); m.who("T", (66, 124)); m.who("H", (92, 156))
m.who("R", (232, 112), (244, 124), (232, 136)); m.who("T", (294, 124)); m.who("H", (268, 156))
m.arrow(156, 122, 84, 124, "#c9a2ff", True); m.arrow(204, 122, 276, 124, "#c9a2ff", True)
m.note(96, 82, ["group 1: orb 1", "3 soak, tank last"], "#d9c2ff"); m.note(264, 82, ["group 2: orb 2", "3 soak, tank last"], "#d9c2ff")
m.arrow(180, 160, 180, 206); m.arrow(180, 78, 180, 56)
m.text(180, 46, "he picks a wall", WARN); m.text(180, 222, "you stand against this one", GOLD)
m.zone(48, 206, 15, "img"); m.zone(312, 206, 15, "img"); m.text(262, 206, "images: 8 yd", WARN)

m = new("Barrow-ravus-and-darlissa", "Ravus and Darlissa", "back wall on top, door at the bottom", "Bosses 40-55 yd apart, bombs on the back wall")
m.square()
m.thing(180, 234, 44, 10, None, 3); m.text(180, 226, "door", MUTE)
m.who("B", (92, 84), label="Rav"); m.who("B", (268, 84), label="Dar"); m.who("T", (92, 56), (268, 56))
m.who("M", (116, 100), (244, 100))
m.who("R", (46, 96), (314, 96)); m.note(56, 120, ["bait"], GOLD); m.note(304, 120, ["bait"], GOLD)
m.zone(152, 48, 14, None); m.zone(180, 48, 14, None); m.zone(208, 48, 14, None); m.text(180, 77, "bomb pools", WARN)
m.arrow(180, 146, 180, 86, GOLD, True)
m.who("H", (160, 178), (200, 178)); m.who("R", (140, 156), (220, 156), (180, 158))
m.arrow(58, 142, 150, 132, ADD, True, 0.12); m.arrow(302, 142, 210, 132, ADD, True, -0.12)
m.note(76, 172, ["charmed players", "cross: slow them"], ADD); m.note(288, 172, ["half health", "frees them"], ADD)

m = new("Barrow-sonya-darkhallow", "Sonya Darkhallow", "round room with pillars and statues", "Dark phase: stack, then 15 yd, 3 times")
m.round(); m.add(f'<circle cx="180" cy="131" r="58" fill="none" stroke="{GOLD}" stroke-opacity="0.45"/>')
for x, y in [(180, 96), (215, 131), (180, 166), (145, 131)]:
    m.thing(x, y, 13, 13)
m.text(180, 134, "pillars", MUTE)
m.who("B", (180, 52)); m.who("T", (156, 44), (204, 44)); m.note(276, 40, ["swap on every", "Shadow Strike"], TANK)
m.ring(258, 158, 22, GOLD); m.who("R", (252, 150), (266, 152), (250, 166)); m.who("H", (264, 167))
m.text(318, 162, "1: stack", GOLD)
for i, (x, y) in enumerate([(222, 204), (180, 214), (138, 204)]):
    m.zone(x, y, 14, str(i + 2), GOOD)
m.arrow(262, 184, 238, 206, GOLD, bend=0.15); m.arrow(206, 212, 196, 215); m.arrow(164, 215, 154, 211)
m.note(48, 200, ["15 yd each time,", "same way round"], GOLD)
m.who("R", (104, 96), (98, 134), (114, 168)); m.note(40, 110, ["light: 10 yd", "apart (knives)"], WARN)
m.who("A", (228, 74), label="Av"); m.note(310, 84, ["Avatar: next", "to her, burn it"], ADD)

m = new("Barrow-umbrinoth", "Umbrinoth", "portals: north imps, east felguard, west felhunters", "Infernal Slash: 5 or more in front", "fel")
m.square()
m.who("B", (180, 92)); m.cone(180, 92, 180, 176, 0.6)
m.who("T", (180, 120)); m.who("M", (158, 130), (202, 130)); m.who("R", (150, 154), (180, 156), (210, 154))
m.who("H", (166, 142), (194, 142)); m.text(180, 192, "share the Slash", WARN)
m.zone(180, 44, 13, None, "#7bd04a"); m.zone(318, 104, 13, None, "#7bd04a"); m.zone(42, 104, 13, None, "#7bd04a")
m.text(246, 48, "80%: 12 imps", ADD); m.note(302, 74, ["60%:", "Felguard"], ADD); m.note(60, 74, ["40%: 4", "Felhunters"], ADD)
for x in (52, 80, 108):
    m.zone(x, 212, 13)
m.note(80, 178, ["Mark of Chaos: dispel", "here, Infernal lands"], WARN)
m.ring(284, 170, 20, BAD); m.who("M", (284, 170)); m.note(284, 206, ["Mark of Doom: 5 yd", "out, THEN decurse"], WARN)
m.arrow(216, 144, 260, 162); m.arrow(142, 156, 112, 166)

# ---------------------------------------------------------------- Onyxia's Lair
m = new("Onyxia-onyxia", "Onyxia", "north on top, whelp caves in the south", "Nobody in front, nobody behind", "lava")
m.square()
m.cone(196, 112, 196, 42, 0.5); m.cone(196, 112, 196, 178, 0.45)
m.who("B", (196, 112)); m.who("T", (196, 48)); m.note(284, 50, ["Flame Breath:", "tank only"], WARN)
m.text(196, 168, "Tail Sweep", WARN)
m.who("M", (170, 100), (168, 118)); m.who("R", (110, 82), (92, 106), (110, 130), (72, 84)); m.who("H", (74, 130), (92, 152))
m.text(88, 58, "raid on her WEST side")
m.thing(62, 216, 56, 22, "cave"); m.thing(298, 216, 56, 22, "cave")
m.who("A", (100, 196), (120, 206), (258, 200), (238, 208)); m.who("T", (146, 192), (272, 172))
m.note(180, 222, ["whelps, Lair Guards"], ADD)
m.arrow(224, 112, 262, 112, WARN, True); m.note(300, 106, ["Deep Breath:", "leave the line", "she faces"], WARN)

# ---------------------------------------------------------------- Hyjal Summit
m = new("Hyjal-bandalar", "Bandalar", "round platform", "Heaven's Wrath on you: run to the edge, alone")
m.round()
m.cone(180, 74, 180, 28, 0.5); m.who("B", (180, 74)); m.who("T", (180, 48)); m.note(276, 40, ["Wild Slash: tank only"], WARN)
m.who("M", (158, 96), (180, 102), (202, 96)); m.who("R", (146, 132), (180, 138), (214, 132), (163, 158), (197, 158))
m.who("H", (146, 180), (180, 186), (214, 180))
m.who("T", (254, 112)); m.who("A", (274, 92), (278, 128)); m.arrow(242, 104, 206, 80, ADD); m.note(318, 152, ["treants", "to the boss"], ADD)
for x, y in [(84, 112), (106, 200), (254, 200)]:
    m.zone(x, y, 16)
m.arrow(134, 128, 104, 117); m.arrow(136, 184, 122, 192); m.arrow(224, 186, 238, 193)
m.note(42, 60, ["Wrath: 3 ways", "out, 10 yd"], WARN)

m = new("Hyjal-ancient-of-decay", "Ancient of Decay", "clearing before ruined steps (clear the left pack first)", "Putrefaction: all walk 35 yd to the right", "green")
m.square()
m.cone(180, 104, 180, 50, 0.5); m.who("B", (180, 104)); m.who("T", (180, 76), (214, 84)); m.note(284, 60, ["breath: tank only,", "swap every time"], WARN)
m.who("M", (158, 124), (180, 130), (202, 124)); m.who("R", (134, 158), (164, 168), (196, 168), (226, 158), (180, 192)); m.who("H", (148, 196), (212, 196))
m.zone(62, 150, 25, "cure", GOOD); m.arrow(122, 157, 90, 152); m.note(76, 192, ["Mycosis: walk out", "left, then cure"], HEAL)
m.arrow(250, 140, 326, 140); m.note(288, 160, ["next place,", "together"], GOLD)

m = new("Hyjal-time-lost-battalion", "Time-Lost Battalion", "stone paths (Verdant Labyrinth)", "Spread 8-10 yd, walk the fire out")
m.square()
m.cone(76, 110, 160, 72, 0.25); m.who("B", (76, 110)); m.who("T", (50, 110)); m.note(76, 140, ["commander", "at the edge"], GOLD)
m.note(150, 48, ["Basaltus: empty lane"], WARN)
m.who("R", (170, 140), (230, 144), (150, 182), (210, 186), (262, 180)); m.who("H", (200, 138), (180, 184)); m.who("M", (104, 122), (72, 82))
m.who("T", (276, 98)); m.who("A", (300, 78), (306, 112)); m.arrow(264, 106, 226, 122, ADD); m.note(292, 142, ["soldiers into", "the raid: cleave"], ADD)
m.zone(302, 200, 17, "fire"); m.arrow(272, 188, 284, 194); m.text(200, 222, "Chaos Brand: fire at the side", WARN)

m = new("Hyjal-sylvestris-dusksong", "Sylvestris Dusksong", "sandy plateau next to a giant nest", "10 yd apart (Ricochet), walk out of Rain")
m.square()
m.thing(304, 62, 50, 44, "nest", 22)
m.who("B", (104, 96)); m.who("T", (78, 82)); m.note(104, 126, ["Sylvestris"], GOLD); m.thing(48, 60, 34, 20, "ruin")
m.who("A", (252, 104), label="bird"); m.who("T", (278, 112)); m.note(256, 134, ["bird lands at 80%"], ADD)
m.who("R", (76, 178), (116, 160), (150, 190), (190, 166), (226, 190), (250, 160)); m.who("H", (154, 142), (196, 134))
m.zone(302, 194, 22, "Rain"); m.arrow(284, 180, 262, 168)
m.text(160, 222, "side by side after 60%: 10 yd only for tanks and melee")

m = new("Hyjal-old-gloomlurker", "Old Gloomlurker", "lake in thick mist: NEVER leave the water (reset)", "Horror: turn round, all on it, dead in 15 s", "water")
m.square()
m.thing(180, 46, 26, 20, "tree"); m.who("T", (180, 70)); m.who("B", (180, 98)); m.note(252, 54, ["tank's back to a tree"], TANK)
m.who("M", (158, 116), (180, 124), (202, 116)); m.who("R", (158, 148), (180, 154), (202, 148), (168, 178)); m.who("H", (194, 176), (180, 202))
m.who("A", (304, 128)); m.arrow(212, 104, 288, 124, WARN, True); m.text(256, 98, "30+ yd", WARN); m.note(300, 152, ["Horror never", "moves"], ADD)
m.arrow(156, 92, 104, 84); m.note(82, 64, ["tank walks him", "away from it"], GOLD)
m.who("A", (66, 164)); m.who("T", (92, 164)); m.note(80, 190, ["Foglurker: held", "close, never killed"], ADD)

m = new("Hyjal-gharalis-the-abyssal", "Gharalis the Abyssal", "Sunken Monolith over the lake", "After a Boiling Scream wait 2 s: the water kills", "water")
m.square()
m.add(f'<circle cx="180" cy="131" r="78" fill="#211d16" stroke="{GOLD}" stroke-width="1.6"/>')
for x, y in [(180, 53), (258, 131), (180, 209), (102, 131)]:
    m.thing(x, y, 15, 15, None, 3)
m.text(180, 78, "4 pearl pedestals", MUTE)
m.who("B", (212, 106)); m.who("T", (232, 92), (196, 88)); m.arrow(228, 122, 212, 168, GOLD, bend=-0.2)
m.zone(150, 130, 12, None); m.zone(166, 154, 12, None); m.note(176, 184, ["walk him along the edge"], GOLD)
m.who("A", (56, 70), (308, 60), (58, 190), label="o"); m.note(56, 92, ["pearls: fish!"], ADD)
m.arrow(254, 172, 292, 190, ICE); m.note(292, 208, ["Miasma: wash", "in the water"], ICE)

m = new("Hyjal-kathris-the-haunted", "Kathris the Haunted", "Burial Chamber: she stays in the middle, starts at 40%", "Marked: back wall, 50 yd away, 6 yd apart")
m.round(); m.add(f'<circle cx="180" cy="131" r="68" fill="none" stroke="{GOLD}" stroke-opacity="0.45"/>')
m.who("B", (180, 106)); m.who("T", (180, 78)); m.who("M", (156, 118), (204, 118), (180, 132)); m.who("R", (150, 92), (210, 92)); m.who("H", (134, 112), (226, 112))
m.who("R", (112, 188), (140, 206), (172, 214), (206, 212), (238, 198))
m.arrow(172, 200, 177, 150, ADD, True); m.arrow(134, 192, 158, 146, ADD, True)
m.note(40, 118, ["ghosts walk", "for 20 s: stun", "and kill them"], ADD); m.note(316, 178, ["next marks:", "30 yd further"], GOLD)
m.arrow(256, 186, 276, 158, GOLD, bend=-0.1)

m = new("Hyjal-anara-chillwind", "Anara Chillwind", "round platform: leaving it resets her", "Marks: outer wall, 20 yd apart, THEN dispel", "snow")
m.round()
m.ring(180, 131, 42); m.who("B", (180, 82)); m.who("T", (208, 74)); m.who("M", (154, 78), (156, 102))
m.who("R", (110, 100), (100, 124), (122, 128), (108, 150)); m.who("H", (130, 104), (130, 152))
m.note(180, 122, ["Starfall: all", "move 10 yd,", "same way round"], GOLD); m.arrow(136, 172, 222, 178, GOLD, bend=0.28)
m.who("T", (264, 98)); m.arrow(220, 78, 252, 92); m.note(316, 78, ["Fire: tank 10 yd", "out, then dispel"], WARN)
for x, y in [(104, 192), (180, 221), (256, 192)]:
    m.zone(x, y, 13, "void")

m = new("Hyjal-elder-minderel", "Elder Minderel", "snow arena, ice platforms, no adds into the water", "Phase 2: never in his facing (Cyclone)", "water")
m.square()
m.add(f'<circle cx="180" cy="131" r="84" fill="#33434d" stroke="{GOLD}" stroke-width="1.6"/>')
for x, y in [(54, 60), (306, 60), (54, 200), (306, 200)]:
    m.thing(x, y, 44, 24, "ice")
m.note(56, 88, ["Talon druids"], ADD); m.note(304, 88, ["Talon druids"], ADD)
m.who("B", (180, 128), label="Ala"); m.note(180, 156, ["not full before both", "Huntresses are dead"], HEAL); m.who("H", (148, 190), (180, 196), (212, 190))
m.who("A", (104, 114)); m.who("T", (80, 124)); m.note(98, 144, ["Huntress 1"], ADD); m.who("A", (256, 114)); m.who("T", (280, 124)); m.note(264, 144, ["Huntress 2"], ADD)
m.who("T", (180, 66)); m.note(180, 90, ["Sentinels here, Claw", "druid: only stuns"], TANK)

m = new("Hyjal-tracker-stillwind", "Tracker Stillwind", "open plateau, no walls: falling off = dead", "Wind: all on the ice of the middle trap", "snow")
m.round()
m.cone(180, 92, 92, 62, 0.2); m.zone(180, 160, 42, None, ICE)
m.who("B", (180, 92)); m.who("T", (180, 62)); m.who("M", (156, 106), (204, 106))
m.who("R", (160, 144), (182, 138), (202, 146), (170, 166)); m.who("H", (150, 164), (194, 168), (180, 188))
m.note(44, 56, ["Multi-Shot:", "step sideways"], WARN); m.zone(236, 80, 12, None, ICE); m.note(312, 62, ["other traps:", "step off"], ICE)
m.who("A", (328, 160), label="bird"); m.arrow(226, 160, 312, 160); m.note(312, 184, ["walk to the bird"], GOLD)
m.text(180, 220, "one player sets it off", ICE)

m = new("Hyjal-council-of-thorns", "Council of Thorns", "stay inside the room (reset)", "Kick every Tranquility (Mave)", "green")
m.square()
m.ring(118, 112, 48); m.text(118, 54, "pile: Baelin, Sendariel, Mave", GOLD)
m.who("A", (98, 106), label="Ba"); m.who("A", (120, 98), label="Se"); m.who("A", (140, 114), label="Ma")
m.who("T", (76, 92), (118, 74), (162, 96)); m.who("M", (98, 134), (118, 140), (138, 134))
m.who("A", (278, 100), label="St"); m.who("T", (302, 86)); m.who("H", (304, 116)); m.note(284, 140, ["Starsong: own tank", "and healer"], ADD)
m.arrow(174, 104, 262, 101, WARN, True); m.text(216, 92, "25 yd", WARN)
m.who("R", (72, 182), (106, 190), (140, 190), (174, 182)); m.who("H", (88, 206), (158, 208))
m.zone(236, 186, 22, "spot 2", GOOD); m.arrow(166, 134, 218, 170); m.note(300, 192, ["Hurricane:", "pile moves here"], WARN)

m = new("Hyjal-nythus-the-dreambound", "Nythus the Dreambound", "talk to him to start, he never moves", "Emerald Lightning goes to the farthest player", "green")
m.square()
m.cone(110, 114, 44, 114, 0.55); m.who("B", (110, 114)); m.who("T", (80, 114)); m.note(82, 172, ["breath: 1 tank only,", "swap every time"], WARN)
m.ring(182, 126, 36); m.who("M", (166, 110), (186, 104), (202, 118)); m.who("R", (168, 146), (190, 148)); m.who("H", (184, 126), (206, 138)); m.who("T", (160, 128))
m.text(182, 82, "one pile", GOLD); m.note(184, 178, ["brambles: area damage"], INK)
m.who("R", (300, 90), (300, 158)); m.text(300, 72, "bait", GOLD); m.text(300, 182, "bait", GOLD); m.text(302, 127, "15 yd", WARN)
m.arrow(222, 124, 280, 124, WARN, True); m.text(250, 114, "20 yd", WARN)

m = new("Hyjal-the-wild-king", "The Wild King", "Pinnacle of the Dream, root platform", "Spider: stack 10 yd. Lizard: spread. Raven: Tremor")
m.round()
m.ring(144, 90, 36, BAD); m.who("B", (150, 96)); m.who("T", (126, 82)); m.note(46, 52, ["45%: tank alone,", "10 yd clear"], WARN)
m.who("T", (204, 74)); m.note(290, 52, ["2nd tank: taunt", "every bleed"], TANK)
m.who("R", (182, 142), (210, 126), (218, 158), (182, 176), (152, 162)); m.who("H", (238, 136), (204, 196))
m.zone(104, 152, 17, "pool"); m.note(46, 186, ["green pool:", "drag him out"], WARN)
m.who("R", (260, 178)); m.who("A", (300, 142), label="sp"); m.arrow(292, 152, 272, 170, ADD); m.note(310, 200, ["chased: walk away,", "raid kills the spirit"], ADD)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for file, drawing in MAPS.items():
        with open(os.path.join(OUT, file + ".svg"), "w") as f:
            f.write(drawing.svg())
    print(len(MAPS), "drawings")
