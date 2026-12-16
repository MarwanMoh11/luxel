extends RefCounted
## One query over everything a weapon can hit (owned by HORDE, ARCADE_VS_SPEC.md 6.3): the swarm (run.horde, through
## its spatial hash) and the light-thieves (run.enemies: specials, elites, bosses). Every BUILDS weapon finds and
## damages foes only through this, never through run.enemies or the horde's arrays.
## A target is a `uid` (int): > 0 a swarm foe (never reused within a night), < 0 a brain, 0 = none. A brain's uid is
## uid_of(e): its instance id, which Godot 4 makes negative for every RefCounted (bit 63 set), negated if it isn't
## (the spec's "-instance id" would make a RefCounted brain's uid positive, so it read as a swarm uid).
## A minute boss drawn at x2 (meta `lx_scale`) is hit on its drawn body: its centre's offset and its reach scale.
## A frozen swarm foe still takes hits (STILL NIGHT is a free kill window); BELL BURST and STILL NIGHT go through
## kill_in / freeze below.

const HASH := preload("res://luxel/arcade/run/horde/horde_hash.gd")
const ELITES := preload("res://luxel/arcade/run/horde/elites.gd")

enum Result { NONE, HIT, KILLED, BLOCKED }

const MAX_REACH := 6.0 ## the widest swarm body: queries grow their box by it
const CONTACT_SHARE := 0.6 ## of a swarm foe's radius that touches Wick (INTEGRATE: a forgiving hitbox, hearts not HP)
const NEAREST_RINGS := 12 ## hash rings nearest() searches outward (16 px each: 192 px)

var run ## arcade_run.gd, duck-typed
var last_weapon := "" ## the weapon of the last blow dealt to a brain (the run's on_kill puts it in the kill info)
var _slots := PackedInt32Array()


func setup(r) -> void:
	run = r


func reset() -> void:
	pass


func _horde():
	return run.horde if run.horde != null and int(run.horde.alive_n) > 0 else null


## The nearest aimable target whose body comes within `r` px of `p` (0 = none).
func nearest(p: Vector2, r: float) -> int:
	var best := 0
	var best_d := INF
	for e in run.enemies:
		if not e.aimable():
			continue
		var d: float = p.distance_to(ELITES.centre_of(e)) - float(e.reach()) * ELITES.scale_of(e)
		if d <= r and d < best_d:
			best_d = d
			best = uid_of(e)
	var h = _horde()
	if h == null:
		return best
	var hs: HASH = h.hash
	var cx := int(floorf(p.x / HASH.CELL))
	var cy := int(floorf((p.y + 8.0) / HASH.CELL)) # the hash files foes by their feet, a little below the centre
	var rings := mini(NEAREST_RINGS, ceili((r + MAX_REACH + 8.0) / HASH.CELL) + 1)
	for ring in rings + 1:
		if float(ring - 1) * HASH.CELL > minf(best_d, r) + MAX_REACH + 8.0:
			break # every cell of this ring is farther than the best (or the reach)
		for y in range(cy - ring, cy + ring + 1):
			var edge := y == cy - ring or y == cy + ring
			var step := 1 if edge else ring * 2
			var x := cx - ring
			while x <= cx + ring:
				var sz := hs.size_at(x, y)
				if sz > 0:
					var s0 := hs.first(x, y)
					for k in sz:
						var i := hs.items[s0 + k]
						if i >= h.n or h.flags[i] & h.DEAD:
							continue
						var d: float = p.distance_to(h.centre_of(i)) - h.radius_of(i)
						if d <= r and d < best_d:
							best_d = d
							best = h.uid[i]
				if step <= 0:
					break
				x += step
	return best


## A random aimable target inside the view (grown by `margin` px); 0 = none.
func random_on_screen(margin := 0.0) -> int:
	var rect: Rect2 = run.view_rect().grow(margin)
	var seen := 0
	var pick := 0
	for e in run.enemies:
		if e.aimable() and rect.has_point(ELITES.centre_of(e)):
			seen += 1
			if randi() % seen == 0:
				pick = uid_of(e)
	var h = _horde()
	if h != null:
		_slots.clear()
		h.hash.gather(rect.grow(16.0), _slots)
		for i in _slots:
			if i < h.n and h.flags[i] & h.DEAD == 0 and rect.has_point(h.centre_of(i)):
				seen += 1
				if randi() % seen == 0:
					pick = h.uid[i]
	return pick


## The hit centre of `uid` (Vector2.INF once gone).
func centre(uid: int) -> Vector2:
	if uid > 0:
		var h = run.horde
		var i: int = -1 if h == null else h.slot(uid)
		return Vector2.INF if i < 0 else h.centre_of(i)
	var e = _brain(uid)
	return Vector2.INF if e == null else ELITES.centre_of(e)


## The body radius of `uid` around centre() (0 once gone).
func reach(uid: int) -> float:
	if uid > 0:
		var h = run.horde
		var i: int = -1 if h == null else h.slot(uid)
		return 0.0 if i < 0 else h.radius_of(i)
	var e = _brain(uid)
	return 0.0 if e == null else float(e.reach()) * ELITES.scale_of(e)


func alive(uid: int) -> bool:
	if uid > 0:
		return run.horde != null and run.horde.slot(uid) >= 0
	return _brain(uid) != null


## The first target whose body touches the circle `p`, `radius`, skipping uids in `skip` (a pierce memory: uid ->
## true): brains in list order first, then the swarm. 0 = none.
func first_hit(p: Vector2, radius: float, skip: Dictionary) -> int:
	for e in run.enemies:
		if not e.aimable():
			continue
		var uid: int = uid_of(e)
		if skip.has(uid):
			continue
		if p.distance_to(ELITES.centre_of(e)) <= float(e.reach()) * ELITES.scale_of(e) + radius:
			return uid
	var h = _horde()
	if h == null:
		return 0
	var hs: HASH = h.hash
	var g := radius + MAX_REACH
	var x0 := int(floorf((p.x - g) / HASH.CELL))
	var x1 := int(floorf((p.x + g) / HASH.CELL))
	var y0 := int(floorf((p.y - g) / HASH.CELL))
	var y1 := int(floorf((p.y + g + 10.0) / HASH.CELL)) # feet sit below the centre
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var sz := hs.size_at(x, y)
			if sz == 0:
				continue
			var s0 := hs.first(x, y)
			for k in sz:
				var i := hs.items[s0 + k]
				if i >= h.n or h.flags[i] & h.DEAD:
					continue
				var u: int = h.uid[i]
				if skip.has(u):
					continue
				var rr: float = h.radius_of(i) + radius
				if p.distance_squared_to(h.centre_of(i)) <= rr * rr:
					return u
	return 0


## Every target whose body comes within `r` of `p`, into `out` (cleared first); returns the count.
func in_circle(p: Vector2, r: float, out: PackedInt64Array) -> int:
	out.clear()
	for e in run.enemies:
		if e.aimable() and p.distance_to(ELITES.centre_of(e)) <= float(e.reach()) * ELITES.scale_of(e) + r:
			out.append(uid_of(e))
	var h = _horde()
	if h == null:
		return out.size()
	_slots.clear()
	var g := r + MAX_REACH
	h.hash.gather(Rect2(p.x - g, p.y - g, g * 2.0, g * 2.0 + 10.0), _slots)
	for i in _slots:
		if i >= h.n or h.flags[i] & h.DEAD:
			continue
		var rr: float = h.radius_of(i) + r
		if p.distance_squared_to(h.centre_of(i)) <= rr * rr:
			out.append(h.uid[i])
	return out.size()


## Every target whose body comes within `half_w` of the segment a-b, into `out` (cleared first); returns the count.
func in_segment(a: Vector2, b: Vector2, half_w: float, out: PackedInt64Array) -> int:
	out.clear()
	for e in run.enemies:
		if not e.aimable():
			continue
		var c: Vector2 = ELITES.centre_of(e)
		if c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)) <= float(e.reach()) * ELITES.scale_of(e) + half_w:
			out.append(uid_of(e))
	var h = _horde()
	if h == null:
		return out.size()
	_slots.clear()
	var g := half_w + MAX_REACH
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(g)
	box.size.y += 10.0
	h.hash.gather(box, _slots)
	var ab := b - a
	var len2 := maxf(ab.length_squared(), 0.0001)
	for i in _slots:
		if i >= h.n or h.flags[i] & h.DEAD:
			continue
		var c: Vector2 = h.centre_of(i)
		var t := clampf((c - a).dot(ab) / len2, 0.0, 1.0)
		var rr: float = h.radius_of(i) + half_w
		if c.distance_squared_to(a + ab * t) <= rr * rr:
			out.append(h.uid[i])
	return out.size()


## Hurts `uid` for `dmg` (x10 hp scale), pushing it by `push` (px/s); `from` = where the blow comes from (guarded foes
## still take reduced chip damage). Emits events.foe_hit; a kill reaches run.on_kill with the full info.
func damage(uid: int, dmg: int, push: Vector2, from := Vector2.INF, weapon := "") -> int:
	if uid > 0:
		var h = run.horde
		var i: int = -1 if h == null else h.slot(uid)
		return Result.NONE if i < 0 else h.hurt(i, dmg, push, weapon)
	var e = _brain(uid)
	if e == null or dmg <= 0:
		return Result.NONE
	var at: Vector2 = ELITES.centre_of(e)
	if weapon == "lamp" and e.id == "grate_hound" and e.blocks(at):
		return Result.BLOCKED
	if from != Vector2.INF and e.blocks(from):
		var chip := maxi(1, roundi(float(dmg) * (float(e.block_chip()) if e.has_method("block_chip") else 0.35)))
		var hp_before: int = int(e.hp)
		last_weapon = weapon
		run.hurt_enemy(e, dmg, push, from)
		var killed_b: bool = e.dead or int(e.hp) <= 0
		var dealt_b: int = maxi(hp_before - maxi(int(e.hp), 0), chip)
		if run.events != null and dealt_b > 0:
			run.events.foe_hit.emit(at, dealt_b, killed_b, weapon)
		return Result.KILLED if killed_b else Result.BLOCKED
	var mult := float(e.damage_mult()) if e.has_method("damage_mult") else 1.0
	var actual := maxi(1, roundi(float(dmg) * mult))
	var killed: bool = int(e.hp) <= actual
	last_weapon = weapon
	run.hurt_enemy(e, actual, push, from)
	if run.events != null:
		run.events.foe_hit.emit(at, actual, killed, weapon)
	return Result.KILLED if killed else Result.HIT


## Stops `uid` for `secs` (a swarm foe: FROZEN; a brain: its hit-stop).
func freeze(uid: int, secs: float) -> void:
	if uid > 0:
		var i: int = -1 if run.horde == null else run.horde.slot(uid)
		if i >= 0:
			run.horde.freeze(i, secs)
		return
	var e = _brain(uid)
	if e != null:
		e.hit_stop = maxf(float(e.hit_stop), secs)


## Slows swarm foe `uid` to 60% for `secs` (MILKY WAY); brains ignore it.
func slow(uid: int, secs: float) -> void:
	var i: int = -1 if uid <= 0 or run.horde == null else run.horde.slot(uid)
	if i >= 0:
		run.horde.slow(i, secs)


## The swarm foe touching Wick's body circle (`body`, `radius`): "swarm", or a scaled boss's kind ("" = none).
func contact(body: Vector2, radius: float) -> String:
	var src: String = run.horde.bosses_mod.contact(body, radius)
	if src != "":
		return src
	var h = _horde()
	if h == null:
		return ""
	var hs: HASH = h.hash
	var cx := int(body.x / HASH.CELL)
	var cy := int((body.y + 4.0) / HASH.CELL)
	for y in range(cy - 1, cy + 2):
		for x in range(cx - 1, cx + 2):
			var sz := hs.size_at(x, y)
			if sz == 0:
				continue
			var s0 := hs.first(x, y)
			for k in sz:
				var i := hs.items[s0 + k]
				if i >= h.n or h.flags[i] & h.DEAD:
					continue
				var rr: float = h.radius_of(i) * CONTACT_SHARE + radius
				if body.distance_squared_to(h.centre_of(i)) < rr * rr:
					return "swarm"
	return ""


## Swarm foes whose centre is within `r` of `p`: their centres into `out` (cleared first); returns the count.
func positions_near(p: Vector2, r: float, out: PackedVector2Array) -> int:
	out.clear()
	var h = _horde()
	if h == null:
		return 0
	_slots.clear()
	h.hash.gather(Rect2(p - Vector2(r, r + 10.0), Vector2(r, r + 10.0) * 2.0), _slots)
	var r2 := r * r
	for i in _slots:
		if i < h.n and h.flags[i] & h.DEAD == 0:
			var c: Vector2 = h.centre_of(i)
			if c.distance_squared_to(p) <= r2:
				out.append(c)
	return out.size()


## Live targets (swarm + brains).
func count() -> int:
	return run.enemies.size() + (int(run.horde.count()) if run.horde != null else 0)


## A brain's target uid (always < 0).
static func uid_of(e: Object) -> int:
	var id := e.get_instance_id()
	return id if id < 0 else -id


func _brain(uid: int):
	if uid >= 0:
		return null
	var e = instance_from_id(uid) if is_instance_id_valid(uid) else null
	if e == null or not ("dead" in e) or e.dead or not e.listed:
		return null
	return e
