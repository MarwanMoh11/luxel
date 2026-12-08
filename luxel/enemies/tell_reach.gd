class_name LxTellReach
extends RefCounted
## D10 TELLS2 (blind round 6, K #1 carried to every other circle warning; docs/fullgame/compete/work/D10_TELLS2.md): a
## ring or a wedge must read at its FULL reach from its first frame. Round 6 read the old look (D4L WARNSTYLE) the wrong
## way round: the grown inner disc and its two echoes drew the eye, a bullseye of four rose rings, and the edge where the
## hurt ends was the faintest of them. Now (Minishoot' game_A 00:50, POUNCE's Keeper slam reach):
##   - the reach: a SOLID 2 px outline (rose, cream once locked) over a dark row outside it, a wine row inside, from the
##     first frame to the strike; it is the strongest line in the shape;
##   - ONE bright edge (cream on rose, a dark row outside it) travels from the centre out to the reach as the tell runs
##     and meets it on the strike: the timing read, never a second outline;
##   - a fixed-radius slam (a ring, a wedge) is a faint flat wash over its whole reach; a travelling ground wave (wave)
##     paints only its band, and its max reach stays a solid outline until the band gets there.
## A summon's ring (mauve, not a blow) keeps the D4L look. The front's rows carry F_FRONT, so LxTellOverlay never reads
## them as the cream lock (RIMREAD lights the owner's edge cream only on the lock). Drawing only: no timer, hitbox or hit.
## `-- tells2=0` draws the D4L look (and turns off Wick's contact read, LxWickContact) for A/B captures.

const PAL: Dictionary = LxPalette.PAL
const F_FRONT: int = 8 ## a travelling front's rows: bright, but never the lock (LxTellOverlay._is_locked skips them)
const FILL_A0: float = 0.14 ## the whole reach's wash on the tell's first frame (D4L: 0.22, it drew the eye)
const FILL_A1: float = 0.19 ## at the end of the tell
const GROW_A: float = 0.08 ## behind the travelling edge (D4L: 0.22, the disc that read as the threat)
const LOCK_A: float = 0.26 ## the whole reach once locked
const FRONT_A: float = 0.70 ## the travelling edge's cream row (0.9 competed with the reach at 1x: agy, D10_TELLS2.md)
const FRONT_IN_A: float = 0.45 ## its rose row inside
const STRIKE_A: float = 0.40 ## the struck flash of a ring or a wedge (D4L 0.62: a pale disc over the contact, C #10)
const FRONT_END: float = 0.97 ## the edge has met the reach (the last moment holds still)
## The reach outline, outermost first: [inset px (-1 = just outside), flags (1 = checker), colour, alpha] per stage
## (tell, locked, struck). A "wine" row takes the shape's body colour.
const REACH: Array = [
	[[-1, 0, "void", 0.75], [0, 0, "rose", 1.0], [1, 0, "rose", 0.85], [2, 0, "wine", 0.80], [3, 1, "wine", 0.55]],
	[[-1, 0, "void", 0.80], [0, 0, "cream", 1.0], [1, 0, "rose", 1.0], [2, 0, "wine", 0.85], [3, 1, "rose", 0.50]],
	[[-1, 0, "void", 0.60], [0, 0, "cream", 1.0], [1, 0, "cream", 0.85], [2, 1, "cream", 0.60], [3, 1, "rose", 0.70]],
]
const BYSTANDER_GROW: float = 40.0 ## px round the live shapes where any foe's body is kept clear of the washes

static var on: bool = true
static var _args_read: bool = false


static func enabled() -> bool:
	if not _args_read:
		_args_read = true
		for a: String in OS.get_cmdline_user_args():
			if a == "tells2=0": on = false
	return on


## True when this shape takes the reach look: a blow (wine body), not a summon's mauve ring.
static func takes(col: Color) -> bool:
	return enabled() and Color(LxTellFx._dc(col), 1.0).is_equal_approx(PAL["wine"] as Color)


static func _fill_a(stage: int, prog: float) -> float:
	if stage == LxTellFx.ST_STRIKE:
		return STRIKE_A
	return LOCK_A if stage == LxTellFx.ST_LOCK else lerpf(FILL_A0, FILL_A1, clampf(prog, 0.0, 1.0))


## A slam's or a landing's ring (LxTellFx._ring has already raised `r` to the kind's hit and checked the inputs).
static func ring(ci: CanvasItem, c: Vector2, r: float, col: Color, alpha: float, prog: float, stage: int, hole: float) -> void:
	var rr: float = roundf(r)
	col = LxTellFx._dc(col)
	LxTellFx._clip_to_body(ci)
	LxTellFx._emit(ci, [LxTellFx.K_GDISC, c, rr + 2.0, maxf(0.0, hole - 2.0), Color(col, LxTellFx.SPILL_A * alpha)])
	LxTellFx._fill(ci, [LxTellFx.K_DISC, c, rr - 1.0, hole, Color(col, _fill_a(stage, prog) * alpha)], stage, alpha)
	if stage != LxTellFx.ST_STRIKE and prog < FRONT_END:
		var gr: float = roundf(lerpf(hole, rr - 1.0, clampf(prog, 0.0, 1.0)))
		if gr - hole >= 1.0:
			LxTellFx._emit(ci, [LxTellFx.K_DISC, c, gr, hole, Color(col, GROW_A * alpha)])
		if gr >= 3.0 and gr <= rr - 4.0: # the one bright edge, until it meets the reach
			LxTellFx._emit(ci, [LxTellFx.K_CIRC, c, gr + 1.0, F_FRONT, Color(PAL["void"] as Color, 0.40 * alpha)])
			LxTellFx._emit(ci, [LxTellFx.K_CIRC, c, gr, F_FRONT, Color(PAL["cream"] as Color, FRONT_A * alpha)])
			LxTellFx._emit(ci, [LxTellFx.K_CIRC, c, gr - 1.0, F_FRONT, Color(PAL["rose"] as Color, FRONT_IN_A * alpha)])
	for spec: Array in (REACH[stage] as Array):
		var k: float = float(spec[0])
		if k > rr - 2.0 or rr - k <= hole:
			continue
		LxTellFx._emit(ci, [LxTellFx.K_CIRC, c, rr - k, int(spec[1]), _row_col(spec, col, alpha)])


## A swing's wedge from `a0` to `a1`, out to `r` from `r_in` (LxTellFx._sector has checked the inputs).
static func sector(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, col: Color, alpha: float, prog: float, stage: int, r_in: float) -> void:
	var lo: float = minf(a0, a1)
	var hi: float = maxf(a0, a1)
	var w: float = 1.0 / maxf(r, 4.0) # one pixel of angle at the reach
	col = LxTellFx._dc(col)
	LxTellFx._clip_to_body(ci)
	var base: PackedVector2Array = LxTellFx._wedge(c, r, lo, hi, r_in)
	LxTellFx._emit(ci, [LxTellFx.K_GPOLY, LxTellFx._wedge(c, r + 2.0, lo - w * 2.0, hi + w * 2.0, maxf(0.0, r_in - 2.0) if r_in > 0.0 else 0.0), Color(col, LxTellFx.SPILL_A * alpha)])
	LxTellFx._fill(ci, [LxTellFx.K_POLY, base, Color(col, _fill_a(stage, prog) * alpha)], stage, alpha)
	if stage != LxTellFx.ST_STRIKE and prog < FRONT_END:
		var gr: float = roundf(lerpf(r_in, r, clampf(prog, 0.0, 1.0)))
		if gr - r_in >= 2.0:
			LxTellFx._emit(ci, [LxTellFx.K_POLY, LxTellFx._wedge(c, gr, lo, hi, r_in), Color(col, GROW_A * alpha)])
		if gr >= r_in + 2.0 and gr <= r - 4.0: # the one bright edge sweeping out to the reach
			var aw: float = 1.0 / maxf(gr, 4.0)
			LxTellFx._emit(ci, [LxTellFx.K_LINE, LxTellFx._arc_pts(c, gr + 1.0, lo + aw, hi - aw), false, F_FRONT, Color(PAL["void"] as Color, 0.40 * alpha)])
			LxTellFx._emit(ci, [LxTellFx.K_LINE, LxTellFx._arc_pts(c, gr, lo + aw, hi - aw), false, F_FRONT, Color(PAL["cream"] as Color, FRONT_A * alpha)])
			LxTellFx._emit(ci, [LxTellFx.K_LINE, LxTellFx._arc_pts(c, gr - 1.0, lo + aw, hi - aw), false, F_FRONT, Color(PAL["rose"] as Color, FRONT_IN_A * alpha)])
	for spec: Array in (REACH[stage] as Array):
		var k: float = float(spec[0])
		if k > (r - r_in) - 2.0:
			continue
		var row: PackedVector2Array = base if k == 0.0 else LxTellFx._wedge(c, r - k, lo + w * k, hi - w * k, (maxf(0.0, r_in + k) if r_in > 0.0 else 0.0))
		if row.size() >= 3:
			LxTellFx._emit(ci, [LxTellFx.K_LINE, row, true, int(spec[1]), _row_col(spec, col, alpha)])


## A ground wave's maximum reach (`reach` px from `c`), painted solid while its band (outer edge `ro`) runs out to it,
## with a faint wash between: where it WILL hurt (the Keeper's D10 read; draw_violence.gd _reach_ring).
static func wave_reach(ci: CanvasItem, c: Vector2, reach: float, ro: float, alpha: float) -> void:
	var rr: float = roundf(reach)
	if not enabled() or rr < ro + 3.0 or rr > LxTellFx.MAX_SPAN:
		return
	LxTellFx._emit(ci, [LxTellFx.K_DISC, c, rr - 2.0, ro + 1.0, Color(PAL["wine"] as Color, 0.08 * alpha)])
	LxTellFx._emit(ci, [LxTellFx.K_CIRC, c, rr + 1.0, 0, Color(PAL["void"] as Color, 0.75 * alpha)])
	LxTellFx._emit(ci, [LxTellFx.K_CIRC, c, rr, 0, Color(PAL["rose"] as Color, alpha)])
	LxTellFx._emit(ci, [LxTellFx.K_CIRC, c, rr - 1.0, 0, Color(PAL["wine"] as Color, 0.85 * alpha)])


static func _row_col(spec: Array, col: Color, alpha: float) -> Color:
	var cc: Color = col if str(spec[2]) == "wine" else PAL[str(spec[2])] as Color
	return Color(cc, float(spec[3]) * alpha)


## The washes above the night are cut out under the bodies of the foes painting them and of Wick (D4L); round 6 also
## read a wash over a foe standing in someone else's ring as a flash on it (C #10): every live foe's drawn body near
## the live shapes is kept clear too, so floor effects stay under every actor. `live` = each owner's commands (world).
static func add_bystanders(live: Array[Array], boxes: Array[Vector4], cap: int) -> void:
	if not enabled() or live.is_empty() or boxes.size() >= cap:
		return
	var w: Node = Lx.world
	if w == null or not is_instance_valid(w) or not w.has_method("get_enemies"):
		return
	var area: Rect2 = Rect2()
	var has: bool = false
	for cmds: Array in live:
		var rc: Rect2 = LxTellOverlay._cmds_rect(cmds)
		if rc.size == Vector2.ZERO:
			continue
		area = rc if not has else area.merge(rc)
		has = true
	if not has:
		return
	area = area.grow(BYSTANDER_GROW)
	for e: Variant in (w.call("get_enemies") as Array):
		if boxes.size() >= cap:
			return
		var b: LxEnemyBrain = e as LxEnemyBrain
		if b == null or not is_instance_valid(b) or not b.is_visible_in_tree() or not area.has_point(b.global_position):
			continue
		for r: Rect2 in LxHurtShape.boxes(b):
			var g: Rect2 = r.grow(1.0)
			var v := Vector4(g.position.x, g.position.y, g.size.x, g.size.y)
			if boxes.size() < cap and not boxes.has(v):
				boxes.append(v)


## D10 (VALET3's finding, D10_VALET3.md): the Valet's tray lunge, his body charging down a lane, was faint on the
## dial's rings and painted like the Hour Strike (the great hand's lane, same rose). A CHARGE lane (the boss kit's
## warn_lane with rim key "charge", LxBossTelegraphFx) keeps the lane's wash and travelling front and adds, from the
## first frame, the solid reach outline (rose, cream once locked) round the whole lane and chevrons pointing the way the
## body comes, every CHEVRON_SP px. The Hour Strike keeps the plain lane (the hand is drawn along it): two reads.
const CHEVRON_SP: float = 14.0


static func charge_lane(ci: CanvasItem, a: Vector2, b: Vector2, hw: float, prog: float, locked: bool, start: float) -> void:
	LxTellFx.zone_lane(ci, a, b, hw, PAL["wine"] as Color, 1.0, prog, locked, start)
	if not enabled() or not a.is_finite() or not b.is_finite():
		return
	var span: Vector2 = b - a
	var ln: float = span.length()
	if ln - start < 8.0 or ln > LxTellFx.MAX_SPAN:
		return
	var d: Vector2 = span / ln
	var n: Vector2 = Vector2(-d.y, d.x)
	var a2: Vector2 = a + d * start
	var hwr: float = maxf(2.0, roundf(hw))
	LxTellFx._clip_to_body(ci)
	for spec: Array in [[-1.0, "void", 0.75], [0.0, "cream" if locked else "rose", 1.0], [1.0, "rose", 0.85]]:
		var k: float = float(spec[0])
		LxTellFx._emit(ci, [LxTellFx.K_LINE, LxTellFx._pill(a2 + d * k, b, hwr - k, true), true, 0, Color(PAL[str(spec[1])] as Color, float(spec[2]))])
	var w: float = clampf(hwr - 6.0, 3.0, 7.0)
	var depth: float = roundf(w * 0.7)
	var cc: Color = PAL["cream" if locked else "rose"] as Color
	var s: float = 10.0 + depth
	while s < (ln - start) - 6.0:
		var tip: Vector2 = a2 + d * s
		var pts := PackedVector2Array([tip - d * depth - n * w, tip, tip - d * depth + n * w])
		var bk := PackedVector2Array([pts[0] - d, pts[1] - d, pts[2] - d]) # a dark row behind it
		LxTellFx._emit(ci, [LxTellFx.K_LINE, bk, false, 0, Color(PAL["void"] as Color, 0.6)])
		LxTellFx._emit(ci, [LxTellFx.K_LINE, pts, false, 0, Color(cc, 0.85)])
		s += CHEVRON_SP
	LxTellFx._flush(ci)
