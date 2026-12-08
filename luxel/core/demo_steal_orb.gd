## The stolen lantern above the night (the real one is hidden) while the Curfew Keeper inhales it: Wick's lantern drawn
## 2x (bail, cage, gold glass, flame) shrinking as it is pulled into the dark of his bell, a warm glow, a short trail,
## and its light streaming ahead of it into his mouth. V20B KEEPFIX: no claw, no grip (Marwan: "he sucks it into his
## face that is darkness; he shouldn't have a pickup animation after"). An owner without orb_pull/orb_mouth (an older
## capture) gets the plain 2x lantern.
extends Node2D
var owner_steal: Object = null
var _trail: PackedVector2Array = PackedVector2Array()

func _process(_dt: float) -> void:
	if owner_steal == null:
		return
	if bool(owner_steal.call("orb_visible")):
		_trail.append(owner_steal.call("orb_point") as Vector2)
		if _trail.size() > 6:
			_trail.remove_at(0)
	else:
		_trail.clear()
	queue_redraw()

func _draw() -> void:
	if owner_steal != null and owner_steal.has_method("gulp_glow"): # KEEPFIX2: the swallowed light seen through his coat
		var gk: float = float(owner_steal.call("gulp_glow"))
		if gk > 0.01:
			var gp: Vector2 = (owner_steal.call("orb_point") as Vector2).round()
			draw_circle(gp, 6.0, Color(LxPalette.color("coral"), 0.22 * gk))
			draw_circle(gp, 4.0, Color(LxPalette.color("apricot"), 0.42 * gk))
			draw_rect(Rect2(gp - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), Color(LxPalette.color("gold"), 0.8 * gk))
			draw_rect(Rect2(gp, Vector2.ONE), Color(LxPalette.color("cream"), gk))
	if owner_steal == null or not bool(owner_steal.call("orb_visible")):
		return
	var gold: Color = LxPalette.color("gold")
	var pull: float = float(owner_steal.call("orb_pull")) if owner_steal.has_method("orb_pull") else 0.0
	var p: Vector2 = (owner_steal.call("orb_point") as Vector2).round()
	for i: int in range(_trail.size() - 1):
		var tp: Vector2 = _trail[i].round()
		draw_rect(Rect2(tp - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(gold, 0.25 + 0.1 * float(i)))
	if owner_steal.has_method("orb_mouth"): # its light runs ahead of it into his mouth: dots flowing down the gap
		var m: Vector2 = owner_steal.call("orb_mouth") as Vector2
		var d: Vector2 = m - p
		var n: int = 5
		var clk: float = float(Time.get_ticks_msec()) * 0.001
		for i: int in range(n):
			var f: float = fmod(clk * (1.6 + 2.4 * pull) + float(i) / float(n), 1.0)
			var q: Vector2 = (p + d * f).round()
			var key: String = "gold" if f < 0.45 else ("apricot" if f < 0.75 else "rose")
			draw_rect(Rect2(q, Vector2(1.0, 1.0)), Color(LxPalette.color(key), 0.9 * (1.0 - f * 0.6)))
	var sc: float = roundf(lerpf(2.0, 1.0, clampf(pull * 1.4, 0.0, 1.0))) # shrinks into the dark as it nears the mouth
	draw_circle(p, lerpf(11.0, 5.0, pull), Color(gold, 0.18))
	draw_circle(p, lerpf(7.0, 3.0, pull), Color(gold, 0.22))
	var clk2: float = float(Time.get_ticks_msec()) * 0.001
	draw_set_transform(p, 0.0, Vector2(sc, sc))
	LxBeaconBellArt.draw_lantern(self, Vector2.ZERO, clk2, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
