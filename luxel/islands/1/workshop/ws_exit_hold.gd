class_name LxWsExitHold
extends LxToy
## The Valet's Workshop (1:manor_r5): the bars that hold a doorway shut from the moment the Clockwork Valet falls until
## Wick has taken the Shutter Hood off its stand (Marwan, 2026-12-04: "you can't leave the room until you pick it up").
## One per exit, placed on the exit's rect (props.size = the rect's size). Wordless: the arena's portcullis stays down
## (iron bars, an ice lock plate, the Hood's colour, never the coral of danger); pushing against it rattles the bars and
## sends a spark of light along a dotted thread from the door to the stand; once the Hood seats, every held door sends
## one. Taking the Hood (`item_shutter_hood`) lifts the bars for good. A room toy, not lock_exits(): Pip, travel and
## saves don't treat the room as a fight. Notes: docs/fullgame/compete/work/D4B_E2.md.

const RISE_S: float = 0.34
const THREAD_S: float = 1.7
const RUN_S: float = 0.9

var held: bool = false
var flag_on: String = "manor_miniboss_done"
var flag_off: String = "item_shutter_hood"
var stand_id: String = "altar_shutter_hood"
var _rise: float = 0.0
var _rattle_cd: float = 0.0
var _jit: float = 0.0
var _thread: float = 0.0
var _thread_wait: float = -1.0
var _layer: CanvasLayer = null
var _ov: Node2D = null


func _toy_setup() -> void:
	kind = "ws_exit_hold"
	size = _parse_size(props.get("size", [16.0, 48.0]), Vector2(16.0, 48.0))
	radius = maxf(size.x, size.y) * 0.5
	flag_on = str(props.get("flag_on", flag_on))
	flag_off = str(props.get("flag_off", flag_off))
	stand_id = str(props.get("stand_id", stand_id))
	z_index = 4
	held = _want()
	_rise = 1.0 if held else 0.0
	_thread_wait = 0.6 if held else -1.0


func _ready() -> void:
	super._ready()
	_layer = CanvasLayer.new()
	_layer.layer = 6
	_layer.follow_viewport_enabled = true
	add_child(_layer)
	_ov = Node2D.new()
	_layer.add_child(_ov)
	_ov.draw.connect(_draw_thread)


func _flag(f: String) -> bool:
	if f.is_empty():
		return false
	if region != null and is_instance_valid(region) and region.has_method("is_flag_set") and bool(region.call("is_flag_set", f)):
		return true
	return Lx.state != null and bool(Lx.state.story_flags.get(f, false))


func _want() -> bool:
	return _flag(flag_on) and not _flag(flag_off)


func is_solid() -> bool:
	return held


func get_solid_rect() -> Rect2:
	return Rect2(pos - size * 0.5, size) if held else Rect2()


func get_draw_rect() -> Rect2:
	return Rect2(pos - size * 0.5, size) if held else Rect2()


## Where the thread runs to: the stand's foot (the altar's drop_at), else the altar itself.
func _stand() -> Vector2:
	var it: LxInteractable = region.call("find_interactable", stand_id) as LxInteractable if region != null and region.has_method("find_interactable") else null
	if it == null:
		return Vector2.INF
	var d: Variant = it.get("drop_at")
	return d as Vector2 if d is Vector2 and (d as Vector2) != Vector2.ZERO else it.pos


func tick(dt: float) -> void:
	super.tick(dt)
	var w: bool = _want()
	if w != held:
		held = w
		if held:
			var arena: Variant = region.get("_arena") if region != null else null
			if arena is LxRegionArena: # the fight's bars were up: they simply stay
				_rise = maxf(_rise, (arena as LxRegionArena).get_rise_progress())
			if _rise < 0.9:
				_emit_sfx("arena_bars_rise")
			_thread_wait = 3.3 # once the Hood has flown home and clasped on
		else:
			_emit_sfx("arena_bars_fall")
			_thread = 0.0
			_thread_wait = -1.0
			if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
				LxDarknessLayer.active_instance.add_burst_light(pos, 48.0, 0.9, 0.5)
	_rise = clampf(_rise + (dt if held else -dt) / RISE_S, 0.0, 1.0)
	_rattle_cd = maxf(0.0, _rattle_cd - dt)
	_jit = maxf(0.0, _jit - dt)
	_thread = maxf(0.0, _thread - dt)
	if _thread_wait >= 0.0:
		_thread_wait -= dt
		if _thread_wait < 0.0 and held:
			_thread = THREAD_S
	var wp: Vector2 = wick_pos()
	if held and _rattle_cd <= 0.0 and wp.x > -9000.0 and Rect2(pos - size * 0.5, size).grow(10.0).has_point(wp):
		_rattle_cd = 1.2
		_jit = 0.25
		_thread = THREAD_S
		_emit_sfx("door_locked")
	queue_redraw()
	if _ov != null:
		_ov.queue_redraw()


func _draw() -> void:
	if _rise <= 0.0:
		return
	var red: bool = LxHudFx.flash_reduced()
	var er := Rect2(-size * 0.5, size)
	if _jit > 0.0 and not red:
		er.position.x += 1.0 if fmod(_jit, 0.1) < 0.05 else -1.0
	var rim: Color = PAL["void"] as Color
	var iron: Color = PAL["stone"] as Color
	var cap: Color = (PAL["cream"] if (_jit > 0.0 or (not red and fmod(_clock, 1.6) < 0.2)) else PAL["ice"]) as Color
	draw_rect(er.grow(1.0), Color(rim, 0.72 * _rise))
	draw_rect(er, Color(PAL["night"] as Color, 0.4 * _rise))
	var vert: bool = er.size.x < er.size.y
	if vert: # bars across a side doorway, sliding in from the wall
		var span: float = maxf(2.0, roundf(er.size.x * _rise))
		var x0: float = roundf(er.end.x - span)
		var by: float = roundf(er.position.y + 2.0)
		while by <= er.end.y - 3.0:
			draw_rect(Rect2(x0, by - 1.0, span, 3.0), rim)
			draw_rect(Rect2(x0, by, span, 1.0), iron)
			by += 5.0
		draw_rect(Rect2(x0 - 1.0, er.position.y, 3.0, er.size.y), rim)
		draw_rect(Rect2(x0, er.position.y + 1.0, 1.0, er.size.y - 2.0), cap)
	else: # bars rising in a north/south doorway
		var span_h: float = maxf(2.0, roundf(er.size.y * _rise))
		var y0: float = roundf(er.end.y - span_h)
		var bx: float = roundf(er.position.x + 2.0)
		while bx <= er.end.x - 3.0:
			draw_rect(Rect2(bx - 1.0, y0, 3.0, span_h), rim)
			draw_rect(Rect2(bx, y0, 1.0, span_h), iron)
			bx += 5.0
		draw_rect(Rect2(er.position.x, y0 - 1.0, er.size.x, 3.0), rim)
		draw_rect(Rect2(er.position.x + 1.0, y0, er.size.x - 2.0, 1.0), cap)
	if _rise >= 1.0: # the lock plate: an ice diamond, the Hood's colour, glowing with the stand
		var c: Vector2 = er.get_center().round()
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4), c + Vector2(4, 0), c + Vector2(0, 4), c + Vector2(-4, 0)]), rim)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3), c + Vector2(3, 0), c + Vector2(0, 3), c + Vector2(-3, 0)]), PAL["ice"] as Color)
		draw_rect(Rect2(c - Vector2(0, 1), Vector2(1, 2)), cap)


## A dotted thread of light from the door to the stand's foot, a spark running along it (above the dark).
func _draw_thread() -> void:
	if _thread <= 0.0 or not held:
		return
	var to: Vector2 = _stand()
	if not to.is_finite():
		return
	var red: bool = LxHudFx.flash_reduced()
	var fade: float = clampf(_thread / 0.6, 0.0, 1.0)
	var run: float = clampf((THREAD_S - _thread) / RUN_S, 0.0, 1.0)
	var from: Vector2 = pos
	var n: int = int(from.distance_to(to) / 6.0)
	var ice: Color = PAL["ice"] as Color
	var cream: Color = PAL["cream"] as Color
	for i: int in n:
		var k: float = float(i) / float(maxi(1, n))
		if k > run:
			break
		_ov.draw_rect(Rect2(from.lerp(to, k).round(), Vector2.ONE), Color(ice, (0.4 if red else 0.7) * fade))
	var sp: Vector2 = from.lerp(to, run).round()
	if run < 1.0:
		_ov.draw_rect(Rect2(sp - Vector2(1, 1), Vector2(3, 3)), Color(cream, fade))
	else:
		var ru: float = clampf((THREAD_S - _thread - RUN_S) / 0.5, 0.0, 1.0)
		_ov.draw_arc(to.round(), roundf(lerpf(4.0, 16.0, ru)), 0.0, TAU, 16, Color(cream, (1.0 - ru) * fade), 1.0)
