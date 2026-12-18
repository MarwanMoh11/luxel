class_name LxLookSwap
extends RefCounted
## LOOK toggled mid-room (WIDE LOOK round 2, BRIEF2.md item 9; docs/fullgame/hdlook/wide/round2/UI.md): LxWideLook.set_on
## calls swap_room_art() after it re-points the sprite sheets, so the room on screen changes at once: its painted
## ground and every state layer overlay are loaded again through LxHdArt (the twin with the look on, the 1x original
## off). The beacon bell, the manor_r5 dial gears and the Chandelier's impact sheet keep their own cached textures and
## reload them when `stamp` moves (stale()).

## Bumped on every look change; a cached texture remembers the stamp it was loaded under.
static var stamp: int = 0


## The room on screen takes the art of the look that just turned on or off.
static func swap_room_art() -> void:
	stamp += 1
	var region: Node = Lx.world
	if region == null or not is_instance_valid(region) or not region.is_inside_tree():
		return
	_swap_ground(region)
	var layers: Variant = region.get("_layers")
	if layers is LxRegionLayers and is_instance_valid(layers):
		(layers as LxRegionLayers).reload_overlay_art()


## A texture cached under `at` (a stamp) must be loaded again.
static func stale(at: int) -> bool:
	return at != stamp


static func _swap_ground(region: Node) -> void:
	var sp_v: Variant = region.get("_ground_sprite")
	if not (sp_v is Sprite2D) or not is_instance_valid(sp_v):
		return
	var sp := sp_v as Sprite2D
	var isl: Variant = region.get("current_island_id")
	var rid: Variant = region.get("current_region_id")
	if isl == null or rid == null:
		return
	var png_path: String = "res://luxel/art/islands/%d/%s_ground.png" % [int(isl), str(rid)]
	var base: Texture2D = load_png(png_path)
	if base == null:
		return
	apply_texture(sp, LxHdArt.wrap(png_path, base))


## The 1x original of a luxel/art PNG (imported, or read raw when the editor hasn't imported it yet).
static func load_png(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		return res as Texture2D if res is Texture2D else null
	if FileAccess.file_exists(path):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		var img := Image.new()
		if not bytes.is_empty() and img.load_png_from_buffer(bytes) == OK:
			return ImageTexture.create_from_image(img)
	return null


## Points a ground-style sprite (drawn straight through the RenderingServer) at `tex`.
static func apply_texture(sp: Sprite2D, tex: Texture2D) -> void:
	if sp == null or tex == null or sp.texture == tex:
		return
	sp.texture = tex
	var ci: RID = sp.get_canvas_item()
	RenderingServer.canvas_item_clear(ci)
	RenderingServer.canvas_item_add_texture_rect(ci, Rect2(Vector2.ZERO, tex.get_size()), tex.get_rid())
