extends SceneTree
## sh tests/luxel/glock.sh --headless --path . --script res://tools/opengame/bake_boss_frames.gd
## After a boss sheet import, store its native RGBA pixels in independently decodable frames.
## Keep each frame's padding, pivot and address in the original sheet, including blank cells.
## Read by luxel/core/sheet_warm.gd (LxSheetWarm), which builds a boss's NEXT damage stage from these a few strips a
## frame. Only the stages a fight swaps to mid-fight are baked (the first sheet loads with its room). Re-run after
## re-exporting any of these sheets: in the editor a bank whose src_md5 no longer matches its PNG is ignored.
const BOSSES := {"bosses/chandelier": 5, "bosses/clockwork_valet": 3}

func _initialize() -> void:
	for boss: String in BOSSES:
		for stage: int in range(1, int(BOSSES[boss]) + 1):
			var id := boss if stage == 0 else boss + "_d%d" % stage
			var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://luxel/art/" + id + ".json"))
			var frame := Vector2i(int(meta.frame[0]), int(meta.frame[1]))
			for d: int in [1, 2]:
				var path := ("res://luxel/art/" if d == 1 else "res://luxel/art_wide/") + id
				if not bake(path, frame, d):
					push_error("Failed to bake " + path)
					quit(1)
					return
	quit()

func bake(path: String, frame: Vector2i, d: int) -> bool:
	var tex := load(path + ".png") as Texture2D
	var img := tex.get_image()
	if img == null or img.get_size() % (frame * d) != Vector2i.ZERO: return false
	if img.get_format() != Image.FORMAT_RGBA8: img.convert(Image.FORMAT_RGBA8)
	var cells := img.get_size() / (frame * d)
	var bank := Resource.new()
	bank.set_meta(&"src_md5", FileAccess.get_md5(path + ".png"))
	bank.set_meta(&"cell", frame)
	bank.set_meta(&"grid", cells)
	var group := 4 if cells.x % 4 == 0 else 3
	bank.set_meta(&"group", group)
	var parts: Array[PackedByteArray] = []
	for row: int in cells.y:
		for col: int in range(0, cells.x, group):
			var bytes := img.get_region(Rect2i(Vector2i(col, row) * frame * d, frame * d * Vector2i(group, 1))).get_data()
			var compressed := bytes.compress(FileAccess.COMPRESSION_ZSTD)
			if compressed.decompress(bytes.size(), FileAccess.COMPRESSION_ZSTD) != bytes: return false
			parts.append(compressed)
	bank.set_meta(&"frames", parts)
	print("Baked %d strips of %s" % [parts.size(), path])
	return ResourceSaver.save(bank, path + ".res") == OK
