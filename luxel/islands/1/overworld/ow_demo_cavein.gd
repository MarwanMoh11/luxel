class_name LxOwDemoCaveIn
extends Node2D
## The last beacon releases the ward. At the tower, the bell's last toll drops
## the arch and releases the latch on the east road to the Manor. The demo has no
## dawn-bell gate in the arch (Marwan's play-test, 2026-11-30): the rubble alone closes it,
## and Wick walking out of Chime Town's south gate shoves it aside for good, so the
## town is never shut off behind him.

enum Beat { IDLE, WARD, FALL, ROAD, MANOR, RETURN, CLEAR }

const FLAG: String = LxDemo.FLAG_ARCH_CAVED
const CLEAR_FLAG: String = LxDemo.FLAG_ARCH_CLEARED
const POSES_FLAG: String = "demo_arch_rubble"
const GATE := Vector2(640.0, 124.0)
## The arch's gap (x 624-656) closed while the rubble lies in it; the stones alone could leave a crack.
const GATE_BLOCK := Rect2(624.0, 112.0, 32.0, 16.0)
const TOWN_REGION: String = "bell_yard"
const TOWN_LANDING := Vector2(640.0, 152.0)
const CLEAR_DELAY: float = 0.3
const CLEAR_TIME: float = 1.25
## Gone in the demo: the arch's dawn gate, and the brambled alcove chest that needs the beam the demo never gives
## (strangers spent shots on a chest they could not open; Gemini review 2026-12-01, batch_A).
const ARCH_GATE_IDS: Array[String] = ["door_arch_gate", "bell_arch_dawn", "chest_beam_secret"]
const WARD_FOCUS := Vector2(640.0, 184.0)
const FALL_FOCUS := Vector2(640.0, 141.0)
const ROAD_TURN := Vector2(640.0, 360.0)
const TRIGGER := Rect2(608.0, 128.0, 64.0, 92.0)
const BEACONS: Array[String] = ["beacon_orchard", "beacon_observatory", "beacon_bridge"]
const WARD_PAN: float = 0.48
const CRACK_TIME: float = 0.62
const LAND_TIME: float = 1.95
const ROAD_PAN: float = 0.42
const EAST_PAN: float = 0.84
const RETURN_TIME: float = 0.38

var _beat: Beat = Beat.IDLE
var _elapsed: float = 0.0
var _done: bool = false
var _rubble: LxOwArchRubble
var _ward: LxDoor
var _manor: LxOwManorGate
var _shove_from: Array = []
## NAV-15: walking into the heap from this side gives the stone thud and a puff of dust (no text).
const BUMP_ZONE := Rect2(600.0, 112.0, 80.0, 110.0)
const BUMP_FX: float = 0.4
var _bump_cd: float = 0.0
var _bump_t: float = 0.0
var _bump_at: Vector2 = Vector2.ZERO
var _last_wick: Vector2 = Vector2.INF


func _ready() -> void:
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_manor = LxOwManorGate.new()
	add_child(_manor)
	if Lx.events != null:
		Lx.events.beacon_lit.connect(_on_beacon_lit)
	var world: LxRegionLoader = Lx.world as LxRegionLoader
	for gate_id: String in ARCH_GATE_IDS:
		world.remove_interactable(gate_id)
	_set_pointers()
	if LxDemo.arch_caved():
		_done = true
		_make_rubble()
		var saved: Variant = Lx.state.story_flags.get(POSES_FLAG, [])
		if LxDemo.arch_cleared():
			_rubble.restore_cleared()
		elif _from_town():
			_shove_from = saved if saved is Array else []
			_rubble.restore(_shove_from)
			_hold_control()
			_beat = Beat.CLEAR
			_elapsed = 0.0
			return
		else:
			_rubble.restore(saved if saved is Array else [])
		_seal()


## D10 BEACON: what the beacons' finale points at (LxBeaconFinale.handoff_target: the third beacon's letterbox may
## frame it) and the minimap's pulse on the Manor bridge, from the hand-off until Wick has crossed it.
func _set_pointers() -> void:
	LxBeaconFinale.handoff_target = LxOwManorGate.CENTER if not LxDemo.manor_bridge_open() else Vector2.INF
	var crossed: bool = Lx.state != null and Lx.state.visited_regions.has("1:manor_gardens")
	LxMinimap.goal_pulse = LxOwManorGate.CENTER if (LxDemo.arch_caved() and not crossed) else Vector2.INF


func _exit_tree() -> void: # (the pointers stay: a reload's old node leaves after the new one's _ready set them)
	if _beat != Beat.IDLE:
		if is_instance_valid(_ward):
			_ward.set_script_locked(false)
		_release_control()


func caved_in() -> bool:
	return _done


func is_screening() -> bool:
	return _beat != Beat.IDLE


func _on_beacon_lit(island_id: int, _beacon_id: String) -> void:
	if island_id != 1 or _done or is_screening() or not _all_lit() or get_parent().is_queued_for_deletion():
		return
	var world: LxRegionLoader = Lx.world as LxRegionLoader
	_ward = world.find_interactable("door_ward_barrier") as LxDoor
	var ward_shut: bool = _ward != null and not _ward.opened
	if ward_shut:
		_ward.set_script_locked(true)
	if LxBeaconFinale.current != null and is_instance_valid(LxBeaconFinale.current):
		# D5: the beacons' finale floods the island; the ward opens as the light reaches it, the camera stays on Wick.
		var ward: LxDoor = _ward
		var fin: LxBeaconFinale = LxBeaconFinale.current
		if ward_shut:
			fin.when_flood_reaches(ward.pos, func() -> void:
				if is_instance_valid(ward): ward.set_script_locked(false))
		# D10 BEACON: the way on is the Manor bridge. The arch caves in under the bell's last toll out of sight (no
		# camera beat, no line), and a runner of firelight carries the flood along the roads to the bridge's latch.
		if not LxDemo.manor_bridge_open():
			_cave_quietly()
			var b: Node = world.find_interactable(_beacon_id)
			var from: Vector2 = (b as Node2D).global_position if b is Node2D else LxOwManorGate.CENTER
			LxOwBeaconHandoff.begin(self, from, fin.flood_t - fin.t, func() -> void:
				if is_instance_valid(_manor): _manor.arrive_open()
				LxMinimap.goal_pulse = LxOwManorGate.CENTER)
			LxBeaconFinale.handoff_target = Vector2.INF
		return
	if not ward_shut:
		return
	_hold_control()
	_focus(Beat.WARD, WARD_FOCUS, WARD_PAN)


func _physics_process(delta: float) -> void:
	if not Lx.root is LxMain or get_parent().is_queued_for_deletion():
		return
	var playing: bool = (Lx.root as LxMain).flow == LxMain.Flow.PLAY and not (Lx.ui != null \
			and Lx.ui.has_method("is_modal_open") and bool(Lx.ui.call("is_modal_open")))
	if _beat == Beat.FALL and is_instance_valid(_rubble):
		_rubble.process_mode = Node.PROCESS_MODE_INHERIT if playing else Node.PROCESS_MODE_DISABLED
	if not playing:
		return
	var previous: float = _elapsed
	_elapsed += delta
	match _beat:
		Beat.IDLE:
			if not _done and _all_lit() and Lx.player is Node2D and TRIGGER.has_point((Lx.player as Node2D).global_position):
				_hold_control()
				_focus(Beat.FALL, FALL_FOCUS, 0.38)
				_sfx("bell_toll_heavy", GATE)
			_tick_bump(delta)
		Beat.WARD:
			if previous < WARD_PAN and _elapsed >= WARD_PAN and is_instance_valid(_ward):
				_ward.set_script_locked(false)
			if _elapsed >= WARD_PAN + 0.62:
				_return_camera()
		Beat.FALL:
			_tick_fall()
		Beat.ROAD:
			if _elapsed >= ROAD_PAN:
				_focus(Beat.MANOR, LxOwManorGate.CENTER, EAST_PAN)
		Beat.MANOR:
			if previous < EAST_PAN and _elapsed >= EAST_PAN:
				_manor.open()
			if _elapsed >= EAST_PAN + 0.58:
				_return_camera()
		Beat.CLEAR:
			_tick_clear(previous)
		Beat.RETURN:
			if _elapsed >= RETURN_TIME:
				_beat = Beat.IDLE
				_release_control()
	queue_redraw()


func _tick_bump(delta: float) -> void:
	_bump_cd = maxf(0.0, _bump_cd - delta)
	_bump_t = maxf(0.0, _bump_t - delta)
	if not _done or LxDemo.arch_cleared() or not (Lx.player is Node2D) or Lx.input == null:
		return
	var at: Vector2 = (Lx.player as Node2D).global_position
	var stuck: bool = _last_wick.is_finite() and at.distance_to(_last_wick) < 0.25
	_last_wick = at
	if _bump_cd <= 0.0 and stuck and BUMP_ZONE.has_point(at) and Lx.input.get_move_vector().y < -0.5:
		_bump_cd = 0.9
		_bump_t = BUMP_FX
		_bump_at = at + Vector2(0.0, -9.0)
		_sfx("denied", _bump_at)


func _tick_fall() -> void:
	if _elapsed < CRACK_TIME:
		return
	if _rubble == null:
		_make_rubble()
		_rubble.begin()
		_sfx("stone_break", GATE)
		_shake(0.43)
		if is_instance_valid(LxDarknessLayer.active_instance):
			LxDarknessLayer.active_instance.add_burst_light(GATE + Vector2(0, -20), 80.0, 0.95, 1.2)
	_rubble.release_until(_elapsed - CRACK_TIME)
	if _elapsed >= LAND_TIME:
		_done = true
		Lx.state.story_flags[POSES_FLAG] = _rubble.settle()
		Lx.state.story_flags[FLAG] = true
		_seal()
		if Lx.events != null:
			Lx.events.save_requested.emit(FLAG)
			Lx.events.narration_requested.emit("DEMO_ARCH_FALL", "narration", 3.2)
		_sfx("bell_toll", GATE)
		_focus(Beat.ROAD, ROAD_TURN, ROAD_PAN)


## D10: the arch caves in out of sight with the third beacon (the bell's last toll, far off): the heap at rest in the
## gate, the court sealed, saved; the camera never leaves Wick. Walking up to it later shows the heap (and the thud).
func _cave_quietly() -> void:
	if _done:
		return
	_done = true
	if _rubble == null:
		_make_rubble()
		_rubble.restore([])
	Lx.state.story_flags[POSES_FLAG] = []
	Lx.state.story_flags[FLAG] = true
	_seal()
	_sfx("bell_toll", GATE)
	if Lx.events != null:
		Lx.events.save_requested.emit(FLAG)


## Wick comes out of town through the arch: the heap is shoved down the court from behind.
func _from_town() -> bool:
	return LxIsland1TutorialFlow.prev_region == TOWN_REGION and Lx.player is Node2D \
			and (Lx.player as Node2D).global_position.distance_to(TOWN_LANDING) <= 40.0


func _tick_clear(previous: float) -> void:
	if previous < CLEAR_DELAY and _elapsed >= CLEAR_DELAY:
		_sfx("stone_break", GATE + Vector2(0, 12))
		_shake(0.3)
	if _elapsed < CLEAR_DELAY:
		return
	_rubble.shove(_elapsed - CLEAR_DELAY, _shove_from)
	if _elapsed >= CLEAR_TIME:
		_rubble.shove(99.0, _shove_from)
		Lx.state.story_flags[CLEAR_FLAG] = true
		_seal()
		if Lx.events != null:
			Lx.events.save_requested.emit(CLEAR_FLAG)
		_sfx("door_open", GATE)
		_beat = Beat.IDLE
		_release_control()


func _make_rubble() -> void:
	_rubble = LxOwArchRubble.new()
	_rubble.name = "ArchRubble"
	_rubble.position = GATE
	add_child(_rubble)


func _seal() -> void:
	var world: LxRegionLoader = Lx.world as LxRegionLoader
	var solids: Array[PackedVector2Array] = _rubble.solid_polygons()
	if not LxDemo.arch_cleared():
		var b: Rect2 = GATE_BLOCK
		solids.append(PackedVector2Array([b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)]))
	world.extra_solids = solids
	world.extra_solid_bounds = Rect2(GATE - Vector2(35, 58), Vector2(70, 140))


func _focus(next: Beat, point: Vector2, seconds: float) -> void:
	_beat = next
	_elapsed = 0.0
	if Lx.camera != null:
		Lx.camera.set_cinematic_focus(point, seconds)


func _return_camera() -> void:
	_beat = Beat.RETURN
	_elapsed = 0.0
	if Lx.camera != null:
		Lx.camera.clear_cinematic_focus(RETURN_TIME)


func _hold_control() -> void:
	if Lx.input != null:
		Lx.input.set_cinematic_hold(true, Vector2.UP)


func _release_control() -> void:
	if Lx.camera != null and Lx.camera.is_cinematic():
		Lx.camera.clear_cinematic_focus(RETURN_TIME)
	if Lx.input != null:
		Lx.input.set_cinematic_hold(false)
	if is_instance_valid(Lx.player) and Lx.player.has_method("prime_input_edges"):
		Lx.player.call("prime_input_edges")


func _draw() -> void:
	if (_done and _beat != Beat.CLEAR and not LxDemo.arch_cleared()) or (_beat == Beat.FALL and _elapsed >= 0.27):
		var seam := PackedVector2Array([
			GATE + Vector2(3, -67), GATE + Vector2(-5, -55), GATE + Vector2(1, -47),
			GATE + Vector2(-9, -32), GATE + Vector2(-7, -20),
		])
		draw_polyline(seam, LxPalette.color("night"), 2.0)
	if _bump_t > 0.0:
		var bu: float = 1.0 - _bump_t / BUMP_FX
		for i: int in range(3 if LxHudFx.flash_reduced() else 6):
			var ba: float = PI + float(i) * PI / 5.0
			var bp: Vector2 = (_bump_at + Vector2(cos(ba) * (3.0 + 7.0 * bu), sin(ba) * (2.0 + 4.0 * bu) - 2.0 * bu)).round()
			draw_rect(Rect2(bp, Vector2.ONE), LxPalette.color("stone" if i % 2 == 0 else "mauve"))
	if _beat == Beat.FALL and _elapsed >= CRACK_TIME:
		_draw_dust()
	elif _beat == Beat.CLEAR and _elapsed >= CLEAR_DELAY:
		_draw_shove_dust()
	elif _beat == Beat.ROAD or (_beat == Beat.MANOR and _elapsed < EAST_PAN):
		var east: bool = _beat == Beat.MANOR
		var a: Vector2 = ROAD_TURN if east else GATE + Vector2(0, 22)
		var b: Vector2 = LxOwManorGate.CENTER if east else ROAD_TURN
		var progress: float = _elapsed / (EAST_PAN if east else ROAD_PAN)
		for i: int in range(4):
			var u: float = clampf(progress - float(i) * 0.075, 0.0, 1.0)
			var p: Vector2 = a.lerp(b, smoothstep(0.0, 1.0, u)).round()
			draw_rect(Rect2(p, Vector2(3, 2) if i == 0 else Vector2.ONE), LxPalette.color("gold" if i == 0 else "apricot"))


func _draw_dust() -> void:
	var reduced: bool = LxHudFx.flash_reduced()
	var u: float = clampf((_elapsed - CRACK_TIME) / (LAND_TIME - CRACK_TIME), 0.0, 1.0)
	for i: int in range(9 if reduced else 20):
		if u > 0.7 and i % 2 == 0:
			continue
		var a: float = float(i) * 2.399
		var distance: float = 8.0 + 31.0 * u * fposmod(float(i) * 0.37 + 0.3, 1.0)
		var p: Vector2 = (GATE + Vector2(cos(a) * distance, 14.0 + sin(a) * distance * 0.42 - 10.0 * u)).round()
		draw_rect(Rect2(p, Vector2(2, 2) if i % 4 == 0 else Vector2.ONE), LxPalette.color("stone" if i % 3 == 0 else "mauve"))


func _draw_shove_dust() -> void:
	var u: float = clampf((_elapsed - CLEAR_DELAY) / (CLEAR_TIME - CLEAR_DELAY), 0.0, 1.0)
	for i: int in range(8 if LxHudFx.flash_reduced() else 16):
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var p: Vector2 = (GATE + Vector2(side * (6.0 + 18.0 * u * fposmod(float(i) * 0.37, 1.0)),
				10.0 + 50.0 * u * fposmod(float(i) * 0.61 + 0.2, 1.0) - 6.0 * u)).round()
		if u < 0.85 or i % 3 == 0:
			draw_rect(Rect2(p, Vector2(2, 2) if i % 4 == 0 else Vector2.ONE), LxPalette.color("stone" if i % 3 == 0 else "mauve"))


func _sfx(id: String, point: Vector2) -> void:
	if Lx.events != null:
		Lx.events.sfx_requested.emit(id, point, true)


func _shake(amount: float) -> void:
	if Lx.events != null:
		Lx.events.shake_requested.emit(amount * (0.5 if LxHudFx.flash_reduced() else 1.0))


func _all_lit() -> bool:
	if Lx.state == null:
		return false
	for beacon: String in BEACONS:
		if not Lx.state.lit_beacons.has(beacon) and not bool(Lx.state.story_flags.get(beacon, false)):
			return false
	return true
