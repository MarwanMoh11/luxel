class_name LxChandeletDraw
extends RefCounted
## Drawing only for the Chandelet (D4E): which of its own animations the base draw shows, and where its three flames
## are this frame. Nothing here changes a state, a timer, a hitbox or a hit.
##
## Its own animations (tools/epic/creatures/chandelet.py) ride the base draw's `anim_override`:
##   wake    a NOTICE long enough to be the brood's landing (chandelier_brood.gd wakes it 0.9 s): it lies on its back
##           as a dead fitting, rolls over and stands
##   notice  any shorter NOTICE: it jerks up, its flames jump
##   crash   the first 0.21 s of RECOVER: flattened on the mark, wax splashed, the flames knocked down
##   flinch  the idle tic, every 2.6-4.2 s while it scuttles: a knee-flame gutters, it snatches that leg in
## Never over a Dawn-held pose (`lx_pose_hold`), and only ever removes an override it set itself.

const OWN: PackedStringArray = ["flinch", "notice", "wake", "crash"]
const WAKE_MIN: float = 0.45
const CRASH_S: float = 0.21
const FLINCH_S: float = 0.89
const TIC_GAP_MIN: float = 2.6
const TIC_GAP_MAX: float = 4.2

var _state: int = -1
var _state_t0: float = 0.0
var _notice_len: float = 0.0
var _tic_at: float = -1.0
var _tic_until: float = -1.0


## Pick the pose for this draw. `now` is the brain's continuous clock (LxAnimClock.gait).
func sync(b: LxEnemyBrain, now: float) -> void:
	if b.state != _state:
		_state = b.state
		_state_t0 = now
		if b.state == LxEnemyBrain.State.NOTICE:
			_notice_len = b.state_timer
	if b.has_meta(&"lx_pose_hold"):
		return
	var want: String = ""
	match b.state:
		LxEnemyBrain.State.NOTICE:
			want = "wake" if _notice_len >= WAKE_MIN else "notice"
		LxEnemyBrain.State.RECOVER:
			if now - _state_t0 < CRASH_S:
				want = "crash"
		LxEnemyBrain.State.ROUTINE, LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN, LxEnemyBrain.State.RETURN:
			if _tic_at < 0.0:
				_tic_at = now + _gap(b, now)
			if now >= _tic_at and now >= _tic_until:
				_tic_until = now + FLINCH_S
				_tic_at = _tic_until + _gap(b, now)
			if now < _tic_until:
				want = "flinch"
		_:
			_tic_until = -1.0
	var cur: String = str(b.get_meta(&"anim_override")) if b.has_meta(&"anim_override") else ""
	if want != "":
		if cur == "" or cur in OWN:
			b.set_meta(&"anim_override", want)
	elif cur in OWN:
		b.remove_meta(&"anim_override")


func _gap(b: LxEnemyBrain, now: float) -> float:
	var h: float = fposmod(sin(now * 12.9898 + float(b.get_instance_id() % 1009)) * 43758.5453, 1.0)
	return lerpf(TIC_GAP_MIN, TIC_GAP_MAX, h)


## The flames as drawn in the frame last drawn: Vector3(x, y, size) from the foe's position (its visual offset
## included). size: < 0.45 an ember, 1 lit, >= 1.7 flared; snuffed wicks are left out. For the Chandelier's blackout
## overlay (chandelier_brood.gd), so the flames it draws above the veil sit exactly on the sprite's.
static func flame_points(b: LxEnemyBrain) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var sh: LxSpriteSheet = b._sprite_sheet
	if sh == null or sh.animations.is_empty():
		return out
	var anim: String = str(b.get_meta(&"lx_pose_anim", "routine"))
	var t: float = float(b.get_meta(&"lx_pose_hold")) if b.has_meta(&"lx_pose_hold") else float(b.get_meta(&"lx_pose_t", 0.0))
	var a: Dictionary = sh.animations.get(sh._resolve_anim_key(anim), {}) as Dictionary
	var fwd: Vector2 = Vector2.from_angle(b.facing)
	var dk: String = "side"
	var flip: bool = false
	if absf(fwd.y) > absf(fwd.x) * 1.15:
		dk = "front" if fwd.y >= 0.0 else "back"
	else:
		flip = fwd.x < 0.0
	var dd: Dictionary = (a.get("dirs", {}) as Dictionary).get(dk, {}) as Dictionary
	var fl: Array = dd.get("flames", []) as Array
	if fl.is_empty():
		return out
	var idx: int = LxSpriteSheet._pick_frame(fl.size(), dd.get("ms", []) as Array, t, bool(a.get("loop", true)))
	var anc: Array = a.get("anchor", [24, 42]) as Array
	var off: Vector2 = (b.call("_visual_offset") as Vector2).round()
	for f: Variant in fl[idx] as Array:
		var q: Array = f as Array
		if float(q[2]) <= 0.05:
			continue
		var x: float = float(q[0]) - float(anc[0])
		if flip:
			x = -x - 1.0
		out.append(Vector3(x + off.x, float(q[1]) - float(anc[1]) + off.y, float(q[2])))
	return out
