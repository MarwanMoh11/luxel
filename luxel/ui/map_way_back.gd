class_name LxMapWayBack
extends RefCounted
## The way back (Marwan, 2026-12-03: "make the player always know where they are and where they came from"; notes
## docs/fullgame/compete/work/D3_O1.md). The door Wick came in by is the exit nearest the point he arrived at: every
## arrival lands just inside the door that leads back (tests/luxel/orientation_check holds that). The corner minimap
## and the floor map mark that door with a pale chevron pointing out of the room.

const NEAR_PX: float = 96.0 ## an arrival this close to an exit came in by it (a waystone or a respawn has no door)

static var _key: String = ""
static var _entry: Dictionary = {}


## The door Wick came into this room by: {"rect": Rect2 (room px), "side": Vector2i (out of the room), "to": String},
## or {} when he didn't come in by a door. Read once per room visit, from where he arrived.
static func entry_exit() -> Dictionary:
	if Lx.world == null or not is_instance_valid(Lx.world) or Lx.state == null:
		return {}
	var key: String = "%d:%s" % [Lx.state.island_id, Lx.state.region_id]
	if key == _key:
		return _entry
	_key = key
	_entry = {}
	var exits_v: Variant = Lx.world.get("exits")
	var bounds_v: Variant = Lx.world.call("get_bounds") if Lx.world.has_method("get_bounds") else Lx.world.get("bounds")
	if not (exits_v is Array) or not (bounds_v is Rect2):
		return _entry
	var sp: Vector2 = Lx.state.spawn_pos
	var bd: float = NEAR_PX
	for ex_v: Variant in (exits_v as Array):
		if not (ex_v is Dictionary):
			continue
		var r: Rect2 = LxMapFormat.to_rect2((ex_v as Dictionary).get("rect", []))
		var d: float = r.get_center().distance_to(sp)
		if r.has_area() and d <= bd:
			bd = d
			_entry = {"rect": r, "to": str((ex_v as Dictionary).get("to_region", ""))}
	if not _entry.is_empty():
		_entry["side"] = LxMapDungeon._infer_dir(_entry["rect"] as Rect2, (bounds_v as Rect2).size)
	return _entry


## Forget the cached door (a new game, a load).
static func clear() -> void:
	_key = ""
	_entry = {}


## A pale chevron at p pointing out of the room through `side`: the way back.
static func draw_chevron(ci: CanvasItem, p: Vector2, side: Vector2i) -> void:
	var d := Vector2(side)
	var n := Vector2(-d.y, d.x)
	var c: Vector2 = p.round() - d
	var pts: Array[Vector2] = [c + d, c + n, c - n, c + n * 2.0 - d, c - n * 2.0 - d]
	for q: Vector2 in pts:
		ci.draw_rect(Rect2(q - Vector2.ONE, Vector2(3.0, 3.0)), LxPalette.PAL["void"] as Color)
	for q2: Vector2 in pts:
		ci.draw_rect(Rect2(q2, Vector2.ONE), LxPalette.PAL["ice"] as Color)
