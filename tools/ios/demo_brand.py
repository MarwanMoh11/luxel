"""Brand an exported iOS Demo project: the Luxel lantern icon with a DEMO ribbon, and "Luxel Demo" under it.

Same bundle id as the full game, so on the phone the demo takes the full game's place; both Xcode projects
(publish/ios, publish/ios_demo) stay buildable. Run after every "iOS Demo" export, before xcodebuild:
  uv run --no-project --with pillow python tools/ios/demo_brand.py publish/ios_demo
"""
import json
import re
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
PAL = {"void": (13, 11, 30), "wine": (160, 70, 106), "coral": (226, 114, 91), "cream": (255, 244, 220)}
FONT_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!-:x/.+="
N = 32  # the icon is a 32x32 pixel-art grid


def glyph(ch: str) -> list[tuple[int, int]]:
    font = Image.open(ROOT / "art/ui/font.png").convert("RGBA")
    i = FONT_CHARS.index(ch)
    return [(x, y) for y in range(5) for x in range(3) if font.getpixel((i * 3 + x, y))[3] > 0]


def ribbon_grid() -> dict[tuple[int, int], str]:
    g: dict[tuple[int, int], str] = {}
    top, bot = 22, 30  # rows: wine edge, coral body (text rows 24-28), wine edge
    for x in range(1, 31):
        for y in range(top, bot + 1):
            g[(x, y)] = "wine" if y in (top, bot) else "coral"
    for y in (top + 3, top + 4, top + 5):  # notched tails
        g.pop((1, y), None)
        g.pop((30, y), None)
    for y in (top + 4,):
        g.pop((2, y), None)
        g.pop((29, y), None)
    x0 = (N - 15) // 2
    for k, ch in enumerate("DEMO"):
        for gx, gy in glyph(ch):
            g[(x0 + k * 4 + gx, 24 + gy)] = "cream"
            if (x0 + k * 4 + gx + 1, 25 + gy) not in g or g[(x0 + k * 4 + gx + 1, 25 + gy)] == "coral":
                g.setdefault((x0 + k * 4 + gx + 1, 25 + gy), "coral")
    return g


def main() -> None:
    proj = Path(sys.argv[1] if len(sys.argv) > 1 else "publish/ios_demo")
    icons = proj / "Luxel/Images.xcassets/AppIcon.appiconset"
    base = Image.open(icons / "Icon-1024.png").convert("RGB")
    cell = base.width // N
    over = base.copy()
    for (x, y), c in ribbon_grid().items():
        over.paste(PAL[c], (x * cell, y * cell, (x + 1) * cell, (y + 1) * cell))
    out = ROOT / "web/icon_demo.png"
    over.save(out)
    for item in json.loads((icons / "Contents.json").read_text())["images"]:
        f = icons / item["filename"]
        w = Image.open(f).width
        over.resize((w, w), Image.NEAREST if w >= 256 else Image.LANCZOS).save(f)
    pbx = proj / "Luxel.xcodeproj/project.pbxproj"
    t = pbx.read_text()
    t = re.sub(r'INFOPLIST_KEY_CFBundleDisplayName = "[^"]*";', 'INFOPLIST_KEY_CFBundleDisplayName = "Luxel Demo";', t)
    pbx.write_text(t)
    print("branded", proj, "icon", out)


if __name__ == "__main__":
    main()
