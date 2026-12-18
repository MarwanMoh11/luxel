class_name LxClockworkValetBoss
extends LxBossBase
## Island 1 mini-boss: the Clockwork Valet (1:manor_r5, the Valet's Workshop), rebuilt for D4J (docs/fullgame/compete/
## work/D4J_VALET.md): he fights on his own clock face. The workshop floor is a dial he winds (ws_dial.gd, driven by
## valet_dial_ctl.gd): its rings carry Wick, his staff and the lantern; its wells open into turning teeth; at midnight
## its great hand points the way he runs. His one rule stays: he faces the light.
## - Lantern in Wick's hand: the light is Wick. His trays take every hit from the front (bolts polish up a Return
##   Service); his key is sheathed.
## - The light elsewhere (valet_lures.gd): a thrown lantern (bow, then fetch), a relit lamp (trim), a bench clock
##   (wind), the lantern jammed in a well (he kneels to prise it out), a perfect dash through his run (stumble). Then the
##   key on his back is open and ANY blow from behind or beside him turns it, bolts too (Marwan 2026-12-18; D4J had
##   heavy blows only): x2 and an unwind (2.2 s, open all round). His back is a big hit area while the key is open.
## - Three movements (valet_dial_ctl.gd): I the dial wakes; II lights out, the works open, tin footmen; III midnight,
##   the great hand and the Hour Strike (valet_moves.gd).
## Every attack draws its zone and is logged in `fair` / `dmg_log` for tests/luxel/manor_r5_check; the dial logs its own
## hazards (wells) in its `events`.

const Draw := preload("res://luxel/bosses/clockwork_valet/valet_draw.gd")

enum Lure { NONE, BOW, FETCH, LAMP, WIND, JAM, STUMBLE } # LxValetLures.L_* (valet_clocks.gd uses WIND = 4)

const BACK_COS: float = -0.26         # a hit travelling within ~105 deg of his facing came from behind or beside him (was 0.34, ~70 deg; Marwan 2026-12-18: more forgiving)
const BACK_MARGIN: float = 12.0       # while his key is open his back is a big hit area: his body + this, pushed to his back
const BACK_PUSH: float = 12.0
const BACK_BODY: Rect2 = Rect2(-18.0, -56.0, 36.0, 56.0)
const KEY_MULT: float = 2.0
const UNWIND_S: float = 2.2
const UNWIND_JAM_S: float = 2.8
const TURN_READY: float = 5.2
const POLISH_MAX: int = 4
const HUB_GLIDE: float = 210.0 # III: the hub reels him back to the centre of his dial (he glides, feet on the floor)
const CLOSE_LUNGE: float = 18.0 # III: only a Wick on top of him gets a lunge where he stands; else he takes his hub first
const ANSWERS: Array[int] = [1, 2, 2] # attacks he owes after an unwind, by movement (I, II, III)
const LAMP_KIND: String = "ws_bench_lamp"

var lure: int = Lure.NONE
var lure_t: float = 0.0
var lure_lamp: Object = null
var lure_stand: Vector2 = Vector2.INF
var lure_fix: float = 0.0
var polish: int = 0
var lights_out: bool = false
var stats: Dictionary = {}
var fair: Array[Dictionary] = []
var dmg_log: Array[Dictionary] = []
var _clock: float = 0.0
var _serial: int = 0
var _tell_info: Dictionary = {}
var _aim_dir: Vector2 = Vector2.DOWN
var _lunge_hit: bool = false
var _recover_left: float = 0.0
var _after_unwind: String = ""
var _prev_bs: int = -1
var _snuff_queue: Array[float] = []
var _key_spin: float = 0.0
var _serve_back: bool = false
var answers_owed: int = 0 # D4J: after an unwind he answers with this many attacks before any light can turn him again
var _intro_show: bool = false
var _intro_at: Vector2 = Vector2.ZERO # what he gazes at in the opening (a lamp, else away from Wick)
var clocks: LxValetClocks = LxValetClocks.new(self) # his bench clocks (valet_clocks.gd)
var nudge: LxValetNudge = LxValetNudge.new(self) # a wordless glance when the fight stalls (valet_nudge.gd)
var lures: LxValetLures = LxValetLures.new(self) # what turns his back (valet_lures.gd)
var moves: LxValetMoves = LxValetMoves.new(self) # his attacks (valet_moves.gd)
var dial: LxValetDialCtl = LxValetDialCtl.new(self) # his floor and his footmen (valet_dial_ctl.gd)
var opening: LxValetOpening = LxValetOpening.new(self) # he waits, back turned, for the blow that starts it (valet_opening.gd)
var intro: LxValetIntro = LxValetIntro.new(self) # CUT VALET: at his far workbench, his first visit pans to him (valet_intro.gd)
var clock := LxAnimClock.new() # one-shot anims (tell, lunge) play from frame 0 (kit/anim_clock.gd)
var art = preload("res://luxel/bosses/clockwork_valet/valet_art.gd").new(self) # hurt pose, damage sheets, impact (visual only)


func _init() -> void:
	super._init()
	kind = "clockwork_valet"
	boss_id = "clockwork_valet"
	boss_name_key = "ISL1_BOSS_VALET"
	island_id = 1
	is_miniboss = true
	reward_heart = "none"
	music_cue = "isl1_boss_minor_p1"
	music_p2_cue = "isl1_boss_minor_p2"
	max_hp = 80.0 # 70 -> 80 (2026-12-05): the opening blow's chunk (valet_opening.gd) cut the skilled fight to ~55 s; 80 puts it back at ~65-72 s
	hp = 80.0
	body_radius = 10.5
	move_speed = 40.0
	stagger_threshold = 9999.0        # only the key unwinds him
	stagger_duration = UNWIND_S
	post_stagger_immunity = 0.0
	punish_dmg_mult = 1.25
	post_recover_cd = 0.35
	intro_duration = LxValetOpening.INTRO_S # the wake after the opening blow (valet_opening.gd)
	phase_shift_duration = 2.0
	death_duration = 2.1
	shard_drop = 20
	set_meta(&"has_damage_art", true); set_meta(&"damage_leaks", true); set_meta(&"hit_flash_cap", 0.034) # his sheets show the damage; steam still leaks (hit_react)


func _configure_boss(_spec: Dictionary) -> void:
	set_meta(&"no_phase_sigil", true) # D4C N4: no rune ring at his feet in phase 2 (damage_fx.draw_phase_sigil, once it reads this)
	set_meta(&"lx_foe_rim", true) # D4H: READABLE's moon rim over the darkness (luxel/world/foe_lights.gd), as every dark foe
	configure_phases([0.66, 0.33])
	set_meta(&"commit_anims", {"tray_lunge": "lunge", "spotlight_salute": "salute", "return_service": "serve", "hour_strike": "lunge"})
	moves.register()
	_reset_stats()


func _reset_stats() -> void:
	stats = {"unwinds": 0, "key_hits": 0, "key_chips": 0, "blocked": 0, "returns": 0, "bows": 0, "fetches": 0,
		"handbacks": 0, "lamp_lures": 0, "trims": 0, "jam_lures": 0, "stumbles": 0, "slips": 0, "strikes": 0,
		"self_winds": 0, "staff_served": 0, "lights_out": false, "phase2": false, "phase3": false}


## D10 VALET3 (docs/fullgame/compete/work/D10_VALET3.md): the phase-III staging, the lit back plate and the dull tray
## deflect. `-- valet3=0` plays the fight as before them (A/B captures); fight numbers are the same either way.
static var _v3: int = -1
static func v3() -> bool:
	if _v3 < 0:
		_v3 = 0 if OS.get_cmdline_user_args().has("valet3=0") else 1
	return _v3 == 1


func _lock_aim(tgt: Vector2) -> void:
	_aim_dir = (tgt - pos).normalized() if tgt.distance_to(pos) > 1.0 else Vector2.from_angle(facing)
	facing = _aim_dir.angle()


# ---- fairness log (read by tests/luxel/manor_r5_check) ----------------------------------------------------------

func _log_tell(id: String, base: float, zone: Dictionary) -> void:
	_serial += 1
	_tell_info = zone.duplicate()
	_tell_info["serial"] = _serial
	_tell_info["id"] = id
	_tell_info["t0"] = _clock
	_tell_info["t_end"] = _clock + last_tell_duration
	fair.append({"serial": _serial, "id": id, "tell": last_tell_duration, "base": base, "tg": str(zone.get("tg", "")),
		"assist": get_tell_scale(), "zone": _tell_info})


func emit_boss_damage(hit_dir: Vector2, dmg: float, src: String = "", from_pos: Vector2 = Vector2.ZERO, telegraphed: bool = true) -> void:
	var ser: int = int(src.get_slice("#", 1)) if src.contains("#") else -1
	var zone: Dictionary = {}
	for f: Dictionary in fair:
		if int(f["serial"]) == ser:
			zone = f["zone"] as Dictionary
	var wp: Vector2 = _get_wick_pos()
	dmg_log.append({"serial": ser, "id": src.get_slice("#", 0), "t": _clock,
		"since_tell_end": (_clock - float(zone.get("t_end", -99.0))) if not zone.is_empty() else 99.0,
		"inside": _in_zone(zone, wp), "telegraphed": telegraphed})
	super.emit_boss_damage(hit_dir, dmg, src.get_slice("#", 0), from_pos, telegraphed and not zone.is_empty())


static func _in_zone(z: Dictionary, p: Vector2) -> bool:
	if z.is_empty():
		return false
	var o: Vector2 = z["from"] as Vector2
	if str(z["tg"]) == "lane":
		return Geometry2D.get_closest_point_to_segment(p, o, z["to"] as Vector2).distance_to(p) <= float(z["hw"]) + 12.0
	var rel: Vector2 = p - o
	if rel.length() > float(z["r"]) + 10.0:
		return false
	if rel.length() < 16.0:
		return true
	var mid: float = (float(z["a0"]) + float(z["a1"])) * 0.5
	var half: float = (float(z["a1"]) - float(z["a0"])) * 0.5
	return absf(angle_difference(mid, rel.angle())) <= half + atan2(10.0, rel.length())


# ---- the light he faces -----------------------------------------------------------------------------------------

func _lamps() -> Array[Object]:
	var out: Array[Object] = []
	if world_ctx != null and is_instance_valid(world_ctx) and world_ctx.has_method("get_interactables"):
		for it_v: Variant in (world_ctx.call("get_interactables") as Array):
			if it_v is Object and is_instance_valid(it_v) and str((it_v as Object).get("kind")) == LAMP_KIND:
				out.append(it_v as Object)
	return out


func _fresh_lamp() -> Object:
	if not lights_out:
		return null
	var best: Object = null
	var bd: float = INF
	for l: Object in _lamps():
		if bool(l.call("wants_trim")):
			var d: float = pos.distance_to(l.get("pos") as Vector2)
			if d < bd:
				bd = d
				best = l
	return best


func _lantern_free() -> bool:
	if not _is_lantern_out():
		return false
	var w: LxWick = Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null
	if w != null and (w.is_zipping() or w.lantern == null or w.lantern.state == LxLantern.State.CARRIED):
		return false
	return true


## The lantern is in a footman's arms: his staff are bringing it; he waits for it (no bow, no fetch).
func _lantern_carried() -> bool:
	var w: LxWick = Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null
	return w != null and w.lantern != null and w.lantern.state == LxLantern.State.CARRIED


## The opening (valet_opening.gd): he waits with his back turned until a blow lands on it; only then does the fight
## start. Anything else that starts it (a test's engage()) wakes him quietly.
func engage() -> void:
	opening.wake_quiet()
	super.engage()


func take_hit(hit: LxHit) -> int:
	if opening.waiting and boss_state == BossState.IDLE and is_alive():
		return opening.take_hit(hit)
	return super.take_hit(hit)


func attention_pos() -> Vector2:
	if _intro_show:
		return _intro_at
	if lure == Lure.JAM and dial.dial != null and dial.dial.is_jammed():
		return dial.dial.jam_pos()
	if lure == Lure.STUMBLE:
		return pos + Vector2.from_angle(facing) * 40.0
	if lure >= Lure.LAMP and lure_lamp != null and is_instance_valid(lure_lamp): # a lamp he trims, a clock he winds
		return lure_lamp.get("pos") as Vector2
	if _is_lantern_out():
		return _get_lantern_pos()
	return _get_wick_pos()


func is_key_exposed() -> bool: # sheathed while he owes Wick his turn (no unwind lock, LxBossBase.owes_turn)
	return boss_state == BossState.STAGGER or (not owes_turn and (lure != Lure.NONE or _intro_show)) # _intro_show: the opening


## The pose his sheet should play for a beat with its own animation (valet_art.gd picks it, or a placeholder).
func pose_anim() -> String:
	var ia: String = intro.anim() # CUT VALET: at work at his bench until the blow on his back
	if ia != "": return ia
	if opening.hurt_on(): return "hurt" # the opening blow: his jolt before he turns
	if dial.self_winding: return "self_wind"
	if lure == Lure.JAM and lure_fix > 0.0: return "kneel_fix"
	if lure == Lure.STUMBLE: return "stumble"
	if active_attack_id == "hour_strike" and boss_state == BossState.TELL: return "strike_tell"
	if active_attack_id == "hour_strike" and boss_state == BossState.COMMIT: return "strike"
	return ""


func _step_ready(dt: float, target: Vector2) -> void:
	_face_point(attention_pos(), TURN_READY, dt)
	var can_tok: bool = _can_claim_token()
	state = State.POSITION if can_tok else State.WAIT_TOKEN
	var to_hub: bool = phase >= 3 and not dial.at_hub() and pos.distance_to(target) > CLOSE_LUNGE
	if cooldown <= 0.0 and can_tok and not to_hub:
		var pick: String = "return_service" if (polish >= POLISH_MAX and float(_attack_cds.get("return_service", 0.0)) <= 0.0) else _pick_next_attack(pos.distance_to(target))
		if pick == "return_service" and polish < POLISH_MAX:
			pick = "tray_lunge" if pos.distance_to(target) < 96.0 else "spotlight_salute"
		if pick == "hour_strike" and not dial.at_hub():
			pick = "tray_lunge"
		if pick == "tray_lunge" and phase >= 3 and v3() and int(stats.get("strikes", 0)) == 0:
			# D10 VALET3 (GAP #10): midnight's first beat is the hand's alone: no lunge until it has pointed one Hour Strike
			pick = "spotlight_salute" if float(_attack_cds.get("spotlight_salute", 0.0)) <= 0.0 else ""
		if phase >= 3 and dial.at_hub() and pos.distance_to(target) >= LxValetMoves.STRIKE_MIN_WICK and float(_attack_cds.get("hour_strike", 0.0)) <= 0.0 and pick != "return_service":
			pick = "hour_strike" # midnight: from his hub he strikes down the hand
		if not pick.is_empty() and _claim_token():
			_begin_attack(pick, target)
			return
	if to_hub or (phase >= 3 and pos.distance_to(dial.hub()) > 4.0 and pos.distance_to(target) > CLOSE_LUNGE):
		move_boss((dial.hub() - pos).normalized() * minf(HUB_GLIDE * dt, pos.distance_to(dial.hub())), false)
		return
	if phase < 3:
		_step_boss_reposition(dt, target)


func _step_tell_state(dt: float, target: Vector2) -> void:
	var c: Dictionary = _attacks.get(active_attack_id, {}) as Dictionary
	state_timer -= dt
	facing = _aim_dir.angle()
	if state_timer <= 0.0:
		_enter_attack_commit(c, target)


## Kept for valet_clocks.gd and older callers.
func _begin_lure(kind_l: int, lamp: Object = null) -> void: lures.begin(kind_l, lamp)
func _end_lure() -> void: lures.end()
func _hand_back_lantern() -> void: lures.hand_back_lantern()
func receive_lantern(fm: Object) -> void: lures.receive_lantern(fm)


func _on_attack_recover_start(id: String) -> void:
	answers_owed = maxi(0, answers_owed - 1)
	moves.on_recover_start(id)


func tick(dt: float) -> void:
	intro.sim_tick(dt) # CUT VALET: the intro's timeline, also while he stands frozen under its letterbox
	super.tick(dt)


func _step_brain(dt: float) -> void:
	if opening.waiting and boss_state == BossState.IDLE:
		opening.tick(dt) # back turned, key glowing: nothing engages him but the blow
		if intro.get_parent() == null: add_child(intro)
		intro.waiting_tick() # CUT VALET: the first visit's intro (valet_intro.gd)
	else:
		super._step_brain(dt)
		_sync_back_area()
	clock.step(self, active_attack_id)


## While his key is open (a lure, an unwind) his back is a big hit area (LxHurtShape.EXTRA, local to his feet), like the
## opening's: his whole body and a margin, leaned to his back. Gone while his trays are up.
func _sync_back_area() -> void:
	if is_alive() and boss_state != BossState.DEATH and is_key_exposed():
		var r: Rect2 = BACK_BODY.grow_individual(BACK_MARGIN, 0.0, BACK_MARGIN, BACK_MARGIN)
		r.position -= Vector2.from_angle(facing) * BACK_PUSH
		set_meta(LxHurtShape.EXTRA, [r])
	elif has_meta(LxHurtShape.EXTRA):
		remove_meta(LxHurtShape.EXTRA)


## Under a card every foe skips its tick (fairness.gd), so nothing asks him to redraw: keep his drawn body (and with it
## his hurt shape, LxHurtShape) fresh while he stands frozen.
func _process(_delta: float) -> void:
	if is_alive() and LxFairness.frozen(self):
		queue_redraw()


## Draw only: the salute and the serve carry him a step into the throw and back (the bolts leave from `pos` at the
## commit's start, unchanged); a hit rocks him back a pixel or two.
func _visual_offset() -> Vector2:
	art.sync_draw() # D4H: no step over a tell that began after the walk was picked (drawing only)
	var o := Vector2.ZERO
	var throw: bool = active_attack_id == "spotlight_salute" or active_attack_id == "return_service"
	if throw and boss_state == BossState.COMMIT:
		var u: float = clampf(anim_t / 0.3, 0.0, 1.0)
		o = _aim_dir * 6.0 * u * u * (3.0 - 2.0 * u)
	elif throw and boss_state == BossState.RECOVER:
		o = _aim_dir * 6.0 * maxf(0.0, 1.0 - anim_t / 0.45)
	if flash_t > 0.0 and not LxHudFx.flash_reduced():
		o -= Vector2.from_angle(facing) * (2.0 if flash_t > 0.06 else 1.0)
	return o.round()


func _on_boss_tick(dt: float, _target: Vector2) -> void:
	_clock += dt
	_key_spin += dt * (-9.0 if boss_state == BossState.STAGGER else (6.0 if lure != Lure.NONE else 0.0))
	_tick_snuffs(dt); clocks.tick(dt); nudge.tick(dt); art.tick(dt); dial.tick(dt)
	move_speed = 52.0 if phase >= 2 else 40.0
	opening.intro_tick(dt) # the opening blow: his jolt, then the snap round with the clack
	# the unwind just ended: a lamp he was lured by is flicked out, a loose lantern is fetched back to Wick
	if _prev_bs == BossState.STAGGER and boss_state != BossState.STAGGER and boss_state != BossState.DEATH:
		answers_owed = ANSWERS[clampi(phase, 1, 3) - 1]
		if _after_unwind == "lamp":
			for l: Object in _lamps():
				if bool(l.call("wants_trim")): l.call("snuff", true)
		_after_unwind = ""
	_prev_bs = boss_state
	if boss_state == BossState.DEATH:
		return
	if _serve_back:
		_serve_back = false
		if _lantern_free() and boss_state != BossState.STAGGER and not (dial.dial != null and dial.dial.is_jammed()):
			lures.hand_back_lantern()
			stats["served"] = int(stats.get("served", 0)) + 1
			if lure != Lure.NONE: lures.end()
			return
	if lure != Lure.NONE:
		lures.tick(dt)
		return
	if dial.self_winding:
		return
	var jammed: bool = dial.dial != null and dial.dial.is_jammed()
	if jammed and boss_state == BossState.TELL and not owes_turn and answers_owed <= 0:
		lures.begin(Lure.JAM) # a spanner in his works: he drops what he has not yet thrown
		return
	if boss_state != BossState.READY and boss_state != BossState.RECOVER:
		return
	if owes_turn or answers_owed > 0: # unwound: he answers Wick (II-III: a chain) before any light can turn him again
		return
	var lamp: Object = _fresh_lamp()
	if jammed:
		lures.begin(Lure.JAM)
	elif lamp != null:
		lures.begin(Lure.LAMP, lamp)
	elif _lantern_free() and not _lantern_carried() and not _footman_going() and phase < 3:
		lures.begin(Lure.BOW if phase < 2 else Lure.FETCH) # III: midnight: only a jam turns him (his footmen fetch)


## A footman is already on its way to the lantern: he leaves it to his staff.
func _footman_going() -> bool:
	var w: LxWick = Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null
	return w != null and w.lantern != null and w.lantern.has_meta(LxFootmanBrain.CLAIM_META) and phase >= 2


# ---- hits: trays in front, the key behind ------------------------------------------------------------------------

func _modify_incoming_damage(hit: LxHit, dmg: float) -> float:
	var h: Dictionary = _read_hit(hit)
	if boss_state == BossState.STAGGER:
		return dmg
	var src: String = str(h["source"])
	if bool(h["pierce"]) or bool(h["cracks_armour"]):
		return dmg                         # a piercing beam goes between the trays (no unwind)
	var d: Vector2 = h["dir"] as Vector2
	if d.length_squared() < 0.001:
		var o: Vector2 = h["origin"] as Vector2
		d = (pos - o).normalized() if o.distance_to(pos) > 1.0 else Vector2.ZERO
	var from_back: bool = d.length_squared() > 0.001 and d.normalized().dot(Vector2.from_angle(facing)) >= BACK_COS
	if is_key_exposed() and from_back:
		# any blow on the open key turns it, bolts included (Marwan 2026-12-18: "it can be triggered by normal bullets
		# now"; D4J had heavy blows only, a bolt chipped)
		stats["key_hits"] = int(stats["key_hits"]) + 1
		if not hit.is_heavy():
			stats["key_chips"] = int(stats["key_chips"]) + 1 # still counted: how many unwinds a bolt started
		_begin_unwind()
		return dmg * KEY_MULT
	clank_t = 0.14
	stats["blocked"] = int(stats["blocked"]) + 1
	if src == LxHit.SOURCE_BOLT:
		polish = mini(polish + 1, POLISH_MAX + 2)
	elif src == LxHit.SOURCE_THROW:
		_serve_back = true                 # a lantern thrown into his trays is caught and served straight back
		polish = mini(polish + 2, POLISH_MAX + 2)
	if src == LxHit.SOURCE_THROW or not v3():
		stage.play_sfx("shield_clang", pos) # the catch rings bright; D10: every other guarded blow is only Wick's dull deflect
	return 0.0


func _begin_unwind() -> void:
	_after_unwind = "lamp" if lure == Lure.LAMP else ""
	var jam: bool = lure == Lure.JAM
	lure = Lure.NONE
	lure_lamp = null
	_recover_left = 0.0
	_release_token()
	active_attack_id = ""
	stats["unwinds"] = int(stats["unwinds"]) + 1
	var unwind: float = (UNWIND_JAM_S if jam else UNWIND_S) + LxGuardChip.take_dent_bonus(self) # dented trays: longer (D4B_E3)
	_set_boss_state(BossState.STAGGER, unwind)
	staggered.emit(unwind)
	if Lx.hitstop != null and is_instance_valid(Lx.hitstop):
		Lx.hitstop.trigger(0.07)
	LxDamageFx.boss_impact(pos, 0.16, 70.0, 76.0, 76.0, 1.3, 0.30)
	stage.play_sfx("valet_unwind", pos)


# ---- phases, lamps, reset ----------------------------------------------------------------------------------------

func _on_phase_enter(new_phase: int) -> void:
	lure = Lure.NONE
	lure_lamp = null
	dial.self_winding = false
	if new_phase == 2:
		stats["phase2"] = true
		_snuff_queue.assign([0.45, 0.95, 1.45])
		stage.shake(0.18)
		stage.play_sfx("bell_warden_phase2", pos)
	elif new_phase == 3:
		stats["phase3"] = true
		stage.shake(0.22)
		stage.play_sfx("d4j_valet_midnight", pos)
	if _lantern_free() and not (dial.dial != null and dial.dial.is_jammed()):
		lures.hand_back_lantern()
	dial.on_phase(new_phase)


func _tick_snuffs(dt: float) -> void:
	if _snuff_queue.is_empty():
		return
	for i: int in range(_snuff_queue.size()):
		_snuff_queue[i] -= dt
	if _snuff_queue[0] <= 0.0:
		_snuff_queue.pop_front()
		var lamps: Array[Object] = _lamps()
		lamps.sort_custom(func(a: Object, b: Object) -> bool: return (a.get("pos") as Vector2).x < (b.get("pos") as Vector2).x)
		for l: Object in lamps:
			if bool(l.get("lit")) and bool(l.get("in_arena")):
				l.call("snuff", false)
				break
		if _snuff_queue.is_empty():
			lights_out = true
			stats["lights_out"] = true
			for l2: Object in _lamps():
				if bool(l2.get("lit")) and bool(l2.get("in_arena")): l2.call("snuff", false)


func _on_reset_encounter() -> void:
	lure = Lure.NONE; clocks.reset(); nudge.reset(); art.reset(); dial.reset(); opening.reset() # waiting again
	intro.abort(); intro.prepare() # CUT VALET: back at his bench (valet_intro.gd prepare)
	lure_lamp = null
	lure_t = 0.0
	lure_fix = 0.0
	polish = 0
	lights_out = false
	_lunge_hit = false
	_after_unwind = ""
	_recover_left = 0.0
	_snuff_queue.clear()
	_serve_back = false
	answers_owed = 0
	_prev_bs = -1
	_reset_stats()
	for l: Object in _lamps():
		l.call("relight")


func _on_death_start() -> void:
	lure = Lure.NONE; clocks.stop(); dial.on_death()
	_snuff_queue.clear()
	stage.play_sfx("valet_unwind", pos)
	stage.shake(0.22)
	for l: Object in _lamps():
		l.call("relight")


func _emit_enemy_hit(hit: Object, result: int) -> void:
	art.on_hit(hit, result)
	super._emit_enemy_hit(hit, result)


func hit_impact(hr: LxHitReact, at: Vector2, c: Vector2, d: Vector2, p: float, big: bool, killed: bool) -> bool:
	return art.impact(hr, at, c, d, p, big, killed)


func _body_color() -> Color:
	return (PAL["wine"] if phase >= 2 else PAL["plum"]) as Color


func debug_state() -> Dictionary:
	var d: Dictionary = super.debug_state()
	d["lure"] = lure
	d["polish"] = polish
	d["lights_out"] = lights_out
	d["stats"] = stats.duplicate()
	return d


func pip_hint(wick: LxWick) -> Dictionary: # Pip's beats in this fight: valet_pip.gd (read only)
	return (preload("res://luxel/bosses/clockwork_valet/valet_pip.gd")).hint(self, wick)


# ---- drawing (valet_draw.gd): his gaze, trays, the key, the stall nudge --------------------------------------------

func _draw_boss_extra(off: Vector2) -> void:
	Draw.draw(self, off)
