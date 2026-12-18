class_name LxHollowJar
extends LxInteractable
## A jar of stolen light hanging in the Hollow (FINALE_HOLLOW / FINALE3 ROOMS). Drawn with handcrafted pixel-art
## sprites from hollow.json (light_jar / light_jar_big / light_spill) via draw_prop() so LxInteractCue hugs ONLY the
## glass jar (no giant rope-tall oval). Knocking it off drops and shatters it, lighting the floor for good. When
## `feeds` names a hollow_seal (Room 2's Gullet Arch), golden light motes trickle straight down toward the empty basin.
## Props: hang (px), feeds (seal id), big (bool: the gullet jar, a size up).

enum St { HANG, FALL, BROKEN }

const FALL_S: float = 0.30
const BURST_S: float = 0.65
const SETTLE_S: float = 5.0
const SHARD_N: int = 7
const MOTE_N: int = 9
const ATLAS_PATH: String = "res://luxel/art/props/hollow.json"

var st: St = St.HANG
var hang: float = 26.0
var big: bool = false
var _t: float = 0.0
var _sway: float = 0.0
var _sway_ph: float = 0.0
var _shards: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _sheet: LxSpriteSheet = null


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "hollow_jar"
	hang = float(props.get("hang", 26.0))
	big = bool(props.get("big", false))
	radius = 10.0 if big else 9.0
	_sway_ph = absf(pos.x * 0.13 + pos.y * 0.07)
	z_index = 1 if big else 0
	_sheet = LxSpriteSheet.load_sheet(ATLAS_PATH)


func save_state() -> Dictionary:
	return {"active": true, "broken": st == St.BROKEN}


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	active = true
	if bool(d.get("broken", false)):
		st = St.BROKEN
		_t = SETTLE_S + 1.0
	queue_redraw()


func is_broken() -> bool:
	return st == St.BROKEN


func wants_attention() -> bool:
	return st == St.HANG


## Tight bounds around the glass vessel itself (never including 44 px of ceiling cord).
func get_draw_rect() -> Rect2:
	if st == St.BROKEN:
		return Rect2(Vector2(-13.0, -8.0), Vector2(26.0, 14.0))
	var w: float = 19.0 if big else 15.0
	var h: float = 22.0 if big else 18.0
	return Rect2(Vector2(-w * 0.5, -hang - h), Vector2(w, h))


func on_hit(hit: LxHit) -> bool:
	if hit == null or st != St.HANG:
		return false
	knock(hit.dir)
	return true


func knock(dir: Vector2 = Vector2.DOWN) -> void:
	if st != St.HANG:
		return
	st = St.FALL
	_t = 0.0
	_sway = 3.0 * signf(dir.x if absf(dir.x) > 0.1 else 1.0)
	_emit_sfx("hollow_jar_knock")
	if Lx.events != null:
		Lx.events.hitstop_requested.emit(0.04)
	queue_redraw()


func _shatter() -> void:
	st = St.BROKEN
	_t = 0.0
	_emit_sfx("hollow_jar_break")
	_emit_sfx("hollow_light_free")
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.06 if LxHudFx.flash_reduced() else 0.12)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	_shards.clear()
	for i: int in SHARD_N:
		var a: float = PI + float(i) / float(SHARD_N - 1) * PI + rng.randf_range(-0.2, 0.2)
		_shards.append({"p": Vector2(0.0, -2.0), "v": Vector2(cos(a), sin(a) * 0.6) * rng.randf_range(30.0, 64.0) + Vector2(0.0, -30.0),
			"c": "ice" if i % 3 == 0 else "sky", "land": rng.randf_range(-2.0, 4.0)})
	_motes.clear()
	for i: int in MOTE_N:
		_motes.append({"x": rng.randf_range(-9.0, 9.0), "d": rng.randf_range(0.0, 2.6), "s": rng.randf_range(12.0, 22.0),
			"w": rng.randf_range(0.0, TAU)})
	var feed: String = str(props.get("feeds", ""))
	if not feed.is_empty() and region != null and region.has_method("find_interactable"):
		var s: Object = region.call("find_interactable", feed) as Object
		if s != null and s.has_method("feed_light"):
			s.call("feed_light", pos)
	if region != null and region.has_method("save_interactables_to_state"):
		region.call("save_interactables_to_state")
	raise_flag_prop()


func tick(dt: float) -> void:
	super.tick(dt)
	_t += dt
	if st == St.FALL and _t >= FALL_S:
		_shatter()
	if st == St.BROKEN:
		for s: Dictionary in _shards:
			var p: Vector2 = s["p"] as Vector2
			if p.y < float(s["land"]):
				var v: Vector2 = s["v"] as Vector2
				v.y += 240.0 * dt
				s["v"] = v
				s["p"] = p + v * dt
	_sway = move_toward(_sway, 0.0, dt * 4.0)
	queue_redraw()


func get_light_pool() -> Vector4:
	var beat: float = 0.5 + 0.5 * sin(_clock * 2.6 + _sway_ph)
	if st == St.HANG or st == St.FALL:
		var y: float = pos.y - hang * (1.0 - _fall_k()) - 8.0
		return Vector4(pos.x, y, (44.0 if big else 36.0) + 4.0 * beat, 0.65 + 0.14 * beat)
	var fr: bool = LxHudFx.flash_reduced()
	if _t < BURST_S:
		var u: float = _t / BURST_S
		return Vector4(pos.x, pos.y - 4.0, lerpf(126.0, 96.0, u), lerpf(1.5 if fr else 2.0, 1.25, u))
	var k: float = clampf((_t - BURST_S) / SETTLE_S, 0.0, 1.0)
	return Vector4(pos.x, pos.y - 4.0, lerpf(96.0, 78.0, k) + 2.0 * beat, lerpf(1.25, 1.0, k))


func _fall_k() -> float:
	if st == St.HANG:
		return 0.0
	if st == St.BROKEN:
		return 1.0
	var u: float = clampf(_t / FALL_S, 0.0, 1.0)
	return u * u


# ---- drawing --------------------------------------------------------------------------------------------------

func _c(n: String) -> Color:
	return LxPalette.color(n)


func _draw() -> void:
	if st == St.BROKEN:
		_draw_spill()
		return
	var h: float = 22.0 if big else 18.0
	var sx: float = roundf(_sway * sin(_clock * 9.0)) + roundf(sin(_clock * 0.9 + _sway_ph) * 0.6)
	var bot_y: float = roundf(-hang * (1.0 - _fall_k()))
	var top_y: float = bot_y - h
	# Gnarled organic hanging root cord from upper cave dark to the jar's iron loop
	if st == St.HANG:
		var y0: float = top_y - 34.0
		for ry: int in range(int(y0), int(top_y + 2.0), 2):
			var u: float = (float(ry) - y0) / maxf(1.0, top_y - y0)
			var rx: float = roundf(sx * u + sin(float(ry) * 0.25 + _sway_ph) * 0.7)
			draw_rect(Rect2(rx - 1.0, float(ry), 2.0, 2.0), _c("night"))
			if (ry / 2) % 3 == 0:
				draw_rect(Rect2(rx - 1.0, float(ry), 1.0, 2.0), _c("plum"))
	else:
		draw_rect(Rect2(sx - 1.0, top_y - 4.0, 2.0, 4.0), _c("night"))
	# Floor landing shadow under the hanging jar (grows as it falls)
	var sh: float = roundf(4.0 + 3.0 * _fall_k())
	draw_rect(Rect2(-sh, -1.0, sh * 2.0, 2.0), _c("void"))
	# For the jar feeding Room 2's Gullet Arch: tiny golden ember drops trickle down toward the threshold basin!
	if st == St.HANG and not str(props.get("feeds", "")).is_empty():
		for di: int in 2:
			var du: float = fposmod(_clock * 0.65 + float(di) * 0.5, 1.0)
			var dy: float = roundf(lerpf(bot_y + 1.0, -2.0, du))
			var dx: float = roundf(sx * (1.0 - du) + sin(du * TAU) * 1.0)
			var col: String = "cream" if du < 0.35 else ("gold" if du < 0.75 else "apricot")
			draw_rect(Rect2(dx, dy, 1.0, 2.0 if du < 0.7 else 1.0), _c(col))
	# Handcrafted pixel-art hanging jar sprite (drawn via draw_prop so LxInteractCue hugs ONLY the glass jar!)
	if _sheet != null:
		var prop_key: String = "light_jar_big" if big else "light_jar"
		_sheet.draw_prop(self, Vector2(sx, bot_y), prop_key, _clock + _sway_ph)


func _draw_spill() -> void:
	if _sheet != null and _sheet.tex != null and _sheet.props.has("light_spill"):
		var pinfo: Dictionary = _sheet.props["light_spill"] as Dictionary
		var rects: Array = pinfo.get("rects", []) as Array
		if not rects.is_empty():
			var fi: int = int((_clock + _sway_ph) * 4.0) % rects.size()
			var r: Array = rects[fi] as Array
			var anc: Array = pinfo.get("anchor", [13, 8]) as Array
			var src := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
			draw_texture_rect_region(_sheet.tex, Rect2(-Vector2(float(anc[0]), float(anc[1])), src.size), src, Color.WHITE)
	# Flying broken glass shards during the shatter beat
	for s: Dictionary in _shards:
		var p: Vector2 = (s["p"] as Vector2).round()
		draw_rect(Rect2(p, Vector2(2.0, 1.0)), _c(str(s["c"])))
	# Freed light motes drifting upward home
	for m: Dictionary in _motes:
		var age: float = _t - float(m["d"])
		if age < 0.0 or age > 3.2:
			continue
		var y: float = -4.0 - age * float(m["s"])
		var x: float = float(m["x"]) + sin(age * 3.0 + float(m["w"])) * 2.0
		draw_rect(Rect2(Vector2(roundf(x), roundf(y)), Vector2(2.0, 2.0)), _c("gold" if age < 2.0 else "apricot"))
