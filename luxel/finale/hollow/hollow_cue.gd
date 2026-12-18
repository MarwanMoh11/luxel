extends Node2D
## Pip mimes the chain (FINALE2): a lash (LMB) when Wick first wakes, the thrown end that wraps and yanks (RMB) when
## the Husk's bell-shield appears.
## The other two puzzles are left to the player. If stuck, a short trail points
## from Pip to the next thing to strike. Never draw a target over a living foe.

var elapsed := 0.0
var action := ""
var toward := Vector2.INF
var shown := 0.0


func reset() -> void:
	elapsed = 0.0
	action = ""
	visible = false


func step(dt: float, n: int, wick: LxWick) -> void:
	visible = false
	if n < 1 or n > 4 or wick.dead or LxCinematic.on() or not LxPipHints.enabled() or not is_instance_valid(wick.firefly):
		return
	if LxFinale.flag("fin_hollow_r%d" % n):
		return
	# A player can linger at the threshold before meeting the shield.
	if n == 3 and wick.global_position.x < 230.0:
		return
	elapsed += dt
	var pip := wick.firefly as LxFireflyCompanion
	if pip == null or not pip.visible or pip.bubble_t > 0.0:
		return
	var world := Lx.world as LxRegionLoader
	var goal := Vector2.INF
	var delay := 38.0
	action = "lx_fire"
	match n:
		1:
			var jar := world.find_interactable("jar_hr1_low") as LxHollowJar
			if jar != null and not jar.is_broken() and wick.global_position.x < jar.pos.x + 12:
				goal = jar.pos
				delay = 0.55
			else:
				goal = Vector2(240, 120)
				delay = 5.0
		2:
			goal = Vector2(200, 74)
		3:
			action = "lx_throw"
			delay = 0.4
		4:
			var bell := world.find_interactable("bell_hr4")
			goal = bell.pos if bell != null else Vector2(282, 92)
	if elapsed < delay:
		return
	shown = fmod(elapsed - delay, 8.0)
	if shown > 3.0 or (n == 3 and elapsed > 12.0):
		return
	if goal.is_finite() and not Lx.camera.is_on_screen(goal, -5.0):
		return
	global_position = pip.pos.round()
	toward = (goal - global_position).round()
	visible = true
	queue_redraw()


func _draw() -> void:
	if action.is_empty():
		return
	var u := fmod(shown, 1.35)
	var heavy := action == "lx_throw"
	var a := smoothstep(0.0, 0.18, shown) * (1.0 - smoothstep(2.65, 3.0, shown))
	var aim := -1 if toward.is_finite() and toward.x < 0.0 else 1
	var pos := Vector2(0, -17 if global_position.y > 48 else 18)
	var glyph := Lx.input.get_glyph(action)
	var rim := Color(LxPalette.color("lime"), a)
	var dark := Color(LxPalette.color("void"), a)
	var light := Color(LxPalette.color("cream"), a)
	var press := u > 0.42 and u < 0.70
	if glyph in ["LMB", "RMB"]:
		var top := pos + Vector2(-12, -6)
		draw_rect(Rect2(top + Vector2(-1, 1), Vector2(11, 11)), dark)
		draw_rect(Rect2(top, Vector2(9, 13)), dark)
		draw_rect(Rect2(top + Vector2(0, 1), Vector2(9, 10)), rim)
		draw_rect(Rect2(top + Vector2(1, 0), Vector2(7, 12)), rim)
		draw_rect(Rect2(top + Vector2(1, 1), Vector2(7, 9)), dark)
		draw_rect(Rect2(top + Vector2(1 if glyph == "LMB" else 5, 1), Vector2(3, 4)), light if press else rim)
		draw_rect(Rect2(top + Vector2(1, 5), Vector2(7, 1)), rim)
	else:
		LxCueFx.keycap(self, pos + Vector2(-10, 0), LxStrings.sanitize(glyph, 5), press, a)
	# The broken chain beside the button: LMB lashes it round in an arc; RMB throws the end out, it coils, it yanks back.
	var base := pos + Vector2(4, -1)
	var n := 5
	for j: int in n:
		var k := float(j + 1) / float(n)
		var off := Vector2.ZERO
		if heavy:
			var reach := smoothstep(0.05, 0.42, u) * (1.0 - smoothstep(0.55, 0.85, u))
			off = Vector2(k * (5.0 + 13.0 * reach), -1.0 + sin(k * PI) * 2.0)
			if reach > 0.8 and j == n - 1: # the end coils round what it caught
				draw_rect(Rect2((base + off + Vector2(1, -2)).round(), Vector2(3, 5)), rim)
		else:
			var ang := lerpf(-2.4, 0.2, smoothstep(0.30, 0.55, u)) * (1.0 - smoothstep(0.7, 1.0, u)) + 0.2
			off = Vector2.from_angle(ang) * (k * 13.0)
		var q := (base + off).round()
		draw_rect(Rect2(q - Vector2.ONE, Vector2(4, 3)), dark)
		draw_rect(Rect2(q, Vector2(2, 1 if j % 2 == 0 else 2)), Color(LxPalette.color("apricot" if j % 2 == 0 else "gold"), a))
	draw_rect(Rect2((base - Vector2(2, 2)).round(), Vector2(4, 4)), Color(LxPalette.color("apricot"), a)) # his fist on it
	if press:
		draw_rect(Rect2((base + Vector2(16, -1)).round(), Vector2(3, 2)), rim)
	if toward.is_finite() and toward.length() > 22:
		for j: int in 3:
			var k := fposmod(u / 1.35 + j * 0.14, 1.0)
			var off := toward * k + Vector2(aim * 4, -8.0 * sin(PI * k))
			draw_rect(Rect2(off.round(), Vector2(2, 2)), Color(rim, a * sin(k * PI)))
