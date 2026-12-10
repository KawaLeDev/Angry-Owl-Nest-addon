"""Rounded shapes for the interface: a filled rounded square and its outline,
in three corner sizes. The game stretches them with texture slicing
(SetTextureSliceMargins), so the corners keep their size at any frame size.

  python3 tools/make_shapes.py

Writes AngryOwlNest/Media/Round{4,8,16}.tga (fill) and Ring{4,8,16}.tga
(1-pixel outline), white, 64x64, and Rule.tga (a line fading at both ends),
32-bit TGA. Colour comes from the game.
"""
from PIL import Image, ImageDraw

SIZE, SS = 64, 8          # texture size, supersampling for smooth corners


def shape(radius, ring):
    big = SIZE * SS
    mask = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle((0, 0, big - 1, big - 1), radius=radius * SS, fill=255)
    if ring:
        w = SS  # one texture pixel
        d.rounded_rectangle((w, w, big - 1 - w, big - 1 - w), radius=max(0, radius - 1) * SS, fill=0)
    mask = mask.resize((SIZE, SIZE), Image.LANCZOS)
    img = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
    img.putalpha(mask)
    return img


for r in (4, 8, 16):
    shape(r, False).save(f"AngryOwlNest/Media/Round{r}.tga")
    shape(r, True).save(f"AngryOwlNest/Media/Ring{r}.tga")
# A rule that fades out on the first and last 22 % of its length.
rule = Image.new("RGBA", (256, 2), (255, 255, 255, 0))
for x in range(256):
    a = int(255 * min(1, min(x, 255 - x) / (256 * 0.22)))
    for y in range(2):
        rule.putpixel((x, y), (255, 255, 255, a))
rule.save("AngryOwlNest/Media/Rule.tga")
print("written Round/Ring 4, 8, 16 and Rule")
