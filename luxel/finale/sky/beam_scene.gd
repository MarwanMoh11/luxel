extends RefCounted
## BEAM2: the rest of the clash's scene, after the approved mock (work/finale3/beam2/mock/scene.py): the super lantern
## Wick holds up by its handle, the win's burst out of the Keeper's mouth, wind gusts blown out from the clash and
## dust at Wick's feet. Whole pixels only (beam_px.gd). t / ti: the mock's 12-per-second frame clock.

const Px := preload("res://luxel/finale/sky/beam_px.gd")


## Held over his head (lamp = the glass's centre): cap, cage, Pip's green glowing glass, base, and the handle's two
## sides running down into his raised hands. Drawn above his sprite, never over it.
static func lantern(ci: CanvasItem, lamp: Vector2i, ti: int, hot: float) -> void:
	var x: int = lamp.x
	var y: int = lamp.y
	Px.band(ci, x - 1, x + 1, y - 6, y - 6, Px.c("dusk"))
	Px.band(ci, x - 3, x + 3, y - 5, y - 5, Px.c("plum"))
	Px.band(ci, x - 3, x + 3, y - 4, y + 2, Px.c("dusk"))
	Px.band(ci, x - 2, x + 2, y - 4, y + 2, Px.c("lime"))
	Px.band(ci, x - 1, x + 1, y - 3, y + 1, Px.c("mint") if ti % 2 else Px.c("cream"))
	Px.band(ci, x, x, y - 2, y, Px.c("white") if hot > 0.0 else Px.c("cream"))
	Px.band(ci, x - 3, x + 3, y + 3, y + 3, Px.c("plum"))
	Px.band(ci, x - 2, x - 2, y + 4, y + 6, Px.c("stone"))
	Px.band(ci, x + 2, x + 2, y + 4, y + 6, Px.c("stone"))


## The win: tapered, flickering flame shards that break into flecks at the tips, round a ragged hot core.
static func burst(ci: CanvasItem, o: Vector2, t: float, ti: int, k: float) -> void:
	var r := Px.rng(ti / 2 + 31)
	var cream: Color = Px.c("cream")
	var mint: Color = Px.c("mint")
	var lime: Color = Px.c("lime")
	for i: int in 14:
		var ang: float = float(i) * TAU / 14.0 + r.randf_range(-0.12, 0.12) + t * 0.04
		var L: float = (14.0 + 9.0 * k) * r.randf_range(0.55, 1.15)
		var wdt: float = r.randf_range(1.6, 3.2)
		var steps: int = int(L)
		for j: int in steps:
			var f: float = float(j) / float(maxi(1, steps))
			var ww: float = wdt * pow(1.0 - f, 1.3)
			var x: float = o.x + cos(ang) * (6.0 + float(j)) + sin(float(j) * 0.6 + float(i)) * 0.8
			var y: float = o.y + sin(ang) * (6.0 + float(j)) * 0.85
			var col: Color = cream if f < 0.3 else (mint if f < 0.6 else lime)
			if ww < 0.6:
				if (j + ti) % 2 == 0:
					Px.dot(ci, roundi(x), roundi(y), lime)
			else:
				var hr: float = ww * 0.5
				Px.band(ci, roundi(x - hr), roundi(x + hr), roundi(y - hr), roundi(y + hr), col)
		for m: int in 2: # flecks torn off the tip
			var d: float = 8.0 + L + 3.0 + float(m) * 4.0
			Px.dot(ci, roundi(o.x + cos(ang) * (d + float(ti % 3))), roundi(o.y + sin(ang) * d * 0.85), mint if m == 0 else lime)
	var pts := PackedVector2Array()
	for i: int in 18:
		var a: float = float(i) * TAU / 18.0
		var rr: float = (7.0 + 2.0 * k) + 1.6 * sin(a * 4.0 + t * 1.2) + r.randf_range(-0.8, 0.8)
		pts.append(Vector2(roundf(o.x + cos(a) * rr), roundf(o.y + sin(a) * rr * 0.85)))
	Px.poly(ci, pts, mint)
	var inner := PackedVector2Array()
	for p: Vector2 in pts:
		inner.append((o + (p - o) * 0.62).round())
	Px.poly(ci, inner, cream)
	Px.ellipse(ci, roundi(o.x), roundi(o.y), 2, 2, Px.c("white"))


## Gusts blown out left and right from the clash: short curved trails that thin into dots.
static func wind(ci: CanvasItem, o: Vector2, t: float, ti: int, k: float) -> void:
	var r := Px.rng(ti / 2 + 99)
	for i: int in int(12.0 * k):
		var side: int = -1 if r.randi() % 2 == 0 else 1
		var dy: float = float(r.randi_range(-34, 34))
		var rr: float = 22.0 + fposmod(t * 8.0 + float(i) * 17.0, 70.0)
		var ln: int = r.randi_range(6, 12)
		var bend: float = r.randf_range(-0.25, 0.25)
		for j: int in ln:
			if float(j) > float(ln) * 0.5 and j % 2 == 1:
				continue # the tail breaks into dots
			var x: int = roundi(o.x + float(side) * (rr + float(j)))
			var y: int = roundi(o.y + dy + roundf(dy * (rr + float(j)) / 120.0 + bend * float(j * j) / float(ln)))
			var col: Color = Px.c("mauve") if float(j) > float(ln) * 0.6 else (Px.c("stone") if i % 3 else Px.c("lime"))
			Px.dot(ci, x, y, col)


## Dust kicked off where Wick is driven down.
static func dust(ci: CanvasItem, feet: Vector2, t: float, ti: int, k: float) -> void:
	var r := Px.rng(ti / 2 + 7)
	for i: int in int(10.0 * k):
		var side: int = -1 if i % 2 else 1
		var rr: int = 6 + int(fposmod(t * 3.0 + float(i) * 5.0, 18.0))
		var x: int = roundi(feet.x) + side * rr
		var y: int = roundi(feet.y) - r.randi_range(0, 3) - rr / 6
		Px.band(ci, x, x + side, y, y, Px.c("mauve") if i % 3 else Px.c("stone"))
