extends RefCounted
## The batched swarm (HORDE, ARCADE_VS_SPEC.md section 2): hundreds of cheap foes as packed arrays (a slot per live foe,
## swap-removed), one spatial hash (horde_hash.gd), one draw layer per slot (horde_draw.gd, with the death pops), no
## Node per foe. The light-thieves stay in run.enemies as specials, elites and bosses (elites.gd, bosses.gd). Weapons
## hit the swarm only through run.targets. A kill marks the slot DEAD at once (its uid stops answering); the slot is
## compacted away next step, so a weapon's uid list stays valid while it deals out hits. Timers are stamps on the
## horde's `clock`; walls come from horde_spawns.gd's copy of the view's walk grid.

const KINDS := preload("res://luxel/arcade/run/horde/horde_kinds.gd")
const HASH := preload("res://luxel/arcade/run/horde/horde_hash.gd")
const DRAW := preload("res://luxel/arcade/run/horde/horde_draw.gd")
const SPAWNS := preload("res://luxel/arcade/run/horde/horde_spawns.gd")
const FLOW := preload("res://luxel/arcade/run/horde/horde_flow.gd")
const ELITES := preload("res://luxel/arcade/run/horde/elites.gd")
const BOSSES := preload("res://luxel/arcade/run/horde/bosses.gd")
const TARGETS := preload("res://luxel/arcade/run/horde/arcade_targets.gd")

## flags
const FLYER := 1
const ELITE_TINT := 2
const FROZEN := 4
const STREAM := 8 ## keeps its heading (a stream crossing the screen)
const SPAWNING := 16
const DEAD := 32
const OFF := 64 ## more than OFF_MARGIN outside the view this step: half-rate seek, no separation
const TIDE := 128 ## THE GLOAM TIDE's cinders: drawn in the gloam twin
const SLOWED := 256 ## slow_to is ahead of the clock (MILKY WAY)
const PUSHED := 512 ## push is not zero yet
const FAR_T := 1024 ## a walker far from Wick: far_from holds when it went far
const TURN := 2048 ## a walker a prop stopped: it takes the way round (horde_flow.gd), until the line to Wick is clear

const CAP_DESKTOP := 600
const CAP_WEB := 400
const PUSH_DECAY := 400.0 ## px/s^2
const SEP_SHARE := 0.25 ## of an overlap, each foe of a pair (0.5 between them), each pair every other step (30 Hz)
const SEP_MAX := 6 ## overlaps one foe resolves a pass (spec 2.3: "stops at 6 neighbours")
const SEP_CHECKS := 12 ## candidates one foe looks at a pass, from a start that turns each step (every pair comes up)
const OFF_MARGIN := 64.0
const FAR := 380.0 ## px from Wick: a walker this far for FAR_TIME s is moved ahead of him (recycle)
const FAR_TIME := 3.0
const TURN_TIME := 0.2 ## s between its looks for a clear line
const STREAM_GONE := 300.0 ## px from Wick, moving away: a stream flyer leaves the field (no kill)
const SHOVE_R := 44.0 ## a hit on Wick pushes swarm foes this close away at SHOVE px/s (INTEGRATE: was 30 / 160)
const SHOVE := 230.0
const WOBBLE := 14.0 ## px/s of a flyer's sideways sine
const SLOW := 0.6 ## speed x while slowed
const FLASH := 0.06 ## s a hit flashes

var run ## arcade_run.gd, duck-typed
var kills := 0 ## swarm foes killed this night (run.kills() adds the brains)
var cap := CAP_DESKTOP
var n := 0 ## slots in use (dead ones included until the next step compacts them)
var alive_n := 0 ## live foes
var peak_alive := 0
var clock := 0.0 ## the horde's world seconds this night (the stamps below are on it)
var last_us := 0 ## microseconds the last step() took, and its parts (the stress harness reads them)
var sep_us := 0
var move_us := 0
var hash_us := 0
var hp_mult := 1.0 ## curse x moonless, set by the director each night
var speed_mult := 1.0
var hash: HASH
var draw: DRAW
var spawns: SPAWNS
var flow: FLOW
var elites: ELITES
var bosses_mod: BOSSES

# --- the swarm, one slot per foe ---
var pos := PackedVector2Array()
var vel := PackedVector2Array()
var push := PackedVector2Array()
var sep := PackedVector2Array()
var hp := PackedInt32Array()
var kind := PackedInt32Array()
var uid := PackedInt32Array()
var flags := PackedInt32Array()
var born := PackedFloat32Array() ## clock when it came (its animation time = clock - born)
var flash_to := PackedFloat32Array() ## clock its hit flash ends
var frozen_to := PackedFloat32Array()
var slow_to := PackedFloat32Array()
var far_from := PackedFloat32Array() ## clock it went past FAR (FAR_T)
var turn_to := PackedFloat32Array() ## clock of its next look for a clear line (TURN)
var seed := PackedByteArray() ## frame offset and look
var slot_of := PackedInt32Array() ## uid -> slot + 1 (0 = gone)
var next_uid := 1

var _radius := PackedFloat32Array() # per kind
var _cy := PackedFloat32Array() # per kind: centre height
var _knock := PackedFloat32Array()
var _speed := PackedFloat32Array() # per kind, this minute (x speed_mult)
var _speed_m := -1.0
var _steps := 0
var _swarm_kills := {} # kind id -> kills
var _near := PackedInt32Array()


func setup(r) -> void:
	run = r
	cap = CAP_WEB if OS.has_feature("web") or OS.has_feature("mobile") else CAP_DESKTOP
	var room := CAP_DESKTOP + 160 # events may spawn past the cap (a ring or a swarm in full)
	pos.resize(room) # packed arrays are values: each resized by name
	vel.resize(room)
	push.resize(room)
	sep.resize(room)
	hp.resize(room)
	kind.resize(room)
	uid.resize(room)
	flags.resize(room)
	born.resize(room)
	flash_to.resize(room)
	frozen_to.resize(room)
	slow_to.resize(room)
	far_from.resize(room)
	turn_to.resize(room)
	seed.resize(room)
	slot_of.resize(4096)
	for k in KINDS.KINDS.size():
		_radius.append(float(KINDS.KINDS[k]["r"]))
		_cy.append(float(KINDS.KINDS[k]["cy"]))
		_knock.append(float(KINDS.KINDS[k]["knock"]))
		_speed.append(float(KINDS.KINDS[k]["speed"]))
	hash = HASH.new()
	hash.setup(run.island.map_size, room)
	spawns = SPAWNS.new()
	spawns.setup(self) # builds the walk grid _move reads
	flow = FLOW.new()
	flow.setup(spawns)
	elites = ELITES.new()
	elites.setup(self)
	bosses_mod = BOSSES.new()
	bosses_mod.setup(self)
	draw = DRAW.new()
	draw.setup(self)
	if run.events != null:
		run.events.wick_hurt.connect(_on_wick_hurt)
	clear()


## A new night: no swarm.
func reset() -> void:
	clear()
	kills = 0
	peak_alive = 0
	next_uid = 1
	clock = 0.0
	slot_of.fill(0)
	_swarm_kills.clear()
	_speed_m = -1.0
	flow.reset()
	elites.reset()
	bosses_mod.reset()


## The run is idle (the start card): nothing alive, nothing drawn.
func clear() -> void:
	for i in n:
		slot_of[uid[i]] = 0
	n = 0
	alive_n = 0
	sep.fill(Vector2.ZERO)
	hash.reset()
	if draw != null:
		draw.clear_pops()
	if elites != null:
		elites.clear()
	if bosses_mod != null:
		bosses_mod.clear()


## Swarm foes alive now.
func count() -> int:
	return alive_n


# ---- Spawning ---------------------------------------------------------------------------------------------------

## A new swarm foe of kind `k` with its feet at `p` (`extra` flags, hp x `hp_x`, a fixed heading `heading` px/s for a
## stream); returns its uid, or 0 when the field is full (`over` lets an event go past the cap, up to the room).
func spawn(k: int, p: Vector2, extra := 0, hp_x := 1.0, heading := Vector2.ZERO, over := false) -> int:
	if n >= pos.size() or (alive_n >= cap and not over):
		return 0
	var i := n
	n += 1
	alive_n += 1
	peak_alive = maxi(peak_alive, alive_n)
	var id := next_uid
	next_uid += 1
	if id >= slot_of.size():
		var old := slot_of.size()
		slot_of.resize(old * 2)
		for j in range(old, old * 2):
			slot_of[j] = 0
	slot_of[id] = i + 1
	pos[i] = p
	vel[i] = heading
	push[i] = Vector2.ZERO
	sep[i] = Vector2.ZERO
	var m: float = run.director.time() / 60.0
	hp[i] = KINDS.hp_at(k, m, hp_mult * hp_x)
	kind[i] = k
	uid[i] = id
	var f := extra
	if KINDS.flyer(k):
		f |= FLYER
	if heading != Vector2.ZERO:
		f |= STREAM
	flags[i] = f
	born[i] = clock
	flash_to[i] = 0.0
	frozen_to[i] = 0.0
	slow_to[i] = 0.0
	far_from[i] = 0.0
	seed[i] = randi() & 255
	return id


# ---- The step ---------------------------------------------------------------------------------------------------

## World seconds, after the brains step: separation (half the cells, on last step's hash, whose slots hold until the
## compaction), compact the dead, seek, walls, recycle, the hash.
func step(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	clock += dt
	_steps += 1
	_separate(_steps & 1)
	var t1 := Time.get_ticks_usec()
	_compact()
	var m: float = run.director.time() / 60.0
	if absf(m - _speed_m) > 0.05:
		_speed_m = m
		for k in _speed.size():
			_speed[k] = KINDS.speed_at(k, m, speed_mult)
	flow.step(run.wick_feet())
	_move(dt)
	var t2 := Time.get_ticks_usec()
	hash.build(pos, n)
	var t3 := Time.get_ticks_usec()
	draw.step_pops(dt)
	elites.step(dt)
	bosses_mod.step(dt)
	sep_us = t1 - t0
	move_us = t2 - t1
	hash_us = t3 - t2
	last_us = Time.get_ticks_usec() - t0


func _move(dt: float) -> void:
	var feet: Vector2 = run.wick_feet()
	var vr: Rect2 = run.view_rect().grow(OFF_MARGIN)
	var x0 := vr.position.x
	var y0 := vr.position.y
	var x1 := vr.end.x
	var y1 := vr.end.y
	var map: Vector2 = run.island.map_size
	var odd := _steps & 1
	var decay := PUSH_DECAY * dt
	var far2 := FAR * FAR
	var gone2 := STREAM_GONE * STREAM_GONE
	var now := clock
	var walk: PackedByteArray = spawns.walk
	var wc: int = spawns.wcols
	var wr: int = spawns.wrows
	var inv: float = 1.0 / spawns.GRID
	for i in n:
		var f := flags[i]
		if f & DEAD:
			continue
		if f & FROZEN:
			if now < frozen_to[i]:
				continue
			f &= ~FROZEN
		var p := pos[i]
		var off := p.x < x0 or p.y < y0 or p.x > x1 or p.y > y1
		f = (f | OFF) if off else (f & ~OFF)
		var step_dt := dt
		if off and f & STREAM == 0:
			if (i + odd) & 1: # off screen: seek every other step, twice as far
				if f & FLYER == 0:
					f = spawns.far(i, f, p, feet, far2, now)
				flags[i] = f
				continue
			step_dt = dt * 2.0
		var spd := _speed[kind[i]]
		if f & SLOWED:
			if now < slow_to[i]:
				spd *= SLOW
			else:
				f &= ~SLOWED
		var v: Vector2
		if f & STREAM:
			v = vel[i]
		else:
			var d := feet - p
			var l := d.length()
			v = d * (spd / l) if l > 0.5 else Vector2.ZERO
			if f & FLYER:
				v += Vector2(-v.y, v.x) * (WOBBLE / maxf(spd, 1.0) * sin((now - born[i]) * 5.0 + float(seed[i]) * 0.1))
			elif f & TURN:
				if now >= turn_to[i]:
					turn_to[i] = now + TURN_TIME
					if flow.clear(p, feet):
						f &= ~TURN
				if f & TURN:
					var way: Vector2 = flow.heading(p)
					v = way * spd if way != Vector2.ZERO else v
			vel[i] = v
		var np := p + v * step_dt + sep[i]
		if f & PUSHED:
			var pu := push[i]
			var pl := pu.length()
			if pl <= decay:
				push[i] = Vector2.ZERO
				f &= ~PUSHED
			else:
				pu *= (pl - decay) / pl
				push[i] = pu
				np += pu * step_dt
		if f & FLYER:
			if f & STREAM:
				if np.x < 0.0 or np.y < 0.0 or np.x > map.x or np.y > map.y \
						or (np.distance_squared_to(feet) > gone2 and (np - feet).dot(v) > 0.0):
					flags[i] = f
					_remove_alive(i) # past the far edge (or off the map): it leaves, no kill
					continue
			else:
				np = np.clamp(Vector2.ZERO, map)
		else:
			var gx := int(np.x * inv)
			var gy := int(np.y * inv)
			if np.x < 0.0 or np.y < 0.0 or gx >= wc or gy >= wr or walk[gy * wc + gx] != 0:
				np = spawns.slide(p, np)
				if f & TURN == 0 and p.distance_squared_to(np) < spd * spd * step_dt * step_dt * 0.5:
					f |= TURN
					turn_to[i] = now + TURN_TIME
		pos[i] = np
		if f & FLYER == 0:
			f = spawns.far(i, f, np, feet, far2, now) # may move it
		flags[i] = f
	sep.fill(Vector2.ZERO)


## Pairs closer than their radii (walkers with walkers, flyers with flyers) push apart. Each live cell of `parity`
## (every other cell, the other half next step) against itself and its four forward neighbours, so each pair is met
## once; a foe looks at SEP_CHECKS candidates at most, from a start that turns each step, and stops after SEP_MAX
## overlaps. Off-screen and dead foes skip it; a frozen foe pushes but isn't pushed.
func _separate(parity: int) -> void:
	var h := hash
	var cols := h.cols
	var rows := h.rows
	var b := h.build_no
	var stamp := h.stamp
	var start := h.start
	var count_c := h.count
	var items := h.items
	var touched := h.touched
	var near := _near
	var turn := _steps
	for t in h.touched_n:
		var c := touched[t]
		if c & 1 != parity:
			continue
		near.clear()
		var own := count_c[c]
		var s0 := start[c]
		for k in own:
			near.append(items[s0 + k])
		var cx := c % cols
		var cy := c / cols
		var right := cx + 1 < cols
		var down := cy + 1 < rows
		for q in 4:
			var nc := -1
			if q == 0 and right:
				nc = c + 1
			elif q == 1 and down and cx > 0:
				nc = c + cols - 1
			elif q == 2 and down:
				nc = c + cols
			elif q == 3 and down and right:
				nc = c + cols + 1
			if nc < 0 or stamp[nc] != b:
				continue
			var s1 := start[nc]
			for k in count_c[nc]:
				near.append(items[s1 + k])
		var total := near.size()
		for a in own:
			var ia := near[a]
			if ia >= n:
				continue
			var fa := flags[ia]
			if fa & (OFF | DEAD | FROZEN):
				continue
			var span := total - a - 1
			if span <= 0:
				continue
			var pa := pos[ia]
			var ra := _radius[kind[ia]]
			var looks := mini(span, SEP_CHECKS)
			var first := (turn + a * 3) % span if span > SEP_CHECKS else 0
			var hits := 0
			for j in looks:
				var ib := near[a + 1 + (first + j) % span]
				if ib >= n:
					continue
				var fb := flags[ib]
				if fb & (OFF | DEAD) or (fa ^ fb) & FLYER:
					continue
				var d := pa - pos[ib]
				var mr := ra + _radius[kind[ib]]
				var l2 := d.length_squared()
				if l2 >= mr * mr:
					continue
				if l2 < 0.0001:
					d = Vector2.from_angle(float(seed[ia]) * 0.0246)
					l2 = 1.0
				var l := sqrt(l2)
				var corr := d * ((mr - l) / l * SEP_SHARE)
				sep[ia] += corr
				if fb & FROZEN == 0:
					sep[ib] -= corr
				hits += 1
				if hits >= SEP_MAX:
					break


## Takes the dead slots out (swap-remove from the end), keeping uid -> slot right.
func _compact() -> void:
	var i := 0
	while i < n:
		if flags[i] & DEAD == 0:
			i += 1
			continue
		slot_of[uid[i]] = 0
		n -= 1
		if i != n:
			_move_slot(n, i)
	alive_n = n


func _move_slot(from: int, to: int) -> void:
	pos[to] = pos[from]
	vel[to] = vel[from]
	push[to] = push[from]
	sep[to] = sep[from]
	hp[to] = hp[from]
	kind[to] = kind[from]
	uid[to] = uid[from]
	flags[to] = flags[from]
	born[to] = born[from]
	flash_to[to] = flash_to[from]
	frozen_to[to] = frozen_to[from]
	slow_to[to] = slow_to[from]
	far_from[to] = far_from[from]
	turn_to[to] = turn_to[from]
	seed[to] = seed[from]
	slot_of[uid[to]] = to + 1


## Leaves the field alive (a stream past the far edge, the dawn's burn): no kill, no reward.
func _remove_alive(i: int) -> void:
	if flags[i] & DEAD:
		return
	flags[i] |= DEAD
	alive_n -= 1
	slot_of[uid[i]] = 0


# ---- Hits ---------------------------------------------------------------------------------------------------------

## The slot of a live swarm foe `id` (-1 = none).
func slot(id: int) -> int:
	if id <= 0 or id >= slot_of.size():
		return -1
	var s := slot_of[id] - 1
	if s < 0 or flags[s] & DEAD:
		return -1
	return s


## The hit centre of slot `i`.
func centre_of(i: int) -> Vector2:
	return pos[i] - Vector2(0.0, _cy[kind[i]])


func radius_of(i: int) -> float:
	return _radius[kind[i]]


## Hurts slot `i` for `dmg` (x10), knocked by `push_v` (px/s x the kind's knockback). Returns TARGETS.Result.
func hurt(i: int, dmg: int, push_v: Vector2, weapon := "") -> int:
	if flags[i] & DEAD or dmg <= 0:
		return TARGETS.Result.NONE
	hp[i] -= dmg
	var at := centre_of(i)
	if hp[i] > 0:
		flash_to[i] = clock + FLASH
		if flags[i] & STREAM == 0 and push_v != Vector2.ZERO:
			push[i] = push_v * _knock[kind[i]]
			flags[i] |= PUSHED
		if run.events != null:
			run.events.foe_hit.emit(at, dmg, false, weapon)
		return TARGETS.Result.HIT
	if run.events != null:
		run.events.foe_hit.emit(at, dmg, true, weapon)
	kill(i, weapon)
	return TARGETS.Result.KILLED


## Slot `i` dies: a pop, the kill counted and paid (run.on_kill with the full info).
func kill(i: int, weapon := "", rewarded := true) -> void:
	if flags[i] & DEAD:
		return
	var k := kind[i]
	var at := centre_of(i)
	_remove_alive(i)
	draw.add_pop(pos[i], k, seed[i])
	if not rewarded:
		return
	kills += 1
	var id: String = KINDS.IDS[k]
	_swarm_kills[id] = int(_swarm_kills.get(id, 0)) + 1
	var info := {"id": id, "pos": at, "swarm": true, "elite": flags[i] & ELITE_TINT != 0, "boss": false,
		"xp": KINDS.xp_at(k, run.director.time()) * (5.0 if flags[i] & ELITE_TINT else 1.0), "weapon": weapon}
	run.stat("swarm_killed_" + id)
	run.on_kill(id, at, info)


## Every live swarm foe stops for `secs` (STILL NIGHT; brains are PICKUPS' to freeze).
func freeze_all(secs: float) -> void:
	for i in n:
		if flags[i] & DEAD == 0:
			freeze(i, secs)


func freeze(i: int, secs: float) -> void:
	frozen_to[i] = maxf(frozen_to[i], clock + secs)
	flags[i] |= FROZEN


## Slot `i` moves at SLOW x its speed for `secs` (MILKY WAY).
func slow(i: int, secs: float) -> void:
	slow_to[i] = maxf(slow_to[i], clock + secs)
	flags[i] |= SLOWED


## Kills every swarm foe inside `rect` (BELL BURST: the view); returns how many.
func kill_in(rect: Rect2, weapon := "bomb") -> int:
	var out := 0
	for i in n:
		if flags[i] & DEAD == 0 and rect.has_point(pos[i]):
			kill(i, weapon)
			out += 1
	return out


## The dawn: every swarm foe burns away (a pop each, no reward).
func burn_all() -> void:
	for i in n:
		if flags[i] & DEAD == 0:
			kill(i, "", false)


func _on_wick_hurt(_hp: int, _source: String) -> void:
	var at: Vector2 = run.player_pos
	_near.clear()
	hash.gather(Rect2(at - Vector2(SHOVE_R, SHOVE_R), Vector2(SHOVE_R, SHOVE_R) * 2.0), _near)
	for i in _near:
		if i < n and flags[i] & (DEAD | STREAM) == 0:
			var d := pos[i] - at
			if d.length_squared() < SHOVE_R * SHOVE_R:
				push[i] = (d.normalized() if d != Vector2.ZERO else Vector2.RIGHT) * SHOVE
				flags[i] |= PUSHED


# ---- Queries ------------------------------------------------------------------------------------------------------

## The swarm foe (or scaled boss) touching Wick's body circle: arcade_targets.contact.
func contact(body: Vector2, radius: float) -> String:
	return run.targets.contact(body, radius)


## Swarm foes' centres within `r` of `p` (the bots' dodge): arcade_targets.positions_near.
func positions_near(p: Vector2, r: float, out: PackedVector2Array) -> int:
	return run.targets.positions_near(p, r, out)


## The bosses alive for the HUD's bars: [{"name": string id, "hp": int, "max_hp": int}], oldest first.
func bosses() -> Array:
	return bosses_mod.bars()


## This stream's keys for run.summary().
func summary() -> Dictionary:
	return {"swarm_kills": kills, "swarm_by_kind": _swarm_kills.duplicate(), "elites": elites.killed,
		"bosses_killed": bosses_mod.killed.duplicate(), "peak_alive": peak_alive}
