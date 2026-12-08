class_name LxCurfewKeeperSnuff
extends RefCounted
## The Snuffer's Pounce (docs/fullgame/compete/work/D10_KEEPER_P2_DESIGN.md section 3; Marwan's picks 2026-12-07):
## the Curfew Keeper's one lantern test. Phase 2 of the demo's final hunt only (meta lx_hunt), never at the Foundry
## post, and only once Wick knows the throw. He hunts the light, not Wick: a 0.90 s tell (a wine ring with a rose rim
## on the light, a rose thread from his eye) that follows the light until 80 %, then cream and still; a 0.36 s leap
## (the phase 2 leap's, untouchable) into the 44 px ring: 2 hearts there, the move's only damage.
## Light in Wick's hand: the light is Wick (his Leap Smash, the phase 2 combo slam included). Light loose (thrown,
## hanging, hooked): he lands on it and PINS it 1.6 s under his snuffer, its pool dimming as the count. Recall or zip
## during the pin: the light tears out through him (a pierce heavy hit, the player's own recall or zip) and he reels
## OPEN 1.4 s with no ward. No answer: the light is SNUFFED (back in Wick's hand dark: no bolts or throw for 2 s, the
## dash kept). Wick 180 px from the pin gives it up (snuffed at once, before the lantern's 192 px return). A posture
## break, a give-up, death, the steal and a region change release the pin. moves.gd calls in; draw_snuff.gd draws.

const S_RECOVER: int = LxEnemyBrain.State.RECOVER
const PIN_R: float = 12.0 # a loose light this close to the landing is pinned
const PIN_S: float = 1.6
const REEL_S: float = 1.4
const SNUFF_S: float = 2.0
const WALK_AWAY: float = 180.0
const PIN_LIGHT: Vector2 = Vector2(1.0, 0.3) # the pinned pool: 100 -> 30 % over the pin
const DARK_LIGHT: float = 0.3 # the snuffed lantern's pool while the lock runs
const META_LIGHT: StringName = &"lx_pin_light" # LxLantern.get_light_radius multiplies by it
const LOCKED_MOVES: Array[String] = ["bolt", "throw"]

var stage: String = "" # tell | air | land | pin | reel | dark (the recovery after a snuff)
var opening_due: bool = false # phase 2's first attack is the pounce (armed once, at the shift)
var plain_next: bool = false # Marwan 2026-12-07 "alternate": after a pounce the next leap slot is a plain Leap Smash
var light: String = "held" # what the ring follows: held | loose
var jump_t: float = 9.0 # since the ring jumped from Wick to a thrown light (draw: a 2-frame streak)
var jump_from: Vector2 = Vector2.ZERO
var pin_at: Vector2 = Vector2.ZERO
var pin_len: float = PIN_S
var ripped: bool = false
var fx_kind: String = "" # rip | snuff (draw)
var fx_t: float = 9.0
var fx_at: Vector2 = Vector2.ZERO
var _lan: WeakRef = null


func reset() -> void:
	release(null)
	stage = ""; opening_due = false; plain_next = false; light = "held"; jump_t = 9.0; ripped = false; fx_kind = ""; fx_t = 9.0


## The pounce exists only in the demo hunt's phase 2 and once Wick knows the throw (else phase 2 is as it always was).
static func allowed(k: LxEnemyBrain) -> bool:
	return k.phase >= 2 and k.has_meta(&"lx_hunt") and str(k.get_meta(&"lx_hunt")) != "steal" \
		and Lx.state != null and Lx.state.has_move("throw")


func arm(k: LxEnemyBrain) -> void:
	opening_due = k.has_meta(&"lx_hunt") # the shift happens once: never re-armed by a room arrival or a reload


## select(): the first attack after the shift (cooldowns ignored); the Whirl if Wick stands within 44 px.
func opening_pick(k: LxEnemyBrain, dist: float, whirl_r: float) -> String:
	if not opening_due:
		return ""
	if not allowed(k):
		opening_due = false
		return ""
	return "whirl" if dist <= whirl_r else "snuff"


## select(): the pounce takes every other Leap Smash slot in the mid and far bands (his call, "alternate": a plain leap
## comes between, about one pounce every ~20 s), and only while it is off cooldown.
func swap(k: LxEnemyBrain, mv: RefCounted, id: String) -> String:
	if id == "leap" and not plain_next and allowed(k) and bool(mv.call("ready", "snuff")):
		return "snuff"
	return id


func on_begin(k: LxEnemyBrain, mv: RefCounted, id: String) -> void:
	if id != "toll": opening_due = false
	if id == "snuff": plain_next = true
	elif id == "leap": plain_next = false
	if id != "snuff":
		return
	stage = "tell"; ripped = false; jump_t = 9.0
	light = _kind(k)
	mv.set("target", _light_point(k))
	mv.call("_plan_leap", k)
	_count(k, "pounces")


## The tell, until the lock: the ring follows the light (it jumps when the light leaves Wick's hand).
func track(k: LxEnemyBrain, mv: RefCounted, dt: float) -> void:
	var kind: String = _kind(k)
	if kind != light:
		if kind == "loose": jump_from = mv.get("target") as Vector2; jump_t = 0.0
		light = kind
	mv.set("target", _light_point(k))
	mv.call("_plan_leap", k)
	k._turn_toward(((mv.get("target") as Vector2) - k.pos).angle(), 5.0, dt)


func commit(k: LxEnemyBrain, mv: RefCounted) -> void:
	stage = "air"
	var c: Dictionary = mv.call("cfg") as Dictionary
	var tg: Vector2 = mv.get("target") as Vector2
	mv.set("dur", float(c["air"])); mv.set("air_t", 0.0); mv.set("from_pos", k.pos)
	k.state_timer = float(c["air"]) + 0.12 # the leap's land hold (moves.LAND_HOLD)
	if k.pos.distance_to(tg) > 1.0: k.facing = (tg - k.pos).angle()
	mv.call("_zone", "ring", tg, tg, float(c["r"]))
	k.emit_sfx("keeper_vault_air")
	var lan: LxLantern = _lantern(k)
	if light == "loose" and lan != null and _light_point(k).distance_to(tg) > PIN_R:
		_count(k, "out_of_reach") # thrown where he can't land (out of his yard, over a gap): no pin, no opening


func step(k: LxEnemyBrain, mv: RefCounted, dt: float, wp: Vector2) -> void:
	match stage:
		"air":
			var air: float = float(mv.get("air_t")) + dt
			mv.set("air_t", air)
			var dur: float = float(mv.get("dur"))
			k.pos = (mv.get("from_pos") as Vector2).lerp(mv.get("target") as Vector2, clampf(air / maxf(dur, 0.01), 0.0, 1.0))
			k.position = k.pos.round()
			if air >= dur: _land(k, mv, wp)
		"land": # empty floor: exactly the phase 2 leap (its hold, then the combo slam or the recovery)
			mv.set("land_t", float(mv.get("land_t")) + dt)
			if k.state_timer > 0.0:
				return
			stage = ""
			if k.phase >= 2 and wp.distance_to(k.pos) <= 112.0 and bool(k.call("wick_in_territory", 4.0)) and k._is_on_screen():
				mv.call("_chain", k, "slam", "combos")
				return
			mv.call("_enter_recover", k)
		"pin":
			_step_pin(k, mv, wp)


func _land(k: LxEnemyBrain, mv: RefCounted, wp: Vector2) -> void:
	var c: Dictionary = mv.call("cfg") as Dictionary
	k.pos = mv.get("target") as Vector2; k.position = k.pos.round(); mv.set("land_t", 0.0)
	if wp.distance_to(k.pos) <= float(c["r"]):
		mv.call("_hit", k, float(c["dmg"]), k.pos, int(mv.get("serial")), "snuff")
	mv.call("_boom", k, k.pos, 0.80, 16, 18.0)
	k.emit_sfx("keeper_vault_land")
	var lan: LxLantern = _lantern(k)
	var w: LxWick = k.real_wick()
	if lan != null and lan.state == LxLantern.State.HANGING and not (w != null and w.is_zipping()) and lan.pos.distance_to(k.pos) <= PIN_R:
		_pin(k, mv, lan)
		return
	k.emit_sfx("keeper_break_bell")
	stage = "land"


func _pin(k: LxEnemyBrain, mv: RefCounted, lan: LxLantern) -> void:
	stage = "pin"
	pin_len = PIN_S * float(mv.call("assist_space"))
	k.state_timer = pin_len
	pin_at = lan.pos
	_lan = weakref(lan)
	lan.visible = false # the cone covers it: draw_snuff.gd draws its leak, above the night
	lan.set_meta(&"lx_pinned", true) # a region load mid-pin shows it again (unlock)
	_hold(k, lan, 0.0)
	k.emit_sfx("keeper_snuff_pin")
	_count(k, "pins")


## The pinned light stays HANGING (recall and zip work as ever) but can't come back on its own: its timer is held.
func _hold(_k: LxEnemyBrain, lan: LxLantern, f: float) -> void:
	lan.hang_timer = 999.0
	lan.vel = Vector2.ZERO
	lan.pos = pin_at; lan.prev_pos = pin_at; lan.global_position = pin_at.round()
	lan.set_meta(META_LIGHT, lerpf(PIN_LIGHT.x, PIN_LIGHT.y, f))


func _step_pin(k: LxEnemyBrain, mv: RefCounted, wp: Vector2) -> void:
	var lan: LxLantern = _pinned()
	var w: LxWick = k.real_wick()
	if lan == null or w == null:
		release(k); stage = ""; mv.call("_enter_recover", k)
		return
	if ripped or w.is_zipping() or (lan.state == LxLantern.State.RECALLING and not lan.harmless_recall):
		_rip(k, mv, lan, w)
		return
	if lan.state != LxLantern.State.HANGING: # taken some other way (caught, stolen): no opening
		release(k); stage = ""; mv.call("_enter_recover", k)
		return
	if k.state_timer <= 0.0 or wp.distance_to(pin_at) > WALK_AWAY:
		_snuff(k, mv, lan, w)
		return
	_hold(k, lan, 1.0 - clampf(k.state_timer / maxf(pin_len, 0.01), 0.0, 1.0))


## brain.take_hit: a recall or zip hit while he pins the light is the rip (it pierces his ward).
func rip_hit(k: LxEnemyBrain, src: String) -> bool:
	if stage != "pin" or ripped or not (src == LxHit.SOURCE_RECALL or src == LxHit.SOURCE_ZIP):
		return false
	ripped = true
	_mark_rip(k) # counted here: the rip may break his posture, and the break ends the pin before the next tick
	return true


func _mark_rip(k: LxEnemyBrain) -> void:
	fx_kind = "rip"; fx_t = 0.0; fx_at = pin_at
	_count(k, "rips")
	k.emit_sfx("keeper_snuff_rip")


## The light tears out through him. The player's own recall slam or zip hit lands it (rip_hit made it pierce); if
## neither reached him yet, the same hit is made here and he joins that flight's hit list (never a second hit).
func _rip(k: LxEnemyBrain, mv: RefCounted, lan: LxLantern, w: LxWick) -> void:
	var already: bool = ripped
	release(k)
	ripped = true; stage = "reel"
	if not already:
		_mark_rip(k)
		var zip: bool = w.is_zipping()
		var src: String = LxHit.SOURCE_ZIP if zip else LxHit.SOURCE_RECALL
		var dmg: float = (Lx.state.get_effective_zip_damage() if Lx.state != null else 1.75) if zip else lan.recall_damage
		var dir: Vector2 = (k.pos - w.global_position).normalized() if k.pos.distance_to(w.global_position) > 0.5 else Vector2.UP
		var hit: LxHit = LxHit.make(src, dmg, dir, pin_at, lan.shield_wear, true, true, w, false)
		var eid: int = k.get_instance_id()
		if zip and w.move_throw != null: w.move_throw.zip_hit_ids.append(eid)
		else: lan.hit_ids.append(eid)
		ripped = true
		w.on_hit_landed(hit, k.take_hit(hit), pin_at, 0.085, 0.14) # the same weight as the recall slam or a zip hit
	if k.state != LxEnemyBrain.State.COMMIT or k.state == LxEnemyBrain.State.DEAD:
		return # the rip broke his posture (a break replaces the reel), took the last sliver, or killed him
	mv.call("_enter_recover", k)
	var reel: float = REEL_S * float(mv.call("assist_space"))
	mv.set("dur", reel); k.state_timer = reel; k.last_recover_duration = reel


## Too late: the light goes out under the cone and comes back to Wick's hand dark.
func _snuff(k: LxEnemyBrain, mv: RefCounted, lan: LxLantern, w: LxWick) -> void:
	release(k)
	stage = "dark"
	fx_kind = "snuff"; fx_t = 0.0; fx_at = pin_at
	_count(k, "snuffs")
	lan.reset_to_hand(w.global_position)
	lock(w, SNUFF_S / float(mv.call("assist_space")))
	w.emit_sfx("e5_snuff", pin_at, true)
	k.emit_sfx("keeper_snuff")
	mv.call("_enter_recover", k)


## Lets go of a pinned light (break, give-up, death, the steal, a region change, the end of the pin): it hangs where
## it lies with a fresh timer and comes back on its own as usual. He never keeps the light outside the steal.
func release(_k: LxEnemyBrain) -> void:
	var lan: LxLantern = _pinned()
	_lan = null
	if lan == null:
		return
	lan.visible = true
	if lan.has_meta(META_LIGHT): lan.remove_meta(META_LIGHT)
	if lan.has_meta(&"lx_pinned"): lan.remove_meta(&"lx_pinned")
	if lan.state == LxLantern.State.HANGING: lan.hang_timer = lan.hang_max


func _pinned() -> LxLantern:
	var o: Object = _lan.get_ref() if _lan != null else null
	return o as LxLantern if o is LxLantern and is_instance_valid(o) else null


## moves.abort(): every interruption lets the light go.
func abort(k: LxEnemyBrain) -> void:
	release(k)
	stage = ""


## The brain's ward: narrow (+-35 deg about the leap's travel) while he pins, none while he reels; -1 = not his.
func ward(mv: RefCounted) -> float:
	if str(mv.get("atk")) != "snuff":
		return -1.0
	if stage == "pin": return LxCurfewKeeperBrain.WARD_NARROW
	if stage == "reel": return 0.0
	return -1.0


## draw.gd: which sheet anim (phase 2 appends _p2) and how far into it.
func anim(mv: RefCounted, st: int) -> String:
	match stage:
		"tell": return "pounce_tell"
		"air": return "pounce_air"
		"land": return "vault_land"
		"pin": return "snuff_hold"
		"reel": return "snuff_torn"
	return "vault_recover" if st == S_RECOVER else "guard"


## snuff_torn: frames 0-3 once (0.40 s), then the slumped pair loops through the rest of the reel.
func anim_time(k: LxEnemyBrain, mv: RefCounted) -> float:
	if stage != "reel":
		return k.anim_t
	var el: float = maxf(0.0, float(mv.get("dur")) - k.state_timer)
	return el if el < 0.40 else 0.40 + fmod(el - 0.40, 0.44)


## Every tick (moves.tick_fx): the draw clocks and the snuff lock's end (the light comes back: e5_rekindle).
func tick(k: LxEnemyBrain, dt: float) -> void:
	jump_t += dt; fx_t += dt
	var w: LxWick = k.real_wick()
	if w != null and w.has_meta(&"lx_snuff_left"):
		var left: float = float(w.get_meta(&"lx_snuff_left")) - dt
		if left > 0.0: w.set_meta(&"lx_snuff_left", left)
		else:
			unlock(w)
			w.emit_sfx("e5_rekindle", w.global_position, false)


## The snuffed light: no bolts or throw (Wick's own move lock: the HUD tray greys them), the pool down to a glow.
static func lock(w: LxWick, secs: float) -> void:
	for m: String in LOCKED_MOVES:
		if not w.is_move_locked(m): w.set_move_locked(m, true)
	w.set_meta(&"lx_snuff_left", secs)
	if w.lantern != null: w.lantern.set_meta(META_LIGHT, DARK_LIGHT)


static func locked(w: LxWick) -> bool:
	return w != null and w.has_meta(&"lx_snuff_left")


## The lock's end, and every region load (wick.reset_for_room): only what the snuff set is undone.
static func unlock(w: LxWick) -> void:
	if w == null:
		return
	if w.lantern != null: # a pin or a snuff left on the lantern (a region load mid-pin: the Keeper is gone)
		if w.lantern.has_meta(&"lx_pinned"): w.lantern.visible = true; w.lantern.remove_meta(&"lx_pinned")
		if w.lantern.has_meta(META_LIGHT): w.lantern.remove_meta(META_LIGHT)
	if not w.has_meta(&"lx_snuff_left"):
		return
	w.remove_meta(&"lx_snuff_left")
	for m: String in LOCKED_MOVES: w.set_move_locked(m, false)


static func _kind(k: LxEnemyBrain) -> String:
	var lan: LxLantern = _lantern(k)
	if lan == null: return "held"
	return "loose" if lan.state == LxLantern.State.FLYING or lan.state == LxLantern.State.HANGING else "held"


static func _lantern(k: LxEnemyBrain) -> LxLantern:
	var w: LxWick = k.real_wick()
	return w.lantern if w != null and w.lantern != null and w.has_lantern() else null


## Where the light will be: Wick's feet while he holds it (or it flies back to him), where it will come to rest while
## it flies (its own steps, walked to the first wall), where it hangs.
static func _light_point(k: LxEnemyBrain) -> Vector2:
	var lan: LxLantern = _lantern(k)
	if lan == null: return k.wick_pos()
	match lan.state:
		LxLantern.State.HANGING: return lan.pos
		LxLantern.State.FLYING: return _rest_point(k, lan)
	return k.wick_pos()


static func _rest_point(k: LxEnemyBrain, lan: LxLantern) -> Vector2:
	var w: LxWick = k.real_wick()
	var step_d: float = lan.throw_speed / float(Engine.physics_ticks_per_second)
	var p: Vector2 = lan.pos
	var d: float = lan.dist_traveled
	var n: int = 0
	while d < lan.max_range and n < 200:
		var nxt: Vector2 = p + lan.dir * step_d
		if w != null and w.world_lantern_blocked(k.world_ctx, p, nxt):
			break
		p = nxt; d += step_d; n += 1
	return p


static func _count(k: LxEnemyBrain, key: String) -> void:
	var st: Dictionary = k.get("stats") as Dictionary
	st[key] = int(st.get(key, 0)) + 1
