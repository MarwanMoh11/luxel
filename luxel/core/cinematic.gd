class_name LxCinematic
extends Node
## CUT CINEMA (docs/fullgame/compete/work/CUT_CINEMA.md): what every in-game cutscene shares. Marwan (2026-12-08):
## "in the cutscene, you can zoom out more and remove stuff like Eve and this HUD stuff."
##   begin(owner, aim)  the letterbox in, EVERY HUD piece out (hearts, hour badge, minimap, objective line, moves tray,
##                      boss bar, prompts, shard counter, DEMO tag, the aim reticle, Pip's hint marks), Wick held
##   zoom(r, secs)      ease the view out to show r times as much world across (r = 1 is the game's own view)
##   end(bar_s)         the letterbox out and input back at once (fights start on time); the view eases back if it
##                      is still out, and the HUD returns only once the bars have left AND the view is home
## Crisp zoom: Luxel draws 320x180 at a whole-number screen scale S. Camera2D.zoom < 1 on that canvas would drop art
## pixels (shimmer), so for the scene the game canvas becomes 320S x 180S, one canvas pixel per screen pixel, with the
## camera at zoom S (the same picture), and the zoom-out lands on a whole number of screen pixels per art pixel
## (S 9 -> 6: 1.5x as much world across; S 6 -> 4; S 4 -> 2). Screen-space layers drawn for 320x180 are scaled by S
## so they look exactly as before; world layers follow the camera; the night veil and the steal's last-light pass
## work in canvas pixels (meta `lx_cine_native`, LxDarknessLayer). Headless, wide (phone) or a window under 2x: no
## zoom, the rest the same. The camera leaves Wick only inside a cutscene letterbox (DEMO_STANDARDS 2026-12-08).
## Smooth moves (Marwan: "do proper transitions for zooming out ... Don't just flash to it"): while the view eases,
## and on a hold between whole steps, the world is drawn at the whole zoom of the widest view the move needs and
## cine_zoom.gdshader magnifies it (sharp bilinear, layer 10 just under the UI root, so the bars stay put); a hold
## on a whole step draws straight, as before. Play outside a cutscene never builds the pass.
## Big screens (LxPresent, AUDIT.md 3B): when play already draws on the big canvas, a scene shares it (same S, no
## window or layer changes) and only moves the camera zoom and this pass; at its end the zoom goes back to LxPresent's.
## Wide look (LxWideLook): a scene's `r` still means "r times the classic 320 view across", so a scene asks for the same
## world it showed before (1.5 -> 1.25 on the 384 view); the world is drawn at an even zoom (2x art twins keep whole
## pixels) and never under 2 canvas px per world px (a 2x canvas, the web's, can't zoom out: the scene holds at 1).

const BAR_S: float = 0.35
const WANT: float = 1.5 # how much more world across a cutscene shows, when the screen scale allows it exactly
const NATIVE: StringName = &"lx_cine_native"
const ZOOM_SHADER: String = "res://luxel/core/cine_zoom.gdshader"
const SNAP: float = 0.05 # a requested ratio this close to a whole step takes the step (drawn straight, no filter)

static var _inst: LxCinematic = null
## A/B only (CUT_CINEMA.md stills): `-- cine=off` no zoom, `-- cine=cam` Camera2D.zoom < 1 on the 320x180 canvas.
static var proto: String = ""

var _owner: Node = null
var _s: int = 1                 # the whole-number screen scale; the canvas is 320S x 180S while big
var _big: bool = false
var _shared: bool = false       # the big canvas is LxPresent's (play already draws on it): leave it as it is
var _base_size: Vector2i = Vector2i(320, 180)
var _r: float = 1.0             # world across now, 1 = the game's view
var _r_from: float = 1.0
var _r_to: float = 1.0
var _r_t: float = 0.0
var _r_s: float = 0.0
var _layers: Dictionary = {}    # CanvasLayer -> [its own scale, its offset] before the scene
var _zr: int = 1                # the whole camera zoom the world is drawn at while big
var _move_zr: int = 0           # the zoom a move draws at (the widest view it passes through); 0 = not moving
var _k: float = 1.0             # the screen pass's magnification (1 = off)
var _post: CanvasLayer = null
var _post_mat: ShaderMaterial = null
var _hid: Array[Object] = [] # HUD pieces this hid (shown again at the end)
var _ending: bool = false
var _end_t: float = 0.0
var _bar_s: float = BAR_S
var _restore_hud: bool = true


## True from begin() until the HUD is back (bars gone, view home).
static func on() -> bool:
	return _inst != null and is_instance_valid(_inst)


## How much more world across the view shows now (1 outside a cutscene).
static func ratio() -> float:
	return _inst._r if on() else 1.0


## Half the world the camera shows (LxView.half() outside a cutscene).
static func world_half() -> Vector2:
	return LxView.half() * ratio()


## The world size the camera shows, for a pass drawn over the whole canvas of size `vr` (the night veil).
static func world_view(vr: Vector2) -> Vector2:
	if (not on() and not LxPresent.enabled) or Lx.camera == null or not is_instance_valid(Lx.camera):
		return vr
	return vr / maxf(0.001, Lx.camera.zoom.x)


## The letterbox in, the HUD out, Wick held facing `aim` (ZERO = keep his facing). `owner` leaving the tree before
## end() gives everything back at once (a room change mid-scene).
static func begin(owner: Node, aim: Vector2 = Vector2.ZERO, bar_s: float = BAR_S, hold: bool = true) -> void:
	if owner == null or not owner.is_inside_tree():
		return
	if on():
		_inst._restore_now()
	var c := LxCinematic.new()
	c.name = "LxCinematic"
	c.process_mode = Node.PROCESS_MODE_ALWAYS
	c.process_physics_priority = -1000 # steps before main's sim tick (camera follow, the night veil), so both read
	                                   # this tick's zoom: a step of the zoom never draws one frame of the old veil
	c._owner = owner
	_inst = c
	owner.get_tree().root.add_child(c)
	owner.tree_exiting.connect(c._on_owner_gone, CONNECT_ONE_SHOT)
	c._letterbox(true, bar_s)
	c._hide_hud()
	if hold and Lx.input != null:
		Lx.input.set_cinematic_hold(true, aim)
		if is_instance_valid(Lx.player) and Lx.player.has_method("release_fire"): Lx.player.call("release_fire")
	c._go_big()


## Ease the view to show `r` times as much world across over `secs` (r is fitted to the map and to whole pixels).
static func zoom(r: float, secs: float = 1.0) -> void:
	if not on():
		return
	var c: LxCinematic = _inst
	var to: float = c._fit(maxf(1.0, r * LxView.BASE_W / LxView.width()) if LxView.look else r)
	c._r_from = c._r; c._r_to = to; c._r_t = 0.0; c._r_s = maxf(0.0, secs)
	c._move_zr = c._zoom_for(maxf(c._r, to))
	if c._r_s <= 0.0:
		c._set_r(to)


## The letterbox out and Wick's input back now; the HUD after the bars and the view are home. `keep_bars`: the scene
## hands over to a card under its letterbox (the steal); `restore_hud` false leaves the HUD to the screen that follows.
static func end(bar_s: float = BAR_S, release: bool = true, keep_bars: bool = false, restore_hud: bool = true) -> void:
	if not on():
		return
	var c: LxCinematic = _inst
	if c._ending:
		return
	c._ending = true
	c._end_t = 0.0
	c._bar_s = 0.0 if keep_bars else bar_s
	c._restore_hud = restore_hud
	if c._owner != null and is_instance_valid(c._owner) and c._owner.tree_exiting.is_connected(c._on_owner_gone):
		c._owner.tree_exiting.disconnect(c._on_owner_gone)
	c._owner = null
	if not keep_bars:
		c._letterbox(false, bar_s)
	if release:
		if Lx.input != null: Lx.input.set_cinematic_hold(false)
		if is_instance_valid(Lx.player) and Lx.player.has_method("prime_input_edges"): Lx.player.call("prime_input_edges")
	if c._r_to > 1.0 or c._r > 1.0:
		var left: float = c._r_s - c._r_t if c._r_to <= 1.0 else maxf(0.45, bar_s)
		c._r_from = c._r; c._r_to = 1.0; c._r_t = 0.0; c._r_s = maxf(0.0, left)
		c._move_zr = c._zoom_for(maxf(c._r, 1.0))
		if c._r_s <= 0.0: c._set_r(1.0)


## Everything back at once (a room change mid-scene): bars gone, input back, the canvas and the HUD home.
static func abort() -> void:
	if on():
		_inst._on_owner_gone()


func _physics_process(dt: float) -> void:
	if _inst != self or is_queued_for_deletion(): # restored (a room change) but not freed yet: a catch-up physics tick after a
		return                                      # slow load must not hide the HUD again (round 2 UI.md, ROOMS' report)
	if _r_s > 0.0 and _r_t < _r_s:
		_r_t = minf(_r_s, _r_t + dt)
		var e: float = _r_t / _r_s
		_set_r(lerpf(_r_from, _r_to, e * e * (3.0 - 2.0 * e)))
	elif not is_equal_approx(_r, _r_to):
		_set_r(_r_to)
	_apply()
	_keep_hidden()
	if _ending:
		_end_t += dt
		if _end_t >= _bar_s and _r <= 1.0 and _r_to <= 1.0:
			_restore_now()


# ---- the view -------------------------------------------------------------------------------------------------

## The ratio a zoom ends on: never past the map's edge or 2.5x, and a whole step (z = S / r a whole number that also
## divides 10 S, so the night veil keeps the art's grid) when one is within SNAP of the ask; else the ask itself
## (held through the screen pass, still crisp).
func _fit(r: float) -> float:
	if _mode() == "off" or r <= 1.0:
		return 1.0
	var rmax: float = minf(r, 2.5)
	if Lx.camera != null and is_instance_valid(Lx.camera):
		var wb: Rect2 = Lx.camera.world_bounds
		rmax = minf(rmax, minf(wb.size.x / LxView.width(), wb.size.y / LxView.height())) # never past the map's edge
	if _mode() == "cam":
		return maxf(1.0, rmax)
	if not _big:
		return 1.0
	if LxView.look: # the 2x twins: the world drawn at 2 canvas px per world px at least
		rmax = minf(rmax, float(_s) / 2.0)
		if rmax <= 1.0:
			return 1.0
	for z: int in range(1, _s):
		var rz: float = float(_s) / float(z)
		if LxView.look and z % 2 != 0:
			continue
		if (10 * _s) % z == 0 and rz <= rmax + 0.001 and absf(rz - rmax) <= SNAP:
			return rz
	return maxf(1.0, rmax)


## The whole zoom that shows at least `r` times the game's view across.
func _zoom_for(r: float) -> int:
	var z: int = maxi(1, floori(float(_s) / maxf(1.0, r) + 0.0001))
	if LxView.look and z > 2: # even, so the 2x twins land on whole canvas pixels
		z = z / 2 * 2
	return z


func _set_r(r: float) -> void:
	_r = r
	if _r_t >= _r_s:
		_move_zr = 0
	_apply()


## The camera and the screen pass for the view now: drawn at a whole zoom, the pass makes up the rest.
func _apply() -> void:
	if Lx.camera == null or not is_instance_valid(Lx.camera):
		return
	if _mode() == "cam":
		Lx.camera.zoom = Vector2.ONE * (1.0 / _r)
		return
	if not _big:
		return
	var zs: float = float(_s) / _r
	_zr = _move_zr if _move_zr > 0 else _zoom_for(_r)
	_k = zs / float(_zr)
	if Lx.camera.zoom.x != float(_zr): Lx.camera.zoom = Vector2.ONE * float(_zr)
	var on: bool = _k > 1.0005
	if on and _post == null: _make_post()
	if _post != null:
		_post.visible = on
		if on: _post_mat.set_shader_parameter("k", _k)


## The pass: a full-canvas rect on its own layer 10, ordered just before the UI root (the bars, cards, skip marks),
## above every world layer (darkness 5, overlays 6-9).
func _make_post() -> void:
	_post = CanvasLayer.new()
	_post.name = "LxCineZoom"
	_post.layer = 10
	_post.set_meta(NATIVE, true)
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = load(ZOOM_SHADER) as Shader
	var rect := ColorRect.new()
	rect.material = _post_mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = LxPresent.canvas if _shared else Vector2(LxView.width() * _s, LxView.height() * _s)
	_post.add_child(rect)
	var ui: Node = Lx.ui if (Lx.ui != null and is_instance_valid(Lx.ui) and Lx.ui.get_parent() != null) else null
	if ui != null:
		ui.get_parent().add_child(_post)
		ui.get_parent().move_child(_post, ui.get_index())
	else:
		get_tree().root.add_child(_post)


static func _mode() -> String:
	if proto.is_empty():
		proto = "big"
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("cine="): proto = a.substr(5)
	return proto


func _go_big() -> void:
	if LxPresent.enabled and _mode() == "big" and Lx.camera != null and is_instance_valid(Lx.camera):
		_s = LxPresent.scale # play already draws on the big canvas: share it
		_big = true
		_shared = true
		_zr = _s; _k = 1.0
		Lx.camera.zoom = Vector2.ONE * float(_s)
		return
	var win: Window = get_tree().root
	# headless runs only when a test fakes a phone window (LxView.sim_win_px)
	if (DisplayServer.get_name() == "headless" and LxView.sim_win_px == Vector2i.ZERO) or win == null or _mode() != "big":
		return
	if win.content_scale_mode != Window.CONTENT_SCALE_MODE_VIEWPORT or Lx.camera == null or not is_instance_valid(Lx.camera):
		return
	var ws: Vector2i = LxView.sim_win_px if LxView.sim_win_px != Vector2i.ZERO else win.size
	# wide mode (phones): the canvas is the wide view (LxView.width() x 180) times S, still one whole step per pixel
	_s = maxi(1, mini(int(ws.x / LxView.width()), int(ws.y / LxView.height())))
	if _s < 2:
		return
	_big = true
	_base_size = win.content_scale_size
	win.content_scale_size = Vector2i(int(LxView.width()) * _s, int(LxView.height()) * _s)
	LxView.layer_k = float(_s)
	Lx.camera.zoom = Vector2.ONE * float(_s)
	_zr = _s; _k = 1.0
	for n: Node in win.find_children("*", "CanvasLayer", true, false):
		_scale_layer(n as CanvasLayer)
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if n is CanvasLayer:
		(func() -> void: _scale_layer(n as CanvasLayer)).call_deferred()


## A screen-space layer drawn for 320x180 is scaled by S (the same picture on the bigger canvas).
func _scale_layer(l: CanvasLayer) -> void:
	if not _big or l == null or not is_instance_valid(l) or not l.is_inside_tree() or _layers.has(l):
		return
	if l.follow_viewport_enabled or l is LxDarknessLayer or l.has_meta(NATIVE):
		return
	var off0: Vector2 = l.offset
	if LxView.wide and is_equal_approx(off0.x, LxView.pad() * float(_s)): # LxView centred it after the canvas grew
		off0.x = LxView.pad()
	_layers[l] = [l.scale, off0]
	l.scale = l.scale * float(_s)
	l.offset = off0 * float(_s) # wide mode's centring pad grows with the canvas


func _go_small() -> void:
	if _mode() == "cam" and Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.zoom = Vector2.ONE
	if _post != null and is_instance_valid(_post):
		_post.queue_free()
	_post = null
	if not _big:
		return
	_big = false
	if _shared: # LxPresent's canvas stays; the camera back to its zoom
		_shared = false
		if Lx.camera != null and is_instance_valid(Lx.camera):
			Lx.camera.zoom = Vector2.ONE * float(LxPresent.scale if LxPresent.enabled else 1)
		return
	var win: Window = get_tree().root if is_inside_tree() else null
	if win != null:
		win.content_scale_size = _base_size
	if get_tree() != null and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	for l: Variant in _layers.keys():
		if is_instance_valid(l):
			(l as CanvasLayer).scale = (_layers[l] as Array)[0] as Vector2
			(l as CanvasLayer).offset = (_layers[l] as Array)[1] as Vector2
	_layers.clear()
	LxView.layer_k = 1.0
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.zoom = Vector2.ONE


# ---- the HUD --------------------------------------------------------------------------------------------------

## Each piece has `visible` (CanvasItems, and the objective line's own layer: a hidden HUD doesn't hide a layer).
func _hud_pieces() -> Array[Object]:
	var out: Array[Object] = []
	if Lx.ui == null or not is_instance_valid(Lx.ui):
		return out
	var hud: Variant = Lx.ui.get("hud")
	if hud is CanvasItem and is_instance_valid(hud):
		out.append(hud as Object)
		var ol: Variant = (hud as Object).get("objective_line")
		if ol is CanvasLayer and is_instance_valid(ol):
			out.append(ol as Object)
	var cur: Variant = Lx.ui.get("_cursor_node") # the aim reticle
	if cur is CanvasItem and is_instance_valid(cur):
		out.append(cur as Object)
	return out


func _hide_hud() -> void:
	for o: Object in _hud_pieces():
		if bool(o.get("visible")): _hid.append(o)
		o.set("visible", false)


## The game shows the HUD again on its own (a pause closing, show_hud): not while a cutscene plays.
func _keep_hidden() -> void:
	for o: Object in _hud_pieces():
		if bool(o.get("visible")):
			if not _hid.has(o): _hid.append(o)
			o.set("visible", false)


func _show_hud() -> void:
	var on_hud: bool = Lx.ui != null and is_instance_valid(Lx.ui) and int(Lx.ui.get("current_screen")) == LxUiRoot.Screen.HUD
	for o: Object in _hid:
		if is_instance_valid(o) and (on_hud or o is CanvasLayer):
			o.set("visible", true)
	_hid.clear()
	if on_hud and Lx.ui.has_method("_sync_overlay_state"): Lx.ui.call("_sync_overlay_state") # the reticle's own rule


func _letterbox(on_: bool, secs: float) -> void:
	var nar: Variant = Lx.ui.get("narration") if Lx.ui != null else null
	if nar is Object and is_instance_valid(nar) and (nar as Object).has_method("set_letterbox"):
		(nar as Object).call("set_letterbox", on_, secs)


# ---- the end ----------------------------------------------------------------------------------------------------

func _on_owner_gone() -> void:
	if Lx.input != null: Lx.input.set_cinematic_hold(false)
	_letterbox(false, 0.0)
	_restore_now()


func _restore_now() -> void:
	_go_small()
	if _restore_hud:
		_show_hud()
	else:
		_hid.clear()
	if _inst == self:
		_inst = null
	if _owner != null and is_instance_valid(_owner) and _owner.tree_exiting.is_connected(_on_owner_gone):
		_owner.tree_exiting.disconnect(_on_owner_gone)
	_owner = null
	if is_inside_tree():
		queue_free()


func _exit_tree() -> void:
	if _inst == self: # freed some other way (the tree going away): put the canvas back
		_go_small()
		_inst = null
