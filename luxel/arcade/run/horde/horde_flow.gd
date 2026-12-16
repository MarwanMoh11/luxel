extends RefCounted
## The way round the island's hedges, walls and river to Wick, for swarm walkers a prop has stopped (arcade_horde.gd
## TURN; the rest walk straight at him): steps to Wick per CELL px square over the walk grid, a breadth-first flood
## from his square spread over a few steps (BUDGET squares each) whenever he changes square. The last finished
## flood answers meanwhile. Owned by HORDE.

const CELL := 8.0
const BUDGET := 900 ## squares flooded a step (the arena has about 10,000 open ones)
const LOOK := 72.0 ## px of open ground ahead before a walker leaves the way round
const SEED_R := 3 ## squares round Wick searched for open ones when his own counts as blocked (beside a prop)

var spawns ## horde_spawns.gd
var cols := 0 ## with a blocked border all round, so a neighbour never needs a bounds test
var rows := 0
var _open := PackedByteArray()
var _dist := PackedInt32Array() # the finished flood: steps to Wick, -1 = no way
var _next := PackedInt32Array() # the one being built
var _queue := PackedInt32Array()
var _head := 0
var _tail := 0
var _busy := false
var _from := -1 # Wick's square in the newest flood


## Over horde_spawns.gd's 4 px walk grid (1 = blocked): a square is open when its four cells are.
func setup(s) -> void:
	spawns = s
	var walk: PackedByteArray = s.walk
	var wcols: int = s.wcols
	var wrows: int = s.wrows
	cols = wcols / 2 + 2
	rows = wrows / 2 + 2
	_open.resize(cols * rows)
	_open.fill(0)
	for y in wrows / 2:
		for x in wcols / 2:
			var a := y * 2 * wcols + x * 2
			if walk[a] + walk[a + 1] + walk[a + wcols] + walk[a + wcols + 1] == 0:
				_open[(y + 1) * cols + x + 1] = 1
	_dist.resize(cols * rows)
	_next.resize(cols * rows)
	_queue.resize(cols * rows)
	reset()


func reset() -> void:
	_dist.fill(-1)
	_busy = false
	_from = -1


func square(p: Vector2) -> int:
	return clampi(int(p.y / CELL) + 1, 1, rows - 2) * cols + clampi(int(p.x / CELL) + 1, 1, cols - 2)


## Floods on from Wick's `feet`.
func step(feet: Vector2) -> void:
	if not _busy:
		var c := square(feet)
		if c == _from:
			return
		_from = c
		_begin(c)
	var open := _open
	var cs := cols
	var left := BUDGET
	while _head < _tail and left > 0:
		left -= 1
		var c := _queue[_head]
		_head += 1
		var d := _next[c] + 1
		for n: int in [c + 1, c - 1, c + cs, c - cs]:
			if open[n] and _next[n] < 0:
				_next[n] = d
				_queue[_tail] = n
				_tail += 1
	if _head >= _tail:
		_busy = false
		var done := _next
		_next = _dist
		_dist = done


func _begin(c: int) -> void:
	_next.fill(-1)
	_head = 0
	_tail = 0
	_busy = true
	for r in SEED_R + 1:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var n := c + y * cols + x
				if n >= 0 and n < _open.size() and _open[n] and _next[n] < 0:
					_next[n] = 0
					_queue[_tail] = n
					_tail += 1
		if _tail > 0:
			return


## The unit heading from `p` along the way to Wick (ZERO = no way known).
func heading(p: Vector2) -> Vector2:
	var c := square(p)
	var best := _dist[c] if _dist[c] >= 0 else 1 << 30
	var to := -1
	for n: int in [c + 1, c - 1, c + cols, c - cols]:
		if _dist[n] >= 0 and _dist[n] < best:
			best = _dist[n]
			to = n
	if to < 0:
		return Vector2.ZERO
	for q: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]: # a corner cut over open ground
		var n := c + q.y * cols + q.x
		if _dist[n] >= 0 and _dist[n] < best and _open[c + q.x] and _open[c + q.y * cols]:
			best = _dist[n]
			to = n
	return p.direction_to(Vector2(float(to % cols - 1) + 0.5, float(to / cols - 1) + 0.5) * CELL)


## True when the straight line from `p` toward Wick is open for the next LOOK px (or all the way to him).
func clear(p: Vector2, feet: Vector2) -> bool:
	var d := feet - p
	var l := d.length()
	var u := d / maxf(l, 0.001) * 4.0
	for k in range(1, int(minf(l, LOOK) / 4.0)):
		if spawns.blocked(p + u * k):
			return false
	return true
