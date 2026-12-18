extends Node
## The demo's last scene (LxDemoHunt.begin_steal): the trailer's ending played for real, in beats a first-time player
## can follow (blind round 3, 2026-12-05: the first version read as "a glitched death cut": the rush lane stayed painted
## under the letterbox and the room went black while the theft happened, so nobody saw the lantern taken).
## 1 freeze  the fatal blow lands: everything stops, his tells and rings are wiped, the letterbox comes in, the music
##           stops dead, the camera eases onto the two of them. The room stays as lit as it was.
## 2 crouch  he sees the light: a crouch, no warning shape (nothing here can hurt Wick).
## 3 run     he sprints for the light: in Wick's hand (Wick is the target), or where it lies (Marwan: "he can take the
##           lantern if it's thrown or if it's on Wick").
## 4 devour  (KEEPFIX2: the `eat` anim, see EAT_MAW below: a wide fanged maw, the light pulled all the way in, the
##           jaws snap shut, the glow sinks down his body and dims.) V20B KEEPFIX (Marwan: "he sucks it into his face that is darkness; he shouldn't have a pickup animation
##           after"): he stops where he is, his bell mouth gapes at the light and he inhales it: from the hand it is torn
##           out (Wick knocked back empty-handed), thrown it lifts from where it lay; either way it is pulled, faster
##           and faster, straight into the dark of his bell (drawn above the night, lighting the floor as it goes), a
##           flash and a gong as it goes in, and the bell shuts on it. No claw, no holding it, no walk with it.
## 5 lamps   only then: every lamp in the room dies, one after another, and the dark comes down with them.
## 4b the frame his jaws close on it: a 0.3 s hit-stop, picture and sound (CUT_KEEPER).
## 6 ember   the stolen light dims out in his bell; 7 eye: his eye alone; 8 black, near-silence; 9 beat: in the black
##           the light beats twice inside him (the second lights his outline from inside) and keeps burning, faint,
##           under the card (demo_steal_ember.gd draws it; CUT_KEEPER.md). Then on_done.
## Gameplay is held (cinematic hold, letterbox: every other foe freezes, Wick takes no hits); the Keeper's brain is
## frozen (killed_wick) and this node poses it through its stage_anim metas. The dark is the trailer's last-light pool
## (demo_last_light.gdshader). Timeline in seconds of play (a pause holds it).

const FREEZE_S: float = 0.35    # the blow lands: a held beat
const CROUCH_S: float = 0.5     # he sees the light
const RUN_SPEED: float = 230.0  # the sprint (faster if it is far)
const RUN_MAX_D: float = 220.0  # a Keeper further off comes out of the dark this far away
const GAPE_S: float = 0.3       # the skid and the maw gaping at the light (eat frames 0-2)
const INHALE_S: float = 0.62    # the light pulled into the maw, faster and faster (frames 2-3, the bell heaving)
const SHUT_S: float = 0.36      # lit from inside, then the jaws snap shut on it (frames 4-5): then the gulp
const DEVOUR_S: float = GAPE_S + INHALE_S + SHUT_S
const LAMP_GAP_S: float = 0.16  # lamps die one after another this far apart
const LAMPS_MIN_S: float = 0.7  # the dark takes at least this long to come down
const GULP_FREEZE_S: float = 0.3 # the jaws close: picture and sound held
const KNOCK_SPEED: float = 190.0  # Wick knocked back from the snatch
const SHRINK_SPEED: float = 70.0  # ...and still reeling (px/s, the first part of the devour)
## devour_p2's mouth per frame, side view facing right (tests/luxel/trailer_demo_capture.gd FN_MOUTH); since KEEPFIX2
## only the thrown stand (demo_steal_place) reads it, so where he stops is unchanged.
const MOUTH: Array[Vector2] = [Vector2(27, -21), Vector2(26, -17), Vector2(23, -13), Vector2(23, -11),
	Vector2(28, -31), Vector2(21, -55), Vector2(17, -57), Vector2(9, -59)]
## KEEPFIX2 (Marwan: "he should eat the lantern properly"): the `eat` anim (12 frames, 0.1 s each): 0-2 the maw gapes,
## 2-3 held wide (heaving) while the light is pulled in, 4 lit from inside, 5 the jaws snap shut, 6-9 the gulp sinks
## down his body, 9-11 it dims. Its maw centre per frame and where the swallowed light glows (side view facing right,
## measured on tools/epic/creatures/curfew_keeper.py); the light ends DEEP in the maw before the jaws shut.
const EAT_MAW: Array[Vector2] = [Vector2(25, -50), Vector2(27, -49), Vector2(29, -49), Vector2(29, -48), Vector2(29, -49),
	Vector2(25, -54)]
const EAT_DEEP: Vector2 = Vector2(-4.0, -2.0) # from the maw's centre back into the bell (toward the crown)
const EAT_GLOW: Array[Vector2] = [Vector2(9, -46), Vector2(7, -40), Vector2(5, -35), Vector2(2, -30)] # frames 6-9
const GULP_S: float = 0.8       # the glow sinks from throat to belly (frames 6-9)...
const DIM_S: float = 0.5        # ...and dims there (frames 9-11)
const _Orb = preload("res://luxel/core/demo_steal_orb.gd") # the stolen lantern drawn above the night
const _Drain = preload("res://luxel/core/demo_steal_drain.gd") # D11 KEEPREAD: every light drains into him, his eye alone
const _Ember = preload("res://luxel/core/demo_steal_ember.gd") # CUT_KEEPER: the two beats in the black
const _Place = preload("res://luxel/core/demo_steal_place.gd") # STEALFIX: where he stops, the way round Wick
const SHADER_PATH: String = "res://luxel/core/demo_last_light.gdshader"
const S := LxEnemyBrain.State

var keeper: LxCurfewKeeperBrain = null
var route: String = "wick"
var on_done: Callable = Callable()

var t: float = 0.0
var stage: String = "freeze" # freeze | crouch | run | devour | lamps | ember | eye | black | beat | done
var beat_times: Array[float] = [] # t of each beat in the black (the ember overlay and the checks read it)
var _freeze: float = 0.0     # the jaws' hit-stop left
var _muted: Array[int] = []  # buses muted for it (demo_steal_ember.gd)
var thrown: bool = false     # the lantern was out of Wick's hand: he runs it down where it is
var ambient: float = 1.0     # the room's light outside the pool (1 = as the game draws it, 0 = black)
var snuffed: int = 0         # lamps the scene put out (hunt_check reads it)
var lamps_at_gulp: int = -1  # lit lamps left when the light went into the bell (hunt_check: none died before)
var tells_at_start: int = 0  # danger shapes cleared at the start (hunt_check)
var _fx: float = 1.0          # the Keeper's side of the light (+1 = east): it faces -_fx when it bites
var _stand: Vector2 = Vector2.ZERO
var _path: Array[Vector2] = [] # the run's points, the stand last (round Wick, never through him)
var _light: Vector2 = Vector2.ZERO # world: the light while it is in Wick's hand, out where it lies, or in flight
var _from: Vector2 = Vector2.ZERO  # where the light left from at the snatch
var _speed: float = RUN_SPEED
var _run_t0: float = -1.0
var _bite_t: float = -1.0
var _in_t: float = -1.0       # the light went into his bell
var _inhale_a: float = 0.0    # 0..1 of the light's pull into the mouth (the orb shrinks as it goes)
var _torn: bool = false       # the light was torn from Wick's hand (the inhale's first frame)
var _gulp_t: float = -1.0
var _dark_t: float = -1.0     # the dark is down (ember starts)
var _lamps: Array[LxInteractable] = []
var _lamp_next: float = 0.0
var _lamps_s: float = LAMPS_MIN_S
var _ghost_t: float = 0.0
var _step_t: float = 0.0
var _burst_t: float = 0.0
var _r: float = 122.0
var _pow: float = 1.0
var _layer: CanvasLayer = null
var _rect: ColorRect = null
var _mat: ShaderMaterial = null
var _orb_layer: CanvasLayer = null
var _orb: Node2D = null
var _took: bool = false
var _hid: Array = [] # D10: the tell layers hidden for the scene


func _wick() -> LxWick:
	return Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var w: LxWick = _wick()
	var k: LxCurfewKeeperBrain = keeper
	if w == null or k == null or not is_instance_valid(k):
		queue_free()
		return
	k.set_meta(&"lx_hunt", "steal") # LxFairness: a hunting Keeper freezes under a card, not in its own scene
	k.killed_wick = true # its brain stops from its next tick: this node poses it (_take_over, first frame)
	w.release_fire()
	w.mercy_t = maxf(w.mercy_t, 999.0)
	var lan: LxLantern = w.lantern
	thrown = lan != null and lan.state != LxLantern.State.IN_HAND
	if thrown: # out of his hand: it stops where it is
		_light = lan.pos
		_hold_lantern(lan)
	else:
		_light = _hand(w)
	if lan != null:
		lan.visible = true
	var pl: Dictionary = _Place.place(_light, w.global_position, k.pos, thrown, Lx.world, MOUTH[3], RUN_MAX_D)
	_fx = float(pl["fx"]); _stand = pl["stand"] as Vector2; _path.assign(pl["path"] as Array) # STEALFIX: clear of Wick
	k.pos = pl["kpos"] as Vector2; k.position = k.pos.round()
	_speed = maxf(RUN_SPEED, float(pl["len"]) / 1.2)
	k.facing = (_light - k.pos).angle()
	LxCinematic.begin(self, (k.pos - w.global_position).normalized(), 0.3) # bars, the HUD out, Wick held (CUT CINEMA)
	LxCinematic.zoom(LxCinematic.WANT, 0.9) # wide: his run to the light reads whole
	_focus(_light.lerp(k.pos, 0.5) + Vector2(0.0, -14.0), 0.5)
	if Lx.audio != null:
		Lx.audio.silence_music(0.05) # the music stops dead
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.12 if LxHudFx.flash_reduced() else 0.25)
	var struck: Vector2 = (w.global_position if route == "wick" else k.pos) + Vector2(0.0, -10.0)
	w.spawn_ring(struck, 3.0, 26.0, 0.3, LxPalette.color("cream"), 2.0) # the blow that ended it
	_overlay_on()
	_orb_layer = CanvasLayer.new()
	_orb_layer.layer = 8 # above the darkness (5) and the dread (6): the light reads in the night
	_orb_layer.follow_viewport_enabled = true
	add_child(_orb_layer)
	_orb = _Orb.new()
	_orb.set("owner_steal", self)
	_orb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_orb_layer.add_child(_orb)
	if LxKeepRead.enabled(): # D11: above the last-light dark (the same layer, added after it)
		var dl := CanvasLayer.new(); dl.layer = 9; dl.follow_viewport_enabled = true
		add_child(dl); dl.add_child((_Drain.new() as Node).call("setup", self) as Node)
	var el := CanvasLayer.new(); el.layer = 9; el.follow_viewport_enabled = true # above the dark, after the drain
	add_child(el); el.add_child((_Ember.new() as Node).call("setup", self) as Node)


## The scene starts inside his own tick (the blow that ends it is his attack, or Wick's on him): his state is taken
## over on the scene's first frame, once that tick has finished with its attack.
func _take_over(k: LxCurfewKeeperBrain) -> void:
	_took = true
	tells_at_start = _clear_tells(k)
	k._release_token()
	k.state = S.POSITION
	k.anim_t = 0.0


## Every danger shape of his goes at once: no lane, ring, zone or after-image lingers into the scene.
func _clear_tells(k: LxCurfewKeeperBrain) -> int:
	var n: int = 0
	var mv: RefCounted = k.moves
	if mv != null:
		if str(mv.get("atk")) != "": n += 1
		mv.call("abort", k)
		for key: String in ["zones"]:
			var z: Variant = mv.get(key)
			if z is Dictionary:
				n += (z as Dictionary).size()
				(z as Dictionary).clear()
		var aoe: Variant = mv.get("aoe")
		if aoe is Object and (aoe as Object).get("rings") is Array:
			n += ((aoe as Object).get("rings") as Array).size()
			((aoe as Object).get("rings") as Array).clear()
		(mv.get("ghosts") as Array).clear()
	k.state_timer = 0.0
	k.queue_redraw()
	# D10 (blind round 6, clip 22 00:33.7: a stale charge lane under the letterbox): every shape already handed to the
	# tell layers goes too, and both layers stay hidden for the whole scene (nothing here can hurt Wick)
	LxTellFx._buf.clear()
	for ov: Variant in [LxTellOverlay._inst, LxTellOverlay._ground]:
		if ov is LxTellOverlay and is_instance_valid(ov):
			(ov as LxTellOverlay)._forget(k.get_instance_id()); (ov as LxTellOverlay).visible = false; _hid.append(ov)
	return n


func _hand(w: LxWick) -> Vector2:
	return w.global_position + Vector2(0.0, -8.0)


func _focus(p: Vector2, blend: float) -> void:
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("set_cinematic_focus"):
		Lx.camera.set_cinematic_focus(p, blend)


## A lantern out of Wick's hand waits where it is for him (no auto-return, no recall, no fall) until he takes it.
func _hold_lantern(lan: LxLantern) -> void:
	lan.state = LxLantern.State.HANGING
	lan.vel = Vector2.ZERO
	lan.carrier = null
	lan.hang_timer = maxf(lan.hang_max, 1.0)
	lan.pos = _light
	lan.prev_pos = _light
	lan.global_position = _light.round()


func _exit_tree() -> void:
	for ov: Variant in _hid:
		if is_instance_valid(ov): (ov as CanvasItem).visible = true
	if Lx.input != null:
		Lx.input.set_cinematic_hold(false)
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.clear_cinematic_focus(0.0)
	_letterbox(false)
	_Ember.mute(self, false)
	LxCinematic.abort() # left mid-scene (a room change): the canvas and the HUD back at once


func _letterbox(on: bool) -> void:
	var nar: Variant = Lx.ui.get("narration") if Lx.ui != null else null
	if nar is Object and is_instance_valid(nar) and (nar as Object).has_method("set_letterbox"):
		(nar as Object).call("set_letterbox", on, 0.3)


func _in_play() -> bool:
	var f: Variant = Lx.root.get("flow") if (Lx.root != null and is_instance_valid(Lx.root)) else null
	return f is int and int(f) == LxMain.Flow.PLAY


func _physics_process(dt: float) -> void:
	if stage == "done" or not _in_play():
		_paint()
		return
	var k: LxCurfewKeeperBrain = keeper
	var w: LxWick = _wick()
	if k == null or not is_instance_valid(k) or w == null:
		_finish()
		return
	if not _took:
		_take_over(k)
	if _freeze > 0.0: # the jaws' hit-stop: nothing moves, nothing sounds
		_freeze -= dt
		if _freeze <= 0.0:
			_Ember.mute(self, false)
			w.emit_sfx("star_snuff", k.pos, true)
			w.emit_sfx("snuffer_gulp", k.pos, true)
		_paint()
		return
	t += dt
	w.mercy_t = maxf(w.mercy_t, 999.0)
	if Lx.input != null:
		Lx.input.set_cinematic_aim((k.pos + Vector2(0.0, -24.0) - w.global_position).normalized())
	if _bite_t < 0.0:
		if thrown:
			_hold_lantern(w.lantern)
		else:
			_light = _hand(w)
	if t < FREEZE_S:
		stage = "freeze"
	elif t < FREEZE_S + CROUCH_S:
		_crouch(k)
	elif _bite_t < 0.0:
		_run(k, w, dt)
	else:
		_devour(k, w, dt)
	k.position = k.pos.round()
	_paint()


func _crouch(k: LxCurfewKeeperBrain) -> void:
	if stage != "crouch":
		stage = "crouch"
		k.emit_sfx("keeper_rush_tell")
	k.state = S.POSITION # never TELL: no warning shape in the scene (nothing here can hurt Wick)
	var aim: Vector2 = _path[0] if not _path.is_empty() else _stand # his first stride
	k.facing = (aim - k.pos).angle() if aim.distance_to(k.pos) > 1.0 else k.facing
	k.set_meta(&"stage_anim", "vault_tell")
	k.set_meta(&"stage_anim_t", clampf((t - FREEZE_S) / CROUCH_S, 0.0, 1.0) * 0.6)


func _run(k: LxCurfewKeeperBrain, w: LxWick, dt: float) -> void:
	var mv: RefCounted = k.moves
	if stage != "run":
		stage = "run"
		_run_t0 = t
		k.emit_sfx("keeper_scream")
	k.state = S.COMMIT
	mv.set("atk", "rush"); mv.set("_stage", S.COMMIT); mv.set("running", true)
	k.set_meta(&"stage_anim", "run")
	k.set_meta(&"stage_anim_t", t - _run_t0)
	var before: Vector2 = k.pos
	var step: float = _speed * dt
	while step > 0.0 and not _path.is_empty():
		var d: float = k.pos.distance_to(_path[0])
		k.pos = k.pos.move_toward(_path[0], step)
		step -= d
		if step >= 0.0 and _path.size() > 1: _path.pop_front()
		elif step >= 0.0: break
	mv.set("run_to", k.pos) # the rush's look (run frames, after-images) without its lane: no danger in this scene
	var go: Vector2 = k.pos - before # faces his way, or his prey while he backs out from point blank
	k.facing = (go.angle() if go.dot(_light - before) >= 0.0 else (_light - before).angle()) if go.length() > 0.01 else k.facing
	_ghost_t += dt
	if _ghost_t >= 0.035:
		_ghost_t -= 0.035
		(mv.get("ghosts") as Array).append({"p": before, "f": k.facing, "t": 0.0})
	_step_t += dt
	if _step_t >= 0.11:
		_step_t -= 0.11
		k.emit_sfx("keeper_rush_step")
		mv.call("_kick_dust", k.pos, 3)
		if Lx.events != null:
			Lx.events.shake_requested.emit(0.08 if LxHudFx.flash_reduced() else 0.18)
	if k.pos.distance_to(_stand) > 0.5:
		return
	_snatch(k, w)


## He has it: from the hand, Wick is thrown back empty-handed; from the floor, it lifts. Either way it flies.
func _snatch(k: LxCurfewKeeperBrain, w: LxWick) -> void:
	if LxFinale.enabled() and LxHollow.begin_pull(k, self): return # FINALE2: Wick holds on (luxel/finale/hollow/hollow_pull.gd)
	_bite_t = t
	stage = "devour"
	k.facing = PI if _fx > 0.0 else 0.0
	var mv: RefCounted = k.moves
	mv.call("_kick_dust", k.pos, 5)
	mv.call("abort", k)
	(mv.get("ghosts") as Array).clear()
	_from = _light
	k.emit_sfx("keeper_rush_tell") # the bell gapes: an intake
	_focus(_stand.lerp(_light, 0.4) + Vector2(0.0, -16.0), 0.4) # frame the gap the light crosses and his mouth


func _devour(k: LxCurfewKeeperBrain, w: LxWick, dt: float) -> void:
	var g: float = t - _bite_t
	var u: float = clampf(g / DEVOUR_S, 0.0, 1.0)
	var at: float = _eat_at(g)
	if _dark_t < 0.0 or (stage == "ember" and t - _gulp_t < GULP_S + DIM_S): # the gulp plays on into the dark
		k.state = S.RECOVER
		k.set_meta(&"stage_anim", "eat")
		k.set_meta(&"stage_anim_t", at)
	if _dark_t < 0.0:
		if u < 0.2:
			k.pos.x -= _fx * 26.0 * dt # the skid into the gape
		if _torn and g < GAPE_S + INHALE_S * 0.6 and not thrown:
			_reel(w, dt)
	var mouth: Vector2 = _mouth(k, at) + Vector2(-_fx * EAT_DEEP.x, EAT_DEEP.y) # all the way in, not to the lip
	if _in_t < 0.0:
		if g < GAPE_S: # the light quivers where it is: it feels the pull
			var q := Vector2(roundf(sin(t * 61.0)), 0.0) if not LxHudFx.flash_reduced() else Vector2.ZERO
			_light = (_hand(w) if not thrown else _from) + q
			_from = _light - q
			return
		if not _torn:
			_tear(k, w)
		var s: float = clampf((g - GAPE_S) / INHALE_S, 0.0, 1.0)
		_inhale_a = pow(s, 2.2) # slow, then faster and faster into the dark
		var side := Vector2(-(mouth - _from).y, (mouth - _from).x).normalized()
		_light = _from.lerp(mouth, _inhale_a) + side * sin(s * 19.0) * 2.0 * (1.0 - _inhale_a)
		_burst_t -= dt
		if _burst_t <= 0.0: # the light lights the floor as it goes, sparks streaming ahead of it into the mouth
			_burst_t = 0.06
			if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
				LxDarknessLayer.active_instance.add_burst_light(_light, 30.0, 1.0, 0.14)
			w.spawn_sparks(_light, (mouth - _light).normalized(), 2, LxPalette.color("gold"), 40.0, 110.0, 0.22)
		if s >= 1.0:
			_into_mouth(k, w, mouth)
		return
	_light = mouth if _gulp_t < 0.0 else _glow(k)
	if _gulp_t < 0.0:
		if t - _in_t >= SHUT_S:
			_gulp(k, w)
		return
	if _dark_t < 0.0:
		_lamps_tick(w)
		return
	_ember(k, w, dt, mouth)


## The inhale takes it: from the hand it is torn out (Wick knocked back, empty-handed); thrown, it lifts from the floor.
func _tear(_k: LxCurfewKeeperBrain, w: LxWick) -> void:
	_torn = true
	var lan: LxLantern = w.lantern
	lan.state = LxLantern.State.CARRIED
	lan.carrier = keeper
	lan.vel = Vector2.ZERO
	lan.visible = false # the light in flight is drawn by this scene, above the night
	w.spawn_sparks(_light, Vector2(-_fx, -0.4), 12, LxPalette.color("gold"), 40.0, 120.0, 0.3)
	w.emit_sfx("keeper_drink", _light, true)
	if not thrown:
		w.knock = Vector2(-_fx * KNOCK_SPEED, -20.0)
		w.hurt_flash = 1.0
		w.emit_sfx("wick_hurt", w.global_position, false)
		if Lx.events != null:
			Lx.events.shake_requested.emit(0.15 if LxHudFx.flash_reduced() else 0.3)


func _reel(w: LxWick, dt: float) -> void:
	var back: Vector2 = w.global_position + Vector2(-_fx * SHRINK_SPEED * dt, 0.0)
	var ctx: Node = Lx.world
	if ctx != null and ctx.has_method("collide"):
		back = ctx.call("collide", back, 5.0) as Vector2
	if LxWickCombat.is_safe_ground(ctx, back):
		w.global_position = back
		w.last_pos = back


## The light goes into the bell: a flash and a gong.
func _into_mouth(k: LxCurfewKeeperBrain, w: LxWick, mouth: Vector2) -> void:
	_in_t = t
	k.set_meta(&"stage_anim_t", 0.45) # KEEPFIX2: lit from inside on this very frame (the hit-stop holds it there)
	_inhale_a = 1.0
	_light = mouth
	var fred: bool = LxHudFx.flash_reduced()
	w.spawn_ring(mouth, 2.0, 16.0, 0.25, LxPalette.color("gold"), 1.0) # KEEPFIX2: a glow inside the maw, not a burst
	w.spawn_sparks(mouth, Vector2(_fx, -0.3), 5, LxPalette.color("apricot"), 20.0, 50.0, 0.25)
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.add_burst_light(mouth, 44.0, 0.7 if fred else 1.0, 0.3)
	w.emit_sfx("keeper_wake", mouth, true) # the gong: a toll as it goes in
	w.emit_sfx("bell_slam", mouth, true)
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.3 if fred else 0.6)
		Lx.events.hitstop_requested.emit(0.1)
	lamps_at_gulp = _lit_lamps().size()


## The bell shuts on it; then the lamps die one after another and the dark comes down with them.
func _gulp(k: LxCurfewKeeperBrain, w: LxWick) -> void:
	_gulp_t = t
	stage = "lamps"
	_freeze = GULP_FREEZE_S # the snuff and the gulp sound when it lets go
	_Ember.mute(self, true)
	if Lx.events != null:
		Lx.events.hitstop_requested.emit(GULP_FREEZE_S)
	var mouth: Vector2 = _mouth(k, 0.55)
	_light = _glow(k) # the jaws have shut on it: it is in his throat, and from here it sinks down him
	w.spawn_ring(mouth, 2.0, 10.0, 0.2, LxPalette.color("apricot"), 1.0)
	_lamps = _lit_lamps()
	var wp: Vector2 = w.global_position
	_lamps.sort_custom(func(a: LxInteractable, b: LxInteractable) -> bool: return a.pos.distance_to(wp) < b.pos.distance_to(wp))
	_lamps_s = maxf(LAMPS_MIN_S, float(_lamps.size()) * LAMP_GAP_S)
	_lamp_next = 0.15


func _lamps_tick(w: LxWick) -> void:
	var g: float = t - _gulp_t
	ambient = 1.0 - clampf(g / _lamps_s, 0.0, 1.0)
	_r = lerpf(64.0, 30.0, clampf(g / _lamps_s, 0.0, 1.0))
	w.set_light_scale(lerpf(1.0, 0.5, clampf(g / _lamps_s, 0.0, 1.0)))
	if not _lamps.is_empty() and g >= _lamp_next:
		var it: LxInteractable = _lamps.pop_front()
		if is_instance_valid(it) and bool(it.get("lit")):
			LxDemoHunt.snuff_one(it, true)
			snuffed += 1
		_lamp_next = g + LAMP_GAP_S
	if g >= _lamps_s and _lamps.is_empty():
		snuffed += LxDemoHunt.snuff_lamps(true) # any that lit since
		_dark_t = t
		ambient = 0.0
		stage = "done" if LxFinale.enabled() and LxHollow.begin_fall(keeper) else "ember"


func _ember(k: LxCurfewKeeperBrain, w: LxWick, _dt: float, _mouth: Vector2) -> void:
	LxDemoHunt.snuff_lamps(false) # the stolen light passing by must not relight them
	if _Ember.tick(self, k, w, t - _dark_t): # ember, eye, black, then the two beats in the black
		_finish()


## His maw at eat anim time `at` (s), world space (KEEPFIX2; frames past the snap keep the shut mouth).
func _mouth(k: LxCurfewKeeperBrain, at: float) -> Vector2:
	var m: Vector2 = EAT_MAW[clampi(int(at * 10.0), 0, EAT_MAW.size() - 1)]
	return k.pos + Vector2(-_fx * m.x, m.y)


## KEEPFIX2: the eat anim's time (s) at g s into the devour stage: gape, held wide and heaving while the light is pulled
## in, lit inside, the jaws snap, the gulp sinks down him, it dims (each frame is 0.1 s; +0.05 lands mid-frame).
func _eat_at(g: float) -> float:
	var f: float = 2.0
	if g < GAPE_S:
		f = 2.0 * g / GAPE_S
	elif _in_t < 0.0:
		f = 2.0 + float(int((g - GAPE_S) / 0.12) % 2)
	elif _gulp_t < 0.0:
		f = 4.0 if t - _in_t < SHUT_S * 0.5 else 5.0
	else:
		var s: float = t - _gulp_t
		f = 6.0 + 3.0 * minf(s / GULP_S, 1.0) + 2.0 * clampf((s - GULP_S) / DIM_S, 0.0, 1.0)
	return floorf(f) * 0.1 + 0.05


## KEEPFIX2: where the swallowed light glows inside him now (sinking from his throat to his belly), world space.
func _glow(k: LxCurfewKeeperBrain) -> Vector2:
	var u: float = clampf((t - _gulp_t) / GULP_S, 0.0, 1.0) * float(EAT_GLOW.size() - 1)
	var i0: int = mini(int(u), EAT_GLOW.size() - 2)
	var m: Vector2 = EAT_GLOW[i0].lerp(EAT_GLOW[i0 + 1], u - float(i0))
	return k.pos + Vector2(-_fx * m.x, m.y)


func _lit_lamps() -> Array[LxInteractable]:
	var out: Array[LxInteractable] = []
	var w: Node = Lx.world
	if w == null or not is_instance_valid(w) or not w.has_method("get_interactables"):
		return out
	for it_v: Variant in (w.call("get_interactables") as Array):
		if it_v is LxInteractable and is_instance_valid(it_v) and LxDemoHunt.LAMP_KINDS.has((it_v as LxInteractable).kind) \
				and bool((it_v as LxInteractable).get("lit")):
			out.append(it_v as LxInteractable)
	return out


func _finish() -> void:
	if stage == "done":
		return
	stage = "done"
	ambient = 0.0
	_pow = 0.0
	_paint()
	LxCinematic.end(0.0, false, true, false) # the card follows under the bars; Wick stays held, the HUD stays off
	if on_done.is_valid():
		on_done.call()


# ---- the last light ------------------------------------------------------------------------------------------

func _overlay_on() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER_PATH) as Shader
	_layer = CanvasLayer.new()
	_layer.layer = 9 # over the darkness (5), the dread (6), the light in flight (8); under the letterbox and cards
	_layer.set_meta(LxCinematic.NATIVE, true) # drawn in canvas pixels (a cutscene's bigger canvas included)
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_rect)
	add_child(_layer)
	_paint()


func _paint() -> void:
	if _mat == null or _rect == null:
		return
	_rect.visible = ambient < 0.999 # the room as the game draws it until the light is gone
	if not _rect.visible:
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	_rect.size = vp.get_visible_rect().size
	var xf: Transform2D = vp.get_canvas_transform()
	var k: LxCurfewKeeperBrain = keeper if (keeper != null and is_instance_valid(keeper)) else null
	var glint := Vector3.ZERO
	var lp: Vector2 = xf * _light
	if k != null and stage == "eye" and not LxKeepRead.enabled(): # his eye alone in the dark (D11: drawn crisp by the drain)
		var fx: float = -1.0 if cos(k.facing) < 0.0 else 1.0
		var eye2: Vector2 = xf * (_light + Vector2(fx * 6.0, -4.0))
		glint = Vector3(eye2.x, eye2.y, 5.0)
	var flick: float = 1.0 + 0.03 * sin(t * 54.0) + 0.02 * sin(t * 138.0)
	var zs: float = xf.get_scale().x # canvas pixels per art pixel (1, or more on a cutscene's bigger canvas)
	glint = Vector3(glint.x, glint.y, glint.z * zs)
	_mat.set_shader_parameter("px", maxf(1.0, zs))
	_mat.set_shader_parameter("org", xf.origin)
	_mat.set_shader_parameter("light", lp)
	_mat.set_shader_parameter("radius", _r * flick * zs)
	_mat.set_shader_parameter("power", _pow)
	_mat.set_shader_parameter("ambient", ambient)
	_mat.set_shader_parameter("occ_a", Vector3.ZERO)
	_mat.set_shader_parameter("occ_b", Vector3.ZERO)
	_mat.set_shader_parameter("glint", glint)


func orb_point() -> Vector2:
	return _light


## The lantern is drawn by the scene from the moment the inhale tears it loose until it is in his bell.
func orb_visible() -> bool:
	return _torn and _in_t < 0.0


## KEEPFIX2: how bright the swallowed light glows through his coat (1 while it sinks, dimming after; 0 outside the gulp).
func gulp_glow() -> float:
	return 0.0 if _gulp_t < 0.0 else 1.0 - 0.85 * clampf((t - _gulp_t - GULP_S) / DIM_S, 0.0, 1.0) - 0.15 * float(t - _gulp_t > GULP_S + DIM_S + 1.0)


## 0..1 of its pull into the mouth (the orb shrinks into the dark).
func orb_pull() -> float:
	return _inhale_a


## Where it is going: his mouth (the orb streams its glow toward it).
func orb_mouth() -> Vector2:
	var k: LxCurfewKeeperBrain = keeper if (keeper != null and is_instance_valid(keeper)) else null
	return _mouth(k, 0.25) + Vector2(-_fx * EAT_DEEP.x, EAT_DEEP.y) if k != null else _light
