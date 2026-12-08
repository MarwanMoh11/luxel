class_name LxDoorGapSnap
extends RefCounted
## Doors belong IN the wall gap they close, not on the floor tile in front of it.
## Many authored rooms place a door one tile inside the room (e.g. y=24 under a
## north-wall gap at row 0), so the closed door floated in front of the opening.
## At spawn, a door-kind interactable that sits one tile in front of a gap of its
## exact width (walls on both sides) is moved into that gap; one half a tile (or 1.5 tiles) off the grid of a gap
## is moved into it too. Doors already in a
## gap, or not next to one, are left alone. Opt out per door with props.gap_snap = false.

static func is_door_kind(kind: String) -> bool:
	return kind == "door" or kind == "tone_door" or kind.ends_with("_door")

static func snap_spec(spec: Dictionary, grid: Array[PackedStringArray], tile_size: int) -> Dictionary:
	if tile_size <= 0 or grid.is_empty(): return spec
	if not is_door_kind(str(spec.get("kind", ""))): return spec
	var props: Dictionary = spec.get("props", {}) if spec.get("props", {}) is Dictionary else {}
	if props.get("gap_snap", true) == false: return spec
	if str(props.get("door_type", props.get("door_kind", ""))) == "bridge_platform": return spec
	var p_raw: Variant = spec.get("pos", null)
	if not (p_raw is Array) or (p_raw as Array).size() < 2: return spec
	var pos := Vector2(float(p_raw[0]), float(p_raw[1]))
	var s_raw: Variant = props.get("size", [32.0, 16.0])
	var size := Vector2(32.0, 16.0)
	if s_raw is Array and (s_raw as Array).size() >= 2: size = Vector2(float(s_raw[0]), float(s_raw[1]))
	var ts: float = float(tile_size)
	var horiz: bool = size.x >= size.y
	if _rect_in_gap(grid, pos, size, ts, horiz): return spec
	# Aligned doors move a whole tile; doors off the tile grid move half a tile, then a tile and a half.
	var edge: float = fposmod((pos.y - size.y * 0.5) if horiz else (pos.x - size.x * 0.5), ts)
	var steps: Array[float] = []
	if is_zero_approx(edge): steps.append(ts)
	else: steps.append_array([ts * 0.5, ts * 1.5])
	# Outward first (toward the nearer map edge), then the other side.
	var h: float = float(grid.size()) * ts; var w: float = float(grid[0].size()) * ts
	var out_sign: float = -1.0
	if horiz and pos.y > h * 0.5: out_sign = 1.0
	if not horiz and pos.x > w * 0.5: out_sign = 1.0
	for step: float in steps:
		for sgn: float in [out_sign, -out_sign]:
			var q: Vector2 = pos + (Vector2(0.0, sgn * step) if horiz else Vector2(sgn * step, 0.0))
			if _rect_in_gap(grid, q, size, ts, horiz):
				var out: Dictionary = spec.duplicate(true)
				out["pos"] = [q.x, q.y]
				return out
	return spec

## True when the door rect lies on whole tiles that are open, with wall tiles on both flanks.
static func _rect_in_gap(grid: Array[PackedStringArray], pos: Vector2, size: Vector2, ts: float, horiz: bool) -> bool:
	var x0: float = pos.x - size.x * 0.5; var y0: float = pos.y - size.y * 0.5
	if not is_zero_approx(fposmod(x0, ts)) or not is_zero_approx(fposmod(y0, ts)): return false
	var c0: int = int(roundf(x0 / ts)); var c1: int = int(roundf((x0 + size.x) / ts)) - 1
	var r0: int = int(roundf(y0 / ts)); var r1: int = int(roundf((y0 + size.y) / ts)) - 1
	return _in_gap(grid, c0, c1, r0, r1, horiz, 0)

static func _wall(grid: Array[PackedStringArray], c: int, r: int) -> bool:
	if r < 0 or r >= grid.size() or c < 0 or c >= grid[r].size(): return true
	return grid[r][c] == "wall"

static func _in_gap(grid: Array[PackedStringArray], c0: int, c1: int, r0: int, r1: int, horiz: bool, d: int) -> bool:
	if horiz:
		for r: int in range(r0 + d, r1 + d + 1):
			if not (_wall(grid, c0 - 1, r) and _wall(grid, c1 + 1, r)): return false
			for c: int in range(c0, c1 + 1):
				if _wall(grid, c, r): return false
		return true
	for c: int in range(c0 + d, c1 + d + 1):
		if not (_wall(grid, c, r0 - 1) and _wall(grid, c, r1 + 1)): return false
		for r: int in range(r0, r1 + 1):
			if _wall(grid, c, r): return false
	return true
