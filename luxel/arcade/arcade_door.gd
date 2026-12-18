extends Node2D
## The arcade's way in and out on the host's own layer (ARCWALK; Marwan 2026-12-17: "its own cool animation going into
## Arcade World, transitioning to Arcade World, and out of Arcade World"). Two drawers: this node (above the picture:
## the CRT line, the glass shine) and `under` (below it: the island's last frame, magnified).
##   in, from the booth  the island's frame (LxArcade.entry.snap) zooms into the booth's little screen while the
##                       arcade's picture grows out of that screen to fill the view (DIVE_IN), then a shine runs down
##   in, otherwise       a CRT power-on over black: a dot, a line across, the picture opens from it (POWER_IN)
##   out                 the CRT power-off: the picture squashes to a line, the line to a dot (POWER_OFF); from the
##                       booth the frame then pulls back out of the screen to 1x (DIVE_OUT), so the island under it
##                       matches; otherwise the black fades to show what was under it (FADE_OUT)
## Pixel-crisp: the frame is drawn nearest-filtered at whole canvas pixels, lines are 2 px on the game grid, colours
## are the palette's. Reduced flashes: no white wash. The host asks busy() and skip().

signal finished(mode: String)

const DIVE_IN := 0.95
const POWER_IN := 0.6
const POWER_OFF := 0.5
const DIVE_OUT := 0.65
const FADE_OUT := 0.25
const SHINE := 0.22

var host: CanvasLayer
var container: Control
var under: Node2D
var mode := "" ## "", "in", "out"
var t := 0.0
var snap: Texture2D = null
var screen_uv := Rect2() ## the booth's screen on the real screen (0..1); zero size = none
var dive := false
var _total := 0.0
var _shine := -1.0


func setup(h: CanvasLayer, c: Control, u: Node2D) -> void:
	host = h
	container = c
	under = u
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	under.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	under.draw.connect(_draw_under)


func busy() -> bool:
	return mode != ""


## The way in; `entry` = LxArcade.entry (the booth's screen and its frame, or empty).
func play_in(entry: Dictionary) -> void:
	snap = entry.get("snap") as Texture2D
	screen_uv = entry.get("uv", Rect2()) as Rect2
	dive = screen_uv.size.x > 0.0 and screen_uv.size.y > 0.0
	mode = "in"
	t = 0.0
	_total = DIVE_IN if dive else POWER_IN
	_shine = -1.0
	_apply()


## The way out (the host calls close() once finished).
func play_out() -> void:
	mode = "out"
	t = 0.0
	_total = POWER_OFF + (DIVE_OUT if dive else FADE_OUT)
	_shine = -1.0
	_apply()


## A press skips the rest (only once the way has been seen: the host decides).
func skip() -> void:
	t = _total


func _process(delta: float) -> void:
	if _shine >= 0.0:
		_shine += delta
		if _shine > SHINE:
			_shine = -1.0
			if LxView.look: queue_redraw() # clear the last stripe above the lamp pips
	if mode == "":
		if _shine >= 0.0:
			queue_redraw()
		return
	t += delta
	_apply()
	if t >= _total:
		var m := mode
		mode = ""
		if m == "in":
			_shine = 0.0 if not LxHudFx.flash_reduced() else -1.0
			_rest()
		finished.emit(m)


# ---- the picture's place -----------------------------------------------------------------------------------------

func _view() -> Rect2:
	return Rect2(_base(), LxView.size())


func _base() -> Vector2:
	var size := _vis()
	return ((size - LxView.size()) * 0.5).floor()


func _vis() -> Vector2:
	return LxView.size() if LxView.look else host.get_viewport().get_visible_rect().size


## The booth's glass in host pixels, exactly as the booth's art draws it (16:9 like the view).
func _screen_rect() -> Rect2:
	var vis := _vis()
	var r := Rect2(screen_uv.position * vis, screen_uv.size * vis)
	return Rect2(r.position, r.size.max(Vector2(4.0, 4.0)))


func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


## The dive's zoom now: 0 = the island's frame at 1x, 1 = the booth's screen filling the view.
func _dive_k() -> float:
	if not dive:
		return 1.0
	if mode == "in":
		return _ease(t / DIVE_IN)
	if mode == "out":
		return 1.0 - _ease((t - POWER_OFF) / DIVE_OUT) if t > POWER_OFF else 1.0
	return 1.0


## For zoom k (log-even, so it feels a steady push): [the frame's magnification, the frame's origin (whole pixels),
## the glass in host pixels, the glass as the zoom draws it]. The picture is drawn exactly over the glass, so at k = 0
## it sits inside the booth's own bezel and at k = 1 it fills the view.
func _dive_xf(k: float) -> Array:
	var s := _screen_rect()
	var v := _view()
	var m := pow(v.size.x / s.size.x, k)
	var my := pow(v.size.y / s.size.y, k) # the same as m on a 16:9 view; a wider phone view stretches a little
	var centre := s.get_center().lerp(v.get_center(), k)
	var origin := (centre - s.get_center() * m).round()
	if LxView.look:
		# Stretch the snapshot and the live picture together on non-16:9 views.
		var magnification := Vector2(m, my)
		origin = (centre - s.get_center() * magnification).round()
		return [m, origin, s, Rect2(origin + s.position * magnification, s.size * magnification)]
	var glass := Rect2(origin + s.position * m, s.size * m)
	var gh := s.size.y * my
	glass = Rect2(Vector2(glass.position.x, glass.get_center().y - gh * 0.5), Vector2(glass.size.x, gh))
	return [m, origin, s, glass]


## Sets the picture's place and squash for the time now.
func _apply() -> void:
	var v := _view()
	var pos := v.position
	var sc := Vector2.ONE
	var alpha := 1.0
	if dive and (mode == "in" or (mode == "out" and t > POWER_OFF)):
		var glass: Rect2 = _dive_xf(_dive_k())[3]
		pos = glass.position
		sc = glass.size / v.size
		# the island's own glass (the LUXEL title) carries the start; the live picture comes up through it
		alpha = clampf((t / DIVE_IN - 0.4) / 0.4, 0.0, 1.0) if mode == "in" else 0.0
	elif mode == "in": # the CRT power-on: a line first, then the picture opens from it
		var u := t / POWER_IN
		var open := _ease((u - 0.35) / 0.65)
		sc = Vector2(1.0, maxf(2.0 / v.size.y, open))
		alpha = 1.0 if u > 0.35 else 0.0
	elif mode == "out": # the power-off: the picture squashes to a line
		var u := t / POWER_OFF
		var sq := 1.0 - _ease(u / 0.55)
		sc = Vector2(1.0, maxf(2.0 / v.size.y, sq))
		alpha = 1.0 if u < 0.55 else 0.0
	pos.y += v.size.y * (1.0 - sc.y) * 0.5 if not (dive and (mode == "in" or (mode == "out" and t > POWER_OFF))) else 0.0
	container.position = pos.round()
	container.scale = sc
	container.modulate.a = alpha
	queue_redraw()
	under.queue_redraw()


func _rest() -> void:
	container.position = _base()
	container.scale = Vector2.ONE
	container.modulate.a = 1.0
	queue_redraw()
	under.queue_redraw()


# ---- drawing -----------------------------------------------------------------------------------------------------

func _c(n: String, a: float = 1.0) -> Color:
	var c: Color = LxPalette.PAL[n]
	c.a = a
	return c


## Below the picture: the island's frame magnified about the booth's screen (or black), and the lit screen itself
## while the picture is still too small to read.
func _draw_under() -> void:
	if mode == "":
		return
	var vis := _vis()
	var black := 1.0
	if mode == "out" and not dive and t > POWER_OFF:
		black = 1.0 - clampf((t - POWER_OFF) / FADE_OUT, 0.0, 1.0)
	under.draw_rect(Rect2(Vector2.ZERO, vis), _c("void", black))
	if not dive or not (mode == "in" or t > POWER_OFF):
		return
	var xf := _dive_xf(_dive_k())
	var m: float = xf[0]
	var origin: Vector2 = xf[1]
	var r: Rect2 = xf[3]
	if snap != null:
		var zoom := r.size / _screen_rect().size if LxView.look else Vector2(m, m)
		under.draw_set_transform(origin, 0.0, zoom)
		under.draw_texture_rect(snap, Rect2(Vector2.ZERO, vis), false)
		under.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if mode == "out": # the glass stays dark with the dot in it all the way back (the booth carries it on from there)
		under.draw_rect(r, _c("void"))
		var u := clampf((t - POWER_OFF) / DIVE_OUT, 0.0, 1.0)
		var d := maxf(2.0, roundf(r.size.y * 0.12 * (1.0 - u)) * 2.0)
		under.draw_rect(Rect2(r.get_center().round() - Vector2(d, d) * 0.5, Vector2(d, d)), _c("cream"))
	elif snap == null: # no frame (a build that can't read it back): the lit glass alone
		under.draw_rect(r, _c("night"))
		_scan(under, r, 0.35)


## Above the picture: the CRT's bright line and edges, the white wash as it opens, the shine down the glass.
func _draw() -> void:
	var v := _view()
	var reduced := LxHudFx.flash_reduced()
	if _shine >= 0.0: # a soft band down the glass once the picture is in
		var y := roundf(v.position.y + v.size.y * (_shine / SHINE))
		draw_rect(Rect2(Vector2(v.position.x, y), Vector2(v.size.x, 2.0)), _c("cream", 0.35))
		draw_rect(Rect2(Vector2(v.position.x, y - 4.0), Vector2(v.size.x, 4.0)), _c("cream", 0.1))
	if mode == "":
		return
	var mid := v.get_center().round()
	if mode == "in" and not dive:
		var u := t / POWER_IN
		if u < 0.15: # a dot
			var d := 2.0 + roundf(u / 0.15 * 4.0)
			draw_rect(Rect2(mid - Vector2(d, d) * 0.5, Vector2(d, d)), _c("cream"))
		elif u < 0.35: # the line across
			var w := roundf(v.size.x * _ease((u - 0.15) / 0.2))
			draw_rect(Rect2(Vector2(mid.x - roundf(w * 0.5), mid.y - 1.0), Vector2(w, 2.0)), _c("cream"))
			draw_rect(Rect2(Vector2(mid.x - roundf(w * 0.5), mid.y - 3.0), Vector2(w, 2.0)), _c("gold", 0.35))
			draw_rect(Rect2(Vector2(mid.x - roundf(w * 0.5), mid.y + 1.0), Vector2(w, 2.0)), _c("gold", 0.35))
		else: # the picture opens: bright edges and a wash that clears
			var open := _ease((u - 0.35) / 0.65)
			var h := maxf(2.0, roundf(v.size.y * open))
			var band := Rect2(Vector2(v.position.x, mid.y - roundf(h * 0.5)), Vector2(v.size.x, h))
			if not reduced:
				draw_rect(band, _c("cream", 0.45 * (1.0 - open)))
			_edges(band, 1.0 - open * 0.7)
	elif mode == "in" and dive:
		var u := t / DIVE_IN
		if u > 0.85: # the picture lands: its edges flash once
			_edges(_view(), (1.0 - u) / 0.15)
	elif mode == "out" and t <= POWER_OFF:
		var u := t / POWER_OFF
		if u < 0.55: # the picture squashes: a wash rises, bright edges close in
			var sq := 1.0 - _ease(u / 0.55)
			var h := maxf(2.0, roundf(v.size.y * sq))
			var band := Rect2(Vector2(v.position.x, mid.y - roundf(h * 0.5)), Vector2(v.size.x, h))
			if not reduced:
				draw_rect(band, _c("cream", 0.5 * (1.0 - sq)))
			_edges(band, 1.0)
		elif u < 0.85: # the line shrinks to a dot
			var w := maxf(2.0, roundf(v.size.x * (1.0 - _ease((u - 0.55) / 0.3))))
			draw_rect(Rect2(Vector2(mid.x - roundf(w * 0.5), mid.y - 1.0), Vector2(w, 2.0)), _c("cream"))
		else: # the dot, going out
			var f := 1.0 - (u - 0.85) / 0.15
			draw_rect(Rect2(mid - Vector2(1, 1), Vector2(2, 2)), _c("cream", f))


func _edges(r: Rect2, a: float) -> void:
	if a <= 0.0:
		return
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2.0)), _c("cream", a))
	draw_rect(Rect2(Vector2(r.position.x, r.end.y - 2.0), Vector2(r.size.x, 2.0)), _c("cream", a))


## Scanlines over a lit screen (every other 2 px row a shade darker).
func _scan(ci: CanvasItem, r: Rect2, a: float) -> void:
	var y := r.position.y
	while y < r.end.y:
		ci.draw_rect(Rect2(Vector2(r.position.x, y), Vector2(r.size.x, 1.0)), _c("void", a))
		y += 3.0
