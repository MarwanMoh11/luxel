class_name LxWorldJuice
extends CanvasLayer
## World juice (D4B E4, 2026-12-04; Marwan: "the shards are very addictive and nice; everything else in the game
## should follow"). One layer that listens to the world's own sounds (Lx.events.sfx_requested) and adds, on top:
## layered notes that climb D harmonic minor through a chain (lamps lit along a road, puzzle steps in a room), a
## resolving cadence when a door or gate opens after puzzle steps, sparks and blooms on ignition, settle dust when a
## door lands, a fountain when a chest pops, and keys and embers that fly to the HUD. Visual and sound only: it never
## touches a rule, a flag, a timer or a collider. Drawn on a world-following layer above the night (like the shards)
## with 1 px palette marks that fade along palette ramps (no alpha). Flash reduction: fewer, dimmer, no rings.

signal reward_landed(what: String)   # a key or ember flyer reached its HUD counter (for a counter pop)

const LAYER: int = 6
const HEAR_R: float = 300.0           # notes only for events near Wick (a far lamp lights silently)
const QUIET_AFTER_LOAD_S: float = 0.35
const LAMP_GAP_S: float = 7.0         # lamps lit within this of each other climb the scale
const STEP_GAP_S: float = 30.0        # puzzle steps in one room climb while the room is being worked
const SOLVE_WINDOW_S: float = 30.0    # a door that opens this soon after a step resolves the run
const MAX_FX: int = 260
const WARM: Array[String] = ["cream", "gold", "apricot", "coral", "wine", "plum"]
const COOL: Array[String] = ["cream", "ice", "sky", "blue", "deep"]
const DUST: Array[String] = ["stone", "mauve", "dusk", "night"]
const LEAF: Array[String] = ["cream", "lime", "jade", "teal", "pine"]

const LAMP_IDS: Array[String] = ["lamp_lit", "lamp_relit"]
const BLOOM_IDS: Array[String] = ["brazier_lit", "beacon_lit", "waystone_lit", "great_lamp_relit", "shrine_claimed"]
const SOLVE_IDS: Array[String] = ["shrine_unlock", "seal_break", "seal_shatter"]
const DOOR_IDS: Array[String] = ["door_open", "bridge_rise"]
const STEP_IDS: Array[String] = ["switch_eye", "switch_on", "mirror_ping", "mirror_turn", "lantern_land", "crystal_clank",
	"harbor_creak", "wood_shift", "key_drop", "coupler_snap", "star_snuff", "stone_break"]
## Ids that foes and Wick's kit also use: juiced only when a world toy or interactable sent them (from_world).
const WORLD_ONLY: Array[String] = ["stone_break", "star_snuff", "phantom_phase", "wood_shift", "crystal_clank", "lantern_land",
	"mirror_ping", "switch_eye", "key_drop", "coupler_snap", "ember_pickup"]
const BELL_IDS: Dictionary = {"bell_dawn_ring": "gold", "bell_toll": "gold", "bell_dusk_ring": "sky",
	"bell_war_ring": "coral", "bell_slam": "coral", "bell_toll_heavy": "apricot"}
const FLY_HOLD_S: float = 0.16        # a found key or ember lifts and glints a beat before it flies home
const ROLL_STEP_PX: float = 10.0       # a wheel knock and a puff of dust every this much travel

static var from_world: bool = false   # set by LxInteractable._emit_sfx around its emit

static var _inst: LxWorldJuice = null

var _fx: Array[Dictionary] = []
var _canvas: Node2D = null
var _audio: LxWorldJuiceAudio = null
var _events: LxEventBus = null
var _clock: float = 0.0
var _quiet_until: float = 0.0
var _quiet_until_ms: int = 0        # real time too: bots step the sim without frames, so either clock may run out
var _lamp_step: int = 0
var _lamp_t: float = -100.0
var _step: int = 0
var _step_t: float = -100.0
var _last_step_id_t: Dictionary = {}
var _later: Array[Dictionary] = []   # {at, what, pos}
var juiced: Dictionary = {}           # for checks: recipe -> count
var _roll_acc: Dictionary = {}        # mover instance id -> px since its last knock
var _roll_sound_t: float = -10.0
var _gate_t: Dictionary = {}          # rounded pos -> last open juice (moon gates can flicker in moving light)
var _lamp_batch: Array[Vector2] = []
var _mute_door_until: float = -1.0
var _ember_at: Vector2 = Vector2.INF
var _ember_t: float = -10.0


static func instance() -> LxWorldJuice:
	if _inst != null and is_instance_valid(_inst): return _inst
	return null


## Called by the region loader when it builds its containers.
static func ensure(host: Node) -> LxWorldJuice:
	if _inst != null and is_instance_valid(_inst): return _inst
	if host == null: return null
	_inst = LxWorldJuice.new()
	_inst.name = "WorldJuice"
	host.add_child(_inst)
	return _inst


func _ready() -> void:
	layer = LAYER
	follow_viewport_enabled = true
	_canvas = Node2D.new()
	_canvas.name = "Fx"
	add_child(_canvas)
	_canvas.draw.connect(_draw_fx)
	_audio = LxWorldJuiceAudio.new()
	_audio.name = "WorldJuiceAudio"
	add_child(_audio)
	_events = Lx.events
	if _events != null:
		_events.sfx_requested.connect(_on_sfx)
		_events.region_entered.connect(_on_region)
		_events.room_changed.connect(_on_room)
		_events.ember_piece_collected.connect(_on_ember_piece)


func _exit_tree() -> void:
	if OS.get_cmdline_user_args().has("juice_log"): print("  [JUICE] %s" % str(juiced))   # checks: what fired
	if _events != null:
		for p: Array in [[_events.sfx_requested, _on_sfx], [_events.region_entered, _on_region], [_events.room_changed, _on_room], [_events.ember_piece_collected, _on_ember_piece]]:
			if (p[0] as Signal).is_connected(p[1] as Callable): (p[0] as Signal).disconnect(p[1] as Callable)
	_events = null
	if _inst == self: _inst = null


func _on_region(_i: int, _r: String) -> void:
	_fx.clear(); _later.clear(); _lamp_batch.clear()
	_quiet_until = _clock + QUIET_AFTER_LOAD_S
	_quiet_until_ms = Time.get_ticks_msec() + int(QUIET_AFTER_LOAD_S * 1000.0)
	_step = 0; _step_t = -100.0; _lamp_step = 0; _lamp_t = -100.0


func _on_room(_i: int, _r: String) -> void:
	_step = 0; _step_t = -100.0


func _process(delta: float) -> void:
	_clock += delta
	if not _lamp_batch.is_empty(): _flush_lamps()
	var i: int = _later.size() - 1
	while i >= 0:
		var l: Dictionary = _later[i]
		if _clock >= float(l["at"]):
			_later.remove_at(i)
			_run_later(str(l["what"]), l["pos"] as Vector2)
		i -= 1
	if _fx.is_empty(): return
	var j: int = _fx.size() - 1
	while j >= 0:
		var f: Dictionary = _fx[j]
		f["t"] = float(f["t"]) + delta
		if float(f["t"]) >= float(f["life"]):
			if str(f["k"]) == "fly": _land_flyer(f)
			_fx.remove_at(j)
		else:
			_step_fx(f, delta)
		j -= 1
	_canvas.queue_redraw()


# --- events -------------------------------------------------------------------------------------------------------

## A push block or cart moved by `dist` px (its own move_to): a wheel knock and a puff of floor dust every
## ROLL_STEP_PX. A jump (load, reset) is ignored.
static func rolled(mover: Object, at: Vector2, dist: float) -> void:
	var j: LxWorldJuice = instance()
	if j == null or dist <= 0.0 or dist > 12.0 or j._in_quiet(): return
	var key: int = mover.get_instance_id()
	var acc: float = float(j._roll_acc.get(key, 0.0)) + dist
	if acc < ROLL_STEP_PX:
		j._roll_acc[key] = acc
		return
	j._roll_acc[key] = acc - ROLL_STEP_PX
	j._count("roll")
	j._dust(at + Vector2(randf_range(-6.0, 6.0), 2.0), 2, 8.0)
	if j._clock - j._roll_sound_t >= 0.11 and j._near_wick(at):
		j._roll_sound_t = j._clock
		j._audio.play("roll", randf_range(-1.5, 0.0))


## A mover dropped into its place (the cart into its cradle, the screen onto its hearthstone): it lands with a thunk,
## dust both sides, and the room's puzzle climbs a step.
static func settled(at: Vector2) -> void:
	var j: LxWorldJuice = instance()
	if j == null or j._in_quiet(): return
	j._count("settle")
	j._dust(at + Vector2(-8.0, 2.0), 3, 14.0)
	j._dust(at + Vector2(8.0, 2.0), 3, 14.0)
	j._ring(at, 4.0, 16.0, 0.35, WARM)
	if j._near_wick(at): j._audio.play("thunk", 0.0)
	j._puzzle_step("settle", at, j._near_wick(at))


## A room's own puzzle counted a step (a garden bell in the relay, ...): the next note up, a small ring.
static func progress(at: Vector2) -> void:
	var j: LxWorldJuice = instance()
	if j == null or j._in_quiet(): return
	j._puzzle_step("progress", at, j._near_wick(at))


## A try failed (caught and shown out): the climb starts over, and the door sound that follows gets no juice.
static func failed() -> void:
	var j: LxWorldJuice = instance()
	if j == null: return
	j._step = 0; j._step_t = -100.0
	j._mute_door_until = j._clock + 0.2


func _on_ember_piece(_total: int) -> void:
	if _in_quiet(): return
	var at: Vector2 = _ember_at if _clock - _ember_t < 0.2 and _ember_at.is_finite() else Vector2.INF
	if not at.is_finite() and Lx.player is Node2D and is_instance_valid(Lx.player):
		at = (Lx.player as Node2D).global_position
	if at.is_finite(): _fly(at, "ember", _near_wick(at))


func _on_sfx(sfx_id: String, pos: Vector2, _spatial: bool) -> void:
	if _in_quiet() or pos == Vector2.ZERO: return
	if sfx_id in WORLD_ONLY and not from_world: return
	var near: bool = _near_wick(pos)
	if sfx_id in LAMP_IDS: _lamp_batch.append(pos)   # lit together (a beacon's wave): played as a running chain
	elif sfx_id in BLOOM_IDS: _bloom(pos, near, sfx_id)
	elif sfx_id == "rest_shrine": _rest(pos, near)
	elif sfx_id in SOLVE_IDS: _solve(pos, near)
	elif sfx_id in DOOR_IDS: _door(pos, near)
	elif sfx_id == "door_locked": _dust(pos + Vector2(0.0, -6.0), 3, 10.0)
	elif sfx_id == "denied":   # a failed try starts the climb over
		_step = 0
		_step_t = -100.0
	elif sfx_id == "chest_open": _later.append({"at": _clock + 0.10, "what": "chest", "pos": pos})
	elif sfx_id == "phantom_phase": _gate(pos, near)
	elif sfx_id in STEP_IDS: _puzzle_step(sfx_id, pos, near)
	elif BELL_IDS.has(sfx_id): _bell(pos, str(BELL_IDS[sfx_id]))
	elif sfx_id == "key_pickup": _fly(pos, "key", near)
	elif sfx_id == "ember_pickup":
		_ember_at = pos; _ember_t = _clock
		_sparks(pos + Vector2(0.0, -6.0), 6, 40.0, WARM, -PI * 0.5, 1.2)


func _in_quiet() -> bool:
	return _clock < _quiet_until and Time.get_ticks_msec() < _quiet_until_ms


func live_fx() -> int: return _fx.size()


func live_flyers() -> int:
	var n: int = 0
	for f: Dictionary in _fx:
		if str(f["k"]) == "fly": n += 1
	return n


func _near_wick(pos: Vector2) -> bool:
	if Lx.player is Node2D and is_instance_valid(Lx.player):
		return (Lx.player as Node2D).global_position.distance_to(pos) <= HEAR_R
	return true


func _count(k: String) -> void:
	juiced[k] = int(juiced.get(k, 0)) + 1


## Lamps that caught in the same frame (a beacon's ripple lights every lamp near it at once) run outward from Wick
## one after another, 0.09 s apart, each a note higher: the state is already lit, only the sparks and notes run.
func _flush_lamps() -> void:
	var from: Vector2 = (Lx.player as Node2D).global_position if Lx.player is Node2D and is_instance_valid(Lx.player) else _lamp_batch[0]
	var batch: Array[Vector2] = _lamp_batch.duplicate()
	_lamp_batch.clear()
	batch.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
	for i: int in batch.size():
		if i == 0: _lamp(batch[0], _near_wick(batch[0]))
		elif i < 12: _later.append({"at": _clock + 0.09 * float(i), "what": "lamp", "pos": batch[i]})
		else: _lamp(batch[i], false)


## A road lamp catching: a spark spray up out of the head, a dotted bloom, two embers; the note climbs the chain.
func _lamp(pos: Vector2, near: bool) -> void:
	_count("lamp")
	if _clock - _lamp_t > LAMP_GAP_S: _lamp_step = 0
	else: _lamp_step += 1
	_lamp_t = _clock
	var head: Vector2 = pos + Vector2(0.0, -12.0)
	_sparks(head, 6, 46.0, WARM, -PI * 0.5, 1.1)
	_ring(head, 3.0, 15.0, 0.34, WARM)
	_motes(head, 2, 0.9, WARM)
	if near: _audio.note("lamp", _lamp_step)


## A brazier, beacon, waystone or shrine waking: a column of rising motes and two rings; a swell under the base sound.
func _bloom(pos: Vector2, near: bool, sfx_id: String) -> void:
	_count("bloom")
	var big: bool = sfx_id == "beacon_lit" or sfx_id == "great_lamp_relit" or sfx_id == "shrine_claimed"
	var c: Vector2 = pos + Vector2(0.0, -10.0)
	_sparks(c, 10 if big else 7, 58.0 if big else 44.0, WARM, -PI * 0.5, 1.4)
	_ring(c, 4.0, 26.0 if big else 18.0, 0.45, WARM)
	_later.append({"at": _clock + 0.14, "what": "ring", "pos": c})
	_motes(c, 8 if big else 5, 1.6, WARM)
	if near:
		_audio.play("bloom", 0.0 if big else -3.0)
		if _clock - _lamp_t <= LAMP_GAP_S:
			_lamp_step += 1
			_lamp_t = _clock
			_audio.note("lamp", _lamp_step)


func _rest(pos: Vector2, near: bool) -> void:
	_count("rest")
	_motes(pos + Vector2(0.0, -4.0), 9, 1.8, LEAF)
	_ring(pos, 4.0, 20.0, 0.5, LEAF)
	if near: _audio.play("bloom", -4.0)


## A trial, relay or seal done: a star of dotted rays, a mote fountain, the V-i cadence.
func _solve(pos: Vector2, near: bool) -> void:
	_count("solve")
	_star(pos + Vector2(0.0, -8.0))
	_motes(pos + Vector2(0.0, -8.0), 10, 1.6, WARM)
	if near: _audio.play("solve", 0.0)
	_step = 0; _step_t = -100.0


## A door or bridge: the latch, then settle dust both sides as the leaves land; after puzzle steps, the cadence.
func _door(pos: Vector2, near: bool) -> void:
	if _clock < _mute_door_until: return
	_count("door")
	var solved: bool = _clock - _step_t <= SOLVE_WINDOW_S and _step >= 1
	_later.append({"at": _clock + 0.42, "what": "door_land", "pos": pos})
	if solved:
		_count("solve")
		_motes(pos + Vector2(0.0, -6.0), 8, 1.4, WARM)
		_ring(pos + Vector2(0.0, -6.0), 4.0, 22.0, 0.5, WARM)
		if near: _audio.play("solve", -1.0)
		_step = 0; _step_t = -100.0
	elif near:
		_audio.play("unlatch", 0.0)


## A moon gate easing open as the light leaves it: cool motes lift off the bars; after puzzle steps it resolves.
func _gate(pos: Vector2, near: bool) -> void:
	var k: Vector2i = Vector2i(roundi(pos.x / 8.0), roundi(pos.y / 8.0))
	if _clock - float(_gate_t.get(k, -10.0)) < 1.5: return
	_gate_t[k] = _clock
	_count("gate")
	_motes(pos + Vector2(0.0, -8.0), 6, 1.2, COOL)
	if _clock - _step_t <= SOLVE_WINDOW_S and _step >= 1:
		_count("solve")
		_ring(pos + Vector2(0.0, -6.0), 4.0, 20.0, 0.5, COOL)
		if near: _audio.play("solve", -2.0)
		_step = 0; _step_t = -100.0


## One step of a room's puzzle (a hook taken, an eye lit, a mirror turned, a ring pulled): the next note up.
func _puzzle_step(sfx_id: String, pos: Vector2, near: bool) -> void:
	if _clock - float(_last_step_id_t.get(sfx_id, -10.0)) < 0.25: return
	_last_step_id_t[sfx_id] = _clock
	_count("step")
	if _clock - _step_t > STEP_GAP_S: _step = 0
	else: _step += 1
	_step_t = _clock
	var cool: bool = sfx_id.begins_with("mirror") or sfx_id == "star_snuff"
	if sfx_id == "stone_break" or sfx_id == "wood_shift":
		_dust(pos + Vector2(0.0, -2.0), 6, 22.0)
	else:
		_ring(pos + Vector2(0.0, -6.0), 2.0, 10.0, 0.28, COOL if cool else WARM)
		_sparks(pos + Vector2(0.0, -6.0), 4, 30.0, COOL if cool else WARM, -PI * 0.5, PI)
	if near:
		_audio.note("step", _step)
		if sfx_id == "lantern_land": _audio.play("clack", -2.0)


## A bell rung: dust shaken off its crown falls, in the tone's colour.
func _bell(pos: Vector2, col: String) -> void:
	_count("bell")
	var ramp: Array[String] = COOL if col == "sky" else WARM
	for _i: int in 5:
		_push({"k": "mote", "p": pos + Vector2(randf_range(-7.0, 7.0), -18.0 + randf_range(-3.0, 3.0)),
			"v": Vector2(randf_range(-6.0, 6.0), randf_range(8.0, 20.0)), "g": 30.0, "t": 0.0,
			"life": randf_range(0.5, 0.8), "ramp": ramp})


## A key or an ember flies from where it was found to its HUD counter (keys top right, embers to the hearts).
func _fly(pos: Vector2, what: String, near: bool) -> void:
	_count("fly")
	if near: _audio.play("fly", 0.0)
	_push({"k": "fly", "what": what, "p": pos + Vector2(0.0, -8.0), "p0": pos + Vector2(0.0, -8.0),
		"v": Vector2.ZERO, "t": 0.0, "life": FLY_HOLD_S + 0.6, "ramp": WARM})
	_ring(pos + Vector2(0.0, -8.0), 3.0, 12.0, 0.3, WARM)


func _land_flyer(f: Dictionary) -> void:
	var at: Vector2 = _hud_target(str(f["what"]))
	_sparks(at, 5, 34.0, WARM, 0.0, PI)
	_audio.play("land", 0.0)
	reward_landed.emit(str(f["what"]))


func _run_later(what: String, pos: Vector2) -> void:
	match what:
		"chest":
			_count("chest")
			_sparks(pos + Vector2(0.0, -6.0), 12, 70.0, WARM, -PI * 0.5, 0.9)
			_ring(pos + Vector2(0.0, -6.0), 4.0, 20.0, 0.4, WARM)
			_motes(pos + Vector2(0.0, -8.0), 4, 1.2, WARM)
			if _near_wick(pos): _audio.play("chest", 0.0)
		"door_land":
			_dust(pos + Vector2(-9.0, 2.0), 3, 14.0)
			_dust(pos + Vector2(9.0, 2.0), 3, 14.0)
			if _near_wick(pos): _audio.play("thunk", 0.0)
		"ring":
			_ring(pos, 3.0, 12.0, 0.3, WARM)
		"lamp":
			_lamp(pos, _near_wick(pos))


func _hud_target(what: String) -> Vector2:
	var vp: Viewport = get_viewport()
	if vp == null: return Vector2.ZERO
	var w: float = vp.get_visible_rect().size.x
	var screen: Vector2 = Vector2(w - 12.0, 9.0) if what == "key" else Vector2(14.0, 8.0)
	return vp.get_canvas_transform().affine_inverse() * screen


# --- particles ----------------------------------------------------------------------------------------------------

func _push(f: Dictionary) -> void:
	if _fx.size() >= MAX_FX: _fx.remove_at(0)
	_fx.append(f)


func _sparks(at: Vector2, n: int, speed: float, ramp: Array[String], dir: float, spread: float) -> void:
	if LxHudFx.flash_reduced():
		n = maxi(2, n / 2)
		speed *= 0.7
	for _i: int in n:
		var a: float = dir + randf_range(-spread, spread)
		_push({"k": "spark", "p": at, "v": Vector2.from_angle(a) * speed * randf_range(0.6, 1.0), "g": 90.0,
			"t": 0.0, "life": randf_range(0.28, 0.5), "ramp": ramp})


func _motes(at: Vector2, n: int, life: float, ramp: Array[String]) -> void:
	if LxHudFx.flash_reduced(): n = maxi(1, n / 2)
	for _i: int in n:
		_push({"k": "mote", "p": at + Vector2(randf_range(-6.0, 6.0), randf_range(-3.0, 3.0)),
			"v": Vector2(randf_range(-5.0, 5.0), randf_range(-26.0, -12.0)), "g": 0.0, "t": randf_range(-0.2, 0.0),
			"life": life * randf_range(0.7, 1.0), "ramp": ramp, "sway": randf_range(0.0, TAU)})


func _ring(at: Vector2, r0: float, r1: float, life: float, ramp: Array[String]) -> void:
	if LxHudFx.flash_reduced(): return
	_push({"k": "ring", "p": at, "v": Vector2.ZERO, "t": 0.0, "life": life, "r0": r0, "r1": r1, "ramp": ramp})


func _dust(at: Vector2, n: int, speed: float) -> void:
	for _i: int in n:
		_push({"k": "mote", "p": at + Vector2(randf_range(-3.0, 3.0), 0.0),
			"v": Vector2(randf_range(-speed, speed), randf_range(-8.0, -2.0)), "g": 0.0, "drag": 3.0,
			"t": 0.0, "life": randf_range(0.4, 0.7), "ramp": DUST})


func _star(at: Vector2) -> void:
	var n: int = 4 if LxHudFx.flash_reduced() else 8
	for i: int in n:
		_push({"k": "ray", "p": at, "a": TAU * float(i) / float(n) + PI / 8.0, "v": Vector2.ZERO, "t": 0.0,
			"life": 0.55, "ramp": WARM})


func _step_fx(f: Dictionary, delta: float) -> void:
	var k: String = str(f["k"])
	if k == "fly":
		var tt: float = float(f["t"])
		if tt < FLY_HOLD_S:   # anticipation: it lifts 6 px and hangs there
			var h: float = sin(tt / FLY_HOLD_S * PI * 0.5)
			f["p"] = (f["p0"] as Vector2) + Vector2(0.0, -6.0 * h)
			return
		var u: float = clampf((tt - FLY_HOLD_S) / (float(f["life"]) - FLY_HOLD_S), 0.0, 1.0)
		var e: float = u * u * (3.0 - 2.0 * u) * 0.35 + u * u * 0.65
		var a: Vector2 = (f["p0"] as Vector2) + Vector2(0.0, -6.0)
		var b: Vector2 = _hud_target(str(f["what"]))
		var ctrl: Vector2 = a.lerp(b, 0.25) + Vector2(0.0, -34.0)
		f["p"] = a.lerp(ctrl, e).lerp(ctrl.lerp(b, e), e)
		return
	if k == "ring" or k == "ray": return
	var v: Vector2 = f["v"] as Vector2
	v.y += float(f.get("g", 0.0)) * delta
	if f.has("drag"): v *= maxf(0.0, 1.0 - float(f["drag"]) * delta)
	if f.has("sway"): v.x = sin(float(f["t"]) * 4.0 + float(f["sway"])) * 6.0
	f["v"] = v
	f["p"] = (f["p"] as Vector2) + v * delta


func _ramp_col(f: Dictionary) -> Color:
	var ramp: Array = f["ramp"] as Array
	var u: float = clampf(float(f["t"]) / maxf(0.01, float(f["life"])), 0.0, 0.999)
	var idx: int = int(u * float(ramp.size()))
	if LxHudFx.flash_reduced(): idx = mini(idx + 1, ramp.size() - 1)
	return LxPalette.PAL.get(str(ramp[idx]), Color.WHITE) as Color


func _draw_fx() -> void:
	for f: Dictionary in _fx:
		if float(f["t"]) < 0.0: continue
		var c: Color = _ramp_col(f)
		var p: Vector2 = (f["p"] as Vector2).round()
		match str(f["k"]):
			"spark", "mote":
				_canvas.draw_rect(Rect2(p, Vector2.ONE), c)
			"ring":
				var u: float = float(f["t"]) / float(f["life"])
				var r: float = lerpf(float(f["r0"]), float(f["r1"]), 1.0 - pow(1.0 - u, 2.0))
				var dots: int = clampi(int(r * 1.6), 8, 40)
				for i: int in dots:
					var q: Vector2 = (p + Vector2.from_angle(TAU * float(i) / float(dots)) * Vector2(r, r * 0.6)).round()
					_canvas.draw_rect(Rect2(q, Vector2.ONE), c)
			"ray":
				var u2: float = float(f["t"]) / float(f["life"])
				var d0: float = 4.0 + 14.0 * u2
				var dir: Vector2 = Vector2.from_angle(float(f["a"]))
				for s: int in 3:
					_canvas.draw_rect(Rect2((p + dir * (d0 + float(s) * 3.0)).round(), Vector2.ONE), c)
			"fly":
				_draw_flyer(p, str(f["what"]), f)


func _draw_flyer(p: Vector2, what: String, f: Dictionary) -> void:
	var cream: Color = LxPalette.PAL["cream"] as Color
	if what == "key":  # the one key look (LxKeyArt, D4C_N5), drawn over its trail so the trail never cuts it
		var kb: Vector2 = (f["p0"] as Vector2).direction_to(p)
		for s: int in 3:
			_canvas.draw_rect(Rect2((p - kb * float(4 + s * 3)).round(), Vector2.ONE), LxPalette.PAL[["gold", "apricot", "coral"][s]] as Color)
		LxKeyArt.draw(_canvas, (p + Vector2(0.0, 1.0)).round())
		return
	else:  # an ember: a 3x3 diamond
		var ap: Color = LxPalette.PAL["apricot"] as Color
		_canvas.draw_rect(Rect2(p + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), ap)
		_canvas.draw_rect(Rect2(p + Vector2(0.0, -1.0), Vector2(1.0, 3.0)), ap)
		_canvas.draw_rect(Rect2(p, Vector2.ONE), cream)
	# a short trail behind it
	var back: Vector2 = (f["p0"] as Vector2).direction_to(p)
	for s: int in 3:
		var q: Vector2 = (p - back * float(4 + s * 3)).round()
		_canvas.draw_rect(Rect2(q, Vector2.ONE), LxPalette.PAL[["gold", "apricot", "coral"][s]] as Color)
