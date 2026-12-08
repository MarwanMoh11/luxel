class_name LxGuardContact
extends RefCounted
## CHAND_DEFLECT (Marwan, 2026-12-08, the Chandelier: "the deflect happens too far away ... make it directly impact the
## chandelier and then get bounced off"): where a GUARDED hit visibly meets the body it was turned by.
## Which hits count, and when, stays LxHurtShape's (the feet circle + the drawn body's boxes): a hanging boss's feet
## circle sits under her hem and the boxes fill the gaps between her arms, so a bolt is decided up to ~16 px short of
## any pixel she drew. Drawing only: from the decided contact this walks on along the hit's line, through the frame the
## foe drew this frame (pixel alpha, the same record LxHurtShape keeps), to the first opaque pixel within REACH px:
## the turn, its spark and its ricochet happen there, off the face's own normal. A line that never meets the drawn body
## (it clipped the catch circle) returns body=false: the caller draws its ward there (LxDeflectFx's ward arc).

const REACH: float = 28.0 ## how far past the decided contact the visual contact may sit (a bolt flies 5.5 px a frame)
const STEP: float = 0.5
const ALPHA_MIN: float = 0.5
static var _imgs: Dictionary = {} ## tex path -> Image (or null)
static var _sizes: Dictionary = {} ## tex path -> Vector2i frame size
static var enabled: bool = OS.get_environment("LX_GUARD_CONTACT_OFF").is_empty() ## off = the old decided point (A/B)


static func image_for(path: String) -> Image:
	if _imgs.has(path): return _imgs[path] as Image
	var img: Image = null
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	if tex != null:
		img = tex.get_image()
		if img != null and img.is_compressed(): img.decompress()
	_imgs[path] = img
	return img


static func frame_size(path: String) -> Vector2i:
	if _sizes.has(path): return _sizes[path] as Vector2i
	var out := Vector2i.ZERO
	var jp: String = path.get_basename() + ".json"
	if FileAccess.file_exists(jp):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(jp))
		if j is Dictionary and (j as Dictionary).get("frame") is Array and ((j as Dictionary)["frame"] as Array).size() >= 2:
			var fr: Array = (j as Dictionary)["frame"] as Array
			out = Vector2i(int(fr[0]), int(fr[1]))
	_sizes[path] = out
	return out


## {at: world point, n: the face's outward normal, body: whether `at` is on the drawn body}. at = contact when nothing
## better is known (no record, a stale one, no sheet, or the line never reaches a drawn pixel within REACH).
static func find(e: Object, contact: Vector2, d: Vector2) -> Dictionary:
	var dir: Vector2 = d.normalized() if d.length_squared() > 0.0001 else Vector2.RIGHT
	var n0: Vector2 = -dir # no body on the line: the ward faces out of the catch circle round the feet (LxHurtShape)
	if e != null and is_instance_valid(e) and e is Node2D:
		var out_v: Vector2 = contact - LxHurtShape._base(e as Node2D)
		if out_v.length_squared() > 1.0 and out_v.normalized().dot(-dir) > 0.0: n0 = out_v.normalized()
	var out: Dictionary = {"at": contact, "n": n0, "body": false,
		"c": LxHurtShape._base(e as Node2D) if (e != null and is_instance_valid(e) and e is Node2D) else contact - n0 * 8.0}
	var m: Dictionary = _map(e)
	if m.is_empty(): return out
	if _solid(m, contact): # already on the body (the boxes were exact here): back out to the face the line came through
		var back: float = 0.0
		while back < REACH and _solid(m, contact - dir * (back + STEP)): back += STEP
		out["at"] = contact - dir * back; out["n"] = _normal(m, contact - dir * back, dir); out["body"] = true
		return out
	var s: float = STEP
	while s <= REACH:
		var p: Vector2 = contact + dir * s
		if _solid(m, p):
			var face: Vector2 = contact + dir * (s - STEP)
			out["at"] = face; out["n"] = _normal(m, face, dir); out["body"] = true
			return out
		s += STEP
	return out


## The drawn frame as a lookup: image, source position, frame size, anchor, origin, scale, base (world).
static func _map(e: Object) -> Dictionary:
	if not enabled or e == null or not is_instance_valid(e) or not (e is Node2D) or not e.has_meta(LxHurtShape.META): return {}
	var rec_v: Variant = e.get_meta(LxHurtShape.META)
	if not (rec_v is Array) or (rec_v as Array).size() < 7: return {}
	var rec: Array = rec_v as Array
	if Engine.get_process_frames() - int(rec[6]) > LxHurtShape.STALE_FRAMES: return {}
	var img: Image = image_for(str(rec[0]))
	var fs: Vector2i = frame_size(str(rec[0]))
	if img == null or fs.x <= 0: return {}
	var sc: Vector2 = rec[4] as Vector2
	if absf(sc.x) < 0.01 or absf(sc.y) < 0.01: return {}
	return {"img": img, "sp": rec[1] as Vector2, "fs": fs, "an": rec[2] as Vector2, "o": rec[3] as Vector2, "sc": sc,
		"base": LxHurtShape._base(e as Node2D)}


static func _solid(m: Dictionary, p: Vector2) -> bool:
	var sc: Vector2 = m["sc"] as Vector2
	var l: Vector2 = p - (m["base"] as Vector2) - (m["o"] as Vector2)
	var an: Vector2 = m["an"] as Vector2
	var fx: int = int(floorf(l.x / sc.x + an.x))
	var fy: int = int(floorf(l.y / sc.y + an.y))
	var fs: Vector2i = m["fs"] as Vector2i
	if fx < 0 or fy < 0 or fx >= fs.x or fy >= fs.y: return false
	var sp: Vector2 = m["sp"] as Vector2
	var img: Image = m["img"] as Image
	var ix: int = int(sp.x) + fx
	var iy: int = int(sp.y) + fy
	if ix < 0 or iy < 0 or ix >= img.get_width() or iy >= img.get_height(): return false
	return img.get_pixel(ix, iy).a >= ALPHA_MIN


## The face's outward normal at p: away from the drawn pixels within 2 px, kept facing the shot (dot with -dir > 0).
static func _normal(m: Dictionary, p: Vector2, dir: Vector2) -> Vector2:
	var acc := Vector2.ZERO
	for oy: int in range(-2, 3):
		for ox: int in range(-2, 3):
			if ox == 0 and oy == 0: continue
			var o := Vector2(float(ox), float(oy))
			if _solid(m, p + o): acc -= o / o.length_squared()
	if acc.length_squared() < 0.0001: return -dir
	var n: Vector2 = acc.normalized()
	if n.dot(-dir) < 0.2: n = (n + -dir).normalized() # a grazing face still sends the shot back toward the shooter's side
	return n
