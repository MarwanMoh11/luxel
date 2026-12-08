class_name LxTellFx
extends RefCounted
## The one marker language for fights (D3_CLEAN.md, made bold by D4H WARNINGS, painted into the ground by D4L WARNSTYLE:
## docs/fullgame/compete/work/D4H_WARNINGS.md, D4L_WARNSTYLE.md; DEMO_STANDARDS section 6). The creature's own animation is
## the tell; the ground shows where the blow lands:
##   - "about to hit here" (zone_lane / zone_ring / zone_sector): a see-through WINE shape with a ROSE rim on the ground (the rounded
##     lane of a lunge or a roll, the ring of a slam or a landing, the wedge of a swing), its rim an inner glow (bright
##     at the edge, fading inward through a checker dither) like light pooled on the floor. The whole shape shows from the
##     tell's first frame; a stronger wash grows across it from the attacker (or the centre), its front trailing two
##     fading echoes, and reaches the edge on the strike (the timing read, as Pipistrello's warnings fill up);
##   - locked (the last moment, the aim can't follow any more): still, the whole shape full, a cream edge on a thick rose rim;
##   - "it struck" (strike_*): the same shape flashes hot (a cream rim over a rose and cream flash) and fades out fast; a
##     ground wave (wave) paints its whole hurting band as it runs;
##   - "open now": a gold dotted ellipse at the foe's feet (recover dim, stagger bright), never a ring round the body;
##   - its health: a 1 px bar over it for 2 s after a hit, then gone.
## The danger shapes' rims and ripples are drawn above the night (LxTellOverlay), never over the attacker's own body, so
## the shape reads at 1x on the darkest floor; their washes stay in the world under the actors; everything else here
## (dots, arcs, the open mark, the HP bar) stays in the world. No boxes, no strobing. Drawing only. D10 TELLS2: rings and
## wedges are painted by LxTellReach (a solid reach outline, one travelling bright edge).
## Round 2 (D4L, Marwan 2026-12-05): enemy danger is wine and rose, gold is Wick's alone (his bolts, tether, lantern,
## pickups) and stays only on the player's chances (the open mark). Whatever colour a caller passes, a danger shape is
## painted wine (only a summon's mauve, KEEP_HUE, keeps its body colour under the same rose rim).

const PAL: Dictionary = LxPalette.PAL
const DOT_STEP: float = 3.0 ## px between dots while the aim still follows
const LOCK_STEP: float = 2.0 ## px between dots once it is locked
const FADE_IN: float = 0.10
const HP_SHOW: float = 2.0
const HP_FADE: float = 0.35


static func danger(locked: bool) -> Color:
	return (PAL["cream"] if locked else PAL["rose"]) as Color # a thin danger line: rose, cream once armed (Round 2: never gold)


## Strength of a tell marker: 0.8 on its first frame, full after FADE_IN (readable on busy floors from the start).
static func tell_alpha(b: LxEnemyBrain) -> float:
	var el: float = maxf(0.0, b.last_tell_duration - b.state_timer)
	return lerpf(0.8, 1.0, clampf(el / FADE_IN, 0.0, 1.0))


## Strength of a commit's strike line: full, then out over the first `secs` of the commit.
static func strike_alpha(b: LxEnemyBrain, dur: float, secs: float = 0.16) -> float:
	var el: float = maxf(0.0, dur - b.state_timer)
	return clampf(1.0 - el / maxf(0.01, secs), 0.0, 1.0)


static func dot(ci: CanvasItem, p: Vector2, col: Color, a: float) -> void:
	var q: Vector2 = p.round()
	ci.draw_rect(Rect2(q + Vector2(0.0, 1.0), Vector2(2.0, 1.0)), Color(PAL["void"] as Color, 0.75 * a)) # a dark drop under and right
	ci.draw_rect(Rect2(q + Vector2(1.0, 0.0), Vector2.ONE), Color(PAL["void"] as Color, 0.5 * a))
	ci.draw_rect(Rect2(q, Vector2.ONE), Color(col, a))


## Dots from `a` to `b` (local px), starting `start` px out.
static func dots(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, alpha: float, step: float = DOT_STEP, start: float = 0.0) -> void:
	# A point at INF (a foe's unset target) made `while s <= ln` spin for ever inside one _draw (D4I_HANG.md):
	# drop broken input, and never step more than MAX_SPAN px.
	if not a.is_finite() or not b.is_finite() or not (step > 0.0):
		return
	var span: Vector2 = b - a
	var ln: float = span.length()
	if ln < 1.0 or alpha <= 0.01:
		return
	var d: Vector2 = span / ln
	ln = minf(ln, MAX_SPAN)
	var s: float = start
	while s <= ln + 0.01:
		dot(ci, a + d * s, col, alpha)
		s += step


## A lane from `a` to `b` (D4H: the bold zone_lane; `half_w` its half width, `prog` how far the tell has run).
static func lane(ci: CanvasItem, a: Vector2, b: Vector2, locked: bool, alpha: float, start: float = 0.0, prog: float = 1.0, half_w: float = 3.0) -> void:
	zone_lane(ci, a, b, half_w, PAL["wine"] as Color, alpha, prog, locked, start)


## Dots along an arc of radius `r` from angle `a0` to `a1` (a full ring when a1 - a0 >= TAU).
static func arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, col: Color, alpha: float, step: float = DOT_STEP, spin: float = 0.0) -> void:
	if r < 1.0 or alpha <= 0.01 or not is_finite(r) or r > MAX_SPAN or not c.is_finite() or not (step > 0.0) \
			or not is_finite(a0) or not is_finite(a1): # a broken ring would loop for ever (see dots)
		return
	var span: float = clampf(a1 - a0, -TAU, TAU)
	var n: int = clampi(int(absf(span) * r / step), 2, int(TAU * MAX_SPAN))
	var full: bool = absf(span) >= TAU - 0.001
	var last: Vector2 = Vector2.INF
	for i: int in range(n if full else n + 1):
		var t: float = a0 + spin + span * float(i) / float(n)
		var p: Vector2 = (c + Vector2.from_angle(t) * r).round()
		if p != last:
			dot(ci, p, col, alpha)
			last = p


## The danger ring of a slam or a landing (D4H: the bold zone_ring).
static func ring(ci: CanvasItem, c: Vector2, r: float, locked: bool, alpha: float, _spin: float = 0.0, prog: float = 1.0) -> void:
	zone_ring(ci, c, r, PAL["wine"] as Color, alpha, prog, locked)


## A solid 1 px arc (the strike itself), sampled pixel by pixel.
static func strike_arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, alpha: float, col: Color = PAL["rose"] as Color) -> void:
	arc(ci, c, r, a0, a1, col, alpha, 1.0)


## "Open now": a gold dotted ellipse at the feet (`feet` = local px under the body).
static func open_mark(ci: CanvasItem, feet: Vector2, r: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	var rx: float = roundf(r + 5.0) # wider than the body's shadow, so it shows round the feet
	var ry: float = maxf(2.0, roundf(rx * 0.38))
	var n: int = maxi(8, int(TAU * rx / 3.5))
	var last: Vector2 = Vector2.INF
	for i: int in range(n):
		var t: float = TAU * float(i) / float(n)
		var p: Vector2 = (feet + Vector2(cos(t) * rx, sin(t) * ry)).round()
		if p != last:
			dot(ci, p, PAL["gold"] as Color, alpha)
			last = p


## How strongly to show the open mark of `b` (0 when it is not open).
static func open_alpha(b: LxEnemyBrain, fred: bool) -> float:
	if b.state == LxEnemyBrain.State.STAGGER:
		return 0.95 if fred else 0.8 + 0.2 * sin(b.anim_t * 5.0)
	if b.state == LxEnemyBrain.State.RECOVER:
		return 0.7
	return 0.0


## Seconds since `b` was last hit (LxHitReact.react stamps it), INF when never.
static func since_hit(b: Object) -> float:
	if not b.has_meta(&"lx_hit_ms"):
		return INF
	return float(Time.get_ticks_msec() - int(b.get_meta(&"lx_hit_ms"))) / 1000.0


## The 1 px health bar over a hurt foe, for HP_SHOW s after a hit.
static func hp_bar(b: LxEnemyBrain, top: Vector2, r: float) -> void:
	var s: float = since_hit(b)
	if b.is_boss or b.hp >= b.max_hp - 0.01 or s > HP_SHOW + HP_FADE:
		return
	var a: float = 1.0 - clampf((s - HP_SHOW) / HP_FADE, 0.0, 1.0)
	var w: float = roundf(maxf(10.0, r * 1.8))
	var bp: Vector2 = (top + Vector2(-w * 0.5, 0.0)).round()
	b.draw_rect(Rect2(bp - Vector2(0.0, 1.0), Vector2(w, 3.0)), Color(PAL["void"] as Color, 0.6 * a))
	b.draw_rect(Rect2(bp, Vector2(w, 1.0)), Color(PAL["night"] as Color, a))
	b.draw_rect(Rect2(bp, Vector2(roundf(w * clampf(b.hp / maxf(b.max_hp, 0.01), 0.0, 1.0)), 1.0)), Color(PAL["coral"] as Color, a))


# --- Bold danger shapes, painted into the ground (D4H WARNINGS; restyled by D4L WARNSTYLE) -----------------------------
# A shape is painted like light on the floor: a soft wash above the night cut out under the bodies of the attacker and
# Wick, a faint spill onto the floor round it, the part the tell has run across stronger; its rim an inner glow (bright
# at the edge, fading inward through a checker band, a faint dark contact shadow outside; lanes rounded); while the tell
# runs its front sweeps out from the attacker with two fading echoes (lanes; rings and wedges: LxTellReach); locked = a
# cream edge on a thick rose rim; struck = a cream rim over a hot rose flash that fades fast; a ground wave (wave())
# paints its whole hurting band. Nothing paints over the attacker's drawn body (LxHurtShape boxes) or Wick.

const FILL_A0: float = 0.22 ## the whole shape's wash on the tell's first frame (wine reads darker than coral did)
const FILL_A1: float = 0.30 ## at the end of the tell
const GROW_A: float = 0.22 ## added over the part the tell has run across (from the attacker / the centre)
const SPILL_A: float = 0.14 ## the shape's light spilling 2 px onto the floor round it (ground layer, under the night)
const FRONT_A: float = 0.85 ## the grown part's leading edge (rose, 1 px): the timing read at 1x
const LOCK_A: float = 0.38 ## the whole shape once locked (a clear jump from the tell's end)
const LOCK_GROW_A: float = 0.16 ## and the grown wash over all of it
const STRIKE_A: float = 0.62 ## the strike's flash: hot rose (a wine shape), fading fast (weaker, rose over the lawn read
const STRIKE_CREAM_A: float = 0.0 ## a cream wash over it (none: it greyed the flash; the rim's cream rows are the highlight)
const RIP_SP: Vector2 = Vector2(6.0, 12.0) ## px between the front and its echoes: a fifth of the shape, within these
const RIP_A: PackedFloat32Array = [0.42, 0.20] ## the echoes trailing the front, fading (2, never a field of lines)
const RIP_SETTLE: float = 0.85 ## and gone by the end of the tell (the last moment holds still)
const WAVE_A: float = 0.30 ## a ground wave's band wash
const ST_TELL: int = 0
const ST_LOCK: int = 1
const ST_STRIKE: int = 2

## The rim, an inner glow (above the night): inset px (-1 = just outside), flags, colour, alpha per stage. Bright at the
## edge, fading inward through a 2-row checker (world-anchored, a clean ordered dither), a faint dark contact shadow
## just outside so it holds on pale floors: light pooled on the floor, not a drawn line.
const F_DOT: int = 1 ## a world checker: pixels where (x + y) is even
const F_GROUND: int = 2 ## on the ground layer under the actors (default: above the night)
const F_CLIP: int = 4 ## (kept for the rows' specs: the whole top layer is cut out under the bodies, tell_clip.gdshader)
const RIM: Array = [ # Round 2: rose edges (a "wine" row takes the shape's body colour); lock = a cream edge on a thick rose rim
	[[-1, 0, "void", 0.55], [0, 0, "rose", 0.78], [1, 0, "rose", 0.42], [2, 1, "rose", 0.45], [3, 1, "wine", 0.70]],
	[[-1, 0, "void", 0.60], [0, 0, "cream", 0.85], [1, 0, "rose", 0.95], [2, 1, "rose", 0.65], [3, 1, "wine", 0.75]],
	[[-1, 0, "void", 0.60], [0, 0, "cream", 1.0], [1, 0, "cream", 0.85], [2, 1, "cream", 0.60], [3, 1, "rose", 0.70]],
]
const KEEP_HUE: Array[String] = ["mauve"] ## the body colour kept (adds gathering: a summon, not a blow); all else wine

## Paint commands, built in the owner's local space, moved to world space and queued on LxTellOverlay: everything above
## the night (cut out under the bodies in K_CLIP), but K_GPOLY / K_GDISC and F_GROUND lines on its ground layer under the
## actors. Painted straight onto the owner when a layer can't exist (no world: tools, tests).
const K_POLY: int = 0 ## [K_POLY, pts: PackedVector2Array, col: Color]
const K_DISC: int = 1 ## [K_DISC, c: Vector2, r: float, hole: float, col: Color]
const K_LINE: int = 2 ## [K_LINE, pts: PackedVector2Array, closed: bool, flags: int, col: Color]
const K_CIRC: int = 3 ## [K_CIRC, c: Vector2, r: float, flags: int, col: Color]
const K_CLIP: int = 4 ## [K_CLIP, boxes: Array[Rect2] in world space]: the bodies the layer above the night never paints over
const K_GPOLY: int = 5 ## K_POLY on the ground layer (the spill round a shape)
const K_GDISC: int = 6 ## K_DISC on the ground layer


## How far the tell of `b` has run: 0 on its first frame, 1 on the strike.
static func tell_prog(b: LxEnemyBrain) -> float:
	return clampf(1.0 - b.state_timer / maxf(b.last_tell_duration, 0.01), 0.0, 1.0)


static func _fill_a(stage: int, prog: float) -> float:
	if stage == ST_STRIKE:
		return STRIKE_A
	return LOCK_A if stage == ST_LOCK else lerpf(FILL_A0, FILL_A1, clampf(prog, 0.0, 1.0))


## A lunge's or a roll's lane from `a` to `b`, `half_w` each side, starting `start` px out from `a` (clear of the body).
static func zone_lane(ci: CanvasItem, a: Vector2, b: Vector2, half_w: float, col: Color, alpha: float, prog: float, locked: bool, start: float = 0.0) -> void:
	_lane(ci, a, b, half_w, col, alpha, prog, ST_LOCK if locked else ST_TELL, start)
	_flush(ci)


## The lane struck: the same shape solid, fading with `alpha`.
static func strike_lane(ci: CanvasItem, a: Vector2, b: Vector2, half_w: float, alpha: float, start: float = 0.0, col: Color = PAL["wine"] as Color) -> void:
	_lane(ci, a, b, half_w, col, alpha, 1.0, ST_STRIKE, start)
	_flush(ci)


## A slam's or a landing's ring of radius `r` (no fill inside `hole`: the attacker's own body when it is the centre).
static func zone_ring(ci: CanvasItem, c: Vector2, r: float, col: Color, alpha: float, prog: float, locked: bool, hole: float = 0.0) -> void:
	_ring(ci, c, r, col, alpha, prog, ST_LOCK if locked else ST_TELL, hole)
	_flush(ci)


static func strike_ring(ci: CanvasItem, c: Vector2, r: float, alpha: float, hole: float = 0.0, col: Color = PAL["wine"] as Color) -> void:
	_ring(ci, c, r, col, alpha, 1.0, ST_STRIKE, hole)
	_flush(ci)


## A swing's wedge from angle `a0` to `a1`, out to `r` (from `r_in`: clear of the body). The grown part runs outward.
static func zone_sector(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, col: Color, alpha: float, prog: float, locked: bool, r_in: float = 0.0) -> void:
	_sector(ci, c, r, a0, a1, col, alpha, prog, ST_LOCK if locked else ST_TELL, r_in)
	_flush(ci)


static func strike_sector(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, alpha: float, r_in: float = 0.0, col: Color = PAL["wine"] as Color) -> void:
	_sector(ci, c, r, a0, a1, col, alpha, 1.0, ST_STRIKE, r_in)
	_flush(ci)


## A ground wave running out from `c` (a slam's shockwave): its whole hurting band `r` +- `band` painted, a bright front
## (cream, rose once half spent), a dithered tail; it dims as it spends (`f` = 0..1 of its run). Drawn while it runs.
## D10 TELLS2: `reach` (its band's outer edge at the end of its run) stays a solid outline until the band gets there.
static func wave(ci: CanvasItem, c: Vector2, r: float, band: float, f: float, alpha: float = 1.0, reach: float = -1.0) -> void:
	_wave(ci, c, r, band, f, alpha, reach)
	_flush(ci)


static func _wave(ci: CanvasItem, c: Vector2, r: float, band: float, f: float, alpha: float, reach: float = -1.0) -> void:
	if not _ok([c], r + band):
		return
	var ro: float = roundf(r + band)
	if ro < 3.0 or alpha <= 0.01:
		return
	var ri: float = maxf(0.0, roundf(r - band))
	var a: float = alpha * (1.0 - 0.45 * clampf(f, 0.0, 1.0))
	_clip_to_body(ci)
	_emit(ci, [K_DISC, c, ro - 1.0, ri, Color(PAL["wine"] as Color, WAVE_A * a)]) # no spill: its edge is the hurt edge (D4L)
	if ri >= 2.0: # the tail, a 2-row rose checker
		_emit(ci, [K_CIRC, c, ri, F_DOT, Color(PAL["rose"] as Color, 0.40 * a)])
		_emit(ci, [K_CIRC, c, ri + 1.0, F_DOT, Color(PAL["rose"] as Color, 0.28 * a)])
	_emit(ci, [K_CIRC, c, ro - 4.0, F_DOT, Color(PAL["rose"] as Color, 0.40 * a)])
	_emit(ci, [K_CIRC, c, ro - 3.0, F_DOT, Color(PAL["rose"] as Color, 0.50 * a)])
	_emit(ci, [K_CIRC, c, ro - 2.0, 0, Color(PAL["wine"] as Color, 0.85 * a)])
	_emit(ci, [K_CIRC, c, ro - 1.0, 0, Color(PAL["rose"] as Color, 0.90 * a)])
	_emit(ci, [K_CIRC, c, ro, 0, Color((PAL["cream"] if f < (0.92 if LxTellReach.enabled() else 0.5) else PAL["rose"]) as Color, a)])
	_emit(ci, [K_CIRC, c, ro + 1.0, 0, Color(PAL["void"] as Color, 0.30 * a)])
	if reach > 0.0: LxTellReach.wave_reach(ci, c, reach, ro, alpha)


## The base wash of a shape; a strike turns it hot (rose) under a cream wash (a bright flash that dies fast, never a ghost).
static func _fill(ci: CanvasItem, cmd: Array, stage: int, alpha: float) -> void:
	var last: int = cmd.size() - 1
	var base: Color = cmd[last] as Color
	if stage == ST_STRIKE and Color(base, 1.0).is_equal_approx(PAL["wine"] as Color):
		cmd[last] = Color(PAL["rose"] as Color, base.a) # the blow lands hot, never a dusty fade
	_emit(ci, cmd)
	if stage == ST_STRIKE and STRIKE_CREAM_A > 0.0:
		var cc: Array = cmd.duplicate()
		cc[last] = Color(PAL["cream"] as Color, STRIKE_CREAM_A * alpha)
		_emit(ci, cc)


## The body colour a danger shape is painted in (Round 2): wine, whatever the caller passed, unless it is KEEP_HUE
## (a summon's ring, not a blow).
static func _dc(col: Color) -> Color:
	var c: Color = Color(col, 1.0)
	for k: String in KEEP_HUE:
		if c.is_equal_approx(PAL[k] as Color):
			return col
	return Color(PAL["wine"] as Color, col.a)


const WICK_BOX: Rect2 = Rect2(-11.0, -22.0, 22.0, 24.0) ## Wick's drawn body about his feet (22x25 px and his lantern)


## The owner's drawn body and Wick's (world boxes): the rim's glow and the ripples skip them, as a wash under the actors.
static func _clip_to_body(ci: CanvasItem) -> void:
	var bx: Array[Rect2] = []
	if ci is LxEnemyBrain:
		for r: Rect2 in LxHurtShape.boxes(ci):
			bx.append(r.grow(1.0))
	var w: Node = Lx.player
	if w != null and is_instance_valid(w) and w is Node2D and (w as Node2D).is_inside_tree():
		bx.append(Rect2((w as Node2D).global_position + WICK_BOX.position, WICK_BOX.size))
	_emit(ci, [K_CLIP, bx])


## The front's echoes: [offset px from the shape's start, alpha] trailing the grown part's front at `grown` px (the
## tell breathes out from the attacker); they settle before the strike. `ln` = the shape's length.
static func _ripples(grown: float, ln: float, prog: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var k: float = 1.0 - clampf((prog - RIP_SETTLE) / (1.0 - RIP_SETTLE), 0.0, 1.0)
	var sp: float = clampf(ln * 0.2, RIP_SP.x, RIP_SP.y)
	for j: int in range(RIP_A.size()):
		var s: float = grown - sp * float(j + 1)
		if s >= 2.0 and k > 0.01:
			out.append(Vector2(s, RIP_A[j] * k))
	return out


static func _rip_col(a: float) -> Color:
	return Color(PAL["rose"] as Color, a)


## The rim rows of a stage: `row.call(inset)` gives the outline inset px (negative = outside) as a closed path, or a
## circle radius (float) for rings.
static func _rim(ci: CanvasItem, stage: int, alpha: float, col: Color, row: Callable, min_in: float) -> void:
	for spec: Array in (RIM[stage] as Array):
		var k: float = float(spec[0])
		if k > min_in:
			continue
		var cc: Color = col if str(spec[2]) == "wine" else PAL[str(spec[2])] as Color
		var shape: Variant = row.call(k)
		var ca: Color = Color(cc, float(spec[3]) * alpha)
		if shape is PackedVector2Array:
			if (shape as PackedVector2Array).size() >= 3:
				_emit(ci, [K_LINE, shape, true, int(spec[1]), ca])
		elif shape is Array: # [centre, radius]
			_emit(ci, [K_CIRC, (shape as Array)[0], float((shape as Array)[1]), int(spec[1]), ca])


static func _lane(ci: CanvasItem, a: Vector2, b: Vector2, half_w: float, col: Color, alpha: float, prog: float, stage: int, start: float) -> void:
	if not _ok([a, b], half_w + start):
		return
	var span: Vector2 = b - a
	var ln: float = span.length()
	if ln - start < 2.0 or alpha <= 0.01 or ln > MAX_SPAN:
		return
	var d: Vector2 = span / ln
	var n: Vector2 = Vector2(-d.y, d.x)
	var a2: Vector2 = a + d * start
	var lr: float = ln - start
	var hw: float = maxf(1.0, roundf(half_w))
	col = _dc(col)
	_clip_to_body(ci)
	var base: PackedVector2Array = _pill(a2, b, hw, true)
	_emit(ci, [K_GPOLY, _pill(a2 - d * 2.0, b, hw + 2.0, true), Color(col, SPILL_A * alpha)])
	_fill(ci, [K_POLY, base, Color(col, _fill_a(stage, prog) * alpha)], stage, alpha)
	if stage == ST_LOCK:
		_emit(ci, [K_POLY, base, Color(col, LOCK_GROW_A * alpha)])
	elif stage == ST_TELL:
		var gl: float = lr * clampf(prog, 0.0, 1.0)
		if gl >= 2.0:
			_emit(ci, [K_POLY, _pill(a2, a2 + d * gl, hw, false), Color(col, GROW_A * alpha)])
			var w: float = maxf(1.0, hw - 2.0)
			var bulge: float = minf(3.0, hw * 0.3)
			for rv: Vector2 in _ripples(gl - bulge, lr, prog): # shallow arcs bowed the way it comes
				var rp := PackedVector2Array()
				for i: int in range(5):
					var v: float = lerpf(-w, w, float(i) / 4.0)
					rp.append(a2 + d * (rv.x + bulge * (1.0 - (v / w) * (v / w))) + n * v)
				_emit(ci, [K_LINE, rp, false, F_CLIP, _rip_col(rv.y * alpha)])
			if prog < 0.98:
				var gb: Vector2 = a2 + d * gl
				var fw: float = maxf(0.0, hw - 1.0)
				_emit(ci, [K_LINE, PackedVector2Array([gb - n * fw, gb + n * fw]), false, F_CLIP, Color(PAL["rose"] as Color, FRONT_A * alpha)])
				if gl >= 3.0:
					_emit(ci, [K_LINE, PackedVector2Array([gb - d - n * fw, gb - d + n * fw]), false, F_DOT | F_CLIP, Color(col, 0.55 * alpha)])
	_rim(ci, stage, alpha, col, func(k: float) -> Variant: return base if k == 0.0 else _pill(a2 + d * k, b, hw - k, true), hw - 1.0)


## A lane's outline: the start's corners rounded (2 px), the far end a round cap (the way it comes), never a bare box.
## `round_end` false = a flat front (the grown part of a tell).
static func _pill(a: Vector2, b: Vector2, hw: float, round_end: bool) -> PackedVector2Array:
	var s: Vector2 = b - a
	var ln: float = s.length()
	var pts := PackedVector2Array()
	if ln < 0.01 or hw < 0.5:
		return PackedVector2Array([a - Vector2(hw, 0.0), a + Vector2(0.0, hw), a + Vector2(hw, 0.0), a - Vector2(0.0, hw)])
	var d: Vector2 = s / ln
	var n: Vector2 = Vector2(-d.y, d.x)
	var rc: float = minf(2.0, minf(hw * 0.5, ln * 0.25))
	for i: int in range(3): # start corner, -n side
		var t: float = PI * 0.5 * float(i) / 2.0
		pts.append(a + d * rc - n * (hw - rc) + (-d * cos(t) - n * sin(t)) * rc)
	if round_end: # the cap: a cached unit half-circle from -n round through d to +n, scaled and turned natively
		pts.append_array(Transform2D(d.angle(), Vector2(hw, hw), 0.0, b) * _unit_arc(clampi(int(ceilf(hw * PI / 3.0)), 3, 16), PI, -PI * 0.5))
	else:
		pts.append(b - n * hw)
		pts.append(b + n * hw)
	for i: int in range(3): # start corner, +n side
		var t: float = PI * 0.5 * float(i) / 2.0
		pts.append(a + d * rc + n * (hw - rc) + (n * cos(t) - d * sin(t)) * rc)
	return pts


## Rings a kind draws smaller than its hit, raised here until its own file is free (D4L; the chandelet's MARK_R 14 vs
## LAND_HIT_R 16, its brain is the CHANDELIER session's): the shape is never smaller than the area that hurts.
const HIT_FLOOR: Dictionary = {"chandelet": 16.0}


static func _ring(ci: CanvasItem, c: Vector2, r: float, col: Color, alpha: float, prog: float, stage: int, hole: float) -> void:
	var kf: Variant = ci.get("kind")
	if kf != null and HIT_FLOOR.has(str(kf)):
		r = maxf(r, float(HIT_FLOOR[str(kf)]))
	if r < 2.0 or alpha <= 0.01 or not _ok([c], r):
		return
	if LxTellReach.takes(col): # D10 TELLS2: the solid reach and one travelling edge (tell_reach.gd)
		LxTellReach.ring(ci, c, r, col, alpha, prog, stage, hole); return
	var rr: float = roundf(r)
	col = _dc(col)
	_clip_to_body(ci)
	_emit(ci, [K_GDISC, c, rr + 2.0, maxf(0.0, hole - 2.0), Color(col, SPILL_A * alpha)])
	_fill(ci, [K_DISC, c, rr - 1.0, hole, Color(col, _fill_a(stage, prog) * alpha)], stage, alpha)
	if stage == ST_LOCK:
		_emit(ci, [K_DISC, c, rr - 1.0, hole, Color(col, LOCK_GROW_A * alpha)])
	elif stage == ST_TELL:
		var gr: float = lerpf(hole, rr - 1.0, clampf(prog, 0.0, 1.0))
		if gr - hole >= 1.0:
			_emit(ci, [K_DISC, c, gr, hole, Color(col, GROW_A * alpha)])
			for rv: Vector2 in _ripples(gr - hole, rr - hole, prog):
				_emit(ci, [K_CIRC, c, roundf(hole + rv.x), F_CLIP, _rip_col(rv.y * alpha)])
			if gr < rr - 2.0 and gr >= 3.0: # the grown part's front, opening out to the rim
				_emit(ci, [K_CIRC, c, roundf(gr), F_CLIP, Color(PAL["rose"] as Color, FRONT_A * alpha)])
				_emit(ci, [K_CIRC, c, roundf(gr) - 1.0, F_DOT | F_CLIP, Color(col, 0.55 * alpha)])
	_rim(ci, stage, alpha, col, func(k: float) -> Variant: return [c, rr - k], rr - 2.0)


static func _sector(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, col: Color, alpha: float, prog: float, stage: int, r_in: float) -> void:
	if absf(a1 - a0) >= TAU - 0.01:
		_ring(ci, c, r, col, alpha, prog, stage, r_in)
		return
	if r - r_in < 2.0 or alpha <= 0.01 or absf(a1 - a0) < 0.02 or not _ok([c], r) or not is_finite(a0) or not is_finite(a1):
		return
	if LxTellReach.takes(col):
		LxTellReach.sector(ci, c, r, a0, a1, col, alpha, prog, stage, r_in); return
	var lo: float = minf(a0, a1)
	var hi: float = maxf(a0, a1)
	var w: float = 1.0 / maxf(r, 4.0) # one pixel of angle at the rim
	col = _dc(col)
	_clip_to_body(ci)
	var base: PackedVector2Array = _wedge(c, r, lo, hi, r_in)
	_emit(ci, [K_GPOLY, _wedge(c, r + 2.0, lo - w * 2.0, hi + w * 2.0, maxf(0.0, r_in - 2.0) if r_in > 0.0 else 0.0), Color(col, SPILL_A * alpha)])
	_fill(ci, [K_POLY, base, Color(col, _fill_a(stage, prog) * alpha)], stage, alpha)
	if stage == ST_LOCK:
		_emit(ci, [K_POLY, base, Color(col, LOCK_GROW_A * alpha)])
	elif stage == ST_TELL:
		var gr: float = lerpf(r_in, r, clampf(prog, 0.0, 1.0))
		if gr - r_in >= 2.0:
			_emit(ci, [K_POLY, _wedge(c, gr, lo, hi, r_in), Color(col, GROW_A * alpha)])
			for rv: Vector2 in _ripples(gr - r_in, r - r_in, prog):
				_emit(ci, [K_LINE, _arc_pts(c, r_in + rv.x, lo + w * 2.0, hi - w * 2.0), false, F_CLIP, _rip_col(rv.y * alpha)])
			if gr < r - 2.0: # the grown part's front, sweeping out to the rim
				_emit(ci, [K_LINE, _arc_pts(c, gr, lo + w, hi - w), false, F_CLIP, Color(PAL["rose"] as Color, FRONT_A * alpha)])
	var row := func(k: float) -> Variant: return base if k == 0.0 else _wedge(c, r - k, lo + w * k, hi - w * k, (maxf(0.0, r_in + k) if r_in > 0.0 else 0.0))
	_rim(ci, stage, alpha, col, row, (r - r_in) - 2.0)


static func _arc_pts(c: Vector2, r: float, lo: float, hi: float) -> PackedVector2Array:
	return Transform2D(lo, Vector2(r, r), 0.0, c) * _unit_arc(clampi(int(ceilf((hi - lo) * r / 3.0)), 2, 48), hi - lo, 0.0)


static var _arcs: Dictionary = {} ## (n, span, start) -> unit arc points (n + 1), built once


## A unit arc of `n` segments over `span` radians from angle `a0` (cached; a span is kept to 0.001 rad).
static func _unit_arc(n: int, span: float, a0: float) -> PackedVector2Array:
	var key := Vector3i(n, roundi(span * 1000.0), roundi(a0 * 1000.0))
	var u: Variant = _arcs.get(key)
	if u == null:
		if _arcs.size() > 512:
			_arcs.clear()
		var pts := PackedVector2Array()
		pts.resize(n + 1)
		for i: int in range(n + 1):
			pts[i] = Vector2.from_angle(a0 + span * float(i) / float(n))
		_arcs[key] = pts
		u = pts
	return u as PackedVector2Array


## The outline of a wedge (an annular one when `r_in` > 0), as a closed polygon.
static func _wedge(c: Vector2, r: float, lo: float, hi: float, r_in: float) -> PackedVector2Array:
	var pts: PackedVector2Array = _arc_pts(c, r, lo, hi)
	if r_in < 1.0:
		pts.append(c)
	else:
		var inner: PackedVector2Array = _arc_pts(c, r_in, lo, hi)
		inner.reverse()
		pts.append_array(inner)
	return pts


const MAX_SPAN: float = 2048.0 ## no danger shape is bigger: anything past this is a bad point (a foe's unset target)
static var _warned: Dictionary = {}
static var _xf_id: int = 0 ## the owner's transform, once per owner per frame
static var _xf_frame: int = -1
static var _xf: Transform2D = Transform2D.IDENTITY


## A shape's inputs: finite and in range (an unset target at INF used to spin a pixel loop, D4I_HANG.md).
static func _ok(pts: Array, r: float = 0.0) -> bool:
	for p: Variant in pts:
		var v: Vector2 = p as Vector2
		if not v.is_finite() or absf(v.x) > 1.0e6 or absf(v.y) > 1.0e6:
			return false
	return is_finite(r) and r <= MAX_SPAN


static func _sane(cmd: Array) -> bool:
	var k: int = int(cmd[0])
	if k == K_CLIP:
		return true
	if k == K_POLY or k == K_LINE or k == K_GPOLY: # the shape's own inputs were checked at its entry (_ok): one point
		var pts: PackedVector2Array = cmd[1] as PackedVector2Array
		return pts.size() > 0 and pts.size() <= 4096 and pts[0].is_finite() and absf(pts[0].x) < 1.0e6 and absf(pts[0].y) < 1.0e6
	var c: Vector2 = cmd[1] as Vector2
	return c.is_finite() and absf(c.x) < 1.0e6 and absf(c.y) < 1.0e6 and is_finite(float(cmd[2])) and float(cmd[2]) <= MAX_SPAN


## A shape's commands, gathered while it is built (one public call) and handed to the overlays in one push (_flush):
## each command pushed alone cost ~8 us of lookups (tell_perf_probe).
static var _buf: Array = []


static func _emit(_ci: CanvasItem, cmd: Array) -> void:
	_buf.append(cmd)


## Moves the gathered commands to world space and queues them: the washes and rims above the night (cut out under the
## bodies: a fill over the actors would wash out a tall body in its own zone, the Keeper in his slam ring), the spill
## on the world's ground layer under every actor; painted straight onto `ci` when no layer can exist.
static func _flush(ci: CanvasItem) -> void:
	if _buf.is_empty():
		return
	var cmds: Array = _buf
	_buf = []
	var cid: int = ci.get_instance_id()
	var fr: int = Engine.get_process_frames()
	if cid != _xf_id or fr != _xf_frame:
		_xf_id = cid
		_xf_frame = fr
		_xf = ci.get_global_transform()
		_xf.origin = _xf.origin.round() # whole-pixel origin, as the sprites are snapped: the rasterized edges never shimmer
	var xf: Transform2D = _xf
	var sc: float = absf(xf.get_scale().x)
	if not LxTellOverlay.has_layer(ci): # no world to paint in (tools, tests): straight onto the owner, in its own space
		for cmd: Variant in cmds:
			if int((cmd as Array)[0]) != K_CLIP and _sane(cmd as Array):
				paint(ci, cmd as Array)
		return
	var above: Array = []
	var ground: Array = []
	for cv: Variant in cmds:
		var cmd: Array = cv as Array
		var k: int = int(cmd[0])
		if k == K_CLIP: # body boxes are world space already; only the layer above the night clips
			above.append(cmd)
			continue
		if not _sane(cmd): # never paint a broken shape (an unset target at INF): drop it, say so once per kind
			var who: String = str(ci.get("kind")) if ci.get("kind") != null else ci.get_class()
			if not _warned.has(who):
				_warned[who] = true
				push_warning("LxTellFx: dropped a danger shape with a non-finite or huge point from %s (%s)" % [who, str(cmd[1]).left(80)])
			continue
		if k == K_POLY or k == K_LINE or k == K_GPOLY:
			cmd[1] = xf * (cmd[1] as PackedVector2Array)
		else:
			cmd[1] = xf * (cmd[1] as Vector2)
			cmd[2] = float(cmd[2]) * sc
			if k == K_DISC or k == K_GDISC:
				cmd[3] = float(cmd[3]) * sc
		if k == K_GPOLY or k == K_GDISC or ((k == K_LINE or k == K_CIRC) and (int(cmd[3]) & F_GROUND) != 0):
			ground.append(cmd)
		else:
			above.append(cmd)
	LxTellOverlay.push_many(ci, above, ground)


## Paints one command onto `ci` (in `ci`'s own space), for a shape no overlay can take: LxTellPaint (one GPU primitive
## per row; dithered rows drawn solid at half strength here).
static func paint(ci: CanvasItem, cmd: Array) -> void:
	LxTellPaint.paint(ci, cmd)
