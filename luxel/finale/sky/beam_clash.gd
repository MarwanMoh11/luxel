extends RefCounted
## The clash is a single layer over the Keeper. The body cels are cut at the moving
## collision, never stretched. Every source, crop and destination is in game pixels.
## Cel source: docs/fullgame/opengame/work/finale3/beam/paint.py

const JETS := preload("res://luxel/finale/sky/art/beam_jets.png")
const IMPACT := preload("res://luxel/finale/sky/art/beam_impact.png")
const WINGS := preload("res://luxel/finale/sky/art/beam_wings.png")
const LIGHT := preload("res://luxel/finale/sky/art/beam_light.png")
const LAMP := Vector2(0, -34)
const CAP := Vector2(0, -4)
const CEL_COUNT := 24
const ICE := Color("80deff")
const HONEY := Color("ffbd57")
const PIP := Color("dcff7c")


## Progress is measured from Wick's feet by the simulation. Project it onto the
## actual firing distance, including when losing, so the dark can only hit the cap.
static func contact(mouth: Vector2, cap: Vector2, progress: float) -> Vector2:
	return cap.lerp(mouth, clampf(progress, 0.0, 1.0)).round()


static func draw(ci: CanvasItem, f: LxSkyFinale, reduced: bool) -> void:
	var c := f.clash
	var w: LxWick = f.wick()
	var lamp: Vector2 = ((w.global_position if w != null else c.wick_at) + LAMP).round()
	var cap: Vector2 = lamp + CAP
	var t: float = c.t
	var tell: float = clampf(c.surge_tell / c.SURGE_TELL, 0.0, 1.0)
	# Same bob as the mouth frame in sky_clash._draw_maw.
	var mouth: Vector2 = c.maw + Vector2(0, roundf(sin(t * 3.2) - 2.0 * tell))
	var knot: Vector2 = contact(mouth, cap, c.p)
	var lit: bool = c.held_prev
	var power: float = (f.kit._draw_node as LxSuperDraw).beam_power
	var frame: int = int(t * (11.0 if reduced else 22.0)) % CEL_COUNT
	var slam: float = 1.0 - smoothstep(0.0, 0.34, c.surge_t) if t > 1.0 else 0.0
	var press: float = c.lime
	var breach: float = smoothstep(0.84, 1.0, c.p)
	var shock: float = maxf(slam, maxf(press, breach))
	var tone := ICE.lerp(HONEY, c.p if lit else 0.0)
	# Pressure travels left and right, leaving both combatants visible.
	_light(ci, mouth, ICE, 0.17 + tell * 0.20, cap.y)
	_light(ci, cap, PIP, 0.09 + power * 0.08, cap.y)
	_light(ci, knot, tone, 0.23 if reduced else 0.25 + 0.25 * shock, cap.y)
	if power > 0.0:
		_wings(ci, knot, frame, t, power * (1.0 - 0.44 * tell), slam, breach, reduced)
	_splinters(ci, knot, t, lit, reduced)
	if not reduced and shock > 0.02:
		_shear(ci, knot, frame, shock, slam > 0.0)

	# The mouth opens on the last thrust. Keep the light travelling into the
	# throat even when the remaining counter-jet is shorter than its own flare.
	var cold: int = clampi(roundi(knot.y - mouth.y), 0, 64)
	var warm: int = clampi(roundi(cap.y - knot.y), 0, 64)
	if tell > 0.0:
		_intake(ci, mouth, frame, tell, reduced)
	if cold > 0:
		_jet(ci, mouth, frame, cold, 0, minf(1.0, cold * 0.16))
	_jet(ci, cap, (frame + 7) % CEL_COUNT, warm, 1 if lit else 2, 1.0)
	_strike(ci, knot, frame, lit, warm)
	_lamp(ci, lamp, t, lit)


## Once won, the win world draws the Keeper below the kit. Keep the same
## updraft running, using the pausable win clock right up to the explosion.
static func draw_flood(ci: CanvasItem, win: LxSkyWin, reduced: bool) -> void:
	var w: LxWick = win.f.wick()
	if w == null or win.t >= win.T_BOOM:
		return
	var lamp: Vector2 = (w.global_position + LAMP).round()
	var cap: Vector2 = lamp + CAP
	var time: float = win.f.clash.t + win.t
	var i: int = int(time * (11.0 if reduced else 22.0)) % CEL_COUNT
	var fade: float = 1.0 - smoothstep(0.0, 0.28, win.t)
	var length: int = clampi(roundi(cap.y - win.mouth.y), 0, 64)
	_light(ci, win.mouth, HONEY, 0.34 if reduced else 0.50, cap.y)
	_light(ci, cap, PIP, 0.17, cap.y)
	if fade > 0.0:
		_wings(ci, win.mouth, i, time, fade, 0.0, 1.0, reduced)
		if not reduced:
			_shear(ci, win.mouth, i, fade, false)
	_jet(ci, cap, (i + 7) % CEL_COUNT, length, 1, 1.0)
	_strike(ci, win.mouth, i, true, length)
	_lamp(ci, lamp, time, true)


static func _lamp(ci: CanvasItem, lamp: Vector2, t: float, lit: bool) -> void:
	# Show the lantern itself, including the brass sides and both of Pip's wings.
	LxFusionArt.draw_frame(ci, "super_lantern_hand.png", int(t * 8.0) % 4, 20, 16, lamp, false)
	ci.draw_rect(Rect2(lamp + CAP + Vector2(-2, 0), Vector2(4, 2)), Color.WHITE if lit else PIP)


static func _light(ci: CanvasItem, center: Vector2, tint: Color, intensity: float, cap_y: float) -> void:
	# Fade over the lamp itself. No wash on Wick's face or plum wings.
	var corner := center - Vector2(72, 72)
	var h: float = cap_y - corner.y
	var area := Rect2(0, 0, 144, h)
	ci.draw_texture_rect_region(LIGHT, Rect2(corner, area.size), area, Color(tint, intensity))
	for i: int in 5:
		var src := Rect2(0, h + i * 2, 144, 2)
		ci.draw_texture_rect_region(LIGHT, Rect2(corner + src.position, src.size), src,
			Color(tint, intensity * (5 - i) / 6.0))


static func _intake(ci: CanvasItem, mouth: Vector2, frame: int, tell: float, reduced: bool) -> void:
	# Deflect the spray back into his mouth during the warning already given
	# by the jaws. When he lets go, the impact travels the other way.
	var cell := Vector2(frame % 8 * 128 + 64, floori(frame / 8.0) * 168 + 48)
	var dst := Rect2(mouth - Vector2(32, 19), Vector2(64, 40))
	var strength := smoothstep(0.0, 0.72, tell)
	ci.draw_texture_rect_region(IMPACT, dst, Rect2(cell, dst.size), Color(Color.WHITE, strength))
	for j: int in (6 if reduced else 14):
		var u := fposmod(tell * 1.85 + j * 0.618, 1.0)
		var side: int = -1 if j % 2 else 1
		var d := Vector2(side, sin(j * 1.9) * 0.56)
		var p := mouth + (d * (21.0 + 37.0 * (1.0 - u))).round()
		var col := Color(ICE, strength * sin(u * PI))
		ci.draw_rect(Rect2(p, Vector2(3, 1)), col)
		ci.draw_rect(Rect2(p + (d * 3).round(), Vector2(2, 1)), col)


static func _jet(ci: CanvasItem, origin: Vector2, frame: int, length: int, row: int, opacity: float) -> void:
	var cel := Vector2((frame % 8) * 48, floori(frame / 8.0) * 216 + row * 72)
	var y: int = -8 if row == 0 else -length
	var size := Vector2(48, length + 8)
	var src := Rect2(cel + Vector2(0, 0 if row == 0 else 64 - length), size)
	ci.draw_texture_rect_region(JETS, Rect2(origin + Vector2(-24, y), size), src, Color(Color.WHITE, opacity))


static func _strike(ci: CanvasItem, at: Vector2, frame: int, lit: bool, warm: int) -> void:
	var cell := Vector2(frame % 8 * 128, floori(frame / 8.0) * 168)
	var size := Vector2(80, 48) if lit else Vector2(64, 40)
	if not lit:
		cell.y += 48
	var dst: Vector2 = at - size * 0.5
	# At the end of a losing run the pressure flattens against the cap.
	size.y = minf(size.y, size.y * 0.5 + warm + 4)
	ci.draw_texture_rect_region(IMPACT, Rect2(dst, size), Rect2(cell, size))


static func _wings(ci: CanvasItem, at: Vector2, frame: int, t: float, power: float, slam: float,
		breach: float, reduced: bool) -> void:
	# A pair of broken waves. The points lag the center as the two forces trade ground.
	var strength: float = 0.84 + 0.10 * sin(t * 5.3) if not reduced else 0.72
	strength *= power * (1.0 - 0.52 * slam) * (1.0 - 0.67 * breach)
	for side: int in [-1, 1]:
		var i: int = (frame + (5 if side < 0 else 0)) % CEL_COUNT
		var cell := Vector2(i % 8 * 112, floori(i / 8.0) * 96)
		var dst := Rect2(at + Vector2(-112 if side < 0 else 0, -60), Vector2(side * 112, 96))
		ci.draw_texture_rect_region(WINGS, dst, Rect2(cell, Vector2(112, 96)), Color(Color.WHITE, strength))


static func _shear(ci: CanvasItem, at: Vector2, frame: int, power: float, cold: bool) -> void:
	for side: int in [-1, 1]:
		var i: int = (frame + (3 if side > 0 else 0)) % CEL_COUNT
		var cell := Vector2(i % 8 * 128, floori(i / 8.0) * 168 + (88 if cold else 128))
		var dx: float = side * roundf(6.0 + 58.0 * (1.0 - power))
		var dst := Rect2(at + Vector2(dx - (128 if side < 0 else 0), -20), Vector2(side * 128, 40))
		ci.draw_texture_rect_region(IMPACT, dst, Rect2(cell, Vector2(128, 40)), Color(Color.WHITE, power))


static func _splinters(ci: CanvasItem, at: Vector2, t: float, lit: bool, reduced: bool) -> void:
	# Pairs peel away into the negative space above and below each wing.
	for i: int in (12 if reduced or not lit else 34):
		var u: float = fposmod(t * (0.92 + 0.21 * (i % 4)) + i * 0.618, 1.0)
		var side: int = -1 if i % 2 == 0 else 1
		var far: float = (116.0 if lit else 47.0) + 19.0 * sin(i * 7.0)
		var cold: bool = i % 4 < 2
		var rise: float = (51.0 if cold else 32.0) + 13.0 * cos(i * 9.1)
		var x: float = side * (10.0 + far * u)
		var y: float = (rise * u + (7.0 if cold else -5.0) * sin(u * PI)) * (-1.0 if cold else 1.0)
		var p: Vector2 = at + Vector2(x, y).round()
		var col: Color = ICE if cold else (HONEY if i % 3 else PIP)
		col.a = minf(1.0, (1.0 - u) * 3.5)
		ci.draw_rect(Rect2(p, Vector2(2, 1)), col)
		if i % 3 != 1 and u < 0.74:
			ci.draw_rect(Rect2(p + Vector2(side * 2, -1 if cold else 1), Vector2(2, 1)), col)

