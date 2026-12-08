extends RefCounted
## D4J: the vault's reward on her chains. After the right verdict (`chandelier_chain_cut`: r10a's shackle pins pulled,
## the chain whipped up the stairwell) the chain on the pillar with `verdict_cut` hangs connected but damaged (Marwan,
## 2026-12-05: "the chandelier should have all ropes connected starting off, looks better that way"; his pick: "That
## chain starts cracked"): its links start one bolt cracked (chandelier_ordeal.gd VAULT_CRACK), its shackle at the pillar
## end is split (draw_chain.draw_vault_mark), and that shackle glints once, the first time it is on screen (this file).
## Drawing only, apart from the starting cracks.

const BS := LxBossBase.BossState
const GLINT_S: float = 0.6

var glint_t: float = -1.0 ## seconds into the shackle's one glint; < 0 before she is first seen
var glints: int = 0 ## QA: how many glints started this fight (1 at most)
var _seen: bool = false


func reset() -> void:
	glint_t = -1.0; glints = 0; _seen = false


static func vault_chain(b: LxChandelierBoss) -> Dictionary:
	for c: Dictionary in b.chains:
		if bool(c.get("vault", false)) and not bool(c["cut"]): return c
	return {}


func tick(b: LxChandelierBoss, dt: float) -> void:
	if glint_t >= 0.0 and glint_t < GLINT_S: glint_t += dt
	var c: Dictionary = vault_chain(b)
	if c.is_empty(): return
	if not _seen and b.boss_state != BS.DEATH and not b.grounded and _on_screen(shackle(b, c)):
		_seen = true
		glint_t = 0.0
		glints += 1


## 0..1..0 over the glint, 0 outside it.
func glint_k() -> float:
	if glint_t < 0.0 or glint_t >= GLINT_S: return 0.0
	return sin(PI * glint_t / GLINT_S)


## The split shackle, at the pillar end of the vault's chain (draw_chain.draw_vault_mark draws it there).
static func shackle(b: LxChandelierBoss, c: Dictionary) -> Vector2:
	return preload("res://luxel/bosses/chandelier/chandelier_ordeal.gd").chain_point(b, c, 0.93)


## The glint plays the first time the shackle is well on screen (not on the view's edge), so it is seen.
static func _on_screen(p: Vector2) -> bool:
	if Lx.camera == null or not is_instance_valid(Lx.camera): return false
	return Lx.camera.is_on_screen(p, -16.0)
