class_name LxValetIntro
extends Node
## CUT VALET (docs/fullgame/compete/work/CUT_VALET.md, round 3): the Clockwork Valet at his far workbench, once per save,
## the first time Wick comes into the workshop. Marwan (2026-12-08): "Make him in the other desk, far across the room,
## and the toy should already be on the desk, and he's fixing it. He's right in the middle of the desk with his back
## to us, so the camera pans to him." The toy is the north-east bench's spare clock (clock_r5_ne, ws_bench_clock): it
## stays on the desk and does nothing until his wind wakes it in the fight, as valet_clocks.gd always has.
## Wordless, letterboxed, about 4.4 s:
##   before  he stands at the middle of the north-east workbench, far across the workshop from the kitchen door, his
##           back to Wick, bent over his work (`bench_work`), the clock on the desk at his left hand
##   0.00    letterbox in, the HUD out, Wick held; the camera on Wick
##   0.35    the camera pans across the room to him (eased, 1.7 s); his key notches, ratchet ticks, glints at the clock
##   2.60    his key flares gold: the opening's mark (his back is the way in)
##   4.40    the camera pans back toward Wick as the bars leave; he keeps working, back turned, until a blow on his
##           back starts the fight, exactly as before (valet_opening.gd)
## Hold E / Space / Enter (after 0.35 s, for 0.45 s) to skip to the end. Story flag FLAG is set as it starts. Once it
## has played, he waits at that desk on every visit and retry (prepare). Headless runs never see it unless
## `-- valet_intro=1`, but he waits at the desk there too (round 4); `-- valet_desk=0` = the old hub start.

const FLAG: String = "valet_intro_seen"
const CLOCK_ID: String = "clock_r5_ne"
const LAMP_ID: String = "lamp_r5_ne"
const DESK_STAND: Vector2 = Vector2(342.0, 72.0) # the middle of the north-east bench (x 344), the clock at his left hand
const POSE: String = "bench_work"
const T_PAN: float = 0.35
const PAN_S: float = 1.7
const T_SHOW: float = 2.6
const T_END: float = 4.4
const BACK_S: float = 1.0
const TICK_EVERY: float = 0.45
const SKIP_HOLD: float = 0.45
const BAR_S: float = 0.35
const START_AFTER: float = 0.5
const SKIP_AT: Vector2 = Vector2(296.0, 169.0)
const ROWS: Array[int] = [0, 1, 2, 1, 0]

static var force: int = -1 # -1 auto (on in a window), 0 off, 1 on (tests)

var v: LxClockworkValetBoss = null
var active: bool = false
var done: bool = false
var at_desk: bool = false
var t: float = 0.0
var stats: Dictionary = {}
var _fired: Dictionary = {}
var _skip_t: float = 0.0
var _skipped: bool = false
var _tick_t: float = 0.0
var _light_t: float = 0.0
var _ui: CanvasLayer = null
var _glint: Glint = null


## A small gold glint on the clock's key each time he turns his screwdriver (drawn only).
class Glint extends Node2D:
	var k: float = 0.0

	func _draw() -> void:
		if k <= 0.0: return
		var PAL: Dictionary = LxPalette.PAL
		var c: Color = (PAL["cream"] if k > 0.5 else PAL["gold"]) as Color
		draw_rect(Rect2(Vector2(-1.0, -1.0), Vector2(3.0, 1.0)), c)
		draw_rect(Rect2(Vector2(0.0, -2.0), Vector2(1.0, 3.0)), c)


static func enabled() -> bool:
	var f: int = force
	for a: String in OS.get_cmdline_user_args():
		if a == "valet_intro=0": f = 0
		elif a == "valet_intro=1": f = 1
	if f >= 0: return f == 1
	return DisplayServer.get_name() != "headless"


## He waits at the desk in every run, as real play does after the scene (round 4: checks and bots fight from there
## too); `-- valet_desk=0` puts him back at the dial's hub (240, 160) for A/B.
static func desk_default() -> bool:
	return not ("valet_desk=0" in OS.get_cmdline_user_args())


static func seen() -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get(FLAG, false))


## Still to come in this save (and allowed in this run).
static func pending() -> bool:
	if Lx.state == null or seen() or bool(Lx.state.story_flags.get("manor_miniboss_done", false)): return false
	return enabled()


func _init(p_v: LxClockworkValetBoss = null) -> void:
	v = p_v
	name = "LxValetIntro"


## His pose for the brain (pose_anim): at the desk, working, until the blow on his back wakes him.
func anim() -> String:
	if v == null: return ""
	if active: return POSE
	if at_desk and v.opening.waiting and v.boss_state == LxBossBase.BossState.IDLE: return POSE
	return ""


## At his spawn and every reset (a room's title card holds every foe still for its first seconds, so he is posed here):
## at the far desk before the scene, and on every visit after it.
func prepare() -> void:
	at_desk = false
	if v == null or active:
		return
	if (pending() or desk_default()) and _item(LAMP_ID) != null: # only in his own workshop
		_place(DESK_STAND)
		at_desk = true
		v.set_meta(&"anim_override", POSE)


## From the brain each tick while he waits (unfrozen): start once Wick is in the room and nothing else is on screen.
func waiting_tick() -> void:
	if done or active or v == null or not v.is_inside_tree() or not pending():
		return
	if v.opening.t >= START_AFTER and not LxFairness.cards_open() and is_instance_valid(Lx.player) and Lx.player is Node2D:
		begin()


## Him at the desk, facing its lamp (the opening's gaze): his back to the kitchen door; the back hit area follows.
func _place(at: Vector2) -> void:
	v.pos = at
	v.position = at.round()
	var lamp: Object = _item(LAMP_ID)
	v.opening.gaze = (lamp.get("pos") as Vector2) if lamp != null else at + Vector2(0.0, -20.0)
	if v.has_meta(LxHurtShape.EXTRA): v.remove_meta(LxHurtShape.EXTRA)
	v.opening._pose()


## The scene starts (also the test's way in).
func begin() -> void:
	if active or done or v == null: return
	if not at_desk: _place(DESK_STAND); at_desk = true
	Lx.state.story_flags[FLAG] = true
	active = true; t = 0.0; _fired.clear(); _skip_t = 0.0; _skipped = false; _tick_t = 0.0
	stats = {"start_wick": _wick(), "begin_frame": Engine.get_physics_frames()}
	v._intro_show = false # the key's big gold mark comes with the flare (T_SHOW)
	LxCinematic.begin(self, (v.pos - _wick()).normalized(), BAR_S)
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.set_cinematic_focus(_wick().round(), 0.0)
	_make_glint()
	_make_ui()


## From the brain's tick, before its frozen check (LxFairness holds him under this scene's letterbox): the timeline runs
## with the sim, so it waits out a pause or a menu like the game does.
func sim_tick(dt: float) -> void:
	if not active or v == null or not is_instance_valid(v):
		return
	t += dt
	_tick_skip(dt)
	if not active: return
	_stage(dt)
	v.set_meta(&"anim_override", POSE)
	v.set_meta(&"lx_pose_hold", t)
	v.queue_redraw()
	if _ui != null and is_instance_valid(_ui) and _ui.has_meta(&"node"):
		(_ui.get_meta(&"node") as Node2D).queue_redraw()
	if t >= T_END:
		finish()


func _stage(dt: float) -> void:
	var cam_ok: bool = Lx.camera != null and is_instance_valid(Lx.camera)
	if _once("pan", T_PAN) and cam_ok:
		Lx.camera.set_cinematic_focus((v.pos + Vector2(-10.0, -26.0)).round(), PAN_S) # him and the desk, the clock in frame
	v._key_spin += dt * 2.0 # his key notching while he works
	_tick_t -= dt
	if _tick_t <= 0.0:
		_tick_t = TICK_EVERY
		v.stage.play_sfx("d4j_valet_ratchet", v.pos)
		if _glint != null and is_instance_valid(_glint): _glint.k = 1.0
	if _glint != null and is_instance_valid(_glint):
		_glint.k = maxf(0.0, _glint.k - dt / 0.22)
		_glint.queue_redraw()
	if _once("show", T_SHOW):
		v._intro_show = true # the opening: the key big and gold on his back, the gaze line to his bench lamp
		v.stage.play_sfx("d4j_fm_wind", v.pos)
		stats["show_t"] = t
	_lights(dt)


## His key's warm breath once it flares (valet_opening._glow does it again when he ticks).
func _lights(dt: float) -> void:
	_light_t -= dt
	var dl: LxDarknessLayer = LxDarknessLayer.active_instance
	if _light_t > 0.0 or dl == null or not is_instance_valid(dl) or t < T_SHOW:
		return
	_light_t = 0.12
	dl.add_burst_light(v.pos + LxValetOpening.DRAW.key_at(v, Vector2.ZERO), 28.0, 0.7, 0.2)


func _make_glint() -> void:
	if _glint != null or v.get_parent() == null: return
	var c: Object = _item(CLOCK_ID)
	if c == null or not c.has_method("top_pos"): return
	_glint = Glint.new()
	_glint.position = (c.call("top_pos") as Vector2) + Vector2(5.0, -12.0) # the clock's key, at its shoulder
	_glint.z_index = 2
	v.get_parent().add_child(_glint)
	if not tree_exiting.is_connected(_free_glint): tree_exiting.connect(_free_glint)


func _item(id: String) -> Object:
	var ctx: Node = v.world_ctx if (v.world_ctx != null and is_instance_valid(v.world_ctx)) else Lx.world
	if ctx == null or not is_instance_valid(ctx) or not ctx.has_method("get_interactables"): return null
	for it: Variant in ctx.call("get_interactables") as Array:
		if it is LxInteractable and is_instance_valid(it) and (it as LxInteractable).id == id: return it
	return null


func _once(key: String, at: float) -> bool:
	if _fired.has(key) or t < at: return false
	_fired[key] = true
	return true


func _wick() -> Vector2:
	return (Lx.player as Node2D).global_position if (is_instance_valid(Lx.player) and Lx.player is Node2D) else v.pos


func skip_visible() -> bool: return active and not _skipped and t > 0.6 and t < T_END - 0.4


## Hold E / Space / Enter (after 0.35 s) to go straight to the end.
func _tick_skip(dt: float) -> void:
	if _skipped:
		return
	var down: bool = Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) \
			or Input.is_action_pressed("lx_interact") or (t > 0.35 and LxTouchUi.skip_pressed(self))
	_skip_t = _skip_t + dt if (down and t > 0.35) else 0.0
	if _skip_t >= SKIP_HOLD:
		skip_now()


func skip_now() -> void:
	if not active: return
	_skipped = true
	stats["skipped_at"] = t
	finish()


## The hand-over (also the skip's end state): he stays at the desk, back turned, working; the camera pans back.
func finish() -> void:
	if not active: return
	active = false
	done = true
	stats["end_t"] = t
	stats["end_frame"] = Engine.get_physics_frames()
	_free_glint()
	if v != null and is_instance_valid(v):
		if v.has_meta(&"lx_pose_hold"): v.remove_meta(&"lx_pose_hold")
		v._intro_show = true
		v._anim_name = ""
	LxCinematic.end(BAR_S)
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.is_cinematic(): Lx.camera.clear_cinematic_focus(BACK_S)
	if _ui != null and is_instance_valid(_ui): _ui.queue_free()
	_ui = null


func _free_glint() -> void:
	if _glint != null and is_instance_valid(_glint): _glint.queue_free()
	_glint = null


## A reset mid-scene: everything back at once.
func abort() -> void:
	if active:
		finish()


func _make_ui() -> void:
	if _ui != null or not is_inside_tree(): return
	_ui = CanvasLayer.new()
	_ui.layer = 11
	var node := Node2D.new()
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.draw.connect(_draw_skip.bind(node))
	node.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui.add_child(node)
	add_child(_ui)
	_ui.set_meta(&"node", node)


## The hold-to-skip mark in the bottom bar (three chevrons filling gold as the key is held, as on the beacons).
func _draw_skip(node: Node2D) -> void:
	var modal: bool = Lx.ui != null and Lx.ui.has_method("is_modal_open") and bool(Lx.ui.call("is_modal_open"))
	if not skip_visible() or modal: return
	var fill: float = clampf(_skip_t / SKIP_HOLD, 0.0, 1.0)
	for k: int in range(3):
		var col: Color = LxPalette.PAL["gold" if fill * 3.0 > float(k) else "mauve"] as Color
		for r: int in range(ROWS.size()):
			node.draw_rect(Rect2(SKIP_AT + Vector2(float(k * 5 + ROWS[r]), float(r - 2)), Vector2(2.0, 1.0)), col)
