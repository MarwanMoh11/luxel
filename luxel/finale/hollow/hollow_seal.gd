class_name LxHollowSeal
extends LxInteractable
## What closes the Hollow's ways on (FINALE_HOLLOW / FINALE3 ROOMS). Solid until it opens, drawn with handcrafted
## pixel-art sprites from luxel/art/props/hollow.json so every seal reads clearly without words:
##   look "roots"    gnarled tar roots woven across a neck: every lash snaps strands away (4 stages); opens_on "hits".
##   look "gullet"   sculpted stone-and-tar Maw Arch with interlocking fang jaws & an empty threshold light-basin:
##                   punches only make it shudder; shattering the hanging jar over its basin feeds it light, lighting
##                   the arch & retracting the jaws cleanly into the side pillars (revealing real floor); opens_on "light".
##   look "membrane" resonant acoustic tar-crystal gate bearing an embossed Bell Crest & 2 resonance pips: punches
##                   bounce off with a dull bell echo; two tolls from the linked Belfry Bell split then shatter it.
## Props: look, opens_on, size [w, h], hits (roots), rings (membrane), flag (story flag raised when it opens).

const OPEN_S: float = 0.85
const ATLAS_PATH: String = "res://luxel/art/props/hollow.json"

var look: String = "roots"
var size: Vector2 = Vector2(16.0, 48.0)
var need: int = 4
var got: int = 0               # hits taken / rings heard
var open: bool = false
var _open_t: float = -1.0      # time since it opened (the opening plays)
var _flinch: float = 0.0
var _flinch_dir: float = 1.0
var _taste: float = 0.0        # the gullet drinking freed light before its jaws retract
var _echo_t: float = 0.0       # brief bell-echo ripple when a player lashes the bell gate directly
var _bits: Array[Dictionary] = []
var _sheet: LxSpriteSheet = null


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "hollow_seal"
	look = str(props.get("look", "roots"))
	size = _parse_size(props.get("size", [16.0, 48.0]), Vector2(16.0, 48.0))
	need = int(props.get("hits", props.get("rings", 4)))
	radius = maxf(size.x, size.y) * 0.5
	var fl: String = str(props.get("flag", ""))
	if not fl.is_empty() and Lx.state != null and bool(Lx.state.story_flags.get(fl, false)):
		open = true
		_open_t = 99.0
	z_index = -1 if look == "gullet" else 0
	_sheet = LxSpriteSheet.load_sheet(ATLAS_PATH)


func save_state() -> Dictionary:
	return {"active": active, "open": open, "got": got, "feeding": _taste > 0.0 and not open}


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	got = int(d.get("got", got))
	if bool(d.get("feeding", false)) and not open:
		_taste = 0.01 # rejoin between the jar shattering and the jaws retracting
	if bool(d.get("open", false)) and not open:
		open = true
		_open_t = 99.0
	queue_redraw()


func is_open() -> bool:
	return open


func is_solid() -> bool:
	return not open


func get_solid_rect() -> Rect2:
	return Rect2() if open else Rect2(pos - size * 0.5, size)


func blocks_sight() -> bool:
	return not open


func get_draw_rect() -> Rect2:
	if look == "gullet":
		return Rect2(Vector2(-32.0, -30.0), Vector2(64.0, 48.0))
	return Rect2(-size * 0.5 - Vector2(5.0, 4.0), size + Vector2(10.0, 8.0))


func wants_attention() -> bool:
	return not open and look == "roots"


func on_hit(hit: LxHit) -> bool:
	if hit == null or open:
		return false
	_flinch = 0.22
	_flinch_dir = signf(hit.dir.x) if absf(hit.dir.x) > 0.1 else 1.0
	match look:
		"roots":
			got += 2 if hit.source == "fist_heavy" or hit.is_heavy() else 1
			_spray(4, "plum")
			_emit_sfx("hollow_root_hit")
			if got >= need:
				_open_now()
			elif region != null and region.has_method("save_interactables_to_state"):
				region.call("save_interactables_to_state")
		"gullet":
			_spray(2, "dusk")
			_emit_sfx("hollow_root_hit") # heavy knock: jaws shudder and stay shut
		"membrane":
			_echo_t = 0.45 # dull resonant chime ripple hints that a bell opens it
			_spray(2, "stone")
			_emit_sfx("bolt_wall")
	queue_redraw()
	return true


## The gullet tastes light (a jar shattered over its threshold basin).
func feed_light(_from: Vector2 = Vector2.ZERO) -> void:
	if open or look != "gullet":
		return
	_taste = 0.01
	_emit_sfx("hollow_gulp")


## A bell's toll reached it (LxHollowBell).
func ring(_from: Vector2 = Vector2.ZERO) -> void:
	if open or look != "membrane":
		return
	got += 1
	_flinch = 0.4
	_spray(6, "gold" if got >= need else "stone")
	if got >= need:
		_open_now()
	else:
		_emit_sfx("hollow_membrane_crack")
		if region != null and region.has_method("save_interactables_to_state"):
			region.call("save_interactables_to_state")
	queue_redraw()


func _open_now() -> void:
	if open:
		return
	open = true
	_open_t = 0.0
	_emit_sfx({"roots": "hollow_root_snap", "gullet": "hollow_gulp", "membrane": "hollow_membrane_burst"}.get(look, "seal_break"))
	_spray(10, "plum" if look == "roots" else ("gold" if look == "gullet" else "stone"))
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.1 if LxHudFx.flash_reduced() else 0.2)
		Lx.events.hitstop_requested.emit(0.05)
	var fl: String = str(props.get("flag", ""))
	if not fl.is_empty() and Lx.state != null:
		Lx.state.story_flags[fl] = true
	if region != null and region.has_method("save_interactables_to_state"):
		region.call("save_interactables_to_state")
	_emit_save("hollow_" + id)
	raise_flag_prop()


func _spray(n: int, col: String) -> void:
	for i: int in n:
		var a: float = randf_range(-PI, PI)
		_bits.append({"p": Vector2(randf_range(-size.x * 0.4, size.x * 0.4), randf_range(-size.y * 0.4, size.y * 0.4)),
			"v": Vector2(cos(a) * randf_range(20.0, 60.0), -randf_range(20.0, 70.0)), "t": 0.0, "c": col})


func tick(dt: float) -> void:
	super.tick(dt)
	_flinch = maxf(0.0, _flinch - dt)
	_echo_t = maxf(0.0, _echo_t - dt)
	if _open_t >= 0.0 and _open_t < 99.0:
		_open_t += dt
	if _taste > 0.0 and not open:
		_taste += dt
		if _taste >= 0.7:
			_open_now()
	for i: int in range(_bits.size() - 1, -1, -1):
		var b: Dictionary = _bits[i]
		b["t"] = float(b["t"]) + dt
		var v: Vector2 = b["v"] as Vector2
		v.y += 220.0 * dt
		b["v"] = v
		b["p"] = (b["p"] as Vector2) + v * dt
		if float(b["t"]) > 0.6:
			_bits.remove_at(i)
	queue_redraw()


func get_light_pool() -> Vector4:
	if look == "gullet":
		if open:
			var glow: float = clampf(1.0 - _open_t / 2.2, 0.35, 1.0)
			return Vector4(pos.x, pos.y + 12.0, 46.0 + 18.0 * glow, 0.45 + 0.55 * glow)
		if _taste > 0.0:
			var u: float = clampf(_taste / 0.7, 0.0, 1.0)
			return Vector4(pos.x, pos.y + 6.0, 52.0 + 16.0 * u, 1.2 * u)
	elif look == "membrane" and not open and got > 0:
		return Vector4(pos.x, pos.y, 34.0, 0.45)
	return Vector4.ZERO


# ---- drawing (handcrafted pixel art from hollow.json) ---------------------------------------------------------

func _c(n: String) -> Color:
	return LxPalette.color(n)


func _prop_rect(key: String, idx: int) -> Dictionary:
	if _sheet == null or _sheet.tex == null or not _sheet.props.has(key):
		return {}
	var pinfo: Dictionary = _sheet.props[key] as Dictionary
	var rects: Array = pinfo.get("rects", []) as Array
	if rects.is_empty():
		return {}
	var fi: int = clampi(idx, 0, rects.size() - 1)
	var r: Array = rects[fi] as Array
	var anc: Array = pinfo.get("anchor", [0, 0]) as Array
	return {"src": Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])), "anchor": Vector2(float(anc[0]), float(anc[1]))}


func _draw() -> void:
	var shake: float = roundf(sin(_clock * 70.0) * 2.0 * _flinch / 0.22) * _flinch_dir if _flinch > 0.0 else 0.0
	match look:
		"roots": _draw_roots(shake)
		"gullet": _draw_gullet(shake)
		"membrane": _draw_membrane(shake)
	for b: Dictionary in _bits:
		draw_rect(Rect2((b["p"] as Vector2).round(), Vector2(2.0, 2.0)), _c(str(b["c"])))


func _draw_roots(shake: float) -> void:
	if _sheet == null:
		return
	if open:
		_sheet.draw_prop(self, Vector2.ZERO, "roots_open", _clock, Color.WHITE, 0)
		return
	var stage: int = clampi(int(floor(float(got) * 4.0 / float(maxi(1, need)))), 0, 3)
	_sheet.draw_prop(self, Vector2(shake, 0.0), "roots_barrier", _clock, Color.WHITE, stage)


func _draw_gullet(shake: float) -> void:
	if _sheet == null:
		return
	var part: float = 0.0 if not open else clampf(_open_t / OPEN_S, 0.0, 1.0)
	var lit: float = clampf(_taste / 0.7, 0.0, 1.0) if not open else 1.0
	var jaw_frame: int = int(_clock * 3.0) % 4
	# 1. Retracting interlocking Maw Jaws (clipped cleanly to the archway interior so they vanish INTO the side pillars!)
	if part < 0.99:
		var retract: float = roundf(22.0 * part * part)
		var tint: Color = Color.WHITE.lerp(_c("gold"), lit * 0.45) if not open else Color.WHITE
		var jl: Dictionary = _prop_rect("gullet_jaw_l", jaw_frame)
		if not jl.is_empty():
			var s_l: Rect2 = jl["src"] as Rect2
			var vis_w: float = maxf(0.0, s_l.size.x - retract)
			if vis_w >= 1.0:
				var crop_l := Rect2(s_l.position.x + retract, s_l.position.y, vis_w, s_l.size.y)
				draw_texture_rect_region(_sheet.tex, Rect2(Vector2(-22.0 + shake, -16.0), crop_l.size), crop_l, tint)
		var jr: Dictionary = _prop_rect("gullet_jaw_r", jaw_frame)
		if not jr.is_empty():
			var s_r: Rect2 = jr["src"] as Rect2
			var vis_wr: float = maxf(0.0, s_r.size.x - retract)
			if vis_wr >= 1.0:
				var crop_r := Rect2(s_r.position.x, s_r.position.y, vis_wr, s_r.size.y)
				draw_texture_rect_region(_sheet.tex, Rect2(Vector2(22.0 - vis_wr + shake, -16.0), crop_r.size), crop_r, tint)
		# Golden light seeping through the center jaw seam while drinking the jar's light
		if lit > 0.08 and not open:
			var seam_h: float = roundf(6.0 + 18.0 * lit)
			draw_rect(Rect2(Vector2(-2.0 + shake, -seam_h * 0.5), Vector2(4.0, seam_h)), _c("apricot"))
			draw_rect(Rect2(Vector2(-1.0 + shake, -seam_h * 0.4), Vector2(2.0, seam_h * 0.8)), _c("cream" if lit > 0.6 else "gold"))
	# 2. Sculpted Stone-and-Tar Archway Frame drawn OVER the jaws (floor interior is 100% transparent!)
	var arch_key: String = "gullet_arch_lit" if (open or lit > 0.15) else "gullet_arch"
	var arch_f: int = int(_clock * 4.5) % 4 if arch_key == "gullet_arch_lit" else 0
	var arch_d: Dictionary = _prop_rect(arch_key, arch_f)
	if not arch_d.is_empty():
		var asrc: Rect2 = arch_d["src"] as Rect2
		var aanc: Vector2 = arch_d["anchor"] as Vector2
		draw_texture_rect_region(_sheet.tex, Rect2(Vector2(shake * 0.3, 0.0) - aanc, asrc.size), asrc, Color.WHITE)


func _draw_membrane(shake: float) -> void:
	if _sheet == null:
		return
	var stage: int = 2 if open else (1 if got > 0 else 0)
	var gate_d: Dictionary = _prop_rect("bell_gate", stage)
	if not gate_d.is_empty():
		var gsrc: Rect2 = gate_d["src"] as Rect2
		var ganc: Vector2 = gate_d["anchor"] as Vector2
		draw_texture_rect_region(_sheet.tex, Rect2(Vector2(shake, 0.0) - ganc, gsrc.size), gsrc, Color.WHITE)
	# Brief pixel-stepped bell-echo arc when struck directly (hints: needs sound, not punches)
	if not open and _echo_t > 0.0:
		var u: float = 1.0 - _echo_t / 0.45
		var r: float = roundf(4.0 + 14.0 * u)
		var col: Color = _c("cream" if u < 0.4 else "stone")
		for i: int in 7:
			var ang: float = lerpf(PI * 0.65, PI * 1.35, float(i) / 6.0)
			var p: Vector2 = (Vector2(-6.0, 0.0) + Vector2(cos(ang) * r, sin(ang) * r)).round()
			draw_rect(Rect2(p, Vector2(2.0, 2.0)), col)
