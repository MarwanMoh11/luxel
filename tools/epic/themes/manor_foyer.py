"""The Grand Foyer's ground (room 1:manor_r1, theme `manor`): called from ManorPainter's manor_r1 branches.

Everything comes from the room's tiles, so the floors follow the map:
- the great hall (rows 6-16): the long east-west oak boards of the Hall of Eyes' atrium (manor_r7 looks down onto this
  floor), calm, no dither, so the candles' pools and the portraits' eyes read on it;
- the entrance hall (below row 17): large marble lozenges laid on the diagonal, a lit edge on a few;
- the gallery landing (rows 1-3): the same boards a shade lighter (the upper storey);
- the velvet runners (`,`): from the front door up the hall to the grand stair and across it from wing to wing, and on
  the landing to both doors; a gilt lozenge every 32 px on the centre line so the eye follows them;
- the rug under the chandelier (`D`): a wine field with a night edge, a gold line and a bell rosette in the middle;
- the gallery's balustrade (`R`), seen from the hall: the landing's boards, a moulded rail cap, turned balusters;
- the grand stair (`S`): oak treads with a lit nosing and a dark riser, the runner carried up.
No decals: every mark is architecture or the carpet the house lays to its doors.
"""
from __future__ import annotations

from typing import Any

import numpy as np

from .kit import IX, chamfer_dist, hash01_grid

HALL_Y0 = 96            # the great hall starts at row 6
ENTRY_Y0 = 272          # the entrance hall's wall line (row 17)
LANDING_Y1 = 64         # the landing ends at row 4 (the balustrade)
RUNNER_X = (240, 272)   # the main runner's columns (cols 15-16), carried up the stair


def floor(painter: Any, ctx: dict[str, Any]) -> np.ndarray:
    xs, ys = ctx["xs"], ctx["ys"]
    seed = painter.spec.seed
    boards = painter._gallery_boards(ctx)
    out = boards.copy()
    # the landing: the same boards, lifted a shade (plum -> mauve on the lit board edges, dusk seams kept)
    landing = ys < LANDING_Y1
    lifted = np.where(boards == IX["dusk"], IX["dusk"], np.where(boards == IX["night"], IX["night"], IX["plum"]))
    lifted = np.where((ys % 5 == 1) & (hash01_grid(xs // 24, ys // 5, seed + 1013) > 0.55), IX["mauve"], lifted)
    out = np.where(landing, lifted, out)
    # the entrance hall: marble lozenges on the diagonal (24 px), plum with dusk joints, a lit upper edge on some
    entry = ys >= ENTRY_Y0
    u = (xs + ys) // 24
    v = (xs - ys + 4096) // 24
    du = (xs + ys) % 24
    dv = (xs - ys + 4096) % 24
    t = hash01_grid(u, v, seed + 1021)
    mar = np.where(t < 0.5, IX["plum"], IX["dusk"])
    mar = np.where((t >= 0.5) & (t < 0.62), IX["plum"], mar)
    mar = np.where(((du == 1) | (dv == 1)) & (t > 0.7), IX["mauve"], mar)
    mar = np.where((du == 0) | (dv == 0), IX["night"], mar)
    out = np.where(entry, mar, out)
    # the hall's top row lies in the gallery's shadow: a soft dusk band under its front face
    shade = (ys >= HALL_Y0) & (ys < HALL_Y0 + 4) & ((xs + ys) % 2 == 0)
    out = np.where(shade, IX["dusk"], out)
    out = np.where((ys >= HALL_Y0) & (ys < HALL_Y0 + 2), IX["night"], out)
    return out


def runner(painter: Any, ctx: dict[str, Any], mask: np.ndarray) -> np.ndarray:
    """A velvet runner: night edge, gold trim a pixel in, a plum band, a wine centre, a gilt lozenge every 32 px."""
    xs, ys = ctx["xs"], ctx["ys"]
    dist_in = chamfer_dist(mask)
    out = np.full(mask.shape, IX["wine"], dtype=np.uint8)
    out = np.where(dist_in < 4.0, IX["plum"], out)
    out = np.where(dist_in < 3.0, IX["gold"], out)
    out = np.where(dist_in < 2.0, IX["plum"], out)
    out = np.where(dist_in < 1.0, IX["night"], out)
    # lozenges on the centre lines: the north-south runner (x 256) and the east-west one (y 240)
    ns = (xs >= RUNNER_X[0]) & (xs < RUNNER_X[1])
    loz_ns = np.abs(xs - 255.5) + np.abs(((ys + 16) % 32) - 16)
    ew = (ys >= 224) & (ys < 256)
    loz_ew = np.abs(ys - 239.5) + np.abs((xs % 32) - 16)
    land = ys < LANDING_Y1
    loz_ld = np.abs(ys - 47.5) + np.abs((xs % 32) - 16)
    for (sel, loz) in ((ns & ~land, loz_ns), (ew & ~ns, loz_ew), (land & (ys >= 32), loz_ld)):
        out = np.where(sel & (loz <= 2.5) & (dist_in > 5.0), IX["rose"], out)
        out = np.where(sel & (loz <= 1.0) & (dist_in > 5.0), IX["gold"], out)
    # the front door's mat: the last two tiles before the threshold, darker and coarse
    mat = (ys >= 352) & ns
    out = np.where(mat & (dist_in >= 2.0), np.where((xs + ys) % 3 == 0, IX["night"], IX["dusk"]), out)
    return out


def special(painter: Any, buf: np.ndarray, ctx: dict[str, Any]) -> None:
    xs, ys, lx, ly = ctx["xs"], ctx["ys"], ctx["lx"], ctx["ly"]
    if np.any(ctx["m_carpet"]):
        # the rug under the chandelier: night edge, gold line, a plum border band, a wine field, a bell rosette
        m = ctx["m_carpet"]
        d = chamfer_dist(m)
        out = np.full(buf.shape, IX["wine"], dtype=np.uint8)
        out = np.where(d < 7.0, IX["plum"], out)
        out = np.where((d < 7.0) & (d >= 3.0) & (((xs + ys) % 8) == 0), IX["rose"], out)
        out = np.where(d < 3.0, IX["gold"], out)
        out = np.where(d < 2.0, IX["plum"], out)
        out = np.where(d < 1.0, IX["night"], out)
        ys_m = ys[m]
        xs_m = xs[m]
        cx = (float(xs_m.min()) + float(xs_m.max()) + 1.0) * 0.5
        cy = (float(ys_m.min()) + float(ys_m.max()) + 1.0) * 0.5
        rr = np.sqrt((xs - cx + 0.5) ** 2 + ((ys - cy + 0.5) * 1.35) ** 2)
        out = np.where((rr < 19.0) & (d >= 8.0), IX["plum"], out)
        out = np.where((rr < 17.0) & (d >= 8.0), IX["wine"], out)
        out = np.where((np.abs(rr - 13.0) < 0.7) & (d >= 8.0), IX["gold"], out)
        # the bell in the rosette (the Bellmaker's mark): a dome, a lip, a clapper dot
        bx, by = xs - cx + 0.5, ys - cy + 0.5
        bell = ((by > -7) & (by < 4) & (np.abs(bx) < 2.0 + (by + 7) * 0.45)) | ((by >= 4) & (by < 6) & (np.abs(bx) < 7.5))
        out = np.where(bell & (d >= 8.0), IX["apricot"], out)
        out = np.where(bell & (d >= 8.0) & (bx > 1.5), IX["coral"], out)
        out = np.where((np.abs(bx) < 1.0) & (by >= 6) & (by < 8) & (d >= 8.0), IX["gold"], out)
        buf[m] = out[m]
    if np.any(ctx["m_rail"]):
        # the gallery balustrade seen from the hall: the landing boards, a shadowed rail cap, turned balusters, plinth
        m = ctx["m_rail"]
        out = floor(painter, ctx)
        out = np.where(ly == 4, IX["dusk"], out)
        out = np.where(ly == 5, IX["stone"], out)
        out = np.where(ly == 6, IX["mauve"], out)
        out = np.where(ly == 7, IX["plum"], out)
        bal = (ly >= 8) & (ly <= 12)
        bx = (xs - 1) % 5
        out = np.where(bal & (bx == 0), IX["mauve"], out)
        out = np.where(bal & (bx == 1), IX["plum"], out)
        out = np.where(bal & (bx >= 2), IX["void"], out)
        out = np.where(bal & (bx == 0) & (ly == 10), IX["stone"], out)
        out = np.where(ly == 13, IX["mauve"], out)
        out = np.where(ly == 14, IX["plum"], out)
        out = np.where(ly == 15, IX["night"], out)
        buf[m] = out[m]
    if np.any(ctx["m_stairs"]):
        # the grand stair up to the gallery: oak treads (lit nosing, dark riser), the runner carried up the middle,
        # a moulded string on each side
        m = ctx["m_stairs"]
        st = ys % 6
        out = np.full(buf.shape, IX["plum"], dtype=np.uint8)
        out = np.where(st == 0, IX["mauve"], out)
        out = np.where(st >= 4, IX["dusk"], out)
        out = np.where(st == 5, IX["night"], out)
        run = (xs >= RUNNER_X[0]) & (xs < RUNNER_X[1])
        rout = np.where(st == 0, IX["rose"], np.where(st >= 4, IX["plum"], IX["wine"]))
        rout = np.where((xs == RUNNER_X[0]) | (xs == RUNNER_X[1] - 1), IX["gold"], rout)
        out = np.where(run, rout, out)
        xm = xs[m]
        x0, x1 = int(xm.min()), int(xm.max())
        out = np.where((xs <= x0 + 1) | (xs >= x1 - 1), IX["night"], out)
        out = np.where((xs == x0 + 2) | (xs == x1 - 2), IX["mauve"], out)
        buf[m] = out[m]
