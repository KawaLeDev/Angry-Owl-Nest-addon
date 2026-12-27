"""Raid positions drawings for the Encyclopedia boss pages (POSITIONS card).

  python3 tools/make_raid_maps.py

Reads docs/raids/maps/*.svg (our own drawings, 360x290 view box, made by
tools/draw_raid_maps.py), renders
them 512 px wide with tools/render_svg.js (Node + Playwright), and writes
AngryOwlNest/Media/Maps/<name>.tga: 512x512, 24-bit, uncompressed, the
drawing in the top 512x412 (UI/GuideReader.lua crops it with SetTexCoord).
A boss uses one through `map = "<name>"` in Data/Guides.lua.
"""
import os
import subprocess
import tempfile
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "docs", "raids", "maps")
DST = os.path.join(ROOT, "AngryOwlNest", "Media", "Maps")
W, H, TEX = 512, 412, 512

os.makedirs(DST, exist_ok=True)
with tempfile.TemporaryDirectory() as tmp:
    subprocess.run(["node", os.path.join(ROOT, "tools", "render_svg.js"), SRC, tmp, str(W)], check=True)
    for name in sorted(os.listdir(tmp)):
        img = Image.open(os.path.join(tmp, name)).convert("RGB")
        if img.size != (W, H):
            img = img.resize((W, H), Image.LANCZOS)
        tex = Image.new("RGB", (TEX, TEX), (14, 13, 11))
        tex.paste(img, (0, 0))
        out = os.path.join(DST, name[:-4] + ".tga")
        tex.save(out, compression=None)
        print(out)
