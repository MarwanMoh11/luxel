extends RefCounted
## D4J: the ballroom floor joins her dance (Marwan ticked it: "the floor tilting into the dance").
## THE LEAN (her `lean` move, dance level 2+): the whole sprung floor leans one way with her swing for a beat. Built
## never to fight the player's input unfairly:
##   - telegraphed: a 1.0 s tell (Assist-scaled) before anything moves: the timbers creak, the downhill wall darkens,
##     ice chevrons along the top and bottom edges point downhill, and every candle row is drawn as a filled lane;
##   - gentle: Wick drifts LEAN_PUSH px/s downhill (about a fifth of his walk; less with Assist), only while he walks or
##     stands, never while he dashes, zips or flies, easing in and out; a slope, never a belt or a turning plate;
##   - fair: candles roll along full-width rows in the slope's own direction, so the drift runs parallel to every row
##     and can't carry him sideways into one; she holds the room's attack token all through it (no minion strikes);
##   - things slide: her wax pools and her minions slide downhill too (pools gather at the low wall).
## THE POOLS (level 1+): her wax rings leave hot wax pools. From level 2 a pool left un-doused POOL_RISE_S rises as a wax
## waltzer (brood.rise); the Dusk bell's song douses every pool (hard wax, never rises; fades). Plum and wine wax only:
## coral and gold on the floor stay the tells' (BOSS-9).

const PAL: Dictionary = LxPalette.PAL
const LEAN_PUSH: float = 20.0 # px/s at full lean (Wick walks 92); divided by the Assist scale
const LEAN_EASE: float = 0.35
const POOL_SLIDE: float = 34.0
const MINION_SLIDE: float = 22.0
const POOL_RISE_S: float = 8.0
const POOL_BULGE_S: float = 1.5 # the last stretch before a rise: the pool bulges (drawn)
const POOL_FADE_S: float = 9.0 # a doused pool's life
const POOL_MAX: int = 6
const POOL_MERGE: float = 14.0
const RISE_WICK_D: float = 75.0
const WALTZERS_MAX: int = 2 # alive at once (inside the brood's cap of 3)

var lean_dir: float = 0.0 # -1 west, +1 east (downhill)
var lean_k: float = 0.0 # 0..1 how far the floor leans (drawing and the drift)
var _lean_phase: int = 0 # 0 level, 1 tell, 2 hold, 3 ease
var _lean_t: float = 0.0
var _lean_tell: float = 1.0
var _lean_hold: float = 2.4
var pools: Array[Dictionary] = [] # {p, t, doused, rise_at, fade}
var pushed_s: float = 0.0 # QA: seconds Wick was drifted
var rises: int = 0
var _sheet: LxSpriteSheet = null


func clear() -> void:
	lean_dir = 0.0; lean_k = 0.0; _lean_phase = 0; _lean_t = 0.0; pools.clear(); pushed_s = 0.0; rises = 0


func leaning() -> bool: return _lean_phase == 2
func lean_busy() -> bool: return _lean_phase != 0 # its tell, hold or ease: candle rows may still run


## The lean's tell begins: rows of candles are warned now and roll when the hold begins.
func start_lean(b: LxChandelierBoss, dir: float, tell: float, hold: float) -> void:
	lean_dir = signf(dir) if absf(dir) > 0.01 else 1.0
	_lean_phase = 1; _lean_t = 0.0; _lean_tell = tell; _lean_hold = hold
	b.stage.play_sfx("d4j_chand_lean", b.pos)
	var ar: Rect2 = b.arena_rect.grow(-10.0)
	var n: int = 3 if b.dance_level() <= 2 else 4
	var wy: float = b._get_wick_pos().y
	var span: float = ar.size.y / float(n)
	var off: float = fposmod(b.anim_t * 37.0, span * 0.5) + span * 0.25
	for i: int in range(n):
		var y: float = roundf(ar.position.y + off + span * float(i))
		if absf(y - wy) < 4.0: y += 10.0 # never a row dead on him at the start: a step either way clears it
		b.zones.add_row(y, ar.position.x, ar.end.x, lean_dir, tell, 210.0)


func end_lean() -> void:
	if _lean_phase == 1 or _lean_phase == 2:
		_lean_phase = 3; _lean_t = 0.0


func add_pool(b: LxChandelierBoss, at: Vector2) -> void:
	if b.dance_level() < 1: return
	var p: Vector2 = b.clamp_to_arena(at).round()
	for pl: Dictionary in pools:
		if (pl["p"] as Vector2).distance_to(p) < POOL_MERGE and not bool(pl["doused"]):
			pl["t"] = minf(float(pl["t"]), 1.0) # fed again: fresh
			return
	if pools.size() >= POOL_MAX:
		pools.remove_at(0)
	pools.append({"p": p, "t": 0.0, "doused": false, "fade": 0.0})
	b.stage.play_sfx("d4j_chand_pool", p)


func douse_all(b: LxChandelierBoss) -> void:
	var any: bool = false
	for pl: Dictionary in pools:
		if not bool(pl["doused"]):
			pl["doused"] = true; pl["fade"] = POOL_FADE_S; any = true
	if any: b.stage.play_sfx("d4j_chand_douse", b.pos)


## The Last Dance: every pool still hot rises as soon as it can.
func rush_rise() -> void:
	for pl: Dictionary in pools:
		if not bool(pl["doused"]): pl["t"] = maxf(float(pl["t"]), POOL_RISE_S - POOL_BULGE_S)


func tick(b: LxChandelierBoss, dt: float) -> void:
	_tick_lean(b, dt)
	for i: int in range(pools.size() - 1, -1, -1):
		var pl: Dictionary = pools[i]
		pl["t"] = float(pl["t"]) + dt
		if lean_k > 0.05:
			var np: Vector2 = (pl["p"] as Vector2) + Vector2(lean_dir * POOL_SLIDE * lean_k * dt, 0.0)
			pl["p"] = b.clamp_to_arena(np)
		if bool(pl["doused"]):
			pl["fade"] = float(pl["fade"]) - dt
			if float(pl["fade"]) <= 0.0: pools.remove_at(i)
			continue
		if b.dance_level() >= 2 and float(pl["t"]) >= POOL_RISE_S and b.engaged and b.boss_state != LxBossBase.BossState.DEATH:
			if (pl["p"] as Vector2).distance_to(b._get_wick_pos()) >= RISE_WICK_D and _waltzers(b) < WALTZERS_MAX and b.brood.rise(b, pl["p"] as Vector2):
				rises += 1
				pools.remove_at(i)
				b.stage.play_sfx("d4j_chand_pool_rise", pl["p"] as Vector2)


func _waltzers(b: LxChandelierBoss) -> int:
	var n: int = 0
	for e: LxEnemyBrain in b.brood.alive(b):
		if e.kind == "wax_waltzer": n += 1
	return n


func _tick_lean(b: LxChandelierBoss, dt: float) -> void:
	match _lean_phase:
		0:
			lean_k = move_toward(lean_k, 0.0, dt / LEAN_EASE)
			return
		1:
			_lean_t += dt
			lean_k = clampf(_lean_t / maxf(0.05, _lean_tell), 0.0, 1.0) * 0.3 # the floor starts to give: drawn, no drift yet
			if _lean_t >= _lean_tell:
				_lean_phase = 2; _lean_t = 0.0
				b.stage.play_sfx("d4j_chand_candle_roll", b.pos)
		2:
			_lean_t += dt
			lean_k = move_toward(lean_k, 1.0, dt / LEAN_EASE)
			if _lean_t >= _lean_hold:
				_lean_phase = 3; _lean_t = 0.0
		3:
			lean_k = move_toward(lean_k, 0.0, dt / LEAN_EASE)
			if lean_k <= 0.0: _lean_phase = 0
	if _lean_phase >= 2 and lean_k > 0.3:
		_push(b, dt)


func _push(b: LxChandelierBoss, dt: float) -> void:
	var k: float = (lean_k - 0.3) / 0.7
	if is_instance_valid(Lx.player) and Lx.player is LxWick:
		var w: LxWick = Lx.player as LxWick
		if not w.dead and not w.is_dashing() and not w.is_zipping() and not w.is_gliding() and not w.is_launched() and b.arena_rect.has_point(w.global_position):
			w.push_external(Vector2(lean_dir * LEAN_PUSH * k / maxf(1.0, b.get_tell_scale()), 0.0), "ballroom_lean")
			pushed_s += dt
	for e: LxEnemyBrain in b.brood.alive(b):
		if e.state == LxEnemyBrain.State.COMMIT: continue
		e.call("_move_step", Vector2(lean_dir * MINION_SLIDE * k * dt, 0.0), false)
		e.set_meta(&"lx_slide_t", 0.15) # the waltzer's `slide` pose


# ---- drawing (world coordinates; under the actors) ----------------------------------------------------------------

func draw(ci: CanvasItem, b: LxChandelierBoss) -> void:
	for pl: Dictionary in pools:
		_draw_pool(ci, pl)
	if lean_k > 0.01:
		_draw_lean(ci, b)
	if _lean_phase >= 2 and lean_k > 0.3:
		# the lean reads through what moves: a 1 px skid trail uphill of everything it slides (Wick, her brood, the pools)
		var feet: Array[Vector2] = []
		if is_instance_valid(Lx.player) and Lx.player is LxWick and not (Lx.player as LxWick).dead:
			feet.append((Lx.player as LxWick).global_position)
		for e: LxEnemyBrain in b.brood.alive(b): feet.append(e.pos)
		for pl2: Dictionary in pools: feet.append((pl2["p"] as Vector2) + Vector2(-lean_dir * 11.0, 0.0))
		var col: Color = Color(PAL["mauve"] as Color, clampf((lean_k - 0.3) / 0.7, 0.0, 1.0))
		for f: Vector2 in feet:
			for i: int in range(1, 5):
				ci.draw_rect(Rect2((f + Vector2(-lean_dir * float(i) * 3.0, 1.0 + float(i % 2))).round(), Vector2.ONE), col)


func _draw_pool(ci: CanvasItem, pl: Dictionary) -> void:
	var p: Vector2 = (pl["p"] as Vector2).round()
	var doused: bool = bool(pl["doused"])
	var t: float = float(pl["t"])
	var bulge: bool = not doused and t >= POOL_RISE_S - POOL_BULGE_S
	var fade: float = clampf(float(pl["fade"]) / 2.0, 0.0, 1.0) if doused else 1.0
	var fr: int = 2 if doused else (3 if bulge else (0 if t < 2.0 else 1))
	if _sheet == null: _sheet = LxSpriteSheet.load_sheet("res://luxel/art/props/manor_ballroom.json")
	if _sheet != null and _sheet.props.has("wax_pool") and _sheet.draw_prop(ci, p, "wax_pool", 0.0, Color(1, 1, 1, fade), fr):
		return
	# placeholder: a flat oval of wax; hot = wine with a mauve gloss, hard = dusk, bulging = it swells and glints
	var w: float = 11.0 + (1.0 if bulge and int(t * 6.0) % 2 == 0 else 0.0)
	var h: float = 4.0 + (2.0 if bulge else 0.0)
	var body: Color = Color((PAL["dusk"] if doused else PAL["wine"]) as Color, 0.85 * fade)
	var pts := PackedVector2Array()
	for i: int in range(12):
		var a: float = TAU * float(i) / 12.0
		pts.append(p + Vector2(roundf(cos(a) * w), roundf(sin(a) * h)))
	ci.draw_colored_polygon(pts, body)
	ci.draw_rect(Rect2(p + Vector2(-4.0, -2.0), Vector2(4.0, 1.0)), Color((PAL["plum"] if doused else PAL["mauve"]) as Color, fade))
	if bulge:
		ci.draw_rect(Rect2(p + Vector2(-1.0, -h - 1.0), Vector2(2.0, 2.0)), PAL["plum"] as Color)


## The lean as drawn: the downhill wall darkens in steps, ice chevrons along the top and bottom edges point downhill
## and drift with the slope (they hold still while flashes are reduced).
func _draw_lean(ci: CanvasItem, b: LxChandelierBoss) -> void:
	var ar: Rect2 = b.arena_rect
	var k: float = lean_k
	var night: Color = PAL["night"] as Color
	for s: int in range(4):
		var wdt: float = 24.0 * float(s + 1)
		var x: float = ar.end.x - wdt if lean_dir > 0.0 else ar.position.x
		ci.draw_rect(Rect2(Vector2(x, ar.position.y), Vector2(wdt, ar.size.y)), Color(night, 0.07 * k))
	var ice: Color = Color(PAL["ice"] as Color, clampf(0.35 + 0.65 * k, 0.0, 1.0))
	var run: float = 0.0 if LxHudFx.flash_reduced() else fposmod(b.anim_t * 18.0 * lean_dir, 24.0)
	for y: float in [ar.position.y + 4.0, ar.end.y - 6.0]:
		var x0: float = ar.position.x + 8.0 + run
		while x0 < ar.end.x - 8.0:
			var tip: Vector2 = Vector2(roundf(x0) + 2.0 * lean_dir, y)
			ci.draw_rect(Rect2(tip, Vector2.ONE), ice)
			ci.draw_rect(Rect2(tip + Vector2(-lean_dir, -1.0), Vector2.ONE), ice)
			ci.draw_rect(Rect2(tip + Vector2(-lean_dir, 1.0), Vector2.ONE), ice)
			ci.draw_rect(Rect2(tip + Vector2(-2.0 * lean_dir, -2.0), Vector2.ONE), ice)
			ci.draw_rect(Rect2(tip + Vector2(-2.0 * lean_dir, 2.0), Vector2.ONE), ice)
			x0 += 24.0
