class_name LxWickShotPose
extends RefCounted
## Wick's firing pose, timed from each shot (2026-12-18, Marwan: "Wick feels lifeless when he's firing").
## The `shoot` and `throw` rows don't loop, and wick_fx passed them the game's running clock, so they always showed
## their LAST frame (the shoot row's last frame is almost his idle pose): the flash and the recoil squash never played.
## Now each shot restarts the row: frame 0 the lantern thrust out in its burst, frame 1 the kick back, frame 2 settle.
## A held stream (one shot every ~0.18 s) pumps through the three frames. Walking, only the burst shows, then the legs
## carry on, so he never slides along in a standing pose. Each shot also squashes him along the blow for a moment.

const META: StringName = &"lx_shot_pose"
const MOVING_POSE_S: float = 0.075 # walking: the burst frame, then back to the walk
const KICK_S: float = 0.09


## [anim name, time into that anim, draw scale] for this frame.
static func pick(wick: LxWick, anim_name: String, clock_t: float, flash_red: bool) -> Array:
	var st: Dictionary = wick.get_meta(META, {"shot": -9.0, "throw": -9.0, "s_left": 0.0, "t_left": 0.0}) as Dictionary
	if wick.shoot_anim_t > float(st["s_left"]) + 0.001: # a new shot (the timer was topped up)
		st["shot"] = clock_t
	if wick.throw_anim_t > float(st["t_left"]) + 0.001:
		st["throw"] = clock_t
	st["s_left"] = wick.shoot_anim_t; st["t_left"] = wick.throw_anim_t
	wick.set_meta(META, st)
	var since_shot: float = maxf(0.0, clock_t - float(st["shot"]))
	var kick: Vector2 = Vector2.ONE
	if since_shot < KICK_S:
		var u: float = 1.0 - since_shot / KICK_S
		kick = Vector2.ONE.lerp(Vector2(1.10, 0.90), u * u * (0.5 if flash_red else 1.0))
	match anim_name:
		"shoot":
			if wick.velocity.length() > 10.0 and since_shot >= MOVING_POSE_S:
				return ["walk", clock_t, kick]
			return ["shoot", since_shot, kick]
		"throw":
			return ["throw", maxf(0.0, clock_t - float(st["throw"])), Vector2.ONE]
	return [anim_name, clock_t, kick if anim_name == "walk" else Vector2.ONE]
