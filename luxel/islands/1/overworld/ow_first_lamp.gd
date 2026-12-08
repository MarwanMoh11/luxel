class_name LxFirstLamp
extends LxRoadLamp
## D7 ONBOARD3 (blind round 5, "First 10 minutes" #1; Marwan's call 2026-12-06: the first fight teaches one verb,
## shoot): the plaza's dark lamp, a safe target just east of the fallen lantern. Only a hit lights it (a bolt, mostly):
## the hand lantern walking past and E do nothing, so the first thing LMB does is light it. While it is dark the plaza
## frog waits (LxIsland1TutorialFlow.plaza_frog_waits). Spawned at load by LxIsland1TutorialFlow (no room JSON entry);
## its lit state is saved like any lamp's.


## The road lamp's base (its art's bottom profile about the foot: footings.py's `cols` for road_lamp).
const BASE: Array[Vector2i] = [Vector2i(-5, 0), Vector2i(-4, 1), Vector2i(-3, 1), Vector2i(-2, 1), Vector2i(-1, 1),
	Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 0)]


func _ready() -> void:
	super._ready()
	# D7 INTEGRATE: placed at run time, so the painted footing pass never saw it: it stands in its floor all the same
	if Lx.world is LxRegionLoader: LxGrounding.ground_runtime(Lx.world as LxRegionLoader, self, BASE)


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "ow_first_lamp"
	lit = Lx.state != null and bool(Lx.state.story_flags.get(LxIsland1TutorialFlow.FIRST_LAMP_FLAG, false))
	_uses_prop_anim = lit
	queue_redraw()


func interact(_actor: Node = null) -> bool:
	return false # a shot lights it, never E


func on_light(_light_radius: float, _source: String) -> void:
	pass # the lantern passing by never lights it: the lesson is the shot


func on_hit(hit: LxHit) -> bool:
	var was: bool = lit
	var ok: bool = super.on_hit(hit)
	if ok and not was and Lx.state != null:
		Lx.state.story_flags[LxIsland1TutorialFlow.FIRST_LAMP_FLAG] = true
		_emit_gust(56.0, 30.0, Vector2(0.0, -10.0))
	return ok


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	if Lx.state != null and bool(Lx.state.story_flags.get(LxIsland1TutorialFlow.FIRST_LAMP_FLAG, false)):
		lit = true
		_uses_prop_anim = true
