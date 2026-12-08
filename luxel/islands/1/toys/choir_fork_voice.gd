class_name LxChoirForkVoice
extends LxToy
## The tuning forks' hum, seen and heard (1:manor_r6; D4I LEGIBLE, blind review 3.2: "the tuning fork's hum window is not
## audible/visible enough"). A fork (a `bell` with look "fork", relay true) that hears song hums for its relay delay and
## then answers; that hum is the room's window. This toy only shows it, wordlessly, and changes no rule or timer:
##   - above the darkness (layer 6): the fork's tines glow and shiver, sound arcs leave its tips, and a cream ring round
##     it closes as the hum runs out (the fork's own countdown ring, lifted out of the dark);
##   - heard: a soft hum when it catches the song, then a pulse every 0.5 s rising in pitch until it answers;
##   - a fork with a `cord` (the loft fork sits under the counterweight cord): the cord trembles while it hums, a run of
##     cream dots along it from the fork to the pull ring's end.
## Props: forks [ids], cords {fork id: [[x, y], ...]} (the trembling cord's points, fork end first),
##   echo {fork id: pull-ring id} (D4M: the hum's countdown shown again on that ring, where Wick acts; the loft fork
##   itself draws under the minimap), rings [pull-ring ids] (D4M: near one, the real input drawn at it instead of the
##   shared E: PULL WITH LANTERN prompt, which those rings switch off with `prompt: ""`).
## D4M PUZZLE2 (blind round 2: "its hum shows no visible pulse or ring", "E: PULL WITH LANTERN unclear"): every hum pulse
## also sends a wide dotted sound ring out from the fork (it reaches out from under the HUD corner) and lifts the dark
## round it. Look only: the forks' relay delays, the cord's hold and the rings' rules are unchanged.

const PULSE_S: float = 0.5
const PULSE_IDS: Array[String] = ["choir_fork_pulse_1", "choir_fork_pulse_2", "choir_fork_pulse_3", "choir_fork_pulse_4",
		"choir_fork_pulse_5", "choir_fork_pulse_6"]

var fork_ids: PackedStringArray = PackedStringArray()
var cords: Dictionary = {}
var hums_heard: int = 0 # hum starts this visit (checks read it)
var _was: Dictionary = {}   # fork id -> humming last tick
var _pulse: Dictionary = {} # fork id -> [pulses played, time into the hum]
var _cue_clock: float = 0.0
var _layer: CanvasLayer = null
var _ov: Node2D = null
var echo: Dictionary = {}       # fork id -> pull ring id
var ring_ids: PackedStringArray = PackedStringArray()
var _waves: Array = []          # [centre, age] of the pulse rings in flight
const WAVE_S: float = 0.8
const WAVE_R: float = 58.0


const SHUT_S: float = 0.5
var _shut_t: Dictionary = {} # fork id -> s left of the ring's "window closed" beat (D6 POLISH)
# D7 PUZZLE3 (his rule 2026-12-06: a puzzle's hint fades for good once its step is solved; blind round 5 C #6: "change
# the cord prompt to PULL CORD while it can accept the input"). Prop solved_by {fork or ring id: door id}: once that door
# stands open, everything this toy draws for the fork or ring fades out over HINT_FADE_S and stays gone (a hum after
# the answer is heard, not drawn); a reload into an open door starts with it gone. While the loft fork hums, its echo
# ring wears a PULL CORD plate. Look only: the forks, the cord and the rings keep their rules.
const HINT_FADE_S: float = 1.0
var solved_by: Dictionary = {} # fork / ring id -> door id
var _hint_a: Dictionary = {}   # fork / ring id -> 1 shown .. 0 gone for good


func _toy_setup() -> void:
	kind = "choir_fork_voice"
	radius = 1.0
	fork_ids = PackedStringArray()
	var raw: Variant = props.get("forks", [])
	if raw is Array:
		for f: Variant in raw as Array: fork_ids.append(str(f))
	cords.clear()
	var rc: Variant = props.get("cords", {})
	if rc is Dictionary:
		for k: Variant in (rc as Dictionary).keys():
			var pts: Array[Vector2] = []
			for p: Variant in ((rc as Dictionary)[k] as Array):
				pts.append(LxMapFormat.to_vec2(p, Vector2.ZERO))
			cords[str(k)] = pts
	_was.clear()
	_pulse.clear()
	hums_heard = 0
	echo.clear()
	var re: Variant = props.get("echo", {})
	if re is Dictionary:
		for k2: Variant in (re as Dictionary).keys(): echo[str(k2)] = str((re as Dictionary)[k2])
	ring_ids = PackedStringArray()
	var rr: Variant = props.get("rings", [])
	if rr is Array:
		for r: Variant in rr as Array: ring_ids.append(str(r))
	_waves.clear()
	solved_by.clear()
	_hint_a.clear()
	var sb: Variant = props.get("solved_by", {})
	if sb is Dictionary:
		for k3: Variant in (sb as Dictionary).keys(): solved_by[str(k3)] = str((sb as Dictionary)[k3])
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.name = "GazeOverlay" # capture tools keep world overlays of this name visible
		_layer.layer = 6
		_layer.follow_viewport_enabled = true
		add_child(_layer)
		_ov = Node2D.new()
		_ov.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_layer.add_child(_ov)
		_ov.draw.connect(_draw_hums)


func is_solid() -> bool:
	return false


func blocks_sight() -> bool:
	return false


func get_interact_prompt() -> String:
	return ""


func get_draw_rect() -> Rect2:
	return Rect2()


## 0..1 of a fork's hum left (1 = just caught the song), or -1 while it is quiet.
func hum_left(fork: Object) -> float:
	if fork == null:
		return -1.0
	var left: float = float(fork.get("_relay_delay"))
	var total: float = float(fork.get("relay_delay_s"))
	if left <= 0.0 or total < 0.5:
		return -1.0
	return clampf(left / total, 0.0, 1.0)


## 0..1: how much of the fork's / ring's cues still show (1 until its step is solved, then fading to 0 for good).
func hint_alpha(iid: String) -> float:
	return float(_hint_a.get(iid, 1.0))


func _step_solved(iid: String) -> bool:
	if not solved_by.has(iid):
		return false
	var d: Object = _find(str(solved_by[iid]))
	return d != null and bool(d.get("opened"))


func _tick_hints(dt: float) -> void:
	for iid: Variant in solved_by.keys():
		var k: String = str(iid)
		var done: bool = _step_solved(k)
		if not _hint_a.has(k):
			_hint_a[k] = 0.0 if done else 1.0
		elif done:
			_hint_a[k] = maxf(0.0, float(_hint_a[k]) - dt / HINT_FADE_S)


func tick(dt: float) -> void:
	super.tick(dt)
	_cue_clock += dt
	_tick_hints(dt)
	for fid: String in fork_ids:
		var f: Object = _find(fid)
		var k: float = hum_left(f)
		var now: bool = k >= 0.0
		if now and not bool(_was.get(fid, false)):
			hums_heard += 1
			_pulse[fid] = [0, 0.0]
			_sfx("choir_fork_hum", f.get("pos") as Vector2)
			if not _step_solved(fid):
				_wave(f.get("pos") as Vector2)
		elif not now and bool(_was.get(fid, false)):
			_shut_t[fid] = SHUT_S # D6 POLISH: the window's close gets its own beat on the ring
		elif now:
			var st: Array = _pulse.get(fid, [0, 0.0]) as Array
			st[1] = float(st[1]) + dt
			if float(st[1]) >= float(int(st[0]) + 1) * PULSE_S:
				_sfx(PULSE_IDS[mini(int(st[0]), PULSE_IDS.size() - 1)], f.get("pos") as Vector2)
				if not _step_solved(fid):
					_wave(f.get("pos") as Vector2)
				st[0] = int(st[0]) + 1
			_pulse[fid] = st
		_was[fid] = now
	for sk: Variant in _shut_t.keys():
		_shut_t[sk] = float(_shut_t[sk]) - dt
		if float(_shut_t[sk]) <= 0.0:
			_shut_t.erase(sk)
	for w: Array in _waves:
		w[1] = float(w[1]) + dt
	_waves = _waves.filter(func(w: Array) -> bool: return float(w[1]) < WAVE_S)
	if _ov != null:
		_ov.visible = is_visible_in_tree()
		_ov.queue_redraw()


## A hum pulse: a sound ring leaves the fork's tips and the dark lifts round it for a moment.
func _wave(at: Vector2) -> void:
	_waves.append([at + Vector2(0.0, -24.0), 0.0])
	var dl: Object = LxDarknessLayer.active_instance
	if dl != null:
		dl.call("add_burst_light", at + Vector2(0.0, -16.0), 34.0, 0.7 if LxHudFx.flash_reduced() else 0.95, 0.45)


func _sfx(sid: String, at: Vector2) -> void:
	if Lx.events != null:
		Lx.events.sfx_requested.emit(sid, at, true)


func _find(iid: String) -> Object:
	if region == null or not is_instance_valid(region) or not region.has_method("get_interactables"):
		return null
	for it: Variant in (region.call("get_interactables") as Array):
		if it is Object and is_instance_valid(it) and str((it as Object).get("id")) == iid:
			return it as Object
	return null


func _draw_hums() -> void:
	if _ov == null:
		return
	var red: bool = LxHudFx.flash_reduced()
	var c_cream: Color = PAL["cream"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_void: Color = PAL["void"] as Color
	for fid: String in fork_ids:
		var f: Object = _find(fid)
		var k: float = hum_left(f)
		var fa: float = hint_alpha(fid)
		if fa <= 0.0:
			continue
		if k < 0.0:
			if f != null and echo.has(fid):
				_draw_echo_idle(_find(str(echo[fid])), fid, fa)
			continue
		if _step_solved(fid):
			continue # a hum after the answer: heard, not drawn
		var o: Vector2 = (f.get("pos") as Vector2).round()
		var wob: float = 0.0 if red else (1.0 if int(floorf(_cue_clock * 30.0)) % 2 == 0 else -1.0)
		# the tines lit and shivering (the fork's own tines are at x -4 and +2, y -33..-16)
		for side: int in [-1, 1]:
			var tx: float = o.x + (-4.0 if side < 0 else 3.0) - wob * float(side)
			_ov.draw_rect(Rect2(Vector2(tx - 1.0, o.y - 33.0), Vector2(3.0, 18.0)), Color(c_void, 0.5))
			_ov.draw_rect(Rect2(Vector2(tx, o.y - 33.0), Vector2(1.0, 17.0)), c_gold)
			_ov.draw_rect(Rect2(Vector2(tx, o.y - 33.0), Vector2(1.0, 2.0)), c_cream)
		# sound arcs leaving the tips, faster as the hum runs out
		if not red:
			for j: int in 2:
				var ph: float = fposmod(_cue_clock * lerpf(2.6, 1.4, k) + float(j) * 0.5, 1.0)
				var r: float = 6.0 + ph * 9.0
				var a: Color = Color(c_cream, (1.0 - ph) * 0.9)
				_ov.draw_arc(o + Vector2(0.0, -29.0), r, -PI * 0.9, -PI * 0.62, 5, a, 1.0)
				_ov.draw_arc(o + Vector2(0.0, -29.0), r, -PI * 0.38, -PI * 0.1, 5, a, 1.0)
		# the countdown ring closing round it (cream: "now")
		var cr: float = roundf(lerpf(14.0, 19.0, k))
		_ov.draw_arc(o + Vector2(0.0, -17.0), cr + 1.0, -PI * 0.5, -PI * 0.5 + TAU * k, 28, Color(c_void, 0.6), 1.0)
		_ov.draw_arc(o + Vector2(0.0, -17.0), cr, -PI * 0.5, -PI * 0.5 + TAU * k, 28, c_cream, 1.0)
		# the cord it sits under trembles, fork end to pull-ring end
		var pts: Array = cords.get(fid, []) as Array
		if pts.size() >= 2:
			_draw_cord(pts, red, k)
			_draw_cord_bead(pts, fid, red)
		if echo.has(fid):
			_draw_echo(_find(str(echo[fid])), k, red)
	_draw_waves(red)
	_draw_ring_hints(red)


## The pulse rings: dotted, 2 px, cream fading to gold, out to WAVE_R (a still half-size ring with flashes reduced).
func _draw_waves(red: bool) -> void:
	for w: Array in _waves:
		var t: float = float(w[1]) / WAVE_S
		var c: Vector2 = w[0] as Vector2
		var r: float = lerpf(8.0, WAVE_R * (0.5 if red else 1.0), t)
		var col: Color = (PAL["cream"] if t < 0.4 else PAL["gold"]) as Color
		LxCueFx.ring(_ov, c, r + 1.0, PAL["void"] as Color, 0.45 * (1.0 - t), 3.0)
		LxCueFx.ring(_ov, c, r, col, 0.95 * (1.0 - t), 3.0)


## The loft fork's hum shown again on the cord's pull ring, where Wick stands: the ring shivers gold and the same
## countdown closes round it (2 px, cream), so "now" reads at the ring and not only under the HUD corner.
func _draw_echo(ring: Object, k: float, red: bool) -> void:
	if ring == null:
		return
	var c: Vector2 = (ring.get("pos") as Vector2).round() + Vector2(0.5, 0.5)
	var shiver: float = 0.0 if red else (1.0 if int(floorf(_cue_clock * 30.0)) % 2 == 0 else 0.0)
	_ov.draw_arc(c + Vector2(shiver, 0.0), 6.0, 0.0, TAU, 20, Color(PAL["gold"] as Color, 0.9), 1.0)
	# D6 (blind round 4, item 7: "how much time is left"): a bold 3 px window that drains clockwise, gold, cream at its
	# head, coral in its last fifth, on a void track, so "now, and for this long" reads at 1x where Wick acts.
	# D6 POLISH (Codex r2: "the last sliver of the cord ring gets lost in the sparks"): the outward gold sparks fade out
	# as the window drains and stop in its last fifth; there the track's rim blinks coral and the sliver never thins
	# below 30 degrees, so the close reads at 1x in motion; the close itself flashes (_draw_echo_idle).
	var last: bool = k < 0.2
	_ov.draw_arc(c, 12.0, 0.0, TAU, 36, Color(PAL["void"] as Color, 0.85), 6.0)
	if last and (red or fposmod(_cue_clock, 0.24) < 0.14):
		_ov.draw_arc(c, 15.5, 0.0, TAU, 36, PAL["coral"] as Color, 1.0)
	var wc: Color = (PAL["coral"] if last else PAL["gold"]) as Color
	var sweep: float = maxf(TAU * k, deg_to_rad(30.0))
	_ov.draw_arc(c, 12.0, -PI * 0.5, -PI * 0.5 + sweep, maxi(4, int(36.0 * sweep / TAU)), wc, 4.0)
	var head: Vector2 = c + Vector2(cos(-PI * 0.5 + sweep), sin(-PI * 0.5 + sweep)) * 12.0
	_ov.draw_rect(Rect2(head.round() - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), PAL["void"] as Color)
	_ov.draw_rect(Rect2(head.round() - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), PAL["cream"] as Color)
	_draw_pull_plate(c)
	if not red and not last:
		var spark_a: float = clampf((k - 0.2) / 0.25, 0.0, 1.0) * 0.8
		for j: int in 2:
			var ph: float = fposmod(_cue_clock * lerpf(2.6, 1.4, k) + float(j) * 0.5, 1.0)
			LxCueFx.ring(_ov, c, 17.0 + ph * 8.0, PAL["gold"] as Color, (1.0 - ph) * spark_a, 3.0)


## D6: the ring with its fork quiet and Wick near: an empty, dim stone track where the window will run (the rule shown
## before the answer: the ring is "closed" until the fork hums).
func _draw_echo_idle(ring: Object, fid: String = "", fa: float = 1.0) -> void:
	if ring == null or not bool(ring.get("active")) or bool(ring.get("_was_triggered")):
		return
	var st: float = float(_shut_t.get(fid, 0.0))
	if st > 0.0 and not _step_solved(fid): # the window just closed: a bold coral ring snaps shut onto the ring, then the track goes dim
		var q: float = st / SHUT_S
		var cc: Vector2 = (ring.get("pos") as Vector2).round() + Vector2(0.5, 0.5)
		var rr: float = roundf(lerpf(7.0, 13.0, q))
		_ov.draw_arc(cc, rr, 0.0, TAU, 32, Color(PAL["void"] as Color, 0.8 * q), 6.0)
		_ov.draw_arc(cc, rr, 0.0, TAU, 32, Color(PAL["coral"] as Color, q), 3.0)
	var w: Node2D = Lx.player as Node2D
	if w == null or not is_instance_valid(w):
		return
	var rp: Vector2 = ring.get("pos") as Vector2
	var d: float = w.global_position.distance_to(rp)
	if d > 96.0:
		return
	var a: float = clampf((96.0 - d) / 32.0, 0.0, 1.0) * fa
	if a <= 0.0:
		return
	var c: Vector2 = rp.round() + Vector2(0.5, 0.5)
	_ov.draw_arc(c, 12.0, 0.0, TAU, 36, Color(PAL["void"] as Color, 0.6 * a), 5.0)
	LxCueFx.ring(_ov, c, 12.0, PAL["stone"] as Color, 0.7 * a, 3.0)


## D6 (blind round 4, item 7: "run the fork's pulse down the cord into the pull ring"): each hum pulse sends a bright
## bead from the fork down the cord to the ring end, where it lands with a small ring: fork hum -> this ring, now.
func _draw_cord_bead(pts: Array, fid: String, _red: bool) -> void:
	var st: Array = _pulse.get(fid, [0, 0.0]) as Array
	var u: float = fposmod(float(st[1]), PULSE_S) / (PULSE_S * 0.8)
	var total: float = 0.0
	for i: int in range(1, pts.size()):
		total += (pts[i - 1] as Vector2).distance_to(pts[i] as Vector2)
	if total < 1.0:
		return
	if u >= 1.0:
		var end_p: Vector2 = pts[pts.size() - 1] as Vector2
		var lu: float = clampf((u - 1.0) / 0.25, 0.0, 1.0)
		LxCueFx.ring(_ov, end_p.round(), lerpf(3.0, 9.0, lu), PAL["cream"] as Color, 1.0 - lu, 2.0)
		return
	for trail: int in range(3):
		var at: float = maxf(0.0, u * total - float(trail) * 4.0)
		var p: Vector2 = _along(pts, at).round()
		var sz: float = 3.0 if trail == 0 else 1.0
		if trail == 0:
			_ov.draw_rect(Rect2(p - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), Color(PAL["void"] as Color, 0.7))
		_ov.draw_rect(Rect2(p - Vector2(floorf(sz * 0.5), floorf(sz * 0.5)), Vector2(sz, sz)), (PAL["cream"] if trail == 0 else PAL["gold"]) as Color)


func _along(pts: Array, dist: float) -> Vector2:
	var left: float = dist
	for i: int in range(1, pts.size()):
		var a: Vector2 = pts[i - 1] as Vector2
		var b: Vector2 = pts[i] as Vector2
		var seg: float = a.distance_to(b)
		if left <= seg:
			return a.lerp(b, left / maxf(seg, 0.001))
		left -= seg
	return pts[pts.size() - 1] as Vector2


## Near one of `rings` with nothing pulled yet: the real input at the ring (wordless; the shared prompt said E: PULL
## WITH LANTERN though E does nothing). Lantern in hand: the throw button and a dotted throw line from Wick through
## the ring and on. Lantern out: the same button again (call it back) and a chevron from the ring back to Wick.
func _draw_ring_hints(red: bool) -> void:
	var w: Node2D = Lx.player as Node2D
	if w == null or not is_instance_valid(w):
		return
	var wp: Vector2 = w.global_position
	var lantern: Object = w.get("lantern") as Object
	var out: bool = lantern != null and is_instance_valid(lantern) and lantern.has_method("is_lure_active") and bool(lantern.call("is_lure_active"))
	for rid: String in ring_ids:
		var ring: Object = _find(rid)
		if ring == null or not bool(ring.get("active")):
			continue
		var ra: float = hint_alpha(rid)
		if ra <= 0.0:
			continue
		var rp: Vector2 = ring.get("pos") as Vector2
		if bool(ring.get("_was_triggered")) or float(ring.get("pull_dist")) > 2.0:
			continue
		var d: float = wp.distance_to(rp)
		if d > 56.0 or d < 6.0:
			continue
		var a: float = clampf((56.0 - d) / 16.0, 0.0, 1.0) * ra
		var dir: Vector2 = (rp - wp).normalized()
		var hooked: bool = bool(ring.get("_hooked"))
		if not out:
			LxCueFx.dots(_ov, wp + dir * 8.0, rp + dir * 22.0, PAL["gold"] as Color, 0.75 * a, 4.0, 0.0 if red else _cue_clock * 8.0)
			LxCueFx.ring(_ov, rp, 5.0, PAL["cream"] as Color, 0.8 * a, 3.0)
		elif hooked or lantern.get("pos") is Vector2 and (lantern.get("pos") as Vector2).distance_to(rp) < 40.0:
			LxCueFx.chevron(_ov, (rp - dir * 12.0).round(), -dir, PAL["cream"] as Color, a, 3)
			LxCueFx.chevron(_ov, (rp - dir * 18.0).round(), -dir, PAL["gold"] as Color, 0.8 * a, 3)
		else:
			continue
		LxIsland1TutorialGlyphs.draw_pixel_mouse(_ov, (rp + Vector2(0.0, -15.0)).round(), true, a, _cue_clock, red)


func _draw_cord(pts: Array, red: bool, k: float) -> void:
	var c_cream: Color = PAL["cream"] as Color
	var total: float = 0.0
	for i: int in range(1, pts.size()):
		total += (pts[i - 1] as Vector2).distance_to(pts[i] as Vector2)
	var head: float = fposmod(_cue_clock * 90.0, 24.0) if not red else 0.0
	var along: float = 0.0
	for i: int in range(1, pts.size()):
		var a: Vector2 = pts[i - 1] as Vector2
		var b: Vector2 = pts[i] as Vector2
		var seg: float = a.distance_to(b)
		var s: float = fposmod(head - along, 6.0)
		while s < seg:
			var p: Vector2 = a.lerp(b, s / seg)
			var n: Vector2 = (b - a).orthogonal().normalized()
			var off: float = 0.0 if red else (1.0 if int(floorf(_cue_clock * 24.0 + (along + s) * 0.3)) % 2 == 0 else 0.0)
			var fade: float = lerpf(0.95, 0.55, (along + s) / maxf(1.0, total)) * (0.6 + 0.4 * k)
			LxCueFx.px(_ov, (p + n * off).round(), c_cream, fade)
			s += 6.0
		along += seg


## D7 PUZZLE3 (blind round 5 C #6): while the window is open the ring is named: a PULL CORD plate above it (over the
## input glyph the ring hints draw at -15), in the window's gold, so the fork's hum and the cord read as one action.
func _draw_pull_plate(c: Vector2) -> void:
	var txt: String = LxStrings.text("ISL1_R6_PULL_CORD")
	if txt.is_empty():
		return
	var w: float = float(LxPixelFont.width(txt, 1)) + 6.0
	var r := Rect2((c + Vector2(-w * 0.5, -38.0)).round(), Vector2(w, 11.0))
	LxPixelFont.draw_panel(_ov, r, "night", "gold", "void")
	LxPixelFont.draw_centered(_ov, txt, roundf(r.get_center().x), r.position.y + 3.0, PAL["cream"] as Color, 1)
