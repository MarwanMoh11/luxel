class_name LxShadowGate
extends LxToy
## Shadow barrier that opens ONLY when unlit. Samples region light pools, Wick's lantern, and active beams.
## Props: size [w,h], threshold (float, default 0.35), persist (bool), target_id/target_ids.
## Readability cues (MANOR_GATE_HINTS.md): every light holding it shut draws a marching ray into the gate, the
## sun-pips round its moon crest count the light left, shadow seeps out as it nears dark, and it flares at new light.
## A cool moon thread runs to the next tool that brings darkness: a Dusk bell, a push block, or a lantern hook.

const LxCueFxRef := preload("res://luxel/ui/cue_fx.gd")
const CUE_NEAR: float = 150.0
const CUE_FAR: float = 210.0
const RAY_LANTERN: float = 1.0

var threshold: float = 0.35
var opened: bool = false
var lit_level: float = 0.0
var _direct_lit: bool = false
var _trans_t: float = 0.0
var _toggle_cd: float = 0.0
var _rays: Array[Vector3] = []
var _threads: Array[Vector2] = []
var _socket: Vector2 = Vector2.INF
var _scan_t: float = 0.0
var _cue_w: float = 0.0
var _rise_ref: float = -1.0
var _flare_t: float = 0.0
var _flare_cd: float = 0.0


func _toy_setup() -> void:
	kind = "shadow_gate"
	if not props.has("size"):
		size = Vector2(32.0, 16.0)
	radius = maxf(size.x, size.y) * 0.5
	threshold = clampf(float(props.get("threshold", 0.35)), 0.05, 1.0)
	opened = bool(props.get("opened", false))
	powered = opened
	lit_level = 0.0
	_direct_lit = false
	_trans_t = 0.0
	_toggle_cd = 0.0
	z_index = -4 if opened else 0
	queue_redraw()


func reset_toy() -> void:
	if persist and opened:
		return
	_direct_lit = false
	_toggle_cd = 0.0
	_evaluate_light(false)


func on_light(light_radius: float, source: String) -> void:
	if not active or light_radius <= 0.0:
		return
	# Lantern light is already accurately sampled (with distance falloff and self-ignoring LOS)
	# by LxToyDraw.sample_light_at(); ignoring lantern pushes here prevents edge-distance strobing.
	if source == "lantern_hand" or source == "lantern_hung":
		return
	_direct_lit = true


func tick(dt: float) -> void:
	super.tick(dt)
	if not active:
		return
	if _toggle_cd > 0.0:
		_toggle_cd = maxf(0.0, _toggle_cd - dt)
	if _trans_t > 0.0:
		_trans_t = maxf(0.0, _trans_t - dt)
		queue_redraw()
	elif opened and not LxHudFx.flash_reduced():
		queue_redraw()
	_evaluate_light(true)
	_tick_cues(dt)


func _evaluate_light(with_sfx: bool) -> void:
	var sampled: float = LxToyDraw.sample_light_at(region, pos, self)
	if _direct_lit:
		sampled = maxf(sampled, 0.85)
		_direct_lit = false
	lit_level = sampled
	var unlock_flag: String = str(props.get("unlock_flag", "")).strip_edges()
	var flag_open: bool = not unlock_flag.is_empty() and Lx.state != null and bool(Lx.state.story_flags.get(unlock_flag, false))
	var hyst: float = 0.04 if with_sfx else 0.0
	var want_open: bool = true if flag_open else ((lit_level < threshold - hyst) if not opened else (lit_level < threshold + hyst))
	if want_open == opened:
		return
	if with_sfx and _toggle_cd > 0.0:
		return
	# Anti-crush: never snap shut directly on top of Wick
	if not want_open and rect_at(pos).grow(4.0).has_point(wick_pos()):
		return
	# ...nor on a push block passing through the doorway (it would be wedged inside a solid gate)
	if not want_open and _block_in_doorway():
		return
	opened = want_open
	powered = opened
	_trans_t = 0.28
	_toggle_cd = 0.14 if with_sfx else 0.0
	z_index = -4 if opened else 0
	_notify_linked_targets(opened)
	if with_sfx:
		_emit_sfx("phantom_phase" if opened else "shadow_whisper")
	queue_redraw()


func _block_in_doorway() -> bool:
	if region == null or not region.has_method("get_interactables"):
		return false
	var me: Rect2 = rect_at(pos)
	for it_v: Variant in (region.call("get_interactables") as Array):
		if not is_instance_valid(it_v) or not (it_v is LxInteractable) or it_v == self:
			continue
		var it: LxInteractable = it_v as LxInteractable
		if it.active and it.has_method("is_movable") and it.is_solid() and me.intersects(it.get_solid_rect()):
			return true
	return false


## Cue upkeep: fade by Wick's distance, rescan the lights holding the gate shut, flare when new light lands on it.
func _tick_cues(dt: float) -> void:
	var d: float = wick_pos().distance_to(pos)
	var want: float = 0.0 if opened else clampf((CUE_FAR - d) / (CUE_FAR - CUE_NEAR), 0.0, 1.0)
	_cue_w = move_toward(_cue_w, want, dt * 3.0)
	_flare_t = maxf(0.0, _flare_t - dt)
	_flare_cd = maxf(0.0, _flare_cd - dt)
	if _rise_ref < 0.0 or opened:
		_rise_ref = lit_level
	elif lit_level - _rise_ref > 0.18 and lit_level >= threshold and _flare_cd <= 0.0 and _cue_w > 0.5:
		# Wrong way: fresh light (usually Wick's own lantern) hits the gate; it hisses and flares.
		_flare_t = 0.45
		_flare_cd = 1.6
		_rise_ref = lit_level
		_emit_sfx("shadow_whisper")
	_rise_ref = lit_level if lit_level < _rise_ref else move_toward(_rise_ref, lit_level, dt * 0.3)
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = 0.1
		_scan_sources()
	if _cue_w > 0.0 or _flare_t > 0.0:
		queue_redraw()


## Mirrors LxToyDraw.sample_light_at, keeping each source strong enough to hold the gate shut on its own.
func _scan_sources() -> void:
	_rays.clear()
	_threads.clear()
	_socket = Vector2.INF
	if opened or _cue_w <= 0.0 or region == null or not is_instance_valid(region):
		return
	var dusk_lit: bool = false
	if region.has_method("get_interactables"):
		var items_v: Variant = region.call("get_interactables")
		if items_v is Array:
			for it_v: Variant in (items_v as Array):
				if not is_instance_valid(it_v) or not (it_v is LxInteractable) or it_v == self:
					continue
				var it: LxInteractable = it_v as LxInteractable
				if not it.active:
					continue
				var pool: Vector4 = it.get_light_pool()
				if pool.z > 1.0 and pool.w > 0.01:
					var pp := Vector2(pool.x, pool.y)
					var dd: float = pos.distance_to(pp)
					if dd < pool.z and (1.0 - dd / pool.z) * pool.w >= threshold and LxToyDraw._clear_light_view(region, pp, pos, self, it):
						_add_ray(pp, 0.0)
						dusk_lit = dusk_lit or bool(it.props.get("dusk_douse", false))
				if it.has_method("beam_illuminates_point") and bool(it.call("beam_illuminates_point", pos)):
					_add_ray(it.pos, 0.0)
					dusk_lit = dusk_lit or bool(it.props.get("dusk_douse", false))
	if Lx.player != null and is_instance_valid(Lx.player):
		var lan_v: Variant = Lx.player.get("lantern")
		var has_l: bool = (not Lx.player.has_method("has_lantern")) or bool(Lx.player.call("has_lantern"))
		if has_l and is_instance_valid(lan_v) and lan_v is Object:
			var lan: Object = lan_v as Object
			var lpos: Vector2 = lan.get("pos") as Vector2 if lan.get("pos") is Vector2 else wick_pos()
			var lrad: float = float(lan.call("get_light_radius")) if lan.has_method("get_light_radius") else 84.0
			var dl: float = pos.distance_to(lpos)
			if lrad > 1.0 and dl < lrad and (1.0 - dl / lrad) * 1.05 >= threshold and LxToyDraw._clear_light_view(region, lpos, pos, self, null):
				_add_ray(lpos, RAY_LANTERN)
	_pick_threads(dusk_lit)


## The next darkness tool: the Dusk bell for a dousable fire, a push block for any other fire, else a lantern hook.
func _pick_threads(dusk_lit: bool) -> void:
	if _rays.is_empty() or not region.has_method("get_interactables"):
		return
	var fire_rays: bool = false
	for r: Vector3 in _rays:
		fire_rays = fire_rays or r.z != RAY_LANTERN
	var want: String = ("bell" if dusk_lit else "push_block") if fire_rays else "lantern_hook"
	var best: Vector2 = Vector2.INF
	var best_d: float = 260.0 if want != "push_block" else 120.0
	for it_v: Variant in (region.call("get_interactables") as Array):
		if not is_instance_valid(it_v) or not (it_v is LxInteractable):
			continue
		var it: LxInteractable = it_v as LxInteractable
		if not it.active or it.kind != want:
			continue
		if want == "bell" and str(it.props.get("tone", "")) != "dusk" and not bool(it.props.get("shutters_lamps", false)):
			continue
		if want == "lantern_hook" and bool(it.get("hooked")):
			continue
		var d: float = it.pos.distance_to(pos)
		if d < best_d:
			best_d = d
			best = it.pos
	if best != Vector2.INF:
		_threads.append(best)
		if want == "push_block":
			_socket = _block_socket(best)


## Where a block pushed straight from `block` would cut a fire ray (world), or INF.
func _block_socket(block: Vector2) -> Vector2:
	for r: Vector3 in _rays:
		if r.z == RAY_LANTERN:
			continue
		var a := Vector2(r.x, r.y)
		var d: Vector2 = pos - a
		var q: Vector2 = Vector2.INF
		if absf(d.x) >= absf(d.y) and absf(d.x) > 1.0:
			var t: float = (block.x - a.x) / d.x
			if t > 0.15 and t < 0.85:
				q = Vector2(block.x, a.y + d.y * t)
		elif absf(d.y) > 1.0:
			var t2: float = (block.y - a.y) / d.y
			if t2 > 0.15 and t2 < 0.85:
				q = Vector2(a.x + d.x * t2, block.y)
		if q != Vector2.INF and q.distance_to(block) > 12.0:
			return q.round()
	return Vector2.INF


## A dashed moon-blue outline where the push block would shade the gate.
func _draw_socket(a: float, _red: bool) -> void:
	# A dotted moon-blue ellipse on the floor where the block's shadow would fall (was a dashed box: D3_UI.md).
	LxCueFxRef.ellipse(self, _socket - pos, 9.0, PAL["sky"] as Color, 0.85 * a, 5.0, 3.0)


## A dotted moon-blue thread from the gate out to a darkness tool, flowing away from the gate.
func _draw_thread(dst_world: Vector2, a: float, red: bool) -> void:
	var dst: Vector2 = dst_world - pos
	var dist: float = dst.length()
	if dist < 16.0:
		return
	var dir: Vector2 = dst / dist
	var start: Vector2 = _edge_point(dir) + dir * 2.0
	var end: Vector2 = dst - dir * 10.0
	var length: float = (end - start).length()
	if length < 4.0:
		return
	var step: Vector2 = (end - start) / length
	var c_sky: Color = PAL["sky"] as Color
	var c_void: Color = PAL["void"] as Color
	var flow: float = 0.0 if red else _clock * 6.0
	for i: int in range(int(length)):
		if posmod(int(floorf(float(i) - flow)), 4) != 0:
			continue
		var p: Vector2 = (start + step * float(i)).round()
		draw_rect(Rect2(p + Vector2(0.0, 1.0), Vector2.ONE), Color(c_void, 0.5 * a))
		draw_rect(Rect2(p, Vector2.ONE), Color(c_sky, 0.8 * a))
	# A dotted ring round the tool (no corner brackets).
	LxCueFxRef.ring(self, dst, 10.0, PAL["ice"] as Color, 0.85 * a, 3.0)


func _add_ray(world_src: Vector2, kind_id: float) -> void:
	for i: int in range(_rays.size()):
		if Vector2(_rays[i].x, _rays[i].y).distance_to(world_src) < 10.0:
			if kind_id == RAY_LANTERN:
				_rays[i].z = RAY_LANTERN
			return
	_rays.append(Vector3(world_src.x, world_src.y, kind_id))


## Point on the gate's edge (local) toward a direction from its centre.
func _edge_point(dir: Vector2) -> Vector2:
	var hw: float = size.x * 0.5 + 1.0
	var hh: float = size.y * 0.5 + 1.0
	var tx: float = hw / absf(dir.x) if absf(dir.x) > 0.001 else INF
	var ty: float = hh / absf(dir.y) if absf(dir.y) > 0.001 else INF
	return dir * minf(tx, ty)


## A marching dashed light ray from a source into the gate: this light is what keeps it shut.
func _draw_ray(src_world: Vector2, kind_id: float, a: float, red: bool) -> void:
	var src: Vector2 = src_world - pos
	var dist: float = src.length()
	if dist < 12.0:
		return
	var dir: Vector2 = src / dist
	var end: Vector2 = _edge_point(dir)
	var start: Vector2 = src - dir * 7.0
	var length: float = (start - end).length()
	if length < 3.0:
		return
	var step: Vector2 = (end - start) / length
	var c_ray: Color = PAL["gold"] as Color if kind_id == RAY_LANTERN else PAL["apricot"] as Color
	var c_void: Color = PAL["void"] as Color
	var side: Vector2 = Vector2(0.0, 1.0) if absf(step.x) >= absf(step.y) else Vector2(1.0, 0.0)
	var march: float = 0.0 if red else _clock * 10.0
	for i: int in range(int(length)): # 1 px dashes with a dark drop, drifting into the gate (was a 3-layer ray)
		if posmod(int(floorf(float(i) - march)), 6) >= 3:
			continue
		var p: Vector2 = (start + step * float(i)).round()
		draw_rect(Rect2(p + side, Vector2.ONE), Color(c_void, 0.5 * a))
		draw_rect(Rect2(p, Vector2.ONE), Color(c_ray, a))
	LxTellFx.dot(self, end.round(), PAL["cream"] as Color, a)


## How many sun-pips (per side) are still lit: they go dark exactly as the gate opens.
func _sun_level(slots: int) -> int:
	if lit_level < threshold or slots <= 0:
		return 0
	var span: float = maxf(0.05, (1.05 - threshold) / float(slots))
	return clampi(1 + int(floorf((lit_level - threshold) / span)), 1, slots)


func _draw_cues_closed(w: float, h: float, pw: float, red: bool) -> void:
	var horiz: bool = w >= h
	var half_long: float = (w if horiz else h) * 0.5
	var along: Vector2 = Vector2.RIGHT if horiz else Vector2.DOWN
	var c_void: Color = PAL["void"] as Color
	var c_night: Color = PAL["night"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_cream: Color = PAL["cream"] as Color
	# Sun-pips around the moon crest: one pair per step of light still on the gate.
	var slots: int = 0
	while 8.0 + 6.0 * float(slots) + 3.0 <= half_long - pw - 1.0:
		slots += 1
	var lvl: int = _sun_level(slots)
	var flare_on: bool = _flare_t > 0.0 # steady while the flare lasts (was an 8 Hz strobe)
	for i: int in range(slots):
		var lit_pip: bool = i < lvl
		for sgn: float in [-1.0, 1.0]:
			var c: Vector2 = (along * sgn * (8.0 + 6.0 * float(i))).round()
			if lit_pip: # a 3x3 pip with a 1 px drop (no 5x5 dark box)
				draw_rect(Rect2(c + Vector2(-1.0, 2.0), Vector2(4.0, 1.0)), Color(c_void, 0.6))
				draw_rect(Rect2(c - Vector2.ONE, Vector2(3.0, 3.0)), c_cream if flare_on else c_gold)
				draw_rect(Rect2(c, Vector2.ONE), c_cream)
			else:
				draw_rect(Rect2(c, Vector2.ONE), c_night)
	# Shadow seeps from the joints as the light on it fades toward the threshold.
	var near: float = clampf(1.0 - (lit_level - threshold) / 0.3, 0.0, 1.0)
	if near > 0.05:
		var cross: Vector2 = Vector2.DOWN if horiz else Vector2.RIGHT
		var cross_half: float = (h if horiz else w) * 0.5
		var c_plum: Color = PAL["plum"] as Color
		for k: int in range(4):
			var u: float = (float(k) + 0.5) / 4.0 - 0.5
			var drift: float = 0.0 if red else fposmod(_clock * 5.0 + float(k) * 2.3, 5.0)
			for sgn2: float in [-1.0, 1.0]:
				var base: Vector2 = along * roundf(u * (half_long * 2.0 - pw * 2.0)) + cross * sgn2 * (cross_half + 1.0 + roundf(drift * near))
				draw_rect(Rect2(base.round(), Vector2(2.0, 1.0) if not horiz else Vector2(1.0, 2.0)), Color(c_plum if k % 2 == 0 else c_void, 0.75 * near))
	# Flare: a gold rim when new light lands on the gate (steady, dimmer rim when flashes are reduced).
	if _flare_t > 0.0:
		var fa: float = (0.45 if red else 0.9) * clampf(_flare_t / 0.45, 0.0, 1.0)
		var x0: float = floorf(-w * 0.5)
		var y0: float = floorf(-h * 0.5)
		draw_rect(Rect2(x0 - 1.0, y0 - 1.0, w + 2.0, h + 2.0), Color(c_gold, fa), false, 1.0)


func is_solid() -> bool:
	return active and not opened


func blocks_sight() -> bool:
	return is_solid()


func get_solid_rect() -> Rect2:
	return rect_at(pos) if is_solid() else Rect2()


func save_state() -> Dictionary:
	var d: Dictionary = super.save_state()
	if persist:
		d["opened"] = opened
	return d


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	if persist and d.has("opened"):
		opened = bool(d["opened"])
		powered = opened
		z_index = -4 if opened else 0
	queue_redraw()


func _draw_gatepost(rect: Rect2, c_void: Color, c_night: Color, c_dusk: Color, c_plum: Color, c_mauve: Color, c_stone: Color, c_sky: Color, c_ice: Color, c_cream: Color) -> void:
	var r := Rect2(rect.position.round(), rect.size.round())
	# Grounded drop shadow under obsidian post
	draw_rect(Rect2(r.position.x + 1.0, r.end.y, r.size.x, 2.0), Color(c_void, 0.38))
	draw_rect(r, c_void)
	draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, maxf(1.0, r.size.x - 2.0), maxf(1.0, r.size.y - 2.0)), c_night)
	draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, maxf(1.0, r.size.x - 2.0), maxf(1.0, r.size.y - 4.0)), c_dusk)
	draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, maxf(1.0, r.size.x - 2.0), 1.0), c_stone)
	draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, 1.0, maxf(1.0, r.size.y - 3.0)), c_mauve)
	if r.size.y >= 8.0:
		draw_rect(Rect2(r.position.x + 1.0, floorf(r.get_center().y), maxf(1.0, r.size.x - 2.0), 1.0), c_plum)
	# Ornate wrought-iron crescent-moon finial perched atop post
	var fx: float = floorf(r.get_center().x)
	var fy: float = r.position.y - 4.0
	draw_rect(Rect2(fx - 3.0, fy, 7.0, 5.0), c_void)
	draw_rect(Rect2(fx - 2.0, fy + 3.0, 5.0, 1.0), c_plum)
	draw_rect(Rect2(fx - 2.0, fy + 1.0, 1.0, 2.0), c_ice)
	draw_rect(Rect2(fx + 2.0, fy + 1.0, 1.0, 2.0), c_sky)
	draw_rect(Rect2(fx - 1.0, fy + 2.0, 3.0, 1.0), c_sky)
	draw_rect(Rect2(fx - 2.0, fy + 1.0, 1.0, 1.0), c_cream)


func _draw() -> void:
	var w: float = roundf(size.x)
	var h: float = roundf(size.y)
	var x0: float = floorf(-w * 0.5)
	var y0: float = floorf(-h * 0.5)
	var c_void: Color = PAL["void"] as Color
	var c_night: Color = PAL["night"] as Color
	var c_dusk: Color = PAL["dusk"] as Color
	var c_plum: Color = PAL["plum"] as Color
	var c_mauve: Color = PAL["mauve"] as Color
	var c_stone: Color = PAL["stone"] as Color
	var c_sky: Color = PAL["sky"] as Color
	var c_ice: Color = PAL["ice"] as Color
	var c_cream: Color = PAL["cream"] as Color
	var red: bool = LxHudFx.flash_reduced()
	var horiz: bool = w >= h
	var pw: float = clampf(floorf(minf(w, h) * 0.34), 5.0, 7.0)

	if opened:
		# Recessed threshold sill + ornate obsidian gateposts with crescent-moon finials
		if horiz:
			draw_rect(Rect2(x0 + pw, y0 + h - 4.0, maxf(2.0, w - pw * 2.0), 3.0), Color(c_void, 0.36))
			draw_rect(Rect2(x0 + pw, y0 + h - 3.0, maxf(2.0, w - pw * 2.0), 1.0), c_dusk)
			_draw_gatepost(Rect2(x0, y0, pw, h), c_void, c_night, c_dusk, c_plum, c_mauve, c_stone, c_sky, c_ice, c_cream)
			_draw_gatepost(Rect2(x0 + w - pw, y0, pw, h), c_void, c_night, c_dusk, c_plum, c_mauve, c_stone, c_sky, c_ice, c_cream)
		else:
			draw_rect(Rect2(x0 + 2.0, y0 + pw, maxf(2.0, w - 4.0), maxf(2.0, h - pw * 2.0)), Color(c_void, 0.30))
			_draw_gatepost(Rect2(x0, y0, w, pw), c_void, c_night, c_dusk, c_plum, c_mauve, c_stone, c_sky, c_ice, c_cream)
			_draw_gatepost(Rect2(x0, y0 + h - pw, w, pw), c_void, c_night, c_dusk, c_plum, c_mauve, c_stone, c_sky, c_ice, c_cream)
		# Subtle floating shadow-wisp pips drifting between the open gateposts
		var span: float = maxf(4.0, (w if horiz else h) - pw * 2.0 - 2.0)
		for wi: int in range(3):
			var u: float = (float(wi) + 0.5) / 3.0 - 0.5
			var bob: float = 0.0 if red else roundf(sin(_clock * 2.6 + float(wi) * 2.1) * 1.6)
			var wp: Vector2 = Vector2(roundf(u * span), bob) if horiz else Vector2(bob, roundf(u * span))
			draw_rect(Rect2(wp - Vector2.ONE, Vector2(3.0, 3.0)), Color(c_void, 0.45))
			draw_rect(Rect2(wp, Vector2(2.0, 2.0)), c_plum if wi != 1 else c_mauve)
			draw_rect(Rect2(wp, Vector2.ONE), c_sky if wi == 1 else c_mauve)
		return

	# Every light holding the gate shut shines a ray into it (drawn under the stone).
	if _cue_w > 0.0:
		for r: Vector3 in _rays:
			_draw_ray(Vector2(r.x, r.y), r.z, _cue_w, red)
		for t: Vector2 in _threads:
			_draw_thread(t, _cue_w, red)
		if _socket != Vector2.INF:
			_draw_socket(_cue_w, red)
	# Solid midnight-stone moon-crest barrier sealed by light
	draw_rect(Rect2(x0 + 1.0, y0 + h, w - 2.0, 3.0), Color(c_void, 0.40))
	draw_rect(Rect2(x0, y0, w, h), c_void)
	# Recessed dark south foundation course
	var base_h: float = minf(4.0, floorf(h * 0.25))
	draw_rect(Rect2(x0 + 1.0, y0 + h - base_h, w - 2.0, base_h - 1.0), c_night)
	# Main midnight-stone wall body + sunlit bevelled coping
	draw_rect(Rect2(x0 + 1.0, y0 + 1.0, w - 2.0, maxf(3.0, h - base_h - 1.0)), c_dusk)
	draw_rect(Rect2(x0 + 1.0, y0 + 1.0, w - 2.0, 1.0), c_mauve)
	draw_rect(Rect2(x0 + 1.0, y0 + 1.0, 1.0, maxf(2.0, h - base_h - 1.0)), c_plum)
	# Sculpted staggered masonry stonework courses
	var row_y: float = y0 + 4.0
	var row_i: int = 0
	while row_y < y0 + h - base_h - 1.0:
		draw_rect(Rect2(x0 + 2.0, row_y, w - 4.0, 1.0), c_night)
		var bx: float = x0 + 4.0 + (3.0 if row_i % 2 == 1 else 0.0)
		while bx < x0 + w - 4.0:
			draw_rect(Rect2(bx, row_y - 3.0, 1.0, 3.0), c_night)
			draw_rect(Rect2(bx + 1.0, row_y - 3.0, 2.0, 1.0), c_plum)
			bx += 6.0
		row_y += 4.0
		row_i += 1
	# Flanking obsidian gateposts with crescent-moon finials framing the wall
	if horiz:
		_draw_gatepost(Rect2(x0, y0, pw, h), c_void, c_night, c_dusk, c_plum, c_mauve, c_stone, c_sky, c_ice, c_cream)
		_draw_gatepost(Rect2(x0 + w - pw, y0, pw, h), c_void, c_night, c_dusk, c_plum, c_mauve, c_stone, c_sky, c_ice, c_cream)
	else:
		_draw_gatepost(Rect2(x0, y0, w, pw), c_void, c_night, c_dusk, c_plum, c_mauve, c_stone, c_sky, c_ice, c_cream)
		_draw_gatepost(Rect2(x0, y0 + h - pw, w, pw), c_void, c_night, c_dusk, c_plum, c_mauve, c_stone, c_sky, c_ice, c_cream)

	# Central carved Moon-Crest bezel medallion
	draw_rect(Rect2(-5.0, -5.0, 10.0, 10.0), c_void)
	draw_rect(Rect2(-4.0, -4.0, 8.0, 8.0), c_night)
	draw_rect(Rect2(-4.0, -4.0, 8.0, 1.0), c_plum)
	LxToyDraw.draw_tone_crest(self, Vector2.ZERO, "dusk", lit_level >= threshold)
	if lit_level >= threshold:
		draw_rect(Rect2(-4.0, y0 + 1.0, 8.0, 1.0), c_cream if (red or sin(_clock * 3.0) > 0.0) else c_ice)
	_draw_cues_closed(w, h, pw, red)
	_draw_signal_pulses()
