class_name LxSoftShadows
extends RefCounted
## Big screens D2, `-- softshadow=1` (LxFxHi): soft, smooth contact shadows at screen resolution. Drawn by
## LxContactShadows (z -1 in the region, under the y-sorted actors, graded by the night like the floor) in place of its
## game-pixel dither: one ellipse texture with a dense core and a long fall-off, stretched per actor, at the actor's
## DRAWN position (LxInterp.vis: between sim ticks and on the big canvas's sub-pixel grid, never snapped).
## Who gets one: grounded foes and walking bosses (as today), Wick (his own row shadow in wick_fx steps aside through
## claim_wick), Pip (faint, it flies), NPCs and floor movers (their GroundAO dither is hidden while this is on) and
## grounded scenery props (a faint extra soft AO over the painted footing). Flying foes, the hanging Chandelier and a
## leaping Keeper get none, as today.

const SKIP_KINDS: Array[String] = ["chandelier"]
const FOE_A: float = 0.62
const WICK_A: float = 0.56
const PIP_A: float = 0.20
const NPC_A: float = 0.55
const PROP_A: float = 0.20
const CULL: Vector2 = Vector2(260.0, 170.0) # half view + margin (cutscene zoom-outs stay covered)

## What the last draw did (fx_hi_check): counts by kind and the last foe / Wick centres in global coordinates.
static var last: Dictionary = {}
static var _wick_lift: float = 0.0


## Wick's row shadow (wick_fx.gd) asks this first: true = the soft one draws him this frame, skip the old one.
static func claim_wick(air_lift: float) -> bool:
	if not LxFxHi.shadows_on() or not LxContactShadows.live():
		return false
	_wick_lift = air_lift
	return true


static func draw(ci: Node2D, region: LxRegionLoader) -> void:
	var tex: Texture2D = LxFxHi.ellipse()
	var col := Color(LxPalette.PAL["void"] as Color, 1.0)
	var cam: Vector2 = Lx.camera.global_position if (Lx.camera != null and is_instance_valid(Lx.camera)) else Vector2.ZERO
	var counts: Dictionary = {"foe": 0, "wick": 0, "pip": 0, "npc": 0, "prop": 0}
	var foe_at: Array[Vector2] = []
	# Foes and walking bosses.
	for e: LxEnemyBrain in region.get_enemies():
		if e == null or not is_instance_valid(e) or not e.is_alive() or not e.is_visible_in_tree():
			continue
		if SKIP_KINDS.has(e.kind) or e.is_flying() or (e.has_method("is_airborne") and bool(e.call("is_airborne"))):
			continue
		var g: Vector2 = LxInterp.vis(e)
		if not _near(g, cam):
			continue
		var half: float = clampf(e.body_radius * 0.85, 4.0, 16.0) * 1.15
		LxFxHi.blot(ci, tex, ci.to_local(g) + Vector2(0.0, 1.0), Vector2(half, maxf(2.0, half * 0.30)), Color(col, FOE_A))
		counts["foe"] = int(counts["foe"]) + 1
		foe_at.append(g)
	# Wick (feet at his node; the old row shadow sat 1 px right, rows -1..2).
	var w: Node2D = Lx.player as Node2D
	if w != null and is_instance_valid(w) and w.is_visible_in_tree() and w.get_parent() != null:
		var sc: float = clampf(1.0 - _wick_lift * 0.09, 0.55, 1.0)
		var a: float = WICK_A * lerpf(1.0, 0.72, clampf(_wick_lift / 5.0, 0.0, 1.0))
		var wg: Vector2 = LxInterp.vis(w)
		LxFxHi.blot(ci, tex, ci.to_local(wg) + Vector2(1.0, 0.5), Vector2(6.5 * sc, 2.4 * sc), Color(col, a))
		counts["wick"] = 1
		last["wick_at"] = wg
	# Pip hovers about a body's height over the floor: a faint small shadow under it.
	var pip: Node2D = Lx.companion as Node2D
	if pip != null and is_instance_valid(pip) and pip.is_visible_in_tree() and pip.is_inside_tree():
		var pg: Vector2 = LxInterp.vis(pip)
		if _near(pg, cam):
			LxFxHi.blot(ci, tex, ci.to_local(pg) + Vector2(0.0, 9.0), Vector2(3.0, 1.2), Color(col, PIP_A))
			counts["pip"] = 1
	# NPCs and floor movers: their GroundAO dither steps aside.
	for it: LxInteractable in region.get_interactables():
		if it == null or not is_instance_valid(it):
			continue
		var ao: Node2D = it.get_node_or_null("GroundAO") as Node2D
		if ao == null:
			continue
		ao.visible = false
		if not it.is_visible_in_tree():
			continue
		var ig: Vector2 = LxInterp.vis(it)
		if not _near(ig, cam):
			continue
		var m: Vector2 = LxGrounding.MOVERS.get(it.kind, Vector2(6.0, 3.0)) as Vector2
		var sz: Variant = it.get("size")
		if sz is Vector2:
			m = Vector2(roundf((sz as Vector2).x * 0.5) - 1.0, roundf((sz as Vector2).y * 0.5) + 1.0)
		LxFxHi.blot(ci, tex, ci.to_local(ig) + Vector2(0.0, m.y), Vector2((m.x + 2.0) * 1.1, 2.4), Color(col, NPC_A))
		counts["npc"] = int(counts["npc"]) + 1
	# Grounded scenery props: a faint soft AO over the painted footing.
	var sort_root: Node = region.get("_scenery_sort_root") as Node
	if sort_root != null:
		for c: Node in sort_root.get_children():
			var p: LxSceneryProp = c as LxSceneryProp
			if p == null or not LxGrounding.is_grounded(p) or not p.visible:
				continue
			var fs: Variant = p.get("_frame_size")
			if not (fs is Vector2) or (fs as Vector2).x <= 0.0 or not _near(p.global_position, cam):
				continue
			var fw: float = (fs as Vector2).x
			LxFxHi.blot(ci, tex, ci.to_local(p.global_position) + Vector2(1.0, 0.5),
				Vector2(clampf(fw * 0.40, 4.0, 28.0), clampf(fw * 0.12, 1.6, 6.0)), Color(col, PROP_A))
			counts["prop"] = int(counts["prop"]) + 1
	last["counts"] = counts
	last["foe_at"] = foe_at


## Puts back what draw() hid (the soft path turned off at run time).
static func restore(region: LxRegionLoader) -> void:
	if region == null or not is_instance_valid(region):
		return
	for it: LxInteractable in region.get_interactables():
		if it != null and is_instance_valid(it):
			var ao: Node2D = it.get_node_or_null("GroundAO") as Node2D
			if ao != null:
				ao.visible = true


static func _near(g: Vector2, cam: Vector2) -> bool:
	return absf(g.x - cam.x) < CULL.x and absf(g.y - cam.y) < CULL.y
