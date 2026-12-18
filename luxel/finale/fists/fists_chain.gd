class_name LxFistsChain
extends RefCounted
## The hands are on the pose sheet. The loose end follows the combat clock,
## including a true sweep through the same angles and reach as the damage
## rays. A wave of slack follows the wrist, then gravity takes over again.

const M := LxFists.Move
const P := LxFists.Phase
const PAL := LxPalette.PAL
const CHEST := Vector2(0, -6)


static func _side(s: LxFistsState) -> float:
	return 1.0 if s.dir.x >= 0.0 else -1.0


static func _sense(s: LxFistsState) -> float:
	return _side(s) * (-1.0 if s.move == M.LASH_B else 1.0)


static func sweep_angle(s: LxFistsState, u: float) -> float:
	if s.move not in [M.LASH_A, M.LASH_B, M.LASH_C]:
		return s.dir.angle()
	var half := deg_to_rad(float((LxFists.MOVES[s.move] as Array)[5]))
	var arc := smoothstep(0.0, 1.0, clampf(u, 0.0, 1.0))
	return s.dir.angle() + _sense(s) * half * (arc * 2.0 - 1.0)


## A quadratic bow plus a travelling reverse bend (the throw paying out).
static func span(a: Vector2, b: Vector2, belly: Vector2, wave: float = 0.0) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var cross := a.direction_to(b).orthogonal()
	for i: int in 13:
		var k := float(i) / 12.0
		var slack := k * (1.0 - k) * 4.0
		pts.append(a.lerp(b, k) + slack * (belly + cross * (2.0 * k - 1.0) * wave))
	return pts


static func _rest(w: LxWick, hand: Vector2, time: float) -> Array[Vector2]:
	var sign_x := signf(hand.x) if absf(hand.x) > 1.0 else 1.0
	# A planted end gathers into a J. The foot lifts, then the last link
	# skates after it. A leftward strafe reverses the drag independently of aim.
	var step := time * TAU / 0.42
	var speed := clampf(w.velocity.length() / LxWick.MOVE_SPEED, 0.0, 1.0)
	var lift := maxf(0.0, -sin(step + 0.15)) * speed
	var weight := Vector2(hand.x + sign_x * (7.0 + sin(time * TAU / 1.11) * 1.6), 0.0)
	weight.x -= w.velocity.x * 0.22
	weight.y -= 3.0 * lift + w.velocity.y * 0.034
	var curl := Vector2(-sign_x * 2.5, 3.0 + lift * 2.0)
	curl.x += speed * cos(step - 0.4) * 2.0
	return span(hand, weight, curl)


static func _guard(s: LxFistsState, hand: Vector2) -> Array[Vector2]:
	var snap := s.move == M.PARRY_SNAP
	var side := absf(s.dir.y) <= absf(s.dir.x) * 1.15
	var other := hand + Vector2(-_side(s), 10) if side else Vector2(-hand.x, hand.y)
	var strain := 1.0 - smoothstep(0.0, 0.085, s.move_t)
	var bow := -s.dir * (3.0 if snap else 1.5) * strain
	var path := span(other, hand, bow)
	# A short broken tail flicks above the high hand on the reversal.
	path.append(hand + other.direction_to(hand).rotated(_side(s) * (0.25 + strain)) * 5.0)
	return path


static func _wind(s: LxFistsState, hand: Vector2, u: float, reach: float) -> Array[Vector2]:
	var sense := _sense(s)
	var axis := Vector2.from_angle(sweep_angle(s, 0.0))
	var initial := Vector2(16.0 * signf(hand.x), 0)
	var apex := CHEST + axis * reach
	var thrown := s.move == M.WRAP
	if thrown:
		var back := -s.dir * (8.0 + 9.0 * u)
		var snap := smoothstep(0.60, 1.0, u)
		var tip := (hand + back + Vector2(0, 7 - 13 * u)).lerp(CHEST + s.dir * 12.0, snap)
		tip.y -= sin(PI * snap) * 14.0
		return span(hand, tip, Vector2(0, 5.0 - 11.0 * snap), 3.0)
	if s.move == M.LASH_B:
		initial = CHEST + axis * 32.0
	elif s.move == M.LASH_C:
		initial = CHEST + Vector2(_side(s) * 12.0, -19)
		var roll := smoothstep(0.0, 0.55, u)
		initial = initial.lerp(CHEST - s.dir * 25.0 + Vector2(0, -7), roll) - Vector2(0, 16.0 * sin(PI * roll))
		var lift := smoothstep(0.46, 1.0, u)
		var tip := initial.lerp(apex, lift) - Vector2(0, 22.0 * sin(PI * lift))
		return span(hand, tip, Vector2(-_side(s) * 3.0, 8.0 - 13.0 * lift), 5.0)
	var bend := axis.orthogonal() * sense * (4.5 * sin(PI * u))
	return span(hand, initial.lerp(apex, u * u), bend + Vector2(0, 4.0 * (1.0 - u)))


static func _recover(w: LxWick, s: LxFistsState, hand: Vector2, u: float, reach: float, time: float) -> Array[Vector2]:
	var rest := _rest(w, hand, time)
	var m := s.move
	var reel := smoothstep(0.04, 0.95, u)
	var finish := Vector2.from_angle(sweep_angle(s, 1.0))
	var last := CHEST + finish * reach
	var belly := Vector2(0, 8.0)
	if m == M.WRAP:
		last = CHEST + s.dir * s.tip_len
		belly = Vector2(0, 10.0) - finish.orthogonal() * sin(TAU * u) * 8.0
	elif m == M.YANK:
		last += Vector2(0, -6.0)
		belly = Vector2(0, -7.0)
	elif m == M.LASH_C:
		last += Vector2(0, -absf(sin(TAU * u)) * 7.0 * (1.0 - u))
	else:
		# The wrist checks first. The tip overtravels and then folds back.
		last = CHEST + finish.rotated(_sense(s) * 0.32 * sin(PI * u)) * reach
		belly = finish.orthogonal() * _sense(s) * 7.0
	var mix := sin(reel * PI)
	var tip := last.lerp(rest[-1], reel)
	var curl := (rest[6] - hand.lerp(rest[-1], 0.5)) * reel
	return span(hand, tip, belly * mix + curl, 9.0 * mix)


static func shape(w: LxWick, s: LxFistsState, hand: Vector2, time: float) -> Array[Vector2]:
	var m := s.move
	if m == M.NONE:
		if w.is_dashing():
			var dir := w.velocity.normalized() if w.velocity.length() > 1.0 else w.facing
			return span(hand, hand - dir * 26 + Vector2(0, 5), Vector2(0, -3), sin(time * 25) * 5)
		return _rest(w, hand, time)
	if m in [M.PARRY, M.PARRY_SNAP]:
		var held := _guard(s, hand)
		if s.phase == P.ACTIVE:
			return held
		var blend := smoothstep(0.0, 0.16, s.t)
		var rest := _rest(w, hand, time)
		return span(hand, held[0].lerp(rest[-1], blend), Vector2(0, 4.0 * blend))
	var spec: Array = LxFists.MOVES[m]
	var reach := float(spec[4])
	var u := clampf(s.t / float(spec[s.phase]), 0.0, 1.0)
	if s.phase == P.RECOVER:
		return _recover(w, s, hand, u, reach, time)
	if m == M.YANK:
		if s.phase == P.WIND:
			var target := s.snag_pos - w.global_position
			var slack := 1.0 - smoothstep(0.0, 0.10, s.t)
			return span(hand, target, Vector2(0, 3.5 * slack), -4.0 * slack)
		return span(hand, CHEST + s.dir * reach - Vector2(0, 6 * u), Vector2(0, -3.0 * u))
	if s.phase == P.WIND:
		return _wind(s, hand, u, reach)
	if m == M.WRAP:
		# The hook flies on the ray. The belly straightens as the weight
		# pulls the slack through from behind the wrist.
		var tip := CHEST + s.dir * maxf(s.tip_len, 15.0)
		var belly := Vector2(0, (1.0 - u) * 6.0)
		return span(hand, tip, belly, sin(TAU * u) * 12.0 * (1.0 - u))
	var axis := Vector2.from_angle(sweep_angle(s, u))
	var bow := -axis.orthogonal() * _sense(s) * 3.5 * sin(u * PI)
	return span(hand, CHEST + axis * reach, bow)


## A pair of tapered stepped smears follow the moving weight, then break up.
## No repeated strokes through the actor or full bright circle around him.
static func wake(ci: CanvasItem, s: LxFistsState, path: Array[Vector2], mod: Color) -> void:
	if s.phase == P.WIND or s.move in [M.NONE, M.PARRY, M.PARRY_SNAP] or path.is_empty():
		return
	var soft := LxHudFx.flash_reduced()
	var strength := 1.0 - clampf(s.t / 0.075, 0.0, 1.0) if s.phase == P.RECOVER else 1.0
	var spec: Array = LxFists.MOVES[s.move]
	var u := clampf(s.t / float(spec[1]), 0.0, 1.0) if s.phase == P.ACTIVE else 1.0
	if s.move in [M.WRAP, M.YANK]:
		if s.phase == P.ACTIVE:
			for i: int in (3 if soft else 6):
				var q := path[-1] - s.dir * (4 + i * 2) + s.dir.orthogonal() * (3 if i % 2 else -3)
				ci.draw_rect(Rect2(q.round(), Vector2.ONE), Color(PAL["gold"], (1.0 - i / 6.0) * 0.85) * mod)
		return
	if strength <= 0.0 or u <= 0.0:
		return
	var heavy := s.move == M.LASH_C
	var start := sweep_angle(s, maxf(0.0, u - (0.32 if soft else 0.52)))
	var finish := sweep_angle(s, u)
	var steps := ceili(absf(finish - start) * float(spec[4]))
	for i: int in steps:
		var k := float(i) / float(steps)
		var axis := Vector2.from_angle(lerpf(start, finish, k))
		var dist := float(spec[4]) - 2.0 * (1.0 - k)
		var p := CHEST + axis * dist
		var col: Color = PAL["gold"] if soft or k < 0.78 else PAL["cream"]
		ci.draw_rect(Rect2(p.round(), Vector2.ONE), Color(col, k * strength * (0.6 if soft else 1.0)) * mod)
		if not soft and k > 0.32:
			var q := (p - axis * (2.0 if heavy else 1.0)).round()
			ci.draw_rect(Rect2(q, Vector2.ONE * (2.0 if heavy else 1.0)), Color(PAL["apricot"], k * strength * 0.8) * mod)
		if not soft and i % 4 == 0 and k < 0.8:
			ci.draw_rect(Rect2((p - axis * 5.0).round(), Vector2.ONE), Color(PAL["gold"], strength * 0.72) * mod)
