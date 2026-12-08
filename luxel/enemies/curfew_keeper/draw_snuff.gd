extends RefCounted
## The Snuffer's Pounce drawn (D10 POUNCE; D10_KEEPER_P2_DESIGN.md 3.3), in the Keeper's local space, every mark above
## the night (LxTellFx's overlay): the wine ring with a rose rim on the light (it follows the light, jumps with a short
## rose streak when the light leaves Wick's hand, turns cream at the lock 0.54 s before the landing), a rose thread from
## his eye to it; then the pin (gold leaking from under the cone, shorter as the count runs out, eight gold ticks going
## out one by one), the rip (the light bursting out, cream and gold) and the snuff (the rim flaring coral, smoke; a
## wisp over Wick's dark lantern while the lock runs). Danger is wine/rose, the lock cream, gold only Wick's light.
## Palette colours only, whole pixels, no flicker (flash_reduced drops the rip's flash).

const PAL: Dictionary = LxEnemyBrain.PAL
const S := LxEnemyBrain.State
const RING_R: float = 44.0


static func c(key: String, a: float = 1.0) -> Color: return Color(PAL[key] as Color, a)


static func _sn(k: LxCurfewKeeperBrain) -> RefCounted:
	return k.moves.get("snuff") as RefCounted if k.moves != null else null


## Under the body: the danger ring on the light (the tell and the air).
static func draw_under(k: LxCurfewKeeperBrain, o: Vector2) -> void:
	var sn: RefCounted = _sn(k)
	if sn == null or str(k.moves.get("atk")) != "snuff":
		return
	var stage: String = str(sn.get("stage"))
	if not (k.state == S.TELL or (k.state == S.COMMIT and stage == "air")):
		return
	var mv: RefCounted = k.moves
	var u: float = float(mv.call("progress", k)) if k.state == S.TELL else lerpf(0.75, 1.0, float(mv.call("progress", k)))
	var tp: Vector2 = ((mv.get("target") as Vector2) + o).round()
	LxTellFx.zone_ring(k, tp, RING_R, c("wine"), 1.0, u, bool(mv.get("locked")) or k.state == S.COMMIT or u >= 0.8)


## Over the body: the centre mark, the eye thread, the jump streak; the pin's leak; the rip and the snuff.
static func draw_over(k: LxCurfewKeeperBrain, o: Vector2) -> void:
	var sn: RefCounted = _sn(k)
	if sn == null:
		return
	var mv: RefCounted = k.moves
	var fred: bool = LxHudFx.flash_reduced()
	var stage: String = str(sn.get("stage"))
	var mine: bool = str(mv.get("atk")) == "snuff"
	if mine and (k.state == S.TELL or (k.state == S.COMMIT and stage == "air")):
		var lk: bool = bool(mv.get("locked")) or k.state == S.COMMIT
		var tp: Vector2 = ((mv.get("target") as Vector2) + o).round()
		var rim: Color = c("cream") if lk else c("rose")
		if LxKeepRead.enabled() and lk: _stamp(k, mv, tp, str(sn.get("light")) == "held")
		else: LxBossTelegraphFx._draw_pixel_rune_arc(k, tp, 6.0, 0.0, TAU, rim, c("void", 0.85), 1.0, false)
		if k.state == S.TELL:
			_thread(k, tp, rim)
			if float(sn.get("jump_t")) < 0.12: # the light left Wick's hand: the ring streaks after it (2 px)
				var jf: Vector2 = ((sn.get("jump_from") as Vector2) + o).round()
				LxTellFx._emit(k, [LxTellFx.K_LINE, PackedVector2Array([jf + Vector2(0, 1), tp + Vector2(0, 1)]), false, 0, c("void", 0.8)])
				LxTellFx._emit(k, [LxTellFx.K_LINE, PackedVector2Array([jf, tp]), false, 0, c("rose")])
	if mine and k.state == S.COMMIT and stage == "pin":
		_leak(k, 1.0 - clampf(k.state_timer / maxf(float(sn.get("pin_len")), 0.01), 0.0, 1.0))
	var ft: float = float(sn.get("fx_t"))
	var at: Vector2 = ((sn.get("fx_at") as Vector2) + o).round()
	match str(sn.get("fx_kind")):
		"rip": if ft < 0.40: _rip(k, at, ft / 0.40, fred)
		"snuff": if ft < 1.10: _smoke(k, at, ft / 1.10)
	var w: LxWick = k.real_wick()
	if w != null and w.has_meta(&"lx_snuff_left"): # the dark lantern smokes in Wick's hand while the lock runs
		_wisp(k, (w.global_position + o + Vector2(3.0, -10.0)).round(), k.anim_t)
	LxTellFx._flush(k)


## A dashed rose thread (3 on, 2 off) from his eye to the light, on a dark underline.
static func _thread(k: LxCurfewKeeperBrain, tp: Vector2, col: Color) -> void:
	var eye: Vector2 = LxCurfewKeeperBrain.DrawScript.point("eye", k.facing)
	if not eye.is_finite():
		eye = LxCurfewKeeperBrain.DrawScript.point("head_top", k.facing) + Vector2(0.0, 12.0)
	if not eye.is_finite():
		return
	var a: Vector2 = eye.round()
	var ln: float = a.distance_to(tp)
	if ln < 8.0:
		return
	var d: Vector2 = (tp - a) / ln
	var t: float = 4.0
	while t < ln - 6.0:
		var p0: Vector2 = (a + d * t).round()
		var p1: Vector2 = (a + d * minf(t + 3.0, ln - 6.0)).round()
		LxTellFx._emit(k, [LxTellFx.K_LINE, PackedVector2Array([p0 + Vector2(0, 1), p1 + Vector2(0, 1)]), false, 0, c("void", 0.7)])
		LxTellFx._emit(k, [LxTellFx.K_LINE, PackedVector2Array([p0, p1]), false, 0, col])
		t += 5.0


## The pinned light: gold leaking from under the cone, shorter as the pin runs out, and a ring of eight gold ticks
## round the cone's mouth that go out one by one (the count, no number).
static func _leak(k: LxCurfewKeeperBrain, f: float) -> void:
	var cp: Vector2 = LxCurfewKeeperBrain.DrawScript.point("cone_pin", k.facing)
	if not cp.is_finite():
		cp = Vector2.ZERO
	cp = cp.round()
	LxTellFx._emit(k, [LxTellFx.K_DISC, cp, lerpf(11.0, 5.0, f), 0.0, c("gold", lerpf(0.55, 0.25, f))])
	LxTellFx._emit(k, [LxTellFx.K_DISC, cp, lerpf(5.0, 2.0, f), 0.0, c("cream", lerpf(0.8, 0.35, f))])
	var ln: float = lerpf(16.0, 4.0, f)
	for i: int in range(7):
		var ang: float = PI * (0.0 + float(i) / 6.0) # a fan along the ground under the rim (left to right)
		var dv: Vector2 = Vector2(cos(ang), sin(ang) * 0.5)
		var p0: Vector2 = (cp + dv * 5.0).round()
		var p1: Vector2 = (cp + dv * (5.0 + ln)).round()
		LxTellFx._emit(k, [LxTellFx.K_LINE, PackedVector2Array([p0 + Vector2(0, 1), p1 + Vector2(0, 1)]), false, 0, c("apricot")])
		LxTellFx._emit(k, [LxTellFx.K_LINE, PackedVector2Array([p0, p1]), false, 0, c("gold")])
	if LxKeepRead.enabled():
		_countdown(k, cp, f)
		return
	var lit: int = 8 - int(floorf(f * 8.0))
	for i: int in range(8):
		var ang2: float = TAU * float(i) / 8.0 - PI * 0.5
		var tq: Vector2 = (cp + Vector2(cos(ang2) * 18.0, sin(ang2) * 9.0)).round()
		LxTellFx._emit(k, [LxTellFx.K_DISC, tq, 2.5, 0.0, c("void", 0.85)])
		LxTellFx._emit(k, [LxTellFx.K_DISC, tq, 1.5, 0.0, c("gold") if i < lit else c("dusk")])


## The light bursts out through him: a cream flash, then gold and cream rays running out.
static func _rip(k: LxCurfewKeeperBrain, at: Vector2, f: float, fred: bool) -> void:
	if f < 0.2 and not fred:
		LxTellFx._emit(k, [LxTellFx.K_DISC, at, lerpf(8.0, 16.0, f / 0.2), 0.0, c("cream", 0.55)])
	var r0: float = lerpf(4.0, 18.0, f)
	var r1: float = lerpf(10.0, 30.0, f)
	for i: int in range(10):
		var ang: float = TAU * float(i) / 10.0 + 0.2
		var dv: Vector2 = Vector2(cos(ang), sin(ang) * 0.7)
		LxTellFx._emit(k, [LxTellFx.K_LINE, PackedVector2Array([(at + dv * r0).round(), (at + dv * r1).round()]), false, 0,
			c("cream" if i % 2 == 0 else "gold", 1.0 - f * 0.8)])


## Too late: the cone's rim flares coral, then smoke rises off the dead light.
static func _smoke(k: LxCurfewKeeperBrain, at: Vector2, f: float) -> void:
	if LxKeepRead.enabled(): # D11 (Codex: "hold an unlit lantern silhouette over the spot"): the light is out
		_dead(k, at, f)
		return
	if f < 0.18:
		LxTellFx._emit(k, [LxTellFx.K_CIRC, at, 8.0, 0, c("coral", 1.0 - f / 0.18)])
	for i: int in range(7):
		var ph: float = clampf(f * 1.3 - float(i) * 0.05, 0.0, 1.0)
		if ph <= 0.0 or ph >= 1.0:
			continue
		var p: Vector2 = (at + Vector2(sin(float(i) * 2.1 + ph * 4.0) * 6.0, -4.0 - ph * 30.0)).round()
		LxTellFx._emit(k, [LxTellFx.K_DISC, p, lerpf(2.5, 6.0, ph), 0.0, c("stone" if i % 2 == 0 else "mauve", 0.75 * (1.0 - ph))])


static func _wisp(k: LxCurfewKeeperBrain, p: Vector2, t: float) -> void:
	for i: int in range(2):
		var ph: float = fmod(t * 0.9 + float(i) * 0.5, 1.0)
		var q: Vector2 = (p + Vector2(sin(ph * 6.0 + float(i)) * 1.5, -ph * 9.0)).round()
		LxTellFx._emit(k, [LxTellFx.K_DISC, q, 1.5 + 1.5 * ph, 0.0, c("stone", 0.8 * (1.0 - ph))])


## D11 KEEPREAD (Codex on D10's clip: "the lock is the weakest read; stamp a lantern at the circle's centre the instant
## it locks"): his ring snaps in on the light and a lantern stamp pops over it (above Wick's head when the light is in
## his hand, so Wick's own cut-out never hides it), held to the landing.
static func _stamp(k: LxCurfewKeeperBrain, mv: RefCounted, tp: Vector2, held: bool) -> void:
	var ser: int = int(mv.get("serial"))
	if int(k.get_meta(&"lx_kr_lock_ser", -1)) != ser:
		k.set_meta(&"lx_kr_lock_ser", ser)
		k.set_meta(&"lx_kr_lock_t", k.anim_t)
	var f: float = clampf((k.anim_t - float(k.get_meta(&"lx_kr_lock_t", k.anim_t))) / 0.18, 0.0, 1.0)
	if f < 1.0:
		LxTellFx._emit(k, [LxTellFx.K_CIRC, tp, roundf(RING_R + 8.0 * (1.0 - f)), 0, c("cream", 1.0 - f * 0.7)])
	var at: Vector2 = tp + (Vector2(0.0, -34.0) if held else Vector2(0.0, -14.0))
	_lantern(k, at.round(), 2.0 if f >= 1.0 else roundf(lerpf(3.0, 2.0, f)), true, 1.0)
	_seg_d(k, at + Vector2(0.0, 12.0), tp + Vector2(0.0, -4.0 if not held else -24.0))


static func _seg_d(k: LxCurfewKeeperBrain, a: Vector2, b: Vector2) -> void:
	if a.distance_to(b) < 3.0:
		return
	LxTellFx._emit(k, [LxTellFx.K_LINE, PackedVector2Array([a.round() + Vector2(1, 0), b.round() + Vector2(1, 0)]), false, 0, c("void", 0.8)])
	LxTellFx._emit(k, [LxTellFx.K_LINE, PackedVector2Array([a.round(), b.round()]), false, 0, c("cream")])


## A lantern glyph (7 x 11 at scale 1) centred on `p`: lit = a cream cage on a dark outline with a gold flame (the
## light he is after); unlit = a dark cage, no flame (the light gone). `a` fades it.
static func _lantern(k: LxCurfewKeeperBrain, p: Vector2, sc: float, lit: bool, a: float) -> void:
	if a <= 0.01:
		return
	var lying: bool = false # (on its side it read as a battery icon: upright, dark, smoking)
	var parts: Array = [[2, 0, 3, 1], [1, 1, 1, 1], [5, 1, 1, 1], [1, 2, 5, 1], [1, 3, 1, 5], [5, 3, 1, 5], [0, 8, 7, 2]]
	for pass_i: int in range(2):
		for r: Array in parts:
			var rc: Rect2 = _part(p, r, sc, lying)
			if pass_i == 0: rc = rc.grow(1.0)
			var cl: Color = c("void", 0.9 * a) if pass_i == 0 else (c("cream", a) if lit else c("mauve", a))
			LxTellFx._emit(k, [LxTellFx.K_POLY, _rect(rc), cl])
	LxTellFx._emit(k, [LxTellFx.K_POLY, _rect(_part(p, [2, 3, 3, 5], sc, lying)), c("apricot", a) if lit else c("void", a)])
	if lit:
		LxTellFx._emit(k, [LxTellFx.K_POLY, _rect(_part(p, [3, 4, 1, 3], sc, lying)), c("gold", a)])
	else: # a cold glint on the dead glass
		LxTellFx._emit(k, [LxTellFx.K_POLY, _rect(_part(p, [2, 3, 1, 1], sc, lying)), c("stone", a)])


## One rect of the 7 x 11 lantern glyph about `p`, upright or lying on its side (top to the left).
static func _part(p: Vector2, r: Array, sc: float, lying: bool) -> Rect2:
	var x: float = float(r[0]); var y: float = float(r[1]); var w: float = float(r[2]); var h: float = float(r[3])
	if not lying:
		return Rect2(p - Vector2(3.5, 5.5) * sc + Vector2(x, y) * sc, Vector2(w, h) * sc).abs()
	return Rect2(p - Vector2(5.5, 3.5) * sc + Vector2(y, 7.0 - x - w) * sc, Vector2(h, w) * sc).abs()


static func _rect(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


## D11 KEEPREAD (Codex: "the pin countdown: a thick draining ring"): one thick gold ring round the pinned light, its
## arc draining clockwise from the top as the pin runs out, rose for the last third. Gold: it is Wick's light and his
## chance to tear it back; the colour turns as the chance goes. Replaces the eight small ticks.
static func _countdown(k: LxCurfewKeeperBrain, cp: Vector2, f: float) -> void:
	var left: float = clampf(1.0 - f, 0.0, 1.0)
	if left <= 0.0:
		return
	var r: float = 24.0
	var a0: float = -PI * 0.5
	var a1: float = a0 + TAU * left
	var n: int = maxi(3, int(TAU * r * left / 2.0))
	var hot: Color = c("rose") if left < 0.34 else c("gold")
	for row: Array in [[r + 2.0, c("void", 0.85)], [r - 2.0, c("void", 0.85)], [r + 1.0, hot], [r, c("cream") if left >= 0.34 else hot], [r - 1.0, hot]]:
		var pts := PackedVector2Array()
		for i: int in range(n + 1):
			pts.append((cp + Vector2.from_angle(lerpf(a0, a1, float(i) / float(n))) * float(row[0])).round())
		LxTellFx._emit(k, [LxTellFx.K_LINE, pts, false, 0, row[1] as Color])
	for i: int in range(int(ceil((1.0 - left) * TAU * r / 6.0))): # the spent part: a faint dark track, so the whole is read
		var aa: float = a1 + float(i) * 6.0 / r
		if aa > a0 + TAU: break
		LxTellFx._emit(k, [LxTellFx.K_POLY, _rect(Rect2((cp + Vector2.from_angle(aa) * r).round(), Vector2(1.0, 1.0))), c("dusk")])


## D11 round 2 (agy: "the snuff is a fleeting pale puff that blends into his gold ring"): a big dead lantern (3x) held
## in front of his feet, clear of his ring, for ~0.9 s, a dark plume pouring up off it, the rim's coral flare first.
static func _dead(k: LxCurfewKeeperBrain, at: Vector2, f: float) -> void:
	var p: Vector2 = (at + Vector2(0.0, 32.0)).round()
	if f < 0.18:
		LxTellFx._emit(k, [LxTellFx.K_CIRC, at, roundf(8.0 + 10.0 * f / 0.18), 0, c("coral", 1.0 - f / 0.18)])
	for i: int in range(10):
		var ph: float = clampf(f * 1.4 - float(i) * 0.06, 0.0, 1.0)
		if ph <= 0.0 or ph >= 1.0:
			continue
		var q: Vector2 = (p + Vector2(sin(float(i) * 2.3 + ph * 5.0) * 4.0 * ph, -17.0 - ph * 30.0)).round() # off its cap
		var r: float = lerpf(4.0, 10.0, ph)
		LxTellFx._emit(k, [LxTellFx.K_DISC, q, r + 1.0, 0.0, c("void", 0.7 * (1.0 - ph))])
		LxTellFx._emit(k, [LxTellFx.K_DISC, q, r, 0.0, c(["stone", "mauve", "stone"][i % 3], 0.95 * (1.0 - ph * 0.8))])
	_lantern(k, p, 3.0, false, 1.0 - clampf((f - 0.65) / 0.2, 0.0, 1.0))
