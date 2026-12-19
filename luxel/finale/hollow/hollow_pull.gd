class_name LxHollowPull
extends Node
## FINALE2 HOLLOW2, beats 1-2 (brief docs/fullgame/opengame/BRIEF_FINALE2.md; sketch flight_code.txt `theft`):
## THE PULL: the Keeper's bell gapes at the light and Wick holds on. The lantern's chain goes taut between his hands and
## the maw; three jerks drag him forward, he digs in, cracks run out from his heels, the lamps die one by one, and the
## light goes into the mouth with the chain still in his fists.
## LAST LINK: the floor under him gives; he hangs by the chain over the shaft, legs kicking, the Keeper dragged toward
## the lip; his weight tears the lantern out of the jaws, the link snaps, both fall. Down the shaft the lantern strikes a
## ledge and bounces into a side passage (so they land apart); Wick falls on alone into the black.
## Started by LxHollow.begin_pull at the steal's snatch; the steal stays alive for its letterbox, its zoom and its
## last-light shader (layer 9, over this drawing on layer 8) and goes quiet. Timeline in seconds (see FINALE2_HOLLOW.md;
## SCORE2's "pull" cue starts at 0: GIVE = its PULL_HANG_S, SNAP = its PULL_SNAP_S). Hold E/Space/Enter skips once seen.

const _Steal = preload("res://luxel/core/demo_steal.gd")
const FLAG_SEEN: String = "fin_pull_seen"
## FINALE3 PULL re-timing (Marwan: the eat given real treatment, a quake that builds until the place falls apart, a
## much longer fall): GRAB 0, JERKS, INHALE (he draws the lantern up off the floor), LIP (it passes into the maw), IN
## (the jaws snap: the quake starts), COLLAPSE (the floor breaks up, LxHollowQuake), GIVE (Wick's plate goes: he hangs
## by the chain), SNAP, SHAFT (the plunge, LxHollowPlunge, FALL_S long), BLACK, LOAD. Stages for the checks unchanged.
const JERKS: Array[float] = [1.0, 2.2, 3.2]
const JERK_TO: Array[float] = [0.3, 0.55, 0.75]   # the lantern's way along the floor toward his feet after each jerk
const CRACK_AT: float = 1.2
const LAMPS_FROM: float = 1.5
const LAMPS_TO: float = 4.4
const INHALE_AT: float = 3.5
const LIP_AT: float = 4.45
const IN_AT: float = 5.0
const COLLAPSE_AT: float = 8.3
const GIVE_AT: float = 9.9
const SNAP_AT: float = 12.5
const SHAFT_AT: float = 12.9
const LEDGE_AT: float = SHAFT_AT + LxHollowPlunge.LEDGE_S
const BLACK_AT: float = SHAFT_AT + LxHollowPlunge.FALL_S
const LOAD_AT: float = BLACK_AT + 0.1
const CHAIN_LEN: float = 58.0  # hands to maw once it's taut (a far-thrown lantern drags him in to this)
const REACH: float = 30.0      # HOLLOWFIX: thrown, he lunges until the lantern's chain end is this close
const LUNGE_SPEED: float = 240.0
const LUNGE_MAX_S: float = 0.9

var keeper: LxCurfewKeeperBrain = null
var steal: Node = null
var t: float = 0.0
var stage: String = "grab" # grab | tug | in | hang | snap | shaft | black (the check reads it; "in" lasts the quake)
var quake: LxHollowQuake = null # FINALE3: the floor breaking up (spawned at IN)
var eat: LxHollowEat = null     # FINALE3: the lantern and chain, drawn above the Keeper
var _w: LxWick
var _fx: float = 1.0          # the Keeper's side of Wick (+1 = east)
var _w0: Vector2              # Wick's feet when the pull began
var _wp: Vector2              # Wick's feet now
var _lan0: Vector2            # where the light was when the maw gaped
var _k0: Vector2
var _hole: Vector2 = Vector2.INF
var _lamps: Array = []
var _lamp_n: int = 0
var _paint: Node2D
var _hold: float = 0.0
var _loaded: bool = false
var _music: Node = null
var _dust: Array[Dictionary] = []
var _skid: float = 0.0        # how far he has been dragged toward the maw
var lunge: float = -1.0       # HOLLOWFIX: seconds into the thrown-lantern lunge (-1 = none / done; the check reads it)
var lunge_path: Array[Vector2] = [] # where his feet went in the lunge (the check tests it against the walls)
var _stall: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_w = Lx.player as LxWick
	_w0 = _w.global_position
	_wp = _w0
	var k := _keeper()
	if steal != null and is_instance_valid(steal):
		steal.set("stage", "done") # the steal goes quiet; its bars, zoom and last-light shader stay (they are ours now)
		_fx = float(steal.get("_fx"))
		_lan0 = steal.get("_light") as Vector2
		LxCinematic.zoom(1.0, 0.9) # in close on the two of them: the steal's wide view was for his run
	else: # rehearsal (`finale_at=fall`): no steal, maybe no Keeper
		LxCinematic.begin(self, Vector2(_fx, 0.0), 0.16)
		_lan0 = _w0 + Vector2(9.0 * _fx, -12.0)
	if k != null:
		_fx = signf(k.pos.x - _w0.x) if absf(k.pos.x - _w0.x) > 2.0 else _fx
		_k0 = k.pos
		k.killed_wick = true
		k.facing = PI if _fx > 0.0 else 0.0
	else:
		_k0 = _w0 + Vector2(74.0 * _fx, -2.0)
	_w.visible = false
	_w.mercy_t = 999.0
	_w.knock = Vector2.ZERO
	_w.velocity = Vector2.ZERO
	if _w.lantern != null:
		_w.lantern.visible = false
	if steal != null and is_instance_valid(steal) and steal.has_method("_lit_lamps"):
		_lamps = steal.call("_lit_lamps") as Array
		_lamps.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.global_position.distance_to(_w0) > b.global_position.distance_to(_w0))
	var layer := CanvasLayer.new()
	layer.layer = 8 # under the steal's last light (9): the dark falls on Wick and the chain as on the room
	layer.follow_viewport_enabled = true
	add_child(layer)
	_paint = Node2D.new()
	_paint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(_paint)
	_paint.draw.connect(_draw_shot)
	if k != null:
		LxHollowKeeperLit.attach(self, steal) # HOLLOWFIX: the last light shows him (hollow_keeper_lit.gd)
	eat = LxHollowEat.attach(self, steal) # FINALE3: above him (the lantern used to go behind his hood)
	if steal != null and is_instance_valid(steal) and bool(steal.get("thrown")) and _lan0.distance_to(_w0 + Vector2(0, -10)) > REACH:
		lunge = 0.0 # the lantern lay away from him: he lunges for its chain as the Keeper takes it
		lunge_path.append(_w0)
	_music = LxHollow.music()
	if _music != null:
		_music.call("play", "pull", 0.04)
	elif Lx.audio != null:
		Lx.audio.silence_music(0.05)
	_sfx("keeper_rush_tell")
	_focus(0.5)
	LxPlaytestLog.note("fin_pull", {"region": Lx.state.region_id})


func _keeper() -> LxCurfewKeeperBrain:
	return keeper if (keeper != null and is_instance_valid(keeper)) else null


func _sfx(id: String, at: Vector2 = Vector2.INF) -> void:
	if Lx.audio != null:
		Lx.audio.play_sfx(id, at if at.is_finite() else Vector2.ZERO, at.is_finite())


func _shake(s: float) -> void:
	if Lx.events != null:
		Lx.events.shake_requested.emit(s * (0.45 if LxHudFx.flash_reduced() else 1.0))


func _focus(blend: float) -> void:
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("set_cinematic_focus"):
		var mid := _wp.lerp(_mouth(), 0.5) + Vector2(0.0, -10.0)
		if t >= GIVE_AT:
			mid = _hole.lerp(_mouth(), 0.42) + Vector2(0.0, -2.0)
		Lx.camera.set_cinematic_focus(mid, blend)


# ---- the Keeper ---------------------------------------------------------------------------------------------

## His eat anim frame (0-5) at the pull's time: gape, heaving held wide through the tug, lit inside, jaws clamped on the
## chain through the hang (shuddering 4/5), torn open at the snap.
## FINALE3: wide and heaving through the tug, the inhale holds it widest, lit inside once the lantern is past the lip,
## the jaws snap (5), then the light sinks down him (6-11, the sheet's own swallow) and he holds it, shuddering.
func _eat_frame() -> int:
	if t < 0.3:
		return int(t / 0.1)
	if t < INHALE_AT:
		return 2 + int(t / 0.12) % 2
	if t < LIP_AT:
		return 3 if int(t / 0.08) % 4 != 0 else 2
	if t < IN_AT:
		return 4
	if t < IN_AT + 0.14:
		return 5
	if t < SNAP_AT:
		var f := 6 + int((t - IN_AT - 0.14) / 0.27)
		if f >= 11:
			return 11 if (t < GIVE_AT or int(t / 0.07) % 3 != 0) else 10
		return f
	if t < SNAP_AT + 0.25:
		return 2
	return 0


func _mouth() -> Vector2:
	var k := _keeper()
	var at: Vector2 = k.pos if k != null else _k0
	var m: Vector2 = _Steal.EAT_MAW[clampi(_eat_frame(), 0, _Steal.EAT_MAW.size() - 1)]
	var deep := Vector2(-_fx * _Steal.EAT_DEEP.x, _Steal.EAT_DEEP.y) if t >= IN_AT else Vector2.ZERO
	return at + Vector2(-_fx * m.x, m.y) + deep


## The open maw's centre (the lip, not deep in the bell): where the lantern goes in and the breath is drawn.
func _maw() -> Vector2:
	var k := _keeper()
	var at: Vector2 = k.pos if k != null else _k0
	var m: Vector2 = _Steal.EAT_MAW[clampi(_eat_frame(), 0, _Steal.EAT_MAW.size() - 1)]
	return at + Vector2(-_fx * m.x, m.y)


func _pose_keeper(dt: float) -> void:
	var k := _keeper()
	if k == null:
		return
	k.state = LxEnemyBrain.State.RECOVER
	k.set_meta(&"stage_anim", "eat")
	k.set_meta(&"stage_anim_t", float(_eat_frame()) * 0.1 + 0.05)
	if t >= GIVE_AT and t < SNAP_AT: # Wick's weight drags him toward the lip, heels scoring the floor
		k.pos.x = move_toward(k.pos.x, _k0.x - _fx * 14.0, dt * 6.0)
	elif t >= SNAP_AT and t < SHAFT_AT: # the jaws torn open: he reels back
		k.pos.x = move_toward(k.pos.x, _k0.x + _fx * 4.0, dt * 70.0)
	if t >= GIVE_AT and t < SNAP_AT:
		k.position = (k.pos + Vector2(roundf(sin(t * 47.0)) if not LxHudFx.flash_reduced() else 0.0, 0.0)).round()
	else:
		k.position = k.pos.round()


# ---- time ---------------------------------------------------------------------------------------------------

## 0..1 of the lantern's way from where it was to the maw: three jerks, each a snap then a creep.
func _lan_u() -> float:
	var u := 0.0
	for i: int in JERKS.size():
		if t >= JERKS[i]:
			u = JERK_TO[i] * smoothstep(JERKS[i], JERKS[i] + 0.16, t) + (JERK_TO[i - 1] if i > 0 else 0.0) * (1.0 - smoothstep(JERKS[i], JERKS[i] + 0.16, t))
	return u


## Where the lantern's chain drags it along the floor: toward the floor under his maw (its base on the ground).
func _floor_goal() -> Vector2:
	var k := _keeper()
	var feet: Vector2 = k.pos if k != null else _k0
	return Vector2(_maw().x - _fx * 10.0, feet.y - 2.0)


## FINALE3: dragged along the floor by the jerks, then drawn up off it on his breath (an arc that speeds up), into the
## lip, and on into the dark of the bell (its base `p`; the lantern stands 15 px tall over it).
func _lantern_pos() -> Vector2:
	var lip := _maw() + Vector2(0.0, 7.0)
	if t >= LIP_AT:
		var deep := Vector2(-_fx * _Steal.EAT_DEEP.x, _Steal.EAT_DEEP.y)
		return lip.lerp(lip + deep * 1.5, smoothstep(LIP_AT, IN_AT, t))
	var ground := _lan0.lerp(_floor_goal(), _lan_u())
	if t < JERKS[0]: # it quivers in the pull before the first jerk
		ground += Vector2(roundf(sin(t * 61.0)), 0.0) if not LxHudFx.flash_reduced() else Vector2.ZERO
	if t < INHALE_AT:
		return ground
	var s := pow(smoothstep(INHALE_AT, LIP_AT, t), 1.8)
	var from := _lan0.lerp(_floor_goal(), JERK_TO[2])
	var ctrl := from.lerp(lip, 0.5) + Vector2(-_fx * 6.0, -22.0)
	var p := from.lerp(ctrl, s).lerp(ctrl.lerp(lip, s), s)
	return p + Vector2(roundf(sin(t * 23.0) * 2.0 * (1.0 - s)), 0.0)


func _physics_process(dt: float) -> void:
	if (Lx.root as LxMain).flow == LxMain.Flow.TITLE:
		_abort()
		return
	if (Lx.root as LxMain).flow != LxMain.Flow.PLAY:
		return
	var was := t
	t += dt
	var skip := Input.is_action_pressed("lx_interact") or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
	skip = skip or (t > 0.35 and LxFinale.flag(FLAG_SEEN) and LxTouchUi.skip_pressed(self))
	_hold = _hold + dt if skip and t > 0.35 and LxFinale.flag(FLAG_SEEN) else 0.0
	if _hold >= 0.6:
		_load_room()
		return
	if lunge >= 0.0:
		t = was # the pull waits for him to reach the chain
		_lunge(dt)
		_pose_keeper(dt)
		_light()
		_paint.queue_redraw()
		return
	_pose_keeper(dt)
	_tug(was, dt)
	_beats(was)
	_tick_dust(dt)
	_light()
	if t >= LOAD_AT and not _loaded:
		_load_room()
		return
	_paint.queue_redraw()


## HOLLOWFIX: thrown, he dashes for the chain's loose end through the room as it is (walls and props stop him: the
## same collision step as his walk); he catches it within REACH of the lantern, or where the way stops.
func _lunge(dt: float) -> void:
	if lunge == 0.0:
		_sfx("dash_whoosh")
	lunge += dt
	var goal := _lan0 + Vector2(0.0, 10.0)
	var to := goal - _wp
	var before := _wp
	if to.length() > REACH:
		var next := _wp + to.normalized() * minf(LUNGE_SPEED * dt, to.length() - REACH + 0.5)
		_wp = _w.world_collide_step(Lx.world, _wp, next, LxWick.BODY_RADIUS, false)
		lunge_path.append(_wp)
		if _wp.distance_to(before) < LUNGE_SPEED * dt * 0.25:
			_stall += dt
		else:
			_stall = 0.0
		if int(lunge / 0.06) != int((lunge - dt) / 0.06):
			_dust.append({"p": _wp + Vector2(0.0, -1.0), "v": -to.normalized() * 30.0 + Vector2(0, -8), "t": 0.0, "l": 0.3})
	_tick_dust(dt)
	_focus(0.25)
	if (_wp - goal).length() <= REACH + 0.6 or _stall >= 0.12 or lunge >= LUNGE_MAX_S:
		lunge = -1.0 # caught: the chain snaps taut in his fists and the pull plays from here
		_w0 = _wp
		_sfx("hollow_chain_strain")
		_shake(0.18)
		for q: int in 4:
			_dust.append({"p": _wp + LxHollowPose.hands("brace", _fx), "v": Vector2.from_angle(float(q) * 1.6) * 30.0, "t": 0.0, "l": 0.25})


## The jerks drag him in (a far-thrown lantern's long chain hauls him most of the way), heels dug in, dust kicked up.
func _tug(was: float, dt: float) -> void:
	if t >= IN_AT: # FINALE3: from the swallow he is braced against the quake (the floor moves, not him)
		return
	var far: float = maxf(0.0, _w0.distance_to(_mouth()) - CHAIN_LEN)
	var per: float = (far + 10.0) / 3.0
	for i: int in JERKS.size():
		if was < JERKS[i] and t >= JERKS[i]:
			_skid += per
			_sfx("hollow_chain_strain" if i != 1 else "hollow_chain_strain2")
			_sfx("hollow_heel_drag")
			_shake(0.12 + 0.06 * float(i))
			for q: int in 5:
				_dust.append({"p": _wp + Vector2(-_fx * 3.0, 0.0), "v": Vector2(-_fx * randf_range(20.0, 50.0), randf_range(-14.0, -2.0)), "t": 0.0, "l": randf_range(0.3, 0.55)})
	var target := _w0 + (_mouth() - _w0).normalized() * minf(_skid, _w0.distance_to(_mouth()) - 40.0)
	target.y = lerpf(_w0.y, target.y, 0.3)
	_wp = _w.world_collide_step(Lx.world, _wp, _wp.move_toward(target, dt * 120.0), LxWick.BODY_RADIUS, false) # never through a wall


func _beats(was: float) -> void:
	if was < CRACK_AT and t >= CRACK_AT:
		_sfx("hollow_fall_crack")
	if t >= LAMPS_FROM and t < LAMPS_TO + 0.2 and not _lamps.is_empty():
		var want := int(ceilf(float(_lamps.size()) * clampf((t - LAMPS_FROM) / (LAMPS_TO - LAMPS_FROM), 0.0, 1.0)))
		while _lamp_n < want:
			var it: Variant = _lamps[_lamp_n]
			_lamp_n += 1
			if it is LxInteractable and is_instance_valid(it) and bool((it as LxInteractable).get("lit")):
				LxDemoHunt.snuff_one(it as LxInteractable, true)
	if was < INHALE_AT and t >= INHALE_AT: # he draws breath: the lantern comes up off the floor
		_sfx("keeper_drink")
		_sfx("hollow_fall_wind")
	if was < LIP_AT and t >= LIP_AT:
		_sfx("hollow_gulp")
	if was < IN_AT and t >= IN_AT:
		stage = "in"
		_sfx("keeper_wake")
		_sfx("bell_slam")
		_shake(0.6)
		if Lx.events != null:
			Lx.events.hitstop_requested.emit(0.12)
		if LxDemoHunt.current != null:
			LxDemoHunt.snuff_lamps(true)
		quake = LxHollowQuake.spawn(self, _wp, _keeper().pos if _keeper() != null else _k0)
	elif t < IN_AT and t >= JERKS[0]:
		stage = "tug"
	if quake != null and is_instance_valid(quake) and t < SHAFT_AT: # FINALE3: the ground shakes harder and harder
		var v := quake.violence(t)
		_shake(0.22 + 0.68 * v)
		if int(was / 0.55) != int(t / 0.55):
			_sfx("golem_stomp")
		if v > 0.35 and int(was / 0.37) != int(t / 0.37):
			_sfx("magma_crack" if int(t / 0.37) % 2 == 0 else "stone_break")
		if int(was / 0.18) != int(t / 0.18) and t < GIVE_AT:
			_dust.append({"p": _wp + Vector2(randf_range(-10, 10), randf_range(-2, 2)), "v": Vector2(randf_range(-15, 15), randf_range(-30, -10)), "t": 0.0, "l": 0.5})
	if was < COLLAPSE_AT and t >= COLLAPSE_AT:
		_sfx("hollow_floor_give")
		_sfx("bell_slam")
	if was < GIVE_AT and t >= GIVE_AT:
		stage = "hang"
		_hole = _wp + Vector2(0.0, 2.0)
		_sfx("hollow_floor_give")
		_sfx("hollow_root_snap")
		_sfx("hollow_chain_strain")
		_shake(0.9)
		_focus(0.45)
		if Lx.events != null:
			Lx.events.hitstop_requested.emit(0.08)
	if t >= GIVE_AT and t < SNAP_AT and int(was / 0.6) != int(t / 0.6):
		_sfx("hollow_chain_creak")
	if was < 7.1 and t >= 7.1:
		_sfx("hollow_chain_strain2")
	if was < SNAP_AT and t >= SNAP_AT:
		stage = "snap"
		_sfx("hollow_chain_snap")
		_sfx("keeper_drink")
		_shake(0.7)
		if Lx.events != null:
			Lx.events.hitstop_requested.emit(0.06)
	if was < SHAFT_AT and t >= SHAFT_AT:
		stage = "shaft"
		_sfx("hollow_fall_wind")
		_sfx("stone_break")
		if steal != null and is_instance_valid(steal):
			steal.set("ambient", 1.0) # the shaft is drawn whole on our layer; the last light steps aside
		if Lx.camera != null and is_instance_valid(Lx.camera):
			Lx.camera.set_cinematic_focus(_hole, 0.0)
	if was < LEDGE_AT and t >= LEDGE_AT:
		_sfx("hollow_lantern_clang")
		_shake(0.2)
	if t >= SHAFT_AT and t < BLACK_AT: # the plunge: the wind roars on, faster, debris and roots strike past him
		var s := t - SHAFT_AT
		_shake(0.25 + 0.5 * clampf(LxHollowPlunge.speed(s) / 900.0, 0.0, 1.0))
		if int((was - SHAFT_AT) / 1.3) != int(s / 1.3):
			_sfx("hollow_fall_wind")
		for hit: float in LxHollowPlunge.HITS:
			if was - SHAFT_AT < hit and s >= hit:
				_sfx("hollow_root_hit" if hit > LxHollowPlunge.SHAFT_S else "stone_break")
				_shake(0.9)
		if (was - SHAFT_AT) < LxHollowPlunge.SHAFT_S and s >= LxHollowPlunge.SHAFT_S:
			_sfx("hollow_far_bell")
	if was < BLACK_AT and t >= BLACK_AT:
		stage = "black"


## The steal's last light: on the lantern while it is fought over, then the glow in the shut maw and on the hot link.
func _light() -> void:
	if steal == null or not is_instance_valid(steal) or t >= SHAFT_AT:
		return
	var dim := clampf((t - LAMPS_FROM) / (LAMPS_TO - LAMPS_FROM + 0.5), 0.0, 1.0)
	# FINALE3: once the ground splits, a cold light comes up through it: the breaking floor is seen, not guessed at
	steal.set("ambient", lerpf(1.0, 0.27, dim) + (0.34 * smoothstep(IN_AT, COLLAPSE_AT, t) if t >= IN_AT else 0.0))
	if t < IN_AT:
		steal.set("_light", _lantern_pos())
		steal.set("_r", lerpf(110.0, 78.0, dim))
	else:
		var heat := clampf((t - GIVE_AT) / (SNAP_AT - GIVE_AT), 0.0, 1.0) if t >= GIVE_AT else 0.0
		var hands := _hands_now()
		steal.set("_light", _mouth().lerp(hands, 0.7 * _pit_open()))
		steal.set("_r", lerpf(64.0, 96.0, _pit_open()) * (1.0 + (0.02 + 0.05 * heat) * sin(t * 37.0)))


func _hands_now() -> Vector2:
	if t >= GIVE_AT:
		return _hang_feet() + LxHollowPose.hands("hang", _fx)
	return _wp + LxHollowPose.hands("brace", _fx)


const PIT_RX: float = 30.0
const PIT_RY: float = 13.0


## The pit's centre (it opens round where his heels were).
func _pit() -> Vector2:
	return _hole + Vector2(0.0, 6.0)


## Hanging: his fists on the pit's far (north) lip, his body down in the dark, swaying, legs kicking; after the snap
## he drops away into it.
func _hang_feet() -> Vector2:
	# FINALE3: his plate has gone from under him; he swings on the chain over the dark, dropping with a jolt
	var grip := _hole + Vector2(6.0 * _fx + roundf(sin(t * 3.1) * 2.0), -10.0)
	var feet := grip - LxHollowPose.hands("hang", _fx)
	var k := clampf((t - GIVE_AT) / 0.22, 0.0, 1.0)
	feet.y = lerpf(_hole.y, feet.y, k) + (roundf(3.0 * sin(clampf((t - GIVE_AT - 0.22) / 0.3, 0.0, 1.0) * PI)) if k >= 1.0 else 0.0)
	if t >= SNAP_AT: # he drops away into the dark (HOLLOWFIX: down only as far as the hole hides him; _fall_tint fades him)
		feet.y += 9.0 * pow(clampf((t - SNAP_AT) / 0.42, 0.0, 1.0), 2.0)
	return feet


## After the snap he falls away from us: darker and gone by the time he would leave the hole.
func _fall_tint() -> Color:
	var k := clampf((t - SNAP_AT) / 0.42, 0.0, 1.0) if t >= SNAP_AT else 0.0
	return Color(1.0 - 0.6 * k, 1.0 - 0.6 * k, 1.0 - 0.5 * k, 1.0 - k)


func _pit_open() -> float:
	return smoothstep(GIVE_AT, GIVE_AT + 0.3, t)


func _tick_dust(dt: float) -> void:
	for i: int in range(_dust.size() - 1, -1, -1):
		var d: Dictionary = _dust[i]
		d["t"] = float(d["t"]) + dt
		d["p"] = (d["p"] as Vector2) + (d["v"] as Vector2) * dt
		d["v"] = (d["v"] as Vector2) * 0.9
		if float(d["t"]) >= float(d["l"]):
			_dust.remove_at(i)


# ---- into the Hollow ----------------------------------------------------------------------------------------

func _load_room() -> void:
	if _loaded:
		return
	_loaded = true
	Lx.state.story_flags[FLAG_SEEN] = true
	var h := LxHollow.current()
	if h != null:
		h.land(self)
	queue_free()


func _abort() -> void:
	if is_instance_valid(_w):
		_w.visible = true
		_w.mercy_t = 0.0
	# HOLLOWFIX: the quiet steal goes now, on the title: left alive, it was freed with the old room when the next game
	# loaded, and its _exit_tree aborted that game's first cutscene (the crawl after a Continue lost its bars).
	if steal != null and is_instance_valid(steal):
		steal.queue_free()
	queue_free()


# ---- drawing ------------------------------------------------------------------------------------------------

func _rect(at: Vector2, size: Vector2, color: String, alpha: float = 1.0) -> void:
	_paint.draw_rect(Rect2(at.round(), size.round()), Color(LxPalette.color(color), alpha))


func _draw_shot() -> void:
	if t >= SHAFT_AT:
		LxHollowPlunge.draw(self, _paint, t - SHAFT_AT, _fx)
		return
	# the floor splits from his heels toward the maw (the quake's own cracks take over from the swallow)
	if t >= CRACK_AT and t < GIVE_AT:
		var g := smoothstep(CRACK_AT, IN_AT, t)
		var heel := _wp + Vector2(-_fx * 2.0, 1.0)
		for i: int in 7:
			var to := heel + Vector2.from_angle(0.5 + 0.9 * float(i)) * Vector2(34.0 + 5.0 * float(i % 3), 13.0 + 3.0 * float(i % 2))
			LxHollowPose.fissure(_paint, heel, to, g * (0.6 + 0.4 * float(i % 2)), i)
		LxHollowPose.fissure(_paint, heel, heel.lerp(_floor_goal(), 0.8), smoothstep(CRACK_AT + 0.4, IN_AT, t), 9)
	for d: Dictionary in _dust:
		var k := float(d["t"]) / float(d["l"])
		_rect(d["p"] as Vector2, Vector2(2, 2), "stone" if k < 0.5 else "mauve")
	if lunge >= 0.0: # the dash for the chain: its loose end trails from the lantern toward him
		var dl := (_lan0 - _wp).normalized()
		LxHollowPose.draw_wick(_paint, _wp, "dash", dl, lunge)
		var lend := _lan0 + Vector2(0.0, -16.0) - dl * minf(22.0, _lan0.distance_to(_wp))
		LxHollowEat.chain(_paint, lend, _lan0 + Vector2(0.0, -16.0), 4.0, 0.0, 0.0, t, 0.0, _lan0, 90.0)
		LxHollowEat.lantern(_paint, _lan0, t, 0.0, _lan0, 1.0)
		return
	# Wick (the lantern and chain are LxHollowEat's, above the Keeper)
	var face := Vector2(_fx, 0.0)
	if t < GIVE_AT:
		var jolt := Vector2(roundf(sin(t * 53.0)) if (t >= IN_AT and not LxHudFx.flash_reduced()) else 0.0, 0.0)
		LxHollowPose.draw_wick(_paint, _wp + jolt, "brace", face, t)
	elif t < SNAP_AT + 0.42:
		LxHollowPose.draw_wick(_paint, _hang_feet(), "hang", face, t - GIVE_AT, _fall_tint())
