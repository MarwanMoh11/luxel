class_name LxAnimClock
extends RefCounted
## Sprite time for kinds whose one-shot anims (a tell, a commit, the Valet's lunge) must play from their first frame.
## The shared draw (luxel/enemies/brain.gd) picks frames by `anim_t`, which otherwise runs from spawn: a one-shot anim
## then only ever showed its last frame, so every wind-up and follow-through was a still. step() restarts `anim_t`
## each time the brain enters an attack or reaction state; gait() is the old, never-restarted clock, for anything that
## steers (hop speed, drift) or must stay continuous (sway), so gameplay is exactly as before.

const RESTART: Array[int] = [LxEnemyBrain.State.NOTICE, LxEnemyBrain.State.TELL, LxEnemyBrain.State.COMMIT,
	LxEnemyBrain.State.RECOVER, LxEnemyBrain.State.STAGGER]

var shift: float = 0.0
var _last: int = -1
var _last_anim: String = ""


## Call at the end of the kind's _step_brain. `anim` is an extra key (the active attack) that also restarts the clock
## when it changes inside the same state.
func step(b: LxEnemyBrain, anim: String = "") -> void:
	if b.state != _last or anim != _last_anim:
		if b.state in RESTART:
			shift += b.anim_t
			b.anim_t = 0.0
		_last = b.state
		_last_anim = anim


func gait(b: LxEnemyBrain) -> float:
	return b.anim_t + shift
