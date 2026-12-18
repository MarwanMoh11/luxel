class_name LxView
extends RefCounted
## The visible view in game pixels. Desktop and web: always 320x180 (integer scale, keep aspect).
## Wide mode (phones and tablets, or `-- wide` on desktop): the height stays 180 and the width grows with
## the screen's aspect (2868x1320 -> 391), capped at MAX_W; narrower screens keep 320 and letterbox.
## The 320-wide menus sit centred, pad() px in from each side; the HUD and touch controls use the real
## edges, kept inside the device's safe area (safe_l/safe_r/safe_t/safe_b, in view pixels).
## Wide look (LxWideLook, desktop; `look`): the view is 384x216 (more width or height on other screen shapes:
## LxWideLook.view_for), the 320x180 layouts sit centred on both axes (pad(), pad_y()), the HUD corner groups use hud_left/
## hud_right/hud_top/hud_bottom, and bands that touch the layout's top or bottom edge reach the real edge (hstrip).

const BASE_W := 320.0
const BASE_H := 180.0
const MAX_W := 400

static var wide: bool = false
## The wide look's view (LxWideLook): w x h = 384x216 on 16:9, everything centred on both axes.
static var look: bool = false
static var w: float = 320.0
## Capture-only tall view (`-- tall=270x480`, marketing shorts): a fixed W x H view, no wide-mode centring. Never
## set without that arg, so desktop, web, wide and phone runs keep h = 180.
static var tall: bool = false
static var h: float = BASE_H
static var safe_l: float = 0.0
static var safe_r: float = 0.0
static var safe_t: float = 0.0
static var safe_b: float = 0.0
## Tests: a fake safe area in screen pixels (Rect2i()) = use the real one.
static var sim_safe_px: Rect2i = Rect2i()
## Tests: a fake window size in screen pixels (ZERO = the real window), e.g. an iPhone's 2868x1320.
static var sim_win_px: Vector2i = Vector2i.ZERO
## While the canvas is drawn S times bigger (LxPresent on big screens, or LxCinematic in a cutscene), screen layers are
## scaled by S: S here, else 1.
static var layer_k: float = 1.0
static var _hooked: bool = false
static var _last_pad: float = 0.0
static var _last_pad_y: float = 0.0
static var _last_win: Vector2i = Vector2i.ZERO
static var _last_safe: Rect2i = Rect2i()


static func width() -> float:
	return w


static func height() -> float:
	return h


static func size() -> Vector2:
	return Vector2(w, h)


static func half() -> Vector2:
	return Vector2(w * 0.5, h * 0.5)


## How far a centred 320-wide layout sits in from the left edge (whole pixels).
static func pad() -> float:
	return floorf((w - BASE_W) * 0.5)


## How far a centred 180-tall layout sits down from the top edge (whole pixels; 0 unless the wide look is on).
static func pad_y() -> float:
	return floorf((h - BASE_H) * 0.5) if look else 0.0


## Screen-space layers drawn for 320x180 are centred in the view (phones' wide view, or the wide look).
static func centred() -> bool:
	return wide or look


## The whole visible screen in `ci`'s local coordinates (works in CanvasLayers with an offset and in the world; in a
## UI layer drawn above the fill pass at the UI scale it is that layer's whole screen: LxUiScale).
static func screen_rect(ci: CanvasItem) -> Rect2:
	if ci == null or not ci.is_inside_tree():
		return Rect2(0.0, 0.0, w, h)
	var t: Transform2D = ci.get_global_transform_with_canvas()
	if LxUiScale.in_ui(ci):
		return t.affine_inverse() * LxUiScale.frame
	var sc: Vector2 = t.get_scale().abs()
	var tl: Vector2 = t.affine_inverse() * LxPresent.margin # where the view starts (a fill margin at odd sizes, else 0)
	# the view is (w, 180) * layer_k canvas px; in this node's units that is / its scale (1 on the classic canvas)
	return Rect2(tl, Vector2(w, h) * layer_k / Vector2(maxf(0.001, sc.x), maxf(0.001, sc.y)))


## HUD corner groups, as x shifts inside the centred UI layer: left-anchored elements move by hud_left(),
## right-anchored ones by hud_right(), so they sit at the real (safe) screen edges. 0 on desktop. With the UI scale on
## (LxUiScale: the wide look's UI drawn above the fill pass) these are the UI view's edges, not the world's.
static func hud_left() -> float:
	if LxUiScale.on(): return -LxUiScale.pad.x
	return safe_l - pad()


static func hud_right() -> float:
	if LxUiScale.on(): return LxUiScale.view.x - BASE_W - LxUiScale.pad.x
	return (w - BASE_W - pad()) - safe_r


## HUD groups anchored at the top or bottom edge, as y shifts inside the centred UI layer (0 unless the wide look).
static func hud_top() -> float:
	if LxUiScale.on(): return -LxUiScale.pad.y
	return safe_t - pad_y() if look else 0.0


static func hud_bottom() -> float:
	if LxUiScale.on(): return LxUiScale.view.y - BASE_H - LxUiScale.pad.y
	return ((h - BASE_H - pad_y()) - safe_b) if look else 0.0


## The UI layers' view (UI px) and where the 320x180 layouts sit in it: the world's size() / pad() / pad_y() unless the
## UI scale is on (the wide look: LxUiScale draws the UI above the fill pass at its own whole scale). Use these, or
## screen_rect(self), for layout inside a UI layer; size() / pad() stay the world's (culls, the camera).
static func ui_size() -> Vector2:
	return LxUiScale.view if LxUiScale.on() else size()


static func ui_width() -> float:
	return ui_size().x


static func ui_height() -> float:
	return ui_size().y


static func ui_pad() -> float:
	return LxUiScale.pad.x if LxUiScale.on() else pad()


static func ui_pad_y() -> float:
	return LxUiScale.pad.y if LxUiScale.on() else pad_y()


## Canvas px per unit of a screen layer `l` drawn for 320x180 (the UI scale for a UI layer, else layer_k).
static func layer_px(l: CanvasLayer) -> float:
	return float(LxUiScale.px) if (LxUiScale.on() and LxUiScale.is_ui_layer(l)) else layer_k


## A world point in `ci`'s local units (a screen layer: the prompt over a lever, the lantern compass). Off the UI
## scale this is the classic `world - camera + (160, 90)` exactly; on it, the point goes through the camera's canvas
## transform and the fill pass's magnification, so it lands on the world's pixel under the UI layer.
static func world_to_ui(ci: CanvasItem, world_pos: Vector2) -> Vector2:
	if LxUiScale.in_ui(ci):
		var p: Vector2 = LxUiScale.magnify(ci.get_viewport().get_canvas_transform() * world_pos)
		return ci.get_global_transform_with_canvas().affine_inverse() * p
	if Lx.camera == null or not is_instance_valid(Lx.camera):
		return world_pos
	return world_pos - Lx.camera.global_position + Vector2(BASE_W * 0.5, BASE_H * 0.5)


## A world rect in `ci`'s local units (world_to_ui on both corners; classic: moved by the camera, the same size).
static func world_rect_to_ui(ci: CanvasItem, r: Rect2) -> Rect2:
	var a: Vector2 = world_to_ui(ci, r.position)
	return Rect2(a, world_to_ui(ci, r.end) - a)


## The polled mouse in screen layer `l`'s units (LxPresent.ui_point off the UI scale: un-magnified for layers the fill
## pass magnifies; a UI layer above the pass reads the window's own pixel).
static func ui_mouse(l: CanvasLayer) -> Vector2:
	var vp: Viewport = l.get_viewport() if (l != null and l.is_inside_tree()) else null
	if vp == null:
		return Vector2.ZERO
	if LxUiScale.on() and LxUiScale.is_ui_layer(l):
		return l.transform.affine_inverse() * vp.get_mouse_position()
	return LxPresent.ui_point(vp.get_mouse_position(), l)


## make_input_local for a node in a screen layer: a pointer event LxPresent re-pushed un-magnified (the sharp fill) is
## put back where the window shows it first when `ci` draws above the pass (the UI scale). Else make_input_local.
static func local_event(ci: CanvasItem, ev: InputEvent) -> InputEvent:
	if LxUiScale.in_ui(ci) and LxPresent.k > 1.0005 and ev.has_meta(LxPresent.REPUSHED):
		ev = ev.xformed_by(LxUiScale.magnify_xf())
	return ci.make_input_local(ev)


## The real screen's left and right edges in `ci`'s local x (0 and 320 on desktop).
static func left_x(ci: CanvasItem) -> float:
	return screen_rect(ci).position.x


static func right_x(ci: CanvasItem) -> float:
	return screen_rect(ci).end.x


## A full-width horizontal band at `y` (height `h`) in `ci`'s local coordinates. Wide look: a band that touches the
## 320x180 layout's top (y <= 0) or bottom (y + h >= 180) reaches the real screen edge (backdrops, frames, bars).
static func hstrip(ci: CanvasItem, y: float, h: float) -> Rect2:
	var sr: Rect2 = screen_rect(ci)
	if look:
		var y1: float = y + h
		if y <= 0.0: y = minf(y, sr.position.y)
		if y1 >= BASE_H: y1 = maxf(y1, sr.end.y)
		return Rect2(sr.position.x, y, sr.size.x, y1 - y)
	return Rect2(sr.position.x, y, sr.size.x, h)


## A letterbox bar `hh` tall on the real top or bottom edge (over gameplay: the bar keeps its height in the wide look).
static func edge_band(ci: CanvasItem, top: bool, hh: float) -> Rect2:
	var sr: Rect2 = screen_rect(ci)
	return Rect2(sr.position.x, sr.position.y if top else sr.end.y - hh, sr.size.x, hh)


## An input event moved into a layout that sits `dx` canvas px right of the screen origin (the layer's offset.x). On a
## big canvas (LxPresent) the layer is also scaled by layer_k and moved down by the fill margin: undone here too.
static func shift_event(ev: InputEvent, dx: float) -> InputEvent:
	if LxUiScale.on(): # the UI layers above the fill pass: back to the window's pixel, then into the UI layer's units
		if LxPresent.k > 1.0005 and ev.has_meta(LxPresent.REPUSHED):
			ev = ev.xformed_by(LxUiScale.magnify_xf())
		var o: Vector2 = LxUiScale.layer_offset()
		return ev.xformed_by(Transform2D(0.0, Vector2.ONE / float(LxUiScale.px), 0.0, -o / float(LxUiScale.px)))
	var dy: float = LxPresent.margin.y + pad_y() * layer_k # the wide look also centres the layer vertically
	if layer_k != 1.0 or dy != 0.0:
		return ev.xformed_by(Transform2D(0.0, Vector2.ONE / layer_k, 0.0, -Vector2(dx, dy) / layer_k))
	if dx == 0.0:
		return ev
	return ev.xformed_by(Transform2D(0.0, Vector2(-dx, 0.0)))


## Whether wide mode should be on for this run: mobile builds, or `-- wide` on desktop.
static func wanted() -> bool:
	return OS.has_feature("mobile") or OS.get_cmdline_user_args().has("wide") or tall_arg() != Vector2i.ZERO


## `-- tall=WxH` (capture only): the tall view's size in game pixels, ZERO without the arg.
static func tall_arg() -> Vector2i:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("tall="):
			var p: PackedStringArray = a.substr(5).split("x")
			if p.size() == 2 and p[0].is_valid_int() and p[1].is_valid_int():
				return Vector2i(clampi(p[0].to_int(), 90, 640), clampi(p[1].to_int(), 160, 960))
	return Vector2i.ZERO


## Turns wide mode on for `win` (the root window). Desktop builds never call this without `-- wide`.
static func enable(win: Window) -> void:
	if win == null:
		return
	var tv: Vector2i = tall_arg()
	if tv != Vector2i.ZERO: # capture-only tall view: fixed size, whole-number stretch, no centring of layers
		tall = true
		w = float(tv.x); h = float(tv.y)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		win.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
		win.content_scale_size = tv
		return
	wide = true
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	win.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	_last_win = Vector2i.ZERO
	refresh(win)


## Turns the wide look's view on for `win` (LxWideLook.set_on). LxPresent lays the canvas out from LxView.size().
static func enable_look(win: Window) -> void:
	look = true
	_last_win = Vector2i(-1, -1)
	var ws: Vector2i = _win_px(win)
	var v: Vector2i = LxWideLook.view_for(ws, LxPresent.fill == "stretch")
	w = float(v.x); h = float(v.y)
	if win != null:
		if not LxPresent.enabled: # until LxPresent lays its big canvas (it always does with the look on a real window)
			win.content_scale_size = v
			win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
			win.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		refresh(win)


## Back to the classic 320x180 view from the wide look (the Options row; tests).
static func disable_look(win: Window) -> void:
	if not look:
		return
	look = false
	w = BASE_W
	h = BASE_H
	_last_pad = 0.0
	_last_pad_y = 0.0
	_last_win = Vector2i.ZERO
	if win != null:
		if not LxPresent.enabled:
			win.content_scale_size = Vector2i(320, 180)
			win.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
		for n: Node in win.find_children("*", "CanvasLayer", true, false):
			var l := n as CanvasLayer
			if not (l.follow_viewport_enabled or l is LxDarknessLayer or l is LxSoldFx or l.has_meta(&"lx_cine_native")):
				l.offset = LxPresent.margin if LxPresent.enabled else Vector2.ZERO


static func _win_px(win: Window) -> Vector2i:
	if sim_win_px != Vector2i.ZERO:
		return sim_win_px
	if win == null or DisplayServer.get_name() == "headless":
		return Vector2i.ZERO
	return win.size


## Back to the desktop 320x180 mode (tests).
static func disable(win: Window) -> void:
	wide = false
	tall = false
	w = BASE_W
	h = BASE_H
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
	if not (wide or look) or win == null:
		return
	var ws: Vector2i = sim_win_px if sim_win_px != Vector2i.ZERO else win.size
	if look:
		ws = _win_px(win)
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
		if look:
			var v: Vector2i = LxWideLook.view_for(ws, LxPresent.fill == "stretch")
			w = float(v.x); h = float(v.y)
			if LxPresent.instance() == null and win.is_inside_tree():
				LxPresent.install(win, true) # the 2x twins need the big canvas whenever there is a window to draw it on
		else:
			apply_size(win, ws, safe)
	if (pad() != _last_pad or pad_y() != _last_pad_y) and win.is_inside_tree():
		_last_pad = pad()
		_last_pad_y = pad_y()
		for n: Node in win.find_children("*", "CanvasLayer", true, false):
			centre_layer(n as CanvasLayer)


## Wide mode: a screen-space layer drawn for 320x180 sits centred (pad() px in). Layers that cover the real
## view themselves (the darkness veil, the sold-settings post pass, world-following layers) stay at 0.
static func centre_layer(l: CanvasLayer) -> void:
	if l != null and is_instance_valid(l) and l.has_meta(LxUiScale.ORIG):
		if LxUiScale.on() and LxUiScale.wants(l):
			l.offset = LxUiScale.layer_offset() # a UI layer above the fill pass (LxUiScale.apply set its scale)
			return
		LxUiScale.restore(l) # the UI scale turned off: back to its own number, centred with the world below
	if not (wide or look) or l == null or not is_instance_valid(l) or l.follow_viewport_enabled:
		return
	if l is LxDarknessLayer or l is LxSoldFx or l.has_meta(&"lx_cine_native"): # these cover the real view themselves
		return
	if look: # both axes, plus the big canvas's fill margin (LxPresent)
		l.offset = Vector2(pad(), pad_y()) * layer_k + (LxPresent.margin if LxPresent.enabled else Vector2.ZERO)
		return
	l.offset.x = pad() * layer_k


static func apply_size(win: Window, ws: Vector2i, safe: Rect2i) -> void:
	# even widths keep the camera centre and the centred 320 layout on whole pixels (2868x1320 -> 392)
	var target: int = clampi(roundi(BASE_H * float(ws.x) / maxf(1.0, float(ws.y)) * 0.5) * 2, int(BASE_W), MAX_W)
	if win != null and not LxPresent.enabled and win.content_scale_size != Vector2i(target, 180): # LxPresent lays its own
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
