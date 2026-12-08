extends RefCounted
## D11 KEEPREAD, one shape per attack (blind round 7, K1 #5: "three distinct boss attacks reuse nearly identical pink
## circles"). Every warning keeps its D10 zone (the wine fill and the solid rose reach, TELLS2); on top of it each move
## gets its own figure, so which move is coming reads at 1x without reading the circle's size:
##   rush  chevrons down the lane, flowing toward its end while it aims, frozen cream once it locks, ahead of him as he runs;
##   slam  the core cracked by eight spokes growing out from his feet; outward notches inside the shockwave's reach,
##         riding the travelling wave's front once it goes;
##   leap  a targeting reticle on the landing ring: four corner brackets closing in, a cross at the centre;
##   whirl three curved blades turning round him, faster as the tell runs and in the spin;
##   toll  sound arcs off both sides of his bell.
## In his local space, above the night (LxTellFx's overlay), cut out under the bodies. Rose while it aims, cream locked
## (danger stays wine/rose; gold is Wick's). Drawing only: extents, timings and hits are the moves' (moves.gd, aoe.gd).

const PAL: Dictionary = LxEnemyBrain.PAL
const S := LxEnemyBrain.State
const MovesScript := preload("res://luxel/enemies/curfew_keeper/moves.gd")
const FxScript := preload("res://luxel/enemies/curfew_keeper/draw_fx.gd")
const CHEV_GAP: float = 13.0
const CHEV_HALF: float = 7.0
const RING_BAND: float = 7.0


static func c(key: String, a: float = 1.0) -> Color: return Color(PAL[key] as Color, a)


static func draw(k: LxCurfewKeeperBrain, o: Vector2, clk: float) -> void:
	if not LxKeepRead.enabled() or k.moves == null:
		return
	var mv: RefCounted = k.moves
	var st: int = k.state
	var atk: String = str(mv.get("atk"))
	var fred: bool = LxHudFx.flash_reduced()
	var aoe: RefCounted = mv.get("aoe") as RefCounted
	if st != S.TELL and st != S.COMMIT and (aoe == null or (aoe.get("rings") as Array).is_empty()):
		return # nothing to add: never push an empty list (it would read as a tell to the overlay)
	LxTellFx._clip_to_body(k)
	if st == S.TELL or st == S.COMMIT:
		var u: float = float(mv.call("progress", k)) if st == S.TELL else 1.0
		var lk: bool = bool(mv.get("locked")) or st == S.COMMIT
		match atk:
			"rush": _rush(k, mv, o, u, lk, clk, fred)
			"slam": if st == S.TELL: _slam(u, u >= 0.8, k) # centred: no aim lock, cream as its zone turns
			"leap": _leap(k, mv, o, u if st == S.TELL else 1.0, lk or u >= 0.8)
			"whirl": _whirl(k, u, lk or u >= 0.8, clk, st == S.COMMIT, fred)
			"toll": if st == S.TELL: _toll(k, u, clk, fred)
	_wave_notches(k, o, aoe)
	LxTellFx._flush(k)


static func _seg(k: CanvasItem, a: Vector2, b: Vector2, col: Color) -> void:
	LxTellFx._emit(k, [LxTellFx.K_LINE, PackedVector2Array([a + Vector2(0.0, 1.0), b + Vector2(0.0, 1.0)]), false, 0, c("void", 0.8 * col.a)])
	LxTellFx._emit(k, [LxTellFx.K_LINE, PackedVector2Array([a, b]), false, 0, col])


## A ">" at distance t along `dir` from `a`: the tip ahead, the arms back and out.
static func _chev(k: CanvasItem, a: Vector2, dir: Vector2, t: float, hw: float, depth: float, col: Color) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var tip: Vector2 = (a + dir * (t + depth)).round()
	_seg(k, (a + dir * t + perp * hw).round(), tip, col)
	_seg(k, (a + dir * t - perp * hw).round(), tip, col)


static func _rush(k: LxCurfewKeeperBrain, mv: RefCounted, o: Vector2, u: float, lk: bool, clk: float, fred: bool) -> void:
	var pt: Variant = mv.get("paint_to")
	var b: Vector2 = ((pt as Vector2) if pt is Vector2 else (mv.get("run_to") as Vector2)) + o
	var ln: float = b.length()
	if ln < 14.0 or ln > LxTellFx.MAX_SPAN:
		return
	var dir: Vector2 = b / ln
	var running: bool = k.state == S.COMMIT
	if running and not bool(mv.call("is_rushing")):
		return
	var flow: float = 0.0 if (lk or fred) else fmod(clk * 26.0, CHEV_GAP)
	var reach: float = ln if (lk or running) else ln * clampf(0.25 + u, 0.0, 1.0)
	var t: float = 10.0 + flow
	while t < reach - 6.0:
		var a: float = 1.0 if not running else lerpf(0.95, 0.5, float(mv.call("progress", k)))
		_chev(k, Vector2.ZERO, dir, t, CHEV_HALF, 5.0, c("cream", a) if lk else c("rose", 0.95))
		t += CHEV_GAP


static func _slam(u: float, lk: bool, k: LxCurfewKeeperBrain) -> void:
	var core: float = float((MovesScript.ATTACKS["slam"] as Dictionary)["r"]) - 3.0
	var r1: float = lerpf(14.0, core, clampf(u * 1.25, 0.0, 1.0))
	var col: Color = c("cream") if lk else c("rose", 0.95)
	for i: int in range(8):
		var ang: float = TAU * float(i) / 8.0 + 0.39
		var d := Vector2.from_angle(ang)
		var side := Vector2(-d.y, d.x) * (2.0 if i % 2 == 0 else -2.0)
		var p0: Vector2 = (d * 12.0).round()
		var pm: Vector2 = (d * lerpf(12.0, r1, 0.5) + side).round()
		var p1: Vector2 = (d * r1).round()
		_seg(k, p0, pm, col)
		_seg(k, pm, p1, col)
		if r1 > core - 1.0: # the crack forks at the rim
			_seg(k, p1, (p1 - d * 5.0 + side * 2.0).round(), col)
	var reach: float = float((MovesScript.ATTACKS["slam"] as Dictionary)["ring"]) + RING_BAND - 1.0
	for i: int in range(12): # the shockwave to come: notches pointing out, just inside its reach
		var d2 := Vector2.from_angle(TAU * float(i) / 12.0 + 0.13)
		var tg := Vector2(-d2.y, d2.x)
		var tip: Vector2 = (d2 * (reach - 3.0)).round()
		var bk: Vector2 = d2 * (reach - 8.0)
		var nc: Color = c("cream", 0.9) if lk else c("rose", 0.55 + 0.4 * u)
		_seg(k, (bk + tg * 3.0).round(), tip, nc)
		_seg(k, (bk - tg * 3.0).round(), tip, nc)


static func _leap(k: LxCurfewKeeperBrain, mv: RefCounted, o: Vector2, u: float, lk: bool) -> void:
	var tp: Vector2 = ((mv.get("target") as Vector2) + o).round()
	if not tp.is_finite() or tp.length() > LxTellFx.MAX_SPAN:
		return
	var r: float = float((MovesScript.ATTACKS["leap"] as Dictionary)["r"])
	var hs: float = roundf(lerpf(r * 1.15, r * 0.72, clampf(u / 0.8, 0.0, 1.0)))
	var arm: float = 8.0
	var col: Color = c("cream") if lk else c("rose", 0.95)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var cn: Vector2 = tp + Vector2(sx * hs, sy * hs * 0.75) # the ground is foreshortened like his rings are not: kept square-ish
			_seg(k, cn, cn + Vector2(-sx * arm, 0.0), col)
			_seg(k, cn, cn + Vector2(0.0, -sy * arm * 0.75).round(), col)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		_seg(k, tp + d * 9.0, tp + d * 14.0, col)


static func _whirl(k: LxCurfewKeeperBrain, u: float, lk: bool, clk: float, spinning: bool, fred: bool) -> void:
	var r: float = float((MovesScript.ATTACKS["whirl"] as Dictionary)["r"]) - 6.0
	var sd: float = signf(MovesScript.WHIRL_SPIN)
	var spd: float = 9.0 if spinning else lerpf(1.2, 5.0, u)
	var base: float = 0.0 if fred and not spinning else sd * clk * spd + k.facing
	var col: Color = c("cream", 0.9) if (lk and not spinning) else c("rose", 0.95)
	for i: int in range(3):
		var a0: float = base + TAU * float(i) / 3.0
		var a1: float = a0 + sd * 0.95
		var pts := PackedVector2Array()
		var shd := PackedVector2Array()
		for j: int in range(9):
			var p: Vector2 = (Vector2.from_angle(lerpf(a0, a1, float(j) / 8.0)) * Vector2(r, r)).round()
			pts.append(p)
			shd.append(p + Vector2(0.0, 1.0))
		LxTellFx._emit(k, [LxTellFx.K_LINE, shd, false, 0, c("void", 0.8)])
		LxTellFx._emit(k, [LxTellFx.K_LINE, pts, false, 0, col])
		var tip: Vector2 = pts[8]
		var tang: Vector2 = Vector2.from_angle(a1 + sd * PI * 0.5)
		var rad: Vector2 = Vector2.from_angle(a1)
		_seg(k, (tip - tang * 5.0 + rad * 4.0).round(), tip, col) # the blade's barb: an arrowhead in the spin's way
		_seg(k, (tip - tang * 5.0 - rad * 4.0).round(), tip, col)


static func _toll(k: LxCurfewKeeperBrain, u: float, clk: float, fred: bool) -> void:
	var head: Vector2 = LxCurfewKeeperBrain.DrawScript.point("head_top", k.facing)
	if not head.is_finite():
		head = Vector2(0.0, -52.0)
	var ctr: Vector2 = (head + Vector2(0.0, 12.0)).round()
	var ph: float = 0.0 if fred else fmod(clk * 2.5, 1.0)
	for sx: float in [-1.0, 1.0]:
		for i: int in range(3): # D11 round 2 (agy: "the toll remains a plain circle"): bigger, doubled, cream-cored arcs
			var rr: float = 16.0 + 7.0 * float(i) + 4.0 * ph
			var a: float = clampf(u * 1.6 - float(i) * 0.25, 0.0, 1.0)
			if a <= 0.0:
				continue
			var mid: float = 0.0 if sx > 0.0 else PI
			for row: Array in [[rr + 1.0, c("void", 0.8 * a)], [rr, c("rose", a)], [rr - 1.0, c("cream", a) if i == 0 else c("rose", a)]]:
				var pts := PackedVector2Array()
				for j: int in range(7):
					pts.append((ctr + Vector2.from_angle(mid + lerpf(-0.75, 0.75, float(j) / 6.0)) * float(row[0])).round())
				LxTellFx._emit(k, [LxTellFx.K_LINE, pts, false, 0, row[1] as Color])


## The travelling shockwave carries outward notches on its front (aoe.gd rings): "this goes out", not "this sits".
static func _wave_notches(k: LxCurfewKeeperBrain, o: Vector2, aoe: RefCounted) -> void:
	if aoe == null:
		return
	for rg: Dictionary in (aoe.get("rings") as Array):
		var cc: Vector2 = ((rg["c"] as Vector2) + o).round()
		var ro: float = roundf(float(rg["r"])) + RING_BAND
		if ro < 12.0 or ro > LxTellFx.MAX_SPAN * 0.5:
			continue
		for i: int in range(12):
			var d := Vector2.from_angle(TAU * float(i) / 12.0 + 0.13)
			var tg := Vector2(-d.y, d.x)
			var tip: Vector2 = (cc + d * (ro - 1.0)).round()
			var bk: Vector2 = cc + d * (ro - 6.0)
			_seg(k, (bk + tg * 3.0).round(), tip, c("cream", 0.9))
			_seg(k, (bk - tg * 3.0).round(), tip, c("cream", 0.9))
