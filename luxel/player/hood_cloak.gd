class_name LxHoodCloak
extends RefCounted
## The Shutter Hood as a move (Marwan, 2026-12-17: "only you can trigger the cloak when you don't have the lantern in
## your hand, using space for a limited time. Also, when you trigger the cloak, no one can see you, not even the
## enemies, but make it balanced").
## Space (gamepad: left stick click) with the Hood and the lantern out of Wick's hand pulls the cowl on for DURATION_S.
## While it holds, nothing sees or hears him: the Manor's lamp staff and portraits (LxIsland1Rule.is_wick_cloaked) and
## every ordinary foe (LxEnemyBrain._get_real_wick_pos answers "far away", so they lose him and go back to their rounds).
## The balance:
## - it never fools a boss or the Curfew Keeper (they hunt by more than sight);
## - an attack already thrown keeps its lane: the cloak hides, it doesn't shield;
## - it ends at once when the lantern comes back to his hand (a catch, a recall, a zip's landing) or he is hurt;
## - it then rests for COOL_PER_S x the time it was worn (COOL_MIN_S .. COOL_MAX_S), so a short use costs little;
## - its last WARN_S flicker, and the HUD shows the time left and the rest (rule_fx.gd).
## On every island the move needs the Hood; the state is static (one Wick) and cleared on a region load or a new run.

const DURATION_S: float = 5.0
const WARN_S: float = 1.0
const COOL_PER_S: float = 1.4
const COOL_MIN_S: float = 2.0
const COOL_MAX_S: float = 7.0
const FLAG_HOOD: String = "item_shutter_hood"
const FLAG_LEARNED: String = "tut_cloak_done"  # the SPACE keycap over Wick stops after the first use
const KEY: Key = KEY_SPACE
const PAD: JoyButton = JOY_BUTTON_LEFT_STICK

static var left: float = 0.0       # seconds of cloak left (0 = off)
static var cool: float = 0.0       # seconds until it can be worn again
static var cool_max: float = 1.0   # this rest's full length (HUD)
static var _worn: float = 0.0      # how long this use has lasted
static var _key_was: bool = false
static var _hooked: bool = false


static func has_hood() -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get(FLAG_HOOD, false))


## FINALE2 EPILOGUE: the Keeper's cloak upgrades the Shutter Hood once taken on Bell Isle (FLAG_CLOAK).
static func has_keeper_cloak() -> bool:
	return LxFinale.enabled() and LxFinale.flag(LxFinale.FLAG_CLOAK)


const FLAG_KC_KEY: String = "fin_cloak_key_done"


## The Keeper's cloak is taken but Space has never toggled it yet: wick_cloak.gd shows a SPACE keycap over him.
static func keeper_cloak_key_due() -> bool:
	return has_keeper_cloak() and Lx.state != null and not bool(Lx.state.story_flags.get(FLAG_KC_KEY, false)) \
		and not LxEpilogue.running()


static func keeper_cloak_active() -> bool:
	return has_keeper_cloak() and LxFinale.flag(LxFinale.FLAG_CLOAK_ON)


static func set_keeper_cloak(on: bool, w: LxWick = null) -> void:
	if not has_keeper_cloak() or Lx.state == null:
		return
	var prev: bool = bool(Lx.state.story_flags.get(LxFinale.FLAG_CLOAK_ON, false))
	Lx.state.story_flags[LxFinale.FLAG_CLOAK_ON] = on
	left = 0.0
	cool = 0.0
	_worn = 0.0
	if prev != on and Lx.events != null:
		var pos: Vector2 = w.global_position if (w != null and is_instance_valid(w)) else Vector2.ZERO
		Lx.events.sfx_requested.emit("shadow_whisper" if on else "prop_rustle", pos, false)


static func toggle_keeper_cloak(w: LxWick = null) -> bool:
	if not has_keeper_cloak() or (w != null and w.dead):
		return false
	Lx.state.story_flags[FLAG_KC_KEY] = true # the SPACE keycap has done its job
	var next: bool = not keeper_cloak_active()
	set_keeper_cloak(next, w)
	return next


static func hides_from_enemies() -> bool:
	return left > 0.0 or keeper_cloak_active() or (LxFinale.enabled() and LxEpilogue.is_ceremony_calm())


static func active() -> bool:
	return left > 0.0 or keeper_cloak_active()


## 1 = just put on, 0 = gone: for the HUD ring.
static func fraction() -> float:
	return clampf(left / DURATION_S, 0.0, 1.0)


static func lantern_out(w: LxWick) -> bool:
	return w != null and w.has_lantern() and w.lantern != null and w.lantern.is_out()


static func can_start(w: LxWick) -> bool:
	return w != null and not w.dead and has_hood() and lantern_out(w) and left <= 0.0 and cool <= 0.0


static func try_start(w: LxWick) -> bool:
	if not can_start(w):
		if w != null and has_hood() and lantern_out(w) and left <= 0.0 and Lx.events != null:
			Lx.events.sfx_requested.emit("denied", w.global_position, false) # still resting
		return false
	left = DURATION_S
	_worn = 0.0
	if Lx.state != null:
		Lx.state.story_flags[FLAG_LEARNED] = true
	_hook_events()
	if Lx.events != null:
		Lx.events.sfx_requested.emit("shadow_whisper", w.global_position, false)
	return true


static func end() -> void:
	if left <= 0.0:
		return
	left = 0.0
	cool = clampf(_worn * COOL_PER_S, COOL_MIN_S, COOL_MAX_S)
	cool_max = cool # the cloth as it comes off is LxWickCloak's


static func reset() -> void:
	left = 0.0
	cool = 0.0
	_worn = 0.0


## True when this Space press is the cloak's, so press_fire must not also zip/shoot with it.
static func owns_fire_press(w: LxWick) -> bool:
	return (has_keeper_cloak() or (has_hood() and lantern_out(w))) and _key_down()


## Called once per sim step by LxWick (any island).
static func tick(dt: float, w: LxWick) -> void:
	var down: bool = _key_down()
	if has_keeper_cloak():
		if down and not _key_was and w != null and not w.dead:
			toggle_keeper_cloak(w)
		_key_was = down
		left = 0.0
		cool = 0.0
		_worn = 0.0
		return
	if down and not _key_was and w != null and has_hood() and lantern_out(w) and left <= 0.0:
		try_start(w)
	_key_was = down
	if left > 0.0:
		_worn += dt
		if w == null or w.dead or not lantern_out(w) or left <= dt:
			end()
		else:
			left -= dt
	elif cool > 0.0:
		cool = maxf(0.0, cool - dt)


static func _key_down() -> bool:
	if Lx.input != null and Lx.input.is_cinematic_hold():
		return false # bots press it through try_start
	if Input.is_physical_key_pressed(KEY) or Input.is_key_pressed(KEY):
		return true
	for d: int in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(d, PAD):
			return true
	return false


static func _hook_events() -> void:
	if _hooked or Lx.events == null:
		return
	_hooked = true
	Lx.events.player_damaged.connect(func(_a: float, _p: Vector2, _k: Vector2, _s: String) -> void: end())
