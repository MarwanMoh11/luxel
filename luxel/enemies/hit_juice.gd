class_name LxHitJuice
extends RefCounted
## FINALE2 PERF: the world stop and camera kick of a landed blow on an open foe, once per stream instead of once per
## blow, for the fused super lantern only. Its spread lands five bolts a volley plus splash, comets and the fire trail
## (~30 blows a second on an opened Keeper), and each OPENED blow asked LxAmbientLife for a 32 ms stop and a 2.8 px kick:
## the world froze in 2-frame stutters about every 6 frames (game speed 0.83) and the camera shook without rest, which
## Marwan felt as "a major slowdown when bullets hit the Keeper". The same rule as Wick's own bolt stream
## (LxWickCombat.bolt_stop): the first blow after a gap stops and kicks; the blows of a running stream keep their sparks.
## Ordinary hits (no `lx_super_lantern` meta: everything with the finale switch off) are never touched.

const GAP_S: float = 0.40 ## a blow this long after the last one is a new stream (BOLT_HS_GAP)

static var _last_frame: int = -1000000


## True when this blow is part of a running super-lantern stream: skip its stop and kick (keep its sparks).
static func stream(hit: Object) -> bool:
	if hit == null or not hit.has_meta(&"lx_super_lantern"):
		return false
	var f: int = Engine.get_physics_frames()
	var gap: float = float(f - _last_frame) / float(maxi(1, Engine.physics_ticks_per_second))
	_last_frame = f
	return gap >= 0.0 and gap < GAP_S
