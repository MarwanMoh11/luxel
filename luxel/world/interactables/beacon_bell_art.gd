class_name LxBeaconBellArt
extends RefCounted
## Draws the Bell Isle beacon (D5_BEACON, 2026-12-05): the sheet from tools/epic/themes/props/beacon_bell.py (stepped
## plinth, pillar with a fuse groove, the cradle niche at its foot, a caged brazier crown) plus the parts that move
## in code: the fuse catching up the groove, the lantern seated in the niche, the pilot flame left there, the crown's
## flare on the catch, embers. Local coords: (0, 0) is the beacon's ground point. Palette pixels only.

const PAL: Dictionary = LxPalette.PAL
const TEX_PATH: String = "res://luxel/art/props/beacon_bell.png"
const META_PATH: String = "res://luxel/art/props/beacon_bell.json"
const GROOVE_BOT: int = -24
const GROOVE_TOP: int = -36
## The seated lantern's centre: the niche is 8 px wide (x -4..3, rows -23..-14), so its centre is a pixel edge; the
## lantern drawn there (draw_lantern_seated, 6 x 8 px) leaves 1 px each side, above and below (V20B BEACONFIX).
const SEAT: Vector2 = Vector2(-0.5, -18.5)
const BOWL_Y: float = -45.0                    # where the fire sits in the cage
const CROWN: Vector2 = Vector2(-1.0, -53.0)   # the fire's heart: beams and flares start here

static var _tex: Texture2D = null
static var _meta: Dictionary = {}
static var _tried: bool = false
static var _stamp: int = 0 # LxLookSwap.stamp when _tex was loaded
static var _counts: Dictionary = {}


static func ready() -> bool:
	if _tried and LxLookSwap.stale(_stamp) and ResourceLoader.exists(TEX_PATH): # the LOOK changed mid-room (UI.md item 9)
		_stamp = LxLookSwap.stamp
		_tex = LxHdArt.wrap(TEX_PATH, load(TEX_PATH) as Texture2D)
	if not _tried:
		_tried = true
		_stamp = LxLookSwap.stamp
		if ResourceLoader.exists(TEX_PATH):
			_tex = LxHdArt.wrap(TEX_PATH, load(TEX_PATH) as Texture2D) # the wide look's twin (hd_art.gd)
		if FileAccess.file_exists(META_PATH):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
			if v is Dictionary:
				_meta = v as Dictionary
	return _tex != null and _meta.has("frames")


static func frame(ci: CanvasItem, fname: String, off: Vector2 = Vector2.ZERO) -> void:
	var frames: Dictionary = _meta.get("frames", {}) as Dictionary
	if not frames.has(fname):
		return
	var w: float = float(_meta.get("w", 56))
	var h: float = float(_meta.get("h", 88))
	var anc: Array = _meta.get("anchor", [28, 82]) as Array
	var src := Rect2(float(int(frames[fname])) * w, 0.0, w, h)
	ci.draw_texture_rect_region(_tex, Rect2((off - Vector2(float(anc[0]), float(anc[1]))).round(), Vector2(w, h)), src)


## How many frames a loop has in the sheet ("fire" -> fire_0..fire_N-1); 1 if none.
static func count(prefix: String) -> int:
	if _counts.has(prefix):
		return int(_counts[prefix])
	var frames: Dictionary = _meta.get("frames", {}) as Dictionary
	var n: int = 0
	while frames.has("%s_%d" % [prefix, n]):
		n += 1
	_counts[prefix] = maxi(1, n)
	return maxi(1, n)


## Frame `prefix_k` of a loop at `fps` frames a second.
static func loop(ci: CanvasItem, prefix: String, clock: float, fps: float, off: Vector2 = Vector2.ZERO, step: int = 0) -> void:
	frame(ci, "%s_%d" % [prefix, (int(clock * fps) + step) % count(prefix)], off)


static func px(ci: CanvasItem, p: Vector2, key: String) -> void:
	ci.draw_rect(Rect2(p.round(), Vector2.ONE), PAL[key] as Color)


## The beacon at rest: cold with its last ember (unlit), or burning (lit). `ready_glint` = Wick may light it now.
static func draw_rest(ci: CanvasItem, lit: bool, clock: float, ready_glint: bool, fred: bool) -> void:
	if lit:
		frame(ci, "body_lit")
		loop(ci, "fire", clock, 9.0 if fred else 12.0)   # embers are drawn into the loop's frames
		loop(ci, "pilot", clock, 10.0)
		draw_groove_shimmer(ci, clock)
		return
	frame(ci, "body_unlit")
	frame(ci, "ember_%d" % (int(clock * 2.6) % 4))
	if ready_glint:
		# The niche asks for the lantern: the hook glints, and a mote drifts down the groove into the niche.
		var ph: float = fmod(clock, 1.6) / 1.6
		if ph < 0.18 and not fred:
			px(ci, Vector2(-1.0, -22.0), "cream")
		var my: float = lerpf(float(GROOVE_TOP + 6), float(GROOVE_BOT + 3), fmod(clock * 0.45, 1.0))
		px(ci, Vector2(-1.0, my), "apricot" if fmod(clock * 0.45, 1.0) < 0.8 else "gold")


## Fuse: the groove lit from the bottom up to `u` (0..1), a hot bead at the head spitting sparks.
static func draw_fuse(ci: CanvasItem, u: float, clock: float) -> void:
	var span: float = float(GROOVE_BOT - GROOVE_TOP)
	var head_y: float = float(GROOVE_BOT) - span * clampf(u, 0.0, 1.0)
	for y: int in range(int(head_y), GROOVE_BOT + 1):
		var behind: float = float(y) - head_y
		px(ci, Vector2(-1.0, float(y)), "wine" if behind > 9.0 else "coral")
		px(ci, Vector2(0.0, float(y)), "coral" if behind > 6.0 else ("apricot" if behind > 2.0 else "gold"))
	if u < 1.0:
		px(ci, Vector2(-1.0, head_y - 1.0), "cream")
		px(ci, Vector2(0.0, head_y - 1.0), "gold")
		px(ci, Vector2(-1.0, head_y - 2.0), "gold")
		for k: int in range(3):
			var a: float = clock * 23.0 + float(k) * 2.1
			var d: float = 2.0 + fmod(clock * 9.0 + float(k) * 1.3, 3.0)
			px(ci, Vector2(-0.5 + cos(a) * d, head_y - 1.0 + sin(a) * d * 0.6 - 1.0), "apricot" if k % 2 == 0 else "gold")


static func draw_groove_shimmer(ci: CanvasItem, clock: float) -> void:
	var ph: float = fmod(clock * 0.5, 1.0)
	if ph > 0.45:
		return
	var y: float = lerpf(float(GROOVE_BOT), float(GROOVE_TOP), ph / 0.45)
	px(ci, Vector2(0.0, y), "gold")


## The small flame the lantern leaves in the niche (grows in with `amt` 0..1).
static func draw_pilot(ci: CanvasItem, clock: float, amt: float) -> void:
	if amt <= 0.05:
		return
	var f: int = int(clock * 9.0) % 3
	var top: float = -21.0 - (1.0 if f == 1 else 0.0)
	px(ci, Vector2(-1.0, -17.0), "gold")
	px(ci, Vector2(-1.0, -18.0), "cream" if amt > 0.6 else "gold")
	if amt > 0.35:
		px(ci, Vector2(-1.0, -19.0), "apricot")
		px(ci, Vector2(-2.0 if f == 2 else 0.0, -18.0), "coral")
	if amt > 0.7:
		px(ci, Vector2(-1.0, top + 1.0), "coral")
		px(ci, Vector2(-1.0, top), "wine" if f == 0 else "coral")


## Wick's lantern drawn by the beacon (the real one hides while it travels to and sits in the cradle). `c` = glass
## centre, local. A small iron cage: bail, cap, glass with the flame, base.
static func draw_lantern(ci: CanvasItem, c: Vector2, clock: float, flame: float = 1.0) -> void:
	var o: Vector2 = c.round()
	px(ci, o + Vector2(0.0, -5.0), "mauve")
	ci.draw_rect(Rect2(o + Vector2(-1.0, -4.0), Vector2(3.0, 1.0)), PAL["night"] as Color)
	ci.draw_rect(Rect2(o + Vector2(-2.0, -3.0), Vector2(5.0, 1.0)), PAL["void"] as Color)
	ci.draw_rect(Rect2(o + Vector2(-2.0, -2.0), Vector2(1.0, 4.0)), PAL["night"] as Color)
	ci.draw_rect(Rect2(o + Vector2(2.0, -2.0), Vector2(1.0, 4.0)), PAL["void"] as Color)
	ci.draw_rect(Rect2(o + Vector2(-1.0, -2.0), Vector2(3.0, 4.0)), PAL["apricot" if flame < 0.5 else "gold"] as Color)
	var fl: int = int(clock * 10.0) % 2
	px(ci, o + Vector2(0.0, -1.0 + float(fl)), "cream" if flame > 0.3 else "apricot")
	px(ci, o + Vector2(0.0, 0.0 + float(fl)), "cream" if flame > 0.6 else "gold")
	ci.draw_rect(Rect2(o + Vector2(-2.0, 2.0), Vector2(5.0, 1.0)), PAL["void"] as Color)
	px(ci, o + Vector2(-2.0, -2.0), "plum")


## The lantern seated in the cradle (V20B BEACONFIX): an even-width cage (6 x 8 px) so it can sit on the niche's
## centre line; `c` is its geometric centre (local, on a pixel edge at the seat). Bail, cap, rim, glass with the
## flame, base; the lit side's edge picked out in plum.
static func draw_lantern_seated(ci: CanvasItem, c: Vector2, clock: float, flame: float = 1.0) -> void:
	var o: Vector2 = Vector2(floorf(c.x + 0.5) - 3.0, floorf(c.y + 0.5) - 4.0)
	ci.draw_rect(Rect2(o + Vector2(2.0, 0.0), Vector2(2.0, 1.0)), PAL["mauve"] as Color)
	ci.draw_rect(Rect2(o + Vector2(1.0, 1.0), Vector2(4.0, 1.0)), PAL["night"] as Color)
	ci.draw_rect(Rect2(o + Vector2(0.0, 2.0), Vector2(6.0, 1.0)), PAL["void"] as Color)
	ci.draw_rect(Rect2(o + Vector2(0.0, 3.0), Vector2(1.0, 4.0)), PAL["night"] as Color)
	ci.draw_rect(Rect2(o + Vector2(5.0, 3.0), Vector2(1.0, 4.0)), PAL["void"] as Color)
	ci.draw_rect(Rect2(o + Vector2(1.0, 3.0), Vector2(4.0, 4.0)), PAL["apricot" if flame < 0.5 else "gold"] as Color)
	var fl: float = float(int(clock * 10.0) % 2)
	ci.draw_rect(Rect2(o + Vector2(2.0, 3.0 + fl), Vector2(2.0, 1.0)), PAL["cream" if flame > 0.3 else "apricot"] as Color)
	ci.draw_rect(Rect2(o + Vector2(2.0, 4.0 + fl), Vector2(2.0, 1.0)), PAL["cream" if flame > 0.6 else "gold"] as Color)
	ci.draw_rect(Rect2(o + Vector2(0.0, 7.0), Vector2(6.0, 1.0)), PAL["void"] as Color)
	px(ci, o + Vector2(0.0, 3.0), "plum")


## The trail the climbing flame leaves in the groove (V20B BEACONFIX): from the cradle up to just under the front at
## `head_y`, dim and cooling with distance (apricot, coral, wine). No sparks; nothing above the front.
static func draw_trail(ci: CanvasItem, head_y: float) -> void:
	var top: int = int(head_y) + 1
	for y: int in range(top, -20):
		var behind: float = float(y - top)
		var key: String = "apricot" if behind < 2.0 else ("coral" if behind < 7.0 else "wine")
		ci.draw_rect(Rect2(Vector2(-1.0, float(y)), Vector2(2.0, 1.0)), PAL[key] as Color)


## The flame passing out of the seated lantern up into the groove's foot (u 0..1).
static func draw_transfer(ci: CanvasItem, u: float, clock: float) -> void:
	var from: Vector2 = SEAT + Vector2(0.0, -4.0)
	var to: Vector2 = Vector2(-0.5, float(GROOVE_BOT))
	var n: int = 4
	for k: int in range(n):
		var t: float = clampf(u * 1.25 - float(k) * 0.08, 0.0, 1.0)
		if t <= 0.0:
			continue
		var p: Vector2 = from.lerp(to, t) + Vector2(sin(clock * 30.0 + float(k)) * 0.6, 0.0)
		px(ci, p, "cream" if k == 0 else ("gold" if k == 1 else "apricot"))


## The catch at the crown: rays and a ring burst from the fire, `u` 0..1 over the flare.
static func draw_flare(ci: CanvasItem, u: float, fred: bool) -> void:
	if u <= 0.0 or u >= 1.0:
		return
	var e: float = 1.0 - pow(1.0 - u, 2.0)
	var fade: float = 1.0 - u
	var rays: int = 6 if fred else 10
	for i: int in range(rays):
		var a: float = -PI * 0.5 + (float(i) - float(rays - 1) * 0.5) * (PI / float(rays)) * 1.9
		var r0: float = 8.0 + e * 10.0
		var r1: float = r0 + (14.0 + float(i % 2) * 8.0) * fade
		var steps: int = int((r1 - r0) / 2.0)
		for s: int in range(steps):
			var r: float = r0 + float(s) * 2.0
			var p: Vector2 = CROWN + Vector2(cos(a), sin(a) * 0.8) * r
			px(ci, p, "cream" if (s < 2 and fade > 0.5) else ("gold" if fade > 0.35 else "apricot"))
	var rr: float = roundf(lerpf(6.0, 30.0, e))
	if not fred and fade > 0.25:
		ci.draw_arc(CROWN, rr, 0.0, TAU, 28, (PAL["cream"] if u < 0.25 else PAL["gold"]) as Color, 2.0 if u < 0.3 else 1.0, false)


## Embers that rise off the burning crown.
static func draw_embers(ci: CanvasItem, clock: float, n: int = 4) -> void:
	for i: int in range(n):
		var t: float = fmod(clock * 0.42 + float(i) * (1.0 / float(n)), 1.0)
		var x: float = -1.0 + sin(clock * 1.6 + float(i) * 2.3) * (2.0 + t * 5.0)
		var y: float = -61.0 - t * 20.0
		px(ci, Vector2(x, y), "cream" if t < 0.25 else ("gold" if t < 0.55 else ("apricot" if t < 0.8 else "coral")))


# --- D10 BEACON (2026-12-07): the staged lighting's moving parts (frames from beacon_bell.py) ------------------------

const BANDS: Array[float] = [-26.0, -36.0]   # the pillar's brass bands, which flare as the climbing flame reaches them
const CAGE_ROWS: Vector2 = Vector2(-70.0, -46.0)


## Rows y0..y1 (beacon-local) of a frame, shifted by `off` (the heat shimmer draws the cage row by row).
static func frame_rows(ci: CanvasItem, fname: String, y0: int, y1: int, off: Vector2 = Vector2.ZERO) -> void:
	var frames: Dictionary = _meta.get("frames", {}) as Dictionary
	if not frames.has(fname):
		return
	var w: float = float(_meta.get("w", 56))
	var anc: Array = _meta.get("anchor", [28, 82]) as Array
	var ay: float = float(anc[1])
	var top: float = maxf(0.0, ay + float(y0))
	var bot: float = minf(float(_meta.get("h", 88)), ay + float(y1) + 1.0)
	if bot <= top:
		return
	var src := Rect2(float(int(frames[fname])) * w, top, w, bot - top)
	ci.draw_texture_rect_region(_tex, Rect2((off + Vector2(-float(anc[0]), top - ay)).round(), src.size), src)


## The body with the heat shimmer over the cage: each row of the iron cage and finial wavers by up to 1 px.
static func body_shimmer(ci: CanvasItem, fname: String, clock: float, amt: float) -> void:
	if amt <= 0.05:
		frame(ci, fname)
		return
	frame_rows(ci, fname, -120, int(CAGE_ROWS.x) - 1)
	for y: int in range(int(CAGE_ROWS.x), int(CAGE_ROWS.y) + 1):
		var dx: float = roundf(sin(clock * 10.0 + float(y) * 0.85) * amt)
		frame_rows(ci, fname, y, y, Vector2(dx, 0.0))
	frame_rows(ci, fname, int(CAGE_ROWS.y) + 1, 8)


## A brass band catching: the band's front glows white then gold, and sparks spit out both sides (u 0..1).
static func draw_band_flare(ci: CanvasItem, band_y: float, u: float) -> void:
	if u <= 0.0 or u >= 1.0:
		return
	var key: String = "cream" if u < 0.25 else ("gold" if u < 0.6 else "apricot")
	ci.draw_rect(Rect2(Vector2(-7.0, band_y), Vector2(14.0, 1.0)), PAL[key] as Color)
	ci.draw_rect(Rect2(Vector2(-7.0, band_y + 1.0), Vector2(14.0, 1.0)), PAL["apricot" if u < 0.5 else "coral"] as Color)


## The brazier drawing breath before it catches: motes pulled in from a ring into the bowl (u 0..1).
static func draw_inhale(ci: CanvasItem, u: float, clock: float) -> void:
	for k: int in range(10):
		var a: float = float(k) * TAU / 10.0 + clock * 0.8
		var r: float = (1.0 - clampf(u * 1.15 - float(k % 3) * 0.06, 0.0, 1.0)) * 26.0
		if r < 1.5:
			continue
		px(ci, Vector2(-0.5, BOWL_Y + 1.0) + Vector2(cos(a), sin(a) * 0.7) * r, "gold" if r < 10.0 else "apricot")


## The catch's spray of sparks out of the crown (t = seconds since the catch); `n` sparks, gravity pulls them down.
static func draw_sparks(ci: CanvasItem, t: float, n: int, big: bool) -> void:
	if t < 0.0 or t > 1.6:
		return
	for k: int in range(n):
		var a: float = -PI * 0.5 + (float(k) / float(maxi(1, n - 1)) - 0.5) * (2.6 if big else 2.2) + sin(float(k) * 7.1) * 0.15
		var v: float = (62.0 if big else 48.0) * (0.6 + 0.4 * fposmod(float(k) * 0.618, 1.0))
		var life: float = 0.9 + 0.6 * fposmod(float(k) * 0.37, 1.0)
		if t > life:
			continue
		var p: Vector2 = CROWN + Vector2(cos(a), sin(a)) * v * t + Vector2(0.0, 70.0 * t * t)
		var u: float = t / life
		px(ci, p, "cream" if u < 0.2 else ("gold" if u < 0.5 else ("apricot" if u < 0.8 else "coral")))


## The light front rolling out over the ground (drawn on a ground node under the actors): embers skittering out over
## the floor at the lift's front speed, a broken band of firelit motes (no drawn line), thinning as it goes.
static func draw_ground_ring(ci: CanvasItem, r: float, reach: float, fred: bool) -> void:
	if r <= 4.0 or r >= reach:
		return
	var fade: float = 1.0 - r / reach
	var n: int = int(clampf(r * 0.42, 12.0, 64.0) * (0.5 if fred else 1.0) * (0.4 + 0.6 * fade))
	for i: int in range(n):
		var a: float = (float(i) + fposmod(float(i) * 0.618, 1.0) * 0.8) * TAU / float(n)
		var rr: float = r - fposmod(float(i) * 7.31, 1.0) * 14.0
		var p: Vector2 = Vector2(cos(a) * rr, sin(a) * rr * 0.5 + 2.0).round()
		var hot: bool = fposmod(float(i) * 3.7, 1.0) < 0.35
		px(ci, p, ("gold" if hot else "apricot") if fade > 0.5 else ("apricot" if hot else "coral"))
		if hot and fade > 0.3:
			px(ci, p + Vector2(1.0, 0.0), "coral")


## The third beacon's ember rain: sparks thrown high off the great flame drift down over the whole view (t = seconds
## since the catch). Local to the beacon; deterministic per index.
static func draw_ember_rain(ci: CanvasItem, t: float, n: int) -> void:
	for k: int in range(n):
		var t0: float = 0.15 + fposmod(float(k) * 0.371, 1.0) * 0.9
		var u: float = (t - t0) / 2.4
		if u <= 0.0 or u >= 1.0:
			continue
		var sx: float = (fposmod(float(k) * 0.618, 1.0) - 0.5) * 300.0
		var top: float = -110.0 - fposmod(float(k) * 0.29, 1.0) * 40.0
		var x: float = sx * minf(1.0, u * 3.0) + sin(t * 2.0 + float(k)) * 4.0
		var y: float = lerpf(CROWN.y - 10.0, top, minf(1.0, u * 3.0)) + maxf(0.0, u - 0.33) * 150.0
		px(ci, Vector2(x, y), "cream" if u < 0.2 else ("gold" if u < 0.5 else ("apricot" if u < 0.8 else "coral")))
