class_name LxFusionPipHide
extends RefCounted
## Cleanly hides and restores Wick's real LxFireflyCompanion during the fusion cinematic
## and while Pip is fused inside the Super Lantern — using LxFireflyCompanion's existing
## State.ACT + act_driver contract without touching any pip_* or firefly_* file.

static var _drivers: Dictionary = {} # wick instance_id -> LxFusionPipHide

var _prev_state: int = 0
var _prev_visible: bool = true
var _pip: Node2D = null


static func hide_for(wick: LxWick) -> void:
	if wick == null or not is_instance_valid(wick):
		return
	var wid: int = wick.get_instance_id()
	var drv: LxFusionPipHide = _drivers.get(wid, null) as LxFusionPipHide
	if drv == null:
		drv = LxFusionPipHide.new()
		_drivers[wid] = drv
	drv._apply(wick)


static func restore_for(wick: LxWick) -> void:
	if wick == null or not is_instance_valid(wick):
		return
	var wid: int = wick.get_instance_id()
	var drv: LxFusionPipHide = _drivers.get(wid, null) as LxFusionPipHide
	if drv != null:
		drv._release()
		_drivers.erase(wid)


func _apply(wick: LxWick) -> void:
	var pip: Node2D = wick.firefly
	if pip == null or not is_instance_valid(pip):
		return
	if _pip != pip:
		_pip = pip
		_prev_state = int(pip.get("state"))
		_prev_visible = pip.visible
	pip.set("act_driver", self)
	pip.set("state", LxFireflyCompanion.State.ACT)
	drive_pip(pip, 0.0, wick)


func _release() -> void:
	if _pip != null and is_instance_valid(_pip):
		if _pip.get("act_driver") == self:
			_pip.set("act_driver", null)
			var next_st: int = LxFireflyCompanion.State.FOLLOW if LxFireflyState.is_joined() else _prev_state
			_pip.set("state", next_st)
			_pip.visible = _prev_visible or LxFireflyState.is_joined()
	_pip = null


## Called every sim tick by LxFireflyCompanion when state == State.ACT.
func drive_pip(pip: LxFireflyCompanion, _dt: float, wick: LxWick) -> void:
	if pip == null or not is_instance_valid(pip):
		return
	pip.visible = false
	if wick != null and is_instance_valid(wick):
		pip.pos = wick.global_position + Vector2(0.0, -6.0)
		pip.prev_pos = pip.pos
		pip.global_position = pip.pos.round()
	pip.vel = Vector2.ZERO
	pip.bubble_t = 0.0
	pip.bubble_text = ""
	pip.bubble_icon = ""
	pip._trail.clear()
	pip._rings.clear()
	pip._sparks.clear()
