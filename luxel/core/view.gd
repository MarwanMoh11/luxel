class_name LxView
extends RefCounted
## The visible view in game pixels. Desktop and web: always 320x180 (integer scale, keep aspect).
## Wide mode (phones and tablets, or `-- wide` on desktop): the height stays 180 and the width grows with
## the screen's aspect (2868x1320 -> 391), capped at MAX_W; narrower screens keep 320 and letterbox.
## The 320-wide menus sit centred, pad() px in from each side; the HUD and touch controls use the real
## edges, kept inside the device's safe area (safe_l/safe_r/safe_t/safe_b, in view pixels).

const BASE_W := 320.0
const BASE_H := 180.0
const MAX_W := 400

static var wide: bool = false
static var w: float = 320.0
static var safe_l: float = 0.0
static var safe_r: float = 0.0
static var safe_t: float = 0.0
static var safe_b: float = 0.0
## Tests: a fake safe area in screen pixels (Rect2i()) = use the real one.
static var sim_safe_px: Rect2i = Rect2i()
## Tests: a fake window size in screen pixels (ZERO = the real window), e.g. an iPhone's 2868x1320.
static var sim_win_px: Vector2i = Vector2i.ZERO
## While a cutscene draws the canvas S times bigger (LxCinematic), screen layers are scaled by S: S here, else 1.
static var layer_k: float = 1.0
static var _hooked: bool = false
static var _last_pad: float = 0.0
static var _last_win: Vector2i = Vector2i.ZERO
static var _last_safe: Rect2i = Rect2i()


static func width() -> float:
	return w


static func size() -> Vector2:
	return Vector2(w, BASE_H)


static func half() -> Vector2:
	return Vector2(w * 0.5, BASE_H * 0.5)


## How far a centred 320-wide layout sits in from the left edge (whole pixels).
static func pad() -> float:
	return floorf((w - BASE_W) * 0.5)


## The whole visible screen in `ci`'s local coordinates (works in CanvasLayers with an offset and in the world).
static func screen_rect(ci: CanvasItem) -> Rect2:
	if ci == null or not ci.is_inside_tree():
		return Rect2(0.0, 0.0, w, BASE_H)
	var t: Transform2D = ci.get_global_transform_with_canvas()
	var sc: Vector2 = t.get_scale().abs()
	var tl: Vector2 = t.affine_inverse() * Vector2.ZERO
	# the canvas is (w, 180) * layer_k; in this node's units that is / its scale (1 outside a cutscene)
	return Rect2(tl, Vector2(w, BASE_H) * layer_k / Vector2(maxf(0.001, sc.x), maxf(0.001, sc.y)))


## HUD corner groups, as x shifts inside the centred UI layer: left-anchored elements move by hud_left(),
## right-anchored ones by hud_right(), so they sit at the real (safe) screen edges. 0 on desktop.
static func hud_left() -> float:
	return safe_l - pad()


static func hud_right() -> float:
	return (w - BASE_W - pad()) - safe_r


## The real screen's left and right edges in `ci`'s local x (0 and 320 on desktop).
static func left_x(ci: CanvasItem) -> float:
	return screen_rect(ci).position.x


static func right_x(ci: CanvasItem) -> float:
	return screen_rect(ci).end.x


## A full-width horizontal band at `y` (height `h`) in `ci`'s local coordinates.
static func hstrip(ci: CanvasItem, y: float, h: float) -> Rect2:
	var sr: Rect2 = screen_rect(ci)
	return Rect2(sr.position.x, y, sr.size.x, h)


## An input event moved into a layout that sits `dx` px right of the screen origin.
static func shift_event(ev: InputEvent, dx: float) -> InputEvent:
	if dx == 0.0:
		return ev
	return ev.xformed_by(Transform2D(0.0, Vector2(-dx, 0.0)))


## Whether wide mode should be on for this run: mobile builds, or `-- wide` on desktop.
static func wanted() -> bool:
	return OS.has_feature("mobile") or OS.get_cmdline_user_args().has("wide")


## Turns wide mode on for `win` (the root window). Desktop builds never call this without `-- wide`.
static func enable(win: Window) -> void:
	if win == null:
		return
	wide = true
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	win.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	_last_win = Vector2i.ZERO
	refresh(win)


## Back to the desktop 320x180 mode (tests).
static func disable(win: Window) -> void:
	wide = false
	w = BASE_W
	safe_l = 0.0; safe_r = 0.0; safe_t = 0.0; safe_b = 0.0
	if win != null:
		win.content_scale_size = Vector2i(320, 180)
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		win.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
		for n: Node in win.find_children("*", "CanvasLayer", true, false):
			if not ((n as CanvasLayer).follow_viewport_enabled or n is LxDarknessLayer or n is LxSoldFx):
				(n as CanvasLayer).offset.x = 0.0
	_last_pad = 0.0
	_last_win = Vector2i.ZERO


## Polled every frame (resizes and rotations); cheap when nothing changed.
static func refresh(win: Window) -> void:
	if not wide or win == null:
		return
	var ws: Vector2i = sim_win_px if sim_win_px != Vector2i.ZERO else win.size
	var safe: Rect2i = sim_safe_px
	if safe.size == Vector2i.ZERO and OS.has_feature("mobile"):
		safe = DisplayServer.get_display_safe_area()
	if not _hooked and win.is_inside_tree():
		_hooked = true
		win.get_tree().node_added.connect(func(n: Node) -> void:
			if n is CanvasLayer: (func() -> void: centre_layer(n as CanvasLayer)).call_deferred())
		_last_pad = -1.0
	if ws != _last_win or safe != _last_safe:
		_last_win = ws
		_last_safe = safe
		apply_size(win, ws, safe)
	if pad() != _last_pad and win.is_inside_tree():
		_last_pad = pad()
		for n: Node in win.find_children("*", "CanvasLayer", true, false):
			centre_layer(n as CanvasLayer)


## Wide mode: a screen-space layer drawn for 320x180 sits centred (pad() px in). Layers that cover the real
## view themselves (the darkness veil, the sold-settings post pass, world-following layers) stay at 0.
static func centre_layer(l: CanvasLayer) -> void:
	if not wide or l == null or not is_instance_valid(l) or l.follow_viewport_enabled:
		return
	if l is LxDarknessLayer or l is LxSoldFx or l.has_meta(&"lx_cine_native"): # these cover the real view themselves
		return
	l.offset.x = pad() * layer_k


static func apply_size(win: Window, ws: Vector2i, safe: Rect2i) -> void:
	# even widths keep the camera centre and the centred 320 layout on whole pixels (2868x1320 -> 392)
	var target: int = clampi(roundi(BASE_H * float(ws.x) / maxf(1.0, float(ws.y)) * 0.5) * 2, int(BASE_W), MAX_W)
	if win != null and win.content_scale_size != Vector2i(target, 180):
		win.content_scale_size = Vector2i(target, 180)
	w = float(target)
	safe_l = 0.0; safe_r = 0.0; safe_t = 0.0; safe_b = 0.0
	if safe.size == Vector2i.ZERO or ws.x <= 0 or ws.y <= 0:
		return
	var sc: float = minf(float(ws.x) / w, float(ws.y) / BASE_H)
	var off: Vector2 = (Vector2(ws) - Vector2(w, BASE_H) * sc) * 0.5
	var win_pos: Vector2 = Vector2.ZERO # the phone window fills the screen; sim_safe_px is window-relative
	safe_l = maxf(0.0, ceilf((float(safe.position.x) - win_pos.x - off.x) / sc))
	safe_t = maxf(0.0, ceilf((float(safe.position.y) - win_pos.y - off.y) / sc))
	safe_r = maxf(0.0, ceilf((win_pos.x + off.x + w * sc - float(safe.end.x)) / sc))
	safe_b = maxf(0.0, ceilf((win_pos.y + off.y + BASE_H * sc - float(safe.end.y)) / sc))
	safe_l = minf(safe_l, 40.0); safe_r = minf(safe_r, 40.0)
	safe_t = minf(safe_t, 20.0); safe_b = minf(safe_b, 20.0)
