extends RefCounted
## The Curfew Keeper's Round 3 drawing (FRONTIER_GUARDIAN.md R3.4), in its local space: the telegraphs of the Bell
## Slam (core ring + the dashed reach of its shockwave), the Leap Smash (the landing ring where Wick stood, a
## dotted arc to it) and the Bell Whirl (its reach, the drift arrow in phase 2); the shockwave rings, ground scars,
## thrown debris and the whirl's pole blur. Palette colours only, pixel-snapped, integer strokes; flash_reduced
## drops every flicker. Tracking rims are dashed, locked rims solid (the same language as the rush lane).

const PAL: Dictionary = LxEnemyBrain.PAL
const S := LxEnemyBrain.State
const MovesScript := preload("res://luxel/enemies/curfew_keeper/moves.gd")
const FxScript := preload("res://luxel/enemies/curfew_keeper/draw_fx.gd")
const BODY_HOLE: float = 10.0 # no danger fill under his own feet: the creature is the tell (D4H)
const RING_BAND: float = 7.0 # a shockwave's hurting band each side (aoe.gd RING_BAND): the wave paints all of it


static func c(key: String) -> Color: return PAL[key] as Color


## Under the body: scars, the danger fills, the shockwave rings on the ground.
static func draw_under(k: LxCurfewKeeperBrain, o: Vector2, clk: float) -> void:
	var mv: RefCounted = k.moves
	if mv == null:
		return
	var aoe: RefCounted = mv.get("aoe") as RefCounted
	_draw_scars(k, o, aoe)
	var atk: String = str(mv.get("atk"))
	var st: int = k.state
	if st == S.TELL or st == S.COMMIT:
		var u: float = float(mv.call("progress", k)) if st == S.TELL else 1.0
		# D4H: the bold zones (LxTellFx, above the night); locked = its own aim lock. No fill under his body (hole).
		var lk: bool = bool(mv.get("locked")) or st == S.COMMIT
		match atk:
			"slam":
				if st == S.TELL: # one ring: the core that hurts on impact (46 px). D4L: the 99 px wine halo for the shockwave
					# is gone (blind round 3: stacked circles and a halo hid where the hurt ends); the wave paints its own band
					LxTellFx.zone_ring(k, Vector2.ZERO, 46.0, c("wine"), 1.0, u, u >= 0.8, BODY_HOLE) # centred on him: no aim to lock
			"leap":
				var tp: Vector2 = ((mv.get("target") as Vector2) + o).round()
				var lu: float = u if st == S.TELL else lerpf(0.75, 1.0, float(mv.call("progress", k)))
				LxTellFx.zone_ring(k, tp, 44.0, c("wine"), 1.0, lu, lk or lu >= 0.8)
			"whirl":
				if st == S.TELL:
					LxTellFx.zone_ring(k, Vector2.ZERO, 54.0, c("wine"), 1.0, u, u >= 0.8, BODY_HOLE)
					if k.phase >= 2: # where the whirl will carry him: a fainter band ahead
						var dir: Vector2 = Vector2.from_angle(float(mv.get("aim")) if bool(mv.get("locked")) else k.facing)
						LxTellFx.zone_lane(k, Vector2.ZERO, (dir * 49.0).round(), 54.0, c("wine"), 0.45, u * 0.6, false, 55.0)
				else: # D4L: the spin hurts all round him for its whole commit: its ring held lit, dimming as it spends
					LxTellFx.strike_ring(k, Vector2.ZERO, 54.0, lerpf(0.75, 0.45, float(mv.call("progress", k))), BODY_HOLE)
	_draw_rings(k, o, aoe, clk)


## After the body: crisp rims (so the coat never hides an edge), the leap arc, the whirl blur, the debris in air.
static func draw_over(k: LxCurfewKeeperBrain, o: Vector2, clk: float) -> void:
	var mv: RefCounted = k.moves
	if mv == null:
		return
	var fred: bool = LxHudFx.flash_reduced()
	var hi: bool = true # no strobe (D3_CLEAN): the colour turns once, on the lock
	var dv: Color = Color(c("void"), 0.85)
	var atk: String = str(mv.get("atk"))
	var st: int = k.state
	var locked: bool = bool(mv.get("locked"))
	if st == S.TELL or st == S.COMMIT:
		var u: float = float(mv.call("progress", k)) if st == S.TELL else 1.0
		var rim: Color = (c("cream") if (hi and u > 0.8) else c("rose")) if (locked or st == S.COMMIT) else c("rose") # Round 2: never gold
		match atk: # the danger rims are the zones' own edges now, above the body and the night (D4H): no second rim here
			"leap":
				var tp: Vector2 = ((mv.get("target") as Vector2) + o).round()
				var lrim: Color = rim if (locked or st == S.COMMIT) else c("rose")
				LxBossTelegraphFx._draw_pixel_rune_arc(k, tp, 6.0, 0.0, TAU, lrim, dv, 1.0, false)
				if st == S.TELL: _draw_arc_dots(k, Vector2.ZERO, tp, lrim, clk, fred)
			"whirl":
				if st == S.COMMIT: _draw_whirl_blur(k, fred)
			"slam":
				if st == S.TELL: _draw_slam_reach(k, u)
			"rush":
				if st == S.TELL and locked: _draw_lock_snap(k, mv, o)
	_draw_debris(k, o, aoe_of(mv))


## D6 (blind round 4: "his slam shows no outer reach"): where the shockwave's hurt ends (ring 100 px + its band). D10
## (blind round 6, K #1: the dashed edge faded in late and read fainter than the core, "takes a heart from a player who
## thought they were clear"): from the tell's first frame a SOLID max-reach outline (cream once locked) and a faint wash
## over the whole reach, a different fill from the core's solid blast disc; the wave's bright front then runs out to it.
static func _draw_slam_reach(k: LxCurfewKeeperBrain, u: float) -> void:
	LxTellFx._emit(k, [LxTellFx.K_DISC, Vector2.ZERO, _reach() - 2.0, 46.0, Color(c("wine"), 0.10)])
	_reach_ring(k, Vector2.ZERO, _reach(), 1.0, u >= 0.8)
	LxTellFx._flush(k)


## The max reach, solid: a dark row outside, a rose (cream once locked) row, a wine row inside.
static func _reach_ring(k: LxCurfewKeeperBrain, cc: Vector2, r: float, a: float, lit: bool) -> void:
	LxTellFx._emit(k, [LxTellFx.K_CIRC, cc, r + 1.0, 0, Color(c("void"), 0.75 * a)])
	LxTellFx._emit(k, [LxTellFx.K_CIRC, cc, r, 0, Color(c("cream") if lit else c("rose"), a)])
	LxTellFx._emit(k, [LxTellFx.K_CIRC, cc, r - 1.0, 0, Color(c("wine"), 0.85 * a)])


static func _reach() -> float:
	return roundf(float((MovesScript.ATTACKS["slam"] as Dictionary)["ring"]) + RING_BAND - 1.0)


## D6 (blind round 4: "each rush lane needs a lock snap"): the moment the rush locks, its lane's outline snaps in from
## 4 px wider to its edge in cream with a short cream wash, over 0.2 s. Visual only.
static func _draw_lock_snap(k: LxCurfewKeeperBrain, mv: RefCounted, o: Vector2) -> void:
	var ser: int = int(mv.get("serial"))
	if int(k.get_meta(&"lx_lock_ser", -1)) != ser:
		k.set_meta(&"lx_lock_ser", ser)
		k.set_meta(&"lx_lock_t", k.anim_t)
	var f: float = clampf((k.anim_t - float(k.get_meta(&"lx_lock_t", k.anim_t))) / 0.2, 0.0, 1.0)
	if f >= 1.0:
		return
	var b: Vector2 = ((mv.get("paint_to") as Vector2) + o).round() # D7: the painted lane's end (moves.gd)
	if b.length() < 2.0 or b.length() > LxTellFx.MAX_SPAN:
		return
	var hw: float = FxScript.LANE_HALF
	var e: float = 1.0 - (1.0 - f) * (1.0 - f)
	LxTellFx._emit(k, [LxTellFx.K_POLY, LxTellFx._pill(Vector2.ZERO, b, hw, true), Color(c("cream"), 0.30 * (1.0 - f))])
	LxTellFx._emit(k, [LxTellFx.K_LINE, LxTellFx._pill(Vector2.ZERO, b, hw + roundf(4.0 * (1.0 - e)), true), true, 0, Color(c("cream"), 1.0 - f * 0.8)])
	LxTellFx._flush(k)


## A continuous pixel circle (one dot per pixel of circumference, void shadow under it), solid or dashed 4 on /
## 3 off; the shared rune arc spaces its dots too far apart for rings this big.
static func ring(k: CanvasItem, ctr: Vector2, r: float, col: Color, thick: float, dashed: bool, phase: float) -> void:
	var n: int = clampi(int(TAU * r), 12, 720)
	var sh: Color = Color(c("void"), 0.8)
	var last := Vector2(INF, INF)
	for i: int in range(n):
		if dashed and (i + int(phase * 7.0)) % 7 >= 4:
			continue
		var p: Vector2 = (ctr + Vector2.from_angle(TAU * float(i) / float(n)) * r).round()
		if p == last:
			continue
		last = p
		k.draw_rect(Rect2(p + Vector2(0.0, 1.0), Vector2(thick, thick)), sh)
		k.draw_rect(Rect2(p, Vector2(thick, thick)), col)


static func aoe_of(mv: RefCounted) -> RefCounted:
	return mv.get("aoe") as RefCounted


## The leap's path: a dotted parabola from its feet to the landing ring.
static func _draw_arc_dots(k: LxCurfewKeeperBrain, a: Vector2, b: Vector2, col: Color, clk: float, fred: bool) -> void:
	var flow: float = fmod(clk * (1.0 if fred else 2.0), 1.0)
	for i: int in range(1, 9):
		var f: float = (float(i) - flow) / 9.0
		if f <= 0.02: continue
		var p: Vector2 = (a.lerp(b, f) + Vector2(0.0, -sin(PI * f) * 30.0)).round()
		k.draw_rect(Rect2(p - Vector2.ONE, Vector2(3.0, 3.0)), c("void"))
		k.draw_rect(Rect2(p, Vector2.ONE), col)


## The spinning pole: three trailing arcs at pole height, the snuffer cone's glint.
static func _draw_whirl_blur(k: LxCurfewKeeperBrain, fred: bool) -> void:
	var ctr := Vector2(0.0, -18.0)
	var a0: float = k.facing
	for i: int in range(3):
		var r: float = 30.0 + 8.0 * float(i)
		var col: Color = c(str((["rose", "wine", "dusk"] if fred else ["cream", "rose", "dusk"])[i])) # Round 2: a blow, never gold
		LxBossTelegraphFx._draw_pixel_rune_arc(k, ctr, r, a0 - 1.6 - 0.2 * float(i), a0, col, Color(c("void"), 0.6), 1.0, false)
	var tip: Vector2 = (ctr + Vector2.from_angle(a0) * 44.0).round()
	k.draw_rect(Rect2(tip - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), c("void"))
	k.draw_rect(Rect2(tip - Vector2.ONE, Vector2(2.0, 2.0)), c("rose"))


## Shockwave rings (aoe.gd: whoever stands in the band, RING_BAND each side of the front, takes the hit). D7 (blind
## round 5: "a strong inner fill but a weak outer edge"): the band's wash is weak, its OUTER edge (where the hurt
## reaches first) a solid 2-row rim, cream while fresh then rose, over a dark row; the inner edge a faint dotted tail;
## the dashed maximum reach stays painted until the wave gets there. Above the night, cut out under the bodies.
static func _draw_rings(k: LxCurfewKeeperBrain, o: Vector2, aoe: RefCounted, _clk: float) -> void:
	if aoe == null:
		return
	for r: Dictionary in (aoe.get("rings") as Array):
		var cc: Vector2 = ((r["c"] as Vector2) + o).round()
		var rad: float = roundf(float(r["r"]))
		var f: float = clampf((float(r["r"]) - float(r["r0"])) / maxf(1.0, float(r["r1"]) - float(r["r0"])), 0.0, 1.0)
		var ro: float = rad + RING_BAND
		var ri: float = maxf(0.0, rad - RING_BAND)
		var a: float = 1.0 - 0.35 * f
		if ro >= 3.0 and ro < LxTellFx.MAX_SPAN * 0.5:
			LxTellFx._clip_to_body(k)
			LxTellFx._emit(k, [LxTellFx.K_DISC, cc, ro - 2.0, ri, Color(c("wine"), 0.14 * a)])
			if ri >= 2.0:
				LxTellFx._emit(k, [LxTellFx.K_CIRC, cc, ri, LxTellFx.F_DOT, Color(c("rose"), 0.35 * a)])
			LxTellFx._emit(k, [LxTellFx.K_CIRC, cc, ro + 1.0, 0, Color(c("void"), 0.75 * a)])
			LxTellFx._emit(k, [LxTellFx.K_CIRC, cc, ro, 0, Color(c("cream") if f < 0.92 else c("rose"), a)]) # D10: one bright front all the way out
			LxTellFx._emit(k, [LxTellFx.K_CIRC, cc, ro - 1.0, 0, Color(c("rose"), 0.95 * a)])
			LxTellFx._emit(k, [LxTellFx.K_CIRC, cc, ro - 2.0, 0, Color(c("wine"), 0.8 * a)])
			if ro < _reach() - 3.0: # D10: the max reach stays solid until the bright front gets there
				_reach_ring(k, cc, _reach(), 1.0, false)
			LxTellFx._flush(k)
		for i: int in range(12):
			var d: Vector2 = Vector2.from_angle(TAU * float(i) / 12.0 + float(r["t"]) * 2.0)
			var p: Vector2 = (cc + d * (ro + 2.0) + Vector2(0.0, -3.0 - 4.0 * f)).round()
			k.draw_rect(Rect2(p, Vector2.ONE), c("stone") if i % 2 == 0 else c("mauve"))


static func _draw_scars(k: LxCurfewKeeperBrain, o: Vector2, aoe: RefCounted) -> void:
	if aoe == null:
		return
	for s: Dictionary in (aoe.get("scars") as Array):
		var f: float = clampf(float(s["t"]) / 1.9, 0.0, 1.0)
		if f > 0.85 and int(float(s["t"]) * 20.0) % 2 == 0: continue # dither out
		var cc: Vector2 = ((s["p"] as Vector2) + o).round()
		var r: float = float(s["r"])
		for i: int in range(6):
			var a: float = float(s["a"]) + TAU * float(i) / 6.0 + (0.25 if i % 2 == 0 else -0.2)
			var mid: Vector2 = cc + Vector2.from_angle(a) * r * 0.55 + Vector2.from_angle(a + 1.2) * 3.0
			var end: Vector2 = cc + Vector2.from_angle(a + 0.15) * r * (0.8 + 0.25 * float(i % 3))
			k.draw_line((cc + Vector2.from_angle(a) * 4.0).round(), mid.round(), c("void"), 1.0)
			k.draw_line(mid.round(), end.round(), c("night") if f < 0.5 else c("void"), 1.0)
		k.draw_rect(Rect2(cc - Vector2(3.0, 1.0), Vector2(6.0, 3.0)), c("void"))


static func _draw_debris(k: LxCurfewKeeperBrain, o: Vector2, aoe: RefCounted) -> void:
	if aoe == null:
		return
	for d: Dictionary in (aoe.get("debris") as Array):
		var gp: Vector2 = ((d["p"] as Vector2) + o).round()
		var z: float = float(d["z"])
		var sz: float = float(d["s"]) + 1.0
		if z > 1.0: k.draw_rect(Rect2(gp, Vector2(sz, 1.0)), Color(c("void"), 0.55)) # its shadow on the ground
		var p: Vector2 = gp + Vector2(0.0, -roundf(z))
		k.draw_rect(Rect2(p - Vector2.ONE, Vector2(sz + 2.0, sz + 2.0)), Color(c("void"), 0.8))
		k.draw_rect(Rect2(p, Vector2(sz, sz)), c(str(d["col"])))
