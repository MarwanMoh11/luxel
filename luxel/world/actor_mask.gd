class_name LxActorMask
extends SubViewport
## PANTRY_WHEEL round 4 (2026-12-17, docs/fullgame/compete/work/PANTRY_WHEEL.md): the actor mask the Bell Isle light
## shaders read (darkness_composite / darkness_refine, act_floor). One texel per world pixel over the view; every
## actor's last drawn frame (Wick, each live foe and boss, Pip) is written flat into it, its opaque pixels carrying
## that actor's feet row, front actors last. A shader pixel on the mask is lit as the floor point under it at those
## feet, so nobody standing in front of a wall takes the wall's dark tone above the tile line.
## Frames come from LxSpriteSheet's per-canvas record (meta lx_rec_draws); an actor drawn only in code (Pip) is
## written as its body box. A foe opts out with meta lx_actor_light = false. What the world draws in front of an actor
## (a scenery prop or a toy whose foot is further down the screen, an over-layer prop) is written after it as an eraser,
## from its own frame, so a hanging bell in front of Wick keeps its own light.

const SHADER: Shader = preload("res://luxel/world/actor_mask.gdshader")
const PIP_BOX: Rect2 = Rect2(-2.0, -6.0, 5.0, 6.0) ## Pip's opaque body about its node (firefly_draw _draw_body). The old
## 12 x 12 box ran past his drawn pixels and showed as a lit square round him everywhere (Marwan, 2026-12-18).
const PIP_FEET: float = 10.0 ## Pip hovers about this far over the ground it is over

var origin: Vector2 = Vector2.ZERO ## world point of the mask's top-left texel this frame
var drawn: int = 0 ## actors written this frame (checks)
var _pen: Node2D = null
var _actors: Array[Array] = [] ## [node, sort y, entries | Rect2, eraser]


func _init() -> void:
	name = "ActorMask"
	transparent_bg = true
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	size = Vector2i(322, 182)
	_pen = Node2D.new()
	_pen.name = "Pen"
	var m := ShaderMaterial.new()
	m.shader = SHADER
	_pen.material = m
	add_child(_pen)
	_pen.draw.connect(_draw_pen)


## Collects this frame's actors over the view (world rect `view`) and redraws the mask.
func refresh(view: Rect2) -> void:
	origin = view.position.floor() - Vector2.ONE
	var want := Vector2i(int(ceilf(view.size.x)) + 2, int(ceilf(view.size.y)) + 2)
	if size != want:
		size = want
	_actors.clear()
	var area := Rect2(origin, Vector2(want)).grow(96.0)
	_take(Lx.player, area)
	if Lx.world != null and is_instance_valid(Lx.world) and Lx.world.has_method("get_enemies"):
		for e: Variant in (Lx.world.call("get_enemies") as Array):
			var en: LxEnemyBrain = e as LxEnemyBrain
			if en != null and is_instance_valid(en) and en.is_alive() and not (en.get_meta(&"lx_actor_light", true) == false):
				_take(en, area)
	var pip: Node2D = Lx.companion as Node2D if (Lx.companion != null and is_instance_valid(Lx.companion) and Lx.companion is Node2D) else null
	if pip != null and pip.is_visible_in_tree() and area.has_point(pip.global_position):
		_actors.append([pip, pip.global_position.y + PIP_FEET, Rect2(pip.global_position + PIP_BOX.position, PIP_BOX.size), false])
	_take_floor_lit(area)
	if not _actors.is_empty():
		_take_occluders(area)
	_actors.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) < float(b[1]))
	drawn = _actors.size()
	_pen.queue_redraw()


func _take(n: Object, area: Rect2) -> void:
	if n == null or not is_instance_valid(n) or not (n is Node2D):
		return
	var nd: Node2D = n as Node2D
	if not nd.is_visible_in_tree() or not area.has_point(nd.global_position):
		return
	if not nd.has_meta(&"lx_rec_draws"):
		nd.set_meta(&"lx_rec_draws", []) # its next draw records its frame (LxSpriteSheet._rec_draw)
		nd.queue_redraw()
		return
	var rec: Array = nd.get_meta(&"lx_rec_draws") as Array
	if not rec.is_empty():
		_actors.append([nd, nd.global_position.y, rec.duplicate(), false])


## Props and toys that may be drawn over an actor: scenery props (frame from their sheet) and toys (their recorded
## draw_prop frames; z under 0 = on the wall, never in front). Only near an actor's box.
func _take_occluders(area: Rect2) -> void:
	var boxes: Array[Rect2] = []
	for a: Array in _actors:
		var p: Vector2 = (a[0] as Node2D).global_position
		boxes.append(Rect2(p + Vector2(-40.0, -96.0), Vector2(80.0, 100.0)))
	var reg: LxRegionLoader = Lx.world as LxRegionLoader
	if reg == null or not is_instance_valid(reg):
		return
	for p: LxSceneryProp in reg._scenery_props:
		if p == null or not is_instance_valid(p) or not p._valid or p._sheet == null or p.layer_name == "ground" \
				or not p.is_visible_in_tree() or not area.has_point(p.global_position) or not _near(p.global_position, boxes):
			continue
		var fr: Array = LxFoeRead._prop_frame(p)
		if not fr.is_empty():
			_actors.append([p, INF if p.layer_name == "over" else p.global_position.y, [fr], true])
	for it: Variant in reg.get_interactables():
		var n: Node2D = it as Node2D
		if n == null or not is_instance_valid(n) or n.z_index < 0 or not n.is_visible_in_tree() \
				or not area.has_point(n.global_position) or not _near(n.global_position, boxes) or n.has_method(&"actor_light_rects"):
			continue
		if not n.has_meta(&"lx_rec_draws"):
			n.set_meta(&"lx_rec_draws", [])
			n.queue_redraw()
			continue
		var rec: Array = n.get_meta(&"lx_rec_draws") as Array
		if not rec.is_empty():
			_actors.append([n, n.global_position.y, rec.duplicate(), true])
		elif n.has_method("get_draw_rect"): # drawn in code: its art box
			var dr: Rect2 = n.call("get_draw_rect") as Rect2
			if dr.size.x > 0.0 and dr.size.y > 0.0:
				_actors.append([n, n.global_position.y, Rect2(n.global_position + dr.position, dr.size), true])


## Standing toys drawn in code that ask to be lit as the floor at their foot (a lantern holder's post against a wall):
## actor_light_rects() gives their solid shapes in world coords, actor_light_feet() the floor row (JAMFIX, 2026-12-17).
## Written as actors with those feet, so one in front of Wick also covers him.
func _take_floor_lit(area: Rect2) -> void:
	var reg: LxRegionLoader = Lx.world as LxRegionLoader
	if reg == null or not is_instance_valid(reg):
		return
	for it: Variant in reg.get_interactables():
		var n: Node2D = it as Node2D
		if n == null or not is_instance_valid(n) or not n.has_method(&"actor_light_rects") or not area.has_point(n.global_position):
			continue
		var rects: Array = n.call(&"actor_light_rects") as Array
		if not rects.is_empty():
			_actors.append([n, float(n.call(&"actor_light_feet")), rects, false])


static func _near(p: Vector2, boxes: Array[Rect2]) -> bool:
	for b: Rect2 in boxes:
		if b.grow(48.0).has_point(p):
			return true
	return false


func _draw_pen() -> void:
	for a: Array in _actors:
		var f: int = 0 if bool(a[3]) else clampi(roundi(float(a[1]) - origin.y), 0, 65535)
		var c := Color(float(f & 255) / 255.0, float(f >> 8) / 255.0, 1.0 if bool(a[3]) else 0.0, 1.0)
		if a[2] is Rect2:
			_pen.draw_set_transform(-origin, 0.0, Vector2.ONE)
			_pen.draw_rect(a[2] as Rect2, c)
			continue
		if not (a[2] as Array).is_empty() and (a[2] as Array)[0] is Rect2: # world rects (_take_floor_lit)
			_pen.draw_set_transform(-origin, 0.0, Vector2.ONE)
			for r: Variant in (a[2] as Array):
				_pen.draw_rect(r as Rect2, c)
			continue
		if not is_instance_valid(a[0]): # freed since refresh (a room loaded from a physics callback)
			continue
		var gx: Transform2D = Transform2D(0.0, -origin) * (a[0] as Node2D).get_global_transform()
		for e: Variant in (a[2] as Array):
			var en: Array = e as Array
			if en == null or en.size() < 5 or not (en[0] is Texture2D):
				continue
			var rot: float = float(en[5]) if en.size() > 5 else 0.0
			_pen.draw_set_transform_matrix(gx * Transform2D(rot, en[4] as Vector2, 0.0, en[3] as Vector2))
			_pen.draw_texture_rect_region(en[0] as Texture2D, en[1] as Rect2, en[2] as Rect2, c)
	_pen.draw_set_transform_matrix(Transform2D.IDENTITY)
