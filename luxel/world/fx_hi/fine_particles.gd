class_name LxFineParticles
extends RefCounted
## Big screens D2 `-- fineparticles=1` (LxFxHi.fine_particles): LxAmbientLife's motes, embers, glows, twinkles,
## streaks, shooting stars, hit/impact sparks and shard orbs drawn at screen resolution on a linear child layer
## (LxFxHiLayer "FxHiFine"): unrounded positions (sparks and orbs blended between ticks with LxInterp, never snapped),
## soft round dots a little smaller than a game pixel with a faint halo, hair-thin streaks. Same particles, same counts,
## same colours and timing as the game-pixel drawing (LxAmbientLife._draw skips its own while this layer draws).
## LxAmbientAir's marks have their own fine path (_draw_marks(ci, true)).

const HALO_A: float = 0.30
const LINE_W: float = 0.32

## Particles drawn by the last call (fx_hi_check).
static var last_count: int = 0


static func sync(life: Node2D) -> void:
	LxFxHiLayer.ensure(life, "FxHiFine", LxFxHi.fine_on(), draw_life.bind(life))


static func draw_life(ci: CanvasItem, life: LxAmbientLife) -> void:
	if life == null or not is_instance_valid(life):
		return
	var dot: Texture2D = LxFxHi.dot()
	var k: float = LxFxHi.alpha_k()
	var clock: float = life._clock
	var relit_ow: bool = not life._is_dungeon and Lx.state != null and Lx.state.relit_islands.has(life._island_id)
	var cam_c: Vector2 = Lx.camera.global_position if (Lx.camera != null and is_instance_valid(Lx.camera)) else life._cam_center
	var n: int = 0
	for p: LxAmbientLife.Particle in life._items:
		var pt: Vector2 = p.pos + Vector2(0.5, 0.5)
		if Rect2(284.0, 0.0, 36.0, 15.0).has_point(p.pos.round() - cam_c + Vector2(160.0, 90.0)):
			continue
		n += 1
		match p.kind:
			LxAmbientLife.Kind.GLOW:
				var pulse: float = 0.5 + 0.5 * sin(clock * p.freq + p.phase)
				if pulse > (0.60 if relit_ow else 0.72):
					_star(ci, dot, pt, p.col, p.col2, 1.0)
				elif pulse > (0.06 if relit_ow else 0.10):
					_glint(ci, dot, pt, p.col2 if pulse > 0.28 else p.col, 0.66, 1.0)
			LxAmbientLife.Kind.FLAKE:
				var flat: bool = sin(clock * p.freq * 1.4 + p.phase) >= 0.0
				LxFxHi.blot(ci, dot, pt + (Vector2(0.5, 0.0) if flat else Vector2(0.0, 0.5)), Vector2(1.1, 0.6) if flat else Vector2(0.6, 1.1), p.col)
			LxAmbientLife.Kind.TWINKLE:
				var tw: float = maxf(0.0, sin(clock * p.freq + p.phase))
				tw *= tw
				if tw > 0.65:
					_star(ci, dot, pt, p.col, p.col2, 1.0)
				elif tw > 0.22:
					_glint(ci, dot, pt, p.col2, 0.62, 1.0)
			LxAmbientLife.Kind.STREAK:
				ci.draw_line(pt, pt + Vector2(2.0, -4.0), p.col, LINE_W, true)
			LxAmbientLife.Kind.MOTE:
				var sh: float = 0.5 + 0.5 * sin(clock * p.freq + p.phase)
				if sh > 0.28:
					LxFxHi.blot(ci, dot, pt + Vector2((p.size - 1.0) * 0.5, 0.0), Vector2(0.64 * p.size + 0.1, 0.58), p.col2 if sh > 0.78 else p.col)
			LxAmbientLife.Kind.SHOOT:
				var cyc: float = fposmod(clock + p.phase, p.freq)
				if cyc < 0.45:
					var tail: Vector2 = Vector2(8.0, 3.0) * sin((cyc / 0.45) * PI)
					if tail.length_squared() >= 1.0:
						ci.draw_line(pt, pt - tail, p.col, LINE_W, true)
					_glint(ci, dot, pt, p.col2, 0.5, k)
	for ob: Dictionary in life._shard_orbs:
		var op: Vector2 = LxInterpDraw.blend(ob.get("prev", ob["pos"]) as Vector2, ob["pos"] as Vector2) + Vector2(0.5, 0.5)
		var bright: bool = LxHudFx.flash_reduced() or fmod(float(ob["age"]) * 8.0, 1.0) < 0.55
		_star(ci, dot, op, LxPalette.PAL["gold"] as Color, LxPalette.PAL["cream"] if bright else LxPalette.PAL["apricot"], 1.0)
		n += 1
	for s: Dictionary in life._sparks:
		var u: float = clampf(float(s["age"]) / maxf(0.01, float(s["dur"])), 0.0, 1.0)
		var ramp: Array = LxAmbientLife.SPARK_RAMPS[clampi(int(s["ramp"]), 0, LxAmbientLife.SPARK_RAMPS.size() - 1)] as Array
		var col: Color = LxPalette.color(str(ramp[clampi(int(u * float(ramp.size())), 0, ramp.size() - 1)]))
		var s0: float = float(int(s["sz"]))
		var sz: float = lerpf(s0, 0.7, smoothstep(0.2, 1.0, u)) # the game-pixel spark steps 2 -> 1 px; this shrinks smoothly
		var sp: Vector2 = LxInterpDraw.blend(s.get("prev", s["pos"]) as Vector2, s["pos"] as Vector2) + Vector2(0.5, 0.5)
		_glint(ci, dot, sp, col, 0.44 * sz + 0.16, k)
		n += 1
	last_count = n


## LxBoltFx's trail embers (one gated line in bolt_fx.gd): true = drawn here, finer and unrounded; false = today's
## pixel block. The bolt layer draws only rects, so turning its filter linear changes nothing else it draws.
static func bolt_ember(ci: CanvasItem, p: Vector2, size: int, col: Color) -> bool:
	if not LxFxHi.fine_on():
		return false
	if ci.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR:
		ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var clip: Variant = ci.get("_clip")
	if bool(ci.get("_clip_on")) and clip is Rect2 and (clip as Rect2).has_point(p):
		return true # over Wick's body: cut, as the pixel trail is
	_glint(ci, LxFxHi.dot(), p + Vector2(0.5, 0.5), col, 0.40 * float(size) + 0.14, 1.0)
	return true


## A soft dot with a faint halo of the same colour.
static func _glint(ci: CanvasItem, dot: Texture2D, p: Vector2, col: Color, r: float, k: float) -> void:
	LxFxHi.blot(ci, dot, p, Vector2(r, r) * 2.6, Color(col, col.a * HALO_A * k))
	LxFxHi.blot(ci, dot, p, Vector2(r, r), col)


## The game-pixel cross (3 px arms, bright core) as a fine four-point star.
static func _star(ci: CanvasItem, dot: Texture2D, p: Vector2, arm: Color, core: Color, k: float) -> void:
	ci.draw_line(p - Vector2(1.5, 0.0), p + Vector2(1.5, 0.0), arm, LINE_W, true)
	ci.draw_line(p - Vector2(0.0, 1.5), p + Vector2(0.0, 1.5), arm, LINE_W, true)
	_glint(ci, dot, p, core, 0.62, k)
