class_name LxValetLures
extends RefCounted
## What turns the Clockwork Valet's back (split out of brain.gd, D4J). He faces the light, and his key opens while he
## attends something that is not Wick: each is a "lure", held in the boss's RECOVER state (no attack while it lasts).
##   BOW     P1: a thrown lantern; he turns and bows to it (then fetches it back if it lies there too long).
##   FETCH   P2+: he strides to a loose lantern and hands it back.
##   LAMP    a bench lamp Wick relit after lights-out; he walks over and trims it, back to Wick.
##   WIND    a bench clock he winds (valet_clocks.gd).
##   JAM     the lantern lodged in an open well of his dial (ws_dial.gd): he drops everything, strides there and kneels
##           to prise it out (2.8 s), back to the room; then serves it back and the dial restarts the other way.
##   STUMBLE a perfect dash through his lunge or Hour Strike: he overshoots and stumbles (1.0 s), back to Wick.
## A lure ends when its light goes (recalled, caught, snuffed), when it runs its course, or on an unwind (key hit).

const L_NONE: int = 0
const L_BOW: int = 1
const L_FETCH: int = 2
const L_LAMP: int = 3
const L_WIND: int = 4
const L_JAM: int = 5
const L_STUMBLE: int = 6
const TURN_READY: float = 5.2
const BOW_MAX_P1: float = 2.6
const FETCH_SPEED: float = 76.0
const LAMP_SPEED: float = 74.0
const JAM_SPEED: float = 92.0
const JAM_FIX_S: float = 2.8
const STUMBLE_S: float = 1.0
const PINCH_S: float = 1.4

var v: LxBossBase = null


func _init(p_boss: LxBossBase) -> void:
	v = p_boss


func begin(kind_l: int, lamp: Object = null) -> void:
	var b: LxClockworkValetBoss = v as LxClockworkValetBoss
	b._recover_left = v.state_timer if v.boss_state == LxBossBase.BossState.RECOVER and b.lure == L_NONE else 0.0
	v._release_token()
	v.active_attack_id = ""
	b.lure = kind_l
	b.lure_t = 0.0
	b.lure_lamp = lamp
	b.lure_stand = Vector2.INF
	b.lure_fix = 0.0
	v._set_boss_state(LxBossBase.BossState.RECOVER, 99.0)
	v.last_recover_duration = 99.0
	if kind_l == L_BOW or kind_l == L_FETCH or kind_l == L_LAMP:
		v.set_meta(&"lx_turn_at", b._clock) # D6: valet_draw.gd plays the turn beat (look snaps to the light, key flares)
	match kind_l:
		L_BOW:
			b.stats["bows"] = int(b.stats["bows"]) + 1
			v.stage.play_sfx("valet_bow_chime", v.pos)
		L_FETCH:
			b.stats["fetches"] = int(b.stats["fetches"]) + 1
			v.stage.play_sfx("clockwork_chime", v.pos)
		L_LAMP:
			b.stats["lamp_lures"] = int(b.stats["lamp_lures"]) + 1
			v.stage.play_sfx("valet_bow_chime", v.pos)
		L_JAM:
			b.stats["jam_lures"] = int(b.stats.get("jam_lures", 0)) + 1
			v.stage.play_sfx("shield_clang", v.pos)
		L_STUMBLE:
			b.stats["stumbles"] = int(b.stats.get("stumbles", 0)) + 1
			v.stage.play_sfx("d4j_valet_stumble", v.pos)


func end() -> void:
	var b: LxClockworkValetBoss = v as LxClockworkValetBoss
	b.lure = L_NONE
	b.lure_lamp = null
	b.lure_t = 0.0
	if v.boss_state == LxBossBase.BossState.RECOVER:
		if b._recover_left > 0.05:
			v._set_boss_state(LxBossBase.BossState.RECOVER, b._recover_left)
			v.last_recover_duration = b._recover_left
		else:
			v._set_boss_state(LxBossBase.BossState.READY, 0.0)
			v.cooldown = maxf(v.cooldown, 0.45)
	b._recover_left = 0.0


func hand_back_lantern() -> bool:
	var w: LxWick = Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null
	if w == null or w.lantern == null or w.dead:
		return false
	var lan: LxLantern = w.lantern
	if lan.state != LxLantern.State.FLYING and lan.state != LxLantern.State.HANGING:
		return false
	lan.state = LxLantern.State.RECALLING
	lan.harmless_recall = true
	lan.hit_ids.clear()
	lan.call("_begin_recall_arc", w)
	var b: LxClockworkValetBoss = v as LxClockworkValetBoss
	b.stats["handbacks"] = int(b.stats["handbacks"]) + 1
	v.stage.play_sfx("lantern_recall", lan.pos)
	return true


## A tin footman brings him the lantern: he takes it, polishes it (+2 toward a Return Service) and serves it back.
func receive_lantern(_fm: Object) -> void:
	var b: LxClockworkValetBoss = v as LxClockworkValetBoss
	var w: LxWick = Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null
	if w == null or w.lantern == null:
		return
	var lan: LxLantern = w.lantern
	lan.carrier = null
	lan.state = LxLantern.State.HANGING
	lan.pos = v.pos; lan.prev_pos = v.pos; lan.global_position = v.pos.round(); lan.vel = Vector2.ZERO
	hand_back_lantern()
	b.polish = mini(b.polish + 2, b.POLISH_MAX + 2)
	b.stats["staff_served"] = int(b.stats.get("staff_served", 0)) + 1
	if b.lure == L_BOW or b.lure == L_FETCH:
		end()


func tick(dt: float) -> void:
	var b: LxClockworkValetBoss = v as LxClockworkValetBoss
	if v.boss_state != LxBossBase.BossState.RECOVER:
		b.lure = L_NONE
		return
	b.lure_t += dt
	match b.lure:
		L_BOW:
			if not b._is_lantern_out():
				end(); return
			var lp: Vector2 = b._get_lantern_pos()
			v._face_point(lp, TURN_READY, dt)
			if b.lure_t >= BOW_MAX_P1 or (lp.distance_to(v.pos) > 170.0 and b.lure_t > 0.8):
				if b._lantern_free():
					b.lure = L_FETCH
					b.lure_t = 0.0
					b.stats["fetches"] = int(b.stats["fetches"]) + 1
		L_FETCH:
			if not b._is_lantern_out():
				end(); return
			var lp2: Vector2 = b._get_lantern_pos()
			v._face_point(lp2, TURN_READY, dt)
			if v.pos.distance_to(lp2) > 15.0:
				v.move_boss((lp2 - v.pos).normalized() * FETCH_SPEED * dt, false)
			if (v.pos.distance_to(lp2) <= 18.0 or b.lure_t > 4.0) and b._lantern_free():
				hand_back_lantern()
				end()
		L_LAMP:
			var lamp: Object = b.lure_lamp
			if lamp == null or not is_instance_valid(lamp) or not bool(lamp.call("wants_trim")):
				end(); return
			var lpos: Vector2 = lamp.get("pos") as Vector2
			var stand: Vector2 = lamp.call("stand_pos") as Vector2
			v._face_point(lpos, TURN_READY, dt)
			if v.pos.distance_to(stand) > 4.0 and float(lamp.get("trim_t")) <= 0.0:
				v.move_boss((stand - v.pos).normalized() * LAMP_SPEED * dt, false)
			if v.pos.distance_to(stand) <= 6.0 or (v.pos.distance_to(lpos) <= 34.0 and b.lure_t > 3.0) or b.lure_t > 5.0:
				lamp.call("begin_trim", PINCH_S)
			if float(lamp.get("trim_t")) >= PINCH_S:
				lamp.call("snuff", true)
				b.stats["trims"] = int(b.stats["trims"]) + 1
				end()
		L_JAM:
			_tick_jam(dt)
		L_STUMBLE:
			if b.lure_t >= STUMBLE_S * maxf(1.0, v.get_tell_scale()):
				end()


func _tick_jam(dt: float) -> void:
	var b: LxClockworkValetBoss = v as LxClockworkValetBoss
	var dial: LxWsDial = b.dial.dial
	if dial == null or not dial.is_jammed():
		end(); return
	var wc: Vector2 = dial.jam_pos()
	if b.lure_stand == Vector2.INF:
		var from: Vector2 = (v.pos - wc).normalized() if v.pos.distance_to(wc) > 1.0 else (dial.pos - wc).normalized()
		b.lure_stand = wc + from * 22.0
	v._face_point(wc, TURN_READY, dt)
	if b.lure_fix <= 0.0:
		if v.pos.distance_to(b.lure_stand) > 4.0 and b.lure_t < 4.0:
			v.move_boss((b.lure_stand - v.pos).normalized() * JAM_SPEED * dt, false)
		else:
			b.lure_fix = 0.001 # kneels: from here the clock runs
		return
	b.lure_fix += dt
	if b.lure_fix >= JAM_FIX_S * maxf(1.0, v.get_tell_scale()):
		b.lure_fix = 0.0
		v.stage.play_sfx("d4j_valet_pry", v.pos)
		hand_back_lantern() # the lantern leaves the cog: the dial restarts the other way (ws_dial.gd)
		end()
