class_name LxBroodWispBrain
extends LxBroodBrain
## brood_wisp, "the Snufflet": the smallest of the Keeper's brood, a drop of his tar wearing a little candle-snuffer
## cone for a hat, one cold eye under its brim and a stolen spark glowing in its belly. It sniffs for light (its tic:
## it lifts the cone and sniffs the air), skitters round Wick at a distance, and attacks with a skip-lunge: a 0.42 s
## crouch (the cone snaps down over the eye, the spark flares; a lane is drawn the way it will come), then it skips
## ~54 px down the lane and lands splat. Flattened and open for 0.75 s: that is the punch window. Two jabs and a hook
## finish it; a hook during its crouch knocks it out of the attack. Light and fast, never chasing: it sidesteps to a fixed perch.

const LUNGE_LEN: float = 54.0
const LUNGE_SECS: float = 0.2
const LANE_HALF: float = 8.0
const HOP_H: float = 6.0


func _init() -> void:
	kind = "brood_wisp"
	island_id = 1
	max_hp = 1.1
	hp = max_hp
	body_radius = 4.5
	routine_speed = 44.0
	leash_radius = 112.0
	notice_radius = 104.0
	tell_time = 0.42
	recover_time = 0.75
	give_up_time = 1.6
	shard_drop = 1
	attack_damage = 1.0
	post_distance = 30.0
	attack_range = 66.0


func _pick_attack(dist: float) -> String:
	return "lunge" if dist <= attack_range else ""


func _lock_at(_a: String) -> float: return 0.22


func _begin_commit() -> void:
	atk_to = _lane_end(pos, atk_dir, LUNGE_LEN)
	_emit_sfx("brood_wisp_lunge")


func _commit_step(_dt: float) -> bool:
	var u: float = clampf(atk_t / LUNGE_SECS, 0.0, 1.0)
	var want: Vector2 = atk_from.lerp(atk_to, u)
	_move_step(want - pos, false)
	_try_hit(pos, LANE_HALF, atk_dir)
	if u >= 1.0:
		_emit_sfx("brood_wisp_land")
		return true
	return false


func _visual_offset() -> Vector2:
	if state == State.COMMIT:
		var u: float = clampf(atk_t / LUNGE_SECS, 0.0, 1.0)
		return Vector2(0.0, -roundf(sin(u * PI) * HOP_H))
	if state == State.TELL:
		return Vector2(0.0, 1.0)
	return Vector2.ZERO


func pip_open() -> bool:
	return state == State.RECOVER or state == State.STAGGER


func _draw_tell(_off: Vector2) -> void:
	_draw_lane(LANE_HALF, LUNGE_LEN)
