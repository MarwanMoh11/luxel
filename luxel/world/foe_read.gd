class_name LxFoeRead
extends Node2D
## D8 FOEREAD (2026-12-07, docs/fullgame/compete/work/D8_FOEREAD.md). Marwan after playing D7: "the sprites are
## glowing, yes, but their features should be made out, even in the dark ... because they're too black". In the Bell
## Isle night every dark palette colour a foe is drawn in sinks to the same void floor (measured: body luma 8-15 of 255
## on a dark floor of 13), so only the D7 rim and the glints read. This pass redraws each foe's recorded frame on
## LxFoeLights' overlay (layer 7, above the night, under the rims) through foe_read.gdshader: its colours lifted part
## of the way back toward its own art (k), full at the top of the body and less at the feet (a moonlight from above),
## only where the night took most of the art's light (a light already on the foe shows the art itself). The art's dark
## mass stays dark (DARK_SHARE of the lift), its mid-tones and highlights (faces, trims, props) come up and are a little
## sharpened, and its baked blue edge turns muted plum (outdoors fully, indoors partly). While a body reads, its moon
## rim goes and its D7 steady rim is dimmer (the wind-up rose edge stays full): blind rounds said the blue edges pulled
## the eye from the faces. The Curfew Keeper gets less (a shadow first; more once awake near Wick; replaces his D5
## wash), bosses only by list or meta. Visual only: no state, timer, hitbox or number is touched.
## Occluders: what the world draws in front of a lifted foe (Wick, a tall prop) writes the screen copy back in its own
## silhouette afterwards, so a foe is never lifted through a tree or through Wick.
## A/B: `-- foeread=0` (or LxFoeRead.on = false).

const SHADER: Shader = preload("res://luxel/enemies/foe_read.gdshader")
const K_DEFAULT: float = 0.85 ## share of the way back to its own art in full dark, for its mid-tones (the darks take DARK_SHARE of it in the shader)
const K_KIND: Dictionary = {"chandelet": 0.92, "lectern_eagle": 0.92} ## kinds whose faces sit in a dark hood or body
const DETAIL: float = 0.80 ## how much the art's own edges are sharpened before the lift
const RIM_DIM: float = 0.38 ## while a foe's body reads, its steady rim drops to this share outdoors (the threat edge stays full) ...
const RIM_DIM_IN: float = 0.62 ## ... less indoors: on plum floors the cool edge is what parts a plum body from the brick (blind r8/r9)
const RECOLOUR_OUT: float = 1.0 ## the art's baked blue edge turns muted plum outdoors (cool night floors) ...
const RECOLOUR_IN: float = 0.35 ## ... and only partly indoors
const OUT_GAIN: float = 1.10 ## outdoors the night is deeper (look level 2 vs 1): a little more lift (blind motion: "fine details fade farther out")
const DARK_SHARE_OUT: float = 0.62 ## the dark mass's share of the lift outdoors / indoors (shader dark_share)
const DARK_SHARE_IN: float = 0.50
const MOON_RIM_DIM: float = 0.0 ## ... and its moon rim (the lit-side sky band) goes: the body's own key light is the moonlight now
const BOSSES: Array[String] = ["clockwork_valet"] ## bosses that take it (another opts in with meta lx_foe_read = true)
const KEEPERS: Array[String] = ["curfew_keeper"] ## a shadow first: less, and more once he is awake near Wick (replaces his D5 wash)
const K_KEEPER_AWAKE: float = 0.62
const K_KEEPER_ASLEEP: float = 0.30
const KEEPER_AWAKE_REACH: float = 200.0
const LIT_FADE: float = 0.25 ## how much of it goes where a light is already on the body (the shader also gates it per pixel: the screen's share of the art's light)
const KEY_LOW: float = 0.70 ## the lift at the feet (top of the body = 1)
const PROP_REACH: float = 96.0 ## px round the lifted foes a scenery prop's anchor is looked at as an occluder

static var on: bool = true
static var indoor: bool = false ## the place now (LxFoeLights sets it each frame)
static var gain: float = 1.0 ## captures compare strengths (k x gain, at most K_MAX)
const K_MAX: float = 0.95

var drawn: Dictionary = {} ## foe instance id -> k drawn this frame (tests read it)
var _bodies: Array[Array] = [] ## [foe, k]
var _occ: Array[Array] = [] ## [tex, dst, src, world xform]
var _restore: Node2D = null


func _init() -> void:
	if OS.get_cmdline_user_args().has("foeread=0"):
		on = false
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("key_low", KEY_LOW)
	material = m
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_restore = Node2D.new()
	_restore.name = "Occluders"
	_restore.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mr := ShaderMaterial.new()
	mr.shader = SHADER
	mr.set_shader_parameter("restore", true)
	_restore.material = mr
	_restore.draw.connect(_draw_occluders)
	add_child(_restore)


## A new frame: nothing queued (`in_doors`: the place is an interior).
func begin(in_doors: bool = false) -> void:
	if indoor != in_doors or not has_meta(&"lx_place_set"):
		indoor = in_doors
		set_meta(&"lx_place_set", true)
		(material as ShaderMaterial).set_shader_parameter("rim_recolour", RECOLOUR_IN if in_doors else RECOLOUR_OUT)
		(material as ShaderMaterial).set_shader_parameter("dark_share", DARK_SHARE_IN if in_doors else DARK_SHARE_OUT)
	_bodies.clear()
	_occ.clear()
	drawn.clear()
	LxKeepRead2.sunk.clear()
	queue_redraw()
	_restore.queue_redraw()


## How much of its rims `e` keeps (1 = all): less while its body reads (blind round 1: "the blue rims catch the eye
## first ... move contrast inward").
static func rim_k(e: LxEnemyBrain, moon: bool = false) -> float:
	if not on or KEEPERS.has(e.kind) or k_for(e) <= 0.0: # the Keeper keeps his own rims
		return 1.0
	return MOON_RIM_DIM if moon else (RIM_DIM_IN if indoor else RIM_DIM)


## The lift this foe takes in full dark (0 = none).
static func k_for(e: LxEnemyBrain) -> float:
	if KEEPERS.has(e.kind):
		if LxLightRefine.on:
			return 0.0 # D11 refine: the Keeper a silhouette on a readable floor (his rim and eye stay: LxFoeLights)
		var awake: bool = e.state != LxEnemyBrain.State.ROUTINE and e.state != LxEnemyBrain.State.RETURN \
				and e.global_position.distance_to(LxNightLightSources.player_pos()) <= KEEPER_AWAKE_REACH
		return K_KEEPER_AWAKE if awake else K_KEEPER_ASLEEP
	if e.is_boss and not BOSSES.has(e.kind) and not bool(e.get_meta(&"lx_foe_read", false)):
		return 0.0
	return float(K_KIND.get(e.kind, K_DEFAULT))


## Queues `e` (`lit` = 0..1, how much light is already on its body).
func add(e: LxEnemyBrain, lit: float) -> void:
	if LxKeepRead2.is_keeper(e) and LxKeepRead2.active(): # D11 KEEPREAD2: his body sunk under the floor's value instead
		var sk: float = LxKeepRead2.sink_k(e, lit)
		if sk >= 0.01:
			_bodies.append([e, sk, true])
			LxKeepRead2.sunk[e.get_instance_id()] = sk
		return
	if not on:
		return
	var k: float = k_for(e)
	if k <= 0.0:
		return
	k = minf(k * gain * (1.0 if indoor else OUT_GAIN), K_MAX)
	k *= 1.0 - LIT_FADE * clampf(lit, 0.0, 1.0)
	k *= clampf(float(e.get_meta(&"occl_a", 1.0)), 0.0, 1.0) # the see-through while Wick stands behind it
	k *= LxLitIslandFoes.look_k(e, "rim") # a lit island's dimmed foe
	if k < 0.01:
		return
	_bodies.append([e, k])
	drawn[e.get_instance_id()] = k


## After every foe is queued: draw order by depth, and what stands in front of them.
func finish(region: LxRegionLoader) -> void:
	if _bodies.is_empty():
		return
	_bodies.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Node2D).global_position.y < (b[0] as Node2D).global_position.y)
	var boxes: Array[Array] = [] # [world rect, feet y]
	for b: Array in _bodies:
		var e: LxEnemyBrain = b[0] as LxEnemyBrain
		var r: Rect2 = _rec_box(e)
		if r.size.x > 0.0:
			boxes.append([r, e.global_position.y])
	if boxes.is_empty():
		return
	var w: Node2D = Lx.player as Node2D if (Lx.player != null and is_instance_valid(Lx.player) and Lx.player is Node2D) else null
	if w != null and w.is_visible_in_tree() and w.has_meta(&"lx_rec_draws") \
			and Engine.get_process_frames() - int(w.get_meta(&"lx_rec_frame", -99)) <= 8: # one per tick, not per frame (120 Hz)
		var rec: Array = w.get_meta(&"lx_rec_draws") as Array
		if not rec.is_empty():
			_maybe_occluder(rec[rec.size() - 1] as Array, w.get_global_transform(), w.global_position.y, false, boxes, w)
	if region == null or not is_instance_valid(region):
		return
	var near: Rect2 = boxes[0][0] as Rect2
	for bx: Array in boxes:
		near = near.merge(bx[0] as Rect2)
	near = near.grow(PROP_REACH)
	for p: LxSceneryProp in region._scenery_props:
		if p == null or not is_instance_valid(p) or not near.has_point(p.global_position) or not p._valid or p._sheet == null \
				or p.layer_name == "ground" or not p.is_visible_in_tree():
			continue
		var en: Array = _prop_frame(p)
		if not en.is_empty():
			_maybe_occluder(en, p.get_global_transform(), p.global_position.y, p.layer_name != "sort", boxes, p)


func _maybe_occluder(en: Array, hx: Transform2D, y: float, always_front: bool, boxes: Array[Array], who: Node2D = null) -> void:
	if en.size() < 5 or not (en[0] is Texture2D):
		return
	var xf: Transform2D = hx * Transform2D(0.0, en[4] as Vector2, 0.0, en[3] as Vector2)
	var r: Rect2 = xf * (en[1] as Rect2)
	for bx: Array in boxes:
		if (always_front or y > float(bx[1])) and r.intersects(bx[0] as Rect2):
			_occ.append([en[0], en[1], en[2], xf, who, Transform2D(0.0, en[4] as Vector2, 0.0, en[3] as Vector2)])
			return


## A scenery prop's frame as a recorded draw: [tex, dst, src, origin, scale] in its own space.
static func _prop_frame(p: LxSceneryProp) -> Array:
	var sh: LxSpriteSheet = p._sheet
	if sh.tex == null or not sh.props.has(p.prop_key):
		return []
	var pinfo: Dictionary = sh.props[p.prop_key] as Dictionary
	var rects: Array = pinfo.get("rects", []) as Array
	if rects.is_empty():
		return []
	var ms_v: Variant = pinfo.get("ms", [])
	var idx: int = LxSpriteSheet._pick_frame(rects.size(), ms_v as Array if ms_v is Array else [], p._clock, bool(pinfo.get("loop", true)))
	var src: Rect2 = LxSpriteSheet._to_rect2(rects[idx])
	if src.size.x <= 0.0:
		return []
	var anchor: Vector2 = LxSpriteSheet._to_vec2(pinfo.get("anchor", null), sh.default_anchor)
	var off := Vector2(p._sway_px, 0.0)
	if p.flip_x:
		return [sh.tex, Rect2(-anchor, src.size), src, off, Vector2(-1.0, 1.0)]
	return [sh.tex, Rect2((off - anchor).round(), src.size), src, Vector2.ZERO, Vector2.ONE]


## The world box of what `e` drew this frame (its recorded frames' used parts).
static func _rec_box(e: LxEnemyBrain) -> Rect2:
	var rec: Variant = (e.get_meta(&"lx_rec_draws") if e.has_meta(&"lx_rec_draws") else null)
	if not (rec is Array):
		return Rect2()
	var out := Rect2()
	var hx: Transform2D = e.get_global_transform()
	for ev: Variant in rec as Array:
		var en: Array = ev as Array
		if en.size() < 5 or not (en[0] is Texture2D):
			continue
		var used: Rect2 = LxSpriteSheet.used_src(en[0] as Texture2D, en[2] as Rect2)
		if used.size.y <= 0.0:
			continue
		var dst: Rect2 = en[1] as Rect2
		var r: Rect2 = (hx * Transform2D(0.0, en[4] as Vector2, 0.0, en[3] as Vector2)) * Rect2(dst.position + used.position, used.size)
		out = r if out.size.x <= 0.0 else out.merge(r)
	return out


func _draw() -> void:
	for b: Array in _bodies:
		var e: LxEnemyBrain = b[0] as LxEnemyBrain
		if not is_instance_valid(e):
			continue
		var rec: Variant = (e.get_meta(&"lx_rec_draws") if e.has_meta(&"lx_rec_draws") else null)
		if not (rec is Array):
			continue
		var k: float = float(b[1])
		var sink: bool = b.size() > 2 # D11 KEEPREAD2: only his body, the last frame he drew (after-images come first)
		var hx: Transform2D = e.get_global_transform()
		for ev: Variant in ((rec as Array).slice(-1) if sink else rec as Array):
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
			var bot: float = minf(used.end.y, feet) if feet > top + 2.0 else used.end.y # nothing baked below the feet
			if bot <= top:
				continue
			var span: float = clampf((feet - top) / 256.0, 0.0, 1.0)
			draw_set_transform_matrix(hx * Transform2D(0.0, en[4] as Vector2, 0.0, en[3] as Vector2))
			draw_texture_rect_region(tex, Rect2(dst.position + Vector2(0.0, top), Vector2(dst.size.x, bot - top)),
				Rect2(src.position + Vector2(0.0, top), Vector2(src.size.x, bot - top)), Color(0.0 if sink else DETAIL, span, 1.0 if sink else 0.0, k))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_occluders() -> void:
	for o: Array in _occ:
		var who: Variant = o[4] # big screens A2: drawn back where it is drawn this frame (LxInterp), not where the tick saw it
		_restore.draw_set_transform_matrix((who as Node2D).get_global_transform() * (o[5] as Transform2D) if (LxInterpDraw.on() and is_instance_valid(who)) else o[3] as Transform2D)
		_restore.draw_texture_rect_region(o[0] as Texture2D, o[1] as Rect2, o[2] as Rect2)
	_restore.draw_set_transform_matrix(Transform2D.IDENTITY)
