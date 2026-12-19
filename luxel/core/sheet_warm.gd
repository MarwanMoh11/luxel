class_name LxSheetWarm
extends RefCounted
## PERF (2026-12-19, his "micro freezes, e.g. every time I break a chain from the chandelier"): a boss's damage stages
## are separate sheets (chandelier_d1..d5, clockwork_valet_d1..d3), and the first draw of a new stage loaded it on the
## spot: the 1x texture, its 2x twin (wide look: ~54 MiB decoded, uploaded, read back and uploaded again) and the 1x
## audit image (rims, lights) read in full. 70-125 ms in one frame, on a chain snap with no designed hit-stop.
## Now the boss names the stages it may reach next (want()) and they are built here a little each frame from the frame
## banks tools/opengame/bake_boss_frames.gd writes next to each PNG (<sheet>.res: the sheet's own RGBA pixels in zstd
## strips, so no GPU readback and no image decode): the texture (the 2x twin with the look on), the audit image and the
## hurt shapes. When the swap comes the sheet is already in LxSpriteSheet's cache. Same pixels, same JSON, same size
## (a twin keeps its 1x size override), so frames, pivots, hurt shapes and fight numbers are unchanged.
## Only a few stages ahead are held at once (web memory); a stage without a bank loads the old way. `-- warm=0` = off.

const BUDGET_US: int = 3000 ## work per frame

static var _jobs: Array[Dictionary] = [] # {json, owner, step, data, bank1, bank2, img1, img2, i, wide}
static var _held: Dictionary = {} # json path -> [owner instance id, LxSpriteSheet] (kept out of the cache's trim)
static var _hooked: bool = false
static var _off: int = -1
static var _log: bool = OS.get_cmdline_user_args().has("warm_log")


static func enabled() -> bool:
	if _off < 0:
		_off = 1 if OS.get_cmdline_user_args().has("warm=0") else 0
	return _off == 0


## Build these sheets in the background for `owner` (a boss node); they are held while it lives. Sheets already cached
## or queued are skipped. Holds for this owner that are not in `paths` any more are let go.
static func want(owner: Object, paths: Array[String]) -> void:
	if not enabled() or owner == null:
		return
	var oid: int = owner.get_instance_id()
	for key: Variant in _held.keys():
		if int((_held[key] as Array)[0]) == oid and not paths.has(str(key)):
			_held.erase(key)
	for p: String in paths:
		if _held.has(p) and (_held[p] as Array)[1] != LxSpriteSheet._cache.get(p, null):
			_held.erase(p) # the cache moved on (a look swap): build it again
		if _held.has(p) or _queued(p):
			continue
		var cached: Variant = LxSpriteSheet._cache.get(p, null)
		if cached is LxSpriteSheet:
			_held[p] = [oid, cached]
			continue
		_jobs.append({"json": p, "owner": oid, "step": 0, "i": 0, "wide": LxHdArt.enabled()})
	_hook()


## Small sheets a fight brings in later (its minions): loaded now, while its room loads, with their audit image and
## hurt shapes, so the first one to appear costs nothing (10-20 ms each before, wide look).
static func now(paths: Array) -> void:
	if not enabled():
		return
	for p: String in paths:
		prime(LxSpriteSheet.load_sheet(p))


## A loaded sheet's audit image (read in full by the first used_src: rims, lights, the Keeper's eye) and hurt shapes.
static func prime(sh: LxSpriteSheet) -> void:
	if sh == null or sh.tex == null or not enabled():
		return
	LxSpriteSheet.used_src(sh.tex, Rect2(0.0, 0.0, 1.0, 1.0))
	LxHurtShape._frames_for(LxHdArt.src_path(sh.tex))


static func _queued(p: String) -> bool:
	for j: Dictionary in _jobs:
		if str(j["json"]) == p:
			return true
	return false


static func _hook() -> void:
	if _hooked or _jobs.is_empty():
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_hooked = true
	tree.process_frame.connect(_tick)


static func _tick() -> void:
	for key: Variant in _held.keys(): # owners gone (room left, boss freed): their stages may be trimmed again
		if not is_instance_id_valid(int((_held[key] as Array)[0])):
			_held.erase(key)
	var until: int = Time.get_ticks_usec() + BUDGET_US
	while not _jobs.is_empty() and Time.get_ticks_usec() < until:
		var j: Dictionary = _jobs[0]
		var t0: int = Time.get_ticks_usec()
		var st: int = int(j["step"])
		if not is_instance_id_valid(int(j["owner"])) or bool(j["wide"]) != LxHdArt.enabled() or not _step(j, until):
			_jobs.pop_front()
		if _log: print("WARM %s step %d %d us" % [str(j["json"]).get_file(), st, Time.get_ticks_usec() - t0])
	if _jobs.is_empty() and _hooked:
		_hooked = false
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_tick)


## One piece of work. False = the job is finished (or given up).
static func _step(j: Dictionary, until: int) -> bool:
	var json: String = str(j["json"])
	match int(j["step"]):
		0: # the JSON, the banks
			if LxSpriteSheet._cache.get(json, null) is LxSpriteSheet:
				_held[json] = [int(j["owner"]), LxSpriteSheet._cache[json]]
				return false
			var data: Dictionary = LxSpriteSheet._read_json(json)
			var png: String = json.get_base_dir().path_join(str(data.get("sheet", "")))
			var b1: String = png.get_basename() + ".res"
			if data.is_empty() or not ResourceLoader.exists(b1):
				return false
			j["data"] = data
			j["png"] = png
			j["bank1"] = ResourceLoader.load(b1)
			if _stale(j["bank1"] as Resource, png):
				return false
			if bool(j["wide"]):
				var tw: String = LxHdArt.twin_path(png)
				var b2: String = tw.get_basename() + ".res"
				if tw == "" or not ResourceLoader.exists(b2):
					return false
				j["bank2"] = ResourceLoader.load(b2)
				if _stale(j["bank2"] as Resource, tw):
					return false
			j["step"] = 1
		1: # the 1x pixels (the audit image; the texture itself in the classic look)
			if _fill(j, "bank1", "img1", 1, until):
				j["step"] = 2 if bool(j["wide"]) else 3
				j["i"] = 0
		2: # the 2x twin's pixels
			if _fill(j, "bank2", "img2", 2, until):
				j["step"] = 3
		3: # the texture, the sheet, the audit image, the hurt shapes
			var img1: Image = j["img1"] as Image
			var png: String = str(j["png"])
			var tex: ImageTexture
			if bool(j["wide"]):
				var img2: Image = j["img2"] as Image
				tex = ImageTexture.create_from_image(img2)
				tex.set_size_override(img1.get_size())
				tex.set_meta(LxHdArt.META_BYTES, img2.get_width() * img2.get_height() * 4)
			else:
				tex = ImageTexture.create_from_image(img1)
			tex.set_meta(LxHdArt.META_SRC, png)
			var data: Dictionary = j["data"] as Dictionary
			var sheet := LxSpriteSheet.new()
			sheet.tex = tex
			var an: Variant = data.get("animations", {})
			if an is Dictionary:
				sheet.animations = an as Dictionary
			var pr: Variant = data.get("props", {})
			if pr is Dictionary:
				sheet.props = pr as Dictionary
			sheet.default_anchor = LxSpriteSheet._to_vec2(data.get("anchor", null), Vector2.ZERO)
			if not (LxSpriteSheet._cache.get(json, null) is LxSpriteSheet): # nobody loaded it meanwhile
				LxSpriteSheet._cache[json] = sheet
				LxSpriteSheet._touch_lru(json)
			_held[json] = [int(j["owner"]), LxSpriteSheet._cache[json]]
			if not LxSpriteSheet._img_cache.has(png):
				LxSpriteSheet._img_cache[png] = img1
				LxSpriteSheet._img_room(png)
			LxHurtShape._frames_for(png)
			LxSpriteSheet._trim_bytes(json)
			return false
	return true


## Decodes the bank's strips into one image until `until`. True when every strip is in.
static func _fill(j: Dictionary, bank_key: String, img_key: String, d: int, until: int) -> bool:
	var bank: Resource = j[bank_key] as Resource
	var cell: Vector2i = bank.get_meta(&"cell") as Vector2i
	var grid: Vector2i = bank.get_meta(&"grid") as Vector2i
	var group: int = int(bank.get_meta(&"group"))
	var parts: Array = bank.get_meta(&"frames") as Array
	var fs: Vector2i = cell * d
	if not j.has(img_key):
		j[img_key] = Image.create_empty(grid.x * fs.x, grid.y * fs.y, false, Image.FORMAT_RGBA8)
	var img: Image = j[img_key] as Image
	var per_row: int = ceili(float(grid.x) / float(group))
	var i: int = int(j["i"])
	while i < parts.size():
		var row: int = i / per_row
		var col: int = (i % per_row) * group
		var w: int = mini(group, grid.x - col) * fs.x
		var bytes: PackedByteArray = (parts[i] as PackedByteArray).decompress(w * fs.y * 4, FileAccess.COMPRESSION_ZSTD)
		var strip: Image = Image.create_from_data(w, fs.y, false, Image.FORMAT_RGBA8, bytes)
		img.blit_rect(strip, Rect2i(0, 0, w, fs.y), Vector2i(col * fs.x, row * fs.y))
		i += 1
		if Time.get_ticks_usec() >= until:
			break
	j["i"] = i
	return i >= parts.size()


## In the editor (the PNG is on disk) a bank baked from an older PNG is ignored: the sheet then loads the old way.
## Exports ship no PNG; they ship the banks committed with their sheets.
static func _stale(bank: Resource, png: String) -> bool:
	if bank == null:
		return true
	if not bank.has_meta(&"src_md5") or not FileAccess.file_exists(png):
		return false
	return str(bank.get_meta(&"src_md5")) != FileAccess.get_md5(png)
