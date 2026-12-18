#!/usr/bin/env python3
"""Generate pixel-art sprite sheets for Luxel Finale: FUSION.
Strictly uses the 20 Last Light colours (exact RGB, opaque or transparent).
Run: uv run --no-project --with pillow python luxel/finale/fusion/gen_art.py
"""
from __future__ import annotations
import math
import os
from PIL import Image

PAL = {
    "void":    (0x0d, 0x0b, 0x1e, 255),
    "night":   (0x21, 0x1a, 0x3b, 255),
    "dusk":    (0x3d, 0x2c, 0x5c, 255),
    "plum":    (0x6a, 0x3d, 0x6f, 255),
    "wine":    (0xa0, 0x46, 0x6a, 255),
    "coral":   (0xe2, 0x72, 0x5b, 255),
    "apricot": (0xf5, 0xa9, 0x6a, 255),
    "gold":    (0xff, 0xd9, 0x8c, 255),
    "cream":   (0xff, 0xf4, 0xdc, 255),
    "pine":    (0x1d, 0x3d, 0x4c, 255),
    "teal":    (0x2b, 0x6b, 0x68, 255),
    "jade":    (0x4c, 0x9e, 0x78, 255),
    "lime":    (0xa3, 0xcf, 0x7d, 255),
    "deep":    (0x26, 0x38, 0x73, 255),
    "blue":    (0x3e, 0x6d, 0xb0, 255),
    "sky":     (0x78, 0xa9, 0xda, 255),
    "ice":     (0xc7, 0xe5, 0xef, 255),
    "mauve":   (0x8a, 0x6e, 0x91, 255),
    "stone":   (0xc2, 0xa7, 0xae, 255),
    "rose":    (0xec, 0x9f, 0xa8, 255),
    ".":       (0, 0, 0, 0),
}

LETTER = {
    ".": ".",
    "v": "void",
    "n": "night",
    "d": "dusk",
    "p": "plum",
    "w": "wine",
    "c": "coral",
    "a": "apricot",
    "g": "gold",
    "C": "cream",
    "P": "pine",
    "t": "teal",
    "j": "jade",
    "l": "lime",
    "D": "deep",
    "b": "blue",
    "s": "sky",
    "i": "ice",
    "m": "mauve",
    "S": "stone",
    "r": "rose",
}

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art")


def put(img: Image.Image, x: int, y: int, col: str) -> None:
    if col == ".":
        return
    w, h = img.size
    if 0 <= x < w and 0 <= y < h:
        img.putpixel((x, y), PAL[col])


def paint_grid(img: Image.Image, ox: int, oy: int, rows: list[str]) -> None:
    for dy, row in enumerate(rows):
        for dx, ch in enumerate(row):
            cname = LETTER.get(ch, ".")
            if cname != ".":
                put(img, ox + dx, oy + dy, cname)


def add_outline(frame: Image.Image, dark_col: str = "night", lit_col: str = "dusk") -> Image.Image:
    w, h = frame.size
    out = frame.copy()
    px = frame.load()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] != 0:
                continue
            has_n = False
            lit = False
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] > 0:
                    has_n = True
                    if dx > 0 or dy > 0:
                        lit = True
            if has_n:
                out.putpixel((x, y), PAL[lit_col if lit else dark_col])
    return out


def make_super_lantern_hand() -> Image.Image:
    """4 frames x 20x16: Winged reborn lantern — Pip's luminous lime-gold wings fused to the brass frame."""
    strip = Image.new("RGBA", (80, 16), (0, 0, 0, 0))
    for f in range(4):
        ox = f * 20
        wing_lift = [0, -1, 0, 1][f]
        # Brass lantern body centered in cols 5..14 (10px wide, rows 2..13)
        heart = [
            [
                ".......nnggnn.......",
                "......na....an......",
                "......nnddddnn......",
                ".....nnaggggan......",
                ".....ndjllllgn......",
                ".....nglCClCgn......",
                ".....nglCllCgn......",
                ".....ngjlljlgn......",
                ".....naajllaan......",
                ".....nndddddnn......",
                "......nnagann.......",
                "........ngn.........",
            ],
            [
                ".......nnggnn.......",
                "......na....an......",
                "......nnddddnn......",
                ".....nnaggggan......",
                ".....ndjlCllgn......",
                ".....ngCCllCgn......",
                ".....nglCClCgn......",
                ".....ngjllllgn......",
                ".....naajjlaan......",
                ".....nndddddnn......",
                "......nnagann.......",
                "........ngn.........",
            ],
            [
                ".......nnggnn.......",
                "......na....an......",
                "......nnddddnn......",
                ".....nnaggggan......",
                ".....ndgllllgn......",
                ".....nglCCCggn......",
                ".....ngClCCggn......",
                ".....ngjllljgn......",
                ".....naagjlaan......",
                ".....nndddddnn......",
                "......nnagann.......",
                "........ngn.........",
            ],
            [
                ".......nnggnn.......",
                "......na....an......",
                "......nnddddnn......",
                ".....nnaggggan......",
                ".....ndjllClgn......",
                ".....nglCCClgn......",
                ".....ngjlCllgn......",
                ".....ngjjlljgn......",
                ".....naajjlaan......",
                ".....nndddddnn......",
                "......nnagann.......",
                "........ngn.........",
            ],
        ][f]
        # Luminous Pip wings anchored directly to cols 5 (left) and 13 (right), within cols 1..18
        for side in (-1, 1):
            bx = 5 if side == -1 else 13
            wy = 6 + wing_lift
            # Upper flared wing (gold leading edge, cream/lime core, jade base)
            put(strip, ox + bx + side * 1, wy - 1, "gold")
            put(strip, ox + bx + side * 2, wy - 2, "gold")
            put(strip, ox + bx + side * 3, wy - 3, "cream" if f % 2 == 0 else "gold")
            put(strip, ox + bx + side * 4, wy - 3, "gold")
            put(strip, ox + bx + side * 1, wy, "cream")
            put(strip, ox + bx + side * 2, wy - 1, "lime")
            put(strip, ox + bx + side * 3, wy - 2, "lime")
            put(strip, ox + bx + side * 4, wy - 2, "lime")
            put(strip, ox + bx + side * 1, wy + 1, "lime")
            put(strip, ox + bx + side * 2, wy, "jade")
            put(strip, ox + bx + side * 3, wy - 1, "jade")
            # Lower trailing lobe (lime & jade, directly attached to brass side)
            put(strip, ox + bx + side * 1, wy + 2, "lime")
            put(strip, ox + bx + side * 2, wy + 3, "lime")
            put(strip, ox + bx + side * 3, wy + 3, "jade")
            put(strip, ox + bx + side * 1, wy + 3, "jade")
        paint_grid(strip, ox, 2, heart)
        if f in (0, 2):
            put(strip, ox + 9, 2, "cream")
            put(strip, ox + 10, 2, "cream")
    return strip


def make_pip_hurt() -> Image.Image:
    """4 frames x 16x16: Hurt Pip with one damaged drooping wing (Beat 10: The Cost).
    Frames: 0=tumble_a, 1=tumble_b, 2=cradled_dim, 3=cradled_pulse.
    """
    strip = Image.new("RGBA", (64, 16), (0, 0, 0, 0))
    frames = [
        # Frame 0: tumbling out — left wing open ice/lime, right wing bent/damaged stone/mauve
        [
            "................",
            "................",
            "...ii...........",
            "..iili..........",
            "...ilj....m.....",
            "....njnnmSS.....",
            "....njllmnm.....",
            "....njCljn......",
            ".....njjn.......",
            "......nn........",
            "................",
            "................",
        ],
        # Frame 1: tumbling flip — uneven flutter
        [
            "................",
            "................",
            "................",
            "..iil...........",
            ".iiilj..........",
            "...njnnmS.......",
            "...njlCnnSm.....",
            "....njlln.m.....",
            ".....njjn.......",
            "......nn........",
            "................",
            "................",
        ],
        # Frame 2: cradled dim — left wing resting, right damaged wing drooping low, muted jade/mauve glow
        [
            "................",
            "................",
            "................",
            "................",
            ".....nnnn.......",
            "..iinjtjjn......",
            ".iiijjlmjnS.....",
            "..jjnjjjn.Sm....",
            ".....nnnn..S....",
            "...........m....",
            "................",
            "................",
        ],
        # Frame 3: cradled living pulse — gentle warm lime-cream heart glint
        [
            "................",
            "................",
            "................",
            "................",
            ".....nnnn.......",
            "..iinjlljn......",
            ".iiijlCljnS.....",
            "..jjnjlln.Sm....",
            ".....nnnn..S....",
            "...........m....",
            "................",
            "................",
        ],
    ]
    for idx, grid in enumerate(frames):
        paint_grid(strip, idx * 16, 2, grid)
    return strip


def make_super_lantern_sun() -> Image.Image:
    """4 frames x 24x24: Blazing Sun Bomb (thrown/orbiting reborn lantern)."""
    strip = Image.new("RGBA", (96, 24), (0, 0, 0, 0))
    for f in range(4):
        ox = f * 24
        cx, cy = 12, 12
        ang0 = f * (math.pi / 4.0)
        # Outer solar corona rays & dithered plasma halo
        for y in range(24):
            for x in range(24):
                dx = x - cx + 0.5
                dy = y - cy + 0.5
                d = math.hypot(dx, dy)
                a = math.atan2(dy, dx)
                ray = math.cos(4.0 * (a - ang0))
                if d <= 2.6:
                    put(strip, ox + x, y, "cream")
                elif d <= 4.3:
                    col = "cream" if (x + y + f) % 3 == 0 else "lime"
                    put(strip, ox + x, y, col)
                elif d <= 6.2:
                    col = "gold" if ray > -0.1 else "lime"
                    put(strip, ox + x, y, col)
                elif d <= 7.8:
                    col = "apricot" if ray > 0.0 else "jade"
                    put(strip, ox + x, y, col)
                elif d <= 9.2 and ray > 0.35:
                    put(strip, ox + x, y, "gold" if ray > 0.65 else "lime")
                elif d <= 10.6 and ray > 0.78:
                    put(strip, ox + x, y, "cream" if f % 2 == 0 else "gold")
        # Dark brass cage struts over the blazing core so it STILL reads as the Lantern!
        cage = [
            "....gggg....",
            "...naaaan...",
            "..n......n..",
            "..g......g..",
            "..g......g..",
            "..a......a..",
            "...nddddn...",
            "....naan....",
        ]
        paint_grid(strip, ox + 6, 8, cage)
        # Clean blazing 2x2 cream heart with lime rim
        for dy in (11, 12):
            for dx in (11, 12):
                put(strip, ox + dx, dy, "cream")
        put(strip, ox + 10, 11, "lime")
        put(strip, ox + 13, 12, "lime")
        # 2 orbiting lime/cream starlets
        for si in range(2):
            sa = ang0 * 2.0 + si * math.pi + 0.4
            sx = int(round(cx + math.cos(sa) * 9.5))
            sy = int(round(cy + math.sin(sa) * 9.5))
            put(strip, ox + sx, sy, "cream" if si == 0 else "lime")
    return strip


def make_pip_fusion() -> Image.Image:
    """6 frames x 16x16: Expressive cinematic Pip (hover up, hover down, look, resolve, dive, flare)."""
    strip = Image.new("RGBA", (96, 16), (0, 0, 0, 0))
    frames = [
        # 0: Hover wings up (attached wings, clean eyes inside face)
        [
            "................",
            "................",
            "..vvv......vvv..",
            ".viilv....vliiv.",
            ".vlllvvvvvvlllv.",
            "..vvvjlllljvvv..",
            "...vjlCClCljv...",
            "...vjlvClvljv...",
            "...vjlClClClv...",
            "...vjllCClljv...",
            "....vjlllljv....",
            ".....vvggvv.....",
            "......vlv.......",
            ".......v........",
            "................",
            "................",
        ],
        # 1: Hover wings down
        [
            "................",
            "................",
            "................",
            ".....vvvvvv.....",
            "....vjlllljv....",
            "..vvjlCClCljvv..",
            ".viljlvClvljliv.",
            ".vlljlClClClvllv",
            "..vvjllCClljvv..",
            "....vjlllljv....",
            ".....vvggvv.....",
            "......vlv.......",
            ".......v........",
            "................",
            "................",
            "................",
        ],
        # 2: Look at Wick (leaning slightly right, warm eyes, bright cream heart)
        [
            "................",
            "................",
            "...vvv....vvv...",
            "..viilv..vliiv..",
            "..vlllvvvvlllv..",
            "...vvjlllljvv...",
            "....vjlCClClv...",
            "....vjlvClvlv...",
            "....vjllCCllv...",
            "....vjglCCglv...",
            ".....vjllglv....",
            "......vvCvv.....",
            ".......vlv......",
            "................",
            "................",
            "................",
        ],
        # 3: Resolve / windup (wings flared wide, lime-cream glow aura)
        [
            ".......C........",
            ".vvv........vvv.",
            "viilv..vv..vliiv",
            "vlllv.vllv.vlllv",
            ".vvvvvjCCjvvvvv.",
            "...vjlCCCCljv...",
            "...vjCvCCvClv...",
            "...vjCCCCCCjv...",
            "...vjlCCCCljv...",
            "....vjlllljv....",
            "..l..vvCvv..g...",
            "......vlv.......",
            ".......C........",
            "................",
            "................",
            "................",
        ],
        # 4: Dive streak (horizontal aerodynamic comet toward right)
        [
            "................",
            "................",
            "................",
            ".....vvvv.......",
            "....vliilv......",
            "..vvvllllvvvv...",
            ".jlllClllCCClv..",
            "lCllCCCCCCCClCv.",
            ".jlllClllCCClv..",
            "..vvvllllvvvv...",
            "....vliilv......",
            ".....vvvv.......",
            "................",
            "................",
            "................",
            "................",
        ],
        # 5: Dive flare (blazing starlet entering the lantern)
        [
            ".......C........",
            ".......l........",
            "......vlv.......",
            "...l..vCv..g....",
            "....vvjljvv.....",
            "...vjlCCCljv....",
            "..vlCCCCCCCgv...",
            "ClvCCCCCCCCCGvC.".lower().replace("g", "g"),
            "..vlCCCCCCCgv...",
            "...vjlCCCljv....",
            "....vvjljvv.....",
            "...g..vCv..l....",
            "......vlv.......",
            ".......l........",
            ".......C........",
            "................",
        ],
    ]
    # Fix frame 5 row 7 cleanly
    frames[5][7] = "ClvCCCCCCCCgvC.."
    for idx, grid in enumerate(frames):
        paint_grid(strip, idx * 16, 0, grid)
    return strip


def make_bolt_super() -> Image.Image:
    """4 frames x 12x12: center gold-lime spear, diagonal lime bolt, homing comet, light pickup orb."""
    strip = Image.new("RGBA", (48, 12), (0, 0, 0, 0))
    frames = [
        # 0: Center Gold-Lime Solar Spear (pointing right)
        [
            "............",
            "............",
            "....nn......",
            "...nllnn....",
            "..naggCgn...",
            ".ngCCCCgCn..",
            ".ngCCCCgCn..",
            "..naggCgn...",
            "...nllnn....",
            "....nn......",
            "............",
            "............",
        ],
        # 1: Diagonal Pip-Lime Plasma Bolt (pointing right)
        [
            "............",
            "............",
            ".....nn.....",
            "...nnlln....",
            "..njlCCln...",
            ".njlCCCCgn..",
            ".njlCCCCgn..",
            "..njlCCln...",
            "...nnlln....",
            ".....nn.....",
            "............",
            "............",
        ],
        # 2: Homing Pip-Comet head (winged starlet pointing right)
        [
            "............",
            "...nn.......",
            "..nlin......",
            "...nllnn....",
            "..njlCCln...",
            ".nlCCCCCCn..",
            ".nlCCCCCCn..",
            "..njlCCln...",
            "...nllnn....",
            "..nlin......",
            "...nn.......",
            "............",
        ],
        # 3: Swallowed-Light Pickup Orb (glowing gold-lime pearl)
        [
            ".....C......",
            ".....g......",
            "....ngn.....",
            "...nlgCn....",
            "..nlCCCgn...",
            "CgngCCCgnCg.",
            "..ngCCCln...",
            "...nCgln....",
            "....ngn.....",
            ".....g......",
            ".....C......",
            "............",
        ],
    ]
    for idx, grid in enumerate(frames):
        paint_grid(strip, idx * 12, 0, grid)
    return strip


def make_burst_star() -> Image.Image:
    """4 frames x 24x24: Crisp pixel starburst explosion (cream-gold-lime)."""
    strip = Image.new("RGBA", (96, 24), (0, 0, 0, 0))
    cx, cy = 12, 12
    for f in range(4):
        ox = f * 24
        for y in range(24):
            for x in range(24):
                dx = x - cx + 0.5
                dy = y - cy + 0.5
                d = math.hypot(dx, dy)
                a = math.atan2(dy, dx)
                spike8 = abs(math.cos(4.0 * a))
                spike4 = abs(math.cos(2.0 * a))
                if f == 0:
                    # Frame 0: bold white-hot 8-point star
                    reach = 5.2 + 5.8 * (spike4 ** 2) + 2.0 * (spike8 ** 3)
                    if d <= 3.6:
                        put(strip, ox + x, y, "cream")
                    elif d <= reach * 0.72:
                        put(strip, ox + x, y, "cream" if spike4 > 0.7 else "gold")
                    elif d <= reach:
                        put(strip, ox + x, y, "lime" if spike8 > 0.65 else "apricot")
                elif f == 1:
                    # Frame 1: expanding hollow ring + sharp lime/gold spikes
                    reach = 7.0 + 4.5 * (spike4 ** 3)
                    if 4.2 <= d <= 6.2:
                        put(strip, ox + x, y, "cream" if (x + y) % 2 == 0 else "gold")
                    elif 6.2 < d <= reach and spike4 > 0.55:
                        put(strip, ox + x, y, "lime")
                    elif 3.0 <= d < 4.2 and (x + y) % 2 == 0:
                        put(strip, ox + x, y, "lime")
                elif f == 2:
                    # Frame 2: wider breaking shock ring
                    if 6.8 <= d <= 9.2 and (x + y) % 2 == 0:
                        put(strip, ox + x, y, "gold" if spike4 > 0.5 else "lime")
                    elif 9.2 < d <= 11.2 and spike8 > 0.85:
                        put(strip, ox + x, y, "jade")
                else:
                    # Frame 3: outer fading sparks
                    if 8.8 <= d <= 11.4 and spike8 > 0.88 and (x + y) % 2 == 0:
                        put(strip, ox + x, y, "lime" if spike4 > 0.6 else "apricot")
    return strip


def make_fire_ember() -> Image.Image:
    """4 frames x 12x12: Looping lime-gold-apricot fire-trail flame patch."""
    strip = Image.new("RGBA", (48, 12), (0, 0, 0, 0))
    frames = [
        [
            ".....l......",
            "....lCl.....",
            "....gCg.....",
            "...agCga....",
            "...agCga....",
            "..cagggac...",
            "..caCggac...",
            "..ccaaacc...",
            "...ncccn....",
            "....nnn.....",
            "............",
            "............",
        ],
        [
            "......l.....",
            ".....lCl....",
            "....lgCg....",
            "....agCga...",
            "...agCgga...",
            "..cagggac...",
            "..cagCgac...",
            "..ccaaacc...",
            "...ncccn....",
            "....nnn.....",
            "............",
            "............",
        ],
        [
            "....l.......",
            "...lCl......",
            "....gCgl....",
            "...agCga....",
            "...aggCga...",
            "..cagggac...",
            "..cagCgac...",
            "..ccaaacc...",
            "...ncccn....",
            "....nnn.....",
            "............",
            "............",
        ],
        [
            ".....C......",
            "....lgl.....",
            "...lgCgl....",
            "...agCga....",
            "..cagCgac...",
            "..caCCCac...",
            "..cagggac...",
            "..ccaaacc...",
            "...ncccn....",
            "....nnn.....",
            "............",
            "............",
        ],
    ]
    for idx, grid in enumerate(frames):
        paint_grid(strip, idx * 12, 0, grid)
    return strip


def verify_palette(img: Image.Image, name: str) -> None:
    allowed = set(PAL.values())
    bad = 0
    for px in img.getdata():
        if px not in allowed:
            bad += 1
    if bad > 0:
        raise ValueError(f"{name}: {bad} off-palette pixels!")


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    sheets = {
        "super_lantern_hand.png": make_super_lantern_hand(),
        "super_lantern_sun.png": make_super_lantern_sun(),
        "pip_fusion.png": make_pip_fusion(),
        "pip_hurt.png": make_pip_hurt(),
        "bolt_super.png": make_bolt_super(),
        "burst_star.png": make_burst_star(),
        "fire_ember.png": make_fire_ember(),
    }
    for name, img in sheets.items():
        verify_palette(img, name)
        path = os.path.join(OUT_DIR, name)
        img.save(path)
        print(f"wrote {path} ({img.size[0]}x{img.size[1]}) OK")

    # Write a 4x preview sheet to /tmp/fusion_art_preview.png for visual review
    pad = 8
    w_max = max(im.size[0] for im in sheets.values())
    h_sum = sum(im.size[1] + pad for im in sheets.values()) + pad
    sheet = Image.new("RGBA", (w_max + pad * 2, h_sum), PAL["void"])
    y = pad
    for name, img in sheets.items():
        sheet.alpha_composite(img, (pad, y))
        y += img.size[1] + pad
    big = sheet.resize((sheet.size[0] * 4, sheet.size[1] * 4), Image.NEAREST)
    prev_path = "/tmp/fusion_art_preview.png"
    big.save(prev_path)
    print(f"preview: {prev_path} ({big.size[0]}x{big.size[1]})")


if __name__ == "__main__":
    main()
