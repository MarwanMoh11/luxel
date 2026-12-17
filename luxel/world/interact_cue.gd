class_name LxInteractCue
extends Node2D
## INTERACT (2026-12-17, docs/fullgame/opengame/notes/INTERACT.md): how a player knows a thing can be used, the same for
## every interactable. Marwan: "take a page out of any successful game ... make sure it suits Luxel". As in Zelda,
## Hollow Knight, Tunic and Death's Door, the cue grows with distance and is light, not a UI marker:
## - far (on screen, within FAR_R of Wick): a single luxel glint twinkles on the thing's top edge, slowly, each thing on
##   its own beat so a room never blinks in sync;
## - near (NEAR_R): the thing catches the lantern: a breathing one-pixel use outline round its own drawn pixels (cream
##   along its lit top, gold down the sides) and a faint lift; the first time Wick comes near it brightens once;
## - in reach: the outline holds steady and the HUD's "E: LABEL" plate shows (LxWickGrab.prompt_target, unchanged);
## - on press: the thing flashes its light before its own effect.
## Only for things that do something now (LxInteractable.wants_attention(): an E prompt, or a bolt target still to
## light); nothing while a cutscene, ceremony or the HUD is down; only the thing in reach while foes are awake near Wick.
## Things with their own use cue (has_own_cue(), OWN_CUE) are left alone. Drawn above the night on the game's pixel grid:
## a mask with one texel per world pixel (interact_cue_mask.gdshader) outlined by interact_cue.gdshader. Ticked by the
## HUD (hud.gd _tick_hud). `-- cue=0` turns it off (A/B captures).

const SHADER: Shader = preload("res://luxel/world/interact_cue.gdshader")
const MASK_SHADER: Shader = preload("res://luxel/world/interact_cue_mask.gdshader")
const LAYER: int = 6 # above the darkness (5), below the HUD (10), as the tell / dusk-stun / reward-drop overlays
const FAR_R: float = 120.0
const NEAR_R: float = 56.0
const FIGHT_R: float = 150.0 ## a foe awake this close quiets the cue to the thing in reach
const MAX_NEAR: int = 4
const MAX_GLINT: int = 6
const BREATH_S: float = 1.7
const GLINT_EVERY: float = 2.9
const GLINT_LEN: float = 0.6
const FLASH_S: float = 0.3
const NUDGE_S: float = 0.45
const MARGIN: float = 10.0
## Kinds that draw their own use cue (files this pass doesn't own): never two cues on one thing.
const OWN_CUE: Array[String] = ["mn_pantry_safe", "beacon", "shrine", "great_lamp", "lantern_pickup"]

static var on: bool = true
static var _inst: LxInteractCue = null

var near_ids: Array[int] = [] ## this frame's outlined things (checks)
var glint_ids: Array[int] = [] ## this frame's glinting things (checks)
var target_id: int = 0 ## the thing in reach (the E plate's)
var quiet: String = "" ## why the cue is down this frame ("" = showing; checks)
var fight: bool = false
var _k: Dictionary = {} ## instance id -> outline strength 0..1 (eased)
var _seen: Dictionary = {} ## instance id -> true once it has nudged this visit
var _flash: Dictionary = {} ## instance id -> seconds left of a press flash
var _nudge: Dictionary = {} ## instance id -> seconds left of the first-approach brightening
var _clock: float = 0.0
var _was_press: bool = false
var _world_id: int = 0
var _vp: SubViewport = null
var _pen: Node2D = null
var _origin: Vector2 = Vector2.ZERO
var _mat: ShaderMaterial = null
var _glints: Array[Array] = [] ## [world point, alpha, phase 0..1 of the twinkle or -1 steady]
var _cut: Array[Rect2] = []


## Called by the HUD once a frame. `hud_up` false (cutscene, title, menus) takes the cue down.
static func tick(dt: float, hud_up: bool) -> void:
	if not on:
		return
	var c: LxInteractCue = _ensure()
	if c != null:
		c._step(dt, hud_up)


static func current() -> LxInteractCue:
	return _inst if _inst != null and is_instance_valid(_inst) and not _inst.is_queued_for_deletion() else null


static func _ensure() -> LxInteractCue:
	if OS.get_cmdline_user_args().has("cue=0"):
		on = false
		return null
	var w: Node = Lx.world
	if w == null or not is_instance_valid(w) or not w.is_inside_tree():
		return null
	var vp: Viewport = w.get_viewport()
	var c: LxInteractCue = current()
	if c != null:
		var lay: Node = c.get_parent()
		if lay != null and (lay.get_parent() == vp or lay.get_parent() == null):
			return c
		lay.queue_free()
	var cl := CanvasLayer.new()
	cl.name = "InteractCueLayer"
	cl.layer = LAYER
	cl.follow_viewport_enabled = true
	c = LxInteractCue.new()
	c.name = "InteractCue"
	cl.add_child(c)
	vp.add_child.call_deferred(cl) # never inside another node's draw
	_inst = c
	return c


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("c_side", LxPalette.PAL["gold"] as Color)
	_mat.set_shader_parameter("c_top", LxPalette.PAL["cream"] as Color)
	_mat.set_shader_parameter("c_fill", LxPalette.PAL["cream"] as Color)
	material = _mat
	_vp = SubViewport.new()
	_vp.name = "CueMask"
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_pen = Node2D.new()
	_pen.name = "Pen"
	var pm := ShaderMaterial.new()
	pm.shader = MASK_SHADER
	_pen.material = pm
	_vp.add_child(_pen)
	add_child(_vp)
	_pen.draw.connect(_draw_pen)


func _step(dt: float, hud_up: bool) -> void:
	if _vp == null: # added deferred: ready next frame
		return
	_clock += dt
	if Lx.world != null and Lx.world.get_instance_id() != _world_id:
		_world_id = Lx.world.get_instance_id()
		_k.clear(); _seen.clear(); _flash.clear(); _nudge.clear()
	for dd: Dictionary in [_flash, _nudge]:
		for fk: Variant in dd.keys():
			dd[fk] = float(dd[fk]) - dt
			if float(dd[fk]) <= 0.0:
				dd.erase(fk)
	near_ids.clear(); glint_ids.clear(); _glints.clear(); _cut.clear()
	quiet = _quiet_reason(hud_up)
	var w: LxWick = Lx.player as LxWick
	var tgt: Object = LxWickGrab.prompt_target(w, Lx.world) if quiet.is_empty() else null
	var press: bool = Lx.input != null and Lx.input.is_action_active("lx_interact")
	if press and not _was_press and quiet.is_empty() and target_id != 0 and _k.has(target_id):
		_flash[target_id] = FLASH_S # the thing answers the press with its light (before its own effect shows)
	_was_press = press
	target_id = tgt.get_instance_id() if tgt != null else 0
	if not quiet.is_empty():
		_ease_all(dt, {})
		_finish(false)
		return
	var wp: Vector2 = w.global_position
	fight = _foes_awake(wp)
	var view: Rect2 = _view_rect()
	var near_c: Array[Array] = [] # [dist, item]
	var far_c: Array[Array] = []
	for it_v: Variant in Lx.world.call("get_interactables"):
		if not (it_v is LxInteractable) or not is_instance_valid(it_v):
			continue
		var it: LxInteractable = it_v as LxInteractable
		if not wants(it):
			continue
		var d: float = it.global_position.distance_to(wp)
		var is_t: bool = it.get_instance_id() == target_id
		if is_t or d <= NEAR_R:
			near_c.append([0.0 if is_t else d, it])
		elif d <= FAR_R and view.has_point(it.global_position) and not fight:
			far_c.append([d, it])
	near_c.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	far_c.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var want: Dictionary = {}
	for i: int in range(mini(near_c.size(), MAX_NEAR)):
		var it2: LxInteractable = near_c[i][1] as LxInteractable
		var iid: int = it2.get_instance_id()
		if fight and iid != target_id:
			continue
		want[iid] = 1.0 if iid == target_id else _breath(iid)
		if fight:
			want[iid] = 0.55
		if not _seen.has(iid):
			_seen[iid] = true
			_nudge[iid] = NUDGE_S # the first time Wick comes near, it catches the light once
	_ease_all(dt, want)
	for i: int in range(mini(far_c.size(), MAX_GLINT)):
		var it3: LxInteractable = far_c[i][1] as LxInteractable
		if _k.has(it3.get_instance_id()):
			continue
		_add_glint(it3, float(far_c[i][0]))
	if Lx.player is Node2D:
		_cut.append(Rect2(wp + LxTellFx.WICK_BOX.position, LxTellFx.WICK_BOX.size).grow(1.0))
	_finish(true)


## True for a thing that does something right now and has no use cue of its own.
static func wants(it: LxInteractable) -> bool:
	if it == null or not it.active or not it.is_visible_in_tree():
		return false
	for p: String in ["opened", "collected", "shattered"]:
		var v: Variant = it.get(p)
		if v is bool and bool(v):
			return false
	if OWN_CUE.has(it.kind) or it.has_own_cue():
		return false
	return it.wants_attention()


func _quiet_reason(hud_up: bool) -> String:
	if not hud_up:
		return "hud"
	if Lx.world == null or not is_instance_valid(Lx.world) or not Lx.world.has_method("get_interactables"):
		return "world"
	if not (Lx.player is LxWick) or not is_instance_valid(Lx.player) or bool(Lx.player.get("dead")):
		return "wick"
	if Lx.input != null and Lx.input.is_cinematic_hold():
		return "cinematic"
	if LxHudFx.is_ceremony_active():
		return "ceremony"
	if LxArcade.running():
		return "arcade"
	return ""


func _ease_all(dt: float, want: Dictionary) -> void:
	for iid: Variant in want.keys():
		if not _k.has(iid):
			_k[iid] = 0.0
	for iid: Variant in _k.keys():
		var to: float = float(want.get(iid, 0.0))
		var k: float = move_toward(float(_k[iid]), to, dt * (5.0 if to > float(_k[iid]) else 4.0))
		var obj: Object = instance_from_id(int(iid))
		if k <= 0.001 or obj == null or not is_instance_valid(obj):
			_k.erase(iid)
		else:
			_k[iid] = k
			near_ids.append(int(iid))


func _breath(iid: int) -> float:
	if LxHudFx.flash_reduced():
		return 0.6
	var ph: float = float(iid % 997) / 997.0
	return 0.42 + 0.26 * (0.5 + 0.5 * sin((_clock / BREATH_S + ph) * TAU))


func _foes_awake(wp: Vector2) -> bool:
	if not Lx.world.has_method("get_enemies"):
		return false
	for e_v: Variant in Lx.world.call("get_enemies"):
		if e_v is LxEnemyBrain and is_instance_valid(e_v):
			var e: LxEnemyBrain = e_v as LxEnemyBrain
			if e.global_position.distance_to(wp) <= FIGHT_R and LxFightFloor.awake(e):
				return true
	return false


func _view_rect() -> Rect2:
	var vs: Vector2 = LxView.size()
	var c: Vector2 = Lx.camera.global_position if Lx.camera != null else (Lx.player as Node2D).global_position
	return Rect2(c - vs * 0.5, vs).grow(-4.0)


## One luxel of light on the thing's top edge: off most of the time, a short twinkle on its own beat.
func _add_glint(it: LxInteractable, d: float) -> void:
	var box: Rect2 = art_box(it)
	var p := Vector2(roundf(box.get_center().x + box.size.x * 0.22), roundf(box.position.y + 2.0))
	var fade: float = clampf((FAR_R - d) / 30.0, 0.0, 1.0)
	var iid: int = it.get_instance_id()
	if LxHudFx.flash_reduced():
		_glints.append([p, 0.5 * fade, -1.0])
		glint_ids.append(iid)
		return
	var every: float = GLINT_EVERY + float(iid % 7) * 0.09
	var t: float = fposmod(_clock + float(iid % 1009) * 0.37, every)
	glint_ids.append(iid)
	if t < GLINT_LEN:
		_glints.append([p, fade, t / GLINT_LEN])


## The thing's drawn box in world coordinates: its recorded sprite frames' opaque part, else its art rect, else a
## small box above its spot. Starts recording its frames (LxSpriteSheet `lx_rec_draws`) if it doesn't yet.
static func art_box(it: LxInteractable) -> Rect2:
	var out := Rect2()
	if not it.has_meta(&"lx_rec_draws"):
		it.set_meta(&"lx_rec_draws", [])
		it.queue_redraw()
	for e_v: Variant in it.get_meta(&"lx_rec_draws") as Array:
		var e: Array = e_v as Array
		var u: Rect2 = LxSpriteSheet.used_src(e[0] as Texture2D, e[2] as Rect2)
		if not u.has_area():
			continue
		var xf: Transform2D = it.global_transform * Transform2D(0.0, e[4] as Vector2, 0.0, e[3] as Vector2)
		var r: Rect2 = xf * Rect2((e[1] as Rect2).position + u.position, u.size)
		out = r if not out.has_area() else out.merge(r)
	if out.has_area():
		return out
	var dr: Rect2 = it.get_draw_rect()
	if dr.has_area():
		return Rect2(it.global_position + dr.position, dr.size)
	var rr: float = clampf(it.radius, 5.0, 10.0)
	return Rect2(it.global_position - Vector2(rr, rr * 2.0), Vector2(rr * 2.0, rr * 2.0))


func _finish(showing: bool) -> void:
	var any: bool = showing and not _k.is_empty()
	visible = any or not _glints.is_empty()
	if Lx.camera != null:
		var vs: Vector2 = LxView.size() + Vector2(MARGIN, MARGIN) * 2.0
		_origin = (Lx.camera.global_position - vs * 0.5).floor()
		var sz := Vector2i(int(vs.x) + 2, int(vs.y) + 2)
		if _vp.size != sz:
			_vp.size = sz
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if any else SubViewport.UPDATE_DISABLED
	_mat.set_shader_parameter("box_count", mini(_cut.size(), 8))
	var arr: Array[Vector4] = []
	for r: Rect2 in _cut:
		arr.append(Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	while arr.size() < 8:
		arr.append(Vector4.ZERO)
	_mat.set_shader_parameter("boxes", arr)
	_pen.queue_redraw()
	queue_redraw()


func _draw() -> void:
	if not _k.is_empty():
		draw_texture_rect(_vp.get_texture(), Rect2(_origin, Vector2(_vp.size)), false)
	var cream: Color = LxPalette.PAL["cream"] as Color
	var gold: Color = LxPalette.PAL["gold"] as Color
	for g: Array in _glints:
		var p: Vector2 = g[0] as Vector2
		var a: float = float(g[1])
		var ph: float = float(g[2])
		if ph < 0.0: # Reduced flashes: a still luxel
			draw_rect(Rect2(p, Vector2.ONE), Color(gold, a))
			continue
		var arm: int = 0 if (ph < 0.15 or ph > 0.85) else (1 if (ph < 0.35 or ph > 0.65) else 2)
		draw_rect(Rect2(p, Vector2.ONE), Color(cream, a))
		for k: int in range(1, arm + 1):
			var c: Color = Color(cream if k == 1 and arm == 2 else gold, a * (1.0 if k == 1 else 0.7))
			for dv: Vector2 in [Vector2(k, 0), Vector2(-k, 0), Vector2(0, k), Vector2(0, -k)]:
				draw_rect(Rect2(p + dv, Vector2.ONE), c)


## The mask: each outlined thing's drawn frames written flat (g = outline strength, b = lift + flash), or for a thing
## drawn in code a small ellipse at its art (its ring reads as the light pooling round it, as the r3 wheel's ring).
func _draw_pen() -> void:
	var red: bool = LxHudFx.flash_reduced()
	for iid: Variant in _k.keys():
		var it: LxInteractable = instance_from_id(int(iid)) as LxInteractable
		if it == null or not is_instance_valid(it):
			continue
		var k: float = float(_k[iid])
		var fl: float = clampf(float(_flash.get(iid, 0.0)) / FLASH_S, 0.0, 1.0)
		var nu: float = sin(PI * clampf(float(_nudge.get(iid, 0.0)) / NUDGE_S, 0.0, 1.0))
		var lift: float = 0.06 * k + (0.0 if red else 0.4 * fl + 0.16 * nu)
		var mod := Color(clampf(k + (0.25 * fl if red else 0.0), 0.0, 1.0), clampf(lift, 0.0, 1.0), 0.0, 1.0)
		var rec: Array = it.get_meta(&"lx_rec_draws", []) as Array
		if rec.is_empty(): # drawn in code: no standing lift over its art, only the press flash
			mod.g = 0.0 if red else 0.4 * fl + 0.16 * nu
		var drew: bool = false
		for e_v: Variant in rec:
			var e: Array = e_v as Array
			if e.size() < 5 or not (e[0] is Texture2D):
				continue
			var xf: Transform2D = Transform2D(0.0, -_origin) * it.global_transform * Transform2D(0.0, e[4] as Vector2, 0.0, e[3] as Vector2)
			_pen.draw_set_transform_matrix(xf)
			_pen.draw_texture_rect_region(e[0] as Texture2D, e[1] as Rect2, e[2] as Rect2, mod)
			drew = true
		_pen.draw_set_transform_matrix(Transform2D.IDENTITY)
		if not drew:
			var b: Rect2 = art_box(it)
			var c: Vector2 = (b.get_center() - _origin).round()
			var rx: float = clampf(b.size.x * 0.5 + 1.0, 4.0, 16.0)
			var ry: float = clampf(b.size.y * 0.5 + 1.0, 3.0, 16.0)
			var pts := PackedVector2Array()
			for i: int in range(16):
				var a: float = TAU * float(i) / 16.0
				pts.append(c + Vector2(roundf(cos(a) * rx), roundf(sin(a) * ry)))
			_pen.draw_colored_polygon(pts, mod)
