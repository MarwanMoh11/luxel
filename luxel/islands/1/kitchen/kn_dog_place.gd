class_name LxKnDogPlace
extends LxKnSettle
## An andiron's place in the Manor Kitchen (1:manor_r4): where one of the kitchen's two firedogs (a roster `firedog`,
## its id in prop `dog`) stands as a cast-iron andiron by a fire: one on the range's hearth, one by the scullery copper.
## Invisible: the dog draws itself. While the dog stands here it IS furniture: drawn as the andiron (no eyes, no glow,
## luxel/enemies/firedog/andiron.gd), and this place is a low iron kerb (solid, stops song and sight, not the fire's
## light): bell song breaks on it (a hiss of steam shows where), bolts and the kit clang off it with a few sparks, and it
## doesn't see the kitchen (its notice is off). The hearth andiron's kerb stands across the Dusk bell's only line to the
## firebox.
## What wakes the iron is the lantern's light on it: the lantern set down within `wake_light` (hung on the rack hook
## beside the hearth, or thrown), or carried right up to it (Wick within `wake_r` with it in hand). A War ring wakes it
## too (the island's War rule on the dog is caught here). One wake is the house's: every andiron in the room wakes. Each
## transforms first (the iron creaks, the legs unfold, the head lifts, the eyes ignite) and its notice is held until the
## transform ends, so it can't act before it is a hound. Up, its place is open floor and open air, so Dusk can reach the
## range. Without `stays_up` it walks back when it gives up and folds into the andiron again (the kerb is whole); with
## `stays_up` (r4) a woken dog stays up and on duty until it dies: it never folds back and never lies down cold in the
## dark (its brain's `sleeps_cold` is off here); only leaving the room (a reload) stands it on the hearth again.
## The solid part is a low strip (BACK_H px deep) at the front of the place, so the dog standing just behind it is never
## pushed out by it. Only this place gives a firedog the disguise.
## Props: size [w, h] (pos = the middle of its bottom edge, like a settle), dog (the firedog's id), wake_r (px, held
## lantern; 0 = none), wake_light (px, the lantern set down; 0 = none), stays_up (bool), face (radians the statue faces
## while it stands; default north, to the fire).

const BACK_H: float = 6.0      # depth of the solid strip at the front of the gap
const SEAT_R: float = 8.0      # how near its home the dog must be to count as lying in its place
const PIN_R: float = 24.0      # a dog in its routine this near home is laid back down on the spot
const HISS_SECS: float = 0.5

var dog_id: String = ""
var wake_r: float = 0.0
var wake_light: float = 0.0
var stays_up: bool = false
var up: bool = false           # stays_up: woken for good this visit (never furniture again)
var face: float = -PI * 0.5
var roused: int = 0            # times a War ring got it up (tests read it)
var blows: int = 0             # hits that rang off its back while it lay here
var _dog: LxEnemyBrain = null
var _notice_keep: float = -1.0
var _hiss_t: float = 0.0
var _hiss_war: bool = false
var _iron: LxFiredogAndiron = null   # the dog's disguise (made here, so only this dog has one)


func _setup_kind() -> void:
	kind = "kn_dog_place"
	dog_id = str(props.get("dog", ""))
	wake_r = float(props.get("wake_r", 0.0))
	wake_light = float(props.get("wake_light", 0.0))
	stays_up = bool(props.get("stays_up", false))
	face = float(props.get("face", -PI * 0.5))


func dog() -> LxEnemyBrain:
	if _dog != null and is_instance_valid(_dog):
		return _dog
	_dog = null
	if region == null or not region.has_method("get_enemies"):
		return null
	for e_v: Variant in (region.call("get_enemies") as Array):
		if e_v is LxEnemyBrain and is_instance_valid(e_v) and (e_v as LxEnemyBrain).enemy_id == dog_id:
			_dog = e_v as LxEnemyBrain
			break
	return _dog


## True while the dog lies in its place (then the place is a bench).
func lying() -> bool:
	if up:
		return false
	var d: LxEnemyBrain = dog()
	return d != null and d.is_alive() and d.state == LxEnemyBrain.State.ROUTINE and d.pos.distance_to(d.home) <= SEAT_R


func engaged() -> bool:
	return active and lying()


func get_solid_rect() -> Rect2:
	if not engaged():
		return Rect2()
	return Rect2(Vector2(pos.x - size.x * 0.5, pos.y - BACK_H), Vector2(size.x, BACK_H))


func on_ring(tone: String, dir: Vector2) -> void:
	if not engaged():
		return
	super.on_ring(tone, dir)
	_hiss_t = HISS_SECS
	_hiss_war = tone.strip_edges().to_lower() == "war"
	if _hiss_war:
		_alarm()


## The house's alarm reached this andiron: it and every other andiron on the hearth wake together.
func _alarm() -> void:
	rouse()
	_wake_iron()
	if region == null or not region.has_method("get_interactables"):
		return
	for it_v: Variant in (region.call("get_interactables") as Array):
		if it_v is LxKnDogPlace and it_v != self and is_instance_valid(it_v) and (it_v as LxKnDogPlace).engaged():
			(it_v as LxKnDogPlace).rouse()
			(it_v as LxKnDogPlace)._wake_iron()


## The alarm: the dog gets up from the hearth and comes for Wick (asleep and cold, it wakes first).
func rouse() -> void:
	var d: LxEnemyBrain = dog()
	if d == null or not d.is_alive() or d.state != LxEnemyBrain.State.ROUTINE:
		return
	if _notice_keep >= 0.0:
		d.notice_radius = _notice_keep
	roused += 1
	if d.get("sleeping") == true and d.has_method("_wake"):
		d.call("_wake")
	elif d.has_method("_enter_notice"):
		d.call("_enter_notice")
	else:
		d.state = LxEnemyBrain.State.NOTICE
		d.state_timer = 0.3


func on_hit(_hit: LxHit) -> bool:
	if not engaged():
		return false
	blows += 1
	_emit_sfx("shield_clang")
	rattle_t = RATTLE_SECS
	LxFiredogAndiron.spark(dog(), _hit.dir) # struck iron furniture: a few dull sparks, nothing more
	return true


func tick(dt: float) -> void:
	super.tick(dt)
	if _hiss_t > 0.0:
		_hiss_t = maxf(0.0, _hiss_t - dt)
		queue_redraw()
	var d: LxEnemyBrain = dog()
	if d == null or not d.is_alive():
		return
	if stays_up:
		if d is LxFiredogBrain and (d as LxFiredogBrain).sleeps_cold:
			(d as LxFiredogBrain).sleeps_cold = false # as an andiron it stands cold, it never lies down
			(d as LxFiredogBrain).sleeping = false
		if not up and d.state != LxEnemyBrain.State.ROUTINE:
			up = true # woken (any way): it stays up and on duty
	_tick_iron(d, dt)
	if engaged() and _light_on_iron(d):
		_alarm() # the lantern's light fell on the statue: the kitchen's iron wakes
	if _notice_keep < 0.0:
		_notice_keep = d.notice_radius
	if not up and d.state == LxEnemyBrain.State.ROUTINE and d.pos.distance_to(d.home) <= PIN_R:
		# lying at the fire: it stays put, nose to the range, and doesn't watch the room
		d.pos = d.home
		d.knock = Vector2.ZERO
		d.facing = face
		d.notice_radius = 0.0
	elif d.notice_radius <= 0.0:
		d.notice_radius = _notice_keep


## The lantern's light on the iron: set down (hung or thrown) within wake_light with a clear line, or held right up to it.
func _light_on_iron(d: LxEnemyBrain) -> bool:
	if Lx.state != null and not Lx.state.has_lantern():
		return false
	var st: int = int(d.call("_get_lantern_state"))
	if st == 0:
		return wake_r > 0.0 and Lx.player != null and is_instance_valid(Lx.player) and Lx.player is Node2D \
			and (Lx.player as Node2D).global_position.distance_to(d.pos) <= wake_r
	if st == 4 or wake_light <= 0.0:
		return false # carried off by a thief: no light to speak of
	var lp: Vector2 = d.call("_get_lantern_pos") as Vector2
	# the light must reach the iron's face: the line runs to the front of its own kerb (which stops sight itself)
	return lp.is_finite() and lp.distance_to(d.pos) <= wake_light and bool(d.call("_has_clear_view", lp, pos + Vector2(0.0, 2.0)))


func _draw() -> void:
	if _hiss_t <= 0.0:
		return
	# where the song broke: a hiss of steam off its iron back (Dusk), or sparks (War)
	var u: float = 1.0 - _hiss_t / HISS_SECS
	var top: Vector2 = Vector2(0.0, -size.y - 6.0)
	for k: int in range(4):
		var x: float = -9.0 + float(k) * 6.0
		var y: float = top.y - roundf(u * (6.0 + float(k % 2) * 4.0))
		var c: Color = (PAL["gold"] if _hiss_war else (PAL["ice"] if u < 0.5 else PAL["sky"])) as Color
		draw_rect(Rect2(Vector2(x, y), Vector2(1.0 if (LxHudFx.flash_reduced() or u > 0.5) else 2.0, 1.0)), c)


## The disguise: made on the first tick (an andiron if the dog lies here, else a hound), then kept in step with the dog.
func _tick_iron(d: LxEnemyBrain, dt: float) -> void:
	if not (d is LxFiredogBrain):
		return
	var f: LxFiredogBrain = d as LxFiredogBrain
	if f.andiron == null or f.andiron != _iron:
		_iron = LxFiredogAndiron.new()
		if lying():
			_iron.set_furniture()
		else:
			_iron.set_hound()
		f.andiron = _iron
	var waking: Array[int] = [LxEnemyBrain.State.NOTICE, LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN]
	if lying():
		if _iron.morph > 0.0:
			_iron.fold() # home again: the hound settles and folds back into the andiron
	elif _iron.morph < 1.0 and not _iron.unfolding():
		if f.state in waking:
			_wake_iron() # up from its place (the alarm's wave, or Wick close to a cold sleeper): it transforms first
		else:
			_iron.set_hound() # thrown out of it some other way (a hit, a debug jump): no disguise left to drop
	if _iron.unfolding() and f.state in waking:
		f.state = LxEnemyBrain.State.NOTICE # never acts mid-transform
		f.state_timer = maxf(f.state_timer, _iron.unfold_left() + LxFiredogBrain.NOTICE_TIME)
	_iron.tick(dt)


## The wake: play the transform and hold the dog in its notice until it ends (its usual notice beat then follows). The
## alarm reaches it two ways (this place's rouse, and the island's War rule on the dog itself, which sets its notice with
## no timer), so every way out of lying lands here.
func _wake_iron() -> void:
	var d: LxEnemyBrain = dog()
	if _iron == null or d == null or d.state == LxEnemyBrain.State.ROUTINE or _iron.morph >= 1.0 or _iron.unfolding():
		return
	_iron.unfold()
	d.state = LxEnemyBrain.State.NOTICE
	d.state_timer = maxf(d.state_timer, _iron.unfold_left() + LxFiredogBrain.NOTICE_TIME)
