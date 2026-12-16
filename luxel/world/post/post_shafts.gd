class_name LxPostShafts
extends RefCounted
## BIG SCREENS D1 SHAFTS (docs/fullgame/bigscreen/WP_D1.md): where light shafts may fall, only from a real opening:
##  - indoors, a window prop (scenery whose prop name has "window"): moonlight slants in from its sill;
##  - indoors, a doorway whose exit leads outdoors (the target region is not a dungeon): moonlight falls in from it;
##  - outdoors, a lit beacon: slow rays round its crown fire (only while it is lit);
##  - per room extras / removals in luxel/world/post/shafts.json ("<island>:<region>": [ {pos, dir, len, w, spread, k,
##    col, kind} ], "off": ["<island>:<region>", ...]).
## Each shaft: {o: Vector2, d: Vector2 (unit), len, w (beam width / rays' inner radius), spread, k, col: Vector3, kind}.

const DATA_PATH: String = "res://luxel/world/post/shafts.json"
const MOON: Vector3 = Vector3(0.62, 0.78, 1.0) ## moonlight (the composite screen-blends it over the night)
const FIRE: Vector3 = Vector3(1.0, 0.74, 0.42)
const MOON_SLANT: Vector2 = Vector2(0.22, 1.0) ## one moon: every window's light slants the same way
const MAX: int = 8
const CROWN_DY: float = -49.0 ## a Bell Isle beacon's fire above its foot (its pool centre is at -22)

static var _outdoor_cache: Dictionary = {}
static var _sheet_cache: Dictionary = {}
static var _data: Dictionary = {}
static var _data_loaded: bool = false


static func data() -> Dictionary:
	if not _data_loaded:
		_data_loaded = true
		var f := FileAccess.open(DATA_PATH, FileAccess.READ)
		if f != null:
			var v: Variant = JSON.parse_string(f.get_as_text())
			if v is Dictionary:
				_data = v as Dictionary
	return _data


## The fixed shafts of a region (windows, doorways to the night, data), built once per region load.
static func build(region: LxRegionLoader) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if region == null or not is_instance_valid(region):
		return out
	var key: String = "%d:%s" % [region.current_island_id, region.current_region_id]
	var d: Dictionary = data()
	if (d.get("off", []) as Array).has(key):
		return out
	var rd: Dictionary = region.region_data
	if region.is_dungeon:
		for s: Variant in (rd.get("scenery", []) as Array):
			if s is Dictionary and str((s as Dictionary).get("prop", "")).contains("window"):
				var sd: Dictionary = s as Dictionary
				var pos: Vector2 = _v2(sd.get("pos"), Vector2.ZERO)
				var fw: float = _frame_w(str(sd.get("sheet", "")), str(sd.get("prop", "")))
				out.append({"o": pos + Vector2(0.0, 1.0), "d": MOON_SLANT.normalized(), "len": 132.0, "w": fw * 0.72,
					"spread": 0.20, "k": 0.90, "col": MOON, "kind": 0})
		var b: Rect2 = region.get_bounds()
		for e: Dictionary in region.exits:
			if not _leads_outdoors(e):
				continue
			var r: Rect2 = _rect(e.get("rect"))
			if r.size == Vector2.ZERO:
				continue
			var dir := Vector2.ZERO
			var o: Vector2 = r.get_center()
			if r.position.y <= b.position.y + 8.0:
				dir = Vector2(0.0, 1.0); o.y = r.position.y
			elif r.end.y >= b.end.y - 8.0:
				dir = Vector2(0.0, -1.0); o.y = r.end.y
			elif r.position.x <= b.position.x + 8.0:
				dir = Vector2(1.0, 0.0); o.x = r.position.x
			elif r.end.x >= b.end.x - 8.0:
				dir = Vector2(-1.0, 0.0); o.x = r.end.x
			else:
				continue
			var wide: float = r.size.x if dir.x == 0.0 else r.size.y
			var sh: Dictionary = {"o": o, "d": (dir + Vector2(dir.y, dir.x).abs() * 0.12).normalized(), "len": 78.0, "w": wide,
				"spread": 0.34, "k": 0.70, "col": MOON, "kind": 0}
			var door_id: String = str(e.get("locked_door_id", ""))
			if door_id != "": # a shut door is no opening: the shaft shows only while it stands open
				for it: LxInteractable in region.get_interactables():
					if it != null and it.id == door_id:
						sh["door"] = it
				if not sh.has("door") and not _flags_met(e.get("requires_flags", [])):
					continue
			out.append(sh)
	for x: Variant in (d.get(key, []) as Array):
		if x is Dictionary:
			var xd: Dictionary = x as Dictionary
			out.append({"o": _v2(xd.get("pos"), Vector2.ZERO), "d": _v2(xd.get("dir"), Vector2.DOWN).normalized(),
				"len": float(xd.get("len", 100.0)), "w": float(xd.get("w", 20.0)), "spread": float(xd.get("spread", 0.2)),
				"k": float(xd.get("k", 0.5)), "col": _v3(xd.get("col"), MOON), "kind": int(xd.get("kind", 0))})
	return out


## Shafts that come and go: rays round each lit beacon's crown fire (outdoors).
static func dynamic(region: LxRegionLoader, out: Array[Dictionary]) -> void:
	if region == null or not is_instance_valid(region) or region.is_dungeon:
		return
	for it: LxInteractable in region.get_interactables():
		if it is LxBeacon and is_instance_valid(it) and (it as LxBeacon).lit:
			out.append({"o": crown(it), "d": Vector2.DOWN, "len": 92.0, "w": 10.0, "spread": 0.0, "k": 0.65, "col": FIRE, "kind": 1})


## Where a beacon's fire burns: its crown, above the pool centre the darkness layer lights from (beacon.gd get_light_pool).
static func crown(it: LxInteractable) -> Vector2:
	return it.global_position + Vector2(0.0, CROWN_DY)


## Lit beacons in the region: [crown, pool centre] (LxPostFx moves a beacon's glow from its pool to its fire).
static func beacon_fires(region: LxRegionLoader) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if region == null or not is_instance_valid(region) or region.is_dungeon:
		return out
	for it: LxInteractable in region.get_interactables():
		if it is LxBeacon and is_instance_valid(it) and (it as LxBeacon).lit:
			var p: Vector4 = it.get_light_pool()
			out.append(PackedVector2Array([crown(it), Vector2(p.x, p.y)]))
	return out


## The nearest MAX shafts that can touch the view (centre `cc`, half size `hv`).
static func pick(all: Array[Dictionary], cc: Vector2, hv: Vector2) -> Array[Dictionary]:
	var near: Array[Dictionary] = []
	for s: Dictionary in all:
		if s.has("door"):
			var dr: Variant = s["door"]
			if not (dr is Object and is_instance_valid(dr) and (dr as Object).get("opened") == true):
				continue
		var o: Vector2 = s["o"] as Vector2
		var reach: float = float(s["len"]) + float(s["w"])
		if absf(o.x - cc.x) <= hv.x + reach and absf(o.y - cc.y) <= hv.y + reach:
			near.append(s)
	if near.size() > MAX:
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["o"] as Vector2).distance_squared_to(cc) < (b["o"] as Vector2).distance_squared_to(cc))
		near.resize(MAX)
	return near


static func _flags_met(v: Variant) -> bool:
	if not (v is Array) or Lx.state == null or not is_instance_valid(Lx.state):
		return v == null or (v is Array and (v as Array).is_empty())
	for f: Variant in (v as Array):
		var k: String = str(f)
		if not (bool(Lx.state.story_flags.get(k, false)) or Lx.state.lit_beacons.has(k)):
			return false
	return true


static func _leads_outdoors(e: Dictionary) -> bool:
	var reg: String = str(e.get("to_region", ""))
	if reg == "":
		return false
	var isl: int = int(e.get("to_island", 1))
	var k: String = "%d:%s" % [isl, reg]
	if not _outdoor_cache.has(k):
		var outdoor: bool = false
		var f := FileAccess.open("res://luxel/islands/%d/%s.json" % [isl, reg], FileAccess.READ)
		if f != null:
			var v: Variant = JSON.parse_string(f.get_as_text())
			outdoor = v is Dictionary and not bool((v as Dictionary).get("is_dungeon", false))
		_outdoor_cache[k] = outdoor
	return bool(_outdoor_cache[k])


static func _frame_w(sheet: String, prop: String) -> float:
	var k: String = sheet + "/" + prop
	if not _sheet_cache.has(k):
		var w: float = 24.0
		var f := FileAccess.open("res://luxel/art/props/%s.json" % sheet, FileAccess.READ)
		if f != null:
			var v: Variant = JSON.parse_string(f.get_as_text())
			if v is Dictionary:
				var pd: Variant = ((v as Dictionary).get("props", v) as Dictionary).get(prop)
				if pd is Dictionary and (pd as Dictionary).get("frame") is Array:
					w = float(((pd as Dictionary)["frame"] as Array)[0])
		_sheet_cache[k] = w
	return float(_sheet_cache[k])


static func _v2(v: Variant, fb: Vector2) -> Vector2:
	return Vector2(float((v as Array)[0]), float((v as Array)[1])) if (v is Array and (v as Array).size() >= 2) else fb


static func _v3(v: Variant, fb: Vector3) -> Vector3:
	return Vector3(float((v as Array)[0]), float((v as Array)[1]), float((v as Array)[2])) if (v is Array and (v as Array).size() >= 3) else fb


static func _rect(v: Variant) -> Rect2:
	if v is Array and (v as Array).size() >= 4:
		var a: Array = v as Array
		return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
	return Rect2()
