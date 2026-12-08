class_name LxMapStyle
extends RefCounted
## Interior looks for the floor map and the corner minimap (docs/fullgame/level_qa/manor_compass.md): indoors never
## uses the outdoor teal land; each dungeon reads as its own building. Last Light palette keys only.
## Keys: bg (around the rooms), floor, grain (floor pattern), rim (walls), pattern ("parquet", "flags", "plain").

const BY_THEME: Dictionary = {
	"manor": {"bg": "void", "floor": "plum", "grain": "wine", "rim": "apricot", "pattern": "parquet"},
	"belfry": {"bg": "void", "floor": "mauve", "grain": "dusk", "rim": "gold", "pattern": "flags"},
	"undercroft": {"bg": "void", "floor": "dusk", "grain": "night", "rim": "stone", "pattern": "flags"},
	"great_toll_shaft": {"bg": "void", "floor": "deep", "grain": "night", "rim": "sky", "pattern": "flags"},
}


## The look of a dungeon (by its theme, then its id), else one built from the island's accents.
static func for_dungeon(dmeta: Dictionary, island_id: int) -> Dictionary:
	var th: String = str(dmeta.get("theme", ""))
	if BY_THEME.has(th):
		return BY_THEME[th] as Dictionary
	var did: String = str(dmeta.get("id", ""))
	if BY_THEME.has(did):
		return BY_THEME[did] as Dictionary
	return {"bg": "void", "floor": LxBiomePalette.key(island_id, "dark"), "grain": "night",
		"rim": LxBiomePalette.key(island_id, "hi"), "pattern": "flags"}


## The look of the room Wick stands in, or {} outdoors.
static func for_region(island_id: int, rid: String) -> Dictionary:
	if Lx.packs == null or rid.is_empty() or LxMapTerrain.is_outdoor(island_id, rid):
		return {}
	var did: String = Lx.packs.dungeon_of(island_id, rid)
	if did.is_empty():
		return {"bg": "void", "floor": "dusk", "grain": "night", "rim": "mauve", "pattern": "plain"}
	return for_dungeon(Lx.packs.dungeon(did), island_id)


static func col(style: Dictionary, slot: String) -> Color:
	return LxPalette.color(str(style.get(slot, "dusk")), "dusk")


## A room's floor: fill plus a cheap pattern of 1 px lines (planks with staggered joints, or flagstones).
static func draw_floor(ci: CanvasItem, r: Rect2, style: Dictionary) -> void:
	ci.draw_rect(r, col(style, "floor"))
	var g: Color = col(style, "grain")
	var pat: String = str(style.get("pattern", "plain"))
	if pat == "plain" or r.size.x < 4.0 or r.size.y < 4.0:
		return
	var step: float = 3.0 if pat == "parquet" else 4.0
	var y: float = r.position.y + step - 1.0
	var row: int = 0
	while y < r.end.y - 1.0:
		ci.draw_rect(Rect2(r.position.x, y, r.size.x, 1.0), g)
		var jx: float = r.position.x + (2.0 if row % 2 == 0 else 5.0)
		var jstep: float = 6.0 if pat == "parquet" else 7.0
		while jx < r.end.x - 1.0:
			ci.draw_rect(Rect2(jx, y - step + 1.0, 1.0, step - 1.0), g)
			jx += jstep
		y += step
		row += 1
