class_name LxRosterAnim
extends RefCounted
## Sprite timing for the shared roster foes (thornhog, lectern_eagle, firedog, lamp_butler), on top of the base sprite
## clock (LxBrainDraw.anim_time, which restarts each anim on a state change and plays a one-shot in real time). A brain
## wraps its draw: `_ra.begin(self, ...)`, `super._draw()`, `_ra.end(self)`. While drawing:
## - TELL and COMMIT one-shots are stretched over the real state length (so the anticipation plays through);
##   `commit_loop` instead loops the commit (the thornhog's spin) on the time spent in the state;
## - `custom` names an extra anim in the sheet (peck, sleep, idle) drawn in place of "routine" at `custom_t`.
## Only the draw sees the swapped clock and sheet: both are restored straight after. Whenever it swaps the clock it sets
## the brain's `anim_clock_raw`, so the base sprite clock (LxBrainDraw.anim_time) uses it as given; in every other state
## (recover, stagger, plain routine) the base clock restarts each anim on a state change as for every other foe.

var _state: int = -1
var _t0: float = 0.0
var _keep_t: float = 0.0
var _keep_sheet: LxSpriteSheet = null
var _aliases: Dictionary = {}


func begin(b: LxEnemyBrain, state_len: float, custom: String = "", custom_t: float = -1.0, commit_loop: bool = false) -> void:
	_keep_t = b.anim_t
	_keep_sheet = b._sprite_sheet
	b.anim_clock_raw = false
	if b.state != _state:
		_state = b.state
		_t0 = b.anim_t
	var sheet: LxSpriteSheet = b._sprite_sheet
	if sheet == null:
		return
	var in_state: float = maxf(0.0, b.anim_t - _t0)
	if custom != "" and sheet.animations.has(custom) and b.state not in [LxEnemyBrain.State.TELL, LxEnemyBrain.State.COMMIT, LxEnemyBrain.State.RECOVER, LxEnemyBrain.State.STAGGER]:
		b._sprite_sheet = _alias(sheet, custom)
		b.anim_t = custom_t if custom_t >= 0.0 else b.anim_t
		b.anim_clock_raw = true
		return
	var name: String = "tell" if b.state == LxEnemyBrain.State.TELL else ("commit" if b.state == LxEnemyBrain.State.COMMIT else "")
	if name == "" or not sheet.animations.has(name):
		return
	var total: float = anim_len(sheet, name)
	if total <= 0.0:
		return
	if name == "commit" and commit_loop:
		b.anim_t = fmod(in_state, total)
		b.anim_clock_raw = true
	elif state_len > 0.01:
		b.anim_t = clampf(in_state / state_len, 0.0, 1.0) * total * 0.999
		b.anim_clock_raw = true


func end(b: LxEnemyBrain) -> void:
	b.anim_t = _keep_t
	b._sprite_sheet = _keep_sheet
	b.anim_clock_raw = false


## Seconds one pass of an anim lasts (its first direction's frame times).
static func anim_len(sheet: LxSpriteSheet, name: String) -> float:
	return LxBrainDraw.anim_len(sheet, name)


## A view of `sheet` whose "routine" is `custom` (cached per sheet and anim; texture and frames shared).
func _alias(sheet: LxSpriteSheet, custom: String) -> LxSpriteSheet:
	var key: String = "%d:%s" % [sheet.get_instance_id(), custom]
	if _aliases.has(key):
		return _aliases[key] as LxSpriteSheet
	var al := LxSpriteSheet.new()
	al.tex = sheet.tex
	al.props = sheet.props
	al.default_anchor = sheet.default_anchor
	al.animations = sheet.animations.duplicate()
	al.animations["routine"] = sheet.animations[custom]
	_aliases[key] = al
	return al
