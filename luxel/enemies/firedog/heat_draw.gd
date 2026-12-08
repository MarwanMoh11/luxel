class_name LxFiredogHeatDraw
extends RefCounted
## D10 ENCOUNTERS round 2 (docs/fullgame/compete/work/D10_ENCOUNTERS.md): the Grate Hound shows WHY it is hot or cold,
## so a blind viewer reads the light rule at 1x (round 1's judge: "the hound just hunts the hero"). Drawing only: no
## brain number, timer or RNG is touched (state lives in metas on the foe, time comes from its anim_t).
## - While hot: flame tongues lick up off its back (more as it heats), and a 2 px apricot heat thread runs from the light
##   that heats it (Wick's lantern in hand or thrown, a lamp, a hearth) into its grate, ringed where it starts, its
##   dashes flowing toward the dog. Apricot/coral, never gold (gold is Wick's).
## - The moment it goes cold out of the light (not a quench: that has its own steam): a held ~0.6 s cool-down, the
##   flames sucked down into the grate, a hiss ring, a steam column, its last embers dropping and dying.
## `-- dogheat=0` draws the old look (A/B).

const PAL: Dictionary = LxEnemyBrain.PAL
const COOL_SECS: float = 0.6         ## the held cool-down
const SRC_EVERY: float = 0.15        ## s between re-finding the heat source (it raycasts)
const THREAD_MAX: float = 150.0      ## px: a source further away draws no thread
const GRATE: Vector2 = Vector2(0.0, -8.0)  ## its belly grate above its feet (drawn body, front/side)
const FLAME_X: Array[float] = [-6.0, -2.0, 2.0, 6.0]
const STEAM: Array[Vector2] = [Vector2(-4.0, 0.0), Vector2(3.0, 1.0), Vector2(-1.0, -1.0), Vector2(5.0, 0.0),
	Vector2(-6.0, 1.0), Vector2(1.0, 0.0), Vector2(-3.0, -2.0), Vector2(4.0, -1.0)]
static var _on: int = -1


## Called by LxLightTieOverlay above the night (`ci` translated to the foe's feet; `c` = the drawn body's offset).
static func draw(f: LxFiredogBrain, ci: CanvasItem, c: Vector2) -> void:
	if _on < 0:
		_on = 0 if OS.get_cmdline_user_args().has("dogheat=0") else 1
	if _on == 0:
		return
	var hot: bool = f.is_hot()
	var awake: bool = not f.sleeping and f.state != LxEnemyBrain.State.DEAD
	var was: bool = bool(f.get_meta(&"lx_was_hot", hot))
	if was and not hot and awake and f.quenched_t <= 0.0:
		f.set_meta(&"lx_cool_t0", f.anim_t)
	f.set_meta(&"lx_was_hot", hot)
	if not awake:
		return
	if hot:
		_draw_flames(f, ci, c, f.heat)
		_draw_thread(f, ci, c)
	var ct: float = f.anim_t - float(f.get_meta(&"lx_cool_t0", -99.0))
	if ct >= 0.0 and ct < COOL_SECS and not hot:
		_draw_cooldown(f, ci, c, ct / COOL_SECS)


## The light that heats it, in world space (INF when none or too far). Cached a few times a second.
static func heat_source(f: LxFiredogBrain) -> Vector2:
	var at: float = float(f.get_meta(&"lx_src_t", -99.0))
	if f.anim_t - at < SRC_EVERY and f.has_meta(&"lx_src"):
		return f.get_meta(&"lx_src") as Vector2
	var src: Vector2 = _find_source(f)
	f.set_meta(&"lx_src_t", f.anim_t)
	f.set_meta(&"lx_src", src)
	return src


static func _find_source(f: LxFiredogBrain) -> Vector2:
	var h: LxFiredogHeat = f.heat_src
	if h == null:
		return Vector2.INF
	if h.lantern_heats and h.lantern_lights(f.pos):
		var st: int = f._get_lantern_state()
		var lp: Vector2 = (f._get_real_wick_pos() + Vector2(0.0, -6.0)) if st == 0 else f._get_lantern_pos()
		if lp.is_finite():
			return lp
	for s: Node in h.beam_srcs:
		if not is_instance_valid(s) or s.get("active") == false or not (s is Node2D):
			continue
		var m: String = "lights_point" if s.has_method("lights_point") else "beam_illuminates_point"
		if bool(s.call(m, f.pos)):
			return (s as Node2D).global_position
	var best: Vector2 = Vector2.INF
	for pl: Vector4 in h.pools:
		var pc: Vector2 = Vector2(pl.x, pl.y)
		if pc.distance_to(f.pos) <= pl.z * LxFiredogHeat.POOL_FRAC and (not best.is_finite() or pc.distance_to(f.pos) < best.distance_to(f.pos)):
			best = pc
	return best


## Flame tongues off its back: each rises and cools cream -> apricot -> coral -> plum; as many as its heat allows.
static func _draw_flames(f: LxFiredogBrain, ci: CanvasItem, c: Vector2, heat: float, k_out: float = 0.0) -> void:
	var n: int = clampi(int(ceil(heat * 4.0)), 1, 4)
	var base: Vector2 = c + GRATE + Vector2(0.0, -3.0)
	for i: int in range(n):
		var ph: float = fmod(f.anim_t * 2.6 + float(i) * 0.29, 1.0)
		var h: float = (5.0 + 5.0 * ph) * (1.0 - k_out)
		var p: Vector2 = (base + Vector2(FLAME_X[i] + sin(ph * 6.0 + float(i)) * 1.0, -h)).round()
		var col: Color = (PAL["cream"] if ph < 0.2 else (PAL["apricot"] if ph < 0.5 else (PAL["coral"] if ph < 0.8 else PAL["plum"]))) as Color
		var sz: float = 2.0 if ph < 0.6 else 1.0
		ci.draw_rect(Rect2(p, Vector2(sz, sz)), col)


## 2 px apricot dashes flowing from the light into the grate, a coral bead riding them, a ring on the light itself.
static func _draw_thread(f: LxFiredogBrain, ci: CanvasItem, c: Vector2) -> void:
	var src: Vector2 = heat_source(f)
	if not src.is_finite():
		return
	var a: Vector2 = (src - f.global_position.round()).round()
	var b: Vector2 = (c + GRATE).round()
	var span: Vector2 = b - a
	var ln: float = span.length()
	if ln < 14.0 or ln > THREAD_MAX:
		return
	var dir: Vector2 = span / ln
	var al: float = 0.7 if LxHudFx.flash_reduced() else 0.95
	var s: float = 9.0 + fmod(f.anim_t * 28.0, 7.0)
	while s < ln - 5.0:
		ci.draw_rect(Rect2((a + dir * s).round() - Vector2.ONE, Vector2(2.0, 2.0)), Color(PAL["apricot"] as Color, al))
		s += 7.0
	var bt: float = fmod(f.anim_t / 0.6, 1.0)
	ci.draw_rect(Rect2((a + dir * lerpf(9.0, ln - 5.0, bt)).round() - Vector2.ONE, Vector2(3.0, 3.0)), PAL["coral"] as Color)
	ci.draw_arc(a, 7.0, 0.0, TAU, 16, Color(PAL["apricot"] as Color, al), 1.0)
	ci.draw_rect(Rect2(b + Vector2(-2.0, 0.0), Vector2(5.0, 1.0)), PAL["apricot"] as Color)


## The cool-down, k = 0..1: the flames pulled down into the grate, a hiss ring, a steam column, embers dropping dark.
static func _draw_cooldown(f: LxFiredogBrain, ci: CanvasItem, c: Vector2, k: float) -> void:
	var g: Vector2 = (c + GRATE).round()
	var fred: bool = LxHudFx.flash_reduced()
	if k < 0.35:
		_draw_flames(f, ci, c, 1.0, k / 0.35)
	var r: float = lerpf(6.0, 22.0, k)
	ci.draw_arc(g, roundf(r), 0.0, TAU, 24, Color(PAL["ice"] as Color, (1.0 - k) * (0.55 if fred else 0.9)), 1.0)
	if k < 0.6:
		ci.draw_arc(g, roundf(r * 0.6), 0.0, TAU, 18, Color(PAL["cream"] as Color, (0.6 - k) * 1.4), 1.0)
	for i: int in range(STEAM.size()):
		var lk: float = clampf(k * 1.3 - float(i) * 0.06, 0.0, 1.0)
		if lk <= 0.0 or lk >= 1.0:
			continue
		var p: Vector2 = (g + STEAM[i] + Vector2(sin(lk * 5.0 + float(i)) * 2.0, -lk * 30.0)).round()
		var col: Color = (PAL["cream"] if lk < 0.35 else (PAL["ice"] if lk < 0.7 else PAL["stone"])) as Color
		var sz: float = 3.0 if lk < 0.3 else 2.0
		ci.draw_rect(Rect2(p, Vector2(sz, sz)), col)
	for i: int in range(3):
		var ek: float = clampf(k * 1.4 - float(i) * 0.15, 0.0, 1.0)
		if ek <= 0.0 or ek >= 1.0:
			continue
		var ep: Vector2 = (g + Vector2(float(i - 1) * 4.0, 2.0 + ek * 8.0)).round()
		var ecol: Color = (PAL["coral"] if ek < 0.4 else (PAL["plum"] if ek < 0.75 else PAL["deep"])) as Color
		ci.draw_rect(Rect2(ep, Vector2(2.0, 2.0)), ecol)
