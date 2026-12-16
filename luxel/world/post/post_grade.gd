class_name LxPostGrade
extends RefCounted
## BIG SCREENS D1 GRADE (docs/fullgame/bigscreen/WP_D1.md): the colour grade of a place, from luxel/data/grades.json.
## A place is "<island>:<region>" (e.g. "1:manor_r4"); the first entry of `places` whose `match` glob fits wins, else
## `default`. Each grade: `shadow` / `high` split-tone tints (normalised here to luma 1, so a tint never brightens or
## darkens by itself), `sat`, `gain`, `gamma` (exponents; > 1 deepens the mids), `lift` (signed; fades to 0 at black, so
## the night is never lifted), `k` (how much of it). Applied by darkness_composite.gdshader (lx_grade) on the night veil's
## output before the vignette and the cue flashes, so cue colours and the HUD are untouched.

const PATH: String = "res://luxel/data/grades.json"
const KEYS: Array[String] = ["shadow", "high", "sat", "gain", "gamma", "lift", "k"]

static var _data: Dictionary = {}
static var _loaded: bool = false


static func data() -> Dictionary:
	if not _loaded:
		_loaded = true
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var v: Variant = JSON.parse_string(f.get_as_text())
			if v is Dictionary:
				_data = v as Dictionary
	return _data


## Test hook: forget the cached file (after a test rewrites it in memory).
static func reload() -> void:
	_loaded = false
	_data = {}


static func neutral() -> Dictionary:
	return {"shadow": Vector3.ONE, "high": Vector3.ONE, "sat": 1.0, "gain": Vector3.ONE, "gamma": Vector3.ONE,
		"lift": Vector3.ZERO, "k": 0.0}


## The grade for a place, as shader-ready values (Vector3s and floats).
static func for_place(island: int, region: String) -> Dictionary:
	var d: Dictionary = data()
	var key: String = "%d:%s" % [island, region]
	var src: Dictionary = d.get("default", {}) as Dictionary
	for p: Variant in (d.get("places", []) as Array):
		if p is Dictionary and key.match(str((p as Dictionary).get("match", "")).strip_edges()):
			src = p as Dictionary
			break
	var g: Dictionary = neutral()
	g["k"] = 1.0
	for k: String in KEYS:
		if src.has(k):
			g[k] = _val(src[k], g[k])
	g["shadow"] = _unit(g["shadow"] as Vector3)
	g["high"] = _unit(g["high"] as Vector3)
	g["name"] = str(src.get("match", "default"))
	return g


static func _val(v: Variant, fb: Variant) -> Variant:
	if fb is Vector3:
		if v is Array and (v as Array).size() >= 3:
			var a: Array = v as Array
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
		if v is float or v is int:
			return Vector3.ONE * float(v)
		return fb
	return float(v) if (v is float or v is int) else fb


## A tint scaled to luma 1 (the composite's lum weights).
static func _unit(t: Vector3) -> Vector3:
	var y: float = t.x * 0.299 + t.y * 0.587 + t.z * 0.114
	return t / y if y > 0.001 else Vector3.ONE


## a -> b by t (every key).
static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var o: Dictionary = {}
	for k: String in KEYS:
		var va: Variant = a.get(k)
		var vb: Variant = b.get(k)
		if va is Vector3 and vb is Vector3:
			o[k] = (va as Vector3).lerp(vb as Vector3, t)
		else:
			o[k] = lerpf(float(va), float(vb), t)
	return o
