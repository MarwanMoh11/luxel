class_name LxUiScale
extends RefCounted
## UI SCALE (WIDE LOOK round 2, docs/fullgame/hdlook/wide/round2/UI.md). With the wide look on, LxPresent draws the
## world on a 4x canvas the sharp fill magnifies 1.25 at 1080p (5 screen px per world px), so a UI drawn with the world
## was 5 screen px per UI px and could never be a whole 6 (classic's size). Here the screen-space layers numbered
## MIN_LAYER..MAX_LAYER (the HUD, menus, cards, prompts, skip marks, the objective line ...) draw ABOVE the fill pass
## (their `layer` + SHIFT; the pass moves to PASS_LAYER) at `px` canvas px per UI px, so every UI pixel is a whole
## number of screen pixels:
##   the sharp fill (1080p, 1440p, any odd window): the canvas is the window, so px is screen px per UI px (any whole n)
##   a whole stretch (4K: a 2x canvas stretched x5): px is whole canvas px, so the screen sees a multiple of 5 (10)
## The UI view (`view`, whole UI px) is the visible screen divided by px; the 320x180 layouts sit centred in it at
## `pad` and the HUD corner groups reach its edges (LxView.hud_left ...). LxView.size()/pad() keep the WORLD's view.
## Setting "ui_scale" (Options GRAPHICS, shown with the look on): 0 = AUTO, the largest scale a 320x180 layout fits
## (classic's size: 6 at 1080p, 8 at 1440p, 10 at 4K), n = n steps smaller (at least 3 screen px per UI px).
## Off (look off, phones, the arcade, no big canvas, a capture's tall view): `on()` is false and nothing changes.
## A screen layer that must stay with the world (magnified, the world's pixel size) opts out with the meta OPT_OUT.

const SETTING: String = "ui_scale"
const STEPS: int = 4 ## AUTO and up to three smaller sizes
const MIN_SCREEN_PX: int = 3
const MIN_LAYER: int = 10
const MAX_LAYER: int = 49 ## layers above (the arcade host 120, the fill pass) are never moved
const SHIFT: int = 70 ## 10..49 -> 80..119: above the pass, below the arcade host (120)
const PASS_LAYER_UI: int = 60
const PASS_LAYER_WORLD: int = 127 ## LxPresent's own number while the UI rides with the world
const ORIG: StringName = &"lx_ui_layer0"
const OPT_OUT: StringName = &"lx_world_scale"

## The visible screen in canvas px (after the fill pass), the UI view's top-left on the canvas, canvas px per UI px,
## window px per canvas px (a whole stretch), the UI view (whole UI px) and the 320x180 layout's place in it.
static var frame: Rect2 = Rect2(0.0, 0.0, 320.0, 180.0)
static var origin: Vector2 = Vector2.ZERO
static var px: int = 1
static var stretch: int = 1
static var view: Vector2 = Vector2(320.0, 180.0)
static var pad: Vector2 = Vector2.ZERO
## The sizes on offer here (canvas px per UI px, largest first) and the setting's step.
static var choices: Array[int] = []
static var step: int = 0

static var _on: bool = false
static var _seen: bool = false # what refresh() last computed from
static var _k_en: bool = false
static var _k_canvas: Vector2 = Vector2.ZERO
static var _k_margin: Vector2 = Vector2.ZERO
static var _k_scale: int = 0
static var _k_k: float = 0.0
static var _k_look: bool = false
static var _k_view: Vector2 = Vector2.ZERO
static var _k_ws: Vector2i = Vector2i.ZERO
static var _k_step: int = -1
static var _k_forced: int = 0
static var _k_arc: bool = false
static var _forced: int = -1 # tests / `-- ui_scale=N` (screen px per UI px); -1 = the setting


## The UI draws above the fill pass at its own whole scale now.
static func on() -> bool:
	refresh()
	return _on


## Recomputes from LxPresent / LxView when anything they hold changed (cheap otherwise).
static func refresh() -> void:
	var ws: Vector2i = win_px()
	var arc: bool = LxArcade.running()
	var vs: Vector2 = LxView.size()
	if _seen and _k_en == LxPresent.enabled and _k_canvas == LxPresent.canvas and _k_margin == LxPresent.margin \
			and _k_scale == LxPresent.scale and _k_k == LxPresent.k and _k_look == LxView.look and _k_view == vs \
			and _k_ws == ws and _k_step == step and _k_forced == _forced and _k_arc == arc:
		return # polled many times a frame (every HUD corner, screen_rect): no allocation on the unchanged path
	_seen = true
	_k_en = LxPresent.enabled; _k_canvas = LxPresent.canvas; _k_margin = LxPresent.margin; _k_scale = LxPresent.scale
	_k_k = LxPresent.k; _k_look = LxView.look; _k_view = vs; _k_ws = ws; _k_step = step; _k_forced = _forced; _k_arc = arc
	_on = LxView.look and LxPresent.enabled and not LxView.wide and not LxView.tall and not LxArcade.running()
	if not _on:
		frame = Rect2(Vector2.ZERO, LxView.size())
		origin = Vector2.ZERO
		px = 1
		stretch = 1
		view = LxView.size()
		pad = Vector2(LxView.pad(), LxView.pad_y())
		choices = []
		return
	var cv: Vector2 = LxPresent.canvas
	var vr := Rect2(LxPresent.margin, LxView.size() * float(LxPresent.scale))
	if LxPresent.k > 1.0005:
		vr = Rect2(magnify(vr.position), vr.size * LxPresent.k)
	vr = vr.intersection(Rect2(Vector2.ZERO, cv))
	var p0: Vector2 = vr.position.round()
	frame = Rect2(p0, vr.end.round() - p0)
	stretch = 1
	if LxPresent.k <= 1.0005 and ws.x > 0 and cv.x > 0.0:
		var s: float = minf(float(ws.x) / cv.x, float(ws.y) / cv.y)
		if absf(s - roundf(s)) < 0.01: stretch = maxi(1, roundi(s)) # a fractional stretch can't keep whole px anyway
	var fit: int = maxi(1, floori(minf(frame.size.x / LxView.BASE_W, frame.size.y / LxView.BASE_H) + 0.0001))
	choices = []
	for c: int in range(fit, 0, -1):
		if choices.size() >= STEPS or (c < fit and c * stretch < MIN_SCREEN_PX): break
		choices.append(c)
	px = choices[clampi(step, 0, choices.size() - 1)]
	if _forced > 0:
		px = maxi(1, _forced / stretch)
	view = (frame.size / float(px)).floor()
	origin = frame.position + ((frame.size - view * float(px)) * 0.5).floor()
	pad = ((view - Vector2(LxView.BASE_W, LxView.BASE_H)) * 0.5).floor()


## The window in screen px (a test's faked window first), as LxPresent sees it.
static func win_px() -> Vector2i:
	if LxView.sim_win_px != Vector2i.ZERO:
		return LxView.sim_win_px
	if LxPresent._arg_win != Vector2i.ZERO:
		return LxPresent._arg_win
	if DisplayServer.get_name() == "headless":
		return Vector2i.ZERO
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.root.size if (tree != null and tree.root != null) else Vector2i.ZERO


## Screen px per UI px now (what the Options row shows).
static func screen_px() -> int:
	refresh()
	return px * stretch if _on else 0


# ---- the setting ---------------------------------------------------------------------------------------------------

static func step_of(cfg: Dictionary) -> int:
	var raw: Variant = cfg.get(SETTING, 0)
	return clampi(int(raw), 0, STEPS - 1) if (raw is int or raw is float) else 0


## Applies the saved setting (LxDisplayOpts.apply): a relayout only when it changed.
static func apply_setting(cfg: Dictionary) -> void:
	var s: int = step_of(cfg)
	if s == step:
		return
	step = s
	LxPresent.relayout()


## `-- ui_scale=N` (screen px per UI px) for captures and checks; 0 = the setting again.
static func force_screen_px(n: int) -> void:
	_forced = n if n > 0 else -1
	LxPresent.relayout()


static func read_args() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("ui_scale=") and a.substr(9).is_valid_int():
			var n: int = a.substr(9).to_int()
			_forced = n if n > 0 else -1


# ---- the layers ----------------------------------------------------------------------------------------------------

## A screen-space UI layer: not world-following, not a layer that covers the canvas itself, numbered MIN..MAX_LAYER.
static func wants(l: CanvasLayer) -> bool:
	if l == null or l.follow_viewport_enabled or l is LxDarknessLayer or l is LxSoldFx:
		return false
	if l.has_meta(&"lx_cine_native") or l.has_meta(OPT_OUT):
		return false
	var n: int = int(l.get_meta(ORIG)) if l.has_meta(ORIG) else l.layer
	return n >= MIN_LAYER and n <= MAX_LAYER


## Draws `l` above the fill pass at the UI scale (LxPresent._scale_layer, with the layer's own base scale). False
## when `l` is not a UI layer or the UI scale is off: the layer is put back to its own number and the caller scales it
## with the world.
static func apply(l: CanvasLayer, base_scale: Vector2) -> bool:
	if not on() or not wants(l):
		restore(l)
		return false
	if not l.has_meta(ORIG):
		l.set_meta(ORIG, l.layer)
	l.layer = int(l.get_meta(ORIG)) + SHIFT
	l.scale = base_scale * float(px)
	l.offset = layer_offset()
	return true


## Back to its own layer number (the UI scale turned off).
static func restore(l: CanvasLayer) -> void:
	if l != null and l.has_meta(ORIG):
		l.layer = int(l.get_meta(ORIG))
		l.remove_meta(ORIG)


## Where a UI layer's (0, 0) sits on the canvas: the 320x180 layout centred in the UI view.
static func layer_offset() -> Vector2:
	return origin + pad * float(px)


## `l` is drawn above the fill pass at the UI scale right now.
static func is_ui_layer(l: CanvasLayer) -> bool:
	return l != null and l.has_meta(ORIG) and _on


## The CanvasLayer a canvas item draws in (null: the root canvas).
static func layer_of(ci: CanvasItem) -> CanvasLayer:
	return ci.get_canvas_layer_node() if (ci != null and ci.is_inside_tree()) else null


## `ci` draws in a UI layer right now.
static func in_ui(ci: CanvasItem) -> bool:
	return on() and is_ui_layer(layer_of(ci))


## The fill pass's layer: under the UI layers while the UI scale is on, else LxPresent's own top layer.
static func pass_layer() -> int:
	return PASS_LAYER_UI if on() else PASS_LAYER_WORLD


# ---- points ----------------------------------------------------------------------------------------------------------

## A drawn-canvas point (before the fill pass) as the window shows it (after: magnified about the canvas centre).
static func magnify(p: Vector2) -> Vector2:
	if LxPresent.k <= 1.0005:
		return p
	var c: Vector2 = LxPresent.canvas * 0.5
	return c + (p - c) * LxPresent.k


## The transform that puts a re-pushed (un-magnified) pointer event back where the window shows it.
static func magnify_xf() -> Transform2D:
	var k: float = LxPresent.k
	var c: Vector2 = LxPresent.canvas * 0.5
	return Transform2D(0.0, Vector2(k, k), 0.0, c - c * k)
