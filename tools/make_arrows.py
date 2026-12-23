"""Small green arrows used inside texts (Encyclopedia > Game mechanics).

  python3 tools/make_arrows.py

Writes AngryOwlNest/Media/ArrowUp.tga and ArrowDown.tga, 32x32, 32-bit TGA, brand green #6dba65.
"""
from PIL import Image, ImageDraw

S = 32 * 8
img = Image.new("L", (S, S), 0)
d = ImageDraw.Draw(img)
d.polygon([(S // 2, S * 0.08), (S * 0.92, S * 0.52), (S * 0.08, S * 0.52)], fill=255)
d.rectangle((S * 0.34, S * 0.5, S * 0.66, S * 0.92), fill=255)
mask = img.resize((32, 32), Image.LANCZOS)
out = Image.new("RGBA", (32, 32), (0x6D, 0xBA, 0x65, 0))
out.putalpha(mask)
out.save("AngryOwlNest/Media/ArrowUp.tga")
out.transpose(Image.FLIP_TOP_BOTTOM).save("AngryOwlNest/Media/ArrowDown.tga")
print("written ArrowUp and ArrowDown")
