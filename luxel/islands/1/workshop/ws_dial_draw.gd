extends RefCounted
## Drawing for the Valet's clock face (ws_dial.gd), in the dial's local frame (C at the origin), on the floor layer.
## Contract: docs/fullgame/compete/work/D4J_VALET.md (ART_CONTRACT C). The turning rings are drawn here every frame
## (the gear floor, hour studs, wells); the fixed hub and bezel are the ground PNG's once VALET-ART repaints it
## (`fixed_painted: true` in the room JSON turns the placeholder hub and bezel off). Floor colours only: never the
## wine, rose or gold of tells, except the well's own tell (a bold wine fill through LxTellFx, like every warning).
## Gear floor (2026-12-05, Marwan: "add the clock gear texture to it"): each ring is a pre-rendered frame strip
## (tools/epic/themes/valet_dial_gears.py): the spoked wheel (inner) and the toothed hour ring (outer) are drawn at the
## frame nearest their angle (1 px of travel at the rim a frame, so the turn stays crisp at 1x, never a rotated
## sprite), and four planet pinions in the seam orbit at the rings' mean angle and spin by their difference (still
## when the rings turn together, whirling when they counter-turn). Six textured quads a frame.

const PAL: Dictionary = LxPalette.PAL
const SHEET: String = "res://luxel/art/props/manor_workshop.json"
const GEARS: String = "res://luxel/art/islands/1/manor_r5_dial_gears.png"
const GEARS_META: String = "res://luxel/art/islands/1/manor_r5_dial_gears.json"

static var _gtex: Texture2D = null
static var _gmeta: Dictionary = {}
static var _gtried: bool = false
static var _gstamp: int = 0 # LxLookSwap.stamp when _gtex was loaded


static func draw(d: LxWsDial) -> void:
	var fred: bool = LxHudFx.flash_reduced()
	var fixed_drawn: bool = not bool(d.props.get("fixed_painted", false))
	if fixed_drawn:
		d.draw_arc(Vector2.ZERO, d.OUTER_R + 3.0, 0.0, TAU, 72, PAL["dusk"] as Color, 6.0, false)
		d.draw_arc(Vector2.ZERO, d.OUTER_R + 6.0, 0.0, TAU, 72, PAL["mauve"] as Color, 1.0, false)
		d.draw_rect(Rect2(Vector2(-1.0, -d.OUTER_R - 6.0), Vector2(3.0, 5.0)), PAL["stone"] as Color) # XII on the bezel
	if _gears():
		_gear_ring(d, "outer", d.ang_out)
		_gear_ring(d, "inner", d.ang_in)
	else: # the plain plates (before the gear art, or if it is missing)
		_ring(d, d.HUB_R, d.INNER_R, d.ang_in, PAL["night"] as Color, PAL["dusk"] as Color)
		_ring(d, d.INNER_R, d.OUTER_R, d.ang_out, PAL["night"] as Color, PAL["plum"] as Color)
		for r: float in [d.HUB_R, d.INNER_R, d.OUTER_R]:
			d.draw_arc(Vector2.ZERO, r, 0.0, TAU, 72, PAL["stone"] as Color, 1.0, false)
		_ring_marks(d, d.HUB_R, d.INNER_R, d.ang_in)
		_ring_marks(d, d.INNER_R, d.OUTER_R, d.ang_out)
	if fixed_drawn:
		d.draw_circle(Vector2.ZERO, d.HUB_R - 1.0, PAL["dusk"] as Color)
		d.draw_arc(Vector2.ZERO, d.HUB_R - 4.0, 0.0, TAU, 40, PAL["plum"] as Color, 1.0, false)
		d.draw_rect(Rect2(Vector2(-2.0, -2.0), Vector2(5.0, 5.0)), PAL["stone"] as Color)
	for i: int in range(d.wells.size()): # shut hatches first: the hour studs sit on them
		if int(d.wells[i]["st"]) == LxWsDial.Well.CLOSED:
			_well_shut(d, i)
	_studs(d, fred)
	for i: int in range(d.wells.size()):
		if int(d.wells[i]["st"]) != LxWsDial.Well.CLOSED:
			_well(d, i, fred)
	if _gears():
		_pinions(d) # after the wells: a pinion passing an open well's lip stays whole
	_hand(d)
	_hatches(d)


static func _gears() -> bool:
	if _gtried and _gtex != null and LxLookSwap.stale(_gstamp): # the LOOK changed mid-room (round 2 UI.md item 9)
		_gstamp = LxLookSwap.stamp
		_gtex = LxHdArt.wrap(GEARS, load(GEARS) as Texture2D)
	if not _gtried:
		_gstamp = LxLookSwap.stamp
		_gtried = true
		if ResourceLoader.exists(GEARS) and FileAccess.file_exists(GEARS_META):
			_gtex = LxHdArt.wrap(GEARS, load(GEARS) as Texture2D) # the wide look's twin (hd_art.gd)
			var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(GEARS_META))
			if j is Dictionary:
				_gmeta = j as Dictionary
	return _gtex != null and _gmeta.has("outer") and _gmeta.has("inner") and _gmeta.has("pinion")


## One turning ring: the strip's frame nearest its angle (the strip covers one 30 deg repeat), centred on C.
static func _gear_ring(d: LxWsDial, key: String, ang: float) -> void:
	var m: Dictionary = _gmeta[key]
	var n: int = int(m["frames"])
	var sz: float = float(m["size"])
	var cols: int = int(m["cols"])
	var per: float = deg_to_rad(float(_gmeta["period_deg"]))
	var i: int = int(roundf(fposmod(ang, per) / per * float(n))) % n
	var src := Rect2(float(m["x"]) + float(i % cols) * sz, float(m["y"]) + float(floori(float(i) / float(cols))) * sz, sz, sz)
	d.draw_texture_rect_region(_gtex, Rect2(Vector2(-sz, -sz) * 0.5, Vector2(sz, sz)), src)


## The planet pinions in the seam between the rings: the carrier turns at the rings' mean angle, each pinion spins by
## their difference (pitch matched, so a ring's angle wrapping never jumps a tooth).
static func _pinions(d: LxWsDial) -> void:
	var m: Dictionary = _gmeta["pinion"]
	var n: int = int(m["frames"])
	var sz: float = float(m["size"])
	var cnt: int = int(m["count"])
	var r: float = float(m["r"])
	var carrier: float = (d.ang_in + d.ang_out) * 0.5
	var spin: float = carrier - (d.ang_in - d.ang_out) * 0.5 * r / float(m["pitch_r"])
	var per: float = TAU / float(m["teeth"])
	var i: int = int(roundf(fposmod(spin, per) / per * float(n))) % n
	var src := Rect2(float(m["x"]) + float(i) * sz, float(m["y"]), sz, sz)
	for k: int in range(cnt):
		var p: Vector2 = (Vector2.from_angle(carrier + PI * 0.25 + float(k) * TAU / float(cnt)) * r).round()
		d.draw_texture_rect_region(_gtex, Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), src)


## A shut well: a hatch let into its hour plate (dusk leaves, a void cut round them and between them, hinge pins), so
## the four wells read as hatches on the gear floor before they ever open.
static func _well_shut(d: LxWsDial, i: int) -> void:
	var a: float = float(d.wells[i]["a"]) + d.ang_out
	var half: float = d.WELL_HALF / d.WELL_MID
	var pts := _sector(a - half, a + half, d.WELL_R0, d.WELL_R1)
	if _gears(): # dusk leaves with night slats (a tread plate, unlike the plain night hour plates round it)
		var fill := pts.duplicate()
		fill.resize(fill.size() - 1)
		d.draw_colored_polygon(fill, PAL["dusk"] as Color)
		var sh: float = half - 1.5 / d.WELL_MID
		for k: int in range(6):
			d.draw_arc(Vector2.ZERO, d.WELL_R0 + 5.0 + 4.0 * float(k), a - sh, a + sh, 5, PAL["night"] as Color, 1.0, false)
	if _gears(): # a lit brass frame just inside the cut
		d.draw_polyline(_sector(a - half + 1.2 / d.WELL_MID, a + half - 1.2 / d.WELL_MID, d.WELL_R0 + 1.0, d.WELL_R1 - 1.0), PAL["plum"] as Color, 1.0, false)
	d.draw_polyline(pts, (PAL["void"] if _gears() else PAL["dusk"]) as Color, 1.0, false)
	var u := Vector2.from_angle(a)
	d.draw_line((u * d.WELL_R0).round(), (u * d.WELL_R1).round(), (PAL["void"] if _gears() else PAL["plum"]) as Color, 1.0)
	if _gears():
		for q: float in [-1.0, 1.0]:
			var hp: Vector2 = (Vector2.from_angle(a + q * half * 0.62) * (d.WELL_R0 + 3.0)).round()
			d.draw_rect(Rect2(hp - Vector2.ONE, Vector2(2.0, 2.0)), PAL["mauve"] as Color)


## A turning ring: dark plates with a seam every 15 degrees (they show the turn at 1x).
static func _ring(d: LxWsDial, r0: float, r1: float, ang: float, fill: Color, seam: Color) -> void:
	var mid: float = (r0 + r1) * 0.5
	d.draw_arc(Vector2.ZERO, mid, 0.0, TAU, 96, fill, r1 - r0 - 1.0, false)
	for k: int in range(24):
		var a: float = ang + float(k) * d.SEAM
		var u := Vector2.from_angle(a)
		d.draw_line((u * (r0 + 2.0)).round(), (u * (r1 - 2.0)).round(), seam, 1.0)


static func _ring_marks(d: LxWsDial, r0: float, r1: float, ang: float) -> void:
	for k: int in range(8):
		var u := Vector2.from_angle(ang + float(k) * TAU / 8.0)
		d.draw_line((u * (r0 + 1.0)).round(), (u * (r0 + 3.0)).round(), PAL["cream"] as Color, 1.0)
		d.draw_line((u * (r1 - 3.0)).round(), (u * (r1 - 1.0)).round(), PAL["cream"] as Color, 1.0)
	var m := Vector2.from_angle(ang + PI * 0.25) # the landmark: a bar across the ring's middle
	var n := Vector2(-m.y, m.x)
	var mid: Vector2 = m * (r0 + r1) * 0.5
	d.draw_line((mid - n * 3.0).round(), (mid + n * 3.0).round(), PAL["cream"] as Color, 2.0)


## Twelve hour studs on the outer ring; while the dial wakes they light from XII round, one an instant.
static func _studs(d: LxWsDial, fred: bool) -> void:
	var lit_n: int = 12
	if d.wake_t > 0.0:
		lit_n = int(floor((1.0 - d.wake_t / 1.4) * 12.0))
	for k: int in range(12):
		var p: Vector2 = (Vector2.from_angle(d.ang_out - PI * 0.5 + float(k) * TAU / 12.0) * 97.0).round()
		var lit: bool = k <= lit_n and (d.running or d.stop_t > 0.0)
		# D10 CALMFLOOR: a running stud is stone, the waking front cream (was cream all round: 12 pale ticks round the foes)
		var lit_c: Color = (PAL["cream"] if (k == lit_n and d.wake_t > 0.0) else PAL["stone"]) as Color
		d.draw_rect(Rect2(p - Vector2.ONE, Vector2(2.0, 2.0)), (lit_c if lit else (PAL["plum"] if _gtex != null else PAL["stone"])) as Color)
		if lit and not fred and k == lit_n and d.wake_t > 0.0:
			d.draw_rect(Rect2(p - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(PAL["apricot"] as Color, 0.6))


## A well: shut plates (a seam), the tell (a bold wine fill), open (a dark pit, a cog lit from below), closing.
static func _well(d: LxWsDial, i: int, fred: bool) -> void:
	var w: Dictionary = d.wells[i]
	var st: int = int(w["st"])
	var a: float = float(w["a"]) + d.ang_out
	var half: float = d.WELL_HALF / d.WELL_MID
	var c: Vector2 = Vector2.from_angle(a) * d.WELL_MID
	var pts := _sector(a - half, a + half, d.WELL_R0, d.WELL_R1)
	if st == LxWsDial.Well.CLOSED:
		_well_shut(d, i)
		return
	if st == LxWsDial.Well.TELL:
		# D6 (blind round 4: "wells, danger sectors and the clock hand have no hierarchy"): a well is ground, not a blow.
		# Its warning is the plates parting (the hole darkening, the seam opening, a dotted rose rim above the night),
		# never the wine fill that only the Valet's attacks use.
		var prog: float = clampf(float(w["t"]) / maxf(0.05, float(w["dur"])), 0.0, 1.0)
		var fill := pts.duplicate()
		fill.resize(fill.size() - 1)
		d.draw_colored_polygon(fill, Color(PAL["void"] as Color, 0.25 + 0.5 * prog))
		var gap: float = half * 0.7 * prog
		for sd: float in [-1.0, 1.0]: # the two plates' leading edges drawing back from the seam
			var ua := Vector2.from_angle(a + sd * gap)
			d.draw_line((ua * (d.WELL_R0 + 1.0)).round(), (ua * (d.WELL_R1 - 1.0)).round(), PAL["cream"] as Color, 1.0)
		LxTellFx._emit(d, [LxTellFx.K_LINE, pts, true, LxTellFx.F_DOT, Color(PAL["rose"] as Color, 0.45 + 0.5 * prog)])
		LxTellFx._flush(d)
		return
	var k: float = float(w["k"])
	var inner := _sector(a - half * k, a + half * k, d.WELL_R0 + 2.0 * (1.0 - k), d.WELL_R1 - 2.0 * (1.0 - k))
	inner.resize(inner.size() - 1) # an open polygon for the fill
	if k > 0.05:
		d.draw_colored_polygon(inner, PAL["void"] as Color)
	# D7 CHANDCLAR (B #1): the open well is a pit, not a lit fixture: VALET-ART's bright `dial_cog` sprite read as
	# one of the floor's amber fittings, so the hole shows only a dim cog far down (dusk, plum teeth) in the dark
	var spin: float = 0.0 if fred else d.clock_t * 4.0 * (1.0 if i % 2 == 0 else -1.0)
	d.draw_circle(c.round(), 4.0 * k, PAL["dusk"] as Color) # D6: a dim cog down the hole, no glow (wells are ground)
	for t: int in range(8):
		var tu := Vector2.from_angle(spin + float(t) * TAU / 8.0)
		d.draw_line((c + tu * 5.0 * k).round(), (c + tu * 8.0 * k).round(), PAL["plum"] as Color, 1.0)
	d.draw_polyline(pts, PAL["night"] as Color, 3.0, false) # the drawn-back plates' lips (clip the cog's square)
	# a hole, not a medallion: a void drop-wall on the hub side, a wine lip on the far side, and a rose rim (an open
	# well is a live hazard: the danger colours, wine and rose, so its glow never reads as Wick's lantern gold)
	var dw := _sector(a - half, a + half, d.WELL_R0 + 1.0, d.WELL_R0 + 3.0)
	dw.resize(dw.size() - 1)
	if k > 0.5:
		d.draw_colored_polygon(dw, PAL["void"] as Color)
	# D7 CHANDCLAR (B #1: "give open wells a visibly hollow interior and keep the warning rim distinct from the
	# floor's amber fixtures"): the far wall lit dusk under a 2 px wine lip (a pit with depth, never amber or brass),
	# a void outline round the whole mouth, then the dotted rose rim
	if k > 0.5:
		var fw := _sector(a - half * k, a + half * k, d.WELL_R1 - 6.0, d.WELL_R1 - 3.0)
		fw.resize(fw.size() - 1)
		d.draw_colored_polygon(fw, PAL["dusk"] as Color)
	d.draw_arc(Vector2.ZERO, d.WELL_R1 - 2.0, a - half, a + half, 8, PAL["wine"] as Color, 2.0, false)
	d.draw_polyline(pts, PAL["void"] as Color, 3.0, false)
	d.draw_polyline(pts, PAL["wine"] as Color, 1.0, false) # the plates' lip: wine, never the floor's amber
	LxTellFx._emit(d, [LxTellFx.K_LINE, pts, true, LxTellFx.F_DOT, Color(PAL["rose"] as Color, 0.7 * k)]) # dotted: a hazard, not a blow
	LxTellFx._flush(d)
	if i == d.jam_well and not fred and fmod(d.clock_t * 7.0, 1.0) < 0.3:
		for s: int in range(3):
			var sp: Vector2 = c + Vector2.from_angle(d.clock_t * 9.0 + float(s) * 2.1) * 12.0
			d.draw_rect(Rect2(sp.round(), Vector2.ONE), PAL["cream"] as Color)


## The cog sprite (`dial_cog`, ART_CONTRACT C). Unused since D7 (it read as a lit fixture); kept for a dark art frame.
static func _cog(d: LxWsDial, c: Vector2, _fred: bool) -> bool:
	if not FileAccess.file_exists(SHEET):
		return false
	var sh: LxSpriteSheet = LxSpriteSheet.load_sheet(SHEET)
	return sh != null and sh.draw_prop(d, c.round(), "dial_cog", d.clock_t)


## The great hand (phase 3): a flat brass hand from the hub, never a tell colour (the boss draws the strike lane).
## D7 CHANDCLAR (blind round 5, B #1: "the clock hand's live contact area and the wells' state are much less certain"):
## the hand never hurts on its own; it only aims the Hour Strike. So while it sweeps it is drawn as floor (mauve iron, no
## highlight, a dim chevron at its tip showing which way it turns next); when it locks on Wick for the strike it turns
## bright (stone and cream, the outline above the dark) and the wine lane is the blow.
static func _hand(d: LxWsDial) -> void:
	if not d.hand_on:
		return
	var live: bool = d.hand_locked
	var u := Vector2.from_angle(d.hand_a)
	var n := Vector2(-u.y, u.x)
	var base: Vector2 = u * 6.0
	var tip: Vector2 = u * (d.OUTER_R - 2.0)
	var tail: Vector2 = -u * 14.0
	var body := PackedVector2Array([(tail + n * 3.0).round(), (base + n * 4.0).round(), (tip - u * 14.0 + n * 3.0).round(),
		(tip - u * 12.0 + n * 6.0).round(), tip.round(), (tip - u * 12.0 - n * 6.0).round(), (tip - u * 14.0 - n * 3.0).round(),
		(base - n * 4.0).round(), (tail - n * 3.0).round()])
	var shadow := PackedVector2Array()
	for q: Vector2 in body: shadow.append(q + Vector2(1.0, 2.0))
	var metal: Color = (PAL["stone"] if live else PAL["mauve"]) as Color
	d.draw_colored_polygon(shadow, PAL["void"] as Color)
	d.draw_colored_polygon(body, metal)
	body.append(body[0])
	d.draw_polyline(body, PAL["void"] as Color, 1.0, false)
	if live: d.draw_line((base + u * 2.0).round(), (tip - u * 6.0).round(), PAL["cream"] as Color, 1.0)
	else: d.draw_line((base + u * 2.0).round(), (tip - u * 6.0).round(), PAL["dusk"] as Color, 1.0)
	d.draw_circle(tail.round(), 4.0, metal)
	d.draw_circle(Vector2.ZERO, 5.0, PAL["void"] as Color)
	d.draw_circle(Vector2.ZERO, 4.0, metal)
	d.draw_rect(Rect2(Vector2(-1.0, -1.0), Vector2(2.0, 2.0)), (PAL["cream"] if live else PAL["dusk"]) as Color)
	if live:
		var out_line := PackedVector2Array([body[0], body[1], body[2], body[3], body[4], body[5], body[6], body[7], body[8]])
		LxTellFx._emit(d, [LxTellFx.K_LINE, out_line, true, 0, Color(PAL["stone"] as Color, 0.6)]) # its outline reads in the dark
		LxTellFx._flush(d)
		return
	# sweeping: a dim chevron off the tip's side it turns toward (where it is going, not a hazard)
	var turn: float = 1.0 if d.hand_sweep >= 0.0 else -1.0
	var side: Vector2 = n * turn
	var ch: Vector2 = tip - u * 8.0 + side * 8.0
	for k: int in range(-2, 3): # a chevron pointing the way it turns: its apex 2 px ahead
		var q2: Vector2 = (ch + side * float(2 - absi(k)) + u * float(k)).round()
		d.draw_rect(Rect2(q2 + Vector2(1.0, 1.0), Vector2.ONE), PAL["void"] as Color)
		d.draw_rect(Rect2(q2, Vector2.ONE), PAL["mauve"] as Color)


## The two footman hatches in the bays (`dial_hatch`, a state strip: 0 shut, 1 crack, 2 open, 3 lift up), popped by
## pop_hatch for the 0.48 s a footman rises, then shut.
static func _hatches(d: LxWsDial) -> void:
	if not FileAccess.file_exists(SHEET):
		return
	var sh: LxSpriteSheet = LxSpriteSheet.load_sheet(SHEET)
	if sh == null:
		return
	for hh: Dictionary in d.hatches:
		var t: float = float(hh["t"])
		var fr: int = 0
		if t < 0.12: fr = 1
		elif t < 0.3: fr = 2
		elif t < 0.6: fr = 3
		elif t < 0.75: fr = 2
		sh.draw_prop(d, ((hh["at"] as Vector2) - d.pos).round(), "dial_hatch", 0.0, Color.WHITE, fr)


static func _sector(a0: float, a1: float, r0: float, r1: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n: int = 6
	for k: int in range(n + 1):
		pts.append((Vector2.from_angle(lerpf(a0, a1, float(k) / n)) * r1).round())
	for k: int in range(n, -1, -1):
		pts.append((Vector2.from_angle(lerpf(a0, a1, float(k) / n)) * r0).round())
	pts.append(pts[0])
	return pts
