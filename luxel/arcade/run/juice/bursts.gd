extends RefCounted
## Short world bursts (JUICE, ARCADE_VS_SPEC.md 5.4), a small pool of plain records drawn on one ABOVE layer:
## RING (the level-up's cream ring round Wick, a pickup's twinkle), COLUMN (an evolution's gold column over Wick,
## COLUMN_LIFE s), SPARKS (a chest dropping or a boss falling: palette pixels flung out and falling). They age in
## world seconds only, so a burst started under a held card plays out once the night runs again.

enum Kind { RING, COLUMN, SPARKS }

const MAX := 24
const COLUMN_LIFE := 0.6
const SPARK_N := 10

var _list: Array[Dictionary] = [] # {kind, pos, t, life, r, colour, seed, follow}


func reset() -> void:
	_list.clear()


## A ring at `at` growing to `r` px over `life` s.
func ring(at: Vector2, r: float, life: float, colour := "cream", follow := false) -> void:
	_add({"kind": Kind.RING, "pos": at, "t": 0.0, "life": life, "r": r, "colour": colour, "seed": 0, "follow": follow})


## A gold column over Wick (an evolution).
func column(at: Vector2) -> void:
	_add({"kind": Kind.COLUMN, "pos": at, "t": 0.0, "life": COLUMN_LIFE, "r": 0.0, "colour": "gold", "seed": 0,
		"follow": true})


## SPARK_N pixels flung out of `at`, falling.
func sparks(at: Vector2, colour := "gold") -> void:
	_add({"kind": Kind.SPARKS, "pos": at, "t": 0.0, "life": 0.55, "r": 26.0, "colour": colour,
		"seed": randi() % 997, "follow": false})


func _add(b: Dictionary) -> void:
	if _list.size() >= MAX:
		_list.pop_front()
	_list.append(b)


func step(dt: float) -> void:
	for b: Dictionary in _list:
		b["t"] = float(b["t"]) + dt
	_list = _list.filter(func(b: Dictionary) -> bool: return float(b["t"]) < float(b["life"]))


func count() -> int:
	return _list.size()


## World coordinates; `wick` = Wick's body centre now (bursts that follow him), `top` = the view's top edge (y).
func draw(ci: CanvasItem, wick: Vector2, top: float) -> void:
	for b: Dictionary in _list:
		var u := float(b["t"]) / float(b["life"])
		var at: Vector2 = wick if bool(b["follow"]) else (b["pos"] as Vector2)
		at = at.round()
		var col: Color = LxPalette.PAL[str(b["colour"])]
		match int(b["kind"]):
			Kind.RING:
				var r := roundf(3.0 + float(b["r"]) * (1.0 - (1.0 - u) * (1.0 - u)))
				if u > 0.7:
					col = LxPalette.PAL["mauve"]
				_ring(ci, at, r, col)
				if u < 0.35 and r > 5.0:
					_ring(ci, at, r - 3.0, LxPalette.PAL["gold"])
			Kind.COLUMN:
				var w := 6.0 if u < 0.7 else 4.0
				var h := maxf(at.y - top, 0.0)
				ci.draw_rect(Rect2(at.x - w * 0.5, top, w, h), col)
				ci.draw_rect(Rect2(at.x - 1.0, top, 2.0, h), LxPalette.PAL["cream"])
				for k in 6:
					var y := at.y - fposmod(float(k) * 17.0 + u * 90.0, maxf(h, 1.0))
					ci.draw_rect(Rect2(at.x + (5.0 if k % 2 == 0 else -7.0), roundf(y), 2.0, 2.0), LxPalette.PAL["cream"])
			Kind.SPARKS:
				var s := int(b["seed"])
				for k in SPARK_N:
					var a := float(k) / SPARK_N * TAU + float(s % 7) * 0.3
					var d := float(b["r"]) * u * (0.6 + 0.4 * float((s + k * 13) % 5) / 4.0)
					var p := at + Vector2.from_angle(a) * d + Vector2(0, 30.0 * u * u)
					ci.draw_rect(Rect2(p.round() - Vector2.ONE, Vector2(2.0, 2.0)), col if k % 3 != 0 else LxPalette.PAL["cream"])


## A 2 px ring of radius `r` (outer edge) round the whole-pixel `at`: two 1 px arcs, so no rasterised width can
## fall between pixels.
static func _ring(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	var pts := maxi(24, int(r * 6.0))
	ci.draw_arc(at, r, 0.0, TAU, pts, col, 1.0)
	ci.draw_arc(at, maxf(r - 1.0, 1.0), 0.0, TAU, pts, col, 1.0)
