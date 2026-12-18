class_name LxPresent
extends Node
## BIG SCREENS, package B "present" + E "any screen" (docs/fullgame/bigscreen/AUDIT.md 3B, 3E; notes WP_B.md).
## The game is drawn at (near) the screen's own resolution. The root canvas is the view x `scale` (one canvas pixel per
## screen pixel at full scale), the camera zooms `scale` (the same 320x180 of world), and every screen-space layer drawn
## for 320x180 is scaled by `scale` (the same picture). So sprites keep whole art pixels (nearest sampling) but sit and
## move in 1/scale steps of a game pixel (they glide: Marwan, 2026-12-15), the camera can rest between game pixels (Wick
## stays still while the world glides), and code-drawn circles, arcs and lines are drawn smooth at screen resolution.
## This is LxCinematic's cutscene "big canvas" made the normal path; a cutscene's zoom now starts from this scale.
##
## Any screen (E): whole screen scales (1080p 6x, 1440p 8x, 4K 12x) draw exactly; a 16:10 or 21:9 screen gets thin
## bars (the 320x180 view every HUD anchor and gameplay gate assumes); an in-between size (1366x768, a browser window)
## draws at the largest whole scale and the last step (k < 2) fills the screen instead of leaving black bars:
##   fill=stretch (default) Godot's own fractional stretch of that canvas (nearest: an art pixel S or S+1 screen px
##                          wide; every input path stays exact)
##   fill=sharp             the canvas is the window and present_fill.gdshader magnifies the drawn view (sharp
##                          bilinear: each art pixel the same width, a one-pixel blend at its seams). Pointer events
##                          are re-pushed un-magnified; code that polls the mouse must use ui_point()/mouse_world()
##                          (Wick's aim, wick.gd:357, not yet: WP_B.md), so it is opt-in for now
##   fill=0                 bars (pixel perfect)
##
## Flags: `-- hires=0` today's 320x180 canvas exactly; `-- hires=1` on (tests and captures stay classic unless they
## pass it; headless only with a faked window: LxView.sim_win_px or `-- present_win=WxH`). `-- mult=N` caps the canvas
## multiplier (quality; phones default to 2). `-- motion=pixel` keeps the camera on whole game pixels (A/B).
## `-- fill=stretch|sharp|0` (above).
## Sub-pixel camera: with LxInterp on (package A1) the camera is drawn on LxInterp.present_grid = 1/scale; with it off
## this node puts Camera2D.offset on the tick's unrounded centre (LxCameraRig.draw_center()), a view-only nudge.
## Wide look (LxWideLook, VIEW.md): always on a real window (even with `hires=0` or in a capture), the view 384x216 (or
## wider/taller on other screen shapes), the canvas at least 2 px per world px so the 2x art twins show every pixel,
## and LxWideLook.plan picks the scale: an exact whole stretch where the screen allows (4K), else the sharp fill (1080p
## k 1.25 over a 4x canvas, 1440p k 1.67 over a 4x canvas: the light cap holds, PERF 2026-12-18).

const DEFAULT_ON: bool = true # on since WP_B's done checks passed (2026-12-15, WP_B.md); `-- hires=0` for the old canvas
## Until package C computes the light at game resolution, the night veil's shader runs its light loop for every canvas
## pixel (M5, 2560x1440: about 11 ms a frame at the full 8x, 6 ms at 4x, 1 ms at 2x; classic 0). So runs without an
## explicit `hires=1` / `mult=` cap the canvas at this scale; package C sets `light_cap = 0` once its split is on.
const LIGHT_CAP: int = 2
const PASS_SHADER: String = "res://luxel/core/present_fill.gdshader"
const PASS_LAYER: int = 127
const NATIVE: StringName = &"lx_cine_native"
const MOBILE_MULT: int = 2
const REPUSHED: StringName = &"lx_present_repushed"

## The big canvas is on now.
static var enabled: bool = false
## Canvas pixels per game pixel (1 = the classic 320x180 canvas).
static var scale: int = 1
## The cap on `scale` (0 = none: the whole screen scale). Package F's PICTURE row: 0 full, 2 balanced, 1 classic.
static var mult: int = 0
## The cap while the lighting costs per canvas pixel (LIGHT_CAP; 0 = none). Ignored with `hires=1` or `mult=`.
static var light_cap: int = LIGHT_CAP if (OS.has_feature("web") or OS.get_cmdline_user_args().has("light=old")) else 4 # C: split light (WP_C.md)
## The camera may rest between game pixels (1/scale steps). False with `-- motion=pixel`.
static var subpixel: bool = true
## In-between screen sizes: "stretch" (Godot's fractional stretch), "sharp" (the magnify pass) or "bars".
static var fill: String = "stretch"
## The whole screen scale S (window / view, floored); `scale` = S unless capped.
static var screen_scale: int = 1
## The fill pass's magnification (1 = no pass) and where the drawn view sits on the canvas (canvas px).
static var k: float = 1.0
static var margin: Vector2 = Vector2.ZERO
## The canvas size in canvas pixels (the root's content_scale_size while enabled).
static var canvas: Vector2 = Vector2(320.0, 180.0)

static var _inst: LxPresent = null
static var _args_read: bool = false
static var _arg_hires: String = ""
static var _arg_win: Vector2i = Vector2i.ZERO
static var _arg_mult: bool = false
static var _arg_fill: bool = false

var _layers: Dictionary = {}   # CanvasLayer -> [its own scale, its own offset] before the big canvas
var _last_key: String = ""
var _pass: CanvasLayer = null
var _pass_mat: ShaderMaterial = null
var _hooked: bool = false


## Adds the one LxPresent node (UiRoot._ready). Does nothing with `-- hires=0` or when the run doesn't want it.
static func install(from: Node, on_demand: bool = false) -> void:
	_read_args()
	if _inst != null and is_instance_valid(_inst):
		return
	if from == null or not from.is_inside_tree() or not (allowed() if on_demand else wanted()):
		return
	var p := LxPresent.new()
	p.name = "LxPresent"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.process_priority = 100000 # after the frame's other _process (LxInterp's apply_frame runs first)
	_inst = p
	from.get_tree().root.add_child.call_deferred(p)


## Whether this run may draw on the big canvas: not with `hires=0`; tests, captures and headless runs only with hires=1.
static func allowed() -> bool:
	_read_args()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.current_scene != null and tree.current_scene.scene_file_path.begins_with("res://luxel/editor/"):
		return false # the level editor runs the game in its own window modes (luxel/editor/editor.gd)
	if LxView.look: # the wide look's 2x art needs the big canvas on every real (or faked) window
		return DisplayServer.get_name() != "headless" or LxView.sim_win_px != Vector2i.ZERO or _arg_win != Vector2i.ZERO
	if _arg_hires == "0":
		return false
	if _arg_hires != "":
		return true
	return not (DisplayServer.get_name() == "headless" or LxUiRoot.harness_window())


## Whether it starts on the big canvas (the player's PICTURE option can still turn it on: set_picture).
static func wanted() -> bool:
	return allowed() and (_arg_hires != "" or DEFAULT_ON or LxView.look)


## Package F's PICTURE row: "full" (the whole screen scale), "balanced" (a 2x canvas), "pixel" (the classic 320x180).
## Installs the node on demand. The command line (`hires=`, `mult=`) wins.
static func set_picture(mode: String) -> void:
	_read_args()
	if _arg_hires != "" or _arg_mult:
		return
	mult = 1 if mode == "pixel" else (MOBILE_MULT if mode == "balanced" else 0)
	if instance() == null and mult != 1:
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		if tree != null and tree.root != null:
			install(tree.root, true)
	LxQuality.set_active(mode == "auto") # AUTO (PERF 2026-12-18): the canvas cap follows the device (LxQuality)
	relayout()


## Package F's SCALING row: "fill" (stretch; a "sharp" fill set by the command line is kept) or "pixel_perfect" (bars).
static func set_scaling(mode: String) -> void:
	_read_args()
	if _arg_fill:
		return
	fill = "bars" if (mode == "pixel_perfect" or mode == "bars") else ("sharp" if mode == "sharp" else "stretch")
	relayout()


## Lay the canvas out again now (a test changing mult/fill, an option row). Before the node is in the tree its _ready
## lays it out anyway.
static func relayout() -> void:
	if instance() != null and _inst.is_inside_tree():
		_inst._last_key = ""
		_inst._refresh(true)


## The live node (null when present is off for this run).
static func instance() -> LxPresent:
	return _inst if (_inst != null and is_instance_valid(_inst)) else null


## An input event (viewport/canvas pixels) in `layer`'s own layout units (its 320x180 drawing space).
static func event_to_ui(ev: InputEvent, layer: CanvasLayer) -> InputEvent:
	if layer == null or not enabled:
		return ev
	return ev.xformed_by(layer.transform.affine_inverse())


## A polled pointer position (get_viewport().get_mouse_position()) in `layer`'s layout units. Classic: point - offset.
static func ui_point(p: Vector2, layer: CanvasLayer) -> Vector2:
	if layer == null:
		return unmagnify(p)
	return layer.transform.affine_inverse() * unmagnify(p)


## The world point under the mouse for a world CanvasItem `ci` (get_global_mouse_position(), corrected for fill=sharp).
static func mouse_world(ci: CanvasItem) -> Vector2:
	if ci == null or not ci.is_inside_tree():
		return Vector2.ZERO
	if k <= 1.0005:
		return ci.get_global_mouse_position()
	return ci.get_canvas_transform().affine_inverse() * unmagnify(ci.get_viewport().get_mouse_position())


## The canvas rect that shows the view (bars and the fill margin outside it), in canvas pixels.
static func view_rect() -> Rect2:
	if not enabled:
		return Rect2(Vector2.ZERO, LxView.size() * LxView.layer_k)
	return Rect2(margin, LxView.size() * float(scale))


## Where a full-screen world overlay (the night veil) needs to draw, in canvas px. Under the sharp fill the canvas is
## the whole window but only view_rect() is ever seen (the pass magnifies it past the window's edges), so the veil
## covers just that: PERF 2026-12-18, the light shader ran over ~1.6x the pixels the player sees. Else the whole canvas.
static func veil_rect(vp: Viewport, fallback: Vector2) -> Rect2:
	if enabled and k > 1.0005 and not LxCinematic.on():
		return view_rect()
	var vr: Vector2 = vp.get_visible_rect().size if vp != null else Vector2.ZERO
	return Rect2(Vector2.ZERO, vr if (vr.x > 0.0 and vr.y > 0.0) else fallback)


static func _read_args() -> void:
	if _args_read:
		return
	_args_read = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("hires="): _arg_hires = a.substr(6)
		elif a.begins_with("mult="):
			mult = maxi(0, a.substr(5).to_int())
			_arg_mult = true
		elif a == "motion=pixel": subpixel = false
		elif a.begins_with("fill="):
			fill = "bars" if a == "fill=0" else a.substr(5)
			_arg_fill = true
		elif a.begins_with("present_win="):
			var p: PackedStringArray = a.substr(12).split("x")
			if p.size() == 2 and p[0].is_valid_int() and p[1].is_valid_int():
				_arg_win = Vector2i(p[0].to_int(), p[1].to_int())
	if mult == 0 and OS.has_feature("mobile"):
		mult = MOBILE_MULT


# ---- the canvas ---------------------------------------------------------------------------------------------------

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	_hooked = true
	if LxQuality.active and get_node_or_null("LxQuality") == null:
		LxQuality.set_active(true) # AUTO was picked before this node joined the tree
	RenderingServer.frame_pre_draw.connect(_clip_world)
	_refresh(true)


func _exit_tree() -> void:
	_set_clip(false)
	if RenderingServer.frame_pre_draw.is_connected(_clip_world):
		RenderingServer.frame_pre_draw.disconnect(_clip_world)
	_go_classic()
	if _hooked and get_tree() != null and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if _inst == self:
		_inst = null


func _process(_delta: float) -> void:
	_refresh(false)
	_fine_camera()


## The window in screen pixels (a test's faked window first).
func _win_px() -> Vector2i:
	if LxView.sim_win_px != Vector2i.ZERO:
		return LxView.sim_win_px
	if _arg_win != Vector2i.ZERO:
		return _arg_win
	if DisplayServer.get_name() == "headless":
		return Vector2i.ZERO
	return get_window().size


## Re-lays the canvas when the window, the view (wide mode) or the arcade changes; cheap otherwise.
func _refresh(force: bool) -> void:
	if not is_inside_tree() or (LxCinematic.on() and not force):
		return # a cutscene shares this canvas: never re-laid under it
	var ws: Vector2i = _win_px()
	var arcade: bool = LxArcade.running() # refresh the fill layer on entry and exit even when the canvas stays big
	var key: String = "%s|%s|%s|%s|%s|%d" % [ws, LxView.size(), arcade, LxView.wide, LxView.look, get_window().content_scale_mode]
	if key == _last_key and not force:
		if enabled: _keep_zoom()
		return
	_last_key = key
	if (arcade and not LxView.look) or ws.x <= 0 or ws.y <= 0 or get_window().content_scale_mode != Window.CONTENT_SCALE_MODE_VIEWPORT:
		_go_classic() # only the classic Arcade changes canvas on entry
		return
	_layout(ws)


func _layout(ws: Vector2i) -> void:
	if LxView.look:
		_layout_look(ws)
		return
	var view: Vector2 = LxView.size()
	var s_full: int = maxi(1, mini(floori(float(ws.x) / view.x), floori(float(ws.y) / view.y)))
	var cap: int = mult
	if light_cap > 0 and _arg_hires == "" and not _arg_mult: # the per-pixel night veil's cost (LIGHT_CAP)
		cap = light_cap if cap <= 0 else mini(cap, light_cap)
	var auto_c: int = LxQuality.cap_now() # AUTO: this device's cap (1 = the classic pixel canvas)
	if auto_c > 0:
		cap = auto_c if cap <= 0 else mini(cap, auto_c)
	var sc: int = s_full if cap <= 0 else mini(s_full, cap)
	if cap > 0 and not LxView.wide and fill == "bars": # capped with bars: a divisor of S, so the integer stretch fills
		while sc > 1 and s_full % sc != 0:
			sc -= 1
	if sc < 2:
		_go_classic()
		return
	var exact: Vector2 = view * float(sc)
	var kk: float = minf(float(ws.x) / exact.x, float(ws.y) / exact.y)
	var new_canvas: Vector2 = exact
	var new_margin: Vector2 = Vector2.ZERO
	var new_k: float = 1.0
	if sc == s_full and fill == "sharp" and not LxView.wide and not LxView.tall and kk > 1.0005:
		new_canvas = Vector2(ws) # in-between size: the canvas is the window, the pass magnifies the last step
		new_margin = ((new_canvas - exact) * 0.5).floor()
		new_k = kk
	var win: Window = get_window()
	enabled = true
	screen_scale = s_full
	scale = sc
	canvas = new_canvas
	margin = new_margin
	k = new_k
	win.content_scale_size = Vector2i(new_canvas)
	var stretchy: bool = LxView.wide or (fill == "stretch" and not LxView.tall)
	win.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL if stretchy else Window.CONTENT_SCALE_STRETCH_INTEGER
	LxView.layer_k = float(sc)
	LxInterp.present_grid = (1.0 / float(sc)) if subpixel else 1.0
	_keep_zoom()
	for n: Node in win.find_children("*", "CanvasLayer", true, false):
		_scale_layer(n as CanvasLayer)
	_sync_pass()
	if _arg_hires != "":
		print("LxPresent: window %s S=%d scale=%d canvas=%s k=%.3f fill=%s" % [str(ws), s_full, sc, str(Vector2i(new_canvas)), new_k, fill])


## The wide look (LxWideLook.plan): an even canvas scale of at least 2, then an exact whole stretch or the sharp fill.
func _layout_look(ws: Vector2i) -> void:
	var view: Vector2 = LxView.size()
	var user_cap: int = mult if (mult > 1 or _arg_mult) else (0 if mult == 0 else 2)
	var auto_c: int = LxQuality.cap_now() # AUTO: this device's cap, never under the look's 2x art
	if auto_c > 0:
		user_cap = maxi(2, auto_c) if user_cap <= 0 else mini(user_cap, maxi(2, auto_c))
	var cap: int = light_cap if (light_cap > 0 and _arg_hires == "" and not _arg_mult) else 0
	var bars: bool = fill == "bars"
	var p: Dictionary = LxWideLook.plan(ws, Vector2i(view), cap, bars, user_cap)
	var sc: int = int(p["sc"])
	var exact: Vector2 = view * float(sc)
	var kk: float = float(p["k"])
	var win: Window = get_window()
	enabled = true
	screen_scale = maxi(1, floori(minf(float(ws.x) / view.x, float(ws.y) / view.y)))
	scale = sc
	if kk > 1.0005: # the sharp fill: the canvas is the window, the drawn view magnified by k about its centre
		canvas = Vector2(ws)
		margin = ((canvas - exact) * 0.5).floor()
		k = kk
		win.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
	else: # a whole stretch (or a window under 2x: Godot shrinks the 2x canvas)
		canvas = exact
		margin = Vector2.ZERO
		k = 1.0
		win.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if int(p["stretch"]) > 0 else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	win.content_scale_size = Vector2i(canvas)
	LxView.layer_k = float(sc)
	LxInterp.present_grid = (1.0 / float(sc)) if subpixel else 1.0
	_keep_zoom()
	for n: Node in win.find_children("*", "CanvasLayer", true, false):
		_scale_layer(n as CanvasLayer)
	_sync_pass()
	if _arg_hires != "" or OS.get_cmdline_user_args().has("widelook_log"):
		print("LxPresent: wide look window %s view %s canvas x%d %s stretch %d k=%.3f fill=%s" % [str(ws), str(Vector2i(view)), sc, str(Vector2i(canvas)), int(p["stretch"]), k, fill])


## Back to the classic 320x180 canvas (hires off, the arcade, a window under 2x).
func _go_classic() -> void:
	if not enabled:
		return
	enabled = false
	var win: Window = get_window() if is_inside_tree() else null
	if win != null and win.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT: # the classic canvas is the view itself
		win.content_scale_size = Vector2i(LxView.size())
		win.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL if (LxView.wide or LxView.look) else Window.CONTENT_SCALE_STRETCH_INTEGER
	LxView.layer_k = 1.0
	for l: Variant in _layers.keys():
		if is_instance_valid(l):
			(l as CanvasLayer).scale = (_layers[l] as Array)[0] as Vector2
			(l as CanvasLayer).offset = (_layers[l] as Array)[1] as Vector2
			LxView.centre_layer(l as CanvasLayer)
	_layers.clear()
	scale = 1
	screen_scale = 1
	k = 1.0
	margin = Vector2.ZERO
	canvas = LxView.size()
	LxView.layer_k = 1.0
	LxInterp.present_grid = 1.0
	if Lx.camera != null and is_instance_valid(Lx.camera) and not LxCinematic.on():
		Lx.camera.zoom = Vector2.ONE
		Lx.camera.offset = Vector2.ZERO
	_sync_pass()


## The camera shows the same 320x180 of world: zoom = scale (a cutscene sets its own zoom while it plays).
func _keep_zoom() -> void:
	if Lx.camera == null or not is_instance_valid(Lx.camera) or LxCinematic.on():
		return
	if Lx.camera.zoom.x != float(scale):
		Lx.camera.zoom = Vector2.ONE * float(scale)


func _on_node_added(n: Node) -> void:
	if n is CanvasLayer:
		_scale_later.call_deferred(n as CanvasLayer)
	if not LxArcade.running():
		return
	if enabled and LxArcade.host == n:
		_refresh(true) # before the arcade's _ready sizes itself to the view


func _scale_later(l: CanvasLayer) -> void:
	if enabled:
		_scale_layer(l)


## A screen-space layer drawn for 320x180 is scaled by `scale` and moved by the fill margin. World-following layers,
## the darkness veil (sizes itself to the canvas) and layers that cover the canvas themselves (NATIVE) are left alone.
func _scale_layer(l: CanvasLayer) -> void:
	if l == null or not is_instance_valid(l) or not l.is_inside_tree() or l == _pass:
		return
	if l.follow_viewport_enabled or l is LxDarknessLayer or l.has_meta(NATIVE):
		return
	if not _layers.has(l):
		var off0: Vector2 = l.offset
		if LxView.wide:
			off0.x = 0.0 # LxView.centre_layer owns x in wide mode (pad x layer_k), before and after the big canvas
		if LxView.look:
			off0 = Vector2.ZERO # the wide look: LxView.centre_layer owns both axes (pad, pad_y, the margin)
		_layers[l] = [l.scale, off0]
		l.tree_exiting.connect(func() -> void: _layers.erase(l), CONNECT_ONE_SHOT)
	var base: Array = _layers[l] as Array
	if LxUiScale.apply(l, base[0] as Vector2): # the wide look's UI layers: above the fill pass at the UI scale (UI.md)
		return
	l.scale = (base[0] as Vector2) * float(scale)
	l.offset = (base[1] as Vector2) * float(scale) + margin
	LxView.centre_layer(l) # wide mode: pad x scale (LxView owns the centring)


# ---- the fill pass (E) -------------------------------------------------------------------------------------------

func _sync_pass() -> void:
	var want: bool = enabled and k > 1.0005
	if not want:
		if _pass != null and is_instance_valid(_pass):
			_pass.visible = false
		return
	if _pass == null or not is_instance_valid(_pass):
		_pass = CanvasLayer.new()
		_pass.name = "LxPresentFill"
		_pass.layer = PASS_LAYER
		_pass.set_meta(NATIVE, true)
		_pass_mat = ShaderMaterial.new()
		_pass_mat.shader = load(PASS_SHADER) as Shader
		var rect := ColorRect.new()
		rect.name = "Fill"
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.material = _pass_mat
		var copy := BackBufferCopy.new() # PERF: the pass reads only the view, so only the view is copied (not the window)
		copy.name = "ViewCopy"
		copy.copy_mode = BackBufferCopy.COPY_MODE_RECT
		_pass.add_child(copy)
		_pass.add_child(rect)
		add_child(_pass)
	_pass.visible = true
	_pass.layer = LxUiScale.pass_layer() # under the UI layers while the UI scale is on (LxUiScale, UI.md)
	(_pass.get_node("Fill") as ColorRect).size = canvas
	(_pass.get_node("ViewCopy") as BackBufferCopy).rect = view_rect()
	_pass_mat.set_shader_parameter("k", k)
	_pass_mat.set_shader_parameter("view_rect", Vector4(margin.x, margin.y, LxView.width() * float(scale), LxView.height() * float(scale)))
	_pass_mat.set_shader_parameter("bar_col", LxPalette.PAL["void"] as Color)


## The drawn canvas point a window pixel shows while the fill pass magnifies (about the canvas centre).
static func unmagnify(p: Vector2) -> Vector2:
	if not enabled or k <= 1.0005:
		return p
	var c: Vector2 = canvas * 0.5
	return c + (p - c) / k


## While the pass magnifies, a pointer event is re-pushed with the position the player sees under it: every menu
## (make_input_local, LxView.shift_event), the reticle and aim (the viewport's mouse position) then read it true.
func _input(event: InputEvent) -> void:
	if not enabled or k <= 1.0005 or event.has_meta(REPUSHED):
		return
	if not (event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	var c: Vector2 = canvas * 0.5
	var xf: Transform2D = Transform2D(0.0, Vector2.ONE / k, 0.0, c - c / k)
	var ev: InputEvent = event.xformed_by(xf)
	ev.set_meta(REPUSHED, true)
	get_viewport().set_input_as_handled()
	get_viewport().push_input(ev, true)


# ---- draw only the view (PERF item 8, BRIEF2) ---------------------------------------------------------------------

## Under the sharp fill the canvas is the whole window, but only view_rect() is ever seen: the pass magnifies it over
## the rest. The world (the main scene's canvas items on layer 0: grounds, props, actors) is clipped to that rect, so
## the GPU never shades the margin (at 1080p x4 about a third of the canvas, at x2 three quarters). One scissor, set
## just before each frame draws (frame_pre_draw: the camera, tweens and LxInterp have all moved by then). Off in
## cutscenes (LxCinematic magnifies the whole canvas) and with `-- clip=0`.
var _clipped: CanvasItem = null
static var _no_clip: int = -1


func _clip_world() -> void:
	if _no_clip < 0:
		_no_clip = 1 if OS.get_cmdline_user_args().has("clip=0") else 0
	var want: bool = enabled and k > 1.0005 and _no_clip == 0 and not LxCinematic.on() and is_inside_tree()
	var main: CanvasItem = Lx.root as CanvasItem if (Lx.root is CanvasItem and is_instance_valid(Lx.root)) else null
	if not want or main == null or not main.is_inside_tree() or main.get_viewport() != get_viewport():
		_set_clip(false)
		return
	if _clipped != main:
		_set_clip(false)
		_clipped = main
	var to_canvas: Transform2D = get_viewport().get_canvas_transform() * main.get_global_transform()
	var local: Rect2 = to_canvas.affine_inverse() * view_rect().grow(4.0)
	RenderingServer.canvas_item_set_custom_rect(main.get_canvas_item(), true, local)
	RenderingServer.canvas_item_set_clip(main.get_canvas_item(), true)


func _set_clip(on: bool) -> void:
	if on or _clipped == null:
		return
	if is_instance_valid(_clipped):
		RenderingServer.canvas_item_set_clip(_clipped.get_canvas_item(), false)
		RenderingServer.canvas_item_set_custom_rect(_clipped.get_canvas_item(), false)
	_clipped = null


# ---- the sub-pixel camera ----------------------------------------------------------------------------------------

## With LxInterp off, the camera's tick centre is rounded to whole game pixels; this draws it on the 1/scale grid
## (a view-only offset: gameplay, is_on_screen and the audio listener keep the camera's own position).
func _fine_camera() -> void:
	var cam: LxCameraRig = Lx.camera
	if cam == null or not is_instance_valid(cam):
		return
	var want: Vector2 = Vector2.ZERO
	if enabled and subpixel and not LxInterp.enabled() and cam.has_method("draw_center"):
		var d: Vector2 = LxInterp.snap(cam.draw_center()) - cam.global_position
		if absf(d.x) <= 0.5001 and absf(d.y) <= 0.5001:
			want = d
	if cam.offset != want:
		cam.offset = want
