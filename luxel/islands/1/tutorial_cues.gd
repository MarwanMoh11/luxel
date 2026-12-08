class_name LxIsland1TutorialCues
extends Node2D
## Island 1 visual-first diegetic world cues (320x180 pixel art, strict Last Light 20-colour palette).
## Guides spawn -> floor lantern -> first enemy -> road lamps -> Orchard Beacon + Dash ->
## 32px Dash Chasm -> Moonlit River Throw/Zip -> Stage 5 Snatcher Bait/Zip/Dash with zero text walls.

const G := preload("res://luxel/islands/1/tutorial_glyphs.gd")
const CueFx := preload("res://luxel/ui/cue_fx.gd")
const Q := preload("res://luxel/islands/1/tutorial_cue_query.gd")
const POS_LANTERN := Vector2(640.0, 366.0)
const POS_WARDEN := Vector2(574.0, 366.0)
const POS_BEACON_ORCHARD := Vector2(312.0, 236.0)
const POS_SHRINE_DASH := Vector2(272.0, 236.0)
const POS_CHASM_TOP := Vector2(312.0, 264.0)
const POS_CHASM_BOT := Vector2(312.0, 312.0)
const POS_PIER_LIP := Vector2(984.0, 360.0)
const POS_BRAZIER_EAST := Vector2(1068.0, 360.0)
const SNATCHER_RANGE: float = 150.0
const SNATCHER_LINGER_S: float = 1.6
const SNATCHER_DASH_RANGE: float = 76.0
const GULP_FX_DUR: float = 1.15
const STAGE_SHOOT: int = 2; const STAGE_RIVER: int = 16; const STAGE_BIRD: int = 32; const STAGE_FX: int = 64
const LEADING_LAMPS: Array[Dictionary] = [
	{"id": "lamp_plaza_w", "pos": Vector2(520.0, 330.0)},
	{"id": "lamp_orchard_turn", "pos": Vector2(488.0, 248.0)},
	{"id": "lamp_orchard_e", "pos": Vector2(376.0, 256.0)},
]

var _clock: float = 0.0
var _s0_w: float = 0.0; var _s1_w: float = 0.0; var _s2_w: float = 0.0
var _s3_halo_w: float = 0.0; var _s3_gap_w: float = 0.0; var _s4_w: float = 0.0; var _s5_w: float = 0.0
var _lamp_w: float = 0.0 # D7 ONBOARD3: the safe first target's mark (the dark plaza lamp)
var _lamp_dark: bool = false
var _prev_has_lantern: bool = false
var _pickup_burst_t: float = 0.0
var _pickup_burst_pos: Vector2 = POS_LANTERN
var _warden_hit: bool = false
var _warden_died: bool = false
var _prev_warden_alive: bool = false
var _warden_death_pos: Vector2 = POS_WARDEN
var _celebrate_t: float = 0.0
var _dash_crossed: bool = false; var _river_crossed: bool = false
var _core_suppressed: bool = false
var _show_dash_cap: bool = false
var _has_thrown: bool = false; var _throw_hint_shown: bool = false
var _warden_blocks: int = 0
var _snatcher_killed: bool = false
var _snatcher_recovered: bool = false
var _snatcher_near_t: float = 0.0
var _snatcher_gulped_any: bool = false
var _snatcher_gulps: Dictionary = {}
var _tracked_snatchers: Array[LxSnatcherBrain] = []
var _active_snatcher: LxSnatcherBrain = null
var _gulp_fx_t: float = 0.0
var _gulp_fx_pos: Vector2 = Vector2.ZERO
var _bound_events: LxEventBus = null
## What the last _draw painted (bit per stage, STAGE_*) and Wick's position it used: checks read these to prove
## the canvas holds the current frame, never a retired lesson left behind.
var drawn_mask: int = 0; var drawn_anchor: Vector2 = Vector2.INF
var move_glyph_t: float = 0.0 # ONB-12: seconds Wick has stood unmoved at the start (glyph from MOVE_HINT_S on)
const MOVE_HINT_S: float = 3.0
var _move_from: Vector2 = Vector2.INF
var thief_gulp_shown: int = 0 # reject Xs shown for the Light Thief mid-chase (checks read it)


func _ready() -> void:
	z_index = 6
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hydrate_from_state()
	_sync_events()


func hydrate_from_state() -> void:
	_prev_has_lantern = Q.has_lantern()
	_core_suppressed = Q.compute_core_suppressed()
	var st: LxGameState = Lx.state
	_throw_hint_shown = st != null and bool(st.story_flags.get("throw_combat_hint_shown", false))
	_warden_hit = st != null and bool(st.story_flags.get("tut_shot_fired", false))
	_snatcher_killed = st != null and bool(st.story_flags.get("tut_snatcher_killed", false))
	_snatcher_recovered = st != null and bool(st.story_flags.get("tut_snatcher_recovered", false))
	var has_belfry_or_beacon: bool = _core_suppressed or Q.any_island1_beacon_lit()
	_warden_died = (st != null and bool(st.story_flags.get("tut_plaza_warden_dead", false))) or has_belfry_or_beacon
	if _warden_died and st != null:
		st.story_flags["tut_plaza_warden_dead"] = true
	_dash_crossed = (st != null and bool(st.story_flags.get("tut_dash_crossed", false))) \
			or Q.is_beacon_lit("beacon_observatory") or _core_suppressed
	if _dash_crossed and st != null:
		st.story_flags["tut_dash_crossed"] = true
	_river_crossed = (st != null and (bool(st.story_flags.get("tut_river_crossed", false)) \
			or bool(st.story_flags.get("river_bridge_raised", false)))) \
			or Q.is_beacon_lit("beacon_bridge") or _core_suppressed
	var w_en: LxEnemyBrain = Q.find_warden()
	_prev_warden_alive = (not _warden_died) and w_en != null and w_en.is_alive()
	if _core_suppressed:
		_s0_w = 0.0; _s1_w = 0.0; _s2_w = 0.0; _s3_halo_w = 0.0; _s3_gap_w = 0.0; _s4_w = 0.0
		_show_dash_cap = false
	if _snatcher_killed:
		_s5_w = 0.0; _gulp_fx_t = 0.0; _active_snatcher = null
	LxIsland1TutorialFlow.frog_wait_t = 0.0


func _exit_tree() -> void:
	_unbind_events()


func _sync_events() -> void:
	if Lx.events == null or not is_instance_valid(Lx.events) or _bound_events == Lx.events:
		return
	_unbind_events()
	_bound_events = Lx.events
	if not _bound_events.enemy_hit.is_connected(_on_enemy_hit):
		_bound_events.enemy_hit.connect(_on_enemy_hit)
	if not _bound_events.enemy_killed.is_connected(_on_enemy_killed):
		_bound_events.enemy_killed.connect(_on_enemy_killed)
	if not _bound_events.lantern_thrown.is_connected(_on_lantern_thrown):
		_bound_events.lantern_thrown.connect(_on_lantern_thrown)
	if _bound_events.has_signal("lantern_picked_up") and not _bound_events.is_connected("lantern_picked_up", _on_lantern_picked_up):
		_bound_events.connect("lantern_picked_up", _on_lantern_picked_up)
	if not _bound_events.lantern_dropped.is_connected(_on_lantern_dropped):
		_bound_events.lantern_dropped.connect(_on_lantern_dropped)


func _unbind_events() -> void:
	if _bound_events == null or not is_instance_valid(_bound_events):
		_bound_events = null
		return
	if _bound_events.enemy_hit.is_connected(_on_enemy_hit):
		_bound_events.enemy_hit.disconnect(_on_enemy_hit)
	if _bound_events.enemy_killed.is_connected(_on_enemy_killed):
		_bound_events.enemy_killed.disconnect(_on_enemy_killed)
	if _bound_events.lantern_thrown.is_connected(_on_lantern_thrown):
		_bound_events.lantern_thrown.disconnect(_on_lantern_thrown)
	if _bound_events.has_signal("lantern_picked_up") and _bound_events.is_connected("lantern_picked_up", _on_lantern_picked_up):
		_bound_events.disconnect("lantern_picked_up", _on_lantern_picked_up)
	if _bound_events.lantern_dropped.is_connected(_on_lantern_dropped):
		_bound_events.lantern_dropped.disconnect(_on_lantern_dropped)
	_bound_events = null


func _on_lantern_dropped(_at: Vector2) -> void:
	_snatcher_recovered = true
	if Lx.state != null:
		Lx.state.story_flags["tut_snatcher_recovered"] = true


func _on_lantern_picked_up(_pickup_id: String, pickup_pos: Vector2) -> void:
	_pickup_burst_pos = pickup_pos; _pickup_burst_t = 0.65


func _on_lantern_thrown(_pos: Vector2, _dir: Vector2) -> void:
	_has_thrown = true
	if _throw_hint_shown and Lx.events != null:
		Lx.events.prompt_requested.emit("", "", 0.0)


func _trigger_throw_combat_hint() -> void:
	if _throw_hint_shown or _core_suppressed:
		return
	_throw_hint_shown = true
	if Lx.state != null:
		Lx.state.story_flags["throw_combat_hint_shown"] = true
	if Lx.events != null: # the lesson is drawn in the world now (ow_tutorial_path: a lob over the shield); this only clears old text
		Lx.events.prompt_requested.emit("", "", 0.0)


func _on_enemy_hit(enemy: Object, hit: Object, result: int) -> void:
	if not (enemy is LxEnemyBrain):
		return
	var eb: LxEnemyBrain = enemy as LxEnemyBrain
	if eb.enemy_id == "warden_plaza_0":
		_mark_shot()
	if _core_suppressed or _throw_hint_shown or _has_thrown or not Q.has_lantern() or Lx.state == null or not Lx.state.has_move("throw"):
		return
	var src: String = str(hit.get("source")) if (hit != null and hit.get("source") != null) else ""
	if result == LxEnemyBrain.HitResult.BLOCKED and src != "throw":
		if eb.kind == "snatcher":
			_trigger_throw_combat_hint()
		elif eb.kind == "warden" and eb.enemy_id != "warden_plaza_0":
			_warden_blocks += 1
			if _warden_blocks >= 2:
				_trigger_throw_combat_hint()


func _on_enemy_killed(enemy: Object, kind: String, pos: Vector2, _opened: bool) -> void:
	if enemy is LxEnemyBrain and (enemy as LxEnemyBrain).enemy_id == "warden_plaza_0":
		_warden_death_pos = pos
		_warden_died = true
		_celebrate_t = 3.2
		if Lx.state != null:
			Lx.state.story_flags["tut_plaza_warden_dead"] = true
		if Lx.events != null:
			Lx.events.prompt_requested.emit("", "", 0.0)
	if kind == "snatcher" or enemy is LxSnatcherBrain:
		_mark_snatcher_killed()


func _mark_shot() -> void: _warden_hit = true; LxIsland1TutorialFlow.learn("tut_shot_fired")


func _mark_snatcher_killed() -> void:
	_snatcher_killed = true; _s5_w = 0.0; _gulp_fx_t = 0.0; _active_snatcher = null
	if Lx.state != null:
		Lx.state.story_flags["tut_snatcher_killed"] = true


func _process(delta: float) -> void:
	if Lx.state == null or Lx.state.island_id != 1 or Lx.state.region_id != "overworld":
		visible = false
		return
	if Lx.ui != null and Lx.ui.has_method("is_modal_open") and bool(Lx.ui.call("is_modal_open")):
		visible = false
		return
	visible = true
	if _bound_events != Lx.events:
		_sync_events()
	_clock += delta
	_pickup_burst_t = maxf(0.0, _pickup_burst_t - delta)
	_celebrate_t = maxf(0.0, _celebrate_t - delta)
	_gulp_fx_t = maxf(0.0, _gulp_fx_t - delta)
	var wpos: Vector2 = Q.player_pos()
	var has_lan: bool = Q.has_lantern()
	var lan: Dictionary = Q.lantern_status()
	if not _has_thrown and bool(lan["out"]):
		_has_thrown = true
	if has_lan and not _prev_has_lantern:
		_pickup_burst_pos = Q.interactable_pos("lantern_pickup_1", POS_LANTERN)
		_pickup_burst_t = 0.65
	_prev_has_lantern = has_lan
	_step_move_hint(delta, wpos, has_lan)

	_core_suppressed = Q.compute_core_suppressed()
	if bool(Lx.state.story_flags.get("tut_snatcher_killed", false)):
		_snatcher_killed = true

	var warden: LxEnemyBrain = Q.find_warden()
	var warden_alive: bool = warden != null and warden.is_alive()
	if (warden_alive and warden.hp < warden.max_hp) or (not _warden_hit and Lx.player != null and is_instance_valid(Lx.player) \
			and Lx.player.get("bolts") is Array and not (Lx.player.get("bolts") as Array).is_empty()):
		_mark_shot()  # the first shot fired anywhere retires the "click to shoot" cue, for good
	if _prev_warden_alive and not warden_alive:
		_warden_died = true
		_celebrate_t = 3.2
		Lx.state.story_flags["tut_plaza_warden_dead"] = true
	if not _warden_died and (_core_suppressed or Q.any_island1_beacon_lit()):
		_warden_died = true
		Lx.state.story_flags["tut_plaza_warden_dead"] = true
	_prev_warden_alive = (not _warden_died) and warden_alive
	# D7 ONBOARD3: the safe first target. While the dark lamp waits the frog waits too (it wakes after a while anyway).
	_lamp_dark = has_lan and not _core_suppressed and not _warden_died and not bool(Lx.state.story_flags.get(LxIsland1TutorialFlow.FIRST_LAMP_FLAG, false)) \
			and LxIsland1TutorialFlow.first_lamp_present() and not Q.is_inter_bool(LxIsland1TutorialFlow.FIRST_LAMP_ID, "lit")
	if has_lan and warden_alive and not bool(Lx.state.story_flags.get(LxIsland1TutorialFlow.FROG_AWAKE_FLAG, false)):
		LxIsland1TutorialFlow.frog_wait_t += delta
	_lamp_w = move_toward(_lamp_w, 1.0 if _lamp_dark else 0.0, delta * (4.0 if _lamp_dark else 3.0))

	var beacon_orchard_lit: bool = Q.is_beacon_lit("beacon_orchard")
	var has_dash: bool = Lx.state.has_move("dash") or Lx.state.claimed_shrines.has("shrine_dash")
	if has_dash and not _dash_crossed:
		# Retire only on a real dash over the gap (walking round it or a lamp lit by the beacon no longer counts).
		var crossed_chasm: bool = Q.player_is_dashing() and wpos.distance_to(Vector2(312.0, 288.0)) <= 60.0
		if Q.is_beacon_lit("beacon_observatory") or crossed_chasm:
			_dash_crossed = true
			Lx.state.story_flags["tut_dash_crossed"] = true
			if Lx.events != null:
				Lx.events.prompt_requested.emit("", "", 0.0)
	if not _river_crossed and wpos.x >= 1036.0 and wpos.y >= 260.0 and wpos.y <= 450.0:
		_river_crossed = true
		Lx.state.story_flags["tut_river_crossed"] = true

	var t0: float = 0.0; var t1: float = 0.0; var t2: float = 0.0
	var t3_h: float = 0.0; var t3_g: float = 0.0; var t4: float = 0.0
	if _core_suppressed:
		_show_dash_cap = false
	else:
		t0 = 1.0 if (not has_lan) else 0.0
		var lamp_near: bool = _lamp_dark and wpos.distance_to(_first_lamp_pos()) <= 220.0
		t1 = 1.0 if (has_lan and not _warden_hit and not _warden_died and (lamp_near or (warden_alive and wpos.distance_to(warden.pos) <= 220.0))) else 0.0
		t2 = 1.0 if (has_lan and (_warden_died or not warden_alive) and not beacon_orchard_lit and wpos.x <= 780.0 and wpos.y <= 440.0 \
				and not LxPipDemo.applies()) else 0.0 # the demo: no Orchard path while the Light Thief beat runs (ONB-2)
		var dist_rim: float = wpos.distance_to(Vector2(clampf(wpos.x, 292.0, 332.0), 264.0))
		_show_dash_cap = has_dash and not _dash_crossed and dist_rim <= 120.0
		t3_g = clampf((120.0 - dist_rim) / 40.0, 0.0, 1.0) if _show_dash_cap else 0.0
		t4 = 1.0 if (has_lan and Lx.state.has_move("throw") and not _is_river_resolved() and wpos.x >= 870.0 and wpos.y >= 260.0 and wpos.y <= 450.0) else 0.0

	var t5: float = _step_snatcher_tutorial(delta, wpos, has_lan, lan)
	if t5 > 0.0 and _active_snatcher.is_pip_rescue(): t1 = 0.0
	_s0_w = move_toward(_s0_w, t0, delta * (4.2 if t0 < _s0_w else 3.2))
	_s1_w = move_toward(_s1_w, t1, delta * (4.0 if t1 < _s1_w else 2.8))
	_s2_w = move_toward(_s2_w, t2, delta * 2.4)
	_s3_halo_w = move_toward(_s3_halo_w, t3_h, delta * 2.5)
	_s3_gap_w = move_toward(_s3_gap_w, t3_g, delta * 4.0)
	_s4_w = move_toward(_s4_w, t4, delta * 3.2)
	_s5_w = move_toward(_s5_w, t5, delta * (4.5 if t5 < _s5_w else 3.6))
	# Every visible frame repaints: Godot keeps a canvas until the next redraw, so redrawing only while a weight
	# was above zero froze the last frame in the world when a lesson snapped off (the bird killed mid-lesson).
	queue_redraw()

func _step_move_hint(delta: float, wpos: Vector2, has_lan: bool) -> void:
	if has_lan or bool(Lx.state.story_flags.get("tut_moved", false)) or not (Lx.root is LxMain and (Lx.root as LxMain).flow == LxMain.Flow.PLAY):
		move_glyph_t = 0.0
		return
	if not _move_from.is_finite():
		_move_from = wpos
	if wpos.distance_to(_move_from) > 6.0:
		LxIsland1TutorialFlow.learn("tut_moved")
		move_glyph_t = 0.0
		return
	move_glyph_t += delta


func _step_snatcher_tutorial(delta: float, wpos: Vector2, has_lan: bool, lan: Dictionary) -> float:
	var lan_out: bool = bool(lan["out"])
	var lan_carried: bool = bool(lan["carried"])
	var allow_stolen_rescue: bool = not _snatcher_recovered and not _core_suppressed
	var lesson_retired: bool = _snatcher_killed and not (lan_carried and allow_stolen_rescue)
	if not has_lan or (lesson_retired and not LxPipDemo.applies()):
		_active_snatcher = null
		_snatcher_near_t = 0.0
		return 0.0
	if not _snatcher_killed:
		for prev_sn: LxSnatcherBrain in _tracked_snatchers:
			if is_instance_valid(prev_sn) and not prev_sn.is_alive():
				_mark_snatcher_killed()
				return 0.0
	var best: LxSnatcherBrain = null
	var best_score: float = INF
	if Lx.world != null and is_instance_valid(Lx.world) and Lx.world.has_method("get_enemies"):
		var arr: Variant = Lx.world.call("get_enemies")
		if arr is Array:
			for e: Variant in (arr as Array):
				if not (e is LxSnatcherBrain) or not is_instance_valid(e):
					continue
				var sn: LxSnatcherBrain = e as LxSnatcherBrain
				if sn.is_alive() and sn.is_pip_rescue() and not sn.pip_roosting():
					_thief_gulp_fx(sn, wpos) # the Light Thief: no bait lesson mid-chase, but a swallowed bolt still shows the X
					continue
				if not sn.is_alive() or (lesson_retired and not sn.is_pip_rescue()):
					continue
				var d: float = wpos.distance_to(sn.pos)
				var robbing: bool = sn.carrying_lantern or sn.sub_state == LxSnatcherBrain.SubState.GRAB or sn.sub_state == LxSnatcherBrain.SubState.CARRY
				if d > SNATCHER_RANGE or not (robbing or LxIsland1TutorialFlow.snatcher_in_reach(sn, wpos, SNATCHER_RANGE)):
					continue  # the lesson waits for Wick in the bird's own yard, unless it is robbing him
				if not _tracked_snatchers.has(sn):
					_tracked_snatchers.append(sn)
				var sid: int = sn.get_instance_id()
				var prev_g: int = int(_snatcher_gulps.get(sid, 0))
				if sn.gulp_count > prev_g:
					_snatcher_gulps[sid] = sn.gulp_count
					_snatcher_gulped_any = true
					_gulp_fx_t = GULP_FX_DUR
					_gulp_fx_pos = sn.pos + Vector2(0.0, -9.0)
				elif sn.gulp_t > 0.0:
					_snatcher_gulped_any = true
					_gulp_fx_pos = sn.pos + Vector2(0.0, -9.0)
					_gulp_fx_t = maxf(_gulp_fx_t, GULP_FX_DUR * 0.85)
				var bias: float = -400.0 if (sn.carrying_lantern or sn.sub_state == LxSnatcherBrain.SubState.CARRY) else (-200.0 if Q.is_snatcher_active_substate(sn.sub_state) else 0.0)
				var score: float = d + bias - (500.0 if sn.is_pip_rescue() else 0.0)
				if score < best_score:
					best_score = score
					best = sn
	_active_snatcher = best
	if best == null:
		_snatcher_near_t = maxf(0.0, _snatcher_near_t - delta * 1.5)
		return 0.0
	if best.is_pip_rescue():
		return 1.0 if (bool(lan["in_hand"]) or (lan_out and best.pip_beat == LxSnatcherBrain.PipBeat.RELEASED)) else 0.0
	var is_stolen: bool = best.carrying_lantern or best.sub_state == LxSnatcherBrain.SubState.CARRY or lan_carried
	if is_stolen:
		return 1.0 if (not _snatcher_killed or allow_stolen_rescue) else 0.0
	if _snatcher_killed:
		return 0.0
	if lan_out:
		return 1.0
	if bool(lan["in_hand"]):
		_snatcher_near_t += delta
	if Q.is_snatcher_active_substate(best.sub_state):
		return 1.0
	if bool(lan["in_hand"]) and not bool(Lx.state.story_flags.get("tut_bait_done", false)) and (_snatcher_gulped_any or best.gulp_count > 0 or _snatcher_near_t >= SNATCHER_LINGER_S):
		return 1.0
	return 0.0

## ONB-4: a bolt the Light Thief swallows mid-chase shows the reject X, so a shot never just vanishes.
func _thief_gulp_fx(sn: LxSnatcherBrain, wpos: Vector2) -> void:
	var sid: int = sn.get_instance_id()
	if sn.gulp_count > int(_snatcher_gulps.get(sid, 0)) and wpos.distance_to(sn.pos) <= 220.0:
		_gulp_fx_t = GULP_FX_DUR; _gulp_fx_pos = sn.pos + Vector2(0.0, -9.0); thief_gulp_shown += 1
	_snatcher_gulps[sid] = sn.gulp_count


func _draw() -> void:
	drawn_mask = 0
	if not visible or Lx.state == null:
		return
	var fred: bool = LxHudFx.flash_reduced()
	var wpos: Vector2 = Q.player_pos()
	drawn_anchor = wpos
	drawn_mask = (STAGE_SHOOT if _s1_w > 0.08 else 0) | (STAGE_RIVER if _s4_w > 0.08 else 0) | (STAGE_FX if _gulp_fx_t > 0.0 else 0)
	if _pickup_burst_t > 0.0:
		var u: float = 1.0 - clampf(_pickup_burst_t / 0.65, 0.0, 1.0)
		var col: Color = LxPalette.fade_step(1.0 - u, "cream" if (u < 0.35 and not fred) else "gold")
		if col.a > 0.0:
			CueFx.ring(self, _pickup_burst_pos, lerpf(6.0, 22.0 if fred else 26.0, u), Color(col, 1.0), col.a, 3.0)
	var show_inputs: bool = not Q.is_ceremony_open()
	if _s0_w > 0.08: _draw_stage0_lantern_pull(wpos, _s0_w, fred)
	if move_glyph_t >= MOVE_HINT_S and show_inputs:
		G.draw_move_keys(self, (wpos + Vector2(0.0, -30.0)).round(), clampf((move_glyph_t - MOVE_HINT_S) * 3.0, 0.0, 1.0), _clock, fred)
	if _lamp_w > 0.08: G.draw_first_lamp_mark(self, _first_lamp_pos(), _lamp_w, _clock, fred)
	if _s1_w > 0.08: _draw_stage1_shoot_cue(wpos, _s1_w, fred, show_inputs)
	if _s2_w > 0.08: _draw_stage2_leading_path(wpos, _s2_w, fred)
	if _s3_gap_w > 0.08: _draw_stage3_dash_chasm(_s3_gap_w, fred, show_inputs)
	if _s4_w > 0.08: _draw_stage4_river_throw(wpos, _s4_w, fred, show_inputs)
	if _gulp_fx_t > 0.0 and (not _snatcher_killed or LxPipDemo.mission_active()):
		var gu: float = 1.0 - clampf(_gulp_fx_t / GULP_FX_DUR, 0.0, 1.0)
		G.draw_gulp_reject_x(self, _gulp_fx_pos, gu, clampf(_gulp_fx_t / 0.45, 0.0, 1.0), fred)
	if _s5_w > 0.08 and _active_snatcher != null and is_instance_valid(_active_snatcher) and _active_snatcher.is_alive():
		drawn_mask |= STAGE_BIRD
		_draw_stage5_snatcher(wpos, _active_snatcher, _s5_w, fred, show_inputs)

func _draw_stage0_lantern_pull(wpos: Vector2, w: float, fred: bool) -> void:
	G.draw_stage0_lantern(self, wpos, Q.interactable_pos("lantern_pickup_1", POS_LANTERN).round(), w, _clock, fred)

func _draw_stage1_shoot_cue(wpos: Vector2, w: float, fred: bool, show_input: bool = true) -> void:
	var warden: LxEnemyBrain = Q.find_warden()
	var w_target: Vector2 = warden.pos if (warden != null and warden.is_alive()) else POS_WARDEN
	if _lamp_dark: w_target = _first_lamp_pos() + Vector2(0.0, -6.0) # D7: the first shot goes at the dark lamp, not the frog
	G.draw_stage1_shoot(self, wpos, w_target, w, _clock, fred, show_input)

func _draw_stage2_leading_path(wpos: Vector2, w: float, fred: bool) -> void:
	var pts: Array[Vector2] = [
		_warden_death_pos + Vector2(0.0, -6.0),
		Q.interactable_pos("lamp_plaza_w", LEADING_LAMPS[0]["pos"] as Vector2) + Vector2(0.0, -10.0),
		Q.interactable_pos("lamp_orchard_turn", LEADING_LAMPS[1]["pos"] as Vector2) + Vector2(0.0, -10.0),
		Q.interactable_pos("lamp_orchard_e", LEADING_LAMPS[2]["pos"] as Vector2) + Vector2(0.0, -10.0),
		Q.interactable_pos("beacon_orchard", POS_BEACON_ORCHARD) + Vector2(0.0, -10.0),
	]
	var next_pos: Vector2 = Q.interactable_pos("beacon_orchard", POS_BEACON_ORCHARD)
	var targeting_beacon: bool = true
	for entry: Dictionary in LEADING_LAMPS:
		var lid: String = str(entry["id"])
		if not Q.is_inter_bool(lid, "lit"):
			next_pos = Q.interactable_pos(lid, entry["pos"] as Vector2)
			targeting_beacon = false
			break
	var show_head: bool = not (targeting_beacon and wpos.distance_to(next_pos) <= 96.0)
	G.draw_stage2_path(self, pts, next_pos, show_head, _celebrate_t, w, _clock, fred)

func _draw_stage3_dash_chasm(w: float, fred: bool, show_input: bool = true) -> void:
	G.draw_stage3_chasm(self, POS_CHASM_TOP, POS_CHASM_BOT, _show_dash_cap and show_input, w, _clock, fred)

func _draw_stage4_river_throw(wpos: Vector2, w: float, fred: bool, show_input: bool = true) -> void:
	var lan: Dictionary = Q.lantern_status()
	var learned: bool = bool(Lx.state.story_flags.get("tut_zip_done" if bool(lan["out"]) else "tut_throw_done", false))
	G.draw_stage4_river(self, wpos, Q.interactable_pos("brazier_river_east", POS_BRAZIER_EAST), POS_PIER_LIP, bool(lan["out"]), lan["pos"] as Vector2, w, _clock, fred, show_input and not learned)

func _draw_stage5_snatcher(wpos: Vector2, sn: LxSnatcherBrain, w: float, fred: bool, show_input: bool = true) -> void:
	var lan: Dictionary = Q.lantern_status()
	var lan_out: bool = bool(lan["out"])
	var lan_carried: bool = bool(lan["carried"])
	var lan_in_hand: bool = bool(lan["in_hand"])
	var lan_pos: Vector2 = lan["pos"] as Vector2
	var ss: int = sn.sub_state
	var bob: float = 0.0
	var sn_center: Vector2 = (sn.pos + Vector2(0.0, -5.0)).round()
	var has_dash: bool = Lx.state != null and Lx.state.has_move("dash")

	var is_stolen: bool = lan_carried or sn.carrying_lantern or ss == LxSnatcherBrain.SubState.CARRY
	if is_stolen:
		G.draw_stolen_alert_ring(self, sn_center, w, _clock, fred)
		if has_dash:
			G.draw_strike_chevrons(self, wpos + Vector2(0.0, -5.0), sn_center, w, _clock, fred, true)
			if show_input:
				var d_side: float = -18.0 if sn_center.x >= wpos.x else 18.0
				G.draw_dash_keycap(self, (wpos + Vector2(d_side, -23.0 + bob)).round(), w, _clock, fred)
		return

	if _snatcher_killed and not sn.is_pip_rescue():
		return

	if lan_out:
		if sn.pip_beat == LxSnatcherBrain.PipBeat.PERCHED: return
		var z_target: Vector2 = lan_pos + Vector2(0.0, -4.0)
		var diving_or_close: bool = ss == LxSnatcherBrain.SubState.TELL or ss == LxSnatcherBrain.SubState.RUN \
				or ss == LxSnatcherBrain.SubState.GRAB or sn.pos.distance_to(lan_pos) <= 56.0
		G.draw_zip_blast_zone(self, z_target, sn_center, diving_or_close, w, _clock, fred)
		G.draw_strike_chevrons(self, wpos + Vector2(0.0, -5.0), z_target, w, _clock, fred, false)
		var zip_ready: bool = not sn.is_pip_rescue() or sn.pos.distance_to(lan_pos) <= Lx.state.get_effective_zip_radius()
		if show_input and zip_ready and not bool(Lx.state.story_flags.get("tut_zip_done", false)):
			var l_side: float = -15.0 if z_target.x >= wpos.x else 15.0
			G.draw_pixel_mouse(self, (wpos + Vector2(l_side, -22.0 + bob)).round(), false, w, _clock, fred)
		return

	if ss == LxSnatcherBrain.SubState.BAFFLED and has_dash and wpos.distance_to(sn.pos) <= SNATCHER_DASH_RANGE:
		G.draw_strike_chevrons(self, wpos + Vector2(0.0, -5.0), sn_center, w, _clock, fred, true)
		if show_input:
			var b_side: float = -18.0 if sn_center.x >= wpos.x else 18.0
			G.draw_dash_keycap(self, (wpos + Vector2(b_side, -23.0 + bob)).round(), w, _clock, fred)
		return

	if lan_in_hand and (sn.is_pip_rescue() or (not bool(Lx.state.story_flags.get("tut_bait_done", false)) and (_snatcher_gulped_any or sn.gulp_count > 0 or _snatcher_near_t >= SNATCHER_LINGER_S))):
		var bait_pos: Vector2 = Q.find_rescue_bait(wpos, sn) if sn.is_pip_rescue() else Q.find_bait_ground(wpos, sn)
		if not sn.is_pip_rescue(): # D7: the Light Thief's marked throw is drawn above the night by LxPipTrail
			G.draw_bait_guide(self, wpos + Vector2(0.0, -6.0), bait_pos, w, _clock, fred)
		if show_input:
			var r_side: float = -15.0 if bait_pos.x >= wpos.x else 15.0
			G.draw_pixel_mouse(self, (wpos + Vector2(r_side, -22.0 + bob)).round(), true, w, _clock, fred)


func _first_lamp_pos() -> Vector2:
	return Q.interactable_pos(LxIsland1TutorialFlow.FIRST_LAMP_ID, LxIsland1TutorialFlow.FIRST_LAMP_POS)


func _is_river_resolved() -> bool:
	if _river_crossed: return true
	if Lx.state != null and (bool(Lx.state.story_flags.get("tut_river_crossed", false)) or bool(Lx.state.story_flags.get("river_bridge_raised", false)) or Q.is_beacon_lit("beacon_bridge")):
		return true
	return Q.is_inter_bool("brazier_river_east", "lit") or Q.is_inter_bool("door_river_bridge", "opened")
