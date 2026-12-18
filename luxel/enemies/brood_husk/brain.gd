class_name LxBroodHuskBrain
extends LxBroodBrain
## brood_husk, "the Bell-Husk": a hunched tar thing that wears one of the Keeper's cracked handbells as a shell,
## carried mouth-forward like a shield, its long tar tongue hanging inside as a clapper. Slow to turn. Its front is the
## bell: jabs and hooks glance off it with a dull clank (a little chip, as every guard). Two answers, wordless:
##   - the heavy blow (right click) cracks the bell aside: it reels 1.5 s, open, and takes the blow in full;
##   - get behind it (it turns slowly; a dash past it does it): its back is bare tar.
## Its attack, the Bell Drop: 0.62 s lifting the bell high overhead (a ring of danger in front of it, its tongue
## swinging), then it slams it down (22 px ring, 1 heart) and the bell sticks in the floor for 1.0 s: its back and
## sides are open. Its idle tic: it rings itself, softly, with its tongue.

const DROP_AHEAD: float = 16.0
const DROP_R: float = 22.0
const GUARD_HALF: float = 1.25   ## rad: blows from within this of its facing meet the bell
const BREAK_SECS: float = 1.5
## The shell wears out (Marwan, 2026-12-18: "his shield should be breakable", "he is too OP"): lashes on its front used
## to clank off for good, so only the yank opened it. Each blocked lash adds wear (the lash finisher 2); at WEAR_MAX the
## bell cracks aside exactly as a heavy blow cracks it. Wear fades if Wick leaves it alone for WEAR_FADE s.
const WEAR_MAX: int = 3
const WEAR_FADE: float = 3.0

var guard_broken_t: float = 0.0
var wear: int = 0
var _wear_t: float = 0.0


func _init() -> void:
	kind = "brood_husk"
	island_id = 1
	max_hp = 2.4
	hp = max_hp
	body_radius = 6.5
	routine_speed = 30.0
	leash_radius = 120.0
	notice_radius = 104.0
	tell_time = 0.62
	recover_time = 1.0
	give_up_time = 2.0
	shard_drop = 2
	attack_damage = 1.0
	post_distance = 16.0
	attack_range = 34.0


func _turn_rate() -> float: return 2.4
func _pick_attack(dist: float) -> String: return "drop" if dist <= attack_range else ""
func _lock_at(_a: String) -> float: return 0.30


func _drop_centre() -> Vector2:
	return pos + atk_dir * DROP_AHEAD


func _begin_commit() -> void:
	_emit_sfx("brood_husk_swing")


func _commit_step(_dt: float) -> bool:
	if atk_t >= 0.1:
		_try_hit(_drop_centre(), DROP_R, atk_dir)
		_emit_sfx("brood_husk_slam")
		if Lx.events != null:
			Lx.events.shake_requested.emit(0.05)
		return true
	return false


func _step_brain(dt: float) -> void:
	guard_broken_t = maxf(0.0, guard_broken_t - dt)
	if wear > 0:
		_wear_t += dt
		if _wear_t >= WEAR_FADE:
			wear = 0
	super._step_brain(dt)


func is_guarding() -> bool:
	return guard_broken_t <= 0.0 and state != State.STAGGER and state != State.DEAD


## Does a blow from `origin` meet the bell? (In its recovery the bell is planted in front: still its front.)
func _from_front(origin: Vector2) -> bool:
	var rel: Vector2 = origin - pos
	if rel.length() < 0.5:
		return true
	return absf(angle_difference(facing, rel.angle())) <= GUARD_HALF


func take_hit(hit: LxHit) -> int:
	if state == State.DEAD or hit == null:
		return HitResult.GLANCED
	var front: bool = _from_front(hit.origin)
	var heavy: bool = hit.source == LxFistsHit.SRC_HEAVY
	if is_guarding() and front and not heavy:
		wear += 2 if int(hit.get_meta(&"lx_fist_move", -1)) == LxFists.Move.LASH_C else 1
		_wear_t = 0.0
		if wear >= WEAR_MAX: # worn through: it cracks as the heavy blow cracks it, and this blow lands
			heavy = true
	if is_guarding() and front and not heavy:
		stats["blocked"] = int(stats["blocked"]) + 1
		flash_t = 0.0
		clank_t = 0.15
		_emit_sfx("brood_husk_clank")
		_dent_guard(hit)
		_emit_enemy_hit(hit, HitResult.BLOCKED)
		if state == State.ROUTINE or state == State.RETURN:
			state = State.NOTICE
			state_timer = NOTICE_TIME * 0.5
		return HitResult.BLOCKED
	if is_guarding() and heavy:
		guard_broken_t = BREAK_SECS
		wear = 0
		_release_token()
		_emit_sfx("brood_husk_crack")
		var res: int = super.take_hit(hit)
		if state != State.DEAD:
			state = State.STAGGER
			state_timer = BREAK_SECS
			return HitResult.OPENED
		return res
	return super.take_hit(hit)


## The base guard helper filters for the original kit. Keep the fist source on the event
## and use the same HP floor, dent marks and recovery bonus as the other guards.
func _dent_guard(hit: LxHit) -> void:
	if hit.source != LxFistsHit.SRC_FIST or not LxGuardChip.enabled or LxGuardChip.allowed(self, hit):
		return
	var guard := LxGuardChip._node(self, true)
	if guard != null:
		var chip := minf(hit.damage * LxGuardChip.SHARE, maxf(0.0, hp - LxGuardChip.floor_for(self)))
		hp -= chip
		guard.chips += 1
		guard.chip_total += chip
		guard._dent(hit, self)


func pip_open() -> bool:
	return not is_guarding() or state == State.RECOVER


func _anim_for_state() -> String:
	if state == State.STAGGER and guard_broken_t > 0.0 and _sprite_sheet != null and _sprite_sheet.animations.has("guard_break"):
		return "guard_break"
	return super._anim_for_state()


func _visual_offset() -> Vector2:
	if clank_t > 0.0:
		return -Vector2.from_angle(facing).round()
	return Vector2.ZERO


func _draw_tell(_off: Vector2) -> void:
	var c: Vector2 = (_drop_centre() - position).round()
	if state == State.TELL:
		LxTellFx.zone_ring(self, c, DROP_R, PAL["coral"] as Color, LxTellFx.tell_alpha(self), LxTellFx.tell_prog(self), aim_locked)
	elif state == State.COMMIT:
		LxTellFx.zone_ring(self, c, DROP_R, PAL["coral"] as Color, 1.0, 1.0, true)
	else:
		LxTellFx.strike_ring(self, c, DROP_R, LxTellFx.strike_alpha(self, last_recover_duration, 0.18))
