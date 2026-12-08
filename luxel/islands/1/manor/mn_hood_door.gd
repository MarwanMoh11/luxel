class_name LxMnHoodDoor
extends LxMnFoyerDoor
## The Choir Parlour's back-stair door up to the Hall of Eyes (1:manor_r6, `door_r6_hood_ward`), drawn as a house door
## that shows what it waits for: the foyer's double doors with one iron plate in the shape of the Shutter Hood's cowl.
## Without the Hood the plate is dark and the doors rattle shut; once Wick wears it (`item_shutter_hood`) the cowl
## lights gold and the doors swing open as he walks up (`near_open`). Opens like the foyer's ways (LxMnFoyerDoor._open):
## no seal event, no star decal, no hitstop. Door logic is LxDoor's (`requires_flags`, persisted, the exit's flags).
## Props: hood_flag (default item_shutter_hood), near_open, plus LxDoor's.

const COWL: Array[String] = ["..###..", ".#####.", "##...##", "##...##", "#.....#"]

var hood_flag: String = "item_shutter_hood"
var _hood_lit: bool = false


func setup(spec: Dictionary) -> void:
	var p: Variant = spec.get("props", {})
	if p is Dictionary and not (p as Dictionary).has("look"):
		(p as Dictionary)["look"] = "balcony"
	super.setup(spec)
	look = "balcony"
	hood_flag = str(props.get("hood_flag", "item_shutter_hood")).strip_edges()
	_hood_lit = _flag(hood_flag)


func tick(dt: float) -> void:
	super.tick(dt)
	var on: bool = _flag(hood_flag)
	if on != _hood_lit:
		_hood_lit = on
		queue_redraw()
	if not opened and not _hood_lit and _rattle_t > 0.0:
		queue_redraw()


func _draw() -> void:
	super._draw()
	if opened:
		return
	var red: bool = LxHudFx.flash_reduced()
	# the iron plate over the leaves' join (covers the sheet's two key plates): a cowl, dark until the Hood is worn
	var plate: Rect2 = Rect2(-7.0, -4.0, 14.0, 9.0)
	draw_rect(plate, PAL["void"] as Color)
	draw_rect(plate.grow(-1.0), PAL["night"] as Color)
	var ink: Color = (PAL["gold"] as Color) if _hood_lit else (PAL["plum"] as Color)
	var rim: Color = (PAL["apricot"] as Color) if _hood_lit else (PAL["dusk"] as Color)
	for ry: int in range(COWL.size()):
		var row: String = COWL[ry]
		for rx: int in range(row.length()):
			if row[rx] == "#":
				draw_rect(Rect2(-3.0 + float(rx), -3.0 + float(ry), 1.0, 1.0), ink if ry > 0 else rim)
	if _hood_lit and not red and fmod(_clock, 1.4) < 0.2:
		draw_rect(Rect2(0.0, -4.0, 1.0, 1.0), PAL["cream"] as Color)
