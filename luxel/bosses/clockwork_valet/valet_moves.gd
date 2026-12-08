class_name LxValetMoves
extends RefCounted
## The Clockwork Valet's attacks (split out of brain.gd, D4J). Every one draws its zone and is logged for FAIR.
##   tray_lunge        a flat lunge along a coral lane (all phases)
##   spotlight_salute  a fan of light from the trays (sector)
##   return_service    polished bolts (and a footman-served lantern) returned as a 7-bolt fan (sector)
##   hour_strike       P3: on his hub, the great hand swings to point at Wick and locks; he runs down it to the rim
## A perfect dash through the lunge or the strike (Wick dashing through his body during the run) slips under the trays:
## the hit is lost and he stumbles past, key open (valet_lures.gd STUMBLE).

const LUNGE_SPEED: float = 300.0
const LUNGE_LEN: float = 112.0
const LUNGE_HALF_W: float = 18.0
const SALUTE_R: float = 152.0
const STRIKE_SPEED: float = 330.0
const STRIKE_HALF_W: float = 15.0
const STRIKE_TELL: float = 0.6
const STRIKE_MIN_WICK: float = 26.0  # never at a Wick this close (0.6 s tell, a 30 px lane: a sidestep clears it)
const SLIP_R: float = 16.0

var v: LxBossBase = null
var slipped: bool = false
var strike_to: Vector2 = Vector2.ZERO


func _init(p_boss: LxBossBase) -> void:
	v = p_boss


func _b() -> LxClockworkValetBoss: return v as LxClockworkValetBoss


func register() -> void:
	var b: LxClockworkValetBoss = _b()
	v.register_attack("tray_lunge", {
		"weight": 1.2, "tell": 0.55, "commit": LUNGE_LEN / LUNGE_SPEED, "recover": 1.05, "cooldown": 1.4,
		"on_tell_start": func(_bb: LxBossBase, tgt: Vector2) -> void:
			b._lock_aim(tgt)
			var to_p: Vector2 = v.pos + b._aim_dir * (LUNGE_LEN + v.body_radius + 7.0)   # his whole reach
			v.ground.warn_lane(v.pos, to_p, LUNGE_HALF_W, v.last_tell_duration, 0.0, "coral", "charge") # D10 TELLS2: a charge lane
			b._log_tell("tray_lunge", 0.55, {"tg": "lane", "from": v.pos, "to": to_p, "hw": LUNGE_HALF_W})
			if v.phase >= 3: b.dial.park_hand_off(v.pos, to_p, LUNGE_HALF_W) # D10: the great hand stands off its lane
			v.stage.play_sfx("warden_lunge_tell", v.pos),
		"on_commit_start": func(_bb: LxBossBase, _tgt: Vector2) -> void:
			b._lunge_hit = false; slipped = false
			v.stage.shake(0.12)
			v.stage.play_sfx("warden_swing", v.pos),
		"on_commit": func(_bb: LxBossBase, _tgt: Vector2, dt: float, _el: float) -> void:
			v.move_boss(b._aim_dir * LUNGE_SPEED * dt, false)
			_body_hit("valet_lunge"),
	})
	v.register_attack("spotlight_salute", {
		"weight": 1.1, "tell": 0.6, "commit": 0.40, "recover": 1.0, "cooldown": 1.5,
		"on_tell_start": func(_bb: LxBossBase, tgt: Vector2) -> void:
			b._lock_aim(tgt)
			var a: float = b._aim_dir.angle()
			var hw: float = _salute_spread() * 0.5 + 0.05
			v.ground.warn_sector(v.pos, a - hw, a + hw, SALUTE_R, v.last_tell_duration, 0.0, "sky", "ice")
			b._log_tell("spotlight_salute", 0.6, {"tg": "sector", "from": v.pos, "a0": a - hw, "a1": a + hw, "r": SALUTE_R})
			v.stage.play_sfx("valet_spotlight_tell", v.pos),
		"on_commit_start": func(_bb: LxBossBase, _tgt: Vector2) -> void:
			fire_fan(6 if v.phase >= 2 else 4, _salute_spread(), 128.0, "ice", "valet_salute")
			v.stage.shake(0.10)
			v.stage.play_sfx("clockwork_chime", v.pos),
	})
	v.register_attack("return_service", {
		"weight": 0.05, "tell": 0.62, "commit": 0.30, "recover": 1.0, "cooldown": 2.2,
		"on_tell_start": func(_bb: LxBossBase, tgt: Vector2) -> void:
			b._lock_aim(tgt)
			b.polish = 0
			var a: float = b._aim_dir.angle()
			v.ground.warn_sector(v.pos, a - 0.52, a + 0.52, SALUTE_R + 8.0, v.last_tell_duration, 0.0, "coral", "cream")
			b._log_tell("return_service", 0.62, {"tg": "sector", "from": v.pos, "a0": a - 0.52, "a1": a + 0.52, "r": SALUTE_R + 8.0})
			b.stats["returns"] = int(b.stats.get("returns", 0)) + 1
			v.stage.play_sfx("valet_candle_tell", v.pos),
		"on_commit_start": func(_bb: LxBossBase, _tgt: Vector2) -> void:
			fire_fan(7, 0.96, 136.0, "apricot", "valet_return")
			v.stage.shake(0.12)
			v.stage.play_sfx("shield_clang", v.pos),
	})
	v.register_attack("hour_strike", {
		"weight": 2.2, "tell": STRIKE_TELL, "commit": 0.40, "recover": 1.3, "cooldown": 0.6, "phases": [3],
		"min_range": STRIKE_MIN_WICK,
		"on_tell_start": func(_bb: LxBossBase, tgt: Vector2) -> void:
			b._lock_aim(tgt)
			var dial: LxWsDial = b.dial.dial
			var o: Vector2 = v.pos
			var reach: float = (LxWsDial.OUTER_R + 16.0) - (o.distance_to(dial.pos) if dial != null else 0.0)
			strike_to = o + b._aim_dir * maxf(60.0, reach)
			if dial != null:
				dial.point_hand(b._aim_dir.angle(), true)
			v.ground.warn_lane(o, strike_to, STRIKE_HALF_W, v.last_tell_duration, 0.0, "coral", "gold")
			b._log_tell("hour_strike", STRIKE_TELL, {"tg": "lane", "from": o, "to": strike_to, "hw": STRIKE_HALF_W})
			b.stats["strikes"] = int(b.stats.get("strikes", 0)) + 1
			v.stage.play_sfx("d4j_valet_strike_tell", v.pos),
		"on_commit_start": func(_bb: LxBossBase, _tgt: Vector2) -> void:
			b._lunge_hit = false; slipped = false
			v.stage.shake(0.14)
			v.stage.play_sfx("d4j_valet_strike", v.pos),
		"on_commit": func(_bb: LxBossBase, _tgt: Vector2, dt: float, _el: float) -> void:
			if v.pos.distance_to(strike_to) > 2.0:
				v.move_boss((strike_to - v.pos).normalized() * minf(STRIKE_SPEED * dt, v.pos.distance_to(strike_to)), false)
			_body_hit("valet_strike"),
	})


func _salute_spread() -> float:
	return 0.90 if v.phase >= 2 else 0.80


func fire_fan(n: int, spread: float, spd: float, col: String, src: String) -> void:
	var b: LxClockworkValetBoss = _b()
	var life: float = (SALUTE_R - 6.0) / spd
	v.patterns.emit_fan(v.pos, b._aim_dir, n, spread, spd, {"color": col, "source": "%s#%d" % [src, b._serial], "max_age": life})


## His body in the lane: a hit if Wick is inside the drawn zone; a slip if Wick dashes through him.
func _body_hit(src: String) -> void:
	var b: LxClockworkValetBoss = _b()
	if b._lunge_hit or slipped or not v._has_player():
		return
	var w: LxWick = Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null
	var wp: Vector2 = v._get_wick_pos()
	var near: float = v.pos.distance_to(wp)
	var dashing: bool = w != null and (w.is_dashing() or (w.move_dash != null and w.move_dash.has_iframes()))
	if dashing and near <= v.body_radius + SLIP_R:
		slipped = true
		b.stats["slips"] = int(b.stats.get("slips", 0)) + 1
		return
	if near <= v.body_radius + 7.0 and b._in_zone(b._tell_info, wp):
		b._lunge_hit = true
		v.emit_boss_damage(b._aim_dir, 1.0, "%s#%d" % [src, b._serial], v.pos, true)


## Called when an attack's commit ends: a slip turns the recovery into a stumble (key open).
func on_recover_start(id: String) -> void:
	var b: LxClockworkValetBoss = _b()
	if (id == "tray_lunge" or id == "hour_strike") and slipped:
		slipped = false
		b.lures.begin(LxValetLures.L_STUMBLE)
	if id == "hour_strike" and b.dial.dial != null:
		b.dial.dial.point_hand(b.dial.dial.hand_a, false) # the hand sweeps on
