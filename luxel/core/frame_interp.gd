class_name LxInterp
extends RefCounted
## Render interpolation (big screens, package A1; docs/fullgame/bigscreen/AUDIT.md section 3A, WP_A1.md).
## The game simulates at a fixed 60 Hz (main.gd step_sim). On a 120/144/165 Hz screen most drawn frames used to show
## the same tick, then jump. With this on, every rendered frame shows each moving node between its last two tick
## positions (alpha = how far the clock is toward the next tick), so motion has an even cadence at any refresh rate.
##
## How it works (the "swap"): before each tick every tracked node gets its true sim position back (begin_tick), the
## tick moves things as always (gameplay, bots and tests only ever see sim positions), the tick's end is recorded
## (end_tick), and each rendered frame writes the blended position (apply_frame). Only local `position` is blended
## (children ride their parent). A node something else moved outside the tick (a cutscene's _process, a tween) is
## left alone: it shows where that code put it, as today. A jump over SNAP_PX in one tick is shown as a cut.
## Tracked: Wick and everything in the world's y-sort root, its Interactables and Enemies layers, the floor
## interactables, plus anything passed to track(); and the camera (LxCameraRig: its unrounded centre).
##
## Flag: `-- interp=0` = today's behaviour exactly; `-- interp=1` forces it on. Default: on in the game itself;
## off headless, in Movie Maker and in test/capture scenes (res://tests/...), so bots and checks are unchanged.
##
## API for other packages: begin_tick(), alpha(), vis(node), blend(prev, curr), snap(v), reset(node), track(node),
## enabled(). Package B (present.gd) sets `present_grid` (1/S for a sub-pixel camera; 1.0 = whole game pixels).

const SNAP_PX: float = 32.0 # a tracked node that moves further than this in one tick is cut, never slid
const EARLY_PRIORITY: int = -100000
const LATE_PRIORITY: int = 100000
const CONTAINERS: PackedStringArray = ["Interactables", "Enemies"]
const SKIP: PackedStringArray = ["ScenerySort"] # static props: never moved by the tick

## Whole game pixels today; package B sets 1/S on the big canvas so the camera can sit between game pixels.
static var present_grid: float = 1.0
## Test hook: >= 0 replaces Engine.get_physics_interpolation_fraction() (interp_check simulates 144/165 Hz).
static var alpha_override: float = -1.0

static var _on: bool = false
static var _env_ok: bool = true # false headless, in Movie Maker and in test scenes unless `interp=1` (install sets it)
static var _recs: Dictionary = {} # instance id -> Rec
static var _extra: Array[Node2D] = []
static var _cam_prev: Vector2 = Vector2.ZERO
static var _cam_curr: Vector2 = Vector2.ZERO
static var _cam_ready: bool = false
static var _jitter_saved: float = -1.0
static var _scan_sig: int = -1 # child counts of the scanned layers at the last full scan
static var _scan_n: int = 0
static var _early: Node = null
static var _tick_open: bool = false # begin_tick ran and end_tick (or a rendered frame) has not closed it yet
static var _late: Node = null


class Rec:
	var node: Node2D
	var prev: Vector2
	var curr: Vector2
	var shown: Vector2
	var showing: bool = false
	var cut: bool = false
	var rider: Node2D = null # a top_level child (Wick's lantern, Pip): its parent, see _ride()
	var off_prev: Vector2 = Vector2.ZERO # its offset from that parent at the tick's start and end (global)
	var off_curr: Vector2 = Vector2.ZERO

	func _init(n: Node2D) -> void:
		node = n
		prev = n.position
		curr = n.position


## Creates the two helper nodes under `host` (main.gd). Reads `interp=0|1`; picks the default otherwise.
static func install(host: Node) -> void:
	_recs.clear()
	_extra.clear()
	_cam_ready = false
	_tick_open = false
	_scan_sig = -1
	alpha_override = -1.0
	var want: bool = default_wanted()
	_env_ok = want
	for a: String in OS.get_cmdline_user_args():
		if a == "interp=0": want = false
		elif a == "interp=1":
			want = true
			_env_ok = true
	if host != null:
		_early = _Pump.new(true)
		_early.name = "InterpEarly"
		host.add_child(_early)
		_late = _Pump.new(false)
		_late.name = "InterpLate"
		host.add_child(_late)
	set_enabled(want, true)


static func default_wanted() -> bool:
	if DisplayServer.get_name() == "headless" or OS.has_feature("movie"):
		return false
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return not (tree != null and tree.current_scene != null and tree.current_scene.scene_file_path.begins_with("res://tests/"))


static func enabled() -> bool:
	return _on


## The player's SMOOTH MOTION option calls this. A run where it must stay off (headless, Movie Maker, test and capture
## scenes, so bots and checks never change) ignores a request to turn it on unless `force` (tests that measure it).
static func set_enabled(on: bool, force: bool = false) -> void:
	if on and not force and not _env_ok:
		return
	if on == _on:
		return
	if not on:
		_restore_all()
		if _jitter_saved >= 0.0:
			Engine.physics_jitter_fix = _jitter_saved
		_jitter_saved = -1.0
	else:
		_jitter_saved = Engine.physics_jitter_fix
		Engine.physics_jitter_fix = 0.0 # jitter fix bends tick times toward frames; interpolation wants them even
		_recs.clear()
		_cam_ready = false
		_scan_sig = -1
	_tick_open = false
	_on = on


## How far the clock is from the last tick to the next (0..1). 1.0 when off (= the latest tick, today's picture).
static func alpha() -> float:
	if not _on:
		return 1.0
	if alpha_override >= 0.0:
		return clampf(alpha_override, 0.0, 1.0)
	return clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)


## Where `node` is drawn this frame, in global coordinates (its sim position when off or untracked).
static func vis(node: Node2D) -> Vector2:
	if node == null or not is_instance_valid(node):
		return Vector2.ZERO
	if not _on:
		return node.global_position
	var r: Rec = _recs.get(node.get_instance_id()) as Rec
	if r == null or not node.is_inside_tree():
		return node.global_position
	var a: float = alpha()
	if _rides(r):
		return vis(r.rider) + r.off_curr.round()
	var local: Vector2 = r.prev.lerp(r.curr, a)
	var par: Node2D = node.get_parent() as Node2D
	return par.global_transform * local if par != null and not node.top_level else local


## For data that is not a node (bolts, trails): its position this frame from its last two tick positions.
static func blend(prev: Vector2, curr: Vector2) -> Vector2:
	return curr if not _on else prev.lerp(curr, alpha())


## Rounded to the present grid (whole game pixels today; 1/S once package B's big canvas is on).
static func snap(v: Vector2) -> Vector2:
	if present_grid <= 0.0 or is_equal_approx(present_grid, 1.0):
		return v.round()
	return (v / present_grid).round() * present_grid


## A teleport: `node` is shown at its current position at once, with no slide. Wick calls it in reset_for_room.
static func reset(node: Node2D) -> void:
	if node == null or not is_instance_valid(node):
		return
	var r: Rec = _recs.get(node.get_instance_id()) as Rec
	if r == null:
		return
	if r.showing and node.position == r.shown:
		node.position = r.curr
	r.showing = false
	r.prev = node.position
	r.curr = node.position
	r.cut = true


## The camera jumped (snap_to): show it at `center` from now on, no slide.
static func cut_camera(center: Vector2) -> void:
	_cam_prev = center
	_cam_curr = center
	_cam_ready = true


static func tracked_count() -> int:
	return _recs.size()


## Track a node that lives outside the scanned layers (it must move only inside the tick).
static func track(node: Node2D) -> void:
	if node != null and not _extra.has(node):
		_extra.append(node)


## Top of every sim tick (main.gd step_sim, and the early pump each physics frame): sim positions back in place.
static func begin_tick() -> void:
	if not _on or _tick_open: # the early pump already opened this physics frame (main.gd's call is then a no-op)
		return
	_tick_open = true
	for k: Variant in _recs.keys():
		var r: Rec = _recs[k] as Rec
		if not is_instance_valid(r.node) or not r.node.is_inside_tree():
			_recs.erase(k)
			continue
		var p: Vector2 = r.node.position
		if r.showing:
			if p == r.shown:
				p = r.curr
				r.node.position = p
			r.showing = false
		r.prev = p
		r.curr = p
	_offsets(true)
	var cam: LxCameraRig = Lx.camera
	if cam != null and is_instance_valid(cam):
		cam.interp_restore()
		_cam_prev = _cam_curr


## After every physics frame (the late pump): record where the tick left things; pick up new nodes.
static func end_tick() -> void:
	_tick_open = false
	if not _on:
		return
	_scan()
	_offsets(false)
	for k: Variant in _recs.keys():
		var r: Rec = _recs[k] as Rec
		if not is_instance_valid(r.node) or not r.node.is_inside_tree():
			_recs.erase(k) # freed or removed in the tick (a kill, a room change)
			continue
		r.curr = r.node.position
		if r.cut or r.curr.distance_to(r.prev) > SNAP_PX:
			r.prev = r.curr
			r.off_prev = r.off_curr
			r.cut = false
	var cam: LxCameraRig = Lx.camera
	if cam != null and is_instance_valid(cam):
		_cam_curr = cam.sim_center()
		if cam.take_interp_cut() or not _cam_ready or _cam_curr.distance_to(_cam_prev) > SNAP_PX:
			_cam_prev = _cam_curr
		_cam_ready = true


## Once per rendered frame, before any other _process: show every tracked node between its last two ticks.
static func apply_frame() -> void:
	_tick_open = false
	if not _on:
		return
	_scan()
	var a: float = alpha()
	for pass_riders: bool in [false, true]: # parents first: a rider sits on its parent's drawn position
		for rv: Variant in _recs.values():
			var r: Rec = rv as Rec
			if (r.rider != null) != pass_riders or (not r.showing and r.prev == r.curr and r.rider == null):
				continue # idle (most props and NPCs): nothing to blend, and an outside move on it is left alone
			if not is_instance_valid(r.node):
				continue
			var p: Vector2 = r.node.position
			if p != (r.shown if r.showing else r.curr):
				r.prev = p # moved outside the tick (its own _process, a tween): show it where that code put it
				r.curr = p
				r.showing = false
				continue
			var v: Vector2 = r.prev.lerp(r.curr, a)
			if _rides(r):
				v = r.rider.global_position + r.off_curr.round()
			if v != p:
				r.node.position = v
				r.shown = v
				r.showing = true
	var cam: LxCameraRig = Lx.camera
	if cam != null and is_instance_valid(cam) and _cam_ready:
		cam.interp_show(_cam_prev.lerp(_cam_curr, a))


static func _scan() -> void:
	var w: Node = Lx.world
	if w == null or not is_instance_valid(w):
		return
	var ys: Node = w.call("get_ysort_root") if w.has_method("get_ysort_root") else null
	var fl: Node = w.get_node_or_null("FloorInteractables")
	# Full scans only when a layer's child count changed, or every 30th call (a swap of one node for another).
	var sig: int = _extra.size() + (fl.get_child_count() * 7919 if fl != null else 0)
	if ys != null:
		sig += ys.get_child_count() * 31 + ys.get_instance_id() % 1000003
		for c: Node in ys.get_children():
			if CONTAINERS.has(c.name): sig += c.get_child_count() * (131 if c.name == "Enemies" else 523)
	_scan_n += 1
	if sig == _scan_sig and _scan_n % 30 != 0:
		return
	_scan_sig = sig
	if ys != null:
		for c: Node in ys.get_children():
			if SKIP.has(c.name):
				continue
			if CONTAINERS.has(c.name):
				for g: Node in c.get_children():
					_add(g)
			else:
				_add(c)
	if fl != null:
		for g: Node in fl.get_children():
			_add(g)
	for i: int in range(_extra.size() - 1, -1, -1):
		if not is_instance_valid(_extra[i]):
			_extra.remove_at(i)
		else:
			_add(_extra[i])


static func _add(n: Node, rider_of: Node2D = null) -> void:
	var n2: Node2D = n as Node2D
	if n2 == null or n2.is_queued_for_deletion():
		return
	var id: int = n2.get_instance_id()
	var fresh: bool = not _recs.has(id)
	if fresh:
		var r := Rec.new(n2)
		if rider_of != null:
			r.rider = rider_of
			r.off_prev = n2.global_position - rider_of.global_position
			r.off_curr = r.off_prev
		_recs[id] = r
	if rider_of == null and (fresh or _scan_n % 30 == 0):
		for c: Node in n2.get_children(): # top_level children place themselves in world space each tick
			var c2: Node2D = c as Node2D
			if c2 != null and c2.top_level:
				_add(c2, n2)


## A rider whose offset from its parent held (to the pixel) over the tick rides the parent's drawn position by a
## whole-pixel offset (the lantern in Wick's hand stays in his hand); otherwise it is blended on its own (thrown).
static func _rides(r: Rec) -> bool:
	return r.rider != null and is_instance_valid(r.rider) and r.off_prev.round() == r.off_curr.round()


static func _offsets(start: bool) -> void:
	for k: Variant in _recs.keys():
		var r: Rec = _recs[k] as Rec
		if r.rider == null:
			continue
		if not is_instance_valid(r.rider) or not is_instance_valid(r.node):
			r.rider = null
			continue
		var off: Vector2 = r.node.global_position - r.rider.global_position
		if start:
			r.off_prev = off
		r.off_curr = off


static func _restore_all() -> void:
	for k: Variant in _recs.keys():
		var r: Rec = _recs[k] as Rec
		if is_instance_valid(r.node) and r.showing and r.node.position == r.shown:
			r.node.position = r.curr
	_recs.clear()
	var cam: LxCameraRig = Lx.camera
	if cam != null and is_instance_valid(cam):
		cam.interp_restore()


## Two helper nodes: the early one runs first in every physics frame (begin_tick) and every rendered frame
## (apply_frame); the late one runs last in every physics frame (end_tick). Both run while the tree is paused.
class _Pump extends Node:
	var _early: bool

	func _init(early: bool) -> void:
		_early = early
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_physics_priority = LxInterp.EARLY_PRIORITY if early else LxInterp.LATE_PRIORITY
		process_priority = LxInterp.EARLY_PRIORITY
		set_process(early)

	func _physics_process(_delta: float) -> void:
		if _early: LxInterp.begin_tick()
		else: LxInterp.end_tick()

	func _process(_delta: float) -> void:
		LxInterp.apply_frame()
