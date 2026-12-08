class_name LxKeepRead2
extends RefCounted
## D11 KEEPREAD2 (2026-12-08, docs/fullgame/compete/work/D11_KEEPREAD2.md). Every blind read of trailer v19 (shot on
## the Refine look) said "the Keeper's dark navy body blends into the floor": Refine's readable floor lifts every pixel
## over a walkable tile, his body included (the night shader is screen space and can't tell him from the floor), so his
## navy art came out at the plum floor's value and only his eye and the warning rings read. Marwan's rule stands: a dark
## yard, readable him. Two reads, visual only (no timer, hitbox, AI or number is touched):
##  - SINK (a value split): his body frame is redrawn above the night (LxFoeRead's layer-7 pass, under every rim and his
##    eye) capped near the void (foe_read.gdshader, modulate b = 1): the darkest thing in the room, his art's own
##    lighter parts a step up so the bell and coat keep their form; never brightened, never under a light that already
##    shows him (fades with the light on his body), never through Wick standing behind him (the see-through).
##  - POOL: his eye's light falls on the floor in front of his feet (a small pool in the darkness, his eye's own tint:
##    ice, coral in phase 2), so the sunk body stands against his own light even in the post yard's near-black. Not
##    during the steal (the dark takes every light), never in the air, never asleep.
## Refine only (Bell Isle's night look); OFF by default (blind agy read 2026-12-08 picked the old look 9/9: the sink flattens his cloak); `-- keepread2=1` turns it on for A/B.

const KEEPERS: Array[String] = ["curfew_keeper"]
const SINK_K: float = 0.92 ## how far his body goes to the cap (0 = untouched)
const SINK_ASLEEP: float = 0.55 ## asleep or walking home: a shadow, less (he is not the fight yet)
const SINK_LIT_FADE: float = 0.20 ## share of it that goes where a light already shows his body (the shader keeps half his lit art there)
const SINK_OCCL_LO: float = 0.62 ## his see-through (occl_a 0.55 while Wick stands behind him): no sink under this ...
const POOL_R: float = 58.0 ## px: the pool his eye and bell mouth cast on the floor round him, a little to the front
const POOL_I: float = 1.0 ## its strength (his moments' look dims every non-lantern light to ~half: 0.85 x lamp 0.60)
const POOL_FWD: float = 14.0 ## px in front of his feet, toward where he faces
const POOL_UP: float = 18.0 ## px above his feet (his chest): the light spills on the floor all round his outline
const POOL_RANK: float = -2900.0 ## after his eye's own light, before everything else (the light list keeps 24)
const TINT_P1: Vector3 = Vector3(0.86, 0.96, 1.10) ## his ice eye (LxLightRefine.TINT_KEEPER_EYE)
const TINT_P2: Vector3 = Vector3(1.10, 0.80, 0.74) ## phase 2: his coral eye

static var on: bool = OS.get_cmdline_user_args().has("keepread2=1")  # off by default: blind read preferred the old look 9/9 (2026-12-08)
static var sunk: Dictionary = {} ## keeper instance id -> sink k drawn this frame (tests read it)
static var test_k: float = -1.0 ## captures: >= 0 forces the sink (the measuring mask shot)


static func active() -> bool:
	return on and LxLightRefine.on


static func is_keeper(e: LxEnemyBrain) -> bool:
	return KEEPERS.has(e.kind)


static func awake(e: LxEnemyBrain) -> bool:
	return e.state != LxEnemyBrain.State.ROUTINE and e.state != LxEnemyBrain.State.RETURN


## How far his body sinks this frame (`lit` 0..1: the light already on his body). 0 = none.
static func sink_k(e: LxEnemyBrain, lit: float) -> float:
	if not active() or e.state == LxEnemyBrain.State.DEAD:
		return 0.0
	if test_k >= 0.0:
		return test_k
	var k: float = SINK_K if awake(e) else SINK_ASLEEP
	k *= 1.0 - SINK_LIT_FADE * clampf(lit, 0.0, 1.0)
	k *= smoothstep(SINK_OCCL_LO, 1.0, clampf(float(e.get_meta(&"occl_a", 1.0)), 0.0, 1.0))
	var tint: Variant = e.get("_sprite_tint")
	if tint is Color:
		k *= clampf((tint as Color).a, 0.0, 1.0) * clampf(e.modulate.a * e.self_modulate.a, 0.0, 1.0)
	return k


## Appends each awake Keeper's floor pool to the night's light candidates (LxFoeLights, after his eye's own light).
static func add_pools(region: LxRegionLoader, candidates: Array[Dictionary]) -> void:
	if not active() or region == null:
		return
	for e: LxEnemyBrain in region.get_enemies():
		if e == null or not is_instance_valid(e) or not is_keeper(e) or not e.is_alive() or not e.is_visible_in_tree() \
				or not awake(e) or str(e.get_meta(&"lx_hunt", "")) == "steal":
			continue
		var mv: Variant = e.get("moves")
		if mv is RefCounted and (mv as RefCounted).has_method("air_h") and float((mv as RefCounted).call("air_h")) > 2.0:
			continue
		var f: Vector2 = Vector2.from_angle(float(e.get("facing")))
		var p: Vector2 = e.global_position + Vector2(f.x * POOL_FWD, -POOL_UP + f.y * POOL_FWD * 0.5)
		var ph2: bool = int(e.get("phase")) >= 2
		candidates.append({"d": POOL_RANK, "v": Vector4(p.x, p.y, POOL_R, POOL_I), "c": TINT_P2 if ph2 else TINT_P1})
