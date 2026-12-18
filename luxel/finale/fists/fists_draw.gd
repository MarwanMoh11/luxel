class_name LxFistsDraw
extends RefCounted
## Wick's body while the lantern is lost, and the marks his chain leaves (LxFists). Called from LxWickCloak._body (the
## one place wick_fx.gd draws his sprite) while LxFists.drawing(wick): the sheet's chain rows (chain_idle,
## chain_walk, bare_dash), the swings (lash_a, lash_b, lash_c, wrap, yank) and any pose another stage asks for
## (brace, hang, crawl, rise, reunite, catch_pip, fly...). Even at rest the chain itself is drawn here from the hand
## point stored in the frame's `emit` (LxFistsChain). Every mark is whole game-pixel rects (no hairlines on the big
## canvas: DEMO_STANDARDS PIXTELLS); gold and cream are Wick's own colours, a lime fleck is Pip's light.

const PAL: Dictionary = LxPalette.PAL
const CHEST: Vector2 = Vector2(0.0, -6.0)


static func body(sheet: LxSpriteSheet, w: LxWick, origin: Vector2, clock_t: float, mod: Color, dscale: Vector2) -> bool:
	var s: LxFistsState = LxFists.st(w)
	var anim: String = ""
	var t: float = clock_t
	if s.pose_t < s.pose_len and not s.pose_anim.is_empty():
		anim = s.pose_anim
		t = s.pose_t
		if LxBrainDraw.is_one_shot(sheet, anim):
			t *= LxBrainDraw.anim_len(sheet, anim) / s.pose_len
	elif LxFists.active():
		var cur: Array = LxFists.current_anim(w)
		if not str(cur[0]).is_empty() and sheet.animations.has(str(cur[0])):
			anim = str(cur[0])
			t = float(cur[1]) * LxBrainDraw.anim_len(sheet, anim)
		elif w.is_dashing():
			anim = "bare_dash"
			t = w.move_dash.dash_elapsed if w.move_dash != null else 0.0
		elif w.velocity.length() > 10.0:
			anim = "chain_walk" if sheet.animations.has("chain_walk") else "bare_walk"
		else:
			anim = "chain_idle" if sheet.animations.has("chain_idle") else "bare_idle"
	var path: Array[Vector2] = []
	var behind := false
	var holding := s.move == LxFists.Move.YANK and s.phase == LxFists.Phase.WIND
	var hot := s.move in [LxFists.Move.PARRY, LxFists.Move.PARRY_SNAP] and s.phase == LxFists.Phase.ACTIVE
	if LxFists.active() and s.pose_t >= s.pose_len:
		# The new walk has its own hop, already baked into the grip and feet.
		if anim == "chain_walk":
			t = w._walk_phase / 13.0
			origin.y += roundf(absf(sin(w._walk_phase)) * 2.0)
		s.hand = hand_point(sheet, w, origin, anim, t, dscale)
		path = LxFistsChain.shape(w, s, s.hand, t if anim == "chain_walk" else clock_t)
		if is_instance_valid(s.guard):
			s.guard.path = path
			s.guard.tint = mod
			s.guard.queue_redraw()
		behind = w.facing.y < -absf(w.facing.x) * 1.15 or w.is_dashing() or (s.phase == LxFists.Phase.WIND \
				and s.move in [LxFists.Move.LASH_C, LxFists.Move.WRAP])
		if is_instance_valid(s.guard):
			s.guard.behind = behind
		if behind:
			LxChainLinks.draw(w, path, not holding, mod, hot)
	var ok := not anim.is_empty() and sheet.animations.has(anim) and LxWickHurtBeat.draw_sprite(sheet, w, origin, anim, w.facing, t, mod, dscale)
	if not ok:
		ok = LxWickHurtBeat.draw_sprite(sheet, w, origin, "throw", w.facing, 1.0, mod, dscale)
	if not is_instance_valid(s.guard):
		if not behind:
			LxChainLinks.draw(w, path, not holding, mod, hot)
		marks(w, w, s)
	return ok


## Where the frame being drawn holds the chain (its `emit`, mirrored with the sprite), in Wick-local space.
static func hand_point(sheet: LxSpriteSheet, w: LxWick, origin: Vector2, anim: String, t: float, dscale: Vector2) -> Vector2:
	var fallback: Vector2 = origin + CHEST + w.facing * 5.0
	var av: Variant = sheet.animations.get(anim, null)
	if not (av is Dictionary):
		return fallback
	var dirs: Dictionary = (av as Dictionary).get("dirs", {}) as Dictionary
	var dk: String = "side"
	var flip: bool = w.facing.x < 0.0
	if absf(w.facing.y) > absf(w.facing.x) * 1.15:
		dk = "front" if w.facing.y >= 0.0 else "back"
		flip = false
	if not dirs.has(dk):
		return fallback
	var di: Dictionary = dirs[dk] as Dictionary
	var em: Array = di.get("emit", []) as Array
	var ms: Array = di.get("ms", []) as Array
	if em.is_empty():
		return fallback
	var i: int = LxSpriteSheet._pick_frame(em.size(), ms, t, bool((av as Dictionary).get("loop", true)))
	var e: Array = em[clampi(i, 0, em.size() - 1)] as Array
	return origin + Vector2(float(e[0]) * (-1.0 if flip else 1.0), float(e[1])) * dscale


static func _px(ci: CanvasItem, p: Vector2, col: Color, sz: float = 1.0) -> void:
	ci.draw_rect(Rect2((p - Vector2(sz, sz) * 0.5).round(), Vector2(sz, sz)), col)


static func marks(ci: CanvasItem, w: LxWick, s: LxFistsState) -> void:
	var fred: bool = LxHudFx.flash_reduced()
	var off: Vector2 = -w.global_position
	for f: Dictionary in s.fx:
		var u: float = clampf(float(f["t"]) / maxf(0.01, float(f["life"])), 0.0, 1.0)
		var p: Vector2 = (f["p"] as Vector2) + off
		var d: Vector2 = f["d"] as Vector2
		match str(f["k"]):
			"snag":
				if is_instance_valid(s.snag) and s.phase == LxFists.Phase.WIND:
					p = s.snag_pos + off
				_snag(ci, p, u, fred)
			"star": _star(ci, p, d, u, float(f["s"]), fred)
			"clank": _clank(ci, p, u)
			"shock": _shock(ci, p, d, u, fred)
			"dust": _dust(ci, p, d, u)


## The thrown end catching: a gold coil cinched round the point, popping out then tightening.
static func _snag(ci: CanvasItem, p: Vector2, u: float, fred: bool) -> void:
	var r: float = lerpf(6.0, 3.0, u) if not fred else 4.0
	var n: int = 10
	for i: int in range(n):
		var q: Vector2 = p + Vector2.from_angle(float(i) * TAU / float(n) + u * 2.0) * Vector2(r, r * 0.6)
		_px(ci, q, Color((PAL["gold"] if i % 2 == 0 else PAL["stone"]) as Color, 1.0 - u * 0.7), 2.0 if i % 2 == 0 else 1.0)


## Where the chain met a body: a four-armed star (cream; apricot under Reduced Flashes) and a short lime fleck.
static func _star(ci: CanvasItem, p: Vector2, d: Vector2, u: float, sz: float, fred: bool) -> void:
	var arm: float = roundf(lerpf(2.0, 5.0, minf(1.0, u * 3.0)) * sz)
	var col: Color = Color((PAL["apricot"] if fred else PAL["cream"]) as Color, 1.0 - u)
	_px(ci, p, col, 2.0 if u < 0.5 else 1.0)
	for k: int in range(1, int(arm) + 1):
		var fade: Color = Color(col, col.a * (1.0 - float(k) / (arm + 1.0)))
		_px(ci, p + Vector2(k, 0), fade)
		_px(ci, p - Vector2(k, 0), fade)
		_px(ci, p + Vector2(0, k), fade)
		_px(ci, p - Vector2(0, k), fade)
	if sz >= 1.0:
		var dg: float = roundf(arm * 0.6)
		for k2: int in range(1, int(dg) + 1):
			var c2: Color = Color(PAL["gold"] as Color, (1.0 - u) * 0.8)
			_px(ci, p + Vector2(k2, k2), c2)
			_px(ci, p + Vector2(-k2, k2), c2)
			_px(ci, p + Vector2(k2, -k2), c2)
			_px(ci, p + Vector2(-k2, -k2), c2)
	_px(ci, p + d * (arm + 2.0) + d.orthogonal() * 2.0, Color(PAL["lime"] as Color, 1.0 - u))


## A guarded blow: a dull grey knock that bounces back toward Wick.
static func _clank(ci: CanvasItem, p: Vector2, u: float) -> void:
	var col: Color = Color(PAL["stone"] as Color, 1.0 - u)
	_px(ci, p, col, 2.0)
	_px(ci, p + Vector2(-2, -2), col)
	_px(ci, p + Vector2(2, -2), col)
	_px(ci, p + Vector2(-2, 2), Color(PAL["mauve"] as Color, 1.0 - u))
	_px(ci, p + Vector2(2, 2), Color(PAL["mauve"] as Color, 1.0 - u))


## A fan of hot filings cast forward by the heavy link. Each one falls
## under gravity and leaves a short, stepped streak along its actual path.
static func _shock(ci: CanvasItem, p: Vector2, d: Vector2, u: float, fred: bool) -> void:
	for i: int in range(-2, 3, 2 if fred else 1):
		var v := d.rotated(i * 0.61) * (13.0 + absi(i) * 3.0)
		var tip := p + v * sqrt(u) + Vector2(0, u * u * 6.0)
		var tail := v.normalized() * (1.0 - u)
		for k: int in (2 if fred else 4):
			var c: Color = PAL["gold"] if k == 0 and not fred else PAL["apricot"]
			_px(ci, tip - tail * k, Color(c, (1.0 - u) * (1.0 - k * 0.24)), 2.0 if k == 0 else 1.0)


## Dust kicked back from his planted feet as he throws his weight.
static func _dust(ci: CanvasItem, p: Vector2, d: Vector2, u: float) -> void:
	for i: int in range(4):
		var q: Vector2 = p + d * (3.0 + u * 8.0 + float(i) * 1.5) + d.orthogonal() * float(i - 2) * 2.0 + Vector2(0.0, -u * 3.0)
		_px(ci, q, Color((PAL["stone"] if i % 2 == 0 else PAL["mauve"]) as Color, (1.0 - u) * 0.7), 2.0 if i % 2 == 0 else 1.0)
