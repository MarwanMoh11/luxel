extends RefCounted
## Hosts the five light-thieves (watcher, pincushion, snuffer, grate_hound, collector): spawns each with its node,
## steps them, keeps the dying as remnants until their fade ends, steps hazards, hands out the one attack token
## (only one foe winds up or strikes at a time, with a short quiet gap between turns), pushes crowded foes apart,
## shoves them off Wick when he is hurt, answers what touches him, spaces out lamp snuffs and foe sounds, and serves
## the swarm Snuffer's clips.

const DRAW := preload("res://luxel/arcade/foes/foe_draw.gd")
const BASE := preload("res://luxel/arcade/foes/foe_base.gd")
const SNUFFER_KIT := preload("res://luxel/arcade/foes/snuffer_kit.gd")
const KINDS := {
	"watcher": preload("res://luxel/arcade/foes/watcher.gd"),
	"pincushion": preload("res://luxel/arcade/foes/pincushion.gd"),
	"snuffer": preload("res://luxel/arcade/foes/snuffer.gd"),
	"grate_hound": preload("res://luxel/arcade/foes/grate_hound.gd"),
	"collector": preload("res://luxel/arcade/foes/collector.gd"),
}
const CAP := 36 ## live foes at most
const SPREAD := 16.0 ## px from the anchor for a group spawn
const TURN_GAP := 0.40 ## s of quiet after an attacker lets the token go
const ROOM := 20.0 ## px two foes like between them
const ROOM_PUSH := 34.0
const SOUND_GAP := 0.08 ## s: the same foe sound no more often
const HAZARD := "hazard"

var run ## arcade_run.gd (or a check's stand-in)
var drawer ## foe_draw.gd
var list: Array = [] ## live foes (the run holds this same Array)
var remnants: Array = [] ## dying foes, fading
var hazards: Array = []
var kills := 0
var peak_attackers := 0

var _holder = null ## the foe holding the attack token
var _quiet := 0.0
var _snuff_wait := 0.0
var _heard := {} ## sound id -> anim time it last played
var _snuffer_kit = null


static func has_kind(id: String) -> bool:
	return KINDS.has(id)


func setup(owner_run) -> void:
	run = owner_run
	drawer = DRAW.new()
	drawer.setup(self, owner_run)


## The drawer's layers (the view must exist).
func prepare() -> void:
	drawer.ensure_layers()


func warm() -> void:
	DRAW.warm_all()


func reset() -> void:
	for group: Array in [list, remnants]:
		for foe in group:
			_free_node(foe)
	for group: Array in [list, remnants, hazards]:
		group.resize(0)
	kills = 0
	peak_attackers = 0
	_holder = null
	_quiet = 0.0
	_snuff_wait = 0.0
	_heard = {}


func spawn(kind: String, near: Vector2, nth := 0, of := 1) -> RefCounted:
	drawer.ensure_layers()
	if not KINDS.has(kind) or list.size() >= CAP:
		return null
	var foe = (KINDS[kind] as GDScript).new()
	var at := near
	if of > 1:
		at += Vector2.from_angle(TAU * float(nth) / float(of)) * SPREAD
	foe.setup(self, run, at, kind)
	if not foe.flyer():
		_give_node(foe, at)
	list.push_back(foe)
	return foe


## Live foes (of `kind` when given, not counting any already dying).
func alive(kind := "") -> int:
	var n := 0
	for foe in list:
		if kind == "" or (foe.id == kind and not foe.dead):
			n += 1
	return n


func step(dt: float) -> void:
	drawer.ensure_layers()
	_snuff_wait = maxf(_snuff_wait - dt, 0.0)
	_tend_token(dt)
	var striking := 0
	var i := list.size()
	while i > 0:
		i -= 1
		var foe = list[i]
		if not foe.gone:
			foe.step(dt)
			if foe == _holder and (foe.state == BASE.State.TELL or foe.state == BASE.State.COMMIT):
				striking += 1
		if foe.gone:
			_unlist(foe)
			_free_node(foe)
	peak_attackers = maxi(peak_attackers, striking)
	var k := remnants.size()
	while k > 0:
		k -= 1
		var fading = remnants[k]
		fading.step(dt)
		if fading.gone:
			_free_node(fading)
			remnants.erase(fading)
	var j := hazards.size()
	while j > 0:
		j -= 1
		var hz = hazards[j]
		if hz.has_method("step"):
			hz.step(dt)
		if bool(hz.get("gone")):
			hazards.erase(hz)


## What touches Wick now: a foe's id (it hears about it), "hazard", or "".
func contact() -> String:
	var at: Vector2 = run.player.body_centre()
	var reach: float = run.player.BODY_RADIUS
	for foe in list:
		if not foe.dead and foe.touches(at, reach):
			foe.on_wick_touch()
			return str(foe.id)
	for hz in hazards:
		if bool(hz.get("harmful")) and hz.has_method("touches") and hz.touches(at, reach):
			return HAZARD
	return ""


func hurt_enemy(foe, amount: int, shove: Vector2, origin := Vector2.INF) -> void:
	if not _live(foe) or not foe.take_hit(amount, shove, origin):
		return
	_unlist(foe)
	remnants.push_back(foe)
	kills += 1
	run.on_kill(foe.id, foe.pos)


## Push away from crowding neighbours.
func separation(foe) -> Vector2:
	var push := Vector2.ZERO
	for other in list:
		if other == foe or other.dead:
			continue
		var away: Vector2 = foe.pos - other.pos
		var gap := away.length()
		if gap > 0.1 and gap < ROOM:
			push += away / gap * (ROOM - gap) / ROOM * ROOM_PUSH
	return push


## Throws near foes off `origin` (Wick was hurt there). Bosses stand their ground.
func shove(origin: Vector2, radius := 36.0, speed := 150.0) -> void:
	for foe in list:
		if foe.dead or foe.is_boss():
			continue
		var away: Vector2 = foe.pos - origin
		if away.length_squared() <= radius * radius:
			foe.push_vel = (away.normalized() if away.length_squared() > 0.0001 else Vector2.RIGHT) * speed


func sound(sound_id: String, at := 0.0) -> void:
	if sound_id == "" or run.fx == null:
		return
	if at > 0.0 and _heard.has(sound_id) and at - float(_heard[sound_id]) < SOUND_GAP:
		return
	_heard[sound_id] = at
	if run.fx.has_sound(sound_id):
		run.fx.play(sound_id, 0.06)


## A shared clip kit for the swarm ("snuffer" only).
func kit(kind: String) -> Object:
	if kind != "snuffer":
		return null
	if _snuffer_kit == null:
		_snuffer_kit = SNUFFER_KIT.new()
		_snuffer_kit.load_meta()
	return _snuffer_kit


func request_token(foe) -> bool:
	if not _live(foe):
		return false
	if foe == _holder:
		return true
	if _holder == null and _quiet <= 0.0:
		_holder = foe
		return true
	return false


func has_token(foe) -> bool:
	return foe != null and foe == _holder


func release_token(foe) -> void:
	if foe != null and foe == _holder:
		_let_go()


func can_snuff_lamp() -> bool:
	return _snuff_wait <= 0.0


func note_lamp_snuffed(cooldown := 18.0) -> void:
	_snuff_wait = maxf(_snuff_wait, cooldown)


# ---- inside ----------------------------------------------------------------------------------------------------

func _live(foe) -> bool:
	return foe != null and not foe.dead and foe.listed


## A holder that died or left lets the token go; otherwise the quiet between turns runs down.
func _tend_token(dt: float) -> void:
	if _holder != null and (_holder.dead or _holder.gone or not _holder.listed):
		_let_go()
	elif _quiet > 0.0:
		_quiet = maxf(_quiet - dt, 0.0)


func _let_go() -> void:
	_holder = null
	_quiet = TURN_GAP


func _unlist(foe) -> void:
	list.erase(foe)
	foe.listed = false
	if foe == _holder:
		_let_go()


func _give_node(foe, at: Vector2) -> void:
	var n := Node2D.new()
	n.name = "Foe_" + str(foe.id)
	n.position = at.round()
	n.draw.connect(foe.draw_body.bind(n))
	foe.node = n
	if run.island != null and run.island.has_method("add_actor"):
		run.island.add_actor(n)


func _free_node(foe) -> void:
	if foe.node != null and is_instance_valid(foe.node):
		foe.node.queue_free()
	foe.node = null
