class_name LxOwArchRubble
extends Node2D
## A private 2D physics plane for the falling masonry. Once it settles, Wick's
## top-down movement uses the same convex outlines at their final positions.

const RUBBLE_LAYER: int = 1 << 2
const STONES: Array[Vector4] = [
	Vector4(-15, -34, 15, 11), Vector4(6, -44, 17, 12),
	Vector4(20, -32, 13, 10), Vector4(-23, -48, 12, 9),
	Vector4(0, -30, 14, 10), Vector4(14, -54, 11, 9),
	Vector4(-7, -49, 12, 9), Vector4(-19, -33, 8, 7),
	Vector4(27, -45, 8, 6), Vector4(4, -54, 9, 7),
]
const REST: Array[Vector2] = [
	Vector2(-18, 19), Vector2(-2, 19), Vector2(13, 20), Vector2(24, 21),
	Vector2(-10, 10), Vector2(2, 9), Vector2(12, 11), Vector2(-24, 12),
	Vector2(22, 14), Vector2(-2, 2),
]
const RELEASE_STEP: float = 0.065
## Shoved aside from the town side (x, y, angle): two heaps against the court walls, the gate's 32 px clear.
const CLEARED: Array[Vector3] = [
	Vector3(-23, 12, 1.57), Vector3(23, 13, -1.57), Vector3(-23, 27, 1.52), Vector3(23, 29, -1.62),
	Vector3(-23, 42, 1.60), Vector3(23, 42, -1.55), Vector3(-23, 56, 1.54), Vector3(23, 53, -1.60),
	Vector3(-22, 67, 1.58), Vector3(23, 63, -1.52),
]
const SHOVE_STEP: float = 0.05
const SHOVE_TIME: float = 0.45

var _stones: Array[Stone] = []


func begin() -> void:
	var support := StaticBody2D.new()
	support.collision_layer = RUBBLE_LAYER
	support.collision_mask = RUBBLE_LAYER
	for bounds: Rect2 in [Rect2(-35, 25, 70, 4), Rect2(-37, -57, 4, 86), Rect2(33, -57, 4, 86)]:
		var rim := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = bounds.size
		rim.shape = shape
		rim.position = bounds.get_center()
		support.add_child(rim)
	add_child(support)


func release_until(elapsed: float) -> void:
	while _stones.size() < STONES.size() and elapsed >= float(_stones.size()) * RELEASE_STEP:
		var i: int = _stones.size()
		var spec: Vector4 = STONES[i]
		var stone: Stone = _add_stone(i, Vector2(spec.x, spec.y), 0.0, false)
		stone.linear_velocity = Vector2(-spec.x * 0.42, 14.0)
		stone.angular_velocity = 1.6 if i % 2 == 0 else -1.9


func settle() -> Array:
	var poses: Array = []
	for stone: Stone in _stones:
		stone.freeze = true
		poses.append([stone.position.x, stone.position.y, stone.rotation])
	return poses


func restore(poses: Array) -> void:
	for i: int in range(STONES.size()):
		var p: Vector2 = REST[i]
		var angle: float = 0.16 if i % 2 == 0 else -0.21
		if i < poses.size() and poses[i] is Array and (poses[i] as Array).size() == 3:
			var pose: Array = poses[i] as Array
			p = Vector2(float(pose[0]), float(pose[1]))
			angle = float(pose[2])
		_add_stone(i, p, angle, true)


func restore_cleared() -> void:
	var poses: Array = []
	for c: Vector3 in CLEARED:
		poses.append([c.x, c.y, c.z])
	restore(poses)


## Slides every stone from where it lay to its cleared heap; t is seconds since the shove. True when all are home.
func shove(t: float, from: Array) -> bool:
	var done: bool = true
	for i: int in range(_stones.size()):
		var u: float = clampf((t - float(i) * SHOVE_STEP) / SHOVE_TIME, 0.0, 1.0)
		done = done and u >= 1.0
		var a: Vector3 = Vector3(REST[i].x, REST[i].y, 0.0)
		if i < from.size() and from[i] is Array and (from[i] as Array).size() == 3:
			var f: Array = from[i] as Array
			a = Vector3(float(f[0]), float(f[1]), float(f[2]))
		var e: float = smoothstep(0.0, 1.0, u)
		var p: Vector3 = a.lerp(CLEARED[i], e)
		_stones[i].position = Vector2(p.x, p.y - 5.0 * sin(PI * u)).round()
		_stones[i].rotation = p.z
	return done


func solid_polygons() -> Array[PackedVector2Array]:
	var polygons: Array[PackedVector2Array] = []
	for stone: Stone in _stones:
		polygons.append(stone.global_transform * stone.outline)
	return polygons


func _add_stone(index: int, p: Vector2, angle: float, settled: bool) -> Stone:
	var spec: Vector4 = STONES[index]
	var stone := Stone.new()
	stone.position = p
	stone.rotation = angle
	stone.freeze = settled
	stone.collision_layer = RUBBLE_LAYER
	stone.collision_mask = RUBBLE_LAYER
	stone.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	stone.gravity_scale = 0.72
	stone.angular_damp = 2.0
	var material := PhysicsMaterial.new()
	material.friction = 0.84
	material.bounce = 0.22
	stone.physics_material_override = material
	var half := Vector2(spec.z, spec.w) * 0.5
	var bevel: float = 1.5 + float(index % 3)
	stone.outline = PackedVector2Array([
		Vector2(-half.x, 0.0), Vector2(-half.x + bevel, -half.y),
		Vector2(half.x - 2.0, -half.y + 1.0), Vector2(half.x, -1.0),
		Vector2(half.x - 1.0, half.y - 1.0), Vector2(-half.x + 2.0, half.y),
	])
	stone.pale = index % 3 == 1
	var collision := CollisionPolygon2D.new()
	collision.polygon = stone.outline
	stone.add_child(collision)
	_stones.append(stone)
	add_child(stone)
	return stone


class Stone extends RigidBody2D:
	var outline: PackedVector2Array
	var pale: bool = false

	func _draw() -> void:
		var pal: Dictionary = LxPalette.PAL
		draw_colored_polygon(outline, pal["stone" if pale else "mauve"] as Color)
		draw_colored_polygon(PackedVector2Array([outline[3], outline[4], outline[5], Vector2(0, 1)]), pal["dusk"] as Color)
		var rim: PackedVector2Array = outline.duplicate()
		rim.append(outline[0])
		draw_polyline(rim, pal["night"] as Color, 1.0)
		draw_line(outline[1], outline[2], pal["cream" if pale else "stone"] as Color, 1.0)
