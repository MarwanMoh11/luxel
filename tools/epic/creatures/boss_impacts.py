#!/usr/bin/env python3
"""Hit-impact animations drawn in frames, one per boss material, played at the contact point by LxHitReact.

Row 0: the impact (6 frames, drawn bursting toward +x = outward from the body; the game flips it to the struck side).
Row 1: loose bits (8x8 cells) the game throws as tumbling chips (two tumble frames per bit).
  clockwork_valet_impact (night look, D4C N4): a short cold flash, three motes of his stolen light knocked out and
  dimming, one dark cog chip. Bits: a dark cog tooth and a dark coil.
  (keeper_frame: the Curfew Keeper's bronze ring-wave, replaced the same day by its swallow; not exported.)
Run: cd tools/epic/creatures && uv run --no-project --with pillow python boss_impacts.py
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_BOSSES, PAL, PixelBuf, assert_palette_clean, hash01  # noqa: E402

ART_ENEMIES = ART_BOSSES.parent / "enemies"
FW, FH, NF = 40, 40, 6
BIT = 8
MS = [33.0, 40.0, 45.0, 50.0, 60.0, 50.0]


def _arc(b: PixelBuf, cx: float, cy: float, r: float, col: str, a0: float, a1: float, gaps: int = 0) -> None:
    n = max(12, int(r * 7))
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        if gaps and int((a - a0) / (math.tau / (gaps * 2))) % 2 == 1:
            continue
        b.set(cx + math.cos(a) * r, cy + math.sin(a) * r, col, protect=True)


def _blob(b: PixelBuf, cx: float, cy: float, r: float, cols: tuple[str, str, str], holes: int = 0) -> None:
    # a puff: a dark underside, a mid body, a lit top; `holes` breaks it up as it thins
    for y in range(int(cy - r) - 1, int(cy + r) + 2):
        for x in range(int(cx - r) - 1, int(cx + r) + 2):
            dd = math.hypot(x - cx, (y - cy) * 1.15)
            if dd > r:
                continue
            if holes and hash01(x, y, 17) < holes * 0.16 + (dd / r) * holes * 0.12:
                continue
            col = cols[2] if (y - cy) < -r * 0.35 else (cols[0] if (y - cy) > r * 0.4 else cols[1])
            b.set(x, y, col)


def _gear(b: PixelBuf, gx: float, gy: float, r: float, rot: float = 0.0) -> None:
    # a dark cog chip (night look: his works are black brass), its lit teeth mauve
    b.circle(gx, gy, r + 0.4, "dusk", protect=True)
    for k in range(6):
        a = rot + k * math.pi / 3
        b.set(gx + math.cos(a) * (r + 0.9), gy + math.sin(a) * (r + 0.9), "mauve", protect=True)
    b.set(gx, gy, "night", protect=True)


def _coil(b: PixelBuf, x: float, y: float, dx: float, dy: float, n: int = 2) -> None:
    ln = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / ln, dx / ln
    pts = [(x + dx * k / (2 * n), y + dy * k / (2 * n)) for k in range(2 * n + 1)]
    for k in range(len(pts) - 1):
        o0 = 1.2 * (1 if k % 2 else -1)
        b.line(pts[k][0] + nx * o0, pts[k][1] + ny * o0, pts[k + 1][0] - nx * o0, pts[k + 1][1] - ny * o0,
               "mauve" if k % 2 else "dusk", protect=True)


def _rays(b: PixelBuf, cx: float, cy: float, r0: float, r1: float, angs: list[float], cols: tuple[str, str]) -> None:
    for i, a in enumerate(angs):
        b.line(cx + math.cos(a) * r0, cy + math.sin(a) * r0, cx + math.cos(a) * r1, cy + math.sin(a) * r1,
               cols[i % 2], protect=True)


def valet_frame(fi: int) -> PixelBuf:
    """Night look (D4C N4): a short cold flash on the struck tray or coat, and the blow knocks a few motes of the light
    he stole out of him: they fly off and dim (gold -> apricot -> coral -> wine). One dark cog chip. No steam, no oil."""
    b = PixelBuf(FW, FH)
    cx, cy = 12.0, 20.0
    motes = [math.radians(a) for a in (-50, -8, 30)]
    fade = ("gold", "gold", "apricot", "coral", "wine", "wine")
    if fi == 0:
        b.star4(cx, cy, 2, "cream", "ice")
    elif fi == 1:
        _arc(b, cx, cy, 5.0, "ice", -1.2, 1.2, gaps=2)
    for k, a in enumerate(motes):
        if fi == 0 or (fi == 5 and k != 1):
            continue
        r = 3.0 + fi * (3.2 + k * 0.6)
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r + 0.35 * fi * fi
        b.set(x, y, fade[fi], protect=True)
        if fi <= 2:
            b.set(x - math.cos(a), y - math.sin(a), "apricot" if fi == 1 else "coral", protect=True)
    if 1 <= fi <= 4:
        _gear(b, cx + 5.0 + fi * 3.5, cy - 6.0 + fi * fi * 0.6, 1.2, fi * 0.6)
    return b


def keeper_frame(fi: int) -> PixelBuf:
    b = PixelBuf(FW, FH)
    cx, cy = 20.0, 20.0
    if fi == 0:
        _arc(b, cx, cy, 4.0, "void", 0, math.tau)
        _arc(b, cx, cy, 3.0, "coral", 0, math.tau)
        b.rect(cx - 1, cy - 1, 3, 3, "apricot", protect=True)
        b.set(cx, cy, "gold", protect=True)
    elif fi == 1:
        _arc(b, cx, cy, 9.0, "void", 0, math.tau)
        _arc(b, cx, cy, 8.0, "apricot", 0, math.tau)
        _arc(b, cx, cy, 7.0, "coral", 0, math.tau)
        _arc(b, cx, cy, 6.0, "wine", 0, math.tau)
        _arc(b, cx, cy, 3.0, "apricot", 0, math.tau, gaps=4)
        _blob(b, cx + 3.0, cy - 4.0, 3.0, ("dusk", "mauve", "stone"))
        for ox, oy in ((5, -6), (8, -2), (2, -8)):
            b.set(cx + ox, cy + oy, "coral", protect=True)
    elif fi == 2:
        _arc(b, cx, cy, 13.0, "night", 0, math.tau, gaps=8)
        _arc(b, cx, cy, 12.0, "apricot", 0, math.tau, gaps=8)
        _arc(b, cx, cy, 11.0, "coral", 0, math.tau, gaps=8)
        _arc(b, cx, cy, 10.0, "wine", 0, math.tau, gaps=8)
        _arc(b, cx, cy, 6.0, "coral", 0, math.tau, gaps=6)
        _blob(b, cx + 3.0, cy - 7.0, 4.4, ("mauve", "stone", "stone"))
        for ox, oy, c in ((7, -10, "apricot"), (10, -5, "coral"), (3, -12, "coral"), (-4, -9, "wine")):
            b.set(cx + ox, cy + oy, c, protect=True)
    elif fi == 3:
        _arc(b, cx, cy, 16.0, "coral", 0, math.tau, gaps=6)
        _arc(b, cx, cy, 15.0, "wine", 0, math.tau, gaps=6)
        _blob(b, cx + 4.0, cy - 9.0, 5.0, ("dusk", "mauve", "stone"), holes=1)
        for ox, oy, c in ((8, -14, "gold"), (11, -9, "coral"), (2, -16, "apricot")):
            b.set(cx + ox, cy + oy, c, protect=True)
    elif fi == 4:
        _arc(b, cx, cy, 18.0, "wine", 0, math.tau, gaps=5)
        _blob(b, cx + 4.0, cy - 12.0, 5.2, ("dusk", "mauve", "mauve"), holes=2)
        b.set(cx + 9.0, cy - 17.0, "coral", protect=True)
        b.set(cx + 1.0, cy - 19.0, "wine", protect=True)
    else:
        _blob(b, cx + 5.0, cy - 14.0, 5.0, ("dusk", "dusk", "mauve"), holes=3)
        b.set(cx + 9.0, cy - 19.0, "wine", protect=True)
    return b


def valet_bits() -> list[PixelBuf]:
    out = []
    for k in range(2):  # a cog tooth, tumbling
        b = PixelBuf(BIT, BIT)
        _gear(b, 3.5, 3.5, 1.6, k * math.pi / 6)
        out.append(b)
    for k in range(2):  # the sprung coil, tumbling
        b = PixelBuf(BIT, BIT)
        _coil(b, 1.0, 4.0 + (k * 2 - 1), 6.0, -2.0 * (k * 2 - 1))
        out.append(b)
    return out


def keeper_bits() -> list[PixelBuf]:
    out = []
    for k in range(2):  # a fleck of soot-black bronze
        b = PixelBuf(BIT, BIT)
        b.rect(2, 2, 3 + k, 3, "night", protect=True)
        b.set(3 + k, 2, "coral", protect=True)
        b.set(2, 4, "dusk", protect=True)
        out.append(b)
    return out


def export(name: str, out_dir: Path, frame_fn, bits: list[PixelBuf], anchor: tuple[int, int]) -> None:
    sheet = Image.new("RGBA", (FW * NF, FH + BIT), (0, 0, 0, 0))
    for fi in range(NF):
        sheet.alpha_composite(frame_fn(fi).to_image(), (fi * FW, 0))
    for k, bb in enumerate(bits):
        sheet.alpha_composite(bb.to_image(), (k * BIT, FH))
    assert_palette_clean(sheet, name)
    sheet.save(out_dir / f"{name}.png")
    meta = {"id": name, "sheet": f"{name}.png", "palette": PAL, "frame": [FW, FH], "frames": NF, "ms": MS,
            "anchor": list(anchor), "faces": "+x (outward from the struck body)",
            "bits": {"cell": BIT, "row_y": FH, "count": len(bits), "tumble_frames": 2}}
    (out_dir / f"{name}.json").write_text(json.dumps(meta, indent=1) + "\n")
    print(f"[impact] {name}: {sheet.size[0]}x{sheet.size[1]}")


if __name__ == "__main__":
    export("clockwork_valet_impact", ART_BOSSES, valet_frame, valet_bits(), (12, 20))
    # The Curfew Keeper no longer takes an impact: it swallows the light (luxel/enemies/curfew_keeper/keeper_swallow.gd).
    # keeper_frame / keeper_bits stay as the bronze ring-wave Marwan replaced (2026-12-03), unexported.
