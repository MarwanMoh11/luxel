extends RefCounted
## STEALFIX (docs/fullgame/compete/work/CUT_KEEPER.md "Steal overlap fix"): where the Curfew Keeper stops to take the
## lantern in the demo's steal (demo_steal.gd), and the way he runs there, so his drawn body never overlaps Wick's.
## Marwan, 2026-12-08: "the curfew keeper overlaps with Wick. That shouldn't be happening." He used to stop 28 px from
## Wick (his mouth's reach) while his body reaches 50 px ahead of his feet, and ran a straight line through Wick.
## The clearances are read from the drawn frames (the hurt files: each frame's opaque columns as boxes, the same
## shapes tests/luxel/steal_overlap_check measures), never guessed:
## - in hand: he stops his furthest forward reach (run, devour, grip, side view) + Wick's widest reach + PAD from Wick,
##   and inhales the lantern from there (V20B KEEPFIX: pulled from Wick's hand into his bell, no claw), Wick knocked back.
## - thrown: he stops where he always did, by the lantern, unless that lands on Wick; then on the lantern's far side
##   from Wick, clear of him by his widest reach (front or back) + Wick's + PAD + his skid into the lunge.
## - the run: straight in from his own side; if that line would cross Wick he goes round, above or below him (a lane
##   where no row of his body meets a row of Wick's), then across, then in.

const KEEPER_SHEET: String = "res://luxel/art/enemies/curfew_keeper.json"
const KEEPER_HURT: String = "res://luxel/art/hurt/enemies/curfew_keeper.json"
const WICK_SHEET: String = "res://luxel/art/wick/wick.json"
const WICK_HURT: String = "res://luxel/art/hurt/wick/wick.json"
const SCENE_ANIMS: Array[String] = ["run", "run_p2", "devour", "devour_p2", "grip", "grip_p2", "eat", "eat_p2"] # his frames from the run on
const ALL_ANIMS: Array[String] = ["vault_tell", "run", "run_p2", "devour", "devour_p2", "grip", "grip_p2", "eat", "eat_p2"]
const PAD: float = 2.0     # px of floor between the two bodies at the closest
const SKID: float = 7.0    # demo_steal's skid into the lunge (26 px/s for 0.2 of the devour) toward the lantern
const LANE_PAD: float = 3.0

## Read once: [his forward reach (side, facing Wick), his widest reach any way, his top, his bottom, Wick's widest
## reach, Wick's top, Wick's bottom], px from the feet. The fallbacks are today's sheets.
static var _m: Array[float] = []


static func _boxes_of(sheet_path: String, hurt_path: String, anims: Array[String], dirs: Array[String]) -> Array:
	var out: Array = [] # [x0, y0, x1, y1] from the feet, side view facing right
	var sheet: Variant = JSON.parse_string(FileAccess.get_file_as_string(sheet_path))
	var hurt: Variant = JSON.parse_string(FileAccess.get_file_as_string(hurt_path))
	if not (sheet is Dictionary) or not (hurt is Dictionary):
		return out
	var frames: Dictionary = (hurt as Dictionary).get("frames", {}) as Dictionary
	var an: Dictionary = (sheet as Dictionary).get("animations", {}) as Dictionary
	for a: String in (anims if not anims.is_empty() else Array(an.keys(), TYPE_STRING, &"", null)):
		var ad: Dictionary = an.get(a, {}) as Dictionary
		var anc: Array = ad.get("anchor", (sheet as Dictionary).get("anchor", [0, 0])) as Array
		for d: String in dirs:
			for r: Variant in ((ad.get("dirs", {}) as Dictionary).get(d, {}) as Dictionary).get("rects", []) as Array:
				var b: Array = frames.get("%d,%d" % [int(r[0]), int(r[1])], []) as Array
				var i: int = 0
				while i + 3 < b.size():
					out.append([float(b[i]) - float(anc[0]), float(b[i + 1]) - float(anc[1]),
						float(b[i + 2]) - float(anc[0]), float(b[i + 3]) - float(anc[1])])
					i += 4
	return out


static func metrics() -> Array[float]:
	if not _m.is_empty():
		return _m
	var kf: float = 50.0; var kw: float = 52.0; var kt: float = -71.0; var kb: float = 2.0
	var ww: float = 21.0; var wt: float = -32.0; var wb: float = 2.0
	var side: Array = _boxes_of(KEEPER_SHEET, KEEPER_HURT, SCENE_ANIMS, ["side"])
	var all_k: Array = _boxes_of(KEEPER_SHEET, KEEPER_HURT, ALL_ANIMS, ["side", "front", "back"])
	var all_w: Array = _boxes_of(WICK_SHEET, WICK_HURT, [], ["side", "front", "back"])
	if not side.is_empty() and not all_k.is_empty() and not all_w.is_empty():
		kf = 0.0; kw = 0.0; kt = 0.0; kb = -999.0; ww = 0.0; wt = 0.0; wb = -999.0
		for q: Array in side: kf = maxf(kf, float(q[2]))
		for q: Array in all_k:
			kw = maxf(kw, maxf(-float(q[0]), float(q[2]))); kt = minf(kt, float(q[1])); kb = maxf(kb, float(q[3]))
		for q: Array in all_w:
			ww = maxf(ww, maxf(-float(q[0]), float(q[2]))); wt = minf(wt, float(q[1])); wb = maxf(wb, float(q[3]))
	_m.assign([kf, kw, kt, kb, ww, wt, wb])
	return _m


## Feet to feet across, with the lantern in Wick's hand (he faces Wick: only his front reaches toward him).
static func hand_dx() -> float:
	var m: Array[float] = metrics()
	return m[0] + m[4] + PAD


## Feet to feet across for any of his frames whichever way he faces.
static func wide_dx() -> float:
	var m: Array[float] = metrics()
	return m[1] + m[4] + PAD


## The Keeper's feet y between these, his rows and Wick's (feet at wy) can meet.
static func band(wy: float) -> Vector2:
	var m: Array[float] = metrics()
	return Vector2(wy + m[5] - m[3] - LANE_PAD, wy + m[6] - m[2] + LANE_PAD)


static func _safe(ctx: Node, p: Vector2) -> bool:
	return ctx == null or not ctx.has_method("is_point_safe") or bool(ctx.call("is_point_safe", p))


## {fx, stand, kpos, path, len}: fx = his side of the light (+1 east); stand = where he stops; kpos = where he starts
## (no further than max_d from the stand); path = the points he runs through, the stand last; len = its length.
## light = the lantern (Wick's hand, or where it lies); mouth = devour's mouth offset (the old thrown stand).
static func place(light: Vector2, wick: Vector2, kpos: Vector2, thrown: bool, ctx: Node, mouth: Vector2, max_d: float) -> Dictionary:
	var fx: float = 1.0 if kpos.x >= light.x else -1.0
	var b: Vector2 = band(wick.y)
	var stand: Vector2 = _stand(light, wick, fx, thrown, mouth, b)
	if not _safe(ctx, stand) and _safe(ctx, _stand(light, wick, -fx, thrown, mouth, b)): # the old fallback: the other side
		fx = -fx
		stand = _stand(light, wick, fx, thrown, mouth, b)
	if thrown and _on_wick(stand, wick, b, wide_dx() + SKID): # both sides by the lantern land on Wick
		fx = signf(light.x - wick.x) if absf(light.x - wick.x) > 0.5 else fx
		stand = Vector2(wick.x + fx * (wide_dx() + SKID), light.y - mouth.y)
	fx = 1.0 if stand.x >= light.x else -1.0 # he faces the light from the side he stands on
	if kpos.distance_to(stand) > max_d:
		kpos = stand + (kpos - stand).normalized() * max_d
	var path: Array[Vector2] = _route(kpos, stand, wick, b, ctx)
	var n: float = 0.0
	var p0: Vector2 = kpos
	for p: Vector2 in path:
		n += p0.distance_to(p); p0 = p
	return {"fx": fx, "stand": stand, "kpos": kpos, "path": path, "len": n}


static func _stand(light: Vector2, wick: Vector2, side: float, thrown: bool, mouth: Vector2, b: Vector2) -> Vector2:
	if not thrown: # beside Wick, his claw at the lantern
		return Vector2(wick.x + side * hand_dx(), light.y - mouth.y)
	var s: Vector2 = light + Vector2(side * (mouth.x + 5.0), -mouth.y) # by the lantern, as always
	if _on_wick(s, wick, b, wide_dx() + SKID) and signf(light.x - wick.x) == side: # on Wick: out past him, same side
		s.x = wick.x + side * (wide_dx() + SKID)
	return s # (the lantern on Wick's other side: place() tries that side)


static func _on_wick(p: Vector2, wick: Vector2, b: Vector2, dx: float) -> bool:
	return absf(p.x - wick.x) < dx and p.y > b.x and p.y < b.y


## Straight in from his own side; round Wick (above or below his band, then across, then in) when that would cross him.
static func _route(kpos: Vector2, stand: Vector2, wick: Vector2, b: Vector2, ctx: Node) -> Array[Vector2]:
	var side: float = signf(stand.x - wick.x)
	var inside: bool = kpos.y > b.x and kpos.y < b.y
	if signf(kpos.x - wick.x) == side and (absf(kpos.x - wick.x) >= absf(stand.x - wick.x) - 0.5 or inside):
		return [stand] as Array[Vector2] # x never comes nearer Wick than the stand (or he backs out from point blank)
	var lanes: Array[float] = [b.x - 2.0, b.y + 2.0]
	if absf(kpos.y - lanes[1]) < absf(kpos.y - lanes[0]):
		lanes.reverse()
	for y: float in lanes:
		var ly: float = y if inside else kpos.y
		var pts: Array[Vector2] = []
		if inside: pts.append(Vector2(kpos.x, ly))
		pts.append(Vector2(stand.x, ly))
		pts.append(stand)
		var ok: bool = true
		for p: Vector2 in pts: ok = ok and _safe(ctx, p)
		if ok or y == lanes[1]:
			return pts
	return [stand] as Array[Vector2]
