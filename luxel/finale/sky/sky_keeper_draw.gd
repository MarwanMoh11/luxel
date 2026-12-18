extends RefCounted
## Drawing for the finale Keeper (LxSkyKeeper): his body from his own sheet (no old-fight overlays), and, on the
## controller's overlay above the night, every tell: hazards, the rush lane, the inhale's pull, the hurled chunk's
## line, his falling dark essence (FINALE3: never a bell), the stolen lights he spills. 2 px clusters on the world grid; Reduced Flashes respected.

const D := preload("res://luxel/finale/sky/sky_draw.gd")
const Ess := preload("res://luxel/finale/sky/sky_essence_draw.gd")


static func c(key: String, a: float = 1.0) -> Color:
	var col: Color = LxPalette.color(key)
	col.a = a
	return col


static func body_name(k: LxSkyKeeper) -> String:
	var sheet: LxSpriteSheet = k._sprite_sheet
	var n: String = k.body_anim
	if n.is_empty() or (k.sky() and n == "guard_p2"):
		if k.sky() and sheet != null and sheet.animations.has("float"):
			n = "float"
		else:
			n = "guard_p2"
	if sheet != null and not sheet.animations.has(n):
		n = "guard_p2"
	return n


static func draw_keeper(k: LxSkyKeeper) -> void:
	if k.hidden_t > 0.0:
		return
	var sheet: LxSpriteSheet = k._sprite_sheet
	var air := Vector2(0.0, -roundf(k.lift))
	if k.sky() or k.lift > 1.0:
		var sw: float = clampf(22.0 - k.lift * 0.2, 10.0, 22.0)
		k.draw_rect(Rect2(Vector2(-sw * 0.5, -1.0).round(), Vector2(roundf(sw), 2.0)), c("void", 0.45))
	var mod: Color = k._sprite_tint
	if k.flash_t > 0.0 and not LxHudFx.flash_reduced():
		mod = Color(1.7, 1.55, 1.3, 1.0)
	if k.lift < -8.0:
		mod.a = clampf(1.0 + (k.lift + 8.0) / 40.0, 0.0, 1.0) # sinking into the clouds
	var t: float = k.body_t if k.body_t >= 0.0 else k.vis_t
	var name: String = body_name(k)
	if sheet != null:
		sheet.draw_actor(k, air, name, Vector2.from_angle(k.facing), t, mod)
	# his cracks: the light he ate breaking out of him as he is hurt (more cracks the lower he is)
	var hurt: float = 1.0 - clampf(k.hp / maxf(1.0, k.max_hp), 0.0, 1.0)
	if k.lift >= -8.0 and (k.mode != "hold" or k.beaten):
		_cracks(k, air, hurt if not k.beaten else 1.0)


static func _cracks(k: LxSkyKeeper, air: Vector2, hurt: float) -> void:
	var n: int = int(hurt * 5.0 + (2.0 if k.state == LxEnemyBrain.State.STAGGER else 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i: int in mini(n, 7):
		var p: Vector2 = air + Vector2(rng.randi_range(-7, 7), rng.randi_range(-52, -14))
		var dir: Vector2 = Vector2.from_angle(rng.randf() * TAU)
		var len: int = rng.randi_range(3, 6)
		var flick: bool = LxHudFx.flash_reduced() or int(k.vis_t * 7.0 + float(i)) % 3 != 0
		for s: int in len:
			var q: Vector2 = (p + dir * float(s * 2)).round()
			k.draw_rect(Rect2(q, Vector2(2.0, 2.0)), c("gold" if flick else "apricot", 0.9))


# ---- the overlay (above the night): tells and pickups ---------------------------------------------------------

static func draw_overlay(ci: CanvasItem, k: LxSkyKeeper) -> void:
	if k == null or not is_instance_valid(k):
		return
	var fred: bool = LxHudFx.flash_reduced()
	var clk: float = k.vis_t
	k.hazards.draw(ci, Vector2.ZERO, clk, fred)

	match k.atk:
		"rush": _rush(ci, k)
		"inhale": _inhale(ci, k, clk, fred)
		"hurl": _hurl(ci, k)
		"dive": _dive(ci, k, clk)
		"essence": pass # FINALE3: drawn on the overlay above the clouds (draw_essence)
		"toll", "toll_x":
			if k.step_id == "tell":
				_toll_preview(ci, k, k.pos, clk)
				if k.atk == "toll_x":
					var o: Vector2 = k.clamp_arena(k.arena.get_center() * 2.0 - k.pos, 30.0)
					_toll_preview(ci, k, o, clk)
					Ess.whorl(ci, o, clk)
		"snuff":
			if k.step_id in ["tell", "commit"]:
				var lp: Vector2 = k.lantern_pool()
				var pulse: float = 0.5 + 0.5 * sin(clk * 8.0)
				if lp.is_finite():
					D.ring_px(ci, lp, LxSkyHazards.SAFE_POOL_R, c("gold", 0.55 + 0.4 * pulse))



static func _rush(ci: CanvasItem, k: LxSkyKeeper) -> void:
	if not k.mv.has("b") or k.step_id == "recover":
		return
	var a: Vector2 = k.mv["a"] as Vector2
	var b: Vector2 = k.mv["b"] as Vector2
	var u: float = clampf(k.mt / maxf(0.01, k.tell(float(k.mv.get("tell_len", 0.72)))), 0.0, 1.0) if k.step_id == "tell" else 1.0
	var locked := u >= 0.65
	D.lane(ci, a, b, LxSkyKeeper.Moves.RUSH_W, c("wine", 0.30 + 0.25 * u), c("cream" if locked else "rose"))


static func _toll_preview(ci: CanvasItem, k: LxSkyKeeper, at: Vector2, clk: float) -> void:
	var u: float = clampf(k.mt / maxf(0.01, k.tell(0.85)), 0.0, 1.0)
	var r: float = 14.0 + 10.0 * u + sin(clk * 10.0) * 1.0
	var gaps: Array[Vector2] = LxSkyKeeper.Moves.gaps_for(k, 0 if at == k.pos else 1, at)
	var tmp := LxSkyHazards.new()
	var h: Dictionary = tmp.ring(at, 0.0, gaps, 0.0, 999.0, r)
	h["age"] = 0.0
	tmp.draw(ci, Vector2.ZERO, clk, true)
	for g: Vector2 in gaps: # the safe ways out, drawn as gold dashes running out through each gap
		D.dots(ci, at + Vector2.from_angle(g.x) * (r + 4.0), at + Vector2.from_angle(g.x) * (r + 4.0 + 26.0 * u), c("gold", 0.8), 5.0)


static func _inhale(ci: CanvasItem, k: LxSkyKeeper, clk: float, fred: bool) -> void:
	var m: Vector2 = k.maw_point()
	if k.step_id == "pull" or k.step_id == "tell":
		var u: float = 1.0 if k.step_id == "pull" else clampf(k.mt / 0.6, 0.0, 1.0)
		# the pull: streaks of light and dust running into the maw from all round (it drinks the room)
		for i: int in 18:
			var a: float = float(i) * TAU / 18.0 + float(i % 3) * 0.2
			var ph: float = fmod(clk * 1.4 + float(i) * 0.37, 1.0)
			var r: float = lerpf(150.0, 16.0, ph) * u
			var p: Vector2 = (k.pos + Vector2(0.0, -24.0) + Vector2.from_angle(a) * Vector2(r, r * 0.7)).round()
			ci.draw_rect(Rect2(p, Vector2(2.0, 2.0)), c("stone" if i % 2 == 0 else "mauve", 0.35 + 0.5 * ph))
		# the bite zone at his feet
		D.ring_px(ci, k.pos, LxSkyKeeper.Moves.BITE_R + LxSkyHazards.WICK_R, c("rose", 0.9))
		# the lantern in Wick's hand leans toward the maw: its flame streams to it (it wants the light: give it)
		var w: LxWick = k.wick()
		if w != null and w.lantern.is_in_hand():
			var from: Vector2 = w.global_position + Vector2(0.0, -10.0)
			var dir: Vector2 = (m - from).normalized()
			for s: int in 4:
				var q: Vector2 = (from + dir * (4.0 + float(s) * 5.0 + fmod(clk * 20.0, 5.0))).round()
				ci.draw_rect(Rect2(q, Vector2(2.0, 2.0)), c("gold", 0.8 - 0.18 * float(s)))
		# the maw glows: a ring of dark with a cold core
		D.ring_px(ci, m, 7.0 + sin(clk * 12.0), c("void", 0.9))
		if not fred:
			D.ring_px(ci, m, 11.0 + fmod(clk * 30.0, 8.0), c("ice", 0.5))
	if k.step_id == "swallow":
		var gl: float = clampf(k.mt / 0.55, 0.0, 1.0)
		D.glow(ci, m, 10.0 + 24.0 * gl, c("gold", 0.6 + 0.4 * gl))


static func _hurl(ci: CanvasItem, k: LxSkyKeeper) -> void:
	if k.step_id != "tell":
		return
	var h: Vector2 = LxSkyKeeper.AirMoves.hand(k)
	var rise: float = float(k.mv.get("chunk_rise", 0.0))
	var src: Vector2 = h + Vector2(0.0, 70.0)
	var cp: Vector2 = src.lerp(h, rise).round()
	D.polygon(ci, PackedVector2Array([cp + Vector2(-7, -4), cp + Vector2(3, -7), cp + Vector2(8, 0), cp + Vector2(2, 6), cp + Vector2(-6, 4)]), c("dusk"))
	ci.draw_rect(Rect2(cp + Vector2(-4.0, -6.0), Vector2(8.0, 2.0)), c("jade"))
	var aim: Vector2 = k.mv.get("aim", k.wpos()) as Vector2
	var lock_at: float = k.tell(LxSkyKeeper.AirMoves.HURL_TELL) - LxSkyKeeper.AirMoves.HURL_LOCK
	var locked: bool = k.mt >= lock_at
	var from: Vector2 = k.pos
	var end := from + (aim - from).normalized() * 390.0
	D.lane(ci, from, end, 26.0, c("wine", 0.25), c("cream" if locked else "rose", 0.8))
	D.ring_px(ci, aim, 13.0, c("gold" if locked else "rose"))


static func _dive(ci: CanvasItem, k: LxSkyKeeper, clk: float) -> void:
	if k.step_id == "sink" or k.step_id == "erupt":
		var r: float = 8.0 + fmod(clk * 40.0, 18.0)
		D.ring_px(ci, k.pos, r, c("ice", 0.7))
		D.ring_px(ci, k.pos, r * 0.6, c("cream", 0.5))


## His dark essence falling and splashing (sky_finale.gd calls it on the overlay, above the clouds and the night).
static func draw_essence(ci: CanvasItem, k: LxSkyKeeper) -> void:
	if k == null or not is_instance_valid(k) or k.atk != "essence" or not k.mv.has("at"):
		return
	_essence(ci, k, k.vis_t)


static func _essence(ci: CanvasItem, k: LxSkyKeeper, clk: float) -> void:
	if not k.mv.has("at"):
		return
	var at: Vector2 = k.mv["at"] as Vector2
	var fall: float = float(k.mv.get("fall", 0.0))
	if k.step_id == "tell":
		var drop: float = pow(1.0 - fall, 1.5) * 170.0 # in view from mid-tell, quickening as it comes
		Ess.drop(ci, at + Vector2(0.0, -drop), 1.0, clk, clampf(fall * 1.4 - 0.3, 0.0, 1.0))
	else:
		Ess.splash(ci, at, float(k.mv.get("landed", 0.0)), clk)
