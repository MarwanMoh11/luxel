class_name LxMnPantryOverlay
extends Node2D
## The portrait safe's glow layer (1:manor_r3, D4M "Portrait safe redesign"): a world overlay above the darkness
## (CanvasLayer 6, named GazeOverlay so the capture tools keep it) for what must read in the unlit pantry: the wheel, the
## tumbler studs, the latch seam and the moon in the lock bonnet. It is never painted over a body: Wick's drawn box,
## Pip's and the drawn shapes of live foes near it are cut out (tell_clip.gdshader, the tell overlay's cut-out), so
## whoever stands at the wall stands in front of the contraption, as its sprite (z -1) already does.
## The owner calls refresh() from its tick; the overlay draws in world (canvas) coordinates.

const CLIP_SHADER: Shader = preload("res://luxel/islands/1/pantry/mn_pantry_clip.gdshader") # tell_clip + Wick's exact frame
const MAX_BOXES: int = 32
const PIP_BOX: Rect2 = Rect2(-6.0, -7.0, 12.0, 12.0)
const NEAR: float = 32.0

var area: Rect2 = Rect2() ## the world rect the owner draws in: only bodies near it are cut out
var boxes: Array[Rect2] = [] ## this frame's cut-out boxes (world), for checks
## Still things the overlay is never painted over either (world rects: the portrait, the cupboards, the bell...), set
## by the owner. Round 2 (Marwan, 2026-12-17: the danger band "should not be infront of the sprite ... and the paintings"):
## the eye's danger layer lies under every sprite, painting and prop as well as every body.
var statics: Array[Rect2] = []
## Cut bodies to their silhouettes (three stacked boxes for Wick, the hurt shapes for foes) rather than one box, so a
## floor wash shows round them instead of a rectangular hole (the eye's danger layer).
var silhouette: bool = false
## Round 3: Wick is cut out by his exact drawn frame (mn_pantry_clip.gdshader, LxActorLight's record) when there is one;
## the box / three boxes only before his first recorded draw. Checks read it.
var exact_wick: bool = false


static func make(owner: Node, area_rect: Rect2, draw_cb: Callable) -> LxMnPantryOverlay:
	var cl := CanvasLayer.new()
	cl.name = "GazeOverlay"
	cl.layer = 6
	cl.follow_viewport_enabled = true
	owner.add_child(cl)
	var o := LxMnPantryOverlay.new()
	o.area = area_rect
	o.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = CLIP_SHADER
	o.material = m
	cl.add_child(o)
	o.draw.connect(draw_cb)
	return o


## Wick's drawn box about his feet (the tell overlay's), grown a pixel at the sides and feet (its top already clears his
## antennae: the nearest spot he can turn the wheel from puts it at y 62, just under the tumbler studs).
static func wick_box(feet: Vector2) -> Rect2:
	return Rect2(feet + LxTellFx.WICK_BOX.position, LxTellFx.WICK_BOX.size).grow_individual(1.0, 0.0, 1.0, 1.0)


## Wick's body as three stacked boxes about his feet (wings and lantern mid-height, head and feet narrower).
static func wick_shape(feet: Vector2) -> Array[Rect2]:
	return [Rect2(feet + Vector2(-7.0, -23.0), Vector2(14.0, 7.0)), Rect2(feet + Vector2(-12.0, -16.0), Vector2(24.0, 12.0)),
		Rect2(feet + Vector2(-8.0, -4.0), Vector2(16.0, 7.0))]


## Recomputes the cut-out under every body near `area` and redraws.
func refresh(show: bool) -> void:
	visible = show
	boxes.clear()
	if show:
		var near: Rect2 = area.grow(NEAR)
		for r: Rect2 in statics:
			if boxes.size() < MAX_BOXES - 8 and r.intersects(near):
				boxes.append(r)
		var w: Node = Lx.player
		var mat0: ShaderMaterial = material as ShaderMaterial
		exact_wick = LxActorLight.send(mat0) if mat0 != null else false
		if w is Node2D and is_instance_valid(w) and not exact_wick:
			var wb: Rect2 = wick_box((w as Node2D).global_position)
			if wb.intersects(near):
				if silhouette:
					boxes.append_array(wick_shape((w as Node2D).global_position))
				else:
					boxes.append(wb)
		var pip: Node = Lx.companion
		if pip is Node2D and is_instance_valid(pip) and (pip as Node2D).is_visible_in_tree():
			var pb := Rect2((pip as Node2D).global_position + PIP_BOX.position, PIP_BOX.size)
			if pb.intersects(near):
				boxes.append(pb)
		var reg: Node = Lx.world
		if reg != null and is_instance_valid(reg) and reg.has_method("get_enemies"):
			for e: Variant in (reg.call("get_enemies") as Array):
				var en: LxEnemyBrain = e as LxEnemyBrain
				if en == null or not is_instance_valid(en) or not en.is_alive():
					continue
				for r: Rect2 in LxHurtShape.boxes(en):
					if boxes.size() < MAX_BOXES and r.grow(1.0).intersects(near):
						boxes.append(r.grow(1.0))
	var mat: ShaderMaterial = material as ShaderMaterial
	if mat != null:
		if not show:
			mat.set_shader_parameter("act_on", false)
		mat.set_shader_parameter("box_count", boxes.size())
		if not boxes.is_empty():
			var pk := PackedVector4Array()
			for b: Rect2 in boxes:
				pk.append(Vector4(b.position.x, b.position.y, b.size.x, b.size.y))
			pk.resize(MAX_BOXES)
			mat.set_shader_parameter("boxes", pk)
	queue_redraw()


## True when world point p is drawn this frame (not under a body).
func shows(p: Vector2) -> bool:
	for b: Rect2 in boxes:
		if b.has_point(p):
			return false
	return not (exact_wick and on_wick(p))


## True when world point p is an opaque pixel of Wick's last drawn frame.
static func on_wick(p: Vector2) -> bool:
	var e: Array = LxActorLight._entry()
	if e.is_empty():
		return false
	var w: Node2D = Lx.player as Node2D
	var rot: float = float(e[5]) if e.size() > 5 else 0.0
	var xf: Transform2D = w.get_global_transform() * Transform2D(rot, e[4] as Vector2, 0.0, e[3] as Vector2)
	var l: Vector2 = xf.affine_inverse() * (p.floor() + Vector2(0.5, 0.5)) - (e[1] as Rect2).position
	var dst: Rect2 = e[1] as Rect2
	if l.x < 0.0 or l.y < 0.0 or l.x >= dst.size.x or l.y >= dst.size.y:
		return false
	var t: Texture2D = e[0] as Texture2D
	var tp: String = LxHdArt.src_path(t) # a wide-look twin reads its 1x original
	if not LxSpriteSheet._img_cache.has(tp):
		LxSpriteSheet._img_cache[tp] = LxSpriteSheet._source_image(t)
	var img: Image = LxSpriteSheet._img_cache[tp] as Image
	var px: Vector2i = Vector2i(((e[2] as Rect2).position + l).floor())
	return img != null and Rect2i(Vector2i.ZERO, img.get_size()).has_point(px) and img.get_pixelv(px).a > 0.5


## The drawn rects (world) of every still sprite over the aisle: the room's scenery props (frame and anchor from their
## sheet's json) and every interactable that reports its art (the portrait safe, the bell).
static func still_sprites(region: Node, area: Rect2, skip: Object = null) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if region == null or not is_instance_valid(region):
		return out
	var metas: Dictionary = {}
	var stack: Array[Node] = [region]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch: Node in n.get_children():
			stack.append(ch)
		var sp: LxSceneryProp = n as LxSceneryProp
		if sp == null:
			continue
		if not metas.has(sp.sheet_name):
			var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://luxel/art/props/%s.json" % sp.sheet_name))
			metas[sp.sheet_name] = ((j as Dictionary).get("props", {}) as Dictionary) if j is Dictionary else {}
		var pm: Dictionary = (metas[sp.sheet_name] as Dictionary).get(sp.prop_key, {}) as Dictionary
		if pm.is_empty():
			continue
		var fr: Array = pm.get("frame", [0, 0]) as Array
		var an: Array = pm.get("anchor", [0, 0]) as Array
		var r := Rect2(sp.global_position - Vector2(float(an[0]), float(an[1])), Vector2(float(fr[0]), float(fr[1])))
		if r.intersects(area):
			out.append(r)
	if region.has_method("get_interactables"):
		for it: Variant in (region.call("get_interactables") as Array):
			if it == skip or not (it is Node2D) or not (it as Object).has_method("get_draw_rect"):
				continue
			var dr: Rect2 = (it as Object).call("get_draw_rect") as Rect2
			if dr.size.x > 0.0 and dr.size.y > 0.0:
				var wr := Rect2((it as Node2D).global_position + dr.position, dr.size)
				if wr.intersects(area):
					out.append(wr)
	return out
