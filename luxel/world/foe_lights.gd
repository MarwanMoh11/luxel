class_name LxFoeLights
extends Node
## Dark foes that read on a dark floor (D4H READABLE, Marwan's OK, 2026-12-04, after an outside review called
## readability "the game's biggest failure"). Two things, both drawn by light, never by recolouring a foe:
##  - The moon rim: above the darkness (an overlay CanvasLayer, like the bell stun's lit edge) each foe's own frame is
##    redrawn through foe_rim.gdshader, which keeps only the silhouette's outermost pixel on its lit side (top, left:
##    where every sheet bakes its cool rim) in moon-blue `sky`, a flat top in `ice`, only on edges with body behind
##    them and only on the upper 60% of the foe (moonlight from above; legs, hems and baked shadows stay dark). The night shader dims the baked
##    rim with the floor; this one stays crisp. The Curfew Keeper gets it ONLY while Wick's light reaches him, faded
##    in by how much does (he stays a shadow, but in the lantern his outline can be read).
##  - The stolen light: each foe's warm light (the frog's throat ember, the owl's pipe, the butler's lamp...) casts a
##    small pool into the darkness layer, so the floor round it lifts and its dark body shows against it. A table per
##    kind says how high up its drawn frame the light sits and how big and strong the pool is; the nearest few foes
##    get one, only from the darkness's 24 light slots nothing else needs (a lamp never drops for one). Not the Keeper (a shadow), not bosses (they have
##    their own pool in LxDarknessLayer), not a foe in disguise (the andiron, a dormant mimic).
## Only in the Bell Isle night (LxDarknessLayer._demo_lighting): other islands keep their own look. Visual only: no
## state, timer, hitbox or hit changes. Called once a frame from LxDarknessLayer.sync (one line there).
## A boss's own draw can opt in to the overlay rim with meta `lx_foe_rim` = true; any foe opts out with `lx_no_rim`.
## D4L READABLE2 (2026-12-05, a blind review of trailer v13: "navy and black foes and bosses on dark purple brick ...
## when the lantern leaves Wick, both nearly disappear"), still by light only, the bodies stay dark:
##  - eye glints: the overlay also keeps each frame's own eye glints in their own colour (foe_rim.gdshader: an ice or
##    cream pixel inside the body, a sky pupil in a dark hole); the eyeless kinds (the blind Sermon Bird, the faceless
##    Lamp Staff) keep the gold and apricot core of their light instead. Always on, in light or dark (a back view has none: no eyes
##    there). Bosses that take the rim (`lx_foe_rim`) get them too, unless meta `lx_foe_glints` = false;
##  - while the lantern is away from Wick the rim runs further down the body (TAPER_AWAY) and indoors at full;
##  - the Curfew Keeper's rim answers any light on him (lamps, fires, bursts, not only Wick's), a little brighter in a
##    full light (KEEPER_RIM_MAX_R2), and awake near Wick he keeps a faint one in the dark; his eye always shows
##    (his own eye's place and colours: ice awake or watching, coral in phase 2, a 2x1 ice slit while he sleeps unwatched);
##  - Wick's own small glow while his lantern is out (LxNightLightSources, demo night).
## `r2` = false restores READABLE's look (comparison captures only).
## D5 DARKREAD (2026-12-05, Marwan's ruling "darker yard, readable him"; docs/fullgame/compete/work/D5_DARKREAD.md):
## in the darker look (LxSpookyLook level above 0; look.json "enabled": false turns it off with the look) the kinds in
## DARK_READ are lit, not their ground: their own art redrawn above the night at a share (WASH), the whole silhouette's
## outer pixel in deep blue (EDGE, the shadow side too), the lit rim at least RIM and at its full reach; the Curfew
## Keeper (only while awake near Wick) also an eye that lights his bell (a small pool in the darkness at his eye, a halo) and the
## void of his bell mouth glowing round it. Never while a hit flash shows (the 2-frame flash stays the foe's).
## `dark_read` = false restores the look before it (comparison captures only).
## D6 DARKEDGE (2026-12-06, Marwan's pick "Faint rim always", docs/fullgame/compete/work/D6_DARKEDGE.md): every foe, boss
## and add (the Keeper whatever his state, the Chandelier under her blackout veil, bosses without the rim) keeps a thin
## dim moon edge in full dark: the silhouette's outer pixel in `blue` (lit side whole, shadow side every other pixel),
## faded where a light is already on it; the body stays black. The overlay moved to layer 7 so it draws above every
## layer-6 world overlay (the Chandelier's blackout veil, the Keeper's dread dim); a foe's overlay is skipped while its
## 2-frame hit flash shows (the flash stays the foe's). Fall edges and Wick's edge while his lantern is away:
## LxDarkEdges. `faint` = false switches the foe edge off (comparison captures only).
## D7 RIMREAD (2026-12-06, blind round 5: the faint edge "isn't enough at 1x ... a steady minimum rim, held through
## wind-ups"; docs/fullgame/compete/work/D7_RIMREAD.md): every non-boss foe and boss add (not the Keeper: his own look)
## keeps a STEADY RIM in place of the faint edge: the whole silhouette's outer pixel (lit side `sky`, shadow side
## `blue`) at MIN_DARK_A in the dark, never under MIN_LIT_A in a light, with a 1 px dark halo outside it where a light is
## on it (holds against a stove or a lamp pool). No taper, no depth rule: every pose keeps it. While the foe's danger
## shape shows (LxTellOverlay.tell_state, or its brain in TELL / COMMIT) the whole edge turns `rose`, `cream` once the
## shape locks: the warning and its owner light together. Only a hit flash (2 frames), the bell stun (its own lit edge)
## and a disguise drop it (luxel/world/foe_steady_rim.gd). A boss opts in with meta `lx_steady_rim` = true. `LxFoeSteadyRim.on` = false restores D6 (comparison captures: `-- rimread=0`).

const RIM_SHADER: Shader = preload("res://luxel/enemies/foe_rim.gdshader")
const OVERLAY_LAYER: int = 7 # above the darkness (5) and every layer-6 world overlay (D6: the Chandelier's veil), below the HUD
const NODE_NAME := &"FoeLights"
const PAL: Dictionary = LxPalette.PAL
const RIM_OUT: float = 1.0 # rim strength outdoors (moonlight) and indoors (the night through the windows)
const RIM_IN: float = 0.85
const MAX_POOLS: int = 6
const POOL_REACH: float = 236.0 # px from the camera centre a foe's pool is still worth a light slot
const POOL_RANK: float = 1.0e6 # ranks the pools after every other light: they only take slots nothing else needs
## The Keeper's rim: the share of Wick's light on his body (0..1, the shader's pool falloff) mapped onto the rim.
const KEEPER_LIT_LO: float = 0.06
const KEEPER_LIT_HI: float = 0.40
const KEEPER_BODY_Y: float = -24.0
const KEEPERS: Array[String] = ["curfew_keeper"]
const KEEPER_NO_EDGE: Array[String] = ["climb", "climb_p2", "devour", "devour_p2", "eat", "eat_p2", "run", "run_p2"] # KEEPFIX2: staged tar / gulp: no traced edge (it read as a glitch)
const KEEPER_RIM_MAX: float = 0.7 # even full in the lantern his edge stays well under the others: a shadow first
const KEEPER_RIM_MAX_R2: float = 0.85 # READABLE2: a little more in a full light (still under the others' 1.0)
const KEEPER_AWAKE_RIM: float = 0.40 # READABLE2: awake and within KEEPER_AWAKE_REACH of Wick he keeps this much in the dark
const KEEPER_AWAKE_REACH: float = 200.0
const TAPER: float = 0.40 # how far down a foe (top to feet) its whole lit edge runs before it thins out
const TAPER_END: float = 0.60 # and where its rim stops (the legs, hems and skirts are in shadow)
const POOL_LOW: float = 0.6 # the pool sits this share of the light's height: on the floor round the foe, not a halo
## kind -> [height of its stolen light up the drawn frame (0 = feet, 1 = top), pool radius px, pool strength].
## From each kind's own redraw notes (docs/fullgame/compete/work/D4E_*.md).
const LIGHTS: Dictionary = {
	"warden": [0.50, 30.0, 0.52],        # the Doorman: an ember in his throat
	"owl": [0.80, 26.0, 0.48],           # the Watcher: the clay pipe's ember
	"snatcher": [0.55, 28.0, 0.52],      # the Collector: stolen lamp glass round its neck
	"thornhog": [0.30, 28.0, 0.48],      # the Pincushion: light sewn in its belly
	"lectern_eagle": [0.55, 26.0, 0.46], # the Sermon Bird: the light it found by feel
	"firedog": [0.42, 34.0, 0.62],       # the Grate Hound: the fire in its grate (hot only)
	"lamp_butler": [0.82, 30.0, 0.58],   # the Lamp Staff: a small flame low inside the lamp
	"tick_clock": [0.62, 26.0, 0.48],    # the Mantel Valet: its light behind the dial
	"chandelet": [0.40, 28.0, 0.54],     # three candle flames on its knees
	"footman": [0.55, 26.0, 0.50],       # the Valet's tin footman: the coal on its tray (READABLE2)
	"wax_waltzer": [0.95, 28.0, 0.50],   # the Chandelier's wax guests: a wick flame on each head (READABLE2)
}
## A kind not in the table gets DEFAULT_LIGHT; a kind whose sheet is missing draws no frame, so it gets no rim or
## glints (nothing recorded) and its pool sits by its body radius: never an error.
const DEFAULT_LIGHT: Array = [0.50, 26.0, 0.44]
## D4L READABLE2 knobs.
const TAPER_AWAY: float = 0.56 # the rim's reach down the body while the lantern is away from Wick
const TAPER_END_AWAY: float = 0.74
const AWAY_FADE: float = 0.25 # s to blend that in or out
const GLINT_COLD: float = 1.0 # the shader's glint modes (modulate b): eye glints only / and the gold core of the light
const GLINT_WARM: float = 0.66
const WARM_GLINT_KINDS: Array[String] = ["lectern_eagle", "lamp_butler"] # no eyes: their light is their face
const KEEPER_DRAW := preload("res://luxel/enemies/curfew_keeper/draw.gd") # read only: his eye's place
## D5 DARKREAD per kind: wash (alpha of its own art above the night), edge (alpha of the deep outline), rim (least rim
## strength, full reach; wash fades in a light already on it: lit, its own art shows), body_y (px above the feet where
## that light is read), pool (Keeper: [radius px, strength] of the eye's light in the darkness), mouth (Keeper: glow
## alpha of the bell mouth's void pixels round the eye).
const DARK_READ: Dictionary = {
	"curfew_keeper": {"wash": 0.36, "edge": 1.0, "rim": 1.0, "pool": [24.0, 0.70], "mouth": 0.55, "body_y": 24.0},
	"lectern_eagle": {"wash": 0.55, "edge": 1.0, "rim": 1.0, "body_y": 14.0},
}
const MOUTH_BOX: Vector2 = Vector2(13.0, 6.0) # frame px each side of the eye where the bell mouth's void glows
const KEEPER_EYE_SEARCH: int = 4 # px round his eye point where his frame's own eye pixel is looked for
const COLD_FIREDOG: float = 0.25 # a cold firedog keeps only a glow of its grate
const FAINT_A: float = 0.80 # D6 DARKEDGE: the always-on edge's strength in full dark
const FAINT_COL: String = "blue"
const FAINT_LIT_FADE: float = 0.75 # how much of it goes where a light already shows the body (lit, no outline look)
const POOL_SIZE: float = 0.85 # knobs over the whole table (the outside look found the pools a touch strong: a hint of
const POOL_STRENGTH: float = 0.70 # where it is, never a lantern of its own)

var _layer: CanvasLayer = null
var reads: LxFoeRead = null # D8 FOEREAD: each foe's own art lifted above the night (under every rim)
var _rim: Node2D = null
var _mat: ShaderMaterial = null
var _rims: Array[Array] = [] # [foe, amount] to draw this frame
var pooled: Array[LxEnemyBrain] = [] # the foes whose pool went to the darkness this frame (tests read it)
var _clock: float = 0.0
var _eyes: Node2D = null # the Keeper's eye: plain colour, no rim material
static var dark_read: bool = true # D5 DARKREAD on (comparison captures switch it off)
var away_k: float = 0.0 # 0..1: how far the lantern-away look has blended in (tests read it)
static var r2: bool = true
static var faint: bool = true # D6 DARKEDGE on (comparison captures switch it off)
var steady_rims: LxFoeSteadyRim = null # D7 RIMREAD: the steady rims, under the moon rims (tests read it)
var edges: LxDarkEdges = null # D6 DARKEDGE: fall-edge lips and Wick's edge (tests read it)
var warm: LxFoeWarmEdge = null # D11 REFINE (default; `-- look=today` off): the warm edge from the nearest light (replaces the moon rim)
static var _keeper_eye_cache: Dictionary = {} # "path|src|u|v" -> Vector2 (the eye pixel in the frame) or INF


## Called by LxDarknessLayer.sync once a frame, before the light candidates are sorted: refreshes the rims and adds
## the foes' pools to `candidates` ({"d": rank, "v": Vector4(x, y, r, strength)}).
static func tick(owner_node: Node, region: LxRegionLoader, candidates: Array[Dictionary], cam_center: Vector2, night: bool, indoor: bool, dt: float) -> void:
	var n: LxFoeLights = owner_node.get_node_or_null(NodePath(NODE_NAME)) as LxFoeLights
	if n == null:
		if not night:
			return
		n = LxFoeLights.new()
		n.name = NODE_NAME
		owner_node.add_child(n)
	n._tick(region, candidates, cam_center, night, indoor, dt)


func _ready() -> void:
	if OS.get_cmdline_user_args().has("darkedge=0"): # D6 A/B captures: the look before DARKEDGE
		faint = false
		LxDarkEdges.on = false
	if OS.get_cmdline_user_args().has("rimread=0"): # D7 A/B captures: the look before RIMREAD
		LxFoeSteadyRim.on = false
	_layer = CanvasLayer.new()
	_layer.name = "FoeRimOverlay"
	_layer.layer = OVERLAY_LAYER
	_layer.follow_viewport_enabled = true
	add_child(_layer)
	_mat = ShaderMaterial.new()
	_mat.shader = RIM_SHADER
	_mat.set_shader_parameter("c_rim", PAL["sky"] as Color)
	_mat.set_shader_parameter("c_top", PAL["ice"] as Color)
	_mat.set_shader_parameter("c_edge", PAL["deep"] as Color)
	_mat.set_shader_parameter("c_faint", PAL[FAINT_COL] as Color)
	reads = LxFoeRead.new()
	reads.name = "FoeRead"
	_layer.add_child(reads) # first on the layer: under the edges and every rim
	edges = LxDarkEdges.new()
	edges.name = "FallEdges"
	_layer.add_child(edges) # under the foes' rims
	steady_rims = LxFoeSteadyRim.new()
	steady_rims.name = "SteadyRims"
	steady_rims.setup(RIM_SHADER)
	_layer.add_child(steady_rims)
	if LxLightRefine.on:
		warm = LxFoeWarmEdge.new()
		_layer.add_child(warm)
	_rim = Node2D.new()
	_rim.name = "Rims"
	_rim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rim.material = _mat
	_rim.draw.connect(_draw_rims)
	_layer.add_child(_rim)
	_eyes = Node2D.new()
	_eyes.name = "KeeperEyes"
	_eyes.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_eyes.draw.connect(_draw_keeper_eyes)
	_layer.add_child(_eyes)
	edges.setup_wick(RIM_SHADER, _layer) # Wick's edge over everything else on the layer


## The overlay shows only while the darkness does (it is hidden on the title, the intro, the ending: its last rims
## must never hang over them).
func _process(_dt: float) -> void:
	var par: CanvasLayer = get_parent() as CanvasLayer
	var on: bool = par == null or par.visible
	if _layer != null and _layer.visible != on:
		_layer.visible = on
	if _layer != null and on: LxInterpDraw.redraw_tree(_layer) # A2: rims, reads, edges on the drawn foes


func _tick(region: LxRegionLoader, candidates: Array[Dictionary], cam_center: Vector2, night: bool, indoor: bool, dt: float) -> void:
	_clock += dt
	_rims.clear()
	steady_rims.begin()
	if warm != null: warm.begin()
	reads.begin(indoor)
	pooled.clear()
	if not night or region == null:
		_rim.queue_redraw()
		_eyes.queue_redraw()
		edges.tick(region, false, 0.0, dt)
		return
	away_k = move_toward(away_k, 1.0 if (r2 and _lantern_away()) else 0.0, dt / AWAY_FADE)
	edges.tick(region, true, away_k, dt)
	var wick_lights := PackedVector4Array()
	LxNightLightSources.append_player_lights(wick_lights, 1.0, indoor, true)
	var pools: Array[Dictionary] = []
	var rim_k: float = lerpf(RIM_IN if indoor else RIM_OUT, 1.0, away_k)
	var none: Array[Dictionary] = []
	var lk: float = clampf(LxSpookyLook.level_now(), 0.0, 1.0) if dark_read else 0.0 # D5 DARKREAD: on with the dark look
	var eye_pools: Array[Dictionary] = []
	for e: LxEnemyBrain in region.get_enemies():
		if e == null or not is_instance_valid(e) or not e.is_inside_tree() or not e.is_alive() or not e.is_visible_in_tree():
			continue
		var rim_boss: bool = not e.is_boss or bool(e.get_meta(&"lx_foe_rim", false)) # D6: other bosses only get the faint edge
		if e.has_meta(&"lx_no_rim") or _disguised(e):
			continue
		if not e.has_meta(&"lx_rec_draws"):
			e.set_meta(&"lx_rec_draws", [])
			e.queue_redraw()
			continue # nothing recorded yet: from its next draw
		var hv: LxHitVisible = LxHitVisible.of(e)
		if hv != null and hv.is_processing():
			continue # D6: its 2-frame hit flash shows (the overlay sits above it now): nothing over it
		var keeper: bool = KEEPERS.has(e.kind)
		reads.add(e, smoothstep(0.10, 0.55, _light_on(e.global_position + Vector2(0.0, KEEPER_BODY_Y if keeper else -maxf(6.0, e.body_radius)), wick_lights, candidates)))
		var fa: float = _faint(e, keeper, wick_lights, candidates)
		var staged: bool = keeper and KEEPER_NO_EDGE.has(str(e.get_meta(&"stage_anim", ""))) # KEEPFIX2: no traced outline
		if staged: fa = 0.0
		var threat: float = 0.0
		var steady: bool = false
		if LxFoeSteadyRim.on and (not e.is_boss or bool(e.get_meta(&"lx_steady_rim", false))) and not keeper and not LxDuskStun.is_on(e):
			threat = steady_rims.add(e, smoothstep(0.10, 0.55, _light_on(e.global_position + Vector2(0.0, -maxf(6.0, e.body_radius)), wick_lights, candidates)), dt)
			fa = 0.0 # the steady rim replaces the faint edge
			steady = true
			if warm != null: warm.add(e, wick_lights, candidates, threat)
		if not rim_boss:
			if fa > 0.01 and not LxDuskStun.is_on(e):
				_rims.append([e, 0.0, 0.0, 0.0, 0.0, {}, fa])
			continue
		var amt: float = rim_k
		if keeper:
			amt = _keeper_rim(e, wick_lights, candidates if r2 else none)
			if r2 and e.state != LxEnemyBrain.State.ROUTINE and e.state != LxEnemyBrain.State.RETURN \
					and e.global_position.distance_to(LxNightLightSources.player_pos()) <= KEEPER_AWAKE_REACH:
				amt = maxf(amt, KEEPER_AWAKE_RIM) # awake and near Wick he must be read, light or not
		var occl: float = clampf(float(e.get_meta(&"occl_a", 1.0)), 0.0, 1.0) # the see-through while Wick stands behind it
		amt *= occl
		amt *= LxLitIslandFoes.look_k(e, "rim") # a lit island's dimmed foe: a little less rim, dimmer glints (lit_island_foes.gd)
		amt *= LxFoeRead.rim_k(e, true) # D8: dimmer while FOEREAD shows its body
		var dk: float = LxLitIslandFoes.look_k(e, "glint")
		var stunned: bool = LxDuskStun.is_on(e) # the bell stun draws its own lit edge
		var glint: float = 0.0
		if r2 and not stunned and not keeper and (not e.is_boss or bool(e.get_meta(&"lx_foe_glints", true))):
			glint = GLINT_WARM if WARM_GLINT_KINDS.has(e.kind) else GLINT_COLD
		var eye: float = occl if (r2 and keeper and not stunned) else 0.0
		var dr: Dictionary = _dark_read(e, keeper, lk * occl, wick_lights, candidates)
		if not dr.is_empty():
			amt = maxf(amt, float(dr["rim"]) * LxFoeRead.rim_k(e, true)) # D8: the Sermon Bird's D5 rim goes with the rest while its body reads
			if dr.has("pool"):
				var ep: Vector2 = _keeper_eye_world(e); var pv: Array = dr["pool"] as Array
				if ep.is_finite():
					var ek: float = 0.3 if LxKeeperEye.on() else 1.0 # FINALE3 PULL: a small cold light kept on him, not a halo past his hood
					eye_pools.append({"d": -3000.0, "v": Vector4(ep.x, ep.y, float(pv[0]) * ek, float(pv[1]) * ek), "c": LxLightRefine.TINT_KEEPER_EYE, "o": e})
		if stunned or staged or threat > 0.5 or (warm != null and steady):
			amt = 0.0 # D7: while it tells its whole edge is the threat colour; D11 refine: the warm edge replaces the moon rim
		if stunned:
			fa = 0.0 # the bell stun draws its own lit edge
		if amt > 0.01 or glint > 0.0 or eye > 0.0 or not dr.is_empty() or fa > 0.01:
			_rims.append([e, amt, glint, occl * dk, eye, dr, fa])
		if not keeper and not e.is_boss:
			var pool: Vector4 = _pool(e)
			if pool.w > 0.01:
				var d2: float = Vector2(pool.x, pool.y).distance_squared_to(cam_center)
				if d2 <= POOL_REACH * POOL_REACH:
					pools.append({"d": d2 + (-600.0 if LxLightRefine.on else POOL_RANK), "v": pool, "e": e}) # refine: a fair slot
	if pools.size() > MAX_POOLS:
		pools.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
		pools.resize(MAX_POOLS)
	reads.finish(region)
	pooled.clear()
	candidates.append_array(eye_pools) # the Keeper's eye lights his bell: ranked first, it always gets a slot
	LxKeepRead2.add_pools(region, candidates) # D11 KEEPREAD2: and the floor in front of him (refine only)
	for p: Dictionary in pools:
		pooled.append(p["e"] as LxEnemyBrain)
		candidates.append({"d": p["d"], "v": p["v"], "c": LxLightRefine.foe_tint((p["e"] as LxEnemyBrain).kind), "o": p["e"]}) # "o": it rides the foe (A3)
	_rim.queue_redraw()
	_eyes.queue_redraw()


## D5 DARKREAD: what the dark look adds to this foe (scaled by k = the look's share and the see-through), {} for none.
## The Keeper only while awake and within KEEPER_AWAKE_REACH of Wick; nobody while a hit flash shows above the night (the flash stays the foe's).
static func _dark_read(e: LxEnemyBrain, keeper: bool, k: float, wick_lights: PackedVector4Array, others: Array[Dictionary]) -> Dictionary:
	if k <= 0.01 or not DARK_READ.has(e.kind):
		return {}
	if keeper and (e.state == LxEnemyBrain.State.ROUTINE or e.state == LxEnemyBrain.State.RETURN \
			or e.global_position.distance_to(LxNightLightSources.player_pos()) > KEEPER_AWAKE_REACH):
		return {} # asleep, going home, or far off: still the shadow READABLE2 made him
	var spec: Dictionary = DARK_READ[e.kind] as Dictionary
	var lit: float = smoothstep(0.10, 0.55, _light_on(e.global_position + Vector2(0.0, -float(spec.get("body_y", 16.0))), wick_lights, others))
	var out: Dictionary = {"wash": float(spec.get("wash", 0.0)) * k * (1.0 - lit), "edge": float(spec.get("edge", 0.0)) * k,
		"rim": float(spec.get("rim", 0.0)) * k, "full": k > 0.5}
	if keeper and KEEPER_NO_EDGE.has(str(e.get_meta(&"stage_anim", ""))): out["edge"] = 0.0
	if keeper and spec.has("pool"):
		var pv: Array = spec["pool"] as Array
		out["pool"] = [float(pv[0]), float(pv[1]) * k]
		out["mouth"] = float(spec.get("mouth", 0.0)) * k
	var hv: LxHitVisible = LxHitVisible.of(e)
	if (hv != null and hv.is_processing()) or (LxFoeRead.on and LxFoeRead.k_for(e) > 0.0) or (keeper and LxLightRefine.on):
		out["wash"] = 0.0 # D8: FOEREAD lifts its art instead; D11 refine: the Keeper stays a silhouette (rim and eye kept)
	return out


## D6 DARKEDGE: the always-on faint edge's strength for this foe (0 when off): full in the dark, faded where a light
## already shows its body; times the see-through while Wick stands behind it and a lit island's dimming.
static func _faint(e: LxEnemyBrain, keeper: bool, wick_lights: PackedVector4Array, others: Array[Dictionary]) -> float:
	if not faint:
		return 0.0
	var body: Vector2 = e.global_position + Vector2(0.0, KEEPER_BODY_Y if keeper else -maxf(6.0, e.body_radius))
	var lit: float = smoothstep(0.10, 0.55, _light_on(body, wick_lights, others))
	var k: float = FAINT_A * (1.0 - FAINT_LIT_FADE * lit)
	k *= clampf(float(e.get_meta(&"occl_a", 1.0)), 0.0, 1.0)
	return k * LxLitIslandFoes.look_k(e, "rim")


## Wick's lantern is out of his hand (thrown, hung, flying back, carried off by a thief).
static func _lantern_away() -> bool:
	var w: LxWick = Lx.player as LxWick if (Lx.player != null and is_instance_valid(Lx.player)) else null
	if w == null or not w.has_lantern() or w.lantern == null or not is_instance_valid(w.lantern):
		return false
	return w.lantern.is_out()


## A foe dressed as something else (furniture, a chest, a lantern) shows no rim and no light until it wakes.
static func _disguised(e: LxEnemyBrain) -> bool:
	for prop: String in ["disguised", "_disguised", "dormant"]:
		if e.get(prop) == true:
			return true
	var an: Variant = e.get("andiron")
	if an is Object and is_instance_valid(an as Object) and float((an as Object).get("morph")) < 0.5:
		return true
	return false


## How much light is on the Keeper's body (Wick's held, spilled or thrown lantern, and since READABLE2 any other
## light the night draws: lamps, fires, bursts, bolts), mapped onto his rim (0 in the dark).
static func _keeper_rim(e: LxEnemyBrain, wick_lights: PackedVector4Array, others: Array[Dictionary]) -> float:
	var lit: float = _light_on(e.global_position + Vector2(0.0, KEEPER_BODY_Y), wick_lights, others)
	return smoothstep(KEEPER_LIT_LO, KEEPER_LIT_HI, lit) * (KEEPER_RIM_MAX_R2 if r2 else KEEPER_RIM_MAX)


## The most light on a point from Wick's lights and the others the night draws (0..1).
static func _light_on(body: Vector2, wick_lights: PackedVector4Array, others: Array[Dictionary]) -> float:
	var lit: float = 0.0
	for L: Vector4 in wick_lights:
		lit = maxf(lit, _lit_by(body, L))
	for c: Dictionary in others:
		if c.get("v") is Vector4:
			lit = maxf(lit, _lit_by(body, c["v"] as Vector4))
	return lit


## One light's share on a point, as the darkness shader's demo pool falls off.
static func _lit_by(p: Vector2, L: Vector4) -> float:
	if L.z <= 1.0 or L.w <= 0.001:
		return 0.0
	var d: float = p.distance_to(Vector2(L.x, L.y))
	if d >= L.z:
		return 0.0
	var n: float = 1.0 - d / L.z
	return clampf(pow(n * n * (3.0 - 2.0 * n), 1.25) * L.w * 1.35, 0.0, 1.0)


## The foe's stolen light as a pool: placed up its drawn frame by the kind's table, breathing a little.
func _pool(e: LxEnemyBrain) -> Vector4:
	var spec: Array = LIGHTS.get(e.kind, DEFAULT_LIGHT) as Array
	var strength: float = float(spec[2])
	if e.kind == "firedog" and e.has_method("is_hot") and not bool(e.call("is_hot")):
		strength *= COLD_FIREDOG
	strength *= LxLitIslandFoes.look_k(e, "pool") # dimmed: its stolen light weaker
	var local: Vector2 = _light_point(e, float(spec[0]) * POOL_LOW)
	var g: Vector2 = e.get_global_transform() * local
	var breath: float = 1.0
	if not LxHudFx.flash_reduced():
		var ph: float = float(e.get_instance_id() % 97) * 0.37
		breath = 0.94 + 0.04 * sin(_clock * 2.3 + ph) + 0.02 * sin(_clock * 6.1 + ph * 1.7)
	var full: bool = LxLightRefine.on # refine: the table's own size and strength, a real small light
	return Vector4(g.x, g.y, float(spec[1]) * (1.0 if full else POOL_SIZE) * (0.97 + 0.03 * breath), strength * (1.0 if full else POOL_STRENGTH) * breath)


## Where the light sits in the foe's own space: `frac` of the way from the feet to the top of its first drawn frame
## (the opaque part); its body height from its radius before anything is drawn.
static func _light_point(e: LxEnemyBrain, frac: float) -> Vector2:
	var rec: Variant = (e.get_meta(&"lx_rec_draws") if e.has_meta(&"lx_rec_draws") else null)
	if rec is Array and not (rec as Array).is_empty():
		var en: Array = (rec as Array)[0] as Array
		if en.size() >= 5 and en[0] is Texture2D:
			var dst: Rect2 = en[1] as Rect2
			var used: Rect2 = LxSpriteSheet.used_src(en[0] as Texture2D, en[2] as Rect2)
			if used.size.y > 0.0:
				var org: Vector2 = en[3] as Vector2
				var sc: Vector2 = en[4] as Vector2
				var x: float = org.x + (dst.position.x + used.get_center().x) * sc.x
				var y_top: float = org.y + (dst.position.y + used.position.y) * sc.y
				var y_bot: float = org.y + (dst.position.y + minf(used.end.y, -dst.position.y + 1.0)) * sc.y
				return Vector2(x, lerpf(y_bot, y_top, frac))
	return Vector2(0.0, -e.body_radius * 2.0 * frac - 1.0)


## The overlay: each foe's recorded frames again, through the rim shader, in two bands: from its top to TAPER of the
## way down with the whole lit edge, then to TAPER_END with every other pixel of the left edge; nothing lower
## (moonlight comes from above: legs, hems and skirts stay in shadow, and a sheet's baked shadow is not the body).
## While the lantern is away the bands reach further (TAPER_AWAY, TAPER_END_AWAY). Then the whole frame above the feet
## once more for its eye glints (modulate b = the glint mode, r = 0: no rim).
func _draw_rims() -> void:
	var taper: float = lerpf(TAPER, TAPER_AWAY, away_k)
	var taper_end: float = lerpf(TAPER_END, TAPER_END_AWAY, away_k)
	for r: Array in _rims:
		var e: LxEnemyBrain = r[0] as LxEnemyBrain
		if not is_instance_valid(e):
			continue
		var rec: Variant = (e.get_meta(&"lx_rec_draws") if e.has_meta(&"lx_rec_draws") else null)
		if not (rec is Array):
			continue
		var amt: float = float(r[1])
		var glint: float = float(r[2])
		var dr: Dictionary = r[5] as Dictionary if r.size() > 5 else {}
		var wash: float = float(dr.get("wash", 0.0))
		var edge: float = float(dr.get("edge", 0.0))
		var t_mid: float = taper if not bool(dr.get("full", false)) else TAPER_AWAY
		var t_low: float = taper_end if not bool(dr.get("full", false)) else 0.92
		var fa: float = float(r[6]) if r.size() > 6 else 0.0
		var hx: Transform2D = e.get_global_transform()
		var mouth_left: bool = float(dr.get("mouth", 0.0)) > 0.01
		for ev: Variant in rec as Array:
			var en: Array = ev as Array
			if en.size() < 5 or not (en[0] is Texture2D):
				continue
			var tex: Texture2D = en[0] as Texture2D
			var dst: Rect2 = en[1] as Rect2
			var src: Rect2 = en[2] as Rect2
			var used: Rect2 = LxSpriteSheet.used_src(tex, src)
			if used.size.y <= 0.0:
				continue
			var feet: float = clampf(-dst.position.y, 0.0, src.size.y) # rows above the anchor (the feet line)
			var top: float = used.position.y
			var bot: float = minf(used.end.y, feet)
			if bot <= top:
				continue
			_rim.draw_set_transform_matrix(hx * Transform2D(0.0, en[4] as Vector2, 0.0, en[3] as Vector2))
			if fa > 0.01 and edge < fa:
				_band(tex, dst, src, top, bot, Color(0.33, 1.0, 0.0, fa)) # D6: the faint moon edge, the whole silhouette
			if wash > 0.01:
				_band(tex, dst, src, top, bot, Color(0.0, 0.0, 0.33, wash))
			if edge > 0.01:
				_band(tex, dst, src, top, bot, Color(0.33, 0.0, 0.0, edge))
			if amt > 0.01:
				var mid: float = roundf(lerpf(top, bot, maxf(taper, t_mid)))
				var low: float = roundf(lerpf(top, bot, maxf(taper_end, t_low)))
				_band(tex, dst, src, 0.0, mid, Color(1.0, 1.0, 0.0, amt))
				_band(tex, dst, src, mid, low, Color(1.0, 0.5, 0.0, amt))
			if glint > 0.0:
				_band(tex, dst, src, top, bot, Color(0.0, 0.0, glint, float(r[3])))
			if mouth_left:
				mouth_left = false
				_mouth(e, tex, dst, src, float(dr["mouth"]))
	_rim.draw_set_transform_matrix(Transform2D.IDENTITY)


## D5 DARKREAD: the void of the Keeper's bell mouth round his eye glows (blue, wine in phase 2): two boxes of his
## frame round the eye pixel through the shader's MOUTH mode, the inner one stronger.
func _mouth(k: LxEnemyBrain, tex: Texture2D, dst: Rect2, src: Rect2, a: float) -> void:
	var fp: Vector2 = _keeper_eye_frame(k)
	if not fp.is_finite():
		return
	var g: float = 0.6 if int(k.get("phase")) >= 2 else 0.9
	for box: Array in [[MOUTH_BOX, 0.55], [MOUTH_BOX * 0.5, 1.0]]:
		var h: Vector2 = box[0] as Vector2
		var r0: Rect2 = Rect2((fp - h).floor(), (h * 2.0).ceil()).intersection(Rect2(Vector2.ZERO, src.size))
		if r0.size.x < 1.0 or r0.size.y < 1.0:
			continue
		_rim.draw_texture_rect_region(tex, Rect2(dst.position + r0.position, r0.size), Rect2(src.position + r0.position, r0.size),
			Color(0.0, g, 0.0, a * float(box[1])))


## Rows [y0, y1) of a recorded frame (frame-local rows), drawn where they were.
func _band(tex: Texture2D, dst: Rect2, src: Rect2, y0: float, y1: float, mod: Color) -> void:
	if y1 - y0 < 1.0:
		return
	_rim.draw_texture_rect_region(tex, Rect2(dst.position + Vector2(0.0, y0), Vector2(dst.size.x, y1 - y0)),
		Rect2(src.position + Vector2(0.0, y0), Vector2(src.size.x, y1 - y0)), mod)


## The Curfew Keeper's eye, always (READABLE2): where his own draw puts it (draw.gd `_eye_local`), moved onto his
## frame's own eye pixel when one is within KEEPER_EYE_SEARCH px (his head moves in the big poses), in his own eye's
## colours: coral in phase 2, ice awake or watching (2x2 like his own), a 2x1 ice slit while he sleeps unwatched.
func _draw_keeper_eyes() -> void:
	for r: Array in _rims:
		var k: LxEnemyBrain = r[0] as LxEnemyBrain
		var a: float = float(r[4])
		if a <= 0.0 or not is_instance_valid(k) or not (k is LxCurfewKeeperBrain):
			continue
		var at: Vector2 = _keeper_eye_world(k)
		if not at.is_finite():
			continue
		if LxKeeperEye.on(): # FINALE3 PULL: his eye is light inside his own dark pixels (keeper_eye.gd), never a rect on top
			LxKeeperEye.draw(_eyes, k.get_global_transform(), (k.get_meta(&"lx_rec_draws") as Array)[0] as Array, _keeper_eye_frame(k), a, float(k.get_meta(&"lx_eye_flare", 0.0)), int(k.get("phase")) >= 2, float(Time.get_ticks_msec()) * 0.001); continue
		var phase: int = int(k.get("phase")) if k.get("phase") != null else 1
		var sleeping: bool = k.state == LxEnemyBrain.State.ROUTINE and float(k.get("gaze_lit") if k.get("gaze_lit") != null else 0.0) <= 0.5; var p: Vector2 = at.round()
		var col: Color = PAL["coral"] as Color if phase >= 2 else PAL["ice"] as Color; var dr: Dictionary = r[5] as Dictionary if r.size() > 5 else {}
		var glow: float = float(dr.get("mouth", 0.0)) # D5 DARKREAD: the eye glows (a halo round it, a hot core)
		if LxLightRefine.on and not sleeping: glow = maxf(glow, 0.75) # D11 refine: a burning eye in his silhouette
		if glow > 0.01 and not sleeping:
			var halo: Color = (PAL["coral" if LxLightRefine.on else "wine"] if phase >= 2 else PAL["sky" if LxLightRefine.on else "blue"]) as Color
			_eyes.draw_rect(Rect2(p - Vector2(2.0, 1.0), Vector2(4.0, 2.0)), Color(halo, a * glow))
			_eyes.draw_rect(Rect2(p - Vector2(1.0, 2.0), Vector2(2.0, 4.0)), Color(halo, a * glow))
		if phase >= 2:
			_eyes.draw_rect(Rect2(p - Vector2.ONE, Vector2(2.0, 2.0)), Color(col, a))
		elif sleeping:
			_eyes.draw_rect(Rect2(p - Vector2(1.0, 0.0), Vector2(2.0, 1.0)), Color(col, a)) # a slit under the lid
		else:
			_eyes.draw_rect(Rect2(p - Vector2.ONE, Vector2(2.0, 2.0)), Color(col, a))
		if glow > 0.01 and not sleeping:
			_eyes.draw_rect(Rect2(p - Vector2.ONE, Vector2(1.0, 1.0)), Color(PAL["cream"] as Color, a * minf(1.0, glow * 1.6)))


## The Keeper's eye in his recorded frame (frame pixels: his frame's own eye pixel near his draw's eye point), INF when
## he shows none (dead, breaking, staged, his back turned).
static func _keeper_eye_frame(k: LxEnemyBrain) -> Vector2:
	if not (k is LxCurfewKeeperBrain) or k.state == LxEnemyBrain.State.DEAD or (k.has_method("is_breaking") and bool(k.call("is_breaking"))):
		return Vector2.INF
	var pt: Vector2 = KEEPER_DRAW._eye_local(k as LxCurfewKeeperBrain)
	var rec: Variant = (k.get_meta(&"lx_rec_draws") if k.has_meta(&"lx_rec_draws") else null)
	if not pt.is_finite() or not (rec is Array) or (rec as Array).is_empty():
		return Vector2.INF
	var en: Array = (rec as Array)[0] as Array
	if en.size() < 5 or not (en[0] is Texture2D):
		return Vector2.INF
	var sc: Vector2 = en[4] as Vector2
	var uv: Vector2 = pt / sc - (en[1] as Rect2).position
	var px: Vector2 = _keeper_eye_px(en[0] as Texture2D, en[2] as Rect2, uv)
	return px + Vector2(0.5, 0.5) if px.is_finite() else uv


## The Keeper's eye in the world (READABLE2's place for it), INF when it shows none.
static func _keeper_eye_world(k: LxEnemyBrain) -> Vector2:
	var fp: Vector2 = _keeper_eye_frame(k)
	if not fp.is_finite():
		return Vector2.INF
	var en: Array = (k.get_meta(&"lx_rec_draws") as Array)[0] as Array
	var at: Vector2 = (en[3] as Vector2) + ((en[1] as Rect2).position + fp) * (en[4] as Vector2)
	return k.get_global_transform() * at


## The Keeper's frame's own eye pixel nearest `uv` (frame pixels): a cream, ice, gold or apricot pixel inside the body
## within KEEPER_EYE_SEARCH px; INF when there is none (his sleeping frames draw no eye: his code draws it at the point).
static func _keeper_eye_px(tex: Texture2D, src: Rect2, uv: Vector2) -> Vector2:
	var u: Vector2i = Vector2i(floori(uv.x), floori(uv.y))
	var key: String = "%s|%s|%d|%d" % [LxHdArt.src_path(tex), str(src), u.x, u.y] # a wide-look twin keys as its 1x original
	if _keeper_eye_cache.has(key):
		return _keeper_eye_cache[key] as Vector2
	var best: Vector2 = Vector2.INF
	LxSpriteSheet.used_src(tex, src) # loads the sheet's image into LxSpriteSheet's cache
	var im: Image = LxSpriteSheet._img_cache.get(LxHdArt.src_path(tex)) as Image
	if im != null:
		var want: Array[Color] = [PAL["cream"] as Color, PAL["ice"] as Color, PAL["gold"] as Color, PAL["apricot"] as Color]
		var bd: float = INF
		var o: Vector2i = Vector2i(src.position)
		for dy: int in range(-KEEPER_EYE_SEARCH, KEEPER_EYE_SEARCH + 1):
			for dx: int in range(-KEEPER_EYE_SEARCH, KEEPER_EYE_SEARCH + 1):
				var q: Vector2i = u + Vector2i(dx, dy)
				if q.x < 1 or q.y < 1 or q.x >= int(src.size.x) - 1 or q.y >= int(src.size.y) - 1:
					continue
				var cpx: Color = im.get_pixelv(o + q)
				if cpx.a < 0.5:
					continue
				var hit: bool = false
				for w: Color in want:
					if absf(cpx.r - w.r) + absf(cpx.g - w.g) + absf(cpx.b - w.b) < 0.06:
						hit = true
						break
				var dd: float = Vector2(dx, dy).length()
				if hit and dd < bd:
					bd = dd
					best = Vector2(q)
	_keeper_eye_cache[key] = best
	return best
