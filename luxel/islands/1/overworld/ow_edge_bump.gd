class_name LxOwEdgeBump
extends Node2D
## Bell Isle overworld: a stop always answers (D4I LEGIBLE, blind review 5.2: "chasm lips and hedges look walkable but
## stop movement (several commands moved 0 px)"; DEMO_STANDARDS 3, NAV-15: "a blocked way gives feedback when bumped (a
## thud and dust), never silence"). When Wick walks into something that stops him and stays stopped for a moment, the
## contact answers by what it is: a chasm lip or the island's edge sheds two pebbles that drop away into the dark, a
## wall puffs stone dust, a hedge, tree or other solid prop sheds leaf flecks; each with a soft sound, at most about once
## a second. Drawn above the darkness so it reads at night. Drawing and sound only: no collision changes.
## Mounted by LxOwTutorialPath on 1:overworld (full game and demo).

const STUCK_S: float = 0.15    # pressing a direction and not moving this long counts as a bump
const AGAIN_S: float = 0.9
const MOVE_EPS: float = 0.3    # px per frame that still counts as stopped (walking is about 1.5)
const LATCH_SKIP_R: float = 24.0 # the Manor bridge latch answers its own bumps (LxOwManorGate)

var bumps: int = 0          # bumps answered this visit (checks read it)
var last_kind: String = ""  # "edge" | "wall" | "leaf"
var _last: Vector2 = Vector2.INF
var _stuck_t: float = 0.0
var _cd: float = 0.0
var _fx: Array[Dictionary] = [] # {p, v, t, life, col, fall}
var _layer: CanvasLayer = null
var _ov: Node2D = null


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "GazeOverlay" # capture tools keep world overlays of this name visible
	_layer.layer = 6
	_layer.follow_viewport_enabled = true
	add_child(_layer)
	_ov = Node2D.new()
	_ov.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_layer.add_child(_ov)
	_ov.draw.connect(_draw_fx)


func _process(dt: float) -> void:
	_age(dt)
	if Lx.state == null or Lx.state.island_id != 1 or Lx.state.region_id != "overworld":
		return
	if not (Lx.root is LxMain) or (Lx.root as LxMain).flow != LxMain.Flow.PLAY:
		return
	step(dt)


## One frame of bump sensing (checks may call it directly with a synthetic dt).
func step(dt: float) -> void:
	_cd = maxf(0.0, _cd - dt)
	if not (Lx.player is LxWick) or not is_instance_valid(Lx.player) or Lx.input == null:
		return
	var w: LxWick = Lx.player as LxWick
	var at: Vector2 = w.global_position
	var moved: float = at.distance_to(_last) if _last.is_finite() else 99.0
	_last = at
	var mv: Vector2 = Lx.input.get_move_vector()
	var busy: bool = (w.has_method("is_dashing") and bool(w.call("is_dashing"))) or bool(w.get("dead"))
	if mv.length() < 0.5 or moved > MOVE_EPS or busy:
		_stuck_t = 0.0
		return
	_stuck_t += dt
	if _stuck_t < STUCK_S or _cd > 0.0 or at.distance_to(LxOwManorGate.CENTER) < LATCH_SKIP_R:
		return
	_cd = AGAIN_S
	_bump(at, _snap8(mv))


func _snap8(v: Vector2) -> Vector2:
	return Vector2.from_angle(snappedf(v.angle(), TAU / 8.0))


func _bump(at: Vector2, dir: Vector2) -> void:
	var world: LxRegionLoader = Lx.world as LxRegionLoader
	if world == null:
		return
	var probe: Vector2 = at + dir * 8.0
	var tile: String = world.tile_at(probe)
	var kind: String = "leaf"
	if tile in ["void", "pit"] or world.is_lethal_void_at(probe):
		kind = "edge"
	elif world.is_solid_tile(tile):
		kind = "wall"
	bumps += 1
	last_kind = kind
	var c: Vector2 = (at + dir * 5.0 + Vector2(0.0, -2.0)).round()
	var back: Vector2 = -dir
	match kind:
		"edge":
			for i: int in 2:
				_fx.append({"p": c + dir * 3.0 + Vector2(float(i * 3 - 1), 0.0), "v": Vector2(dir.x * 6.0, 18.0 + float(i) * 8.0),
						"t": 0.0, "life": 0.7, "col": "stone", "fall": true})
			_puff(c, back, "dusk")
			_sfx("ow_bump_edge", c)
		"wall":
			_puff(c, back, "stone")
			_sfx("ow_bump_stone", c)
		_:
			for i: int in 3:
				var a: float = back.angle() + (float(i) - 1.0) * 0.7
				_fx.append({"p": c, "v": Vector2.from_angle(a) * 14.0 + Vector2(0.0, -6.0), "t": 0.0, "life": 0.5,
						"col": ["jade", "teal", "lime"][i], "fall": true})
			_sfx("ow_bump_leaf", c)


func _puff(c: Vector2, back: Vector2, col: String) -> void:
	for i: int in 3:
		var a: float = back.angle() + (float(i) - 1.0) * 0.9
		_fx.append({"p": c, "v": Vector2.from_angle(a) * 10.0 + Vector2(0.0, -4.0), "t": 0.0, "life": 0.45, "col": col,
				"fall": false})


func _sfx(sid: String, at: Vector2) -> void:
	if Lx.events != null:
		Lx.events.sfx_requested.emit(sid, at, true)


func _age(dt: float) -> void:
	if _fx.is_empty():
		return
	for f: Dictionary in _fx:
		f["t"] = float(f["t"]) + dt
		var v: Vector2 = f["v"] as Vector2
		if bool(f["fall"]):
			v.y += 60.0 * dt
		f["v"] = v
		f["p"] = (f["p"] as Vector2) + v * dt
	_fx = _fx.filter(func(f: Dictionary) -> bool: return float(f["t"]) < float(f["life"]))
	if _ov != null:
		_ov.queue_redraw()


func _draw_fx() -> void:
	for f: Dictionary in _fx:
		var k: float = float(f["t"]) / float(f["life"])
		var a: float = 1.0 - k * k
		LxCueFx.px(_ov, (f["p"] as Vector2).round(), LxPalette.color(str(f["col"])), a)
