class_name LxCfBellCart
extends LxBell
## The Sunken Foundry's gantry bell carts (1:cliff_foundry): a bell hanging from a wheeled frame that runs on a rail set
## in the floor. Kind stays "bell" (rings, relays and gate cues work as for any bell); it is also a push block that only
## moves along its rail (hold interact to grab, tap to ring). Its song starts from where the cart stands.
## Props (on top of LxBell's): rail [[x,y], ...] (axis-aligned polyline of cart centres), home [x,y] (optional cradle:
## once the cart reaches it, it stays and is remembered; anywhere else the cart is back at its start next load).

const SHEET_PATH: String = "res://luxel/art/props/foundry.json"
const ON_RAIL_TOL: float = 0.6
const HOME_TOL: float = 2.0

var rail: Array[Vector2] = []
var home: Vector2 = Vector2.INF
var origin_pos: Vector2 = Vector2.ZERO
var _sheet: LxSpriteSheet = null
var _roll_t: float = 0.0
var _lean: float = 0.0      # the hanging bell's lag behind the rolling cart (px), a damped pendulum; look only
var _lean_v: float = 0.0
var _last_pos: Vector2 = Vector2.ZERO
var _mark_layer: CanvasLayer = null # D4M PUZZLE2: the tone's emblem drawn above the dark (look only)
var _mark: Node2D = null
var _mark_clock: float = 0.0
# D6 (blind round 4, item 7: "add visible rail stops and matching crests on the bell and its receiver; make an
# out-of-range ring peter out visibly before the receiver"). Look only: rails, songs and rules unchanged.
var _reach: Dictionary = {}       # receiver instance id -> point the song gets to on the line to it (== its pos: reached)
var _reach_at: Vector2 = Vector2.INF
var _reach_cd: float = 0.0
var _short_t: float = 0.0         # a ring just went out: unreached receivers show where it fell short
var _was_swing: float = 0.0
const SHORT_S: float = 1.3
# D7 PUZZLE3 (his rule 2026-12-06, "a puzzle's hint ... fades for good once that step is solved"): once nothing this
# cart's song can change is left in the room (War: every clay cope and core burst; Dawn: every mould blazing for good),
# its above-dark marks (emblem, bell rim, rail stops, cradle plate, crests) fade out over HINT_FADE_S and stay gone. A
# reload into a solved room starts with them gone. Look only.
const HINT_FADE_S: float = 1.0
var hint_a: float = -1.0 # 1 = shown, 0 = gone for good; -1 = not decided yet (first tick)


func _toy_setup() -> void:
	super._toy_setup()
	kind = "bell"
	size = Vector2(16.0, 16.0)
	radius = 12.0
	rail.clear()
	for p_v: Variant in (props.get("rail", []) as Array):
		var p: Vector2 = LxMapFormat.to_vec2(p_v, Vector2.INF)
		if p.is_finite():
			rail.append(p)
	home = LxMapFormat.to_vec2(props.get("home", null), Vector2.INF) if props.has("home") else Vector2.INF
	origin_pos = pos
	_last_pos = pos
	_sheet = LxSpriteSheet.load_sheet(SHEET_PATH)
	z_index = 0
	if _mark_layer == null:
		_mark_layer = CanvasLayer.new()
		_mark_layer.name = "GazeOverlay" # capture tools keep world overlays of this name visible
		_mark_layer.layer = 6
		_mark_layer.follow_viewport_enabled = true
		add_child(_mark_layer)
		_mark = Node2D.new()
		_mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_mark_layer.add_child(_mark)
		_mark.draw.connect(_draw_mark)


func at_home() -> bool:
	return home.is_finite() and pos.distance_to(home) <= HOME_TOL


func on_rail(p: Vector2) -> bool:
	if rail.size() < 2:
		return true
	for i: int in range(rail.size() - 1):
		var a: Vector2 = rail[i]
		var b: Vector2 = rail[i + 1]
		if absf(a.x - b.x) < 0.01:
			if absf(p.x - a.x) <= ON_RAIL_TOL and p.y >= minf(a.y, b.y) - ON_RAIL_TOL and p.y <= maxf(a.y, b.y) + ON_RAIL_TOL:
				return true
		elif absf(a.y - b.y) < 0.01:
			if absf(p.y - a.y) <= ON_RAIL_TOL and p.x >= minf(a.x, b.x) - ON_RAIL_TOL and p.x <= maxf(a.x, b.x) + ON_RAIL_TOL:
				return true
	return false


# --- push block contract (LxWickGrab) ---------------------------------------------------------------------------

func is_movable() -> bool:
	return active and not at_home()


func is_solid() -> bool:
	return active


func blocks_sight() -> bool:
	return active


func get_solid_rect() -> Rect2:
	return Rect2(pos - size * 0.5, size) if active else Rect2()


## Off the rail (or out of the cradle) the move is refused: a rect that overlaps every wall.
func get_push_rect_at(target_pos: Vector2) -> Rect2:
	if not on_rail(target_pos):
		return Rect2(target_pos - Vector2(2048.0, 2048.0), Vector2(4096.0, 4096.0))
	var inset := Vector2(size.x - 2.0, size.y - 2.0)
	return Rect2(target_pos - inset * 0.5, inset)


## Tap to ring, hold to grab and roll (LxWickGrab): the prompt says both, since the cart is the room's verb. In its
## cradle the cart can only ring.
func get_interact_prompt() -> String:
	if not active:
		return ""
	return "PROMPT_RING_BELL" if at_home() else "PROMPT_CF_CART"


func move_to(new_pos: Vector2) -> void:
	var was_home: bool = at_home()
	var dist: float = pos.distance_to(new_pos)
	pos = new_pos
	position = new_pos.round()
	queue_redraw()
	LxWorldJuice.rolled(self, pos + Vector2(0.0, 6.0), dist)   # D4B E4: wheel knocks and rail dust as it rolls
	if not was_home and at_home() and dist <= 12.0: LxWorldJuice.settled(pos + Vector2(0.0, 6.0))


func reset_toy() -> void:
	super.reset_toy()
	if not at_home():
		move_to(origin_pos)


func save_state() -> Dictionary:
	var d: Dictionary = super.save_state()
	if at_home():
		d["pos"] = [pos.x, pos.y]
	return d


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	if d.has("pos"):
		var p: Vector2 = LxMapFormat.to_vec2(d["pos"], Vector2.INF)
		if p.is_finite() and on_rail(p):
			move_to(p)


func tick(dt: float) -> void:
	super.tick(dt)
	var moved: Vector2 = pos - _last_pos
	if moved.length_squared() > 0.01:
		_roll_t += moved.length()
		_last_pos = pos
		# the bell trails the cart: a push the other way, then it swings back and settles
		if dt > 0.0:
			_lean_v -= clampf(moved.x / dt, -60.0, 60.0) * 0.9 * dt
		queue_redraw()
	_mark_clock += dt
	_reach_cd -= dt
	if _reach_cd <= 0.0 or pos.distance_to(_reach_at) > 1.0:
		_reach_cd = 0.25
		_reach_at = pos
		_compute_reach()
	if _swing_t > _was_swing + 0.3:
		_short_t = SHORT_S
	_was_swing = _swing_t
	_short_t = maxf(0.0, _short_t - dt)
	var solved: bool = job_done()
	if hint_a < 0.0:
		hint_a = 0.0 if solved else 1.0
	elif solved:
		hint_a = maxf(0.0, hint_a - dt / HINT_FADE_S)
	if _mark != null:
		_mark.modulate.a = hint_a
		_mark.visible = is_visible_in_tree() and active and hint_a > 0.0
		if _mark.visible:
			_mark.queue_redraw()
	if absf(_lean) > 0.05 or absf(_lean_v) > 0.05:
		_lean_v += (-_lean * 38.0 - _lean_v * 2.6) * dt
		_lean = clampf(_lean + _lean_v * dt, -2.5, 2.5)
		queue_redraw()


# --- look ---------------------------------------------------------------------------------------------------

func _draw() -> void:
	if _sheet == null:
		super._draw()
		return
	var c_void: Color = PAL["void"] as Color
	draw_rect(Rect2(Vector2(-9.0, 5.0), Vector2(18.0, 3.0)), Color(c_void, 0.0 if LxGrounding.is_grounded(self) else 0.34)) # D5_GROUNDED
	# the bogie and its four wheels turn as it rolls (two frames)
	var wheel: int = int(floorf(_roll_t / 3.0)) % 2
	_sheet.draw_prop(self, Vector2(0.0, 8.0), "cart_frame", 0.0, Color.WHITE, wheel)
	var trip: Array[Color] = LxToyDraw.color_triplet(tone)
	var swing: float = 0.0 if (LxHudFx.flash_reduced() or _swing_t <= 0.0) else roundf(sin(_swing_t * 22.0) * 2.0 * (_swing_t / 0.85))
	swing = clampf(swing + roundf(_lean), -3.0, 3.0)
	_draw_bell(Vector2(swing, -9.0), trip, c_void)
	_draw_signal_pulses()


## The bell under the crossbeam: a dark outline, its tone's three colours, a lit shoulder; a cream glint while it sings.
func _draw_bell(at: Vector2, trip: Array[Color], c_void: Color) -> void:
	var bx: float = at.x
	var by: float = at.y
	draw_rect(Rect2(bx - 1.0, by - 4.0, 2.0, 2.0), c_void)          # crown loop
	draw_rect(Rect2(bx - 3.0, by - 3.0, 6.0, 3.0), c_void)
	draw_rect(Rect2(bx - 4.0, by - 1.0, 8.0, 6.0), c_void)
	draw_rect(Rect2(bx - 5.0, by + 4.0, 10.0, 3.0), c_void)
	draw_rect(Rect2(bx - 2.0, by - 2.0, 4.0, 2.0), trip[1])
	draw_rect(Rect2(bx - 3.0, by, 6.0, 5.0), trip[0])
	draw_rect(Rect2(bx - 4.0, by + 4.0, 8.0, 2.0), trip[1])
	draw_rect(Rect2(bx - 2.0, by - 1.0, 2.0, 6.0), trip[1])
	draw_rect(Rect2(bx - 2.0, by - 1.0, 1.0, 4.0), trip[2])
	draw_rect(Rect2(bx - 1.0, by + 6.0, 2.0, 1.0), PAL["night"] as Color)   # clapper
	if _swing_t > 0.45 and not LxHudFx.flash_reduced():
		draw_rect(Rect2(bx + 2.0, by, 1.0, 1.0), PAL["cream"] as Color)
	if _tink_t > 0.0:
		draw_rect(Rect2(bx - 1.0, by + 1.0, 2.0, 2.0), PAL["cream"] as Color)


## D4M PUZZLE2 (blind round 2: "the War and Dawn carts look alike"): each cart flies its tone's emblem above the dark on
## the gantry's crown, two different shapes in two different colours: War a coral swallowtail banner with its jagged
## chevron, Dawn a gold sun disc with eight rays; and the hanging bell gets a 1 px rim in its tone. Brighter while it
## sings. Look only: rings, rails and songs unchanged.
func _draw_mark() -> void:
	if _mark == null or not active:
		return
	var red: bool = LxHudFx.flash_reduced()
	var c_void: Color = PAL["void"] as Color
	var c_cream: Color = PAL["cream"] as Color
	var singing: bool = _swing_t > 0.0
	var o: Vector2 = pos.round()
	var trip: Array[Color] = LxToyDraw.color_triplet(tone)
	var a: float = 1.0 if (singing or red) else 0.82 + 0.18 * sin(_mark_clock * 2.2)
	# the bell's rim, one px outside its silhouette (crown, shoulder, waist, lip), in its tone's mid colour
	var swing: float = clampf(roundf(_lean), -3.0, 3.0)
	var b: Vector2 = o + Vector2(swing, -9.0)
	var rim := Color(trip[1], 0.9 * a)
	for r: Rect2 in [Rect2(-2, -5, 4, 1), Rect2(-4, -4, 1, 1), Rect2(3, -4, 1, 1), Rect2(-5, -2, 1, 6), Rect2(4, -2, 1, 6),
			Rect2(-6, 4, 1, 3), Rect2(5, 4, 1, 3), Rect2(-5, 7, 10, 1)]:
		_mark.draw_rect(Rect2(b + r.position, r.size), rim)
	_draw_rail_stops(trip, c_void)
	_draw_receivers(trip, c_void, red)
	# the emblem on its pole above the gantry's crossbeam
	var top: Vector2 = o + Vector2(0.0, -27.0)
	_mark.draw_rect(Rect2(o + Vector2(0.0, -21.0), Vector2(1.0, 2.0)), Color(PAL["night"] as Color, a))
	if tone == "war":
		_draw_war_banner(top, trip, c_void, c_cream, a, singing, red)
	else:
		_draw_dawn_sun(top, trip, c_void, c_cream, a, singing, red)


func _draw_war_banner(c: Vector2, trip: Array[Color], c_void: Color, c_cream: Color, a: float, singing: bool, _red: bool) -> void:
	# void plate, a stone staff, then a coral swallowtail banner 9 x 7 with a centred notch
	_mark.draw_rect(Rect2(c + Vector2(-6.0, -6.0), Vector2(13.0, 12.0)), Color(c_void, 0.85 * a))
	_mark.draw_rect(Rect2(c + Vector2(-5.0, -5.0), Vector2(11.0, 1.0)), Color(PAL["stone"] as Color, a))  # staff
	_mark.draw_rect(Rect2(c + Vector2(-4.0, -4.0), Vector2(9.0, 5.0)), Color(trip[1], a))
	_mark.draw_rect(Rect2(c + Vector2(-4.0, 1.0), Vector2(4.0, 1.0)), Color(trip[1], a))               # tails, row 1
	_mark.draw_rect(Rect2(c + Vector2(1.0, 1.0), Vector2(4.0, 1.0)), Color(trip[1], a))
	_mark.draw_rect(Rect2(c + Vector2(-4.0, 2.0), Vector2(3.0, 1.0)), Color(trip[1], a))               # tails, row 2
	_mark.draw_rect(Rect2(c + Vector2(2.0, 2.0), Vector2(3.0, 1.0)), Color(trip[1], a))
	_mark.draw_rect(Rect2(c + Vector2(-4.0, -4.0), Vector2(1.0, 7.0)), Color(trip[0], a))             # shaded hoist
	# the jagged War chevron on it
	var ch: Color = Color(c_cream if singing else trip[2], a)
	for d: Vector2 in [Vector2(-2, -1), Vector2(-1, -2), Vector2(0, -3), Vector2(1, -2), Vector2(2, -1), Vector2(0, -1)]:
		_mark.draw_rect(Rect2(c + d, Vector2.ONE), ch)


func _draw_dawn_sun(c: Vector2, trip: Array[Color], c_void: Color, c_cream: Color, a: float, singing: bool, red: bool) -> void:
	var turn: float = 0.0 if red else _mark_clock * (2.4 if singing else 0.6)
	# void halo, a 5 px gold disc with a cream core, eight 2 px rays turning slowly
	_mark.draw_rect(Rect2(c + Vector2(-5.0, -5.0), Vector2(11.0, 11.0)), Color(c_void, 0.6 * a))
	for k: int in 8:
		var ang: float = turn + TAU * float(k) / 8.0
		var d: Vector2 = Vector2(cos(ang), sin(ang))
		_mark.draw_rect(Rect2((c + d * 4.0).round(), Vector2.ONE), Color(trip[1], a))
		_mark.draw_rect(Rect2((c + d * 5.0).round(), Vector2.ONE), Color(trip[2] if k % 2 == 0 else trip[1], a))
	_mark.draw_rect(Rect2(c + Vector2(-2.0, -1.0), Vector2(5.0, 3.0)), Color(trip[1], a))
	_mark.draw_rect(Rect2(c + Vector2(-1.0, -2.0), Vector2(3.0, 5.0)), Color(trip[1], a))
	_mark.draw_rect(Rect2(c + Vector2(-1.0, -1.0), Vector2(2.0, 2.0)), Color(c_cream if singing else trip[2], a))


## D7 PUZZLE3: this cart's step is solved for good: no clay left for War to burst, no cold mould left for Dawn (a mould
## blazes only once the furnace has caught, and then for good). A War shutter that shuts again doesn't count: it is
## the way in, not the step.
func job_done() -> bool:
	if region == null or not is_instance_valid(region) or not region.has_method("get_interactables"):
		return false
	var seen: int = 0 # a room with none of them yet (still loading) is never "solved"
	for it_v: Variant in (region.call("get_interactables") as Array):
		if not is_instance_valid(it_v) or not (it_v is LxInteractable):
			continue
		var it: LxInteractable = it_v as LxInteractable
		if not it.active:
			continue
		if tone == "war" and it.kind == "cf_clay":
			seen += 1
			if not bool(it.get("broken")):
				return false
		elif tone == "dawn" and it.kind == "cf_mould":
			seen += 1
			if not bool(it.get("blaze")):
				return false
	return seen > 0


# --- D6: rail stops, receiver crests, where the song falls short ------------------------------------------------

## What this cart's song can change: War bursts clay and raises its War shutter; Dawn lights the moulds.
func _receivers() -> Array[LxInteractable]:
	var out: Array[LxInteractable] = []
	if region == null or not is_instance_valid(region) or not region.has_method("get_interactables"):
		return out
	for it_v: Variant in (region.call("get_interactables") as Array):
		if not is_instance_valid(it_v) or not (it_v is LxInteractable):
			continue
		var it: LxInteractable = it_v as LxInteractable
		if not it.active or it == self:
			continue
		if tone == "war":
			if it.kind == "cf_clay" and not bool(it.get("broken")):
				out.append(it)
			elif it.kind == "tone_door" and str(it.props.get("tone", "")) == "war" and not bool(it.get("opened")):
				out.append(it)
		elif tone == "dawn" and it.kind == "cf_mould" and not bool(it.get("blaze")):
			out.append(it)
	return out


## The same test a ring wave makes (LxRingWave.is_occluded_to): within its radius, and no sight-blocking tile or toy on
## the line (doors, bells and the target itself let song through). Stores where the song stops on each line.
func _compute_reach() -> void:
	_reach.clear()
	var has_tile: bool = region != null and is_instance_valid(region) and region.has_method("tile_at")
	var occ: Array[Rect2] = []
	var recs: Array[LxInteractable] = _receivers()
	if region != null and is_instance_valid(region) and region.has_method("get_interactables"):
		for it_v: Variant in (region.call("get_interactables") as Array):
			if not is_instance_valid(it_v) or not (it_v is LxInteractable):
				continue
			var it: LxInteractable = it_v as LxInteractable
			if not it.active or it == self or it.kind in ["tone_door", "bell", "cracked_wall", "tone_coffin", "spinner"]:
				continue
			if it.blocks_sight() and it.get_solid_rect().has_area():
				occ.append(it.get_solid_rect())
	for r: LxInteractable in recs:
		var rel: Vector2 = r.pos - pos
		var dist: float = rel.length()
		var dir: Vector2 = rel / maxf(dist, 0.001)
		var stop_at: float = maxf(0.0, dist - maxf(2.0, r.radius * 0.65))
		var lim: float = minf(stop_at, wave_radius)
		var d: float = 4.0
		var end_d: float = lim
		while d < lim:
			var pt: Vector2 = pos + dir * d
			var hit: bool = has_tile and LxMapFormat.blocks_sight_tile(str(region.call("tile_at", pt)))
			if not hit:
				for sr: Rect2 in occ:
					if sr.has_point(pt) and not sr.intersects(r.get_solid_rect()):
						hit = true
						break
			if hit:
				end_d = maxf(4.0, d - 2.0)
				break
			d += 4.0
		var reached: bool = end_d >= stop_at - 0.5 and dist <= wave_radius + r.radius
		_reach[r.get_instance_id()] = r.pos if reached else pos + dir * minf(end_d, wave_radius)


## Iron buffer stops at the rail's ends (a cradle end shows the tone's crest set in the floor plate instead).
func _draw_rail_stops(trip: Array[Color], c_void: Color) -> void:
	if rail.size() < 2:
		return
	for idx: int in [0, rail.size() - 1]:
		var e: Vector2 = rail[idx]
		var nb: Vector2 = rail[1] if idx == 0 else rail[rail.size() - 2]
		var out_dir: Vector2 = (e - nb).normalized()
		var sp: Vector2 = (e + out_dir * 11.0).round()
		if home.is_finite() and e.distance_to(home) <= HOME_TOL:
			if at_home():
				continue
			# the cradle: a floor plate wearing the cart's crest, breathing until the cart docks
			var a: float = 0.55 + 0.45 * sin(_mark_clock * 2.4) if not LxHudFx.flash_reduced() else 0.9
			LxCueFx.ellipse(_mark, e + Vector2(0.0, 6.0), 9.0, trip[1], a, 3.0, 3.0)
			_mark.draw_rect(Rect2(e + Vector2(-2.0, 4.0), Vector2(5.0, 3.0)), Color(c_void, 0.8))
			_mark.draw_rect(Rect2(e + Vector2(-1.0, 5.0), Vector2(3.0, 1.0)), Color(trip[1], a))
			continue
		var side: Vector2 = Vector2(-out_dir.y, out_dir.x)
		for k: float in [-1.0, 1.0]: # two iron posts and a beam across the rail's end, a tone-coloured cap
			var pp: Vector2 = (sp + side * 4.0 * k).round()
			_mark.draw_rect(Rect2(pp + Vector2(-1.0, -4.0), Vector2(3.0, 5.0)), Color(c_void, 0.85))
			_mark.draw_rect(Rect2(pp + Vector2(0.0, -3.0), Vector2(1.0, 3.0)), PAL["stone"] as Color)
			_mark.draw_rect(Rect2(pp + Vector2(0.0, -3.0), Vector2.ONE), trip[1])
		var a0: Vector2 = (sp - side * 4.0).round()
		var a1: Vector2 = (sp + side * 4.0).round()
		var r := Rect2(Vector2(minf(a0.x, a1.x), minf(a0.y, a1.y) - 2.0), Vector2(absf(a1.x - a0.x) + 1.0, absf(a1.y - a0.y) + 1.0))
		_mark.draw_rect(r, PAL["mauve"] as Color)


## Each receiver wears the cart's crest. With Wick at the cart (or the bell just rung) the crests its song reaches from
## here light in the tone's colour with a dotted line from the bell; one it can't reach gets a line that stops where the
## song does, crumbling there.
func _draw_receivers(trip: Array[Color], c_void: Color, red: bool) -> void:
	var w: Node2D = Lx.player as Node2D
	var near: bool = w != null and is_instance_valid(w) and w.global_position.distance_to(pos) <= 44.0 and not at_home()
	var bell_p: Vector2 = pos + Vector2(0.0, -9.0)
	for r: LxInteractable in _receivers():
		var rid: int = r.get_instance_id()
		var tip: Vector2 = _reach.get(rid, Vector2.INF) as Vector2
		var reached: bool = tip.is_finite() and tip.distance_to(r.pos) < 0.5
		var cp: Vector2 = (r.pos + Vector2(0.0, -14.0 if r.kind != "tone_door" else -18.0)).round()
		var lit: bool = reached and (near or _short_t > 0.0)
		_draw_crest(cp, trip, c_void, lit)
		if near and reached:
			_bold_link(bell_p, r.pos + Vector2(0.0, -6.0), trip, c_void, 1.0, 0.0 if red else _mark_clock * 18.0)
		elif _short_t > 0.0 and not reached and tip.is_finite():
			var k: float = _short_t / SHORT_S
			var stop: Vector2 = tip + Vector2(0.0, -6.0)
			_bold_link(bell_p, stop, trip, c_void, k, 0.0)
			for j: int in 4: # the song falls short: its last dots drop and fade where it stopped
				var fall: float = (1.0 - k) * (4.0 + float(j) * 2.0)
				var q: Vector2 = (stop + Vector2(float(j) * 3.0 - 5.0, fall)).round()
				_mark.draw_rect(Rect2(q - Vector2.ONE, Vector2(3.0, 3.0)), Color(c_void, 0.8 * k))
				_mark.draw_rect(Rect2(q, Vector2.ONE), Color(trip[1], k))


## D6 POLISH (Codex r2: "the faint dotted target links still disappear into the floor at 1x"): the link is a chain of
## 2 px tone beads on void backing every 5 px, with a cream bead running from the bell to the target, so it reads over
## any floor in motion.
func _bold_link(a: Vector2, b: Vector2, trip: Array[Color], c_void: Color, alpha: float, run: float) -> void:
	var d: float = a.distance_to(b)
	if d < 2.0 or alpha <= 0.01:
		return
	var dir: Vector2 = (b - a) / d
	var n: int = int(d / 5.0)
	for i: int in range(n + 1):
		var q: Vector2 = (a + dir * float(i) * 5.0).round()
		_mark.draw_rect(Rect2(q - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(c_void, 0.75 * alpha))
		_mark.draw_rect(Rect2(q - Vector2.ONE, Vector2(2.0, 2.0)), Color(trip[1], alpha))
	if run > 0.0:
		var h: Vector2 = (a + dir * fposmod(run * 5.0, d)).round()
		_mark.draw_rect(Rect2(h - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(trip[2], alpha))
		_mark.draw_rect(Rect2(h - Vector2.ONE, Vector2(2.0, 2.0)), Color(PAL["cream"] as Color, alpha))


## A crest of the cart's tone (D6 POLISH: 5 -> 9 px, Codex r2 "the 5 px crests are small"): War a coral chevron, Dawn a
## gold sun; dim stone while out of reach; lit, it breathes inside a tone ring.
func _draw_crest(c: Vector2, trip: Array[Color], c_void: Color, lit: bool) -> void:
	var col: Color = trip[1] if lit else Color(PAL["stone"] as Color, 0.8)
	var hi: Color = PAL["cream"] as Color if lit else Color(PAL["mauve"] as Color, 0.85)
	_mark.draw_rect(Rect2(c + Vector2(-5.0, -5.0), Vector2(11.0, 11.0)), Color(c_void, 0.85))
	if lit:
		var pr: float = 7.0 if (LxHudFx.flash_reduced() or fposmod(_mark_clock, 0.8) < 0.4) else 8.0
		LxCueFx.ring(_mark, c + Vector2(0.5, 0.5), pr, trip[1], 0.9, 1.0)
	if tone == "war":
		for d: Vector2 in [Vector2(-4, 2), Vector2(-3, 1), Vector2(-2, 0), Vector2(-1, -1), Vector2(0, -2), Vector2(1, -1), Vector2(2, 0), Vector2(3, 1), Vector2(4, 2)]:
			_mark.draw_rect(Rect2(c + d, Vector2(1.0, 2.0)), col)
		for d2: Vector2 in [Vector2(-2, 3), Vector2(-1, 2), Vector2(0, 1), Vector2(1, 2), Vector2(2, 3)]:
			_mark.draw_rect(Rect2(c + d2, Vector2(1.0, 2.0)), col)
		_mark.draw_rect(Rect2(c + Vector2(0.0, -2.0), Vector2.ONE), hi)
	else:
		_mark.draw_rect(Rect2(c + Vector2(-2.0, -2.0), Vector2(5.0, 5.0)), col)
		for d: Vector2 in [Vector2(0, -4), Vector2(0, 4), Vector2(-4, 0), Vector2(4, 0), Vector2(-3, -3), Vector2(3, -3), Vector2(-3, 3), Vector2(3, 3)]:
			_mark.draw_rect(Rect2(c + d, Vector2(1.0, 1.0)), col)
		_mark.draw_rect(Rect2(c + Vector2(-1.0, -1.0), Vector2(2.0, 2.0)), hi)
