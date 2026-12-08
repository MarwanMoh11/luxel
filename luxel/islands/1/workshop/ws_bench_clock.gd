class_name LxWsBenchClock
extends LxToy
## The Valet's Workshop (1:manor_r5): one of the Clockwork Valet's spare tick clocks, standing still on a workbench.
## In the fight (luxel/bosses/clockwork_valet/valet_clocks.gd) he turns his back on Wick to wind one: it plays the tick
## clock's own wind-up (key turning, alarm shaking) while a thin gold ring closes round it and its dial glows; then it
## hops down onto the floor in front of the bench and wakes as a `tick_clock` enemy (once started it winds itself, even
## if his key is hit). If Wick stands by its landing too long, or the Valet falls first, it runs back down where it
## stands. Bolts pass it by: it is still only a clock.
## Never saved: every load and every reset of the fight puts it back on its bench.
## Props: top [dx,dy] (its feet on the bench top, from pos), land [dx,dy] (the floor spot it hops to, from pos),
## z (draw layer; 1 for a bench on the south wall, whose own sprite sorts below the clock's spot).

enum St { SLEEP, WIND, HOP, LANDED, GONE }

const SHEET: String = "res://luxel/art/enemies/tick_clock.json"
const HOP_S: float = 0.36
const HOP_H: float = 10.0
const RUN_DOWN_S: float = 0.5

var st: int = St.SLEEP
var wind: float = 0.0
var top_off: Vector2 = Vector2(0.0, -18.0)
var land_off: Vector2 = Vector2(0.0, 14.0)
var _hop_t: float = 0.0
var _down_t: float = 0.0
var _sheet: LxSpriteSheet = null


func _toy_setup() -> void:
	kind = "ws_bench_clock"
	radius = 5.0
	top_off = LxMapFormat.to_vec2(props.get("top", [0, -18]), top_off)
	land_off = LxMapFormat.to_vec2(props.get("land", [0, 14]), land_off)
	z_index = int(props.get("z", 0))
	_sheet = LxSpriteSheet.load_sheet(SHEET)
	rest()


func land_pos() -> Vector2:
	return pos + land_off


func top_pos() -> Vector2:
	return pos + top_off


func is_ready() -> bool:
	return st == St.SLEEP


func is_landed() -> bool:
	return st == St.LANDED


func rest() -> void:
	st = St.SLEEP
	wind = 0.0
	_hop_t = 0.0
	_down_t = 0.0
	queue_redraw()


func begin_wind() -> void:
	st = St.WIND
	wind = 0.0
	_emit_sfx("clockwork_chime")


func set_wind(p: float) -> void:
	wind = clampf(p, 0.0, 1.0)


## Given up on: it runs back down on its bench (it shakes a moment).
func run_down() -> void:
	if st != St.WIND:
		return
	rest()
	_down_t = RUN_DOWN_S
	_emit_sfx("shield_clang")


func hop() -> void:
	st = St.HOP
	_hop_t = 0.0
	_emit_sfx("footstep_wood")


## The real tick clock has taken over from here.
func take_away() -> void:
	st = St.GONE
	queue_redraw()


func on_hit(_hit: LxHit) -> bool:
	return false


func tick(dt: float) -> void:
	super.tick(dt)
	if st == St.HOP:
		_hop_t += dt
		if _hop_t >= HOP_S:
			st = St.LANDED
			_emit_sfx("footstep_wood")
	_down_t = maxf(0.0, _down_t - dt)
	if st != St.SLEEP or _down_t > 0.0:
		queue_redraw()


func get_light_pool() -> Vector4:
	if st == St.WIND or st == St.HOP or st == St.LANDED:
		var at: Vector2 = _foot() + Vector2(0.0, -9.0)
		return Vector4(pos.x + at.x, pos.y + at.y, 14.0 + 8.0 * wind, 0.55)
	return Vector4.ZERO


func save_state() -> Dictionary:
	return {}


func load_state(_d: Dictionary) -> void:
	rest()


func _foot() -> Vector2:
	match st:
		St.HOP:
			var u: float = clampf(_hop_t / HOP_S, 0.0, 1.0)
			return top_off.lerp(land_off, u) + Vector2(0.0, -HOP_H * sin(PI * u))
		St.LANDED:
			return land_off
	return top_off


func _draw() -> void:
	if st == St.GONE or _sheet == null:
		return
	var foot: Vector2 = _foot().round()
	var fred: bool = LxHudFx.flash_reduced()
	var face: Vector2 = Vector2.DOWN
	if st == St.HOP and (land_off - top_off).length() > 1.0:
		face = (land_off - top_off).normalized()
	# Asleep it is just a clock on the bench (legs folded away, run down, stopped at ten past ten); being wound it
	# plays its own wind-up scrubbed by the wind (the key turns, its eyes fill, the legs unfold); then its own hop;
	# landed it waddles in place (D4E). Falls back to the old routine / tell where the sheet lacks them.
	var anim: String = "routine"
	var t: float = _clock
	match st:
		St.SLEEP:
			anim = "bench_sleep"
			t = 0.0
		St.WIND:
			anim = "bench_wind"
			t = wind * LxBrainDraw.anim_len(_sheet, "bench_wind") * 0.999
		St.HOP:
			anim = "bench_hop"
			t = _hop_t
	if not _sheet.animations.has(anim):
		anim = "tell" if st == St.WIND else "routine"
		t = _clock if st != St.SLEEP else 0.0
	if _down_t > 0.0 and not fred:
		t = 0.0
		foot += Vector2(1.0 if int(_clock * 30.0) % 2 == 0 else -1.0, 0.0)
	_sheet.draw_actor(self, foot, anim, face, t)
	if st != St.WIND:
		return
	# The wind-up: a thin ring closing in on it, rose, cream for its last moment (no fills, no chevrons; Round 2, D4L: a
	# foe on its way is rose, never Wick's gold).
	var c: Vector2 = foot + Vector2(0.0, -10.0) # round its dial (the seated clock's face is ~10 px up)
	var r: float = roundf(lerpf(15.0, 7.0, wind))
	var col: Color = (PAL["cream"] if wind > 0.85 else PAL["rose"]) as Color
	var spin: float = 0.0 if fred else _clock * 2.0
	draw_arc(c, r, 0.0, TAU, 20, Color(PAL["void"] as Color, 0.6), 3.0)
	var segs: int = 8
	for i: int in range(segs):
		var a0: float = spin + float(i) * TAU / float(segs)
		draw_arc(c, r, a0, a0 + TAU / float(segs) * 0.5, 4, col, 1.0)
