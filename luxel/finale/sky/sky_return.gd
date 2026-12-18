extends LxCurfewKeeperBrain
## The same rush chains, slams and airborne commits as in the hunt. Here even
## shots from behind go down his throat. No posture break or second steal.
var staged := true


func _step_brain(dt: float) -> void:
	if not staged:
		super._step_brain(dt)
		# FINALE3: his recovery hands the turn on, so a brood may strike while he is open (one attacker at a time)
		if state == State.RECOVER and director != null and director.token_holder == self:
			_release_token()


var _drawing: bool = false


## FINALE3 (screenshot 4: "I dont like how you can see through him"): the hunt drawing fades him to 55 % while Wick
## stands behind him. In the finale he stays solid: while he draws, Wick is "in front" for that test only; the overlay
## marks Wick behind him with corner brackets instead (sky_keeper_cover.gd).
func _draw() -> void:
	_drawing = not OS.get_cmdline_user_args().has("cover=0")
	super._draw()
	_drawing = false


func _get_real_wick_pos() -> Vector2:
	if _drawing:
		return pos + Vector2(0.0, 400.0)
	return super._get_real_wick_pos()


## FINALE3: while one of his brood has its turn (sky_brood_call.gd share_turns) he holds off: one attacker at a time.
func _claim_token(ignore_gap: bool = false) -> bool:
	if bool(get_meta(&"fin_yield", false)):
		return false
	return super._claim_token(ignore_gap)


func _can_claim_token(ignore_gap: bool = false) -> bool:
	if bool(get_meta(&"fin_yield", false)):
		return false
	return super._can_claim_token(ignore_gap)


func take_hit(hit: LxHit) -> int:
	if hit == null or staged:
		return HitResult.GLANCED
	clank_t = 0.10
	if hit.source in ["bolt", "prism_bolt"]:
		lamps = mini(LAMPS_MAX, lamps + 1)
		_lamp_t = 0.0
		stats["blocked_bolts"] = int(stats["blocked_bolts"]) + 1
		moves.call("spawn_mote", self, hit.origin)
	else:
		emit_sfx("keeper_ward")
	_emit_enemy_hit(hit, HitResult.BLOCKED)
	return HitResult.BLOCKED


func freeze() -> void:
	staged = true
	moves.call("abort", self)
	_release_token()
	state = State.POSITION
	mode = ""
	set_meta(&"stage_anim", "guard")
