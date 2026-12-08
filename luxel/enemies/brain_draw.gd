class_name LxBrainDraw
extends RefCounted
## Drawing helpers for the base enemy brain (luxel/enemies/brain.gd): the sprite clock and the overlays drawn round a
## foe (tell ring, commit arc, alert and lure marks, recover/stagger orbs, the hp bar). Drawing only: nothing here
## changes a state, a timer, a hitbox or a hit.
##
## The sprite clock: `anim_t` runs from spawn and never restarts, so a one-shot (non-looping) tell or commit drawn on
## it showed only its last frame after the first half-second of a foe's life. anim_time() returns the time since the
## drawn anim (or the state it belongs to) last changed, so every anim starts on its first frame, a one-shot plays
## through once and holds its last frame only when the state outlasts it. A tell anim longer than the real tell is
## played faster so its last frame lands on the strike. Kinds that supply their own clock for a draw (LxRosterAnim)
## set `anim_clock_raw` and are left alone; kinds that zero `anim_t` on a state change (LxAnimClock) compose with it.

const PAL: Dictionary = LxEnemyBrain.PAL


## Seconds the sprite of `b` should show `anim_name` at (see the header). A Dusk-stunned foe holds its pose: while
## `lx_pose_hold` is set (LxDuskStun) the clock stands still; otherwise the last pose drawn is noted for it.
static func anim_time(b: LxEnemyBrain, anim_name: String) -> float:
	if b.has_meta(&"lx_pose_hold"):
		return float(b.get_meta(&"lx_pose_hold"))
	if b.anim_clock_raw:
		_note_pose(b, anim_name, b.anim_t)
		return b.anim_t
	var st: int = b.state if LxEnemyBrain._STATE_ANIMS.has(b.state) else -1
	# A tell chained straight into another tell never leaves TELL: its countdown jumping back up restarts it.
	var rearm: bool = b.state == LxEnemyBrain.State.TELL and b.state_timer > b._anim_timer_last + 0.05
	if anim_name != b._anim_name or st != b._anim_state or b.anim_t < b._anim_t0 or rearm:
		b._anim_name = anim_name
		b._anim_state = st
		b._anim_t0 = b.anim_t
	b._anim_timer_last = b.state_timer
	var local: float = maxf(0.0, b.anim_t - b._anim_t0)
	if b.state == LxEnemyBrain.State.TELL and b.last_tell_duration > 0.05 and b._sprite_sheet != null:
		var total: float = anim_len(b._sprite_sheet, anim_name)
		if total > b.last_tell_duration:
			local *= total / b.last_tell_duration
	_note_pose(b, anim_name, local)
	return local


## The pose last drawn (anim name and its time), for a Dusk stun to hold.
static func _note_pose(b: LxEnemyBrain, anim_name: String, t: float) -> void:
	b.set_meta(&"lx_pose_anim", anim_name)
	b.set_meta(&"lx_pose_t", t)


## Seconds one pass of an anim lasts (its first direction's frame times; the sheet's fallback anim if it lacks it).
static func anim_len(sheet: LxSpriteSheet, anim_name: String) -> float:
	if sheet == null or sheet.animations.is_empty():
		return 0.0
	var a: Dictionary = sheet.animations.get(sheet._resolve_anim_key(anim_name), {}) as Dictionary
	var dirs: Dictionary = a.get("dirs", {}) as Dictionary
	if dirs.is_empty():
		return 0.0
	var ms: Array = (dirs.values()[0] as Dictionary).get("ms", []) as Array
	var s: float = 0.0
	for i: int in range(ms.size()):
		s += LxSpriteSheet._frame_sec(ms, i)
	return s


## Whether `anim_name` is a one-shot (non-looping) anim in the sheet.
static func is_one_shot(sheet: LxSpriteSheet, anim_name: String) -> bool:
	if sheet == null or sheet.animations.is_empty():
		return false
	var a: Dictionary = sheet.animations.get(sheet._resolve_anim_key(anim_name), {}) as Dictionary
	return not bool(a.get("loop", true))


## Kinds that draw their own danger shape (lane, landing ring, swing arc) in their _draw_extra: the generic arc would
## only stack on it. Bosses draw theirs on the ground (luxel/bosses/kit/ground.gd).
const OWN_TELL: Array[String] = ["warden", "thornhog", "lectern_eagle", "firedog", "chandelet", "tick_clock", "owl", "lamp_butler", "curfew_keeper"]


## Under the sprite: the generic tell (a dotted arc where the blow lands) and strike, and the "open now" mark at the
## feet (LxTellFx: one grammar for every foe).
static func attack_marks(b: LxEnemyBrain, off_r: Vector2, r: float, fred: bool) -> void:
	if not b.is_boss:
		var oa: float = LxTellFx.open_alpha(b, fred)
		if oa > 0.0 and not b.has_meta(&"lx_pose_hold"):
			LxTellFx.open_mark(b, off_r + Vector2(0.0, roundf(r * 0.35)), r, oa)
	if OWN_TELL.has(b.kind) or (b.is_boss and _boss_has_decal(b)):
		return
	if b.state == LxEnemyBrain.State.TELL:
		var locked_aim: bool = b.state_timer <= 0.16 * b._assist_tell_scale()
		var col: Color = (PAL["gold"] as Color) if (b.is_counter_attack and not locked_aim) else (PAL["coral"] as Color)
		LxTellFx.zone_sector(b, off_r, r + 6.0, b.facing - 0.95, b.facing + 0.95, col, LxTellFx.tell_alpha(b), LxTellFx.tell_prog(b), locked_aim, r) # D4H bold wedge
	elif b.state == LxEnemyBrain.State.COMMIT:
		var a: float = clampf(b.state_timer / 0.18, 0.0, 1.0) if b.state_timer < 0.18 else 1.0
		LxTellFx.strike_sector(b, off_r, r + 8.0, b.facing - 1.1, b.facing + 1.1, a, r)


## Over the sprite: the alert "!" or the lure mark, and the 1 px health bar for a moment after a hit.
static func overhead(b: LxEnemyBrain, off: Vector2, _off_r: Vector2, r: float, _fred: bool) -> void:
	if b.alert_t > 0.0:
		var top: Vector2 = (off + Vector2(0.0, -r - 9.0)).round()
		b.draw_rect(Rect2(top + Vector2(-1.0, -5.0), Vector2(3.0, 5.0)), Color(PAL["void"] as Color, 0.6), true)
		b.draw_rect(Rect2(top + Vector2(0.0, -4.0), Vector2(1.0, 3.0)), PAL["gold"] as Color, true)
		b.draw_rect(Rect2(top + Vector2(0.0, 0.0), Vector2(1.0, 1.0)), PAL["gold"] as Color, true)
	elif b.state in [LxEnemyBrain.State.NOTICE, LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN] and b._is_visually_lured():
		var lt: Vector2 = (off + Vector2(0.0, -r - 8.0)).round()
		b.draw_rect(Rect2(lt + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), PAL["gold"] as Color)
		b.draw_rect(Rect2(lt + Vector2(0.0, -1.0), Vector2(1.0, 3.0)), PAL["gold"] as Color)
	LxTellFx.hp_bar(b, off + Vector2(0.0, -r - 6.0), r)


## A boss shows the generic arc only for a move with no ground decal of its own (the Chandelier's snuff).
static func _boss_has_decal(b: LxEnemyBrain) -> bool:
	var g: Variant = b.get("ground")
	if not (g is Object) or not is_instance_valid(g as Object):
		return false
	var d: Variant = (g as Object).get("_decals")
	return d is Array and not (d as Array).is_empty()
