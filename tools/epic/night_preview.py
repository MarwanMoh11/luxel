#!/usr/bin/env python3
"""Night look previews and the CLI for sheets with no generator (D4C N1; the rule itself is tools/epic/night_theme.py).

  uv run --no-project --with pillow python tools/epic/night_preview.py sheet warden owl     # stored day copy -> sheet
  uv run --no-project --with pillow python tools/epic/night_preview.py ba thornhog          # 3x / 1x before-after
  uv run --no-project --with pillow python tools/epic/night_preview.py preview thornhog     # frames on real floors
  uv run --no-project --with pillow python tools/epic/night_preview.py try thornhog         # day copy -> work/try
Day copies of every sheet (taken before the re-theme) are in docs/fullgame/compete/work/d4c_n1/day/.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from night_theme import (  # noqa: E402
    DAY, ENEMIES, ISLAND1, NAME, RGB, WORK, auto_cfg, cfg_for, luma, night_sheet, shared_cfg,
)

FLOORS = [  # (ground png, crop centre) picked on open floor of each demo room kind
    ("overworld_ground.png", None),
    ("manor_r1_ground.png", None),
    ("cliff_foundry_ground.png", None),
]

# --------------------------------------------------------------------------------------------------------------
# Previews: frames on crops of their real floors, lit (lantern pool) and dark (the demo night, darkness.gdshader)
def _pick_floor(img: Image.Image, w: int, h: int, green: bool = False) -> Image.Image:
    """The calmest opaque window of the ground (open floor, not walls)."""
    px = img.convert("RGB").load()
    best, best_xy = None, (0, 0)
    W, H = img.size
    for y0 in range(16, H - h - 16, 24):
        for x0 in range(16, W - w - 16, 24):
            cols: dict = {}
            edges = 0
            for y in range(y0, y0 + h, 4):
                for x in range(x0, x0 + w, 4):
                    c = px[x, y]
                    cols[c] = cols.get(c, 0) + 1
                    if px[x + 1, y] != c:
                        edges += 1
            lum = sum(luma(c) * n for c, n in cols.items()) / max(1, sum(cols.values()))
            if lum < 0.16 or lum > 0.55:
                continue
            top = max(cols, key=cols.get)
            if green and not (top[1] > top[2] and top[1] > top[0]):
                continue
            score = edges + len(cols) * 2
            if best is None or score < best:
                best, best_xy = score, (x0, y0)
    x0, y0 = best_xy
    return img.convert("RGBA").crop((x0, y0, x0 + w, y0 + h))


def night_view(img: Image.Image, strength: float = 0.82) -> Image.Image:
    """Approximates darkness.gdshader's demo night outside any light (dusk=0): src*cool + night, bright kept."""
    out = img.convert("RGBA").copy()
    p = out.load()
    cool = (0.36, 0.44, 0.64)
    night = RGB["night"]
    deep = RGB["deep"]
    for y in range(out.size[1]):
        for x in range(out.size[0]):
            r, g, b, a = p[x, y]
            if a == 0:
                continue
            lu = luma((r, g, b))
            bright = max(0.0, min(1.0, (lu - 0.58) / 0.26))
            bright = bright * bright * (3 - 2 * bright)
            fg = max(0.0, min(1.0, (lu - 0.065) / 0.05))
            amb = [max(c * k + n * 0.11 * fg, d * 0.32 * fg) for c, k, n, d in zip((r, g, b), cool, night, deep)]
            t = strength * (1.0 - bright * 0.38)
            p[x, y] = tuple(int(c + (m - c) * t) for c, m in zip((r, g, b), amb)) + (255,)
    return out


def sheet_frame(kind: str, anim: str, d: str, i: int, src: Path | None = None) -> Image.Image:
    j = json.loads((ENEMIES / f"{kind}.json").read_text())
    sheet = Image.open(src or (ENEMIES / j["sheet"])).convert("RGBA")
    a = j["animations"].get(anim) or next(iter(j["animations"].values()))
    dd = a["dirs"].get(d) or next(iter(a["dirs"].values()))
    rects = dd.get("rects")
    fw, fh = a.get("frame", j["frame"])
    if rects:
        x, y, w, h = rects[min(i, len(rects) - 1)]
    else:
        x, y, w, h = min(i, dd["frames"] - 1) * fw, dd["row"] * fh, fw, fh
    return sheet.crop((x, y, x + w, y + h))


def plate(kind: str, poses: list[tuple[str, str, int]], src: Path | None = None, scale: int = 3) -> Image.Image:
    """One row per floor x (lit, dark): every pose on the floor crop."""
    j = json.loads((ENEMIES / f"{kind}.json").read_text())
    fw, fh = j["frame"]
    cells = []
    floors = [_pick_floor(Image.open(ISLAND1 / f), max(fw, 48), fh, f.startswith("overworld")).crop((0, 0, fw, fh)) for f, _ in FLOORS]
    for fl in floors:
        for dark in (False, True):
            row = []
            for anim, d, i in poses:
                fr = sheet_frame(kind, anim, d, i, src)
                c = fl.copy()
                c.alpha_composite(fr)
                row.append(night_view(c) if dark else c)
            cells.append(row)
    W = fw * len(poses) + (len(poses) - 1)
    H = fh * len(cells) + (len(cells) - 1)
    out = Image.new("RGBA", (W, H), RGB["void"] + (255,))
    for r, row in enumerate(cells):
        for c, im in enumerate(row):
            out.alpha_composite(im, (c * (fw + 1), r * (fh + 1)))
    return out.resize((W * scale, H * scale), Image.NEAREST)


def default_poses(kind: str) -> list[tuple[str, str, int]]:
    j = json.loads((ENEMIES / f"{kind}.json").read_text())
    anims = list(j["animations"].keys())
    poses = [("routine", "side", 0), ("routine", "front", 2), ("routine", "back", 1)]
    for a in ("tell", "commit", "stagger"):
        if a in anims:
            n = j["animations"][a]["dirs"]["side"]["frames"] if "side" in j["animations"][a]["dirs"] else 1
            poses.append((a, "side", n // 2))
    extra = [a for a in anims if a not in ("routine", "tell", "commit", "recover", "stagger")]
    for a in extra[:3]:
        poses.append((a, "side", 0))
    return poses


def before_after(kind: str, before: Path, poses: list[tuple[str, str, int]] | None = None) -> Image.Image:
    poses = poses or default_poses(kind)
    a = plate(kind, poses, before)
    b = plate(kind, poses)
    out = Image.new("RGBA", (a.width + b.width + 12, max(a.height, b.height)), RGB["void"] + (255,))
    out.alpha_composite(a, (0, 0))
    out.alpha_composite(b, (a.width + 12, 0))
    return out


def main(argv: list[str]) -> None:
    cmd = argv[0] if argv else "preview"
    WORK.mkdir(parents=True, exist_ok=True)
    if cmd == "preview":
        out_dir = WORK / "look"
        out_dir.mkdir(parents=True, exist_ok=True)
        for k in argv[1:]:
            plate(k, default_poses(k)).save(out_dir / f"{k}.png")
            print("wrote", out_dir / f"{k}.png")
    elif cmd == "try":   # night_theme.py try <kind>: day copy -> WORK/try/<kind>.png + a before/after plate
        for k in argv[1:]:
            dst = WORK / "try" / f"{k}.png"
            night_sheet(k, DAY / f"{k}.png", dst)
            a = plate(k, default_poses(k), DAY / f"{k}.png")
            b = plate(k, default_poses(k), dst)
            o = Image.new("RGBA", (a.width, a.height + b.height + 9), RGB["void"] + (255,))
            o.alpha_composite(a, (0, 0))
            o.alpha_composite(b, (0, a.height + 9))
            o.save(WORK / "try" / f"{k}_ba.png")
            print("wrote", WORK / "try" / f"{k}_ba.png")
    elif cmd == "ba":   # night_theme.py ba <kind>: day copy vs the sheet now -> WORK/<kind>_ba.png (3x) and _1x
        for k in argv[1:]:
            poses = default_poses(k)
            for sc, tag in ((3, ""), (1, "_1x")):
                a = plate(k, poses, DAY / f"{k}.png", scale=sc)
                b = plate(k, poses, scale=sc)
                gap = 4 * sc
                o = Image.new("RGBA", (a.width + b.width + gap, a.height), RGB["void"] + (255,))
                o.alpha_composite(a, (0, 0))
                o.alpha_composite(b, (a.width + gap, 0))
                o.save(WORK / f"{k}_ba{tag}.png")
            print("wrote", WORK / f"{k}_ba.png")
    elif cmd == "sheet":  # night_theme.py sheet <kind>: the stored day sheet -> luxel/art/enemies/<kind>.png
        for k in argv[1:]:
            night_sheet(k, DAY / f"{k}.png", ENEMIES / f"{k}.png")
            print("wrote", ENEMIES / f"{k}.png")
    else:
        raise SystemExit(f"unknown command {cmd}")



def zoom(kind: str, scale: int = 6, src: Path | None = None) -> Path:
    """The after frames on the lit lawn and the dark parquet, big, to inspect pixels."""
    poses = default_poses(kind)
    p = plate(kind, poses, src, scale=1)
    j = json.loads((ENEMIES / f"{kind}.json").read_text())
    fh = j["frame"][1]
    rows = [p.crop((0, 0, p.width, fh)), p.crop((0, 3 * (fh + 1), p.width, 4 * (fh + 1) - 1))]
    o = Image.new("RGBA", (p.width, fh * 2 + 1), RGB["void"] + (255,))
    o.alpha_composite(rows[0], (0, 0))
    o.alpha_composite(rows[1], (0, fh + 1))
    out = WORK / "zoom" / f"{kind}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    o.resize((o.width * scale, o.height * scale), Image.NEAREST).save(out)
    return out


# the shared rule's LUT per kind, picked once from how bright its day sheet was (auto_cfg; > 30% bright = strong,
# > 12% = mid, else soft)
def contact(kinds: list[str], src_dir: Path | None, out: Path, scale: int = 2, before: Path | None = None,
            cols: int = 8) -> None:
    """The roster: each kind side-on on the lit lawn and front-on on the night parquet (and its day self first
    when `before` is a day folder)."""
    lawn = Image.open(ISLAND1 / "overworld_ground.png")
    parq = Image.open(ISLAND1 / "manor_r1_ground.png")
    cells = []
    for k in kinds:
        j = json.loads((ENEMIES / f"{k}.json").read_text())
        fw, fh = j["frame"]
        src = (src_dir / f"{k}.png") if (src_dir and (src_dir / f"{k}.png").exists()) else None
        parts = []
        if before is not None:
            a0 = _pick_floor(lawn, max(fw, 48), fh, True).crop((0, 0, fw, fh))
            a0.alpha_composite(sheet_frame(k, "routine", "side", 0, before / f"{k}.png"))
            parts.append(a0)
        a = _pick_floor(lawn, max(fw, 48), fh, True).crop((0, 0, fw, fh))
        a.alpha_composite(sheet_frame(k, "routine", "side", 0, src))
        parts.append(a)
        b = _pick_floor(parq, fw, fh).crop((0, 0, fw, fh))
        b.alpha_composite(sheet_frame(k, "routine", "front", 0, src))
        parts.append(night_view(b))
        c = Image.new("RGBA", ((fw + 1) * len(parts), fh), RGB["void"] + (255,))
        for pi, im in enumerate(parts):
            c.alpha_composite(im, (pi * (fw + 1), 0))
        cells.append(c)
    cw = max(c.width for c in cells) + 3
    ch = max(c.height for c in cells) + 3
    rows = (len(cells) + cols - 1) // cols
    o = Image.new("RGBA", (cw * cols, ch * rows), RGB["void"] + (255,))
    for i, c in enumerate(cells):
        o.alpha_composite(c, ((i % cols) * cw, (i // cols) * ch))
    out.parent.mkdir(parents=True, exist_ok=True)
    o.resize((o.width * scale, o.height * scale), Image.NEAREST).save(out)


if __name__ == "__main__":
    main(sys.argv[1:])
