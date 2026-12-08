class_name LxMvChain
extends LxToy
## The Velvet Vault (1:manor_r10a): the Chandelier's fourth chain. It comes down the ballroom stairwell through a hole in
## the vault's ceiling and the Coral Steward shackled both of its ends to the floor either side of the stair, so it bars
## the way up. Lost Moth #7 hangs in his lamp-cage from the chain over the stair head.
## - Solid across the stair (it is the exit's `locked_door_id`) until cut; light and the lantern pass through it.
## - Its two pins (mv_pin.gd, `pins`) send it their pulls. One pin out on its own: that end jerks, the weight swings onto
##   the other shackle and drives the pin home after `window` seconds. Both pins out within `window` (one stroke of the
##   lantern through both): the chain whips up the stairwell, the cage drops and breaks, `flag` is set
##   (chandelier_chain_cut: in manor_r11 the Chandelier's vault chain starts cracked, luxel/bosses/chandelier/brain.gd).
## Props: pins [w_id, e_id], hole [x,y] (the stairwell, world), cage [x,y] (hanging, world), cage_floor [x,y],
## size [w,h] (the barred span, centred on pos), window (s), flag.

const VAULT_SHEET: String = "res://luxel/art/props/manor_vault.json"
const CUT_ANIM_S: float = 1.6

var cut: bool = false
var hole: Vector2 = Vector2.ZERO
var cage_hang: Vector2 = Vector2.ZERO
var cage_floor: Vector2 = Vector2.ZERO
var window: float = 0.3
var flag: String = "chandelier_chain_cut"
var pin_ids: Array[String] = []
var _out_at: Dictionary = {}       # pin id -> clock when it came out alone
var _jerk: Dictionary = {}         # pin id -> seconds of jerk left
var _cut_t: float = -1.0
var _sheet: LxSpriteSheet = null


func _toy_setup() -> void:
	kind = "mv_chain"
	size = _parse_size(props.get("size", [44.0, 24.0]), Vector2(44.0, 24.0))
	radius = maxf(size.x, size.y) * 0.5
	hole = LxMapFormat.to_vec2(props.get("hole", null), pos + Vector2(0.0, -10.0))
	cage_hang = LxMapFormat.to_vec2(props.get("cage", null), pos)
	cage_floor = LxMapFormat.to_vec2(props.get("cage_floor", null), pos + Vector2(0.0, 24.0))
	window = clampf(float(props.get("window", 0.3)), 0.1, 1.0)
	flag = str(props.get("flag", "chandelier_chain_cut"))
	pin_ids.clear()
	for v: Variant in props.get("pins", []) as Array:
		pin_ids.append(str(v))
	cut = Lx.state != null and bool(Lx.state.story_flags.get(flag, false))
	_cut_t = CUT_ANIM_S if cut else -1.0
	_out_at.clear()
	_jerk.clear()
	_sheet = LxSpriteSheet.load_sheet(VAULT_SHEET)
	z_index = 2
	queue_redraw()


func is_solid() -> bool:
	return active and not cut


func blocks_sight() -> bool:
	return false


func get_solid_rect() -> Rect2:
	return rect_at(pos) if is_solid() else Rect2()


## The ballroom's gold through the stairwell: it leads the eye up the stair and, once the chain is gone, stays.
func get_light_pool() -> Vector4:
	return Vector4(hole.x, hole.y + 26.0, 52.0, 0.95)


func _pin(pid: String) -> LxMvPin:
	if region != null and region.has_method("find_interactable"):
		var it: Variant = region.call("find_interactable", pid)
		if it is LxMvPin:
			return it as LxMvPin
	return null


func on_signal(from_id: String, is_on: bool) -> void:
	if cut or not is_on or not pin_ids.has(from_id):
		return
	_out_at[from_id] = _clock
	_jerk[from_id] = window + 0.25
	for other: String in pin_ids:
		if other != from_id and _out_at.has(other) and _clock - float(_out_at[other]) <= window + 0.0001:
			_do_cut()
			return
	_emit_sfx("harbor_creak")
	queue_redraw()


func _do_cut() -> void:
	cut = true
	_cut_t = 0.0
	_out_at.clear()
	for pid: String in pin_ids:
		var p: LxMvPin = _pin(pid)
		if p != null:
			p.free_out()
	if Lx.state != null:
		Lx.state.story_flags[flag] = true
	set_powered(true)
	emit_power(true)
	_emit_sfx("coupler_snap")
	_emit_sfx("anchor_slam")
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.35 if LxHudFx.shake_enabled() else 0.0)
		Lx.events.narration_requested.emit("ISL1_MN_CHAIN_CUT", "title", 3.0)
	_emit_save("chandelier_chain_cut")
	queue_redraw()


func tick(dt: float) -> void:
	super.tick(dt)
	if not cut:
		for pid: String in _out_at.keys():
			if _clock - float(_out_at[pid]) > window:
				_out_at.erase(pid)
				var p: LxMvPin = _pin(pid)
				if p != null:
					p.slam_back()
	for pid: String in _jerk.keys():
		_jerk[pid] = float(_jerk[pid]) - dt
		if float(_jerk[pid]) <= 0.0:
			_jerk.erase(pid)
	if _cut_t >= 0.0 and _cut_t < CUT_ANIM_S:
		_cut_t = minf(CUT_ANIM_S, _cut_t + dt)
		if _cut_t >= 0.45 and _cut_t - dt < 0.45:
			_emit_sfx("shell_snap")
		if _cut_t >= 0.7 and _cut_t - dt < 0.7:
			_emit_sfx("prop_chime")
	queue_redraw()


# ------------------------------------------------------------------------------------------------------------- drawing
func _chain(a: Vector2, b: Vector2, sway: float) -> void:
	var c_void: Color = PAL["void"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_apr: Color = PAL["apricot"] as Color
	var c_mauve: Color = PAL["mauve"] as Color
	var d: Vector2 = b - a
	var n: int = maxi(1, int(d.length() / 4.0))
	var perp: Vector2 = Vector2(-d.y, d.x).normalized() if d.length() > 0.1 else Vector2.RIGHT
	for i: int in range(n + 1):
		var t: float = float(i) / float(n)
		var sag: float = sin(t * PI) * sway
		var p: Vector2 = (a + d * t + perp * sag).round()
		draw_rect(Rect2(p + Vector2(-1.0, -1.0), Vector2(3.0, 3.0)), c_void)
		if i % 2 == 0:
			draw_rect(Rect2(p + Vector2(-1.0, -1.0), Vector2(2.0, 2.0)), c_apr)
			draw_rect(Rect2(p + Vector2(-1.0, -1.0), Vector2.ONE), c_gold)
		else:
			draw_rect(Rect2(p, Vector2.ONE), c_mauve)


func _draw_hole(h: Vector2) -> void:
	var c_void: Color = PAL["void"] as Color
	# the stairwell's mouth: a dark opening with a gilt rim, the ballroom's gold falling through it
	draw_rect(Rect2(h + Vector2(-9.0, -4.0), Vector2(18.0, 7.0)), c_void)
	draw_rect(Rect2(h + Vector2(-10.0, -5.0), Vector2(20.0, 1.0)), PAL["gold"] as Color)
	draw_rect(Rect2(h + Vector2(-10.0, 3.0), Vector2(20.0, 1.0)), PAL["apricot"] as Color)
	var red: bool = LxHudFx.flash_reduced()
	for i: int in range(3):
		var y: float = fposmod((_clock if not red else 0.0) * 9.0 + float(i) * 7.0, 20.0)
		draw_rect(Rect2(h + Vector2(-5.0 + float(i) * 5.0, 4.0 + y), Vector2.ONE), Color(PAL["gold"] as Color, 0.6 * (1.0 - y / 20.0)))


func _draw_cage(at: Vector2, broken: bool, swing: float) -> void:
	var key: String = "moth_cage_broken" if broken else "moth_cage"
	if _sheet != null:
		_sheet.draw_prop(self, at + Vector2(swing, 0.0), key, 0.0)
	if broken:
		return
	# the captive moth's glow inside the bars
	var red: bool = LxHudFx.flash_reduced()
	var flick: float = 0.0 if red else sin(_clock * 7.0) * 0.5 + 0.5
	var mp: Vector2 = (at + Vector2(swing, -7.0)).round()
	draw_rect(Rect2(mp + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), Color(PAL["cream"] as Color, 0.7 + 0.3 * flick))
	draw_rect(Rect2(mp, Vector2.ONE), PAL["gold"] as Color)


func _draw() -> void:
	var h: Vector2 = (hole - pos).round()
	_draw_hole(h)
	var red: bool = LxHudFx.flash_reduced()
	var lugs: Array[Vector2] = []
	var jerks: Array[float] = []
	for pid: String in pin_ids:
		var p: LxMvPin = _pin(pid)
		if p != null:
			lugs.append(p.origin_pos - pos + Vector2(0.0, -4.0))
			jerks.append(float(_jerk.get(pid, 0.0)) if not cut else 0.0)
	var hang: Vector2 = cage_hang - pos
	var mid: Vector2 = hang + Vector2(0.0, -17.0)
	var floor_p: Vector2 = cage_floor - pos
	var sway: float = 0.0 if red else sin(_clock * 1.6)
	# the chain: from each shackle it sags to the middle of the stair head, and from there runs up the stairwell
	if not cut or _cut_t < 0.6:
		var k: float = 0.0 if not cut else clampf(_cut_t / 0.45, 0.0, 1.0)
		var m: Vector2 = mid.lerp(h, k * k)
		for i: int in range(lugs.size()):
			var lug: Vector2 = lugs[i]
			if jerks[i] > 0.0:
				lug += Vector2(0.0, -3.0 * minf(1.0, jerks[i] * 3.0))
			var a: Vector2 = lug.lerp(m, k * k)
			_chain(a, m, (4.0 if lugs[i].x < mid.x else -4.0) * (1.0 - k) + (2.0 if jerks[i] > 0.0 else 0.0))
		_chain(m, h, 0.0)
	# the lamp-cage: hangs from the chain's middle, drops when it goes, lies broken in front of the stair
	if not cut:
		_draw_cage(hang, false, roundf(sway))
	elif _cut_t < 0.45:
		var f: float = clampf((_cut_t - 0.1) / 0.3, 0.0, 1.0)
		_draw_cage(hang.lerp(floor_p, f * f).round(), false, 0.0)
	else:
		_draw_cage(floor_p, true, 0.0)
	if cut:
		# a stub of broken chain left swinging in the stairwell
		_chain(h, h + Vector2(0.0 if red else sin(_clock * 3.0) * 1.5, 10.0), 0.0)
		if _cut_t < 1.2 and not red:
			for i: int in range(6):
				var t: float = _cut_t * 1.4 + float(i) * 0.13
				var dp: Vector2 = h + Vector2(float(i * 5 - 12), fposmod(t * 40.0, 34.0))
				draw_rect(Rect2(dp.round(), Vector2.ONE), Color(PAL["stone"] as Color, 0.7))
