class_name LxWickContact
extends Node2D
## D10 TELLS2 (blind round 6, B #1 / C #10 / K #7: "contact frames are unreadable: who hit whom"; notes
## docs/fullgame/compete/work/D10_TELLS2.md): when a blow lands on Wick at close range, Wick, the foe, the danger shape
## and the flashes stacked on the same few pixels, and a foe standing in front (y-sorted over him) hid his hurt flash.
## Now, on a hit that costs a heart (WickCombat.apply_damage_internal):
##   - RECOIL: his drawn body (sprite, lantern, glow: wick_fx `base`) jolts RECOIL_PX along the knock, away from the
##     blow, holds through the hurt hit-stop and settles back over RECOIL_S. Drawing only: his position, knockback and
##     hitbox are the game's own (WickCombat sets `knock` as before);
##   - FLASH: his whole drawn frame, cream then ice, for FLASH_FRAMES drawn frames on a layer above the night and every
##     actor (LAYER 8, under the letterbox and the HUD), through hit_flash.gdshader as a struck foe's (LxHitVisible): a
##     foe in front can no longer cover the moment he is hit;
##   - CONTACT: a 4-point star where the blow met him (his body's edge toward the attacker) and two short sparks back
##     toward it, above both bodies, STAR_FRAMES frames. The danger shapes stay on the floor under every actor
##     (LxTellReach.add_bystanders).
## Reduced flashes: ice at half strength, every other pixel (the shader's pattern), the star in ice. Never on the
## Invincible Assist ward (it has its own calm feedback). `-- tells2=0` turns it off (A/B).

const LAYER: int = 8 # above the darkness (5), the danger shapes (6), the foe rims (7); under the letterbox (9), HUD (10)
const LAYER_NAME: String = "GazeOverlay" # a world overlay the capture tools keep visible (a child of Wick: no clash)
const NODE_NAME: StringName = &"LxWickContact"
const FLASH_FRAMES: int = 2
const STAR_FRAMES: int = 5
const RECOIL_PX: float = 3.0 ## px the drawn body jolts along the knock (his own knockback carries him on)
const RECOIL_HOLD: float = 0.07 ## s at full jolt (spans the hurt hit-stop, HS_HURT 0.12, with the settle)
const RECOIL_S: float = 0.20 ## s from the blow until the body is back on his feet
const BODY_UP: float = 9.0 ## px from his feet to his body's centre
const EDGE: float = 6.0 ## px from his body's centre to where a blow meets him
const SHADER: Shader = preload("res://luxel/enemies/hit_flash.gdshader")
const C_CREAM: Color = Color("fff4dc")
const C_ICE: Color = Color("c7e5ef")

static var _mat: ShaderMaterial = null


class Star extends Node2D: # the contact star and sparks: no flash material (draw_rect through it would lift to white)
	var owner_fx: LxWickContact = null
	func _draw() -> void:
		if owner_fx != null and is_instance_valid(owner_fx):
			owner_fx._draw_burst(self)
			owner_fx._draw_star(self)


class Edge extends Node2D: # D10 INTEGRATE: a dark 1 px edge round his flash, under it (no flash material)
	var owner_fx: LxWickContact = null
	func _draw() -> void:
		if owner_fx != null and is_instance_valid(owner_fx):
			owner_fx._draw_edge(self)

var host: Node2D = null
var dir: Vector2 = Vector2.ZERO ## the knock (away from the blow)
var contact: Vector2 = Vector2.ZERO ## world point where the blow met him
var hurts: int = 0 ## blows shown (checks read it)
var flash_drawn: int = 0 ## drawn frames that showed his flash (checks read it)
var _t: float = 99.0 ## s since the blow (real time: runs through the hit-stop)
var _f0: int = -99 ## the process frame his flash first drew
var _hit_f: int = -99
var _pending: bool = false
var _drawn: bool = false
var _counted_f: int = -1
var _star: Star = null
var _edge: Edge = null
const BURST_S: float = 0.26 ## D10 INTEGRATE: his coral hurt ring and sparks, drawn here above a foe in front (were in the world)
var _burst_at: Vector2 = Vector2.ZERO
var _burst_v: Array[Vector2] = []


## A blow that cost Wick a heart: `from_pos` the attacker (or the hit's origin), `kdir` his knock (away from it).
static func on_hurt(w: Node2D, from_pos: Vector2, kdir: Vector2) -> void:
	LxWickHurtBeat.on_hurt(w, kdir) # D11 HITLAND: the hurt pose and the heart breaking over him
	if not LxTellReach.enabled() or w == null or not is_instance_valid(w) or not w.is_inside_tree():
		return
	var v: LxWickContact = _make(w)
	if v != null:
		v._start(from_pos, kdir)


## The drawn offset of Wick's body this frame (wick_fx adds it to his sprite's base): the recoil, whole pixels.
static func recoil(w: Node) -> Vector2:
	if not on_for(w):
		return Vector2.ZERO
	var v: LxWickContact = of(w)
	if v == null or v._t >= RECOIL_S or v.dir == Vector2.ZERO:
		return Vector2.ZERO
	var k: float = 1.0 if v._t < RECOIL_HOLD else 1.0 - (v._t - RECOIL_HOLD) / (RECOIL_S - RECOIL_HOLD)
	return (v.dir * RECOIL_PX * clampf(k, 0.0, 1.0)).round()


## True while the contact reads (the recoil): his mercy blink waits, so he is never a see-through smudge at the
## blow (agy on the first contact frames: "a faint translucent smudge on frames 1, 2 and 4").
static func solid(w: Node) -> bool:
	if not on_for(w):
		return false
	var v: LxWickContact = of(w)
	return v != null and v._t < RECOIL_S


static func on_for(w: Node) -> bool:
	return LxTellReach.on and w != null and is_instance_valid(w)


static func of(w: Node) -> LxWickContact:
	if w == null or not is_instance_valid(w):
		return null
	return w.get_node_or_null(NodePath("%s/%s" % [LAYER_NAME, String(NODE_NAME)])) as LxWickContact


static func _make(w: Node2D) -> LxWickContact:
	var cl: CanvasLayer = w.get_node_or_null(LAYER_NAME) as CanvasLayer
	if cl == null:
		cl = CanvasLayer.new()
		cl.name = LAYER_NAME
		cl.layer = LAYER
		cl.follow_viewport_enabled = true
		w.add_child(cl)
	var v: LxWickContact = cl.get_node_or_null(String(NODE_NAME)) as LxWickContact
	if v == null:
		v = LxWickContact.new()
		v.name = NODE_NAME
		v.host = w
		v.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		v.process_mode = Node.PROCESS_MODE_ALWAYS # a pause or a card must never hold a flash on screen
		if _mat == null:
			_mat = ShaderMaterial.new()
			_mat.shader = SHADER
		v.material = _mat
		v._edge = Edge.new()
		v._edge.owner_fx = v
		v._edge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		v._edge.process_mode = Node.PROCESS_MODE_ALWAYS
		cl.add_child(v._edge) # before the flash: drawn under it
		cl.add_child(v)
		v._star = Star.new()
		v._star.owner_fx = v
		v._star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		v._star.process_mode = Node.PROCESS_MODE_ALWAYS
		cl.add_child(v._star)
	return v


func _start(from_pos: Vector2, kdir: Vector2) -> void:
	var body: Vector2 = host.global_position + Vector2(0.0, -BODY_UP)
	var to_blow: Vector2 = from_pos - body
	dir = kdir.normalized() if kdir.length_squared() > 0.0001 else (-to_blow.normalized() if to_blow.length_squared() > 0.01 else Vector2.ZERO)
	var toward: Vector2 = -dir if dir != Vector2.ZERO else Vector2.UP
	contact = (body + toward * EDGE).round()
	_burst_at = host.global_position
	_burst_v.clear()
	var kd: Vector2 = dir if dir != Vector2.ZERO else Vector2.RIGHT
	for _i: int in range(10): # WickCombat's old spawn_sparks(..., 10, coral, 35-100 px/s, 0.26 s)
		_burst_v.append(kd.rotated(randf_range(-0.65, 0.65)) * randf_range(35.0, 100.0))
	_t = 0.0
	_hit_f = Engine.get_process_frames()
	_pending = true
	hurts += 1
	if not host.has_meta(&"lx_rec_draws"): # his next draw notes the frame (LxSpriteSheet._rec_draw)
		host.set_meta(&"lx_rec_draws", [])
	host.queue_redraw()
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	_t += delta
	host.queue_redraw() # the recoil is drawn by Wick
	if _pending or _age() <= STAR_FRAMES or _drawn or _t < BURST_S + 0.05: # (one frame past the star clears it)
		queue_redraw()
		if _star != null: _star.queue_redraw()
		if _edge != null: _edge.queue_redraw()
	else:
		set_process(false)


func _age() -> int:
	return Engine.get_process_frames() - _f0


func _draw() -> void:
	_drawn = false # whatever this draws replaces the last frame's; drawing nothing clears it
	var now: int = Engine.get_process_frames()
	var rec: Variant = host.get_meta(&"lx_rec_draws", null) if (host != null and is_instance_valid(host)) else null
	var drawable: bool = rec is Array and not (rec as Array).is_empty() and host.is_visible_in_tree()
	if _pending:
		if now - _hit_f > 3:
			_pending = false # never got a frame in time: dropped, never shown late
		elif drawable:
			_f0 = now
			_pending = false
	var age: int = now - _f0
	if age < 0 or age >= STAR_FRAMES:
		return
	var fred: bool = LxHudFx.flash_reduced()
	if age < FLASH_FRAMES and drawable:
		var col: Color = C_ICE if (fred or age > 0) else C_CREAM
		col.a = 0.5 if fred else 1.0
		var hx: Transform2D = host.get_global_transform()
		for ev: Variant in rec as Array:
			var en: Array = ev as Array
			if en.size() < 5 or not (en[0] is Texture2D):
				continue
			draw_set_transform_matrix(hx * Transform2D(float(en[5]) if en.size() > 5 else 0.0, en[4] as Vector2, 0.0, en[3] as Vector2)) # the very draw he made (D11: posed)
			draw_texture_rect_region(en[0] as Texture2D, en[1] as Rect2, en[2] as Rect2, col)
			_drawn = true
		draw_set_transform_matrix(Transform2D.IDENTITY)
		if _drawn and _counted_f != now:
			_counted_f = now
			flash_drawn += 1


## The contact: a 4-point star (cream, then rose as it fades; ice when flashes are reduced) on a dark cross, and two
## short sparks back toward the blow. World space (this layer follows the viewport).
func _draw_star(ci: CanvasItem) -> void:
	var age: int = _age()
	if _pending or age < 0 or age >= STAR_FRAMES:
		return
	var fred: bool = LxHudFx.flash_reduced()
	var big: bool = age < 2
	var arm: float = 3.0 if big else 2.0
	var core: Color = (C_ICE if fred else (C_CREAM if big else LxPalette.PAL["rose"] as Color))
	var dark: Color = Color(LxPalette.PAL["void"] as Color, 0.8)
	var p: Vector2 = contact
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		ci.draw_rect(Rect2(p + d * arm - Vector2.ONE, Vector2(3.0, 3.0)), dark)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		for i: int in range(1, int(arm) + 1):
			ci.draw_rect(Rect2(p + d * float(i), Vector2.ONE), core)
	ci.draw_rect(Rect2(p - Vector2.ONE, Vector2(2.0, 2.0)), core)
	if dir == Vector2.ZERO or age > 3:
		return
	var back: Vector2 = -dir
	var ln: float = 5.0 if big else 3.0
	for s: float in [-0.6, 0.6]:
		var sd: Vector2 = back.rotated(s)
		var a: Vector2 = (p + sd * 4.0).round()
		var b: Vector2 = (p + sd * (4.0 + ln)).round()
		ci.draw_line(a, b, dark, 2.0)
		ci.draw_line(a, b, core if not big else LxPalette.PAL["rose"] as Color, 1.0)


## D10 INTEGRATE (TELLS2's open item: "no dark outer edge where he overlaps a ring's cream rim"): on the flash frames his
## frame is drawn in void 1 px out on four sides, under the flash, so the cream-lit Wick never melts into a cream rim.
func _draw_edge(ci: CanvasItem) -> void:
	var now: int = Engine.get_process_frames()
	var rec: Variant = host.get_meta(&"lx_rec_draws", null) if (host != null and is_instance_valid(host)) else null
	if not (rec is Array) or (rec as Array).is_empty() or not host.is_visible_in_tree():
		return
	var age: int = 0 if (_pending and now - _hit_f <= 3) else now - _f0 # this node draws before the flash's own _draw
	if age < 0 or age >= FLASH_FRAMES:
		return
	var col: Color = LxPalette.PAL["void"] as Color
	var hx: Transform2D = host.get_global_transform()
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		for ev: Variant in rec as Array:
			var en: Array = ev as Array
			if en.size() < 5 or not (en[0] is Texture2D):
				continue
			ci.draw_set_transform_matrix(Transform2D(0.0, d) * hx * Transform2D(float(en[5]) if en.size() > 5 else 0.0, en[4] as Vector2, 0.0, en[3] as Vector2))
			ci.draw_texture_rect_region(en[0] as Texture2D, en[1] as Rect2, en[2] as Rect2, col)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## D10 INTEGRATE (TELLS2's open item: "Wick's own coral hurt ring and sparks still draw in the world, under a foe in
## front"): the same ring (2 -> 16 px, 0.24 s) and ten sparks, on this layer above every actor. Real time (_t).
func _draw_burst(ci: CanvasItem) -> void:
	if _pending or _t >= BURST_S:
		return
	var k: float = _t / BURST_S
	var coral: Color = LxPalette.PAL["coral"] as Color
	if _t < 0.24:
		var rk: float = _t / 0.24
		ci.draw_arc(_burst_at.round(), roundf(lerpf(2.0, 16.0, rk)), 0.0, TAU, 32, Color(coral, 1.0 - rk), 2.0 if rk < 0.5 else 1.0)
	for v: Vector2 in _burst_v:
		var p: Vector2 = (_burst_at + v * _t * (1.0 - 0.5 * k)).round()
		ci.draw_rect(Rect2(p, Vector2.ONE), Color(coral, 1.0 - k))
