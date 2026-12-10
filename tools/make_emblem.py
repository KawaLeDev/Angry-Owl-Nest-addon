"""Make the addon's emblem textures from the official guild logo.

  python3 tools/make_emblem.py docs/design/angry-owl-logo.png

Writes, as 32-bit uncompressed TGA (what the WoW client reads):
  AngryOwlNest/Media/Seal.tga     256x256, the whole seal (large sizes)
  AngryOwlNest/Media/Emblem.tga   128x128, the owl alone inside its ring (small sizes: header, minimap)

docs/UI.md: small sizes use an owl-only crop, not the full seal.
"""
import sys
from PIL import Image, ImageDraw

OWL_CROP = (0.215, 0.205, 0.785, 0.775)   # fraction of the logo: the owl and the inner ring


def round_mask(img):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).ellipse((0, 0, img.size[0] - 1, img.size[1] - 1), fill=255)
    out = img.copy()
    alpha = Image.composite(img.getchannel("A"), Image.new("L", img.size, 0), mask)
    out.putalpha(alpha)
    return out


src = Image.open(sys.argv[1]).convert("RGBA")
w, h = src.size
side = min(w, h)
src = src.crop(((w - side) // 2, (h - side) // 2, (w - side) // 2 + side, (h - side) // 2 + side))

seal = round_mask(src.resize((256, 256), Image.LANCZOS))
seal.save("AngryOwlNest/Media/Seal.tga")

l, t, r, b = (int(f * side) for f in OWL_CROP)
owl = src.crop((l, t, r, b)).resize((128, 128), Image.LANCZOS)
# Opaque seal black behind the owl, so it reads on any minimap.
bg = Image.new("RGBA", owl.size, (10, 9, 8, 255))
owl = round_mask(Image.alpha_composite(bg, owl))
owl.save("AngryOwlNest/Media/Emblem.tga")
print("written Seal.tga", seal.size, "and Emblem.tga", owl.size)
