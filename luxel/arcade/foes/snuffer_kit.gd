extends RefCounted
## The swarm Snuffer's clips for horde_draw.gd: the half-size sheet tools/arcade/swarm_snuffer_gen.py makes from the
## Mire Snuffer. A clip is one row of the sheet (frames left to right) as its own texture, plus a cream "flash" copy
## for hits and frost. The three looks share the one sheet.

const SHEET := "res://luxel/arcade/art/swarm_snuffer.png"
const TABLE := "res://luxel/arcade/art/swarm_snuffer.json"

var data: Dictionary = {}
var looks: Array[String] = ["tin", "soot", "dent"]

var _body: Texture2D
var _flash: Texture2D
var _size := Vector2(24.0, 22.0)
var _anchor := Vector2(12.0, 17.0)
var _cache := {}


func load_meta() -> void:
	if not data.is_empty() or not FileAccess.file_exists(TABLE):
		return
	data = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	_size = Vector2(data["frame"][0], data["frame"][1])
	_anchor = Vector2(data["anchor"][0], data["anchor"][1])
	_body = LxHdArt.wrap(SHEET, load(SHEET) as Texture2D)
	if _body == null:
		return
	_flash = _silhouette(_body, LxPalette.PAL["cream"])


## The views a clip has.
func dirs(anim: String) -> Array[String]:
	load_meta()
	var views: Array[String] = []
	views.assign(((data.get("clips", {}) as Dictionary).get(anim, {}) as Dictionary).keys())
	return views


## {tex: {body, flash}, rimmed (same), size, anchor, frames, ms, total} for `anim` seen from `dir`.
func clip(anim: String, dir: String, look: String) -> Dictionary:
	load_meta()
	var key := "%s/%s/%s" % [anim, dir, look]
	if _cache.has(key):
		return _cache[key]
	var views: Dictionary = (data.get("clips", {}) as Dictionary).get(anim, {})
	var c: Dictionary = views.get(dir, views.get("front", {}))
	var frames := int(c.get("frames", 1))
	var lens := PackedFloat32Array(c.get("ms", []))
	while lens.size() < frames:
		lens.append(120.0)
	var total := 0.0
	for one in lens:
		total += one
	var region := Rect2(0.0, float(c.get("row", 0)) * _size.y, _size.x * frames, _size.y)
	var tex := {"body": _cut(_body, region), "flash": _cut(_flash, region)}
	var out := {"tex": tex, "rimmed": tex, "size": _size, "anchor": _anchor, "frames": frames, "ms": lens,
		"total": total}
	_cache[key] = out
	return out


static func _cut(t: Texture2D, region: Rect2) -> Texture2D:
	if t == null:
		return null
	var a := AtlasTexture.new()
	a.atlas = t
	a.region = region
	return a


## Every opaque pixel of `t` in one colour (the hit and frost flash).
static func _silhouette(t: Texture2D, tint: Color) -> Texture2D:
	var img := LxHdArt.image_1x(t)
	if img.get_format() != Image.FORMAT_RGBA8: img.convert(Image.FORMAT_RGBA8)
	var px := img.get_data()
	var rgb := PackedByteArray([tint.r8, tint.g8, tint.b8])
	for at in range(0, px.size(), 4):
		if px[at + 3] >= 128:
			px[at] = rgb[0]
			px[at + 1] = rgb[1]
			px[at + 2] = rgb[2]
			px[at + 3] = 255
	return ImageTexture.create_from_image(Image.create_from_data(img.get_width(), img.get_height(), false,
		Image.FORMAT_RGBA8, px))
