class_name LxTellPix
extends Node2D
## PIXTELLS (2026-12-17, DEMO_STANDARDS section 6): the danger shapes on the GAME pixel grid on every canvas size.
## With the big canvas on (LxPresent: the world drawn at `scale` canvas px per game px) LxTellPaint's primitives would
## rasterise at screen resolution: 1-screen-px hairlines and smooth polygon edges, "very high-definition straight
## lines" next to the pixel-art sprites (Marwan, 2026-12-17). So an overlay whose world is drawn bigger than its game
## pixels paints into this node instead: it lives in a SubViewport one texel per game pixel, whose canvas is the world
## moved by a whole-pixel origin, so every row and edge steps exactly as on the classic 320x180 canvas (`-- hires=0`).
## The overlay then draws that texture over the same world rect (nearest, premultiplied), so it rides with the world
## like the floor tiles: no shimmer while the camera glides. Classic canvas: never made, the overlay paints itself.
## Drawing only: no timer, hitbox or hit is read here.

const MARGIN: int = 8 ## game px kept round the view, so a camera step between two redraws never shows an edge
const MAX_PX: int = 2048 ## a sane cap on the texture's side (a cutscene's wide shot is ~1.6x the view)

var src: LxTellOverlay = null
var vp: SubViewport = null
var origin: Vector2i = Vector2i.ZERO ## the texture's top-left, whole world px
var px: Vector2i = Vector2i.ZERO ## its size in game px

static var _premult: CanvasItemMaterial = null
static var off: bool = OS.get_cmdline_user_args().has("pixtells=0") ## `-- pixtells=0`: the screen-resolution shapes (A/B)


## Whether `ci`'s world is drawn bigger than its game pixels (the big canvas or a cutscene's zoom).
static func wanted(ci: CanvasItem) -> bool:
	if off or ci == null or not ci.is_inside_tree():
		return false
	var v: Viewport = ci.get_viewport()
	return v != null and absf(v.get_canvas_transform().get_scale().x) > 1.0005


## The display material of the overlay showing the texture: rows were blended onto a clear target, so the texture
## holds premultiplied colour; drawn premultiplied it lands exactly as the same rows drawn straight onto the world.
static func premult() -> CanvasItemMaterial:
	if _premult == null:
		_premult = CanvasItemMaterial.new()
		_premult.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	return _premult


## A painter (in its own SubViewport) under `o`. Call outside a draw (it adds nodes).
static func make(o: LxTellOverlay) -> LxTellPix:
	var v := SubViewport.new()
	v.name = "TellPix"
	v.transparent_bg = true
	v.disable_3d = true
	v.gui_disable_input = true
	v.handle_input_locally = false
	v.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.size = Vector2i(4, 4)
	var p := LxTellPix.new()
	p.name = "Painter"
	p.src = o
	p.vp = v
	v.add_child(p)
	o.add_child(v)
	return p


## The world rect the overlay's viewport shows, as whole game px with MARGIN round it. True when it moved or resized
## (the texture must be repainted and redrawn there).
func where(o: CanvasItem) -> Array:
	var v: Viewport = o.get_viewport()
	var view: Rect2 = v.get_canvas_transform().affine_inverse() * LxPresent.veil_rect(v, v.get_visible_rect().size) # PERF: the seen view only
	var o0: Vector2i = Vector2i(floori(view.position.x), floori(view.position.y)) - Vector2i(MARGIN, MARGIN)
	var sz: Vector2i = Vector2i(ceili(view.end.x), ceili(view.end.y)) + Vector2i(MARGIN, MARGIN) - o0
	sz = Vector2i(clampi(sz.x, 4, MAX_PX), clampi(sz.y, 4, MAX_PX))
	return [o0, sz]


## Lays the texture over the view now; true when it moved.
func track(o: CanvasItem) -> bool:
	var w: Array = where(o)
	var o0: Vector2i = w[0] as Vector2i
	var sz: Vector2i = w[1] as Vector2i
	if o0 == origin and sz == px:
		return false
	origin = o0
	if sz != px:
		px = sz
		vp.size = sz
	vp.canvas_transform = Transform2D(0.0, Vector2.ONE, 0.0, -Vector2(o0))
	return true


func rect() -> Rect2:
	return Rect2(Vector2(origin), Vector2(px))


func _draw() -> void:
	if src != null and is_instance_valid(src):
		src.paint_into(self)
