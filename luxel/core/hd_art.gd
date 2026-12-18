class_name LxHdArt
extends RefCounted
## The wide look's art twins (LxWideLook; docs/fullgame/hdlook/wide/BRIEF.md "CHANGE", VIEW.md). With the look on, a
## texture loaded from res://luxel/art/<rel>.png is swapped for res://luxel/art_wide/<rel>.png when that twin exists:
## the twin is drawn at 2x density (2x the original's size, imported by Godot like any art so an export can ship it)
## and comes back as an ImageTexture with set_size_override to the original's size, so every rect, anchor, hitbox,
## region and shader sees the 1x numbers while the GPU samples the extra pixels on LxPresent's big canvas (at least 2
## canvas px per world px while the look is on). A twin the same size as its original is used as it is. A twin whose
## size is neither 1x nor 2x is refused (printed once): it could not line up with the walls and colliders.
## The old res://hd_art/ test folder (gdignored) is no longer read: art_wide is the one source of twins.
## The HUD art (luxel/art/ui) is never swapped. Off: every texture is the original, untouched.
## Art kept outside luxel/art (the Arcade's luxel/arcade/art, the finale's luxel/finale/*/art, the arena ground) has its
## twin under res://luxel/art_wide/_luxel/<its path under luxel/> (round 2, BRIEF2.md): twin_path() maps both.

const SRC_PREFIX: String = "res://luxel/art/"
const WIDE_PREFIX: String = "res://luxel/art_wide/"
const LUXEL_PREFIX: String = "res://luxel/"
const OTHER_DIR: String = "_luxel/"
const META_SRC: StringName = &"lx_src"

static var _cache: Dictionary = {}   # png path -> Texture2D (the twin) or null (none); oldest first
## PERF (2026-12-18): the 2x twins are 4x the memory of their originals (all of Bell Isle's ~820 MB), and this cache kept
## every one loaded for the whole session. Past BUDGET the oldest twins nothing else holds any more (the room that used
## them has gone) are let go; a twin still drawn somewhere is never dropped (it would load twice).
const BUDGET: int = 512 * 1024 * 1024
const META_BYTES: StringName = &"lx_bytes"
static var _bytes: int = 0
static var _no_twins: int = -1 # `-- twins=0`, read once
static var _max_tex: int = -1


## The look is on (LxWideLook: `-- widelook=1`, `-- hd=1`, or Options LOOK: WIDE).
static func enabled() -> bool:
	if _no_twins < 0:
		_no_twins = 1 if OS.get_cmdline_user_args().has("twins=0") else 0 # `-- twins=0`: the wide view, 1x art (A/B)
	return _no_twins == 0 and LxWideLook.on()


## The twin of `base` (loaded from `png_path`), or `base` itself when the look is off or there is no usable twin.
static func wrap(png_path: String, base: Texture2D) -> Texture2D:
	if base == null or not enabled():
		return base
	var tw: String = twin_path(png_path)
	if tw == "":
		return base
	if _cache.has(png_path):
		var hit: Variant = _cache[png_path]
		return hit as Texture2D if hit != null else base
	var out: Texture2D = _twin(tw, png_path, Vector2i(base.get_size()))
	_cache[png_path] = out
	if out != null:
		_bytes += bytes_of(out)
		if _bytes > budget():
			_trim(png_path)
	return out if out != null else base


## A texture's memory on the GPU (RGBA8 at its real pixel size; a twin's size override hides that).
static func bytes_of(t: Texture2D) -> int:
	if t == null:
		return 0
	if t.has_meta(META_BYTES):
		return int(t.get_meta(META_BYTES))
	return t.get_width() * t.get_height() * 4


## The budget check again (LxSpriteSheet after a room's sheets are let go).
static func trim() -> void:
	if _bytes > budget():
		_trim("")


## BUDGET, halved on web and phones (their GPU memory is shared with the page or the whole phone).
static func budget() -> int:
	return BUDGET / 2 if (OS.has_feature("web") or OS.has_feature("mobile")) else BUDGET


## The largest texture this device can hold (WebGL reports it; desktop GL 3.3+ GPUs all take 16384). A twin past it
## would fail to upload or be shrunk by the driver: the 1x original is used instead (the look still works, that
## sheet just shows its 1x pixels). PERF 2026-12-18: Wick's twin is 11040 px tall, the Keeper's 8704.
static func max_texture() -> int:
	if _max_tex < 0:
		_max_tex = 16384
		if OS.has_feature("web"):
			var v: Variant = JavaScriptBridge.eval("(function(){try{var g=document.createElement('canvas').getContext('webgl2');return g?g.getParameter(g.MAX_TEXTURE_SIZE):0;}catch(e){return 0;}})()", true)
			if (v is int or v is float) and int(v) >= 2048:
				_max_tex = int(v)
		elif OS.has_feature("mobile"):
			_max_tex = 4096 # unknown here: the safe floor most phones pass
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("max_tex="): _max_tex = maxi(256, a.substr(8).to_int()) # checks: a smaller GPU
	return _max_tex


## Lets go of the oldest cached twins that only this cache still holds, until under BUDGET (`keep` stays).
static func _trim(keep: String) -> void:
	for key: Variant in _cache.keys():
		if _bytes <= budget():
			return
		if str(key) == keep or _cache[key] == null or held_elsewhere(_cache, key):
			continue
		_bytes -= bytes_of(_cache[key] as Texture2D)
		_cache.erase(key)


## Whether anything but dictionary `d` holds the object at `key` (2 = the dictionary and this function's local).
static func held_elsewhere(d: Dictionary, key: Variant) -> bool:
	var o: RefCounted = d[key] as RefCounted
	return o != null and o.get_reference_count() > 2


## Where the twin of `png_path` would live ("" = never twinned: the HUD art, the twins themselves, anything outside
## res://luxel/). luxel/art/<rel> -> art_wide/<rel>; any other luxel/<rel> -> art_wide/_luxel/<rel>.
static func twin_path(png_path: String) -> String:
	if png_path.begins_with(SRC_PREFIX):
		if png_path.begins_with(SRC_PREFIX + "ui/"):
			return ""
		return WIDE_PREFIX + png_path.trim_prefix(SRC_PREFIX)
	if png_path.begins_with(WIDE_PREFIX) or not png_path.begins_with(LUXEL_PREFIX):
		return ""
	return WIDE_PREFIX + OTHER_DIR + png_path.trim_prefix(LUXEL_PREFIX)


static func _twin(path: String, src: String, size1: Vector2i) -> Texture2D:
	if maxi(size1.x, size1.y) * 2 > max_texture(): # its 2x twin would pass this GPU's limit (never load it to look)
		push_warning("LxHdArt: the twin of %s would pass this GPU's %d px textures: the 1x art stays" % [src, max_texture()])
		return null
	var img: Image = null
	if ResourceLoader.exists(path): # imported (the editor ran since it was written)
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			if Vector2i((res as Texture2D).get_size()) == size1:
				res.set_meta(META_SRC, src)
				return res as Texture2D # a 1x twin: as it is
			img = (res as Texture2D).get_image()
	if (img == null or img.is_empty()) and FileAccess.file_exists(path): # written but not imported yet
		img = Image.new()
		if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
			img = null
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	var sz := Vector2i(img.get_width(), img.get_height())
	if sz != size1 and sz % size1 != Vector2i.ZERO:
		push_warning("LxHdArt: %s is %s, not a whole multiple of %s (%s): ignored" % [path, str(sz), str(size1), src])
		return null
	var t := ImageTexture.create_from_image(img)
	if sz != size1:
		t.set_size_override(size1)
	t.set_meta(META_SRC, src)
	t.set_meta(META_BYTES, sz.x * sz.y * 4)
	return t


## The 1x source path of a texture (audits read the 1x PNG: used rects, outlines).
static func src_path(t: Texture2D) -> String:
	if t == null:
		return ""
	if t.has_meta(META_SRC):
		return str(t.get_meta(META_SRC))
	return t.resource_path


static func clear() -> void:
	_cache.clear()
	_bytes = 0


## A texture's 1x pixels (for code that reads art pixels in 1x coordinates).
static func image_1x(t: Texture2D) -> Image:
	if t == null:
		return null
	if t.has_meta(META_SRC):
		var p: String = str(t.get_meta(META_SRC))
		var one: Resource = ResourceLoader.load(p) if ResourceLoader.exists(p) else null
		if one is Texture2D:
			return (one as Texture2D).get_image()
		return Image.load_from_file(p)
	return t.get_image()
