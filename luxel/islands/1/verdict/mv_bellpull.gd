class_name LxMvBellpull
extends LxBell
## A servant's bell-pull on the Whispering Balustrade (1:manor_r9): the house bell on its spring above a portrait, the
## cord hanging beside the frame, and the trapdoor in the boards in front of it. Pulling the cord rings the bell (a
## small Dawn ring) and accuses that portrait (the shared lying_portrait toy, via target_id).
## - Pulled by hand only, standing on the boards in front of the cord: a bolt, throw or zip just clinks off the bell, so
##   no stray shot ever gives a verdict.
## - Wrong portrait: the trapdoor drops open under Wick and he falls into the coal chute (the room's event then warps
##   him to manor_r10b). Every wrong cord is a trapdoor, every time.
## - Once the right verdict is given (`manor_verdict_right`) every cord is tied up on its hook: the case is closed.
## Props: portrait_id, tone, wave_radius, target_id (the portrait), pull_rect [x, y, w, h] relative (default the boards).

const SHEET: String = "res://luxel/art/props/manor_verdict.json"
const CRANK: Vector2 = Vector2(0.0, -36.0)
const HANDLE_Y: float = -6.0
const DROP_SECS: float = 0.6
const DROP_FAILSAFE: float = 1.8
const CLOSED_FLAG: String = "manor_verdict_right"

var portrait_id: String = ""
var pull_rect: Rect2 = Rect2(-12.0, 2.0, 24.0, 24.0)
var drop_t: float = -1.0
var _sheet: LxSpriteSheet = null
var _wick_ref: Node2D = null
var _wick_scale: Vector2 = Vector2.ONE
var _wick_mod: Color = Color.WHITE
var _reveal_t: float = -1.0 # D4I: the right verdict's reveal beat (s since its portrait swung), -1 = none this visit
var _acc_layer: CanvasLayer = null # D4M: the accusation framing and the case-closed sparks, above the dark (look only)
var _acc: Node2D = null
var _acc_k: float = 0.0            # 0..1 how strongly the portrait is framed (eases in while Wick is on the boards)


func _toy_setup() -> void:
	super._toy_setup()
	portrait_id = str(props.get("portrait_id", props.get("target_id", ""))).strip_edges()
	var pr: Variant = props.get("pull_rect", null)
	if pr is Array and (pr as Array).size() >= 4:
		var a: Array = pr as Array
		pull_rect = Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
	_sheet = LxSpriteSheet.load_sheet(SHEET)
	radius = 12.0
	drop_t = -1.0
	_reveal_t = -1.0
	if _acc_layer == null:
		_acc_layer = CanvasLayer.new()
		_acc_layer.name = "GazeOverlay" # capture tools keep world overlays of this name visible
		_acc_layer.layer = 6
		_acc_layer.follow_viewport_enabled = true
		add_child(_acc_layer)
		_acc = Node2D.new()
		_acc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_acc_layer.add_child(_acc)
		_acc.draw.connect(_draw_accuse)


func is_tied() -> bool:
	return LxRegionLoader.check_flag_static(CLOSED_FLAG)


func spot_rect() -> Rect2:
	return Rect2(pos + pull_rect.position, pull_rect.size)


func wick_on_spot() -> bool:
	var wp: Vector2 = wick_pos()
	return wp.x > -9000.0 and spot_rect().has_point(wp)


func can_pull() -> bool:
	return active and drop_t < 0.0 and _cd_left <= 0.0 and not is_tied() and wick_on_spot()


func is_solid() -> bool:
	return false


func on_hit(hit: LxHit) -> bool:
	if hit == null or not active:
		return false
	if hit.source in ["bolt", "prism_bolt", "throw", "zip", "recall", "beam"]:
		_tink_t = 0.3
		_emit_sfx("bolt_chip")
		queue_redraw()
		return true
	return false


func on_ring(_in_tone: String, _dir: Vector2) -> void:
	return


func on_ring_wave(_wave: LxRingWave, _in_tone: String, _dir: Vector2) -> void:
	return


func interact(_actor: Node = null) -> bool:
	if not can_pull():
		return false
	ring(false)
	var p: LxLyingPortrait = _portrait()
	if p != null and p.state == LxLyingPortrait.State.ACCUSED_WRONG:
		_start_drop()
	return true


func get_interact_prompt() -> String:
	if not can_pull():
		return ""
	# D6 (blind round 4, item 7): the prompt names who is being accused (ACCUSE THE STEWARD), so the choice is read
	# before the pull, not after it.
	var p: LxLyingPortrait = _portrait()
	var sid: String = "PROMPT_MV_ACCUSE_" + str(p.suspect).to_upper() if p != null else ""
	return sid if (not sid.is_empty() and LxStrings.has_id(sid)) else "PROMPT_MV_ACCUSE"


func _portrait() -> LxLyingPortrait:
	if portrait_id.is_empty() or region == null or not region.has_method("find_interactable"):
		return null
	return region.call("find_interactable", portrait_id) as LxLyingPortrait


func _start_drop() -> void:
	drop_t = 0.0
	_emit_sfx("stone_break")
	if Lx.player is Node2D:
		_wick_ref = Lx.player as Node2D
		_wick_scale = _wick_ref.scale
		_wick_mod = _wick_ref.modulate
	queue_redraw()


func _restore_wick() -> void:
	if _wick_ref != null and is_instance_valid(_wick_ref):
		_wick_ref.scale = _wick_scale
		_wick_ref.modulate = _wick_mod
	_wick_ref = null


func _exit_tree() -> void:
	_restore_wick()


func tick(dt: float) -> void:
	super.tick(dt)
	_tick_reveal(dt)
	_acc_k = move_toward(_acc_k, 1.0 if can_pull() else 0.0, dt * 5.0)
	if _acc != null:
		_acc.visible = is_visible_in_tree()
		if _acc_k > 0.0 or (_reveal_t >= 0.0 and _reveal_t < 3.0):
			_acc.queue_redraw()
		elif _acc.get_meta(&"drawn", false):
			_acc.set_meta(&"drawn", false)
			_acc.queue_redraw()
	if drop_t < 0.0:
		return
	drop_t += dt
	var hole: Vector2 = pos + pull_rect.get_center()
	if _wick_ref != null and is_instance_valid(_wick_ref):
		var k: float = clampf(drop_t / DROP_SECS, 0.0, 1.0)
		_wick_ref.global_position = _wick_ref.global_position.lerp(hole, minf(1.0, dt * 14.0))
		if _wick_ref.get("velocity") != null:
			_wick_ref.set("velocity", Vector2.ZERO)
		_wick_ref.scale = _wick_scale * lerpf(1.0, 0.15, k * k)
		_wick_ref.modulate = _wick_mod.lerp(PAL["dusk"] as Color, k)
	if drop_t >= DROP_FAILSAFE:
		# the room didn't take him down (a test harness, a paused script): the boards swing back up
		drop_t = -1.0
		_restore_wick()
	queue_redraw()


## The right verdict, shown (D4I LEGIBLE, blind review 3.5: "no reveal beat after the right pull"): as the accused
## portrait swings, a resolving chord, light pours out of the passage behind it (a burst on the darkness and a spill on
## the floor, drawn by mv_portrait_draw from the `mv_reveal_t` meta) and the two innocent portraits turn their eyes to
## the open frame. Only on the visit it happens (a reload finds it already open, quiet). No rule changes.
func _tick_reveal(dt: float) -> void:
	var p: LxLyingPortrait = _portrait()
	if p == null:
		return
	if _reveal_t < 0.0:
		if p.state == LxLyingPortrait.State.ACCUSED_RIGHT and p._flare_t > 0.0:
			_reveal_t = 0.0
			_emit_sfx("e4_solve")
			if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
				LxDarknessLayer.active_instance.add_burst_light(p.pos + Vector2(0.0, 12.0), 84.0,
						1.35 * (0.7 if LxHudFx.flash_reduced() else 1.0), 1.6)
		return
	if _reveal_t < 3.0:
		_reveal_t += dt
		p.set_meta(&"mv_reveal_t", _reveal_t)
		p.queue_redraw()
		if region != null and region.has_method("get_interactables"):
			for it: Variant in (region.call("get_interactables") as Array):
				if it is LxLyingPortrait and is_instance_valid(it) and it != p:
					(it as LxLyingPortrait).queue_redraw()


func get_light_pool() -> Vector4:
	if not active or _swing_t <= 0.0:
		return Vector4.ZERO
	return Vector4(pos.x + CRANK.x + 5.0, pos.y + CRANK.y + 8.0, 34.0, 0.55)


func _draw() -> void:
	var tied: bool = is_tied()
	# the trapdoor, open: under Wick (the cord's node sorts above the wall, below anyone standing in front)
	if drop_t >= 0.0 and _sheet != null:
		_sheet.draw_prop(self, pull_rect.get_center(), "trapdoor_open", drop_t)
		if not LxHudFx.flash_reduced() and drop_t < 0.5:
			var c_dust: Color = PAL["mauve"] as Color
			for i: int in range(6):
				var a: float = float(i) * 1.05
				var r: float = 4.0 + drop_t * 22.0
				draw_rect(Rect2((pull_rect.get_center() + Vector2(cos(a) * r, sin(a) * r * 0.5 - drop_t * 10.0)).round(), Vector2.ONE), c_dust)
	if _sheet == null:
		return
	# the bell on its spring at the top of the wall, swinging when pulled
	var swinging: bool = _swing_t > 0.0 and not LxHudFx.flash_reduced()
	_sheet.draw_prop(self, CRANK, "servant_bell", _clock if swinging else 0.0, Color.WHITE, -1 if swinging else 0)
	# the cord: down beside the frame to its brass grip, or looped up on its hook once the case is closed
	var c_cord: Color = PAL["wine"] as Color
	var c_cord_hi: Color = PAL["coral"] as Color
	var bottom: float = (CRANK.y + 12.0) if tied else HANDLE_Y
	var tug: float = 2.0 if (_swing_t > 0.55 and not LxHudFx.flash_reduced()) else 0.0
	draw_rect(Rect2(Vector2(-1.0, CRANK.y + 1.0), Vector2(1.0, bottom - CRANK.y + tug)), c_cord)
	draw_rect(Rect2(Vector2(0.0, CRANK.y + 1.0), Vector2(1.0, bottom - CRANK.y + tug)), c_cord_hi)
	for y: int in range(int(CRANK.y) + 4, int(bottom + tug), 5):
		draw_rect(Rect2(Vector2(-1.0, float(y)), Vector2.ONE), PAL["gold"] as Color)
	if tied:
		draw_rect(Rect2(Vector2(-2.0, bottom - 1.0), Vector2(4.0, 1.0)), PAL["gold"] as Color)   # the hook
	_sheet.draw_prop(self, Vector2(0.0, bottom + tug), "cord_tassel", 0.0)
	if _tink_t > 0.0:
		draw_rect(Rect2(CRANK + Vector2(6.0, 6.0), Vector2(1.0, 1.0)), PAL["cream"] as Color)
	# hover: the grip catches the light when Wick stands on the boards
	if can_pull() and (LxHudFx.flash_reduced() or int(floorf(_clock * 3.0)) % 2 == 0):
		draw_rect(Rect2(Vector2(-1.0, bottom + tug), Vector2(2.0, 1.0)), PAL["cream"] as Color)
	_draw_signal_pulses()


## D4M PUZZLE2 (blind round 2: "nothing frames it as an accusation", "no reveal beat after the right pull").
## On the boards in front of a cord: its portrait is framed as the accused, coral corner brackets closing in round the
## frame and a dotted line from Wick up to it, so the choice reads as "this one" before he pulls (the prompt says
## ACCUSE). The right verdict: every clue's glass case (and the cut rope on the newel) sends a gold spark into the
## culprit's swinging frame, which then shines gold: the case closed. Look only; verdict rules unchanged.
func _draw_accuse() -> void:
	if _acc == null:
		return
	_acc.set_meta(&"drawn", true)
	var p: LxLyingPortrait = _portrait()
	if p == null:
		return
	var red: bool = LxHudFx.flash_reduced()
	var fr := Rect2((p.pos - p.size * 0.5).round(), p.size.round())
	if _acc_k > 0.0 and p.state != LxLyingPortrait.State.ACCUSED_RIGHT:
		var k: float = _acc_k * _acc_k
		var pulse: float = 1.0 if red else 0.8 + 0.2 * sin(_clock * 6.0)
		_draw_spotlight(p, fr, k, red)
		var gap: float = roundf(lerpf(10.0, 2.0, k))
		var c_cor: Color = Color(PAL["coral"] as Color, k * pulse)
		var c_v: Color = Color(PAL["void"] as Color, 0.7 * k)
		for corner: Vector2 in [fr.position, Vector2(fr.end.x, fr.position.y), Vector2(fr.position.x, fr.end.y), fr.end]:
			var sx: float = -1.0 if corner.x <= fr.position.x else 1.0
			var sy: float = -1.0 if corner.y <= fr.position.y else 1.0
			var c: Vector2 = corner + Vector2(sx * gap, sy * gap)
			for col: Color in [c_v, c_cor]:
				var o: float = 1.0 if col == c_v else 0.0
				_acc.draw_rect(Rect2(Vector2(minf(c.x, c.x - sx * 6.0) - o, c.y - 1.0 - o), Vector2(7.0 + 2.0 * o, 2.0 + 2.0 * o)), col)
				_acc.draw_rect(Rect2(Vector2(c.x - 1.0 - o, minf(c.y, c.y - sy * 6.0) - o), Vector2(2.0 + 2.0 * o, 7.0 + 2.0 * o)), col)
		var wp: Vector2 = wick_pos()
		if wp.x > -9000.0:
			LxCueFx.dots(_acc, wp + Vector2(0.0, -10.0), Vector2(fr.get_center().x, fr.end.y + 3.0), PAL["coral"] as Color,
					0.8 * k, 4.0, 0.0 if red else _clock * 10.0)
	if _reveal_t >= 0.0 and _reveal_t < 3.0:
		_draw_case_closed(p, fr, red)


## D6 POLISH (Codex r2: "the Steward's name appears in a tiny prompt below the player and is easy to miss before
## committing"): the accused is shown, not named. A light falls on its portrait from the ceiling (a warm wedge over
## the frame, a 2 px coral frame), the other suspects sink into shadow (void wash over their frames), so the one
## being accused is unmistakable at 1x before the pull. Look only.
func _draw_spotlight(p: LxLyingPortrait, fr: Rect2, k: float, red: bool) -> void:
	if region != null and region.has_method("get_interactables"):
		for it: Variant in (region.call("get_interactables") as Array):
			if it is LxLyingPortrait and it != p and is_instance_valid(it):
				var o: LxLyingPortrait = it as LxLyingPortrait
				if o.state == LxLyingPortrait.State.ACCUSED_RIGHT:
					continue
				var ofr := Rect2((o.pos - o.size * 0.5).round(), o.size.round())
				_acc.draw_rect(ofr.grow(1.0), Color(PAL["void"] as Color, 0.62 * k))
	var top: float = fr.position.y - 26.0
	var wedge := PackedVector2Array([Vector2(fr.get_center().x - 3.0, top), Vector2(fr.get_center().x + 3.0, top),
			Vector2(fr.end.x + 3.0, fr.end.y + 2.0), Vector2(fr.position.x - 3.0, fr.end.y + 2.0)])
	_acc.draw_colored_polygon(wedge, Color(PAL["cream"] as Color, 0.13 * k))
	_acc.draw_rect(fr, Color(PAL["gold"] as Color, (0.16 if red else 0.12 + 0.06 * sin(_clock * 4.0)) * k))
	_acc.draw_rect(fr.grow(2.0), Color(PAL["void"] as Color, 0.8 * k), false, 1.0)
	_acc.draw_rect(fr.grow(1.0), Color(PAL["coral"] as Color, k), false, 2.0)
	# the name plate under the frame lights: a brass bar the width of the frame
	var plate := Rect2(Vector2(fr.get_center().x - 7.0, fr.end.y + 3.0).round(), Vector2(14.0, 3.0)) # Rect2 has no round()
	_acc.draw_rect(plate.grow(1.0), Color(PAL["void"] as Color, 0.85 * k))
	_acc.draw_rect(plate, Color(PAL["gold"] as Color, k))
	_acc.draw_rect(Rect2(plate.position, Vector2(plate.size.x, 1.0)), Color(PAL["cream"] as Color, k))


func _draw_case_closed(p: LxLyingPortrait, fr: Rect2, red: bool) -> void:
	var t: float = _reveal_t
	var out: float = clampf((3.0 - t) / 0.6, 0.0, 1.0)
	var target: Vector2 = fr.get_center()
	var srcs: Array[Vector2] = []
	if region != null and region.has_method("get_interactables"):
		for it: Variant in (region.call("get_interactables") as Array):
			if not (it is Object) or not is_instance_valid(it):
				continue
			var k2: String = str((it as Object).get("kind"))
			if k2 == "mv_evidence" or k2 == "mv_rope_stub":
				var cf: String = str((it as Object).get("clue_flag")) if (it as Object).get("clue_flag") != null else ""
				if k2 == "mv_evidence" and not cf.is_empty() and not LxRegionLoader.check_flag_static(cf):
					continue # a case still under its dust sheet sends nothing
				if k2 == "mv_rope_stub" and (it as Object).has_method("is_matching") and not bool((it as Object).call("is_matching")):
					continue
				srcs.append(((it as Object).get("pos") as Vector2) + Vector2(0.0, -12.0))
	var run: float = clampf(t / 0.9, 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - run, 2.0)
	for s: Vector2 in srcs:
		var head: Vector2 = s.lerp(target, e)
		if run < 1.0:
			LxCueFx.dots(_acc, s, head, PAL["gold"] as Color, 0.7 * out, 3.0, 0.0 if red else t * 12.0)
			_acc.draw_rect(Rect2(head.round() - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), Color(PAL["void"] as Color, 0.8))
			_acc.draw_rect(Rect2(head.round() - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), PAL["gold"] as Color)
			_acc.draw_rect(Rect2(head.round(), Vector2.ONE), PAL["cream"] as Color)
	if run >= 1.0:
		var g: float = t - 0.9
		var shine: float = clampf(1.0 - g / 1.6, 0.25, 1.0) * out
		_acc.draw_rect(fr.grow(2.0), Color(PAL["void"] as Color, 0.6 * shine), false, 1.0)
		_acc.draw_rect(fr.grow(1.0), Color(PAL["gold"] as Color, shine), false, 1.0)
		_acc.draw_rect(fr, Color(PAL["cream"] as Color, 0.7 * shine), false, 1.0)
		if not red and g < 0.8:
			LxCueFx.ring(_acc, target, lerpf(8.0, 36.0, g / 0.8), PAL["gold"] as Color, (1.0 - g / 0.8) * out, 3.0)
