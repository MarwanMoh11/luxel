class_name LxHitReactDraw
extends RefCounted
## LxHitReact's drawing (split out of hit_react.gd for the 600-line rule, D11 HITLAND; behaviour unchanged): the
## contact marks, chips, strips and a boss's generic battle cracks, in the reacting node's own space.

const PAL: Dictionary = LxPalette.PAL

static func draw(hr: LxHitReact) -> void:
	if hr.host == null or not is_instance_valid(hr.host):
		return
	var base: Vector2 = hr._base_pos()
	var fred: bool = LxHudFx.flash_reduced()
	var alive: bool = hr.host.state != LxEnemyBrain.State.DEAD and hr.host.hp > 0.001
	var stage: int = hr._damage_stage() if (alive and hr.host.visible) else 0
	if stage > 0 and LxHitReact.damage_mode(hr.host) == 0:
		# Cracks ride the body: draw them in the host's own (squashed, leaning) frame.
		hr.draw_set_transform_matrix(hr.transform.affine_inverse())
		_cracks(hr, stage, fred)
		hr.draw_set_transform_matrix(Transform2D.IDENTITY)
	for q: Dictionary in hr.parts:
		var k: String = str(q["k"])
		var a: float = clampf(float(q["life"]) / maxf(0.001, float(q["max"])), 0.0, 1.0)
		var col: Color = q["col"] as Color
		var p: Vector2 = (q["p"] as Vector2) - base
		var sz: float = float(q["sz"])
		match k:
			"ring":
				var r: float = lerpf(float(q["r0"]), float(q["r1"]), 1.0 - pow(a, 1.6))
				LxTellFx.arc(hr, p.round(), roundf(r), 0.0, TAU, col, a * (0.6 if fred else 0.9), 1.0)
			"star":
				var L: float = roundf(sz * (0.6 + 0.4 * a))
				var pr: Vector2 = p.round()
				for s: int in range(4): # a 1 px four-point glint, straight spokes (no diagonal jaggies)
					var sd: Vector2 = Vector2.from_angle(float(s) * PI * 0.5)
					hr.draw_line(pr + sd, (pr + sd * L).round(), Color(col, a), 1.0)
				hr.draw_rect(Rect2(pr, Vector2.ONE), Color(PAL["cream"] as Color, a))
			"spark":
				var v: Vector2 = q["v"] as Vector2
				var tail: Vector2 = v.normalized() * clampf(v.length() * 0.03, 1.0, 3.0) if v.length_squared() > 1.0 else Vector2.ZERO
				hr.draw_line(p.round(), (p - tail).round(), Color(col, a), 1.0)
			"chip":
				var cp: Vector2 = (p + Vector2(0.0, -float(q["z"]))).round()
				if float(q["z"]) > 0.5:
					hr.draw_rect(Rect2(p.round(), Vector2(sz, 1.0)), Color(PAL["void"] as Color, 0.35 * a))
				if q.has("tex"):
					_bit(hr, q, cp, a)
				else:
					hr.draw_rect(Rect2(cp, Vector2(sz, sz)), Color(col, minf(1.0, a * 2.0)))
			"strip":
				_strip(hr, q, p.round())
			"dust":
				var dr: float = roundf(lerpf(1.0, 4.0, 1.0 - a))
				hr.draw_circle(p.round(), dr, Color(col, 0.5 * a))
			"smoke":
				var sr: float = roundf(lerpf(1.0, 3.0, 1.0 - a))
				var sp: Vector2 = (p - Vector2(sr, sr) * 0.5).round()
				hr.draw_rect(Rect2(sp, Vector2(sr, sr)), Color(col, 0.4 * a))
			"ember":
				if fred or fmod(float(q["life"]) * 14.0, 1.0) < 0.7:
					hr.draw_rect(Rect2(p.round(), Vector2.ONE), Color(col, a))


static func _cracks(hr: LxHitReact, stage: int, fred: bool) -> void:
	# Glowing fissures: a hot core line with a dark lip, so they read on a light or a dark body.
	var c: Vector2 = hr.centre()
	var e: float = hr.extent()
	var n: int = 1 if stage == 1 else (2 if stage == 2 else 3) # wear, not a light show
	var core: Color = (PAL["apricot"] if stage == 1 else (PAL["coral"] if stage == 2 else PAL["gold"])) as Color
	var hot: Color = (PAL["gold"] if stage < 3 else PAL["cream"]) as Color
	var pulse: float = 0.85 if fred else (0.78 + 0.10 * absf(sin(hr.host.anim_t * 1.8)))
	for i: int in range(n):
		var p0: Vector2 = (c + hr._crack_spot(i % 4, e) * (0.8 if i < 4 else 0.3)).round()
		var ang: float = float((hr._seed * (i + 5) * 53) % 628) / 100.0
		var ln: float = 5.0 + float(stage) * 2.0 + float((hr._seed + i) % 3)
		var p1: Vector2 = (p0 + Vector2.from_angle(ang) * ln * 0.5).round()
		var p2: Vector2 = (p1 + Vector2.from_angle(ang + 0.8) * ln * 0.5).round()
		var lip: Vector2 = Vector2.from_angle(ang + PI * 0.5).round()
		for seg: Array in [[p0, p1], [p1, p2]]:
			hr.draw_line(seg[0] as Vector2 + lip, seg[1] as Vector2 + lip, PAL["void"] as Color, 1.0)
			hr.draw_line(seg[0] as Vector2, seg[1] as Vector2, Color(core, pulse), 1.0)
		hr.draw_rect(Rect2(p1, Vector2.ONE), Color(hot, pulse))
		if stage >= 2:
			var p3: Vector2 = (p1 + Vector2.from_angle(ang - 1.2) * (2.0 + float(stage))).round()
			hr.draw_line(p1 + lip, p3 + lip, PAL["void"] as Color, 1.0)
			hr.draw_line(p1, p3, Color(core, pulse * 0.9), 1.0)
		if stage >= 3:
			hr.draw_rect(Rect2(p2 - Vector2.ONE, Vector2(2.0, 2.0)), Color(hot, pulse * 0.85))


static func _strip(hr: LxHitReact, q: Dictionary, p: Vector2) -> void:
	var m: Dictionary = q["meta"] as Dictionary
	var fr: Array = m.get("frame", [40, 40]) as Array
	var an: Array = m.get("anchor", [0, 0]) as Array
	var ms: Array = m.get("ms", []) as Array
	var el: float = float(q["max"]) - float(q["life"])
	var fi: int = 0
	var acc: float = 0.0
	for i: int in range(ms.size()):
		acc += float(ms[i]) / 1000.0
		fi = i
		if el < acc:
			break
	if fi == 0 and bool(q["skip0"]):
		fi = 1
	var fw: float = float(fr[0])
	var fh: float = float(fr[1])
	var ax: float = float(an[0])
	var flip: bool = bool(q["flip"])
	var dst := Rect2(p.x - ax, p.y - float(an[1]), fw, fh)
	var src := Rect2(fw * float(fi), 0.0, fw, fh)
	if flip: # mirror about the contact point
		hr.draw_set_transform(Vector2(2.0 * p.x, 0.0), 0.0, Vector2(-1.0, 1.0))
	hr.draw_texture_rect_region(q["tex"] as Texture2D, dst, src)
	if flip:
		hr.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _bit(hr: LxHitReact, q: Dictionary, cp: Vector2, a: float) -> void:
	var b: Dictionary = q["bits"] as Dictionary
	var cell: float = float(b.get("cell", 8))
	var tf: int = int(b.get("tumble_frames", 2))
	var idx: int = int(q["bit"]) * tf + (int((float(q["max"]) - float(q["life"])) * 14.0) % tf if float(q["z"]) > 0.0 else 0)
	var src := Rect2(cell * float(idx), float(b.get("row_y", 0)), cell, cell)
	hr.draw_texture_rect_region(q["tex"] as Texture2D, Rect2(cp - Vector2(cell, cell) * 0.5, Vector2(cell, cell)), src, Color(1.0, 1.0, 1.0, minf(1.0, a * 2.0)))
