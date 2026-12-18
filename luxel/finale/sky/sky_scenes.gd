extends RefCounted
## The finale's set pieces (static; state in LxSkyFinale.sd). All letterboxed through LxCinematic (HUD out, Wick
## held, crisp eased zoom), every flash and shake scaled down under Reduced Flashes.
##   return   the Keeper climbs back up out of the tar (his `climb` frames), rumble, his eye: SCORE "hopeless"
##   skyfall  he roars, raises the bell, slams: cracks of light run out across the floor, the room is cut into tiles
##            that drop away below as the fight climbs through the clouds; Bell Isle far below: SCORE "sky"
##   burst    he swells with every light he ate, cracks blaze, he bursts; the lights fly home to the island below
##   dawn     the first dawn over Bell Isle; the camera eases out over the whole island
##   stinger  the sea at dawn: his bell crown sinks; in the dark water one eye opens. Then the card.

const Homes := preload("res://luxel/finale/sky/sky_homes.gd")
const SEA := preload("res://luxel/finale/sky/art/sea.png")
const CROWN := preload("res://luxel/finale/sky/art/crown.png")
const Rise := preload("res://luxel/enemies/curfew_keeper/rise_fx.gd")
const RETURN_CLIMB := Rise.SPREAD_S + Rise.RISE_S
const SF_ROAR: float = 1.4
const SF_RAISE: float = 0.55
const SF_SLAM: float = 1.95
const SF_END: float = 7.4
const BURST_AT: float = 1.8
const BURST_END: float = 5.0
const DAWN_END: float = 6.5
const STING_END: float = 3.8
const CELL: int = 16


static func c(key: String, a: float = 1.0) -> Color:
	var col: Color = LxPalette.color(key)
	col.a = a
	return col


static func _fred() -> bool:
	return LxHudFx.flash_reduced()


static func _shake(v: float) -> void:
	if Lx.events != null:
		Lx.events.shake_requested.emit(v * (0.5 if _fred() else 1.0))


static func _sfx(id: String, at: Vector2) -> void:
	if Lx.events != null:
		Lx.events.sfx_requested.emit(id, at, false)


static func _once(f: LxSkyFinale, key: String) -> bool:
	if f.sd.has(key):
		return false
	f.sd[key] = true
	return true


# ---- return: he climbs back up -------------------------------------------------------------------------------

static func start_return(f: LxSkyFinale) -> void:
	f.sd = {}
	var w: LxWick = f.wick()
	f._spawn_old_keeper(true)
	var pool := Rise.new()
	var ripple := Rise.new()
	ripple.over = true
	ripple.keeper = f.old_keeper
	ripple.position = f.climb_at
	f.old_keeper.add_child(pool)
	f.overlay.add_child(ripple)
	f.sd["rise"] = [pool, ripple]
	LxCinematic.begin(f, (f.climb_at - w.global_position).normalized() if w != null else Vector2.UP, 0.3)
	LxCinematic.zoom(1.0, 0.0)
	if Lx.camera != null and is_instance_valid(Lx.camera) and w != null:
		# SKYFIX2: frame both, his crown as he rises (~70 px over his feet) and Wick, so neither leaves the shot
		var top: float = f.climb_at.y - 76.0
		var bot: float = w.global_position.y + 16.0
		Lx.camera.set_cinematic_focus(Vector2((f.climb_at.x + w.global_position.x) * 0.5, (top + bot) * 0.5), 0.7)
	f.music.play("hopeless")


static func tick_return(f: LxSkyFinale, _dt: float) -> void:
	var k: LxCurfewKeeperBrain = f.old_keeper
	if k == null or not is_instance_valid(k):
		f._go("hopeless")
		return
	for fx: Rise in f.sd.rise:
		fx.t = f.t
		fx.queue_redraw()
	k.set_meta(&"stage_anim_t", clampf(f.t - Rise.SPREAD_S, 0.0, Rise.RISE_S))
	k.queue_redraw()
	for at: float in [0.35, 1.1, 1.9, 2.6]:
		if f.t >= at and _once(f, "rumble%.2f" % at):
			_shake(0.05 + at * 0.02)
			_sfx("keeper_idle", k.pos)
	if f.t >= RETURN_CLIMB and _once(f, "eye"):
		_sfx("keeper_scream", k.pos)
		_shake(0.10)
	if f.t >= RETURN_CLIMB + 0.6:
		for fx: Rise in f.sd.rise:
			fx.queue_free()
		f._go("brood") # round 2: he rings his bell, still under the letterbox (sky_flow.gd)


# ---- skyfall: the ground explodes and the fight rises into the night ------------------------------------------

static func start_skyfall(f: LxSkyFinale) -> void:
	f.sd = {"cracks": []}
	var k: LxSkyKeeper = f.keeper
	k.hold(true)
	k.body_anim = "phase2"; k.body_t = 0.0
	var w: LxWick = f.wick()
	LxCinematic.begin(f, (k.pos - w.global_position).normalized() if w != null else Vector2.UP, 0.3)
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.set_cinematic_focus(k.pos + Vector2(0.0, -20.0), 0.6)
	_sfx("keeper_scream", k.pos)
	_shake(0.10)


static func tick_skyfall(f: LxSkyFinale, dt: float) -> void:
	var k: LxSkyKeeper = f.keeper
	var w: LxWick = f.wick()
	var t: float = f.t
	k.queue_redraw()
	if t < SF_ROAR:
		k.body_anim = "phase2"; k.body_t = t * 1.0
	elif t < SF_SLAM:
		k.body_anim = "cap_tell"; k.body_t = t - SF_ROAR
	else:
		k.body_anim = "cap_commit" if t < SF_SLAM + 0.5 else "float"; k.body_t = t - SF_SLAM
	if t >= SF_SLAM and _once(f, "slam"):
		_slam(f)
	if t >= SF_SLAM:
		var u: float = t - SF_SLAM
		_grow_cracks(f, dt)
		f.back.cell_t = u
		# the climb: clouds stream past below, faster, then settle
		f.back.rise_v = 260.0 * clampf(u / 0.8, 0.0, 1.0) * clampf((SF_END - 0.8 - t) / 2.0, 0.0, 1.0)
		var lift: float = clampf((u - 0.5) / 2.0, 0.0, 1.0)
		k.lift = lerpf(0.0, 12.0, lift) + sin(t * 3.0) * 2.0 * lift
		if u >= 0.5 and _once(f, "float"):
			if w != null:
				w.set_meta(&"lx_float", true)
			LxCinematic.zoom(LxCinematic.WANT, 2.2)
		# Wick and the Keeper drift to their places in the air (eased, inside the letterbox)
		var kp: Vector2 = f.floor_rect.get_center() + Vector2(0.0, -f.floor_rect.size.y * 0.16)
		var wp: Vector2 = f.floor_rect.get_center() + Vector2(0.0, f.floor_rect.size.y * 0.24)
		var e: float = clampf((u - 1.0) / 3.5, 0.0, 1.0)
		e = e * e * (3.0 - 2.0 * e)
		if not f.sd.has("from_k"):
			f.sd.from_k = k.pos
			f.sd.from_w = w.global_position
		k.pos = (f.sd.from_k as Vector2).lerp(kp, e)
		k.position = k.pos.round()
		if w != null:
			w.global_position = (f.sd.from_w as Vector2).lerp(wp, e)
		if u >= 0.5 and _once(f, "follow"):
			Lx.camera.set_cinematic_focus(kp.lerp(wp, 0.5) - Vector2(0, 20), 1.8)
	if t >= SF_END - 0.9 and _once(f, "zoom_back"):
		LxCinematic.zoom(1.0, 0.8)
	if t >= SF_END:
		f.back.rise_v = 0.0
		f.back.bank_on = true
		f.sd.erase("cracks")
		LxCinematic.end(0.35)
		if Lx.camera != null and is_instance_valid(Lx.camera):
			Lx.camera.clear_cinematic_focus(0.4)
		k.lift = 10.0
		k.body_anim = ""
		f._enter_sky_now()


static func _slam(f: LxSkyFinale) -> void:
	var k: LxSkyKeeper = f.keeper
	var w: LxWick = f.wick()
	_shake(0.32)
	_sfx("keeper_cap", k.pos)
	_sfx("keeper_break_bell", k.pos)
	if w != null:
		w.trigger_hitstop(0.14)
	if Lx.input != null:
		Lx.input.rumble(0.6, 0.9, 0.4)
	f.sd["flash"] = 0.0
	f.music.play("sky")
	# the floor, cut into tiles that will drop away; the room's look goes under the flash
	var gs: Variant = f.region.get("_ground_sprite")
	var tex: Texture2D = (gs as Sprite2D).texture if (gs is Sprite2D and is_instance_valid(gs)) else null
	if tex != null:
		var cam: Vector2 = Lx.camera.global_position if Lx.camera != null else k.pos
		var area := Rect2(cam - Vector2(260.0, 170.0), Vector2(520.0, 340.0)).intersection(Rect2(Vector2.ZERO, tex.get_size()))
		var cells: Array[Dictionary] = []
		var y: int = int(area.position.y) / CELL * CELL
		while y < int(area.end.y):
			var x: int = int(area.position.x) / CELL * CELL
			while x < int(area.end.x):
				var at := Vector2(x, y)
				var d: float = (at + Vector2(8, 8)).distance_to(k.pos)
				var t0: float = 0.25 + d / 240.0 + randf() * 0.25
				cells.append({"src": Rect2(at, Vector2(CELL, CELL)), "at": at, "t0": t0, "vy": randf_range(-30.0, 10.0), "dx": randf_range(-14.0, 14.0)})
				x += CELL
			y += CELL
		f.back.floor_tex = tex
		f.back.cells = cells
		f.back.take_floor(tex, f.floor_rect, 16, 0.45, 1.0)
	f.back.visible = true
	f._show_room(false)
	if LxDarknessLayer.active_instance != null:
		LxDarknessLayer.active_instance.visible = false
	# cracks of light run out from his slam
	var cr: Array = f.sd["cracks"] as Array
	for i: int in 11:
		var ang: float = TAU * float(i) / 11.0 + randf_range(-0.2, 0.2)
		cr.append({"pts": [k.pos], "ang": ang, "len": 0.0, "max": randf_range(140.0, 260.0)})


static func _grow_cracks(f: LxSkyFinale, dt: float) -> void:
	if not f.sd.has("cracks"):
		return
	for cr: Dictionary in (f.sd["cracks"] as Array):
		if float(cr["len"]) >= float(cr["max"]):
			continue
		cr["len"] = float(cr["len"]) + 300.0 * dt
		var pts: Array = cr["pts"] as Array
		var last: Vector2 = pts[pts.size() - 1] as Vector2
		if last.distance_to(pts[0] as Vector2) < float(cr["len"]):
			cr["ang"] = float(cr["ang"]) + randf_range(-0.5, 0.5)
			pts.append((last + Vector2.from_angle(float(cr["ang"])) * 9.0).round())


# ---- burst: the lights fly home --------------------------------------------------------------------------------

static func start_burst(f: LxSkyFinale) -> void:
	f.sd = {"motes": []}
	var k: LxSkyKeeper = f.keeper
	k.hold(true)
	k.beaten = true
	k.pos = f.clash.maw + Vector2.DOWN * 36.0
	k.position = k.pos.round()
	k.lift = 0.0
	k.facing = PI * 0.5
	k.queue_redraw()
	k.body_anim = "rupture"; k.body_t = 0.0
	LxCinematic.begin(f, Vector2.UP, 0.3)
	if f.stage == "win": # round 2: Wick stays in the shot under him (he was cut by the bottom bar at 1x)
		LxCinematic.zoom(1.3, 0.6)
		if Lx.camera != null and is_instance_valid(Lx.camera):
			Lx.camera.set_cinematic_focus(f.floor_rect.get_center() + Vector2(0.0, 2.0), 0.5)
	elif Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.set_cinematic_focus(k.pos + Vector2(0.0, -30.0), 0.5)
	_sfx("keeper_phase", k.pos)


static func tick_burst(f: LxSkyFinale, dt: float) -> void:
	var k: LxSkyKeeper = f.keeper
	var t: float = f.t
	k.queue_redraw()
	if t < BURST_AT:
		k.body_t = t
		if int(t * 10.0) % 3 == 0 and _once(f, "stress%d" % int(t * 10.0)):
			_shake(0.03 + t * 0.02)
	if t >= BURST_AT and _once(f, "boom"):
		f.sd["flash"] = 0.0
		_shake(0.35)
		_sfx("sunflare_burst", k.pos)
		_sfx("keeper_death", k.pos)
		if f.stage == "win":
			f.music.silence(1.6) # the clash rings out (SCORE2: silence keeps the island music down); "cost" comes with the release
			k.body_anim = "float"; k.body_t = 0.0
			k.modulate = Color(0.42, 0.36, 0.55, 0.9) # what is left: his cloak, hanging empty (EPILOGUE's beat 11)
			k.lift = 18.0
		else:
			f.music.play("dawn")
			k.visible = false
		var origin: Vector2 = k.pos + Vector2(0.0, -30.0 - k.lift)
		var ms: Array = f.sd["motes"] as Array
		var rng := RandomNumberGenerator.new()
		rng.seed = 31
		for home: Vector2 in Homes.HOMES:
			ms.append({"p": origin, "v": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(80.0, 200.0), "home": home, "t": -rng.randf() * 0.4, "done": false})
		if Lx.input != null:
			Lx.input.rumble(0.7, 1.0, 0.5)
	if f.sd.has("flash"):
		f.sd["flash"] = float(f.sd["flash"]) + dt
	_fly_home(f, dt)
	if f.stage == "win" and t >= LxSkyFinale.Flow.WIN_END:
		f._go("release")
	elif f.stage == "burst" and t >= BURST_END:
		f._go("dawn")


static func fly_home(f: LxSkyFinale, dt: float) -> void:
	_fly_home(f, dt)


static func _island_origin(f: LxSkyFinale) -> Vector2:
	return f.back.island_origin()


static func _fly_home(f: LxSkyFinale, dt: float) -> void:
	if not f.sd.has("motes"):
		return
	var io: Vector2 = _island_origin(f)
	var chime_t := float(f.sd.get("last_chime", -1.0))
	for m: Dictionary in (f.sd["motes"] as Array):
		if bool(m["done"]):
			continue
		m["t"] = float(m["t"]) + dt
		if float(m["t"]) < 0.0:
			continue
		var target: Vector2 = io + (m["home"] as Vector2)
		var v: Vector2 = m["v"] as Vector2
		var to: Vector2 = target - (m["p"] as Vector2)
		var steer: float = clampf(float(m["t"]) * 1.6, 0.0, 1.0)
		v = v.lerp(to.normalized() * 240.0, steer * 4.0 * dt)
		m["v"] = v
		m["p"] = (m["p"] as Vector2) + v * dt
		if to.length() < 6.0 or float(m["t"]) > 3.2:
			m["done"] = true
			f.back.lit.append(m["home"] as Vector2)
			if f.total_t - chime_t > 0.16 and Lx.events != null:
				chime_t = f.total_t
				f.sd.last_chime = chime_t
				Lx.events.sfx_requested.emit("shard_pickup", m["p"] as Vector2, false)


# ---- dawn --------------------------------------------------------------------------------------------------------

static func start_dawn(f: LxSkyFinale) -> void:
	var keep: Array = f.sd.get("motes", []) as Array
	f.sd = {"motes": keep}
	LxCinematic.zoom(1.0, 3.0)
	var w: LxWick = f.wick()
	if Lx.camera != null and is_instance_valid(Lx.camera) and w != null:
		Lx.camera.set_cinematic_focus(f.floor_rect.get_center() + Vector2(0.0, 20.0), 2.5)


static func tick_dawn(f: LxSkyFinale, dt: float) -> void:
	_fly_home(f, dt)
	f.back.dawn = clampf(f.t / 4.0, 0.0, 1.0)
	if f.t >= DAWN_END:
		f._go("stinger")


# ---- stinger -------------------------------------------------------------------------------------------------------

static func start_stinger(f: LxSkyFinale) -> void:
	f.sd = {}
	_sfx("keeper_idle", Vector2.ZERO)


static func tick_stinger(f: LxSkyFinale, _dt: float) -> void:
	if f.t >= 2.5 and _once(f, "eye"):
		_sfx("keeper_dread_enter", Vector2.ZERO)
	if f.t >= STING_END:
		f._go("card")


# ---- drawing -----------------------------------------------------------------------------------------------------

static func draw_world(f: LxSkyFinale, ci: CanvasItem) -> void:
	match f.stage:
		"hopeless":
			if f.sd.has("drinking"):
				var origin := f.wick().global_position - Vector2(0, 8)
				var dest := f.old_keeper.pos - Vector2(0, 44)
				var u := clampf((f.t - float(f.sd.drinking)) / 1.5, 0.0, 1.0)
				for i: int in 9:
					var p := origin.lerp(dest, clampf(u * 1.8 - i * 0.095, 0.0, 1.0))
					p.x += sin(u * TAU + i) * 5.0
					ci.draw_rect(Rect2(p.round(), Vector2(3, 3)), c("gold" if i % 2 else "coral", 1.0 - u))
		"skyfall": _draw_skyfall(f, ci)
		"burst", "dawn", "win", "release": _draw_burst(f, ci)


static func _draw_skyfall(f: LxSkyFinale, ci: CanvasItem) -> void:
	if not f.sd.has("cracks"):
		return
	var u: float = f.t - SF_SLAM
	var fade: float = clampf(1.0 - (u - 1.6) / 1.2, 0.0, 1.0)
	for cr: Dictionary in (f.sd["cracks"] as Array):
		var pts: Array = cr["pts"] as Array
		for i: int in range(1, pts.size()):
			var a: Vector2 = pts[i - 1] as Vector2
			var b: Vector2 = pts[i] as Vector2
			LxSkyDraw.dots(ci, a, b, c("gold", fade), 2.0, 2.0)
			if i % 3 == 0 and fade > 0.0:
				var up: float = fmod(f.t * 60.0 + float(i) * 7.0, 26.0)
				ci.draw_rect(Rect2((b + Vector2(0.0, -up)).round(), Vector2(2.0, 2.0)), c("cream", fade * (1.0 - up / 26.0)))
	# wind streaming down past both of them while they rise
	if u > 0.5 and u < SF_END - SF_SLAM - 0.6:
		var k: LxSkyKeeper = f.keeper
		var w: LxWick = f.wick()
		for body: Vector2 in [k.pos + Vector2(0.0, -30.0), (w.global_position if w != null else k.pos) + Vector2(0.0, -8.0)]:
			for s: int in 6:
				var x: float = body.x + float(s * 9 - 22)
				var y: float = body.y - 30.0 + fmod(f.t * 220.0 + float(s) * 23.0, 70.0)
				ci.draw_rect(Rect2(Vector2(x, y).round(), Vector2(1.0, 6.0)), c("ice", 0.55))


static func _draw_burst(f: LxSkyFinale, ci: CanvasItem) -> void:
	var k: LxSkyKeeper = f.keeper
	if f.stage in ["burst", "win"] and f.t < BURST_AT and k != null:
		var core: Vector2 = k.pos + Vector2(0.0, -30.0 - k.lift)
		var u: float = f.t / BURST_AT
		for i: int in int(4 + u * 10.0): # beams of the light he ate breaking out of him
			var ang: float = float(i) * 2.399 + f.t * 0.4
			var len: float = 20.0 + u * 90.0 + float(i % 3) * 12.0
			LxSkyDraw.dots(ci, core, core + Vector2.from_angle(ang) * len, c("gold" if i % 2 == 0 else "cream", 0.85), 3.0, 2.0)
		LxSkyDraw.glow(ci, core, 10.0 + u * 30.0, c("gold", 0.5 + u * 0.5))
	for m: Dictionary in (f.sd.get("motes", []) as Array):
		if bool(m["done"]) or float(m["t"]) < 0.0:
			continue
		var p: Vector2 = (m["p"] as Vector2).round()
		var v: Vector2 = (m["v"] as Vector2).normalized()
		ci.draw_rect(Rect2(p - Vector2.ONE, Vector2(3.0, 3.0)), c("gold"))
		LxSkyDraw.dots(ci, p - v * 3.0, p - v * 10.0, c("apricot", 0.6), 3.0, 1.0)


static func draw_screen(f: LxSkyFinale, ci: CanvasItem) -> void:
	var sr: Rect2 = LxView.screen_rect(ci)
	if f.sd.has("flash") and f.stage in ["skyfall", "burst", "win"]:
		var ft: float = float(f.sd["flash"]) if f.stage != "skyfall" else (f.t - SF_SLAM)
		var dur: float = 0.18 if _fred() else 0.45
		var a: float = clampf(1.0 - ft / dur, 0.0, 1.0) * (0.35 if _fred() else 0.95)
		if a > 0.0:
			ci.draw_rect(sr.grow(4.0), c("cream" if not _fred() else "apricot", a))
	if f.stage == "stinger" or f.stage == "card":
		_draw_stinger(f, ci, sr)


## The card opens on its title. The stinger plays under that heading, then the panel opens to the jam buttons.
static func _draw_stinger(f: LxSkyFinale, ci: CanvasItem, sr: Rect2) -> void:
	var t := f.t if f.stage == "stinger" else STING_END
	var center := sr.get_center().round()
	var shore := center + Vector2(-20, 9)
	ci.draw_rect(sr.grow(4), c("void"))
	ci.draw_texture(LxHdArt.wrap(SEA.resource_path, SEA), center - Vector2(240, 100)) # the wide look's twin
	# The disc of the sun stays still. Its reflection jitters with the swell.
	for i: int in 15:
		var x := 68.0 + sin(t * 1.9 + i * 11.0) * (12 + i)
		var y := -3 + 2 * i
		ci.draw_rect(Rect2(center + Vector2(roundf(x - 5), y), Vector2(12 - i % 8, 1)), c("gold", 0.8 - 0.04 * i))
	var sink := smoothstep(0.3, 2.15, t)
	var height := roundf(28.0 * (1.0 - sink))
	if height > 0.0:
		var corner := shore + Vector2(roundf(2 * sin(t * 3.0)), -height)
		var size := Vector2(40.0, height)
		ci.draw_texture_rect_region(LxHdArt.wrap(CROWN.resource_path, CROWN), Rect2(corner, size), Rect2(Vector2.ZERO, size))
	for i: int in 3:
		var u := (t - 0.5 - i * 0.55) / 1.45
		if u < 0.0 or u > 1.0:
			continue
		for j: int in 60:
			var a := TAU * j / 60.0
			var q := center + Vector2(cos(a) * (12 + u * 34), 10 + sin(a) * (1 + u * 5))
			ci.draw_rect(Rect2(q.round(), Vector2(3, 1)), c("apricot", 0.85 * (1.0 - u)))
	for i: int in 12:
		var u := t - 1.1 - 0.085 * i
		if u > 0 and u < 1.1:
			var q := center + Vector2(sin(i * 41.0 + u) * 14.0, 12 + (1.0 - u) * 24)
			ci.draw_rect(Rect2(q.round(), Vector2(2, 2)), c("sky", 0.65 * (1.0 - u)))
	if t > 2.45:
		var eye := center + Vector2(0, 58)
		var open := smoothstep(2.45, 3.0, t)
		var h := roundf(open * 5.0)
		LxSkyDraw.oval(ci, eye, 17, h + 2, c("wine", open * 0.55))
		LxSkyDraw.oval(ci, eye, 12, h, c("coral", open))
		LxSkyDraw.oval(ci, eye + Vector2(2, 0), 3, h + 1, c("void"))
		ci.draw_rect(Rect2(eye + Vector2(-3, -2), Vector2(2, 2)), c("gold", open))
	if f.stage == "stinger":
		if t < 0.3:
			ci.draw_rect(sr.grow(2), c("night", 1.0 - t / 0.3))
		var demo := LxDemoHunt.current.get_parent() as LxDemo
		demo.draw_card(ci, true)
