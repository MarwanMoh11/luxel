class_name LxPhysSolid
extends LxToy
## Invisible solid footprint for a scenery building (a cottage, a stall): blocks Wick, dashes, zips,
## lantern throws, bolts, beams, sight and enemies, draws nothing. Props: size [w, h] in px, centred on pos.
## Use it instead of wall tiles under a building sprite, so the ground painter draws no wall edges around it.


func _toy_setup() -> void:
	kind = "solid"
	size = _parse_size(props.get("size", [32.0, 32.0]), Vector2(32.0, 32.0))
	radius = maxf(size.x, size.y) * 0.5


func is_solid() -> bool:
	return active


func blocks_lantern() -> bool:
	return active


func get_solid_rect() -> Rect2:
	return Rect2(pos - size * 0.5, size) if active else Rect2()


func _draw() -> void:
	pass
