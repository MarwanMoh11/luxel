extends Node
## Cutscene A, "The Curfew Bell" (docs/fullgame/compete/work/DRAFT_CUTSCENES.md section A, CUT_KEEPER.md): the hunt's
## start, played once per save (story flag demo_curfew_bell_seen) in belfry_forecourt once the Clapper has seated and
## the great door has been seen. Wordless, ~7 s, letterboxed (every foe freezes under it: LxFairness), Wick held:
##   0.0  letterbox in, the HUD out
##   0.35 the road bell stirs by itself; 0.9 it tolls once, low and wrong (its toll pitched down); the music dies;
##        Wick turns to it
##   1.9  the lamps die from the far end of the road toward Wick, one snuff and a thread of smoke each
##   then only his lantern is lit; Pip ducks behind him; silence
##   +0.3 KEEPRISE: a pool of tar spreads in the dark end, drinking the ground's light (rise_fx.gd); +0.9 he climbs out
##        of it like a pit (KEEPFIX2, anim `climb`, 3.19 s): crown, a claw slaps on the rim, the other, two heaves with a
##        straining hold, a leg over the edge, he stands and pulls the snuffer up; a low breath; the camera leans
##   +2.65 standing, the pool drawn back under him: his eye opens (drawn above the night)
##   +1.3 he steps toward the edge of Wick's light; letterbox out; LxDemoHunt.start(): FACE THE CURFEW KEEPER and the
##        hunt runs exactly as before (his dread beat, scream, first blow).
## Hold E / Space / Enter to skip (straight to the end state). The camera leaves Wick only inside the letterbox.

const TOLL_SFX: String = "res://luxel/audio/sfx/bell_toll_heavy.ogg"
const BREATH_SFX: String = "res://luxel/audio/sfx/keeper_dread_enter.ogg"
const SWAY_AT: float = 0.35
const TOLL_AT: float = 0.9
const LAMPS_AT: float = 1.9
const LAMP_GAP: float = 0.42
const LAMPS_MIN: float = 1.0
const HUSH_S: float = 0.9      # only his lantern, Pip hides, silence
const EYE_OPEN_S: float = 0.35 # the eye opens over this long
const STARE_S: float = 0.9     # the eye alone, the camera leaning
const STEP_S: float = 0.8      # he steps toward the light
const STEP_SPEED: float = 26.0
const REVEAL_D: float = 112.0  # the dark end: this far from Wick, toward the door he came in by
const LEAN: float = 0.62       # of the way from Wick to the Keeper's body (V20B: his whole rise framed, Wick still in shot)
const SKIP_HOLD: float = 0.45
const WIDE_S: float = 1.3      # CUT CINEMA: the view eases out from the sway
const SKIP_UI_AT: Vector2 = Vector2(24.0, 11.0) # from the bottom-right corner
const ROWS: Array[int] = [0, 1, 2, 1, 0]
const RiseFx := preload("res://luxel/enemies/curfew_keeper/rise_fx.gd")
const POOL_AT: float = 0.3     # KEEPRISE: after the last lamp, a pool of tar spreads in the dark end
const RISE_LEN: float = RiseFx.RISE_S # he climbs out of it (KEEPFIX2: the sprite's `climb`, 22 frames, a pit climb)
const EYE_AFTER: float = 0.25  # standing, the pool drawn back under him: then the eye ignites

var hunt: LxDemoHunt = null
var t: float = 0.0
var stage: String = "in" # in | toll | lamps | hush | rise | eye | step | done
var snuffed: int = 0      # lamps the scene put out (curfew_bell_check)
var skipped: bool = false
var keeper: LxCurfewKeeperBrain = null
var _lamps: Array[LxInteractable] = []
var _lamp_next: float = LAMPS_AT
var _lamps_end: float = -1.0
var _reveal: Vector2 = Vector2.INF
var _bell: Node = null
var _fired: Dictionary = {}
var _skip_t: float = 0.0
var _pip_on: bool = false
var _toll: AudioStreamPlayer = null
var _breath: AudioStreamPlayer = null
var _world_layer: CanvasLayer = null
var _eye: Node2D = null
var _ui_layer: CanvasLayer = null
var _ui: Node2D = null
var _pool_u: Node2D = null # KEEPRISE: the pool, under his sprite / its rim and the light drawn in, above the night
var _pool_o: Node2D = null


func _wick() -> LxWick:
	return Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var w: LxWick = _wick()
	if w == null or Lx.world == null:
		queue_free()
		return
	w.release_fire() # no hits can land: every foe freezes under the letterbox (LxFairness)
	_bell = Lx.world.call("find_interactable", "bell_forecourt_dawn") if Lx.world.has_method("find_interactable") else null
	var door: Vector2 = hunt.get("_door") as Vector2 if hunt != null else Vector2.INF # where Wick came in (at arrival)
	if not door.is_finite():
		door = w.global_position + Vector2(96.0, 48.0)
	_reveal = _reveal_point(w.global_position, door)
	LxCinematic.begin(self, _face(w, _reveal), 0.3) # bars, every HUD piece out, Wick held (CUT CINEMA)
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.set_cinematic_focus(w.global_position, 0.2)
	_toll = _player(TOLL_SFX, 0.62, -1.0)
	_breath = _player(BREATH_SFX, 0.72, -6.0)
	_world_layer = CanvasLayer.new()
	_world_layer.layer = 8 # above the darkness (5) and the dread (6): the eye reads in the night
	_world_layer.follow_viewport_enabled = true
	add_child(_world_layer)
	_eye = Node2D.new()
	_eye.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_eye.draw.connect(_draw_eye)
	_world_layer.add_child(_eye)
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 11
	add_child(_ui_layer)
	_ui = Node2D.new()
	_ui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ui.draw.connect(_draw_skip)
	_ui_layer.add_child(_ui)
	LxPlaytestLog.note("curfew_bell", {"region": Lx.state.region_id})


## Where he stands when the eye opens: toward the door Wick came in by, on ground, in the dark past the lantern.
func _reveal_point(wp: Vector2, door: Vector2) -> Vector2:
	var d: Vector2 = door - wp
	var dir: Vector2 = d.normalized() if d.length() > 8.0 else Vector2(1.0, 0.4).normalized()
	dir = Vector2(dir.x, clampf(dir.y, -0.55, 0.55)).normalized() # the screen is wide and he is tall: mostly sideways
	var p: Vector2 = wp + dir * minf(REVEAL_D, maxf(d.length(), 72.0))
	var w: Node = Lx.world
	if w.has_method("get_bounds"):
		var b: Rect2 = w.call("get_bounds") as Rect2
		p = Vector2(clampf(p.x, b.position.x + 20.0, b.end.x - 20.0), clampf(p.y, b.position.y + 40.0, b.end.y - 12.0))
	if w.has_method("find_nearest_safe_point"):
		p = w.call("find_nearest_safe_point", p) as Vector2
	return p


func _face(w: LxWick, at: Vector2) -> Vector2:
	return (at - w.global_position).normalized() if at.is_finite() and at.distance_to(w.global_position) > 1.0 else Vector2.DOWN


func _player(path: String, pitch: float, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load(path) as AudioStream
	p.pitch_scale = pitch
	p.volume_db = db
	p.bus = LxAudioService.BUS_SFX if AudioServer.get_bus_index(LxAudioService.BUS_SFX) >= 0 else &"Master"
	add_child(p)
	return p


func _in_play() -> bool:
	var f: Variant = Lx.root.get("flow") if (Lx.root != null and is_instance_valid(Lx.root)) else null
	return f is int and int(f) == LxMain.Flow.PLAY


func _once(key: String, at: float) -> bool:
	if _fired.has(key) or t < at:
		return false
	_fired[key] = true
	return true


func _physics_process(dt: float) -> void:
	if stage == "done":
		return
	var w: LxWick = _wick()
	if w == null or Lx.world == null:
		queue_free()
		return
	if not _in_play() or get_tree().paused:
		return
	t += dt
	_tick_skip(dt, w)
	if stage == "done":
		return
	if keeper != null and is_instance_valid(keeper):
		keeper.queue_redraw() # frozen under the letterbox (LxFairness): the scene poses and draws it
		keeper.visible = _fired.has("pool") # KEEPRISE: nothing in the dark until the pool; then he rises out of it
		keeper.modulate.a = 1.0
		_tick_pool()
	if _once("sway", SWAY_AT):
		_swing(0.45)
		LxCinematic.zoom(LxCinematic.WANT, WIDE_S) # the road and its lamps in one shot (CUT CINEMA)
	if _once("toll", TOLL_AT):
		_do_toll(w)
	if t >= TOLL_AT and t < LAMPS_AT + 0.5 and _bell is Node2D:
		Lx.input.set_cinematic_aim(_face(w, (_bell as Node2D).global_position))
	if t >= LAMPS_AT:
		_tick_lamps(w)
	if _lamps_end < 0.0:
		return
	if _once("pip", _lamps_end + 0.1):
		_pip_hide(true)
	var pool_at: float = _lamps_end + POOL_AT
	if t < pool_at:
		stage = "hush"
		return
	if _once("pool", pool_at):
		_start_pool()
		_open_eye(w) # V20B: lean onto the pool and ease in while it spreads, so the rise starts framed (no cut-in on it)
		LxCinematic.zoom(1.0, RiseFx.rise_start() + 0.1)
	var rise_at: float = pool_at + RiseFx.rise_start()
	if _once("rise", rise_at):
		_breathe() # the breath: he comes up
	if t < _eye_at():
		stage = "rise"
		_pose("climb", maxf(0.0, t - rise_at))
		return
	_fired["eye"] = true
	if t < _eye_at() + STARE_S:
		stage = "eye"
		_pose("climb", RISE_LEN - 0.01) # risen, still: the eye opens in the dark of the bell
		return
	if t < _eye_at() + STARE_S + STEP_S:
		if stage != "step":
			stage = "step"
			LxCinematic.zoom(1.0, STEP_S + 0.15) # in on him as he steps toward the light
			Lx.input.set_cinematic_aim(_face(w, keeper.pos if keeper != null and is_instance_valid(keeper) else _reveal))
		_step(w, dt, t - _eye_at() - STARE_S)
		return
	_end()


func _swing(amount: float) -> void:
	if _bell != null and is_instance_valid(_bell) and "_swing_t" in _bell:
		_bell.set("_swing_t", amount)
		(_bell as CanvasItem).queue_redraw()


## One low wrong toll: the bell swings by itself, the music dies, Wick turns to it.
func _do_toll(w: LxWick) -> void:
	stage = "toll"
	_swing(0.85)
	if _toll != null:
		_toll.play()
	LxCurfewKeeperBrain.DreadScript.music_cut()
	var at: Vector2 = (_bell as Node2D).global_position if _bell is Node2D else w.global_position
	w.spawn_ring(at + Vector2(0.0, -10.0), 4.0, 40.0, 0.7, LxPalette.color("dusk"), 1.0)
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.04 if LxHudFx.flash_reduced() else 0.08)


## The lamps die from the far end toward Wick.
func _tick_lamps(w: LxWick) -> void:
	if not _fired.has("lamps"):
		_fired["lamps"] = true
		stage = "lamps"
		_lamps = _lit_lamps()
		var wp: Vector2 = w.global_position
		_lamps.sort_custom(func(a: LxInteractable, b: LxInteractable) -> bool: return a.pos.distance_to(wp) > b.pos.distance_to(wp))
		_lamp_next = LAMPS_AT
		_lamps_end = -1.0
	if _lamps_end >= 0.0:
		return
	if not _lamps.is_empty() and t >= _lamp_next:
		var it: LxInteractable = _lamps.pop_front()
		if is_instance_valid(it) and bool(it.get("lit")):
			LxDemoHunt.snuff_one(it, true)
			w.spawn_sparks(it.pos + Vector2(0.0, -16.0), Vector2.UP, 5, LxPalette.color("mauve"), 6.0, 16.0, 1.1) # smoke
			snuffed += 1
		_lamp_next = t + LAMP_GAP
	if _lamps.is_empty() and t >= maxf(_lamp_next - LAMP_GAP + 0.3, LAMPS_AT + LAMPS_MIN):
		_lamps_end = t
		LxDemoHunt.snuff_lamps(false) # any light left (a lamp that lit since): only the lantern now
		_spawn_keeper()


func _lit_lamps() -> Array[LxInteractable]:
	var out: Array[LxInteractable] = []
	for it_v: Variant in (Lx.world.call("get_interactables") as Array):
		if it_v is LxInteractable and is_instance_valid(it_v) and LxDemoHunt.LAMP_KINDS.has((it_v as LxInteractable).kind) \
				and bool((it_v as LxInteractable).get("lit")):
			out.append(it_v as LxInteractable)
	return out


## He is there in the dark before his eye opens (frozen under the letterbox; the scene poses him).
func _spawn_keeper() -> void:
	if keeper != null and is_instance_valid(keeper) or hunt == null:
		return
	hunt.set("_door", _reveal)
	keeper = hunt.spawn_keeper()
	if keeper == null:
		return
	keeper.pos = _reveal
	keeper.position = _reveal.round()
	var w: LxWick = _wick()
	if w != null:
		keeper.facing = (w.global_position - keeper.pos).angle()
	_pose("climb", 0.0)


func _pose(anim: String, at: float) -> void:
	if keeper == null or not is_instance_valid(keeper):
		return
	keeper.set_meta(&"stage_anim", anim)
	keeper.set_meta(&"stage_anim_t", at)


## KEEPRISE: when the eye ignites (s of the scene); INF before the lamps are out.
func _eye_at() -> float:
	return _lamps_end + POOL_AT + RiseFx.rise_start() + RISE_LEN + EYE_AFTER if _lamps_end >= 0.0 else INF


func _start_pool() -> void:
	if keeper == null or not is_instance_valid(keeper):
		_spawn_keeper()
	if keeper == null:
		return
	_pool_u = RiseFx.new() as Node2D
	keeper.add_child(_pool_u)
	_pool_o = RiseFx.new() as Node2D
	_pool_o.set("over", true)
	_pool_o.set("keeper", keeper)
	_world_layer.add_child(_pool_o)
	if Lx.player is LxWick:
		(Lx.player as LxWick).emit_sfx("star_snuff", keeper.pos, false) # the ground drinks the last of the light
	_tick_pool()


func _tick_pool() -> void:
	if not _fired.has("pool"):
		return
	var pt: float = t - (_lamps_end + POOL_AT)
	for n: Node2D in [_pool_u, _pool_o]:
		if n != null and is_instance_valid(n):
			n.set("t", pt)
			n.queue_redraw()
	if _pool_o != null and is_instance_valid(_pool_o) and keeper != null and is_instance_valid(keeper):
		_pool_o.position = keeper.position


func _free_pool() -> void:
	for n: Node2D in [_pool_u, _pool_o]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_pool_u = null
	_pool_o = null


func _open_eye(w: LxWick) -> void:
	if keeper == null or not is_instance_valid(keeper):
		_spawn_keeper()
	Lx.input.set_cinematic_aim(_face(w, _reveal))
	if Lx.camera != null and is_instance_valid(Lx.camera) and keeper != null:
		var body: Vector2 = keeper.pos + Vector2(0.0, -30.0)
		Lx.camera.set_cinematic_focus(w.global_position.lerp(body, LEAN), 0.6)


func _breathe() -> void:
	if _breath != null:
		_breath.play()
		var tw: Tween = create_tween()
		tw.tween_interval(RISE_LEN + EYE_AFTER + STARE_S) # KEEPRISE: it breathes as he rises, fades as he steps
		tw.tween_property(_breath, "volume_db", -40.0, STEP_S + 0.2)


func _step(w: LxWick, dt: float, s: float) -> void:
	if keeper == null or not is_instance_valid(keeper):
		return
	var to: Vector2 = w.global_position
	if keeper.pos.distance_to(to) > 84.0:
		var nxt: Vector2 = keeper.pos.move_toward(to, STEP_SPEED * dt)
		if Lx.world.has_method("is_point_safe") and bool(Lx.world.call("is_point_safe", nxt)):
			keeper.pos = nxt
			keeper.position = nxt.round()
	keeper.facing = (to - keeper.pos).angle()
	_pose("walk", s)


func _pip_hide(on: bool) -> void:
	var pip: LxFireflyCompanion = Lx.companion as LxFireflyCompanion if Lx.companion is LxFireflyCompanion else null
	if pip == null or not is_instance_valid(pip) or pip.state == LxFireflyCompanion.State.ABSENT:
		return
	if on:
		_pip_on = true
		pip.act_driver = self
		pip.state = LxFireflyCompanion.State.ACT
		var w: LxWick = _wick()
		if w != null:
			w.emit_sfx("pip_yelp", pip.pos, false)
	elif _pip_on and pip.act_driver == self:
		_pip_on = false
		pip.act_driver = null
		pip.state = LxFireflyCompanion.State.FOLLOW


## LxFireflyCompanion (State.ACT): Pip tucks in behind Wick, away from the dark end, and trembles there.
func drive_pip(pip: LxFireflyCompanion, dt: float, wick: LxWick) -> void:
	var away: Vector2 = (wick.global_position - _reveal).normalized() if _reveal.is_finite() else Vector2.LEFT
	var goal: Vector2 = wick.global_position + away * 9.0 + Vector2(0.0, -7.0)
	var p: Vector2 = pip.pos.move_toward(goal, 110.0 * dt)
	if p.distance_to(goal) < 1.5 and not LxHudFx.flash_reduced():
		p += Vector2(roundf(sin(t * 47.0)), 0.0)
	pip.vel = (p - pip.pos) / maxf(dt, 0.0001)
	pip.pos = p


func _tick_skip(dt: float, w: LxWick) -> void:
	var down: bool = Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) \
			or Input.is_action_pressed("lx_interact") or (t > 0.35 and LxTouchUi.skip_pressed(self))
	_skip_t = _skip_t + dt if (down and t > 0.35) else 0.0
	_ui.queue_redraw()
	_eye.queue_redraw()
	if _skip_t >= SKIP_HOLD:
		skip(w)


## Straight to the end state: every lamp out, the Keeper in the dark, the hunt on.
func skip(w: LxWick = null) -> void:
	if stage == "done":
		return
	skipped = true
	snuffed += LxDemoHunt.snuff_lamps(false)
	_lamps.clear()
	_spawn_keeper()
	if w != null:
		_swing(0.0)
	_end()


func skip_ratio() -> float:
	return clampf(_skip_t / SKIP_HOLD, 0.0, 1.0)


func _end() -> void:
	if stage == "done":
		return
	stage = "done"
	if keeper != null and is_instance_valid(keeper):
		keeper.visible = true
		keeper.modulate.a = 1.0
		keeper.remove_meta(&"stage_anim")
		keeper.remove_meta(&"stage_anim_t")
		keeper.set("home", keeper.pos)
		if _fired.has("eye") and not skipped:
			keeper.set_meta(&"lx_eye_lit", true) # his dread beat must not ignite the eye a second time (draw.gd, draw_fx.gd)
	_free_pool()
	_release()
	Lx.state.story_flags[LxDemoHunt.FLAG_BELL_SEEN] = true
	if hunt != null and is_instance_valid(hunt):
		hunt.call("start", keeper)
	queue_free()


func _release() -> void:
	_pip_hide(false)
	if _breath != null and _breath.playing and skipped:
		_breath.stop()
	LxCinematic.end(0.3) # input back now; the HUD once the bars have left and the view is home
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.clear_cinematic_focus(0.5)


func _exit_tree() -> void:
	if stage != "done": # a room change mid-scene: give the world back (the scene plays again next time)
		stage = "done"
		_release()
		LxCinematic.abort()


# ---- drawing: his eye above the night, the skip chevrons ----------------------------------------------------

func _draw_eye() -> void:
	if not _fired.has("eye") or keeper == null or not is_instance_valid(keeper) or stage == "done":
		return
	var u: float = clampf((t - _eye_at()) / EYE_OPEN_S, 0.0, 1.0)
	var e: Vector2 = LxCurfewKeeperBrain.DrawScript.point("eye", keeper.facing)
	if not e.is_finite():
		e = Vector2(6.0, -58.0)
	var p: Vector2 = (keeper.position + e).round()
	# V20B KEEPFIX (Marwan: "he has this white thing on his face: remove it"): no slit bar across the bell, only a small
	# cold light where his eye is, kindling (1 px, then 2x1 with a cream core and a faint blue glow round it)
	if u >= 0.35:
		_eye.draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(4.0, 3.0)), Color(LxPalette.color("blue"), 0.45 * u))
	_eye.draw_rect(Rect2(p, Vector2(2.0 if u >= 0.5 else 1.0, 1.0)), LxPalette.color("ice"))
	if u >= 0.7:
		_eye.draw_rect(Rect2(p, Vector2(1.0, 1.0)), LxPalette.color("cream"))


func _draw_skip() -> void:
	if stage == "done" or t < 0.6:
		return
	var vs: Vector2 = LxView.size() # a 320x180 layer (LxCinematic scales it with the canvas)
	var at: Vector2 = vs - SKIP_UI_AT
	if LxView.look: # the wide look draws this layer at the UI scale: the real screen's corner (round 2, UI.md Asks)
		at = LxView.screen_rect(_ui).end - SKIP_UI_AT
	var fill: float = skip_ratio()
	for k: int in range(3):
		var col: Color = LxPalette.PAL["gold" if fill * 3.0 > float(k) else "mauve"] as Color
		for r: int in range(ROWS.size()):
			_ui.draw_rect(Rect2(at + Vector2(float(k * 5 + ROWS[r]), float(r - 2)), Vector2(2.0, 1.0)), col)
