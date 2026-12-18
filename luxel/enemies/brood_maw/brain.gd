class_name LxBroodMawBrain
extends LxBroodBrain
## brood_maw, "the Larder Maw": the biggest of the brood and the Hollow's last test. A hunched tar glutton whose swollen
## belly is a jar of the lights the Keeper stole, beating faintly through its skin; a wide jaw of bell-bronze teeth.
## Too heavy to flinch: jabs and hooks land but never stagger it; the heavy blow does (outside its attacks).
## Two attacks, each with its own tell, one at a time:
##   - the Lunge Bite: 0.56 s rearing back, jaw wide, the belly's lights flaring (a lane drawn the way it will come),
##     then it throws itself ~64 px down the lane and its jaw bites into the floor: stuck 1.3 s (open to
##     a full combo). Step out of the lane;
##   - the Belly Slam, when Wick is close: 0.72 s rising up on its haunches (a ring round it), then it flops down: a
##     36 px ring, 1 heart. Step out of the ring, then punish its 0.9 s recovery.
## Its tic: it pats its belly and the lights inside stir.

const BITE_LEN: float = 64.0
const BITE_SECS: float = 0.28
const BITE_HALF: float = 11.0
const JAW: float = 6.0
const SLAM_R: float = 36.0
const SLAM_NEAR: float = 34.0


func _init() -> void:
	kind = "brood_maw"
	island_id = 1
	max_hp = 6.5
	hp = max_hp
	body_radius = 10.0
	routine_speed = 28.0
	leash_radius = 150.0
	notice_radius = 120.0
	tell_time = 0.56
	recover_time = 1.3
	give_up_time = 2.4
	shard_drop = 4
	attack_damage = 1.0
	post_distance = 24.0
	attack_range = 84.0


func _turn_rate() -> float: return 4.0


func _pick_attack(dist: float) -> String:
	if dist <= SLAM_NEAR:
		return "slam"
	return "bite" if dist <= attack_range else ""


func _tell_len(a: String) -> float: return 0.72 if a == "slam" else 0.56
func _lock_at(a: String) -> float: return 0.0 if a == "slam" else 0.26
func _recover_len(a: String) -> float: return 0.9 if a == "slam" else 1.3


func _begin_commit() -> void:
	if atk == "bite":
		atk_to = _lane_end(pos, atk_dir, BITE_LEN)
		_emit_sfx("brood_maw_lunge")


func _commit_step(_dt: float) -> bool:
	if atk == "slam":
		if atk_t >= 0.14:
			_try_hit(pos + Vector2(0.0, -2.0), SLAM_R, _get_wick_pos() - pos)
			_emit_sfx("brood_maw_slam")
			if Lx.events != null:
				Lx.events.shake_requested.emit(0.09)
			return true
		return false
	var u: float = clampf(atk_t / BITE_SECS, 0.0, 1.0)
	_move_step(atk_from.lerp(atk_to, u) - pos, false)
	_try_hit(pos + atk_dir * JAW, BITE_HALF, atk_dir)
	if u >= 1.0:
		_emit_sfx("brood_maw_bite")
		if Lx.events != null:
			Lx.events.shake_requested.emit(0.05)
		return true
	return false


func take_hit(hit: LxHit) -> int:
	if state == State.DEAD or hit == null:
		return HitResult.GLANCED
	var keep: bool = hit.stagger
	var heavy: bool = hit.source == LxFistsHit.SRC_HEAVY or hit.source == LxHit.SOURCE_DASH
	# The jaw sticking is already the long opening. A hook must not shorten it to a stagger.
	# FINALE3: a parry (CHAIN's `lx_chain_parry` heavy) staggers it even mid-attack: that is the parry's whole point.
	var parry: bool = hit.has_meta(&"lx_chain_parry") and state != State.STAGGER
	if (state in [State.TELL, State.COMMIT, State.RECOVER, State.STAGGER] or not heavy) and not parry:
		hit.stagger = false
	var res: int = super.take_hit(hit)
	hit.stagger = keep
	return res


func pip_open() -> bool:
	return state == State.RECOVER or state == State.STAGGER


func _visual_offset() -> Vector2:
	if state == State.TELL and atk == "slam":
		return Vector2(0.0, -roundf(LxTellFx.tell_prog(self) * 4.0))
	if state == State.COMMIT and atk == "bite":
		var u: float = clampf(atk_t / BITE_SECS, 0.0, 1.0)
		return Vector2(0.0, -roundf(sin(u * PI) * 4.0))
	return Vector2.ZERO


func _draw_tell(_off: Vector2) -> void:
	if atk == "slam":
		var c: Vector2 = Vector2(0.0, -2.0)
		if state == State.TELL:
			LxTellFx.zone_ring(self, c, SLAM_R, PAL["coral"] as Color, LxTellFx.tell_alpha(self), LxTellFx.tell_prog(self), aim_locked)
		elif state == State.COMMIT:
			LxTellFx.zone_ring(self, c, SLAM_R, PAL["coral"] as Color, 1.0, 1.0, true)
		else:
			LxTellFx.strike_ring(self, c, SLAM_R, LxTellFx.strike_alpha(self, last_recover_duration, 0.18))
		return
	_draw_lane(BITE_HALF, BITE_LEN, JAW)
