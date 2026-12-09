extends RefCounted
## The swarm's spatial hash (ARCADE_VS_SPEC.md 2.4): CELL px cells over the map, rebuilt once a step after movement
## by a counting sort. Only the cells something stands in are touched: a cell is live this build when its stamp is
## this build's number, so nothing is cleared or summed over the whole map (3600 cells) each step.
## After build(): the foes in cell c are items[start[c] .. start[c] + count[c]) when stamp[c] == build_no.
## Owned by HORDE.

const CELL := 16.0

var cols := 80
var rows := 45
var build_no := 0
var stamp := PackedInt32Array() ## per cell: the build it was last touched in
var start := PackedInt32Array() ## per cell: its first slot in items
var count := PackedInt32Array() ## per cell: foes in it
var items := PackedInt32Array() ## foe slots, grouped by cell
var touched := PackedInt32Array() ## the live cells of this build, in first-seen order
var touched_n := 0
var cell_of := PackedInt32Array() ## per foe slot: its cell (-1 off the map)
var _fill := PackedInt32Array()


func setup(map_size: Vector2, cap: int) -> void:
	cols = ceili(map_size.x / CELL)
	rows = ceili(map_size.y / CELL)
	var cells := cols * rows
	stamp.resize(cells)
	stamp.fill(-1)
	start.resize(cells)
	count.resize(cells)
	_fill.resize(cells)
	touched.resize(cells)
	items.resize(cap)
	cell_of.resize(cap)


func reset() -> void:
	build_no += 1
	touched_n = 0


## Sorts foes 0..n-1 by the cell under `pos`.
func build(pos: PackedVector2Array, n: int) -> void:
	build_no += 1
	var b := build_no
	touched_n = 0
	var inv := 1.0 / CELL
	for i in n:
		var p := pos[i]
		var cx := int(p.x * inv)
		var cy := int(p.y * inv)
		if cx < 0 or cy < 0 or cx >= cols or cy >= rows or p.x < 0.0 or p.y < 0.0:
			cell_of[i] = -1
			continue
		var c := cy * cols + cx
		cell_of[i] = c
		if stamp[c] != b:
			stamp[c] = b
			count[c] = 0
			touched[touched_n] = c
			touched_n += 1
		count[c] += 1
	var acc := 0
	for t in touched_n:
		var c := touched[t]
		start[c] = acc
		_fill[c] = acc
		acc += count[c]
	for i in n:
		var c := cell_of[i]
		if c < 0:
			continue
		items[_fill[c]] = i
		_fill[c] += 1


## Foes in cell (cx, cy) this build: 0 when empty or off the map. Their slots: items[first(cx, cy) ...].
func size_at(cx: int, cy: int) -> int:
	if cx < 0 or cy < 0 or cx >= cols or cy >= rows:
		return 0
	var c := cy * cols + cx
	return count[c] if stamp[c] == build_no else 0


func first(cx: int, cy: int) -> int:
	return start[cy * cols + cx]


## Appends to `out` the slot of every foe in the cells the box `r` touches; returns how many were added.
func gather(r: Rect2, out: PackedInt32Array) -> int:
	var x0 := maxi(int(floorf(r.position.x / CELL)), 0)
	var y0 := maxi(int(floorf(r.position.y / CELL)), 0)
	var x1 := mini(int(floorf(r.end.x / CELL)), cols - 1)
	var y1 := mini(int(floorf(r.end.y / CELL)), rows - 1)
	var added := 0
	var b := build_no
	for cy in range(y0, y1 + 1):
		var row := cy * cols
		for cx in range(x0, x1 + 1):
			var c := row + cx
			if stamp[c] != b:
				continue
			var s := start[c]
			for k in count[c]:
				out.append(items[s + k])
			added += count[c]
	return added
