extends RefCounted
## D7 KEEPER (Marwan, 2026-12-06, after blind round 5: "Small lean during his wind-ups"; DEMO_STANDARDS verdict row):
## the one exception to the camera always on Wick. While a Curfew Keeper winds up an attack (his tell) the camera may
## lean toward him, only as far as it takes to bring his body into frame, never more than LEAN_MAX px; once the tell is
## over it eases back onto Wick. No other foe, no other state, no other room rule. LxCameraRig.follow() asks target()
## every frame and eases its offset toward it (IN_RATE toward a lean, OUT_RATE back). Camera only: no gameplay reads it.

const LEAN_MAX: float = 40.0
const IN_RATE: float = 6.0 ## 1/s: the ease toward a lean (~0.4 s to settle)
const OUT_RATE: float = 4.0 ## 1/s: the ease back onto Wick
const NEAR: float = 340.0 ## a Keeper further than this from Wick never pulls the camera
## His drawn body about his feet (the standing frames; the flat run is taller than wide the other way, but it is a
## commit): this box, MARGIN inside the frame edge, is what the lean brings into view.
const BODY: Rect2 = Rect2(-18.0, -46.0, 36.0, 50.0)
const MARGIN: float = 10.0


## The lean (world px, from the camera's Wick-follow centre `center`) for Wick at `wick`. ZERO when no Keeper is
## winding up near him, or when he is already in frame.
static func target(wick: Vector2, center: Vector2) -> Vector2:
	var k: LxCurfewKeeperBrain = _winding_keeper(wick)
	if k == null:
		return Vector2.ZERO
	var half: Vector2 = LxView.half() - Vector2(MARGIN, MARGIN)
	var box: Rect2 = Rect2(k.pos + BODY.position, BODY.size)
	var need: Vector2 = Vector2.ZERO
	if box.position.x < center.x - half.x: need.x = box.position.x - (center.x - half.x)
	elif box.end.x > center.x + half.x: need.x = box.end.x - (center.x + half.x)
	if box.position.y < center.y - half.y: need.y = box.position.y - (center.y - half.y)
	elif box.end.y > center.y + half.y: need.y = box.end.y - (center.y + half.y)
	return need.limit_length(LEAN_MAX)


## The Keeper in his tell nearest Wick, in this room; null when none (asleep, walking, striking, recovering, dead,
## taking the light, or far off).
static func _winding_keeper(wick: Vector2) -> LxCurfewKeeperBrain:
	var w: Node = Lx.world
	if w == null or not is_instance_valid(w) or not w.has_method("get_enemies"):
		return null
	var best: LxCurfewKeeperBrain = null
	var best_d: float = NEAR
	for e: LxEnemyBrain in (w.call("get_enemies") as Array[LxEnemyBrain]):
		if not (e is LxCurfewKeeperBrain) or not is_instance_valid(e):
			continue
		var k: LxCurfewKeeperBrain = e as LxCurfewKeeperBrain
		if k.state != LxEnemyBrain.State.TELL or k.killed_wick or not k.is_alive():
			continue
		var d: float = k.pos.distance_to(wick)
		if d < best_d:
			best_d = d
			best = k
	return best
