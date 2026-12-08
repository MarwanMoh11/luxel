class_name LxDuskStun
extends Node2D
## The bell stun's look on a foe (visuals only: who is stunned and for how long stay with the caller). Since D4C
## (Marwan, 2026-12-04) the light bell (Dawn) stuns and every foe is a creature of the dark, so the stun reads as the
## foe caught in light, dazzled (the class keeps its D3 name; other sessions and checks call it).
## While a foe is stunned its own silhouette is lit up (dusk_stun.gdshader set as the foe's material, so it reaches
## whatever the foe's _draw paints with draw_texture_rect_region: the dark body lifted to mauve / stone, gold
## highlights, a cream top edge, a glint sweeping across), sparkles circle over its head (one goes out per third of the
## stun), a small sun glare rides above them, flecks of light settle at its feet, and when the stun ends the dazzle
## wears off in a short shake-off (it pulses back, shivers, and the motes and sparkles pop). So it reads in the
## darkest night, an overlay above the darkness (a CanvasLayer like the reward drops') carries a crisp 1 px lit edge
## round the foe's own frame (dusk_rim.gdshader on the frame draw_actor recorded: LxSpriteSheet `lx_rec_draws`), a
## faint warm pool at its feet, the front flecks, the sparkles and the glare. Never a box or a ring round the foe;
## only palette colours, gold and cream for the light (coral is the danger colour and is never used).
##
## Callers refresh it every sim tick the foe stays stunned: `LxDuskStun.hold(foe, secs_left, secs_total)`, and call
## `LxDuskStun.release(foe)` when the stun ends (it thaws then). It keeps no clock of its own for the stun (the sim is
## stepped by main and stops for menus and hit-stop while the tree runs on); a look not refreshed for STALE_S seconds
## thaws by itself as a safety net.
## The foe's previous material is put back after the thaw. Respects LxHudFx.flash_reduced() (no twinkle, no glint
## sweep, slower sparkles, no flare-in rays).

const SHADER: Shader = preload("res://luxel/enemies/dusk_stun.gdshader")
const RIM_SHADER: Shader = preload("res://luxel/enemies/dusk_rim.gdshader")
const OVERLAY_LAYER: int = 6 # above the darkness (5), below the HUD
const NODE_NAME := &"DuskStun"
const IN_S: float = 0.16
const THAW_S: float = 0.42 # the shake-off (pulses + 1 px shiver) then the motes pop at POP_S
const POP_S: float = 0.28
const STALE_S: float = 8.0
const PAL: Dictionary = LxPalette.PAL
## The small sun glare over its head (7x7 round its centre): gold disc, cream core, four 1 px rays; void backing.
const _SUN_GOLD: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, -3), Vector2i(0, 3), Vector2i(-3, 0), Vector2i(3, 0)]
const _SUN_VOID: Array[Vector2i] = [Vector2i(-1, -2), Vector2i(1, -2), Vector2i(-2, -1), Vector2i(2, -1), Vector2i(-2, 1),
	Vector2i(2, 1), Vector2i(-1, 2), Vector2i(1, 2), Vector2i(0, -4), Vector2i(0, 4), Vector2i(-4, 0), Vector2i(4, 0),
	Vector2i(-1, -3), Vector2i(1, -3), Vector2i(-1, 3), Vector2i(1, 3), Vector2i(-3, -1), Vector2i(-3, 1), Vector2i(3, -1),
	Vector2i(3, 1)]

var host: CanvasItem = null
var left: float = 0.0
var max_t: float = 0.01
var _age: float = 0.0
var _thaw: float = -1.0
var _clock: float = 0.0
var _mat: ShaderMaterial = null
var _prev_mat: Material = null
var _head_y: float = -18.0
var _r: float = 8.0
var _parts: Array[Dictionary] = []
var _seed: int = 0
var _since_hold: float = 0.0
var _shown_stars: int = 0
var _own_override: bool = false
var _popped: bool = false
var _front: Node2D = null # on the overlay layer, drawn in world space
var _layer: CanvasLayer = null
var _rim_mat: ShaderMaterial = null
var _own_rec: bool = false
var _skid: Vector2 = Vector2.ZERO # a committed foe caught mid-attack: the scuffed wake behind it


## Starts or refreshes the stun look on `h` (a foe's CanvasItem). Returns the helper node.
static func hold(h: CanvasItem, secs_left: float, secs_total: float) -> LxDuskStun:
	if h == null or not is_instance_valid(h) or secs_left <= 0.0 or not h.is_inside_tree():
		return null
	if h.has_meta(&"lx_dusk_refused"): # a ring that didn't take it (LxDuskStunRule: no Dusk lock): no look
		return null
	var n: LxDuskStun = h.get_node_or_null(NodePath(NODE_NAME)) as LxDuskStun
	if n == null or n.is_queued_for_deletion():
		n = LxDuskStun.new()
		n.name = NODE_NAME
		n.host = h
		n.process_mode = Node.PROCESS_MODE_PAUSABLE # runs even on a host whose own processing is off
		h.add_child(n)
	n._refresh(secs_left, secs_total)
	return n


## Thaws the look on `h` now (a reset or the stun lifted early).
static func release(h: CanvasItem) -> void:
	if h == null or not is_instance_valid(h):
		return
	var n: LxDuskStun = h.get_node_or_null(NodePath(NODE_NAME)) as LxDuskStun
	if n != null and n._thaw < 0.0:
		n._start_thaw()
		n.left = 0.0


static func is_on(h: CanvasItem) -> bool:
	return h != null and is_instance_valid(h) and h.get_node_or_null(NodePath(NODE_NAME)) != null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = -1 # the back flecks under the foe; `_front` (z +2 from here) carries what shows over it
	_layer = CanvasLayer.new()
	_layer.name = "DuskStunOverlay"
	_layer.layer = OVERLAY_LAYER
	_layer.follow_viewport_enabled = true
	add_child(_layer)
	_rim_mat = ShaderMaterial.new()
	_rim_mat.shader = RIM_SHADER
	_rim_mat.set_shader_parameter("c_rim", PAL["gold"] as Color)
	_rim_mat.set_shader_parameter("c_top", PAL["cream"] as Color)
	_front = Node2D.new()
	_front.name = "Front"
	_front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_front.material = _rim_mat
	_front.draw.connect(_draw_front)
	_layer.add_child(_front)
	if not host.has_meta(&"lx_rec_draws"):
		host.set_meta(&"lx_rec_draws", [])
		_own_rec = true
		if host is CanvasItem:
			host.queue_redraw()
	_seed = int(get_instance_id() % 97)
	_measure()
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	var ramp: Array[String] = ["void", "dusk", "mauve", "stone", "gold", "cream"]
	for i: int in range(ramp.size()):
		_mat.set_shader_parameter("c_r%d" % i, PAL[ramp[i]] as Color)
	_mat.set_shader_parameter("c_glint", PAL["cream"] as Color)
	_prev_mat = host.material
	host.material = _mat
	_hold_pose()
	_take_skid()
	_push_params()


func _exit_tree() -> void:
	_free_pose()
	if _own_rec and host != null and is_instance_valid(host):
		host.remove_meta(&"lx_rec_draws")
		host.remove_meta(&"lx_rec_frame")
	if host != null and is_instance_valid(host) and host.material == _mat:
		host.material = _prev_mat


## A foe drawn by the base brain (LxBrainDraw.anim_time) holds the pose it had when the light caught it.
func _hold_pose() -> void:
	if not (host is LxEnemyBrain) or host.has_meta(&"lx_pose_hold"):
		return
	if host.has_meta(&"lx_pose_anim") and not host.has_meta(&"anim_override"):
		host.set_meta(&"anim_override", host.get_meta(&"lx_pose_anim"))
		_own_override = true
	host.set_meta(&"lx_pose_hold", float(host.get_meta(&"lx_pose_t", 0.0)))


func _take_skid() -> void:
	if host.has_meta(&"lx_dusk_skid"):
		var v: Variant = host.get_meta(&"lx_dusk_skid")
		_skid = (v as Vector2).normalized() if v is Vector2 else Vector2.ZERO
		host.remove_meta(&"lx_dusk_skid")


func _free_pose() -> void:
	if host == null or not is_instance_valid(host):
		return
	if host.has_meta(&"lx_pose_hold"):
		host.remove_meta(&"lx_pose_hold")
	if _own_override and host.has_meta(&"anim_override"):
		host.remove_meta(&"anim_override")
	_own_override = false


func _refresh(secs_left: float, secs_total: float) -> void:
	left = maxf(0.0, secs_left)
	max_t = maxf(0.01, maxf(secs_total, left))
	_since_hold = 0.0
	if _thaw >= 0.0:
		# stunned again mid-thaw: the light takes it again
		_thaw = -1.0
		_popped = false
		_age = IN_S
		_hold_pose()
		_take_skid()


## Where its head is: the top of the sprite frame it draws (sheet anchor and scale), else from its body radius.
func _measure() -> void:
	var rv: Variant = host.get("body_radius")
	if rv == null:
		rv = host.get("radius")
	_r = clampf(float(rv) if (rv is float or rv is int) else 8.0, 4.0, 40.0)
	_head_y = -_r * 2.0 - 2.0
	var sh: Variant = host.get("_sprite_sheet")
	if sh == null:
		sh = host.get("_sheet")
	if sh is LxSpriteSheet:
		var sheet: LxSpriteSheet = sh as LxSpriteSheet
		var scv: Variant = host.get("_sprite_scale")
		var sc: float = (scv as Vector2).y if scv is Vector2 else 1.0
		var anim: Dictionary = {}
		for an: String in ["idle", "routine", "walk"]:
			if sheet.animations.has(an):
				anim = sheet.animations[an] as Dictionary
				break
		if anim.is_empty() and not sheet.animations.is_empty():
			anim = sheet.animations.values()[0] as Dictionary
		var dirs: Dictionary = anim.get("dirs", {}) as Dictionary
		if not dirs.is_empty():
			var rects: Array = (dirs.values()[0] as Dictionary).get("rects", []) as Array
			if not rects.is_empty():
				var src: Rect2 = LxSpriteSheet._to_rect2(rects[0])
				var anchor: Vector2 = LxSpriteSheet._to_vec2(anim.get("anchor", null), sheet.default_anchor)
				var used: Rect2 = LxSpriteSheet.used_src(sheet.tex, src) if src.size.x > 0.0 else Rect2()
				var top_px: float = used.position.y if used.size.y > 0.0 else 0.0
				_head_y = minf(-6.0, -(anchor.y - top_px) * sc)


func _process(dt: float) -> void:
	if host == null or not is_instance_valid(host):
		queue_free()
		return
	_clock += dt
	if _thaw < 0.0 and host is LxEnemyBrain and not (host as LxEnemyBrain).is_alive():
		_start_thaw() # picked off while held: no outline left over its fall
	if _layer != null:
		_layer.visible = host.is_visible_in_tree()
	if _thaw < 0.0:
		_age += dt
		_since_hold += dt
		if _since_hold >= STALE_S:
			left = 0.0
			_start_thaw()
	else:
		_thaw += dt
		if not _popped and _thaw >= POP_S:
			_pop()
		if _thaw >= THAW_S and _parts.is_empty():
			if host.material == _mat:
				host.material = _prev_mat
			queue_free()
			return
	_tick_parts(dt)
	_push_params()
	position = _visual_offset()
	queue_redraw()
	_front.queue_redraw()


func _visual_offset() -> Vector2:
	if host.has_method("_visual_offset"):
		var v: Variant = host.call("_visual_offset")
		if v is Vector2:
			return (v as Vector2).round()
	return Vector2.ZERO


func _amount() -> float:
	if _thaw >= 0.0:
		if _thaw >= POP_S:
			return 0.0
		if LxHudFx.flash_reduced():
			return 1.0
		# two quick pulses toward its own colours as it shakes the dazzle off
		var off: bool = (_thaw >= 0.08 and _thaw < 0.12) or (_thaw >= 0.18 and _thaw < 0.22)
		return 0.0 if off else 1.0
	return clampf(_age / IN_S, 0.0, 1.0)


func _shiver() -> float:
	if _thaw < 0.0 or _thaw >= POP_S or LxHudFx.flash_reduced():
		return 0.0
	return 1.0 if int(_thaw * 30.0) % 2 == 0 else -1.0


func _push_params() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("amount", _amount())
	_mat.set_shader_parameter("thawing", 1.0 if _thaw >= 0.0 else 0.0)
	_mat.set_shader_parameter("shiver", _shiver())
	if _rim_mat != null:
		_rim_mat.set_shader_parameter("amount", _amount() if not _popped else 0.0)
	_mat.set_shader_parameter("clock", _clock)
	_mat.set_shader_parameter("reduced", LxHudFx.flash_reduced())


func _start_thaw() -> void:
	if _thaw >= 0.0:
		return
	_thaw = 0.0
	_popped = false


## The dazzle wears off: the pose is let go, the flecks of light at its feet scatter, the sparkles pop.
func _pop() -> void:
	_popped = true
	_free_pose()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 31 + int(_clock * 100.0)
	# the flecks of light at its feet scatter and fade
	for i: int in range(6):
		var a: float = TAU * float(i) / 6.0 + 0.3
		var p := Vector2(cos(a) * _r * 0.95, _r * 0.35 + sin(a) * _r * 0.4)
		var v := Vector2(cos(a), sin(a) * 0.5) * rng.randf_range(18.0, 34.0) + Vector2(0.0, -rng.randf_range(10.0, 22.0))
		_parts.append({"p": p, "v": v, "t": 0.0, "life": rng.randf_range(0.30, 0.45), "c": (PAL["gold"] if i % 2 == 0 else PAL["apricot"]) as Color, "g": 70.0})
	# the sparkles still circling pop
	var n: int = maxi(1, _shown_stars)
	_shown_stars = 0
	for si: int in range(n):
		var sp: Vector2 = _star_pos(si, n)
		for k: int in range(4):
			var d := Vector2.from_angle(TAU * float(k) / 4.0 + PI * 0.25)
			_parts.append({"p": sp, "v": d * 26.0, "t": 0.0, "life": 0.22, "c": PAL["cream"] as Color, "g": 0.0})


func _tick_parts(dt: float) -> void:
	var i: int = _parts.size() - 1
	while i >= 0:
		var q: Dictionary = _parts[i]
		q["t"] = float(q["t"]) + dt
		if float(q["t"]) >= float(q["life"]):
			_parts.remove_at(i)
		else:
			var v: Vector2 = q["v"] as Vector2
			v.y += float(q["g"]) * dt
			q["v"] = v
			q["p"] = (q["p"] as Vector2) + v * dt
		i -= 1


func _stars_left() -> int:
	if _popped:
		return 0
	if _thaw >= 0.0:
		return _shown_stars
	return clampi(int(ceil(3.0 * left / max_t)), 0, 3)


func _star_pos(i: int, n: int) -> Vector2:
	var spd: float = 1.1 if LxHudFx.flash_reduced() else 2.4
	var a: float = _clock * spd + TAU * float(i) / 3.0
	var rx: float = clampf(_r * 0.9, 6.0, 12.0)
	return Vector2(roundf(cos(a) * rx), roundf(_head_y - 5.0 + sin(a) * 2.5))


## Under the foe (this node sits one z below it, under the darkness): the back flecks of light at its feet and the
## scuffed wake of a stopped rush.
func _draw() -> void:
	if _popped:
		return
	var c_cream: Color = PAL["cream"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_mauve: Color = PAL["mauve"] as Color
	var k_in: float = 1.0 if _thaw >= 0.0 else _amount()
	var nf: int = int(roundf(float(FROST_N) * k_in))
	for i: int in range(nf):
		if _frost_front(i):
			continue
		draw_rect(Rect2(_frost_pt(i), Vector2(1.0, 1.0)), c_gold)
	if _skid != Vector2.ZERO:
		for j: int in range(3):
			var sp: Vector2 = (Vector2(0.0, _r * 0.35) - _skid * (7.0 + 5.0 * float(j))).round()
			var side := Vector2(-_skid.y, _skid.x)
			draw_rect(Rect2(sp, Vector2(1.0, 1.0)), c_cream if j == 0 else c_gold)
			draw_rect(Rect2((sp + side * 2.0).round(), Vector2(1.0, 1.0)), c_gold if j < 2 else c_mauve)
			draw_rect(Rect2((sp - side * 2.0).round(), Vector2(1.0, 1.0)), c_gold if j < 2 else c_mauve)


## The flecks of light at its feet: a few irregular pixels inside its contact shadow (seeded per foe), and which lie in
## front of its feet (those are drawn on the overlay, the rest under it).
const FROST_N: int = 7

func _frost_pt(i: int) -> Vector2:
	var h: int = (_seed * 73 + i * 151) % 997
	var a: float = TAU * float(h % 360) / 360.0
	var k: float = 0.55 + 0.45 * float(floori(float(h) / 7.0) % 10) / 10.0
	return Vector2(cos(a) * maxf(4.0, _r * 0.95) * k, _r * 0.35 + sin(a) * maxf(2.0, _r * 0.38) * k).round()


func _frost_front(i: int) -> bool:
	return _frost_pt(i).y > _r * 0.35


## Over the foe, on the overlay above the darkness (world space): a faint warm pool at its feet, its lit edge (its own
## frame redrawn through dusk_rim.gdshader), the front flecks, the sparkles, the sun glare, the flare-in rays and the
## thaw's motes. Thin and crisp, nothing blinks (the cleaned combat-marker style); no ring or box round it.
func _draw_front() -> void:
	var red: bool = LxHudFx.flash_reduced()
	var c_void: Color = PAL["void"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_cream: Color = PAL["cream"] as Color
	var f: Node2D = _front
	var here: Transform2D = get_global_transform()
	if not _popped:
		var k_in: float = 1.0 if _thaw >= 0.0 else _amount()
		var lit: bool = _amount() > 0.5
		# a faint warm pool of light on the ground round its feet
		if lit:
			f.draw_set_transform_matrix(here)
			var pool := PackedVector2Array()
			for pi: int in range(16):
				var pa: float = TAU * float(pi) / 16.0
				pool.append(Vector2(cos(pa) * (_r * 1.5 + 3.0), _r * 0.35 + 1.0 + sin(pa) * (_r * 0.55 + 1.5)))
			f.draw_colored_polygon(pool, Color(c_gold, 0.09))
			# the lit edge: its own frame, only the 1 px just outside the silhouette survives the shader
			var rec: Variant = host.get_meta(&"lx_rec_draws", null)
			if rec is Array:
				var hx: Transform2D = (host as CanvasItem).get_global_transform()
				for e_v: Variant in rec as Array:
					var e: Array = e_v as Array
					if e.size() < 5:
						continue
					f.draw_set_transform_matrix(hx * Transform2D(0.0, e[4] as Vector2, 0.0, e[3] as Vector2))
					f.draw_texture_rect_region(e[0] as Texture2D, e[1] as Rect2, e[2] as Rect2)
		f.draw_set_transform_matrix(here)
		# the flecks in front of its feet
		var nf: int = int(roundf(float(FROST_N) * k_in))
		for i: int in range(nf):
			if _frost_front(i):
				f.draw_rect(Rect2(_frost_pt(i), Vector2(1.0, 1.0)), c_gold)
		# the flare-in: four short rays of light strike in at its body as the light takes it (no ring)
		if not red and _age < IN_S + 0.12:
			var u: float = clampf(_age / (IN_S + 0.12), 0.0, 1.0)
			var ctr := Vector2(0.0, -_r * 0.6).round()
			for ri: int in range(4):
				var rd := Vector2.from_angle(PI * 0.25 + PI * 0.5 * float(ri))
				var d0: float = lerpf(_r + 12.0, _r + 3.0, u)
				f.draw_line((ctr + rd * d0).round(), (ctr + rd * (d0 + 3.0)).round(), c_cream, 1.0)
		# sparkles circling its head, one fewer each third of the stun; the back of the orbit a step dimmer
		var n: int = _stars_left()
		_shown_stars = n
		for si: int in range(n):
			var sp: Vector2 = _star_pos(si, n)
			var front: bool = sin(_clock * (1.1 if red else 2.4) + TAU * float(si) / 3.0) >= 0.0
			var arm: Color = c_cream if front else c_gold
			if front:
				f.draw_rect(Rect2(sp + Vector2(-2.0, -1.0), Vector2(5.0, 3.0)), c_void)
				f.draw_rect(Rect2(sp + Vector2(-1.0, -2.0), Vector2(3.0, 5.0)), c_void)
			f.draw_rect(Rect2(sp + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), arm)
			f.draw_rect(Rect2(sp + Vector2(0.0, -1.0), Vector2(1.0, 3.0)), arm)
			f.draw_rect(Rect2(sp, Vector2(1.0, 1.0)), c_cream)
		# a small sun glare riding above the sparkles (gold disc, cream core, four rays, a void backing round it)
		if k_in >= 1.0:
			var mp := Vector2(0.0, _head_y - 11.0).round()
			for px: Vector2i in _SUN_VOID:
				f.draw_rect(Rect2(mp + Vector2(px), Vector2.ONE), c_void)
			for gpx: Vector2i in _SUN_GOLD:
				f.draw_rect(Rect2(mp + Vector2(gpx), Vector2.ONE), c_gold)
			f.draw_rect(Rect2(mp, Vector2.ONE), c_cream)
	f.draw_set_transform_matrix(here)
	for q: Dictionary in _parts:
		var pp: Vector2 = (q["p"] as Vector2).round()
		f.draw_rect(Rect2(pp, Vector2(1.0, 1.0)), q["c"] as Color)
