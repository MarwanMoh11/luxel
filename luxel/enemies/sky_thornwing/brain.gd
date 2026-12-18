class_name LxSkyThornwingBrain
extends LxBroodBrain
## sky_thornwing, "the Thornwing" (FINALE2, session SKY2; notes docs/fullgame/opengame/notes/FINALE2_SKY.md): a moth-bat
## of the Keeper's dark that his bell calls into the sky fight. Long thorned wings, a wine bulb of a body, one stolen
## gold eye. Its own routine: it hangs at a high post, flapping, and shakes its thorns (its tic). It never chases.
## Its attack, the Dive: 0.62 s rising with its wings drawn back and its eye flaring, a straight lane drawn the whole way
## it will go (it locks 0.24 s before), then it folds and dives down the lane (~150 px) and tumbles out of it open for
## 1.1 s: that is the window. Bank out of the lane, then burn it while it tumbles. One attacker at a time (the room's
## director token, shared with the Keeper); tell / commit / recover.

const DIVE_LEN: float = 150.0
const DIVE_SECS: float = 0.30
const LANE_HALF: float = 9.0
const RISE: float = 5.0


func _init() -> void:
	kind = "sky_thornwing"
	island_id = 1
	max_hp = 7.0
	hp = max_hp
	body_radius = 6.0
	routine_speed = 58.0
	leash_radius = 260.0
	notice_radius = 240.0
	tell_time = 0.62
	recover_time = 1.1
	give_up_time = 3.0
	shard_drop = 0
	attack_damage = 1.0
	post_distance = 20.0
	attack_range = 165.0


func is_flying() -> bool:
	return true


func _turn_rate() -> float: return 7.0


func _pick_attack(dist: float) -> String:
	# Only from where Wick can see it: the body (drawn above its point) as well as the lane.
	if Lx.camera != null and is_instance_valid(Lx.camera) and not Lx.camera.is_on_screen(pos + Vector2(0.0, -18.0)):
		return ""
	return "dive" if dist <= attack_range and dist >= 28.0 else ""


func _lock_at(_a: String) -> float: return 0.24


func _begin_commit() -> void:
	atk_to = _lane_end(pos, atk_dir, DIVE_LEN)
	_emit_sfx("sky_thornwing_dive")


func _commit_step(_dt: float) -> bool:
	var u: float = clampf(atk_t / DIVE_SECS, 0.0, 1.0)
	var want: Vector2 = atk_from.lerp(atk_to, u * u * (3.0 - 2.0 * u))
	_move_step(want - pos, true)
	_try_hit(pos, LANE_HALF, atk_dir)
	if u >= 1.0:
		_emit_sfx("sky_thornwing_skid")
		return true
	return false


## Its lane goes where it will dive: the open sky (the leash), never the room's hidden walls.
func _lane_end(from_p: Vector2, d: Vector2, ln: float) -> Vector2:
	var last := from_p
	for i: int in range(1, ceili(ln / 3.0) + 1):
		var point := from_p + d * minf(ln, i * 3.0)
		if point.distance_to(home) > leash_radius - 0.5:
			break
		last = point
	return last


func _move_step(step_vec: Vector2, _flying: bool = false) -> void:
	pos += step_vec # it flies: no floor, no walls in the sky
	_clamp_to_leash()


func _visual_offset() -> Vector2:
	if state == State.TELL:
		return Vector2(0.0, -roundf(RISE * LxTellFx.tell_prog(self)))
	if state == State.ROUTINE or state == State.POSITION or state == State.WAIT_TOKEN:
		return Vector2(0.0, roundf(sin(anim_t * 3.1) * 2.0))
	return Vector2.ZERO


func pip_open() -> bool:
	return state == State.RECOVER or state == State.STAGGER


func _draw_tell(_off: Vector2) -> void:
	_draw_lane(LANE_HALF, DIVE_LEN)
