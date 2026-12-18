"""WIDE LOOK round 2, FINALE: hand-made 2x twins of every PNG the finale loads (docs/fullgame/hdlook/wide/round2/FINALE.md).

From the repo root:
  uv run --no-project --with pillow --with numpy --with scipy python tools/hd_art/wide_finale.py [part ...]
Parts (default all): cast props fusion ground sky. Nothing under luxel/art or luxel/finale is changed; twins go to
luxel/art_wide/<path under luxel/art> or luxel/art_wide/_luxel/<path under luxel/> (LxHdArt.twin_path).

- cast   the brood (brood_wisp, brood_husk, brood_maw) and the sky minions (sky_thornwing, sky_toll_jelly): CAST_FOES's
         faithful 2x (tools/hd_art/wide_cast_foes.py twin(): every JSON frame its own region, the outline redrawn one 2x
         px wide, inner dark lines thinned, 1x checker redone as a 2x checker, catch-lights in small enclosed lights).
- props  luxel/art/props/hollow.png: PROPS's redraw (tools/hd_art/wide_props.py build(): candidate C's 2x material
         finishes per prop, exact 2x alpha footprint, the extended palette).
- fusion luxel/finale/fusion/art/*.png (the super lantern, Pip's fusion and hurt strips, super bolts, bursts, embers):
         the faithful 2x on their frame grids.
- ground the five Hollow grounds: tools/hd_art/wide_finale_ground.py (the Hollow's own painter run at D=2).
- sky    luxel/finale/sky/art: the far island at night and dawn, the clouds, the stinger's sea and crown:
         tools/hd_art/wide_finale_sky.py (tools/finale/sky_art.py's drawings redrawn at D=2).
Rules (BRIEF2.md): never a scaler or an AI upscale as the output; exactly 2x; same alpha footprint for props and
grounds (creatures follow CAST_FOES: the outline drop trims the silhouette by a few percent, as approved there).
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True

import wide_cast_foes as F  # noqa: E402

PROOF = ROOT / "docs/fullgame/hdlook/wide/round2/finale"
CAST = ["enemies/brood_wisp", "enemies/brood_husk", "enemies/brood_maw", "enemies/sky_thornwing", "enemies/sky_toll_jelly"]
FUSION = {  # file: (frame w, frame h)  (luxel/finale/fusion/*_draw.gd draw_frame calls)
    "super_lantern_hand.png": (20, 16), "super_lantern_sun.png": (24, 24), "pip_fusion.png": (16, 16),
    "pip_hurt.png": (16, 16), "bolt_super.png": (12, 12), "burst_star.png": (24, 24), "fire_ember.png": (12, 12),
}


# ---------------------------------------------------------------- cast

def part_cast() -> None:
    for rel in CAST:
        out, s1, s2, n = F.twin(rel)
        _report(rel, s1, s2, n)
        _pair(ROOT / "luxel/art" / (rel + ".png"), Path(out), PROOF / ("cast_" + os.path.basename(rel) + ".png"))


# ---------------------------------------------------------------- props

def part_props() -> None:
    import wide_props as P
    P.PROOF = PROOF
    meta = json.loads((ROOT / "luxel/art/props/hollow.json").read_text())
    groups = {k: v["rects"] for k, v in meta["props"].items()}
    P.OUT.mkdir(parents=True, exist_ok=True)
    P.build(meta["sheet"], groups)   # writes luxel/art_wide/props/hollow.png and PROOF/hollow.png


# ---------------------------------------------------------------- fusion strips (faithful 2x on a frame grid)

def faithful_grid(src: Path, dst: Path, fw: int, fh: int) -> tuple:
    g = F.load_index(str(src))
    H, W = g.shape
    rects = [(x, y, fw, fh) for y in range(0, H, fh) for x in range(0, W, fw)]
    lab = F.labels_of(rects, W, H)
    lab2 = np.repeat(np.repeat(lab, 2, 0), 2, 1)
    dots2 = np.repeat(np.repeat(F.lone_dots(g, lab), 2, 0), 2, 1)
    o = F.epx(g, lab)
    o = F.redither(g, lab, o)
    o = F.thin(o, lab2, dots2)
    o = F.catchlights(g, lab, o)
    F.save_index(o, str(dst))
    return (W, H), o.shape[::-1], len(rects)


def part_fusion() -> None:
    for name, (fw, fh) in FUSION.items():
        src = ROOT / "luxel/finale/fusion/art" / name
        dst = ROOT / "luxel/art_wide/_luxel/finale/fusion/art" / name
        s1, s2, n = faithful_grid(src, dst, fw, fh)
        _report("finale/fusion/art/" + name, s1, s2, n)
    _strip_sheet([ROOT / "luxel/finale/fusion/art" / n for n in FUSION],
                 [ROOT / "luxel/art_wide/_luxel/finale/fusion/art" / n for n in FUSION], PROOF / "fusion_art.png")


# ---------------------------------------------------------------- proofs

def _report(rel, s1, s2, n) -> None:
    assert s2 == (s1[0] * 2, s1[1] * 2), rel
    print("%-36s %5dx%-5d -> %5dx%-5d frames %4d" % (rel, s1[0], s1[1], s2[0], s2[1], n))


def _pair(a_path: Path, b_path: Path, out: Path, k: int = 3, max_w: int = 1800) -> None:
    """today at k*2 | twin at k, the top of the sheet (its first rows)."""
    a, b = Image.open(a_path).convert("RGBA"), Image.open(b_path).convert("RGBA")
    h1 = min(a.height, max(64, max_w // (k * 4)))
    a, b = a.crop((0, 0, min(a.width, max_w // (k * 4)), h1)), b.crop((0, 0, min(b.width, 2 * max_w // (k * 4)), 2 * h1))
    page = Image.new("RGBA", (a.width * 2 * k * 2 + 16, a.height * 2 * k), (21, 19, 39, 255))
    page.alpha_composite(a.resize((a.width * 2 * k, a.height * 2 * k), Image.NEAREST), (0, 0))
    page.alpha_composite(b.resize((b.width * k, b.height * k), Image.NEAREST), (a.width * 2 * k + 16, 0))
    out.parent.mkdir(parents=True, exist_ok=True)
    page.save(out)


def _strip_sheet(srcs, dsts, out: Path, k: int = 4) -> None:
    rows = []
    for s, d in zip(srcs, dsts):
        a, b = Image.open(s).convert("RGBA"), Image.open(d).convert("RGBA")
        row = Image.new("RGBA", (a.width * 2 * k * 2 + 16, a.height * 2 * k + 8), (21, 19, 39, 255))
        row.alpha_composite(a.resize((a.width * 2 * k, a.height * 2 * k), Image.NEAREST), (0, 0))
        row.alpha_composite(b.resize((b.width * k, b.height * k), Image.NEAREST), (a.width * 2 * k + 16, 0))
        rows.append(row)
    page = Image.new("RGBA", (max(r.width for r in rows), sum(r.height for r in rows)), (21, 19, 39, 255))
    y = 0
    for r in rows:
        page.alpha_composite(r, (0, y))
        y += r.height
    out.parent.mkdir(parents=True, exist_ok=True)
    page.save(out)


def part_ground() -> None:
    import wide_finale_ground as G
    for rid in G.ROOMS:
        G.build(rid)


def part_sky() -> None:
    import wide_finale_sky as S
    S.main()


PARTS = {"cast": part_cast, "props": part_props, "fusion": part_fusion, "ground": part_ground, "sky": part_sky}

if __name__ == "__main__":
    PROOF.mkdir(parents=True, exist_ok=True)
    want = [a for a in sys.argv[1:] if not a.startswith("-")] or list(PARTS)
    for p in want:
        print("== " + p)
        PARTS[p]()
