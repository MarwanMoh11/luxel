class_name LxBfBelfryDoor
extends LxInteractable
## The Grand Belfry's great door (1:belfry_forecourt), drawn over the Twin Clapper Seal (props.seal, an
## LxOwTwinClapperSeal). The seal keeps every rule: its flags, its prompt, its solid rect and when it opens. This toy is
## what the player sees, and it never changes what the seal decides.
## The west pilaster has a niche for the Undercroft's Spade, the east one for the Manor's Clapper. An empty niche is a
## dark hollow with the piece's outline; a filled one holds the piece, lit. Each niche owns two vow lamps
## (props.west/east.lamps, LxBfVowLamp) that burn while its piece is home.
## Coming back: the first time the room loads with a piece home that hasn't been seen placed (its side's shown_flag),
## its lamps catch from the road up to the door and the piece settles into its niche; with both home the leaves then
## swing open (props.shown_flag). A bell's wave that reaches the door: each filled niche chimes, each empty niche sends a
## ghost light down its own lamps and a spark along the road toward its dungeon (LxBfVowLamp.herald).
## The Clapper's coming home is led from Wick: a coral spark leaves him, runs up the road through each lamp as it catches
## and drops into the east niche as the piece settles (the hand-in Marwan asked for: "what do I do with the clapper").
## Props: seal, west, east, shown_flag. (west/east = {lamps: [porch id, road id], shown_flag}; seal = the seal id.)

const SHEET_PATH: String = "res://luxel/art/props/belfry_forecourt.json"
const SIDES: Array[String] = ["west", "east"]
const STEP_SECS: float = 0.5
const OPEN_SECS: float = 0.8
const CHIME_SECS: float = 0.9
const SETTLE_SECS: float = 0.6
## The niches' centres relative to the door's sprite origin (sprite x 3..12 / 67..76, y 18..31; origin = bottom centre).
const NICHE: Dictionary = {"west": Vector2(-32.0, -22.0), "east": Vector2(32.0, -22.0)}

var seal_id: String = ""
var _sheet: LxSpriteSheet = null
var _seal: LxInteractable = null
var _inited: bool = false
var _home: Dictionary = {"west": false, "east": false}
var _chime_t: Dictionary = {"west": 0.0, "east": 0.0}
var _settle_t: Dictionary = {"west": 0.0, "east": 0.0}
var _steps: Array[Dictionary] = []
var _cer_t: float = 0.0
var _show_open: bool = false
var _open_t: float = 0.0
var _origin: Vector2 = Vector2.ZERO
var _spark_pts: Array[Vector2] = []   # world: Wick, the east lamps in the order they catch, the east niche
var _spark_ts: Array[float] = []      # ceremony clock at each point
var _spark_node: Node2D = null
# D6 (blind round 4, item 7, clip 18: "the off-screen objective loses to a reachable side exit"): once the clapper is
# home and until the great door has been on screen, a gold mote runs from Wick up the processional by the vow lamps to
# the door every LEAD_EVERY s, and an edge pointer at the top of the view points at the door. Look only.
const LEAD_EVERY: float = 2.6
const LEAD_RUN: float = 1.4
var _lead_t: float = -1.0
var _lead_pts: Array[Vector2] = []
var _edge_layer: CanvasLayer = null
var _edge_node: Node2D = null
# D7 PUZZLE3 (blind round 5 C #4: "light a continuous path from Wick to it"; the room's #3 exploration cost: "the forecourt
# invites east more than north"): while the lead is on, a steady lit path of gold beads runs from Wick up the road to the
# great door, above the dark and cut out under bodies, a brighter swell travelling north along it; the moving mote still
# runs on top. Once the door has been on screen (or the lead ends) the path fades out over PATH_FADE_S, for good: the
# answer is in view. Look only.
const PATH_FADE_S: float = 0.8
const PATH_STEP: float = 7.0
var path_a: float = 0.0
var _path_ov: LxMnPantryOverlay = null
var _path_pts: Array[Vector2] = []


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "bf_belfry_door"
	seal_id = str(props.get("seal", "door_twin_clapper"))
	radius = 24.0
	_sheet = LxSpriteSheet.load_sheet(SHEET_PATH)
	_origin = Vector2(0.0, 48.0 - pos.y)
	# gap_snap: false in the room JSON (read by LxDoorGapSnap before setup): this is the drawing over the seal, placed
	# one pixel under it so it y-sorts above the seal and below Wick; it must not be moved into the stair gap.
	if bool(props.get("gap_snap", true)):
		push_warning("bf_belfry_door %s: set gap_snap false, or the gap snap moves the drawing off the seal" % id)
	_inited = false
	_steps.clear()
	_cer_t = 0.0


func _side_props(side: String) -> Dictionary:
	var raw: Variant = props.get("west", {}) if side == "west" else props.get("east", {})
	return raw as Dictionary if raw is Dictionary else {}


func _flag(f: String) -> bool:
	return not f.is_empty() and Lx.state != null and bool(Lx.state.story_flags.get(f, false))


func _set_flag(f: String) -> void:
	if not f.is_empty() and Lx.state != null:
		Lx.state.story_flags[f] = true
		# saved now, and the objective line re-reads it (D4I BUGS: it kept CARRY THE CLAPPER... after the seat)
		if Lx.events != null: Lx.events.save_requested.emit(f)


func piece_done(side: String) -> bool:
	if _seal == null or not is_instance_valid(_seal):
		return false
	return bool(_seal.call("_has_undercroft" if side == "west" else "_has_manor"))


func seal_open() -> bool:
	return _seal != null and is_instance_valid(_seal) and bool(_seal.get("opened"))


func lamps(side: String) -> Array[LxBfVowLamp]:
	var out: Array[LxBfVowLamp] = []
	if region == null or not region.has_method("find_interactable"):
		return out
	for lid: Variant in (_side_props(side).get("lamps", []) as Array):
		var it: Variant = region.call("find_interactable", str(lid))
		if it is LxBfVowLamp and is_instance_valid(it):
			out.append(it as LxBfVowLamp)
	return out


func home(side: String) -> bool:
	return bool(_home.get(side, false))


func showing_open() -> bool:
	return _show_open


func ceremony_running() -> bool:
	return not _steps.is_empty()


## Lazily, once every interactable of the room exists: decide what is already shown and queue the coming-back ceremony.
func _init_state() -> void:
	_inited = true
	if region != null and region.has_method("find_interactable"):
		_seal = region.call("find_interactable", seal_id) as LxInteractable
	var at: float = 0.6
	for side: String in SIDES:
		var done: bool = piece_done(side)
		var seen: bool = _flag(str(_side_props(side).get("shown_flag", "")))
		var ls: Array[LxBfVowLamp] = lamps(side)
		if done and not seen:
			_home[side] = false
			for l: LxBfVowLamp in ls:
				l.set_lit(false)
			var track: bool = side == "east" and is_instance_valid(Lx.player) and Lx.player is Node2D
			if track:
				_spark_pts.clear(); _spark_ts.clear()
				_spark_pts.append((Lx.player as Node2D).global_position + Vector2(0.0, -8.0)); _spark_ts.append(maxf(0.0, at - 0.6))
			for i: int in range(ls.size() - 1, -1, -1):   # from the road up to the door
				_steps.append({"at": at, "do": "lamp", "side": side, "i": i})
				if track:
					_spark_pts.append(ls[i].pos + Vector2(0.0, -12.0)); _spark_ts.append(at)
				at += STEP_SECS
			_steps.append({"at": at, "do": "settle", "side": side})
			if track:
				_spark_pts.append(pos + _origin + (NICHE[side] as Vector2)); _spark_ts.append(at)
				_ensure_spark_node()
			at += STEP_SECS + 0.2
		else:
			_home[side] = done
			for l: LxBfVowLamp in ls:
				l.set_lit(done)
	_show_open = seal_open()
	if _show_open and not _flag(str(props.get("shown_flag", ""))):
		_show_open = false
		_steps.append({"at": at + 0.2, "do": "open"})
	queue_redraw()


func _run_step(st: Dictionary) -> void:
	var side: String = str(st.get("side", ""))
	match str(st.get("do", "")):
		"lamp":
			var ls: Array[LxBfVowLamp] = lamps(side)
			var i: int = int(st.get("i", 0))
			if i >= 0 and i < ls.size():
				ls[i].ignite()
		"settle":
			_home[side] = true
			_settle_t[side] = SETTLE_SECS
			_set_flag(str(_side_props(side).get("shown_flag", "")))
			_emit_sfx("prop_chime")
		"open":
			_show_open = true
			_open_t = OPEN_SECS
			_set_flag(str(props.get("shown_flag", "")))
			_emit_sfx("door_open")
			if Lx.events != null:
				Lx.events.shake_requested.emit(0.12 if LxHudFx.flash_reduced() else 0.25)
	queue_redraw()


func tick(dt: float) -> void:
	super.tick(dt)
	if not _inited:
		_init_state()
	var busy: bool = false
	if _spark_node != null and is_instance_valid(_spark_node):
		_spark_node.queue_redraw()
	if not _steps.is_empty():
		_cer_t += dt
		while not _steps.is_empty() and float(_steps[0].get("at", 0.0)) <= _cer_t:
			_run_step(_steps.pop_front())
		busy = true
	elif not _show_open and seal_open():
		# the seal broke while Wick was here (a save that met its condition in the room): swing open now
		_run_step({"do": "open"})
	for side: String in SIDES:
		if float(_chime_t[side]) > 0.0:
			_chime_t[side] = maxf(0.0, float(_chime_t[side]) - dt)
			busy = true
		if float(_settle_t[side]) > 0.0:
			_settle_t[side] = maxf(0.0, float(_settle_t[side]) - dt)
			busy = true
	if _open_t > 0.0:
		_open_t = maxf(0.0, _open_t - dt)
		busy = true
	_tick_lead(dt)
	if busy or (_seal != null and is_instance_valid(_seal) and float(_seal.get("_rattle_t")) > 0.0):
		queue_redraw()
	elif int(_clock * 4.0) != int((_clock - dt) * 4.0):
		queue_redraw()   # the pieces' slow glow


## A bell's wave reached the door: filled niches chime, empty ones send their ghost light down the road.
func on_ring_wave(_wave: Object, _tone: String, _dir: Vector2) -> void:
	herald()


func herald() -> void:
	if not ceremony_running():
		for side: String in SIDES:
			if home(side):
				_chime_t[side] = CHIME_SECS
			else:
				_chime_t[side] = CHIME_SECS
				var ls: Array[LxBfVowLamp] = lamps(side)
				for i: int in range(ls.size()):
					ls[i].herald(0.25 + float(i) * 0.3)
	_emit_sfx("bell_toll_light")
	queue_redraw()


func get_light_pool() -> Vector4:
	var k: float = 0.0
	for side: String in SIDES:
		if home(side):
			k += 0.5
	if k <= 0.0:
		return Vector4.ZERO
	return Vector4(pos.x, pos.y - 4.0, 30.0 + 18.0 * k, 0.45 + 0.35 * k)


func save_state() -> Dictionary:
	return {"active": active}


# ------------------------------------------------------------------------------------------------------------ drawing
func _ensure_spark_node() -> void:
	if _spark_node != null and is_instance_valid(_spark_node):
		return
	_spark_node = Node2D.new()
	_spark_node.name = "ClapperSpark"
	_spark_node.top_level = true
	_spark_node.z_as_relative = false
	_spark_node.z_index = 40
	add_child(_spark_node)
	_spark_node.draw.connect(_draw_spark)


func _leading() -> bool:
	return LxDemo.active() and _steps.is_empty() and not _show_open and Lx.state != null \
			and bool(Lx.state.story_flags.get(LxDemo.FLAG_HOME, false)) and not bool(Lx.state.story_flags.get(LxDemo.FLAG_DOOR_SEEN, false)) \
			and LxDemo.objective() == "DEMO_OBJ_DOOR_HOME"


func _tick_lead(dt: float) -> void:
	var on: bool = _leading() and Lx.player is Node2D and is_instance_valid(Lx.player)
	_tick_path(dt, on)
	if not on:
		_lead_t = -1.0
		if _edge_node != null and is_instance_valid(_edge_node):
			_edge_node.visible = false
		return
	_ensure_spark_node()
	if _edge_layer == null:
		_edge_layer = CanvasLayer.new()
		_edge_layer.layer = 6
		add_child(_edge_layer)
		_edge_node = Node2D.new()
		_edge_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_edge_layer.add_child(_edge_node)
		_edge_node.draw.connect(_draw_edge)
	_edge_node.visible = true
	_edge_node.queue_redraw()
	_lead_t = (_lead_t + dt) if _lead_t >= 0.0 else 0.0
	if _lead_t >= LEAD_EVERY or _lead_pts.is_empty():
		_lead_t = 0.0
		_lead_pts = _route_from((Lx.player as Node2D).global_position + Vector2(0.0, -6.0))
	_spark_node.queue_redraw()


## The way Wick would walk: from below the courtyard (the east lane, the town street) along the cross street (y 224-255)
## to the processional, then straight up it; from inside the courtyard across to the road and up. No leg through a wall.
const STREET_Y: float = 236.0
func _route_from(w: Vector2) -> Array[Vector2]:
	var road_x: float = pos.x
	var pts: Array[Vector2] = [w]
	var sy: float = w.y
	if w.y > STREET_Y + 8.0:
		sy = STREET_Y
		pts.append(Vector2(w.x, sy))
	pts.append(Vector2(road_x, maxf(pos.y + 60.0, sy)))
	# D11 UXBUGS item 8 (blind round 7, agy on clip 18: the beads "pass straight over a small framed bell" and read as a
	# bell shrine or a narrow passage): the path steps round the forecourt bell, so it plainly runs past it to the door.
	var b: Vector2 = _bell_at()
	if b.x > -1.0 and sy > b.y + 24.0 and absf(b.x - road_x) < 12.0:
		pts.append(Vector2(road_x, b.y + 22.0))
		pts.append(Vector2(road_x - BELL_SIDESTEP, b.y + 12.0))
		pts.append(Vector2(road_x - BELL_SIDESTEP, b.y - 14.0))
		pts.append(Vector2(road_x, b.y - 24.0))
	pts.append(Vector2(road_x, pos.y + 47.0))
	pts.append(pos + Vector2(0.0, 10.0))
	return pts


const BELL_ID: String = "bell_forecourt_dawn"
const BELL_SIDESTEP: float = 20.0
## The forecourt bell's feet, or (-2, -2) when it isn't in the room.
func _bell_at() -> Vector2:
	if Lx.world == null or not is_instance_valid(Lx.world) or not Lx.world.has_method("find_interactable"):
		return Vector2(-2.0, -2.0)
	var bn: Variant = Lx.world.call("find_interactable", BELL_ID)
	return (bn as Node2D).global_position if bn is Node2D and is_instance_valid(bn) else Vector2(-2.0, -2.0)


func _tick_path(dt: float, on: bool) -> void:
	if on:
		path_a = minf(1.0, path_a + dt / 0.4)
		_path_pts = _route_from((Lx.player as Node2D).global_position + Vector2(0.0, -2.0))
	else:
		path_a = maxf(0.0, path_a - dt / PATH_FADE_S)
	var show: bool = path_a > 0.0 and _path_pts.size() >= 2 and is_visible_in_tree()
	if show and _path_ov == null:
		var room := Rect2(Vector2.ZERO, Vector2(1024.0, 768.0))
		_path_ov = LxMnPantryOverlay.make(self, room, _draw_path)
	if _path_ov != null:
		_path_ov.refresh(show)


## The steady path: 2 px gold beads on void every PATH_STEP px from Wick to the door's foot, the bead nearest Wick
## skipped (it would sit on him), with a cream swell running north along it.
func _draw_path() -> void:
	if _path_ov == null or path_a <= 0.0 or _path_pts.size() < 2:
		return
	var red: bool = LxHudFx.flash_reduced()
	var total: float = 0.0
	for i: int in range(1, _path_pts.size()):
		total += _path_pts[i - 1].distance_to(_path_pts[i])
	var swell: float = -100.0 if red else fposmod(_clock * 70.0, total + 60.0)
	var d: float = 12.0
	while d < total - 4.0:
		var left: float = d
		var p: Vector2 = _path_pts[_path_pts.size() - 1]
		for i: int in range(1, _path_pts.size()):
			var seg: float = _path_pts[i - 1].distance_to(_path_pts[i])
			if left <= seg:
				p = _path_pts[i - 1].lerp(_path_pts[i], left / maxf(seg, 0.001))
				break
			left -= seg
		p = p.round()
		var near: float = clampf(1.0 - absf(d - swell) / 24.0, 0.0, 1.0)
		_path_ov.draw_rect(Rect2(p - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(PAL["void"] as Color, 0.7 * path_a))
		_path_ov.draw_rect(Rect2(p - Vector2.ONE, Vector2(2.0, 2.0)), Color((PAL["gold"] as Color).lerp(PAL["cream"] as Color, near), path_a))
		d += PATH_STEP


## The door's place on screen (the centred 320 UI layer's coordinates, as LxCueFx.edge_pointer wants them).
func _door_sp() -> Vector2:
	return pos + Vector2(0.0, 6.0) - Lx.camera.global_position + Vector2(160.0, 90.0) if Lx.camera != null else Vector2(160.0, 90.0)


func _draw_edge() -> void:
	if not _leading() or Lx.camera == null:
		return
	var sp: Vector2 = _door_sp()
	if sp.y >= 14.0 and sp.y <= 170.0 and sp.x >= -LxView.pad() + 8.0 and sp.x <= 320.0 + LxView.pad() - 8.0:
		return
	# D11 UXBUGS item 8 (blind round 7: "the beads steer to the side exit, not the great door"; agy: the door "never
	# appears on screen" and nothing marks the end): where the bead path leaves the clear part of the view, a badge with
	# the great door's arch (the link cues' door badge) and a chevron along the path. Clear of the HUD corners.
	var at: Dictionary = _path_exit()
	if at.is_empty():
		return
	var p: Vector2 = at["p"] as Vector2
	var dn: Vector2 = at["d"] as Vector2
	var red: bool = LxHudFx.flash_reduced()
	var bob: float = 0.0 if red else roundf(sin(_clock * 3.0))
	var pc: Vector2 = p.round()
	var c_void: Color = PAL["void"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_cream: Color = PAL["cream"] as Color
	_edge_node.draw_rect(Rect2(pc - Vector2(6.0, 6.0), Vector2(13.0, 13.0)), Color(c_void, 0.85))
	_edge_node.draw_rect(Rect2(pc - Vector2(6.0, 6.0), Vector2(13.0, 13.0)), c_gold, false, 1.0)
	# the great door: a tall arch, two leaves, open dark inside
	_edge_node.draw_rect(Rect2(pc + Vector2(-3.0, -2.0), Vector2(1.0, 7.0)), c_cream)
	_edge_node.draw_rect(Rect2(pc + Vector2(3.0, -2.0), Vector2(1.0, 7.0)), c_cream)
	_edge_node.draw_rect(Rect2(pc + Vector2(-2.0, -3.0), Vector2(5.0, 1.0)), c_cream)
	_edge_node.draw_rect(Rect2(pc + Vector2(-1.0, -4.0), Vector2(3.0, 1.0)), c_cream)
	_edge_node.draw_rect(Rect2(pc + Vector2(0.0, -2.0), Vector2(1.0, 7.0)), c_gold)
	var tip: Vector2 = (pc + dn * (10.0 + bob)).round()
	LxCueFx.chevron(_edge_node, tip + dn.round(), dn, c_void, 0.8, 5)
	LxCueFx.chevron(_edge_node, tip, dn, c_gold, 1.0, 4)
	LxCueFx.chevron(_edge_node, tip - dn.round(), dn, PAL["apricot"] as Color, 0.9, 3)


## Where the bead path (screen space) leaves the part of the view clear of the HUD corners: {p, d} or {} when the whole
## path is in view. The top band under the minimap is kept clear down to y 64.
func _path_exit() -> Dictionary:
	var pts: Array[Vector2] = _path_pts
	if pts.size() < 2 and Lx.player is Node2D and is_instance_valid(Lx.player):
		pts = _route_from((Lx.player as Node2D).global_position)
	if pts.size() < 2:
		return {}
	var off: Vector2 = Vector2(160.0, 90.0) - Lx.camera.global_position
	var last: Vector2 = pts[0] + off
	for i: int in range(1, pts.size()):
		var a: Vector2 = pts[i - 1] + off
		var b: Vector2 = pts[i] + off
		var seg: float = a.distance_to(b)
		if seg < 0.5:
			continue
		var dn: Vector2 = (b - a) / seg
		var t: float = 0.0
		while t <= seg:
			var q: Vector2 = a + dn * t
			if not _clear_box(q):
				return {"p": last - dn * 4.0 if last != pts[0] + off else last, "d": dn}
			last = q
			t += 2.0
	return {}


func _clear_box(q: Vector2) -> bool:
	var lo_x: float = -LxView.pad() + 12.0
	var hi_x: float = 320.0 + LxView.pad() - 12.0
	var top: float = 64.0 if q.x > 250.0 else 34.0
	return q.x >= lo_x and q.x <= hi_x and q.y >= top and q.y <= 160.0


## The lead north: a gold mote with a trail from Wick up the road to the great door (on the lead clock).
func _draw_lead() -> void:
	if _lead_t < 0.0 or _lead_pts.size() < 2 or _lead_t > LEAD_RUN:
		return
	var total: float = 0.0
	for i: int in range(1, _lead_pts.size()):
		total += _lead_pts[i - 1].distance_to(_lead_pts[i])
	var u: float = clampf(_lead_t / LEAD_RUN, 0.0, 1.0)
	for j: int in range(4):
		var at: float = maxf(0.0, u - float(j) * 0.035) * total
		var p: Vector2 = _lead_pts[_lead_pts.size() - 1]
		var left: float = at
		for i: int in range(1, _lead_pts.size()):
			var seg: float = _lead_pts[i - 1].distance_to(_lead_pts[i])
			if left <= seg:
				p = _lead_pts[i - 1].lerp(_lead_pts[i], left / maxf(seg, 0.001))
				break
			left -= seg
		p = p.round()
		if j == 0:
			_spark_node.draw_rect(Rect2(p - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), PAL["void"] as Color)
			_spark_node.draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), PAL["gold"] as Color)
			_spark_node.draw_rect(Rect2(p, Vector2.ONE), PAL["cream"] as Color)
		else:
			_spark_node.draw_rect(Rect2(p, Vector2.ONE), Color(PAL["gold"] as Color, 1.0 - float(j) * 0.25))
	if u >= 0.98:
		LxCueFx.ring(_spark_node, _lead_pts[_lead_pts.size() - 1], 8.0, PAL["cream"] as Color, 0.9, 2.0)


## The clapper's light going home: a coral mote with a short trail along the waypoints, on the ceremony clock.
func _draw_spark() -> void:
	_draw_lead()
	if _spark_pts.size() < 2 or _cer_t >= _spark_ts[_spark_ts.size() - 1] or _cer_t < _spark_ts[0]:
		return
	var i: int = 0
	while i < _spark_ts.size() - 2 and _cer_t >= _spark_ts[i + 1]:
		i += 1
	var k: float = clampf((_cer_t - _spark_ts[i]) / maxf(0.01, _spark_ts[i + 1] - _spark_ts[i]), 0.0, 1.0)
	var a: Vector2 = _spark_pts[i]
	var b: Vector2 = _spark_pts[i + 1]
	for j: int in range(4):
		var kk: float = maxf(0.0, k - float(j) * 0.06)
		var p: Vector2 = (a.lerp(b, kk) + Vector2(0.0, -sin(kk * PI) * 10.0)).round()
		if j == 0:
			_spark_node.draw_rect(Rect2(p - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), PAL["void"] as Color)
			_spark_node.draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), PAL["coral"] as Color)
			_spark_node.draw_rect(Rect2(p, Vector2.ONE), PAL["cream"] as Color)
		else:
			_spark_node.draw_rect(Rect2(p, Vector2.ONE), Color(PAL["coral"] as Color, 1.0 - float(j) * 0.25))


func _draw() -> void:
	if _sheet == null:
		return
	var red: bool = LxHudFx.flash_reduced()
	var rattle: float = float(_seal.get("_rattle_t")) if (_seal != null and is_instance_valid(_seal)) else 0.0
	var rx: float = 0.0
	if rattle > 0.0 and not _show_open and LxHudFx.shake_enabled() and not red:
		rx = 1.0 if int(rattle * 36.0) % 2 == 0 else -1.0
	var o: Vector2 = _origin
	if _show_open and _open_t <= OPEN_SECS * 0.5:
		_sheet.draw_prop(self, o, "door_open", 0.0)
	else:
		_sheet.draw_prop(self, o + Vector2(rx, 0.0), "door_closed", 0.0)
		if _open_t > 0.0:
			# the leaves part from the middle: a widening dark gap over the closed sprite
			var u: float = 1.0 - (_open_t - OPEN_SECS * 0.5) / (OPEN_SECS * 0.5)
			var gw: float = roundf(clampf(u, 0.0, 1.0) * 40.0)
			draw_rect(Rect2(o + Vector2(-gw * 0.5, -32.0), Vector2(gw, 30.0)), PAL["void"] as Color)
	for side: String in SIDES:
		_draw_niche(side, o + (NICHE[side] as Vector2), red)


func _draw_niche(side: String, c: Vector2, red: bool) -> void:
	var col: Color = PAL["jade"] as Color if side == "west" else PAL["coral"] as Color
	var chime: float = float(_chime_t[side]) / CHIME_SECS
	if not home(side):
		# the empty hollow: the piece's outline in night, a breath of its colour when the bell asks
		var ghost: Color = PAL["dusk"] as Color
		if chime > 0.0:
			ghost = Color(col, 0.35 + 0.45 * chime) if (red or sin(_chime_t[side] * 9.0) > -0.3) else PAL["dusk"] as Color
		_draw_piece(side, c, ghost, ghost, ghost, true)
		return
	var settle: float = float(_settle_t[side]) / SETTLE_SECS
	var drop: float = roundf(settle * 4.0)
	var glow: float = 0.5 + 0.5 * sin(_clock * 2.0) if not red else 0.5
	# the niche fills with the piece's light
	draw_rect(Rect2(c + Vector2(-4.0, -5.0), Vector2(8.0, 11.0)), Color(col, 0.30 + 0.15 * glow + 0.4 * chime))
	_draw_piece(side, c + Vector2(0.0, -drop), col, PAL["cream"] as Color, PAL["gold"] as Color, false)
	if (chime > 0.0 or settle > 0.0) and not red:
		var u: float = 1.0 - maxf(chime, settle)
		draw_arc(c, roundf(6.0 + u * 12.0), 0.0, TAU, 16, Color(PAL["gold"] as Color, 1.0 - u), 1.0)


## The Spade (west): a pointed blade on a short haft with a crossbar. The Clapper (east): a weighted bulb on a stem.
func _draw_piece(side: String, c: Vector2, body: Color, hi: Color, metal: Color, outline_only: bool) -> void:
	var p: Vector2 = c.round()
	if side == "west":
		var blade: Array[Rect2] = [Rect2(-1, -5, 2, 1), Rect2(-2, -4, 4, 1), Rect2(-3, -3, 6, 4)]
		for r: Rect2 in blade:
			draw_rect(Rect2(p + r.position, r.size), body)
		draw_rect(Rect2(p + Vector2(-2, 1), Vector2(4, 1)), metal if not outline_only else body)
		draw_rect(Rect2(p + Vector2(0, 2), Vector2(1, 4)), metal if not outline_only else body)
		draw_rect(Rect2(p + Vector2(-1, 5), Vector2(3, 1)), metal if not outline_only else body)
		if not outline_only:
			draw_rect(Rect2(p + Vector2(-2, -3), Vector2(1, 3)), hi)
			draw_rect(Rect2(p + Vector2(-1, -4), Vector2(1, 1)), hi)
	else:
		draw_rect(Rect2(p + Vector2(-1, -6), Vector2(2, 1)), metal if not outline_only else body)
		draw_rect(Rect2(p + Vector2(0, -5), Vector2(1, 5)), metal if not outline_only else body)
		var bulb: Array[Rect2] = [Rect2(-2, 0, 4, 1), Rect2(-3, 1, 6, 3), Rect2(-2, 4, 4, 1)]
		for r: Rect2 in bulb:
			draw_rect(Rect2(p + r.position, r.size), body)
		if not outline_only:
			draw_rect(Rect2(p + Vector2(-2, 1), Vector2(1, 2)), hi)
			draw_rect(Rect2(p + Vector2(-1, 0), Vector2(1, 1)), hi)
