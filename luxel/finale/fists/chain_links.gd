class_name LxChainLinks
extends RefCounted
## Iron seen face-on, then edge-on. Hand-pixelled profiles, never rotated
## textures. Sample by arc length, so bending the chain doesn't bunch links
## together. Count from the weight: new links pay out from the palm.

const PITCH := 7.0
const PAL := LxPalette.PAL
# Each profile points east or south-east. Rounds use the same lighting on
# either side. The last brass clasp has a split lip facing the cast.
const IRON := [
	[".###.", "#...#", ".###."],
	[".##..", "#..#.", "#...#", ".#..#", "..##."],
]
const CLASP := [
	[".####.", "#....#", "#.....", "#.....", "#...#.", ".###.."],
	[".###..", "#...#.", "#....#", "#....#", ".#....", "..##.."],
]
static var _tiles: Dictionary = {}


static func _tile(turn: int, open: bool, hot: bool) -> Texture2D:
	var key := (turn if open else turn % 4) + (8 if open else 0) + (16 if hot else 0)
	if _tiles.has(key):
		return _tiles[key] as Texture2D
	var grid: Array = (CLASP if open else IRON)[turn % 2]
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	var rim: Array[Vector2i] = []
	for y: int in grid.size():
		var row: String = grid[y]
		for x: int in row.length():
			if row[x] == ".":
				continue
			var v := Vector2(x - (row.length() - 1) * 0.5, y - (grid.size() - 1) * 0.5)
			for k: int in (turn / 2):
				v = Vector2(-v.y, v.x)
			var pix := Vector2i((v + Vector2(4, 4)).floor())
			rim.append(pix)
			for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				img.set_pixelv(pix + offset, PAL["void"])
	var light: Color = PAL["cream"] if open or hot else PAL["ice"]
	var face: Color = PAL["gold"] if open or hot else PAL["stone"]
	var dark: Color = PAL["apricot"] if open or hot else PAL["mauve"]
	for pixel: Vector2i in rim:
		var slope := pixel.x - 4 + (pixel.y - 4) * 2
		img.set_pixelv(pixel, light if slope < -2 else (dark if slope >= 2 else face))
	var tile := ImageTexture.create_from_image(img)
	_tiles[key] = tile
	return tile


static func _point(path: Array[Vector2], lengths: PackedFloat32Array, dist: float) -> Vector2:
	if dist <= 0.0:
		return path[0]
	var i := lengths.bsearch(dist)
	if i >= path.size():
		return path[-1]
	var mix := (dist - lengths[i - 1]) / maxf(0.001, lengths[i] - lengths[i - 1])
	return path[i - 1].lerp(path[i], mix)


static func draw(ci: CanvasItem, path: Array[Vector2], broken: bool, mod: Color, hot: bool = false) -> void:
	if path.size() < 2:
		return
	var lengths := PackedFloat32Array([0.0])
	for i: int in range(1, path.size()):
		lengths.append(lengths[i - 1] + path[i].distance_to(path[i - 1]))
	var length := lengths[-1]
	if length < 2.5:
		return
	var count := maxi(1, floori((length + 2.0) / PITCH))
	var prev := path[0]
	var links: Array[Vector2] = []
	var angles: Array[int] = []
	for i: int in range(1, count + 1):
		var along := length - PITCH * (count - i)
		var point := _point(path, lengths, along)
		var axis := _point(path, lengths, along + 2.5) - _point(path, lengths, along - 2.5)
		var turn := posmod(roundi(axis.angle() / (PI * 0.25)), 8)
		links.append(point.round())
		angles.append(turn)
		# The edge-on connector sits beneath both rims. Give it a dark
		# silhouette on bright floors and a cool bevel on the shadow side.
		var start := prev.lerp(point, 0.24 if i == 1 else 0.14)
		var end := prev.lerp(point, 0.86)
		var n := maxi(1, ceili(start.distance_to(end)))
		for j: int in range(n + 1):
			var p := start.lerp(end, float(j) / n).round()
			ci.draw_rect(Rect2(p - Vector2.ONE, Vector2(3, 3)), (PAL["void"] as Color) * mod)
		for j: int in range(n + 1):
			var p := start.lerp(end, float(j) / n).round()
			ci.draw_rect(Rect2(p, Vector2.ONE), (PAL["gold" if hot else "mauve"] as Color) * mod)
		prev = point
	for i: int in count:
		ci.draw_texture(_tile(angles[i], broken and i == count - 1, hot), links[i] - Vector2(4, 4), mod)
		# A sliver of the edge link turns over the near rim of each loop.
		var a := links[i - 1] if i else path[0]
		var q := a.lerp(links[i], 0.5).round()
		ci.draw_rect(Rect2(q, Vector2.ONE), (PAL["cream" if hot else "stone"] as Color) * mod)
