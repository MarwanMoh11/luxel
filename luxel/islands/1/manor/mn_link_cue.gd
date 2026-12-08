class_name LxMnLinkCue
extends LxToy
## Cause -> effect, drawn (D4I LEGIBLE 2026-12-04; made unmistakable in D4M PUZZLE2 2026-12-05 after blind round 2 still
## missed every one): when a step the player took opens something across the room (often off screen or under the HUD),
## a lit fuse runs from what he did to what opened, lighting the floor as it goes, and the opening lights up when it
## arrives. The opening then KEEPS a soft glow (and, while it is off screen, a pulsing edge badge points at it) until Wick
## has seen it, so the change is waiting where he looks next. The camera never moves (Marwan's rule: it stays on Wick).
## Wordless; drawing, light and sound only: it changes no rule, timer or door (the room's own toys still do that).
## Everything draws on a world layer above the darkness (layer 6, as the gaze and reward overlays), palette colours only.
## Props:
##   from [x, y] or from_id (an interactable: its position; the fuse starts there)
##   path: optional [[x, y], ...] waypoints the fuse follows between from and to (along floors, round walls)
##   to [x, y] or to_id (the thing that opens) and size [w, h] (its outline, centred on `to`; default 32 x 16)
##   trigger: "flag:<story flag>" (fires when it turns true during this visit, never on load), "open:<interactable id>"
##            (when that toy's `opened` turns true), "gone:<interactable id>" (when that toy is removed or hidden) or
##            "is:<interactable id>.<bool property>" (when that property turns true: the Foundry cope's `broken`)
##   delay: optional seconds between the trigger and the fuse (the Foundry: the furnace catches, then its light runs out)
##   while: optional "<interactable id>.<bool property>" that must hold when it fires (r8: the hook holds the lantern)
##   tone: "gold" (default), "ice" (a moon gate) or "coral" (War: something broken)
##   glyph: what the edge badge shows: "door" (default), "chain", "burst"
##   ring: true draws the opening as a ring of radius size.x / 2 instead of an outline box
##   narrate: optional string id said once the opening is on screen (D11 UXBUGS item 9, blind round 7: "A SHORTCUT
##            OPENS." fired with the shortcut off camera; now the words wait for it, the edge badge points meanwhile)

const RUN_SPEED: float = 150.0   # px/s of the fuse
const RUN_MIN: float = 0.8
const RUN_MAX: float = 1.7
const GLOW_S: float = 1.8        # the opening flares after the fuse arrives
const TRAIL_S: float = 2.4       # the fuse's burnt line fades to a dim dotted remnant after arrival
const SEEN_S: float = 0.8        # on screen this long (or Wick close) = seen; the linger then fades
const LINGER_MAX: float = 45.0   # never longer than this
const AGAIN_S: float = 4.0       # the same opening can be shown again after this
const LIGHT_STEP: float = 18.0   # a pool of light on the floor every this many px of the fuse's run

var from_pt: Vector2 = Vector2.ZERO
var to_pt: Vector2 = Vector2.ZERO
var open_size: Vector2 = Vector2(32.0, 16.0)
var trigger: String = ""
var while_cond: String = ""
var tone: String = "gold"
var glyph: String = "door"
var ring_look: bool = false
var fired: int = 0               # times shown this visit (checks read it)
var seen: bool = false           # Wick has seen the opening since the last firing
var _from_id: String = ""
var _to_id: String = ""
var _path: Array[Vector2] = []
var _pts: Array[Vector2] = []
var _len: float = 0.0
var _run_s: float = 1.0
var _t: float = -1.0
var _again: float = 0.0
var _was: bool = false
var _armed: bool = false
var _cue_clock: float = 0.0
var _seen_t: float = 0.0
var _gone_t: float = -1.0        # fading out after `seen`
var _lit_d: float = 0.0          # fuse distance of the last floor light
var _arrived: bool = false
var _pulse_light: float = 0.0
var delay_s: float = 0.0
var _wait: float = -1.0          # counting down to a delayed firing
var narrate_id: String = ""
var said: int = 0                # times the narration was said this visit (checks read it)
var _said: bool = true
var _layer: CanvasLayer = null
var _ov: Node2D = null


func _toy_setup() -> void:
	kind = "mn_link_cue"
	radius = 1.0
	from_pt = LxMapFormat.to_vec2(props.get("from", [pos.x, pos.y]), pos)
	to_pt = LxMapFormat.to_vec2(props.get("to", [pos.x, pos.y]), pos)
	open_size = LxMapFormat.to_vec2(props.get("size", [32, 16]), Vector2(32.0, 16.0))
	_from_id = str(props.get("from_id", "")).strip_edges()
	_to_id = str(props.get("to_id", "")).strip_edges()
	trigger = str(props.get("trigger", "")).strip_edges()
	while_cond = str(props.get("while", "")).strip_edges()
	tone = str(props.get("tone", "gold")).strip_edges()
	glyph = str(props.get("glyph", "door")).strip_edges()
	ring_look = bool(props.get("ring", false))
	narrate_id = str(props.get("narrate", "")).strip_edges()
	said = 0
	_said = true
	delay_s = maxf(0.0, float(props.get("delay", 0.0)))
	_wait = -1.0
	_path.clear()
	for p: Variant in (props.get("path", []) as Array):
		_path.append(LxMapFormat.to_vec2(p, pos))
	_t = -1.0
	_again = 0.0
	_armed = false
	fired = 0
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.name = "GazeOverlay" # capture tools keep world overlays of this name visible
		_layer.layer = 6
		_layer.follow_viewport_enabled = true
		add_child(_layer)
		_ov = Node2D.new()
		_ov.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_layer.add_child(_ov)
		_ov.draw.connect(_draw_cue)


func is_solid() -> bool:
	return false


func blocks_sight() -> bool:
	return false


func get_interact_prompt() -> String:
	return ""


func get_draw_rect() -> Rect2:
	return Rect2()


func is_showing() -> bool:
	return _t >= 0.0


func tick(dt: float) -> void:
	super.tick(dt)
	_cue_clock += dt
	_again = maxf(0.0, _again - dt)
	var now: bool = _state_now()
	if not _armed:
		_armed = true # the first look only records the state: an opening already open on arrival is never shown
		_was = now
	elif now and not _was and _again <= 0.0 and _while_ok():
		if delay_s > 0.0:
			_wait = delay_s
			_again = AGAIN_S + delay_s
		else:
			_fire()
	_was = now
	if _wait >= 0.0:
		_wait -= dt
		if _wait < 0.0:
			_fire()
	if _t >= 0.0:
		_t += dt
		_tick_light(dt)
		_tick_seen(dt)
	if _ov != null:
		_ov.visible = is_visible_in_tree()
		_ov.queue_redraw()


func _fire() -> void:
	if not _from_id.is_empty():
		var f: Object = _find(_from_id)
		if f != null: from_pt = f.get("pos") as Vector2
	if not _to_id.is_empty():
		var o: Object = _find(_to_id)
		if o != null: to_pt = o.get("pos") as Vector2
	_pts.clear()
	_pts.append(from_pt)
	_pts.append_array(_path)
	_pts.append(to_pt)
	_len = 0.0
	for i: int in range(1, _pts.size()):
		_len += _pts[i].distance_to(_pts[i - 1])
	_run_s = clampf(_len / RUN_SPEED, RUN_MIN, RUN_MAX)
	_t = 0.0
	_again = AGAIN_S
	_seen_t = 0.0
	_gone_t = -1.0
	_lit_d = -LIGHT_STEP
	_arrived = false
	_pulse_light = 0.0
	seen = false
	_said = narrate_id.is_empty()
	fired += 1
	if Lx.events != null:
		Lx.events.sfx_requested.emit("prop_chime", from_pt, true)


## The floor lights up under the running fuse; the opening gets a flare on arrival and a slow glow until it is seen.
func _tick_light(dt: float) -> void:
	var dl: Object = LxDarknessLayer.active_instance
	var red: bool = LxHudFx.flash_reduced()
	var run: float = clampf(_t / _run_s, 0.0, 1.0)
	var dist: float = _eased(run) * _len
	if run < 1.0:
		if dist - _lit_d >= LIGHT_STEP and dl != null:
			_lit_d = dist
			dl.call("add_burst_light", _at(dist), 30.0, 0.75 if red else 1.05, 0.75)
		return
	if not _arrived:
		_arrived = true
		if dl != null:
			dl.call("add_burst_light", to_pt, 64.0, 0.9 if red else 1.45, 1.1)
		if Lx.events != null:
			Lx.events.sfx_requested.emit("prop_chime", to_pt, true)
		return
	_pulse_light -= dt
	if _pulse_light <= 0.0 and _gone_t < 0.0 and dl != null:
		_pulse_light = 1.2
		dl.call("add_burst_light", to_pt, 30.0, 0.6, 0.9)


## Seen: the opening on screen for SEEN_S (or Wick within 48 px) after the flare; then the linger fades out.
func _tick_seen(dt: float) -> void:
	if _t < _run_s:
		return
	if _gone_t >= 0.0:
		_gone_t += dt
		if _gone_t >= 0.8: _t = -1.0
		return
	var w: Node2D = Lx.player as Node2D
	if w != null and is_instance_valid(w) and w.global_position.distance_to(to_pt) <= 48.0:
		_seen_t = SEEN_S
	elif _view().grow(-8.0).has_point(to_pt):
		_seen_t += dt
	if not _said and (_seen_t > 0.0) and Lx.events != null: # the words only with the opening in view
		_said = true; said += 1
		Lx.events.narration_requested.emit(narrate_id, "narration", 3.0)
	if (_seen_t >= SEEN_S and _t >= _run_s + GLOW_S) or _t >= LINGER_MAX:
		seen = _seen_t >= SEEN_S
		_gone_t = 0.0


func _view() -> Rect2:
	var vp: Viewport = _ov.get_viewport() if _ov != null else null
	if vp == null:
		return Rect2(to_pt, Vector2.ZERO)
	var inv: Transform2D = vp.get_canvas_transform().affine_inverse()
	return Rect2(inv * Vector2.ZERO, inv.basis_xform(vp.get_visible_rect().size))


func _eased(run: float) -> float:
	return 1.0 - pow(1.0 - run, 2.0)


func _at(dist: float) -> Vector2:
	var left: float = dist
	for i: int in range(1, _pts.size()):
		var seg: float = _pts[i].distance_to(_pts[i - 1])
		if left <= seg or i == _pts.size() - 1:
			return _pts[i - 1].lerp(_pts[i], clampf(left / maxf(seg, 0.001), 0.0, 1.0))
		left -= seg
	return to_pt


func _state_now() -> bool:
	if trigger.begins_with("flag:"):
		return Lx.state != null and bool(Lx.state.story_flags.get(trigger.substr(5), false))
	if trigger.begins_with("open:"):
		var o: Object = _find(trigger.substr(5))
		return o != null and bool(o.get("opened"))
	if trigger.begins_with("is:"):
		var parts: PackedStringArray = trigger.substr(3).split(".", false)
		if parts.size() < 2:
			return false
		var t: Object = _find(parts[0])
		return t != null and bool(t.get(parts[1]))
	if trigger.begins_with("gone:"):
		var g: Object = _find(trigger.substr(5))
		return g == null or (g is CanvasItem and not (g as CanvasItem).visible) or g.get("gone") == true
	return false


func _while_ok() -> bool:
	if while_cond.is_empty():
		return true
	var parts: PackedStringArray = while_cond.split(".", false)
	if parts.size() < 2:
		return true
	var o: Object = _find(parts[0])
	return o != null and bool(o.get(parts[1]))


func _find(iid: String) -> Object:
	if region == null or not is_instance_valid(region) or not region.has_method("get_interactables"):
		return null
	for it: Variant in (region.call("get_interactables") as Array):
		if it is Object and is_instance_valid(it) and str((it as Object).get("id")) == iid:
			return it as Object
	return null


func _acc() -> Color:
	match tone:
		"ice": return PAL["ice"] as Color
		"coral": return PAL["coral"] as Color
	return PAL["gold"] as Color


func _draw_cue() -> void:
	if _t < 0.0 or _ov == null or _pts.size() < 2:
		return
	var red: bool = LxHudFx.flash_reduced()
	var acc: Color = _acc()
	var c_cream: Color = PAL["cream"] as Color
	var c_void: Color = PAL["void"] as Color
	var out: float = 1.0 if _gone_t < 0.0 else clampf(1.0 - _gone_t / 0.8, 0.0, 1.0)
	var run: float = clampf(_t / _run_s, 0.0, 1.0)
	var dist: float = _eased(run) * _len
	# the burnt fuse: a 2 px line (void edge, accent body) behind the head, fading after arrival to a dim dotted remnant
	var after: float = maxf(0.0, _t - _run_s)
	var trail_a: float = (1.0 if run < 1.0 else lerpf(1.0, 0.0, clampf(after / TRAIL_S, 0.0, 1.0))) * out
	var remnant_a: float = 0.45 * out if run >= 1.0 else 0.0
	_draw_fuse(dist, acc, c_void, trail_a, remnant_a, red)
	if run < 1.0:
		_draw_head(_at(dist), acc, c_cream, c_void, red)
	var g: float = _t - _run_s
	if g >= 0.0:
		_draw_opening(g, acc, c_cream, c_void, red, out)
	if run >= 0.35 and not _view().grow(-6.0).has_point(to_pt):
		_draw_edge(acc, c_cream, c_void, out, red)


func _draw_fuse(dist: float, acc: Color, c_void: Color, a: float, remnant: float, red: bool) -> void:
	var walked: float = 0.0
	for i: int in range(1, _pts.size()):
		var p0: Vector2 = _pts[i - 1]
		var p1: Vector2 = _pts[i]
		var seg: float = p0.distance_to(p1)
		if seg < 0.5: continue
		var upto: float = clampf(dist - walked, 0.0, seg)
		if upto <= 0.0: break
		var end: Vector2 = p0.lerp(p1, upto / seg)
		if a > 0.02:
			_line(p0, end, Color(c_void, 0.7 * a), 3.0)
			_line(p0, end, Color(acc, 0.95 * a), 1.0)
		if remnant > 0.02 and a < remnant:
			LxCueFx.dots(_ov, p0, end, acc, remnant, 4.0, 0.0 if red else _cue_clock * 6.0)
		walked += seg


func _line(a: Vector2, b: Vector2, c: Color, w: float) -> void:
	var n: int = maxi(1, int(a.distance_to(b)))
	var off: float = floorf(w * 0.5)
	for k: int in n + 1:
		var p: Vector2 = a.lerp(b, float(k) / float(n)).round()
		_ov.draw_rect(Rect2(p - Vector2(off, off), Vector2(w, w)), c)


## The running spark: a 7 px star with a cream core, a halo of sparks flicking off behind it.
func _draw_head(h0: Vector2, acc: Color, c_cream: Color, c_void: Color, red: bool) -> void:
	var h: Vector2 = h0.round()
	_ov.draw_rect(Rect2(h - Vector2(4.0, 1.0), Vector2(9.0, 3.0)), c_void)
	_ov.draw_rect(Rect2(h - Vector2(1.0, 4.0), Vector2(3.0, 9.0)), c_void)
	_ov.draw_rect(Rect2(h - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), c_void)
	_ov.draw_rect(Rect2(h - Vector2(3.0, 0.0), Vector2(7.0, 1.0)), acc)
	_ov.draw_rect(Rect2(h - Vector2(0.0, 3.0), Vector2(1.0, 7.0)), acc)
	_ov.draw_rect(Rect2(h - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), acc)
	_ov.draw_rect(Rect2(h, Vector2.ONE), c_cream)
	if red: return
	for k: int in 4:
		var ang: float = _cue_clock * 9.0 + float(k) * 1.9
		var r: float = 3.0 + fposmod(_cue_clock * 22.0 + float(k) * 3.0, 4.0)
		_ov.draw_rect(Rect2((h + Vector2(cos(ang), sin(ang)) * r).round(), Vector2.ONE), c_cream if k % 2 == 0 else acc)


## The opening: a flare (2 px outline cream -> accent, a column of light, rising motes, an expanding ring), then a slow
## pulse that waits for Wick to see it.
func _draw_opening(g: float, acc: Color, c_cream: Color, c_void: Color, red: bool, out: float) -> void:
	var r := Rect2((to_pt - open_size * 0.5).round(), open_size.round())
	var flare: float = clampf(1.0 - g / GLOW_S, 0.0, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(_cue_clock * TAU * 0.8)
	var a: float = maxf(flare, 0.45 + 0.35 * pulse) * out
	if red: a *= 0.8
	var c_line: Color = c_cream if g < 0.45 else acc
	if ring_look:
		var rad: float = open_size.x * 0.5
		LxCueFx.ring(_ov, to_pt, rad + 1.0, c_void, 0.6 * a, 2.0)
		LxCueFx.ring(_ov, to_pt, rad, c_line, a, 2.0, 0.0 if red else _cue_clock * 0.6)
	else:
		_ov.draw_rect(r.grow(2.0), Color(c_void, 0.55 * a), false, 1.0)
		_ov.draw_rect(r.grow(1.0), Color(c_line, a), false, 1.0)
		_ov.draw_rect(r, Color(c_line, 0.6 * a), false, 1.0)
	# the column of light and its motes
	var col_h: float = roundf(lerpf(8.0, 26.0, minf(1.0, g * 3.0)) * (0.55 + 0.45 * maxf(flare, pulse)))
	var top: float = r.position.y if not ring_look else to_pt.y - open_size.x * 0.25
	for i: int in range(int(r.size.x) - 2):
		if i % 2 == 1: continue
		var x: float = r.position.x + 1.0 + float(i)
		var hh: float = roundf(col_h * (0.55 + 0.45 * absf(sin(float(i) * 1.7))))
		_ov.draw_rect(Rect2(Vector2(x, top - hh), Vector2(1.0, hh)), Color(acc, (0.30 * flare + 0.14) * out))
	if not red:
		for m: int in 6:
			var mx: float = r.position.x + fposmod(float(m) * 7.3, r.size.x)
			var my: float = top - fposmod(g * 16.0 + float(m) * 5.0, 22.0)
			_ov.draw_rect(Rect2(Vector2(mx, my).round(), Vector2.ONE), Color(c_cream, 0.9 * a))
	# the flare's ring
	if g < 0.9 and not red:
		var k: float = g / 0.9
		LxCueFx.ring(_ov, to_pt, lerpf(6.0, 40.0, k), acc, (1.0 - k) * out, 3.0)


## The opening off screen: a pulsing badge at the view's edge (a void plate, the opening's glyph, a 2 px chevron),
## shown while it waits to be seen.
func _draw_edge(acc: Color, c_cream: Color, c_void: Color, out: float, red: bool) -> void:
	var view: Rect2 = _view()
	if view.size.x <= 1.0:
		return
	var inner: Rect2 = view.grow(-12.0)
	var c: Vector2 = view.get_center()
	var d: Vector2 = to_pt - c
	var s: float = 1.0
	if absf(d.x) > 0.001: s = minf(s, (inner.size.x * 0.5) / absf(d.x))
	if absf(d.y) > 0.001: s = minf(s, (inner.size.y * 0.5) / absf(d.y))
	var p: Vector2 = (c + d * s).round()
	var dn: Vector2 = d.normalized()
	var bob: float = 0.0 if red else roundf(sin(_cue_clock * TAU * 1.2) * 1.5)
	var tip: Vector2 = (p + dn * (4.0 + bob)).round()
	var pulse: float = 0.75 + 0.25 * sin(_cue_clock * TAU * 1.2)
	var a: float = out * (pulse if not red else 0.9)
	# the plate with the glyph of what opened, behind the chevron
	var plate_c: Vector2 = (p - dn * 5.0).round()
	_ov.draw_rect(Rect2(plate_c - Vector2(5.0, 5.0), Vector2(11.0, 11.0)), Color(c_void, 0.85 * out))
	_ov.draw_rect(Rect2(plate_c - Vector2(5.0, 5.0), Vector2(11.0, 11.0)), Color(acc, a), false, 1.0)
	_draw_glyph(plate_c, c_cream, a)
	# a 2 px chevron (two offset 1 px chevrons) with a void edge
	LxCueFx.chevron(_ov, tip + dn.round(), d, c_void, 0.8 * out, 5)
	LxCueFx.chevron(_ov, tip, d, acc, a, 4)
	LxCueFx.chevron(_ov, tip - dn.round(), d, c_cream, a, 3)


func _draw_glyph(c: Vector2, col: Color, a: float) -> void:
	var cc: Color = Color(col, a)
	match glyph:
		"chain":
			for k: int in 3:
				var o: Vector2 = c + Vector2(-3.0 + float(k) * 3.0, -3.0 + float(k) * 3.0)
				_ov.draw_rect(Rect2(o - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), cc, false, 1.0)
		"burst":
			_ov.draw_rect(Rect2(c - Vector2(3.0, 0.0), Vector2(7.0, 1.0)), cc)
			_ov.draw_rect(Rect2(c - Vector2(0.0, 3.0), Vector2(1.0, 7.0)), cc)
			for q: Vector2 in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
				_ov.draw_rect(Rect2(c + q, Vector2.ONE), cc)
		_:
			# a doorway: an arch outline, open (dark) inside
			_ov.draw_rect(Rect2(c + Vector2(-3.0, -2.0), Vector2(1.0, 6.0)), cc)
			_ov.draw_rect(Rect2(c + Vector2(3.0, -2.0), Vector2(1.0, 6.0)), cc)
			_ov.draw_rect(Rect2(c + Vector2(-2.0, -3.0), Vector2(5.0, 1.0)), cc)
			_ov.draw_rect(Rect2(c + Vector2(-1.0, -4.0), Vector2(3.0, 1.0)), cc)
			_ov.draw_rect(Rect2(c + Vector2(-2.0, 4.0), Vector2(6.0, 1.0)), cc)
