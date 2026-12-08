class_name LxOwlLureDraw
extends RefCounted
## D10 ENCOUNTERS round 2 (docs/fullgame/compete/work/D10_ENCOUNTERS.md): a dive the thrown lantern lured reads as the
## owl going for the LIGHT, not for Wick. Its lock shows a thin ice thread from its eyes to the lantern and a cream
## ring tightening round the lantern (no wine danger lane), and the dive keeps the thread to the light. The danger look
## comes back whenever Wick himself stands on that dive's path, so a lured dive that can still strike him is warned as
## danger (the FAIR rule). Drawing only: nothing here changes where or when the owl dives.

const PAL: Dictionary = LxEnemyBrain.PAL
const PATH_MARGIN: float = 8.0  ## px on top of its hit radius: Wick this close to the path sees the danger lane
static var _on: int = -1


## `-- owllure=0` draws every dive the old way (A/B).
static func enabled() -> bool:
	if _on < 0:
		_on = 0 if OS.get_cmdline_user_args().has("owllure=0") else 1
	return _on == 1


## True when Wick stands where the coming dive (to its target and on by its overshoot) can strike him.
static func wick_on_path(o: LxEnemyBrain, target: Vector2, overshoot: float, hit_r: float) -> bool:
	var wp: Vector2 = o._get_real_wick_pos()
	if not wp.is_finite() or not target.is_finite():
		return true
	var d: Vector2 = target - o.pos
	if d.length() < 1.0:
		return wp.distance_to(target) <= hit_r + PATH_MARGIN
	var end: Vector2 = target + d.normalized() * overshoot
	return Geometry2D.get_closest_point_to_segment(wp, o.pos, end).distance_to(wp) <= hit_r + PATH_MARGIN


## The lock on the lantern: an ice dotted thread from its eyes to the light, a cream ring closing on it as the tell runs.
static func tell(o: LxEnemyBrain, ci: CanvasItem, eye: Vector2, lt: Vector2, prog: float, locked: bool) -> void:
	_thread(o, ci, eye, lt, 0.85)
	var fred: bool = LxHudFx.flash_reduced()
	var r: float = roundf(lerpf(13.0, 6.0, clampf(prog, 0.0, 1.0)))
	var col: Color = (PAL["cream"] if locked else PAL["ice"]) as Color
	ci.draw_arc(lt, r, 0.0, TAU, 18, Color(col, 0.7 if fred else 0.95), 1.0)
	ci.draw_arc(lt, r + 1.0, 0.0, TAU, 18, Color(PAL["sky"] as Color, 0.5 if fred else 0.7), 1.0)
	for k: int in range(4):
		var a: float = float(k) * TAU / 4.0 + PI / 4.0
		var p0: Vector2 = (lt + Vector2(cos(a), sin(a)) * (r + 2.0)).round()
		var p1: Vector2 = (lt + Vector2(cos(a), sin(a)) * (r + 4.0)).round()
		ci.draw_line(p0, p1, col, 1.0)


## While it dives on the light: the thread stays from its body to the lantern it is striking.
static func dive(o: LxEnemyBrain, ci: CanvasItem, body: Vector2, lt: Vector2) -> void:
	_thread(o, ci, body, lt, 0.6)
	ci.draw_arc(lt, 6.0, 0.0, TAU, 14, Color(PAL["cream"] as Color, 0.8), 1.0)


static func _thread(o: LxEnemyBrain, ci: CanvasItem, a: Vector2, b: Vector2, alpha: float) -> void:
	var span: Vector2 = b - a
	var ln: float = span.length()
	if ln < 8.0 or not a.is_finite() or not b.is_finite():
		return
	var dir: Vector2 = span / ln
	var s: float = 4.0 + fmod(o.anim_t * 22.0, 6.0)
	while s < ln - 5.0:
		ci.draw_rect(Rect2((a + dir * s).round() - Vector2.ONE, Vector2(2.0, 2.0)), Color(PAL["ice"] as Color, alpha))
		s += 6.0


## Called by LxLightTieOverlay above the night (`ci` translated to the owl's feet): the lure look while it locks on or
## dives at the thrown lantern, and only while Wick is off that dive's path (else the brain draws the danger lane).
static func draw(o: LxEnemyBrain, ci: CanvasItem) -> void:
	var ow: LxOwlBrain = o as LxOwlBrain
	if ow == null or not enabled() or not ow.lock_lured:
		return
	var lt: Vector2 = (ow.lock_target - ow.global_position.round()).round()
	var vis: Vector2 = ow._visual_offset().round()
	if ow.state == LxEnemyBrain.State.TELL:
		if wick_on_path(ow, ow.lock_target, LxOwlBrain.DIVE_OVERSHOOT, LxOwlBrain.DIVE_HIT_R):
			return
		var locked: bool = ow.state_timer <= LxOwlBrain.LOCK_AIM_CUTOFF * ow._assist_tell_scale()
		tell(ow, ci, vis + LxOwlMotion.gaze_offset(ow), lt, LxTellFx.tell_prog(ow), locked)
	elif ow.state == LxEnemyBrain.State.COMMIT and not ow.dive_snuffed:
		dive(ow, ci, vis, lt)
