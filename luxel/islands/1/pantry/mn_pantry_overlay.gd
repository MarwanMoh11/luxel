class_name LxMnPantryOverlay
extends Node2D
## The portrait safe's glow layer (1:manor_r3, D4M "Portrait safe redesign"): a world overlay above the darkness
## (CanvasLayer 6, named GazeOverlay so the capture tools keep it) for what must read in the unlit pantry: the wheel, the
## tumbler studs, the latch seam and the moon in the lock bonnet. It is never painted over a body: Wick's drawn box,
## Pip's and the drawn shapes of live foes near it are cut out (tell_clip.gdshader, the tell overlay's cut-out), so
## whoever stands at the wall stands in front of the contraption, as its sprite (z -1) already does.
## The owner calls refresh() from its tick; the overlay draws in world (canvas) coordinates.

const CLIP_SHADER: Shader = preload("res://luxel/enemies/tell_clip.gdshader")
const MAX_BOXES: int = 32
const PIP_BOX: Rect2 = Rect2(-6.0, -7.0, 12.0, 12.0)
const NEAR: float = 32.0

var area: Rect2 = Rect2() ## the world rect the owner draws in: only bodies near it are cut out
var boxes: Array[Rect2] = [] ## this frame's cut-out boxes (world), for checks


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


## Recomputes the cut-out under every body near `area` and redraws.
func refresh(show: bool) -> void:
	visible = show
	boxes.clear()
	if show:
		var near: Rect2 = area.grow(NEAR)
		var w: Node = Lx.player
		if w is Node2D and is_instance_valid(w):
			var wb: Rect2 = wick_box((w as Node2D).global_position)
			if wb.intersects(near):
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
	return true
