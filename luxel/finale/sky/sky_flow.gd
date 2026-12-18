extends RefCounted
## FINALE2, SKY2 (docs/fullgame/opengame/notes/FINALE2_SKY.md): the round-2 beats around round 1's fights.
##   brood    (beat 6) letterboxed: he lifts his bell and rings it; the ring runs out over the floor and the brood
##            (a Snufflet, a Bell-Husk, a Larder Maw) walk in from the dark to Wick's flanks and the way back. No
##            tethers, ever: only the ring calls them. Then the unwinnable stretch with them at his side.
##   adds     during play the Keeper rings again when his side thins: a brood in the Hollow, a Thornwing or a Toll
##            Jelly in the sky (luxel/enemies/sky_*). Every summon is a visible bell ring; few at a time.
##   maw      (beat 10, before the clash) letterboxed, 3 s: he reels, seams of light crack his face, and the face
##            opens slowly into the great maw (no cut: the round-1 note "the mouth transformation was abrupt").
##   win      the beam goes in; he ruptures from inside; the lights he ate fly home; his cloak is left hanging.
##   release / epilogue: LxPipFusion.release, then LxEpilogue.play (round 1's dawn, stinger and card until it lands).

const BELL_LIFT: float = 0.75       # the bell is up; it rings here (bar 0 beat 3 at 160 BPM)
const BROOD_IN: Vector2 = Vector2(0.9, 2.6)
const BROOD_BARS: float = 3.0       # the letterbox leaves
const BROOD_END: float = 3.75
const PULSE_S: float = 0.8
const HOPE_REFILL: float = 6.5      # the Hollow: he calls another brood this often while fewer than two stand
const GROUND_REFILL: float = 9.0
const SKY_FIRST: float = 5.0
const SKY_REFILL: float = 8.5
const MAW_END: float = 3.75       # 2.5 bars: reel, cracks, the bell opens, the maw grows out of it
const WIN_END: float = 3.4          # the boom at 1.8 s (sky_scenes BURST_AT), the release at 3.4 s
const GROUND_HP: float = 640.0      # the short super-lantern fight (~30 s; round 1's 1320 ran ~61 s)
const LEASH: float = 260.0
const Maw := preload("res://luxel/finale/sky/sky_maw.gd")
const BroodCall := preload("res://luxel/finale/sky/sky_brood_call.gd") # FINALE3: turns, posts, rising out of the tar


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


static func _u(t: float, a: float, b: float) -> float:
	var v: float = clampf((t - a) / (b - a), 0.0, 1.0)
	return v * v * (3.0 - 2.0 * v)


# ---- the bell ------------------------------------------------------------------------------------------------------

## Where his bell hangs: the head of whichever Keeper is up.
static func bell_point(f: LxSkyFinale) -> Vector2:
	if f.keeper != null and is_instance_valid(f.keeper):
		return f.keeper.maw_point() + Vector2(0.0, -4.0)
	if f.old_keeper != null and is_instance_valid(f.old_keeper):
		return f.old_keeper.pos + Vector2(0.0, -62.0)
	return f.climb_at + Vector2(0.0, -62.0)


static func ring_bell(f: LxSkyFinale, big: bool = false) -> void:
	var at: Vector2 = bell_point(f)
	f.pulses.append({"at": at, "t": 0.0, "big": big})
	_sfx("keeper_toll", at)
	_shake(0.08 if big else 0.04)
	# SKYFIX: his bell's toll lights him and the brood it calls, a cold pool round the bell (never the whole scene)
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.add_burst_light(at + Vector2(0.0, 40.0), 150.0 if big else 96.0, 1.1 if big else 0.7, 2.4 if big else 1.2)


static func tick_pulses(f: LxSkyFinale, dt: float) -> void:
	for i: int in range(f.pulses.size() - 1, -1, -1):
		var p: Dictionary = f.pulses[i]
		p["t"] = float(p["t"]) + dt
		if float(p["t"]) >= PULSE_S * (1.4 if bool(p["big"]) else 1.0):
			f.pulses.remove_at(i)


static func _ellipse(ci: CanvasItem, ctr: Vector2, rx: float, ry: float, col: Color, size: float = 2.0) -> void:
	if rx < 1.0:
		return
	var n: int = clampi(int((rx + ry) * 2.2), 12, 420)
	var last := Vector2.INF
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		var q: Vector2 = (ctr + Vector2(cos(a) * rx, sin(a) * ry)).round()
		if q == last:
			continue
		last = q
		ci.draw_rect(Rect2(q - Vector2.ONE * floorf(size * 0.5), Vector2(size, size)), col)


## The ring of his bell: a gold wave with a coral inner edge, flattened on the floor (the sketch's pulseBell).
static func draw_pulses(f: LxSkyFinale, ci: CanvasItem) -> void:
	for p: Dictionary in f.pulses:
		var big: bool = bool(p["big"])
		var u: float = clampf(float(p["t"]) / (PULSE_S * (1.4 if big else 1.0)), 0.0, 1.0)
		var at: Vector2 = p["at"]
		var reach: float = 150.0 if big else 110.0
		var a: float = 1.0 - u
		_ellipse(ci, at, 10.0 + reach * u, 7.0 + reach * 0.55 * u, c("gold", a), 2.0)
		_ellipse(ci, at, 6.0 + reach * 0.97 * u, 4.0 + reach * 0.53 * u, c("coral", a * 0.9), 2.0)
		if u < 0.35:
			LxSkyDraw.glow(ci, at, 12.0 + 20.0 * u, c("gold", 0.5 * (1.0 - u / 0.35)))


# ---- the adds (brood in the Hollow, sky minions in the air) -------------------------------------------------------

static func live_adds(f: LxSkyFinale) -> int:
	var n: int = 0
	for i: int in range(f.adds.size() - 1, -1, -1):
		var e: LxEnemyBrain = f.adds[i]
		if not is_instance_valid(e) or e.is_queued_for_deletion():
			f.adds.remove_at(i)
		elif e.is_alive():
			n += 1
	return n


static func count_kind(f: LxSkyFinale, kind: String) -> int:
	var n: int = 0
	for e: LxEnemyBrain in f.adds:
		if is_instance_valid(e) and e.is_alive() and e.kind == kind:
			n += 1
	return n


## Spawn `kind` at `from` and send it to `post` (a measured walk home: never a chase).
static func spawn_add(f: LxSkyFinale, kind: String, from: Vector2, post: Vector2, staged: bool) -> LxEnemyBrain:
	if Lx.packs == null or Lx.packs.enemy_script(kind).is_empty() or not f.region.has_method("spawn_enemy"):
		return null
	f.add_serial += 1
	var spec := {"kind": kind, "id": "fin_add_%d" % f.add_serial, "pos": [from.x, from.y], "shard_drop": 0, "zone": "finale"}
	var e: LxEnemyBrain = f.region.call("spawn_enemy", spec) as LxEnemyBrain
	if e == null:
		return null
	e.home = post
	e.leash_radius = LEASH
	e.facing = (post - from).angle()
	if not staged:
		e.state = LxEnemyBrain.State.RETURN
	e.set_meta(&"fin_from", from)
	BroodCall.toughen(f, e)
	e.routine_speed *= BroodCall.SPEED_UP # FINALE3: a measured walk that keeps up with Wick (they were left behind)
	f.adds.append(e)
	return e


static func clear_adds(f: LxSkyFinale) -> void:
	for e: LxEnemyBrain in f.adds:
		if is_instance_valid(e):
			e._release_token()
			e.visible = false
			e.queue_free()
	f.adds.clear()


## A blast from `origin` takes every add down where it stands (the fusion's burst, the maw's scream).
static func scatter_adds(f: LxSkyFinale, origin: Vector2) -> void:
	for e: LxEnemyBrain in f.adds:
		if not is_instance_valid(e) or not e.is_alive():
			continue
		var d: Vector2 = (e.pos - origin).normalized() if e.pos.distance_to(origin) > 0.5 else Vector2.DOWN
		var hit := LxHit.make(LxHit.SOURCE_SUNFLARE, 99.0, d, origin, 9.0, true, true, f.wick(), true)
		e.take_hit(hit)
		if e.is_alive():
			e.call("_die", hit)


## The brood's posts: Wick's flanks and the way back (south), inside the fight floor.
static func brood_posts(f: LxSkyFinale, wp: Vector2) -> Array[Vector2]:
	var r: Rect2 = f.floor_rect.grow(-14.0)
	var out: Array[Vector2] = []
	for o: Vector2 in [Vector2(-62.0, -8.0), Vector2(58.0, -14.0), Vector2(4.0, 46.0)]:
		var p: Vector2 = wp + o
		out.append(Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y)))
	return out


## Where an add walks in from: the floor's edge on the post's side (out of the dark).
static func edge_from(f: LxSkyFinale, post: Vector2) -> Vector2:
	var r: Rect2 = f.floor_rect.grow(-4.0)
	var ctr: Vector2 = r.get_center()
	var d: Vector2 = post - ctr
	if absf(d.x) / r.size.x >= absf(d.y) / r.size.y:
		return Vector2(r.position.x if d.x < 0.0 else r.end.x, post.y)
	return Vector2(post.x, r.position.y if d.y < 0.0 else r.end.y)


# ---- beat 6: the brood ---------------------------------------------------------------------------------------------

static func start_brood(f: LxSkyFinale) -> void:
	f.sd = {"rung": false, "spawned": false}
	var k: LxCurfewKeeperBrain = f.old_keeper
	if k != null and is_instance_valid(k):
		k.set_meta(&"stage_anim", "toll_tell")
		k.set_meta(&"stage_anim_t", 0.0)
	var w: LxWick = f.wick()
	if not LxCinematic.on():
		LxCinematic.begin(f, Vector2.UP, 0.3)
	# SKYFIX: frame him whole (his bell lifted over his head) down to the brood's posts under Wick, inside the bars.
	if w != null:
		var top: float = f.climb_at.y - 96.0
		var bottom: float = maxf(w.global_position.y + 54.0, f.climb_at.y + 8.0)
		LxCinematic.zoom(clampf(((bottom - top) * 0.5 + 8.0) / 72.0, 1.7, 2.4), 0.9)
		if Lx.camera != null and is_instance_valid(Lx.camera):
			Lx.camera.set_cinematic_focus(Vector2((w.global_position.x + f.climb_at.x) * 0.5, (top + bottom) * 0.5), 0.9)
	if f.music.current_cue() != "hopeless":
		f.music.play("hopeless")


static func tick_brood(f: LxSkyFinale, _dt: float) -> void:
	var t: float = f.t
	var k: LxCurfewKeeperBrain = f.old_keeper
	var w: LxWick = f.wick()
	if k != null and is_instance_valid(k):
		if t < BELL_LIFT:
			k.set_meta(&"stage_anim_t", t)
		else:
			k.set_meta(&"stage_anim", "toll_commit" if t < BELL_LIFT + 0.9 else "guard_p2")
			k.set_meta(&"stage_anim_t", t - BELL_LIFT)
		k.queue_redraw()
	if t >= BELL_LIFT and not bool(f.sd["rung"]):
		f.sd["rung"] = true
		ring_bell(f, true)
	if t >= BROOD_IN.x and not bool(f.sd["spawned"]) and w != null:
		f.sd["spawned"] = true
		var posts := brood_posts(f, w.global_position)
		var kinds: Array[String] = ["brood_wisp", "brood_husk", "brood_maw"]
		for i: int in kinds.size():
			spawn_add(f, kinds[i], edge_from(f, posts[i]), posts[i], true)
	# Under the letterbox the foes are frozen (fairness): walk them in by hand.
	var u: float = _u(t, BROOD_IN.x, BROOD_IN.y)
	for e: LxEnemyBrain in f.adds:
		if not is_instance_valid(e) or not e.has_meta(&"fin_from"):
			continue
		var from: Vector2 = e.get_meta(&"fin_from")
		e.pos = from.lerp(e.home, u)
		e.position = e.pos.round()
		if w != null and u >= 1.0:
			e.facing = (w.global_position - e.pos).angle()
		e.set("moving", u > 0.0 and u < 1.0)
		e.queue_redraw()
	if t >= BROOD_BARS and not f.sd.has("bars"):
		f.sd["bars"] = true
		LxCinematic.end(0.4)
		if Lx.camera != null and is_instance_valid(Lx.camera):
			Lx.camera.clear_cinematic_focus(0.6)
	if t >= BROOD_END:
		if k != null and is_instance_valid(k):
			k.remove_meta(&"stage_anim")
			k.remove_meta(&"stage_anim_t")
			f.old_keeper.staged = false
			k.state = LxEnemyBrain.State.POSITION
			k.cooldown = 1.2
		for e: LxEnemyBrain in f.adds:
			if is_instance_valid(e):
				e.remove_meta(&"fin_from")
				e.set("moving", false)
				e.state = LxEnemyBrain.State.NOTICE
				e.state_timer = 0.32 + 0.25 * float(f.adds.find(e))
		f._go("hopeless")


## Every stretch: when his side thins he rings again. Called each play tick from the controller.
static func tick_adds(f: LxSkyFinale, dt: float) -> void:
	tick_pulses(f, dt)
	_tick_ring_pose(f.keeper, dt)
	BroodCall.share_turns(f, dt)
	BroodCall.repost(f, dt)
	BroodCall.tick_rises(f, dt)
	f.add_t += dt
	var w: LxWick = f.wick()
	if w == null:
		return
	match f.stage:
		"hopeless":
			var k: LxCurfewKeeperBrain = f.old_keeper
			if f.add_t < HOPE_REFILL or live_adds(f) >= 2 or k == null or not is_instance_valid(k) \
					or k.state not in [LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN]:
				return
			f.add_t = 0.0
			var kinds: Array = ["brood_wisp" if f.add_serial % 2 == 0 else "brood_husk", "brood_wisp"]
			BroodCall.summon(f, kinds) # FINALE3: up out of his tar on Wick's flanks (not walked in from the edge)
		"hurts":
			pass # FINALE3: his `summon` move calls them (sky_moves_heavy.gd), an attack with a tell and an opening
		"sky":
			var sk2: LxSkyKeeper = f.keeper
			var due: float = SKY_FIRST if f.sky_summons == 0 else SKY_REFILL
			if sk2 == null or f.add_t < due or live_adds(f) >= 2 or sk2.state != LxEnemyBrain.State.POSITION \
					or sk2.hidden_t > 0.0:
				return
			var kind: String = "sky_thornwing" if f.sky_summons % 2 == 0 else "sky_toll_jelly"
			if count_kind(f, kind) > 0:
				kind = "sky_toll_jelly" if kind == "sky_thornwing" else "sky_thornwing"
				if count_kind(f, kind) > 0:
					return
			f.add_t = 0.0
			f.sky_summons += 1
			_ring_pose(sk2)
			ring_bell(f)
			var r: Rect2 = f.floor_rect.grow(-22.0)
			var side: float = -1.0 if w.global_position.x > r.get_center().x else 1.0
			var post: Vector2
			if kind == "sky_thornwing": # high, but in the shot: its body and its lane both on screen
				post = Vector2(r.get_center().x + side * r.size.x * 0.26, r.get_center().y - r.size.y * 0.22)
			else:
				post = Vector2(r.get_center().x + side * r.size.x * 0.30, r.get_center().y + 10.0)
			spawn_add(f, kind, edge_from(f, post), post, false)


static func _ring_pose(k: LxSkyKeeper) -> void:
	k.body_anim = "toll_commit"
	k.body_t = 0.0
	k.set_meta(&"fin_ring_t", 0.0)


static func _tick_ring_pose(k: LxSkyKeeper, dt: float) -> void:
	if k == null or not is_instance_valid(k) or not k.has_meta(&"fin_ring_t"):
		return
	var rt: float = float(k.get_meta(&"fin_ring_t")) + dt
	if k.body_anim != "toll_commit" or rt >= 0.55:
		k.remove_meta(&"fin_ring_t")
		if k.body_anim == "toll_commit":
			k.body_anim = ""; k.body_t = -1.0
		return
	k.set_meta(&"fin_ring_t", rt)
	k.body_t = rt


# ---- beat 10: the maw opens ------------------------------------------------------------------------------------------

static func start_maw(f: LxSkyFinale) -> void:
	var k: LxSkyKeeper = f.keeper
	k.hold(true)
	k.hazards.clear()
	f.kit.sim.clear()
	scatter_adds(f, k.pos)
	var maw: Vector2 = f.floor_rect.get_center() - Vector2(0.0, 36.0)
	f.sd = {"head0": k.maw_point(), "k0": k.pos, "lift0": k.lift, "maw": maw,
		"wick0": f.wick().global_position if f.wick() != null else maw + Vector2(0, 94)}
	k.body_anim = "stagger_p2"; k.body_t = 0.0
	k.modulate.a = 0.0 # SKYFIX: from here sky_maw.gd draws him, his face splitting open
	LxCinematic.begin(f, Vector2.UP, 0.35)
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.set_cinematic_focus(f.floor_rect.get_center() + Vector2(0.0, -6.0), 0.9)
	f.music.play("clash")
	_sfx("keeper_phase", k.pos)
	_shake(0.12)


static func tick_maw(f: LxSkyFinale, _dt: float) -> void:
	var k: LxSkyKeeper = f.keeper
	var t: float = f.t
	var maw: Vector2 = f.sd["maw"]
	# He reels back up over the arena, his head coming to where the maw will be.
	var drift: float = _u(t, 0.0, 1.4)
	var lift0: float = float(f.sd["lift0"])
	var kp0: Vector2 = f.sd["k0"]
	var want_lift: float = 10.0
	k.lift = lerpf(lift0, want_lift, drift)
	k.pos = kp0.lerp(maw + Vector2(0.0, 46.0 + want_lift), drift)
	k.position = k.pos.round()
	k.facing = PI * 0.5
	k.body_t = t
	k.modulate.a = 0.0
	k.queue_redraw()
	for at: float in [0.55, 0.95, 1.35]:
		if t >= at and not f.sd.has("crack%.2f" % at):
			f.sd["crack%.2f" % at] = true
			_sfx("keeper_ward", k.maw_point())
			_shake(0.05)
	if t >= 1.9 and not f.sd.has("roar"):
		f.sd["roar"] = true
		_sfx("keeper_scream", maw)
		_shake(0.14)
	var w: LxWick = f.wick()
	if w != null:
		var wick0: Vector2 = f.sd["wick0"]
		w.global_position = wick0.lerp(f.floor_rect.get_center() + Vector2(0.0, 58.0), _u(t, 0.5, 3.2)).round()
		keep_in_band(w)
		w.facing = Vector2.UP
	if t >= MAW_END:
		LxCinematic.end(0.3)
		f._go("clash")


## SKYFIX2: keep Wick (feet at his origin, ~26 px tall) inside the band the letterbox leaves (the camera eases to the
## maw while he flies in, so he must never sink under the bottom bar). Returns his place.
static func keep_in_band(w: LxWick) -> Vector2:
	w.global_position = band(w.global_position)
	return w.global_position


## The nearest spot to `p` where Wick shows whole between the bars (p unchanged without a camera).
static func band(p: Vector2) -> Vector2:
	if Lx.camera == null or not is_instance_valid(Lx.camera):
		return p
	var c: Vector2 = Lx.camera.get_screen_center_position()
	var h: Vector2 = LxCinematic.world_half()
	var bar: float = (18.0 * LxCinematic.ratio()) if LxCinematic.on() else 0.0
	return Vector2(clampf(p.x, c.x - h.x + 12.0, c.x + h.x - 12.0),
		clampf(p.y, c.y - h.y + bar + 28.0, c.y + h.y - bar - 4.0)).round()


## SKYFIX: his face splits open (sky_maw.gd draws him from his own frames; no ring over the sky).
static func draw_maw(f: LxSkyFinale, ci: CanvasItem) -> void:
	Maw.draw_maw_stage(f, ci)
	Maw.draw_win_close(f, ci)


# ---- after the clash ------------------------------------------------------------------------------------------------

## Pip's cost (FUSION2), then the way home (EPILOGUE) or, until it lands, round 1's dawn.
static func start_release(f: LxSkyFinale) -> void:
	f.music.play("cost")
	LxPipFusion.release(f.wick(), f._on_release_done)


static func epilogue_script() -> Script:
	for d: Dictionary in ProjectSettings.get_global_class_list():
		if str(d.get("class", "")) == "LxEpilogue":
			var p: String = str(d.get("path", ""))
			if ResourceLoader.exists(p):
				return load(p) as Script
	return null


static func start_epilogue(f: LxSkyFinale) -> void:
	Lx.state.story_flags[LxFinale.FLAG_DONE] = true
	Lx.state.story_flags[LxDemoHunt.FLAG_DONE] = true
	var s: Script = epilogue_script()
	var w: LxWick = f.wick()
	if s != null and w != null:
		f.handed_off = true
		if f.keeper != null and is_instance_valid(f.keeper):
			f.keeper.visible = false # EPILOGUE's empty cloak takes the limp Keeper's place
		if is_instance_valid(f.music) and Lx.root != null and is_instance_valid(Lx.root) and f.music.get_parent() == f:
			f.music.reparent(Lx.root) # the score plays on through the way home
		s.call("play", f.region, w, f._on_epilogue_done)
		return
	# Fallback (no LxEpilogue yet): round 1's dawn, the stinger, the card.
	if not LxCinematic.on():
		LxCinematic.begin(f, Vector2.UP, 0.3)
	f.music.play("dawn")
	f._go("dawn")


# ---- the stretches (moved from sky_finale.gd to keep it under 600 lines) ---------------------------------------------

## Beat 6's play: he can't be hurt; with the brood at his side he presses Wick to his last heart, never past it.
static func tick_hopeless(f: LxSkyFinale, _dt: float) -> void:
	var w: LxWick = f.wick()
	var t: float = f.t
	var on_last: bool = w.get_hearts() <= 1.01
	if on_last and f.last_heart_t < 0.0:
		f.last_heart_t = t
	var ready: bool = t >= f.HOPELESS_MIN and f.last_heart_t >= 0.0 and t - f.last_heart_t >= f.LAST_HEART_BEAT
	var ok: LxCurfewKeeperBrain = f.old_keeper
	var calm: bool = ok == null or not is_instance_valid(ok) or ok.state in [LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN, LxEnemyBrain.State.RECOVER]
	# Even a flawless dodge run ends with the same last-heart beat: he drinks the light left before Pip steps in.
	if t >= f.HOPELESS_MAX - 3.5 and not on_last and not f.sd.has("drinking"):
		f.sd["drinking"] = t
		f.old_keeper.freeze()
		f.old_keeper.emit_sfx("keeper_drink")
		w.spawn_ring(w.global_position, 40.0, 3.0, 1.4, LxPalette.color("wine"), 2.0)
	if t >= f.HOPELESS_MAX - 2.0 and not on_last:
		Lx.state.hearts = 1.0
		w._local_hearts = 1.0
	if (ready and calm) or t >= f.HOPELESS_MAX:
		f._go("fusion")


## Hide the room (ground art, walls, props, interactables) under the sky; Wick and the foes stay.
static func show_room(f: LxSkyFinale, on: bool) -> void:
	var region: Node = f.region
	if region == null or not is_instance_valid(region):
		return
	if on:
		for n: CanvasItem in f.hidden_nodes:
			if is_instance_valid(n):
				n.visible = true
		f.hidden_nodes.clear()
		return
	for nm: String in ["_ground_sprite", "_greybox_ground", "_scenery_ground_root", "_scenery_sort_root", "_scenery_over_root",
			"_interactables_root", "_floor_interactables_root", "_water_fx", "_ambient_life", "_signal_conduits", "_visual_teaching", "_failure_teaching", "_firefly_content"]:
		var n: Variant = region.get(nm)
		if n is CanvasItem and is_instance_valid(n) and (n as CanvasItem).visible:
			(n as CanvasItem).visible = false
			f.hidden_nodes.append(n as CanvasItem)
	for ch: Node in region.get_children():
		if ch is CanvasItem and (ch.name.begins_with("Decal") or ch.name.contains("Grounding") or ch.name.contains("Shadow")):
			if (ch as CanvasItem).visible:
				(ch as CanvasItem).visible = false
				f.hidden_nodes.append(ch as CanvasItem)


## In the air the arena's edge is a bank of cloud: Wick drifts back off it (no walls, no falls).
static func hold_in_arena(f: LxSkyFinale, w: LxWick) -> void:
	var r: Rect2 = f.floor_rect.grow(-8.0)
	var p: Vector2 = w.global_position
	var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	if q != p:
		w.global_position = q


## Bias just far enough toward the Keeper for the tell and Wick to share the frame.
static func track_duel(f: LxSkyFinale, w: LxWick) -> void:
	if Lx.camera == null:
		return
	var k: LxSkyKeeper = f.keeper
	var wp := w.global_position
	var focus := wp + ((k.pos - Vector2(0, 34 + k.lift) - wp) * 0.5).clamp(Vector2(-95, -57), Vector2(95, 46))
	# Let the camera rise another 12 px when the floating Keeper is directly above Wick.
	# Reserve 21 px below Wick's feet, even during the high dive.
	if f.sky_on:
		var above := wp.y - k.pos.y + k.lift
		focus.y -= 12.0 * smoothstep(78.0, 104.0, above)
		# SKYFIX: the boss bar is on top in the sky; Wick no lower than 30 px under the middle (room round him), the
		# Keeper's head no higher than 46 px from the top (under the bar) when both fit, else Wick wins.
		var lo: float = wp.y - 30.0
		var hi: float = k.pos.y - k.lift - 66.0 + 44.0
		focus.y = clampf(focus.y, lo, hi) if lo <= hi else lo
	Lx.camera.set_cinematic_focus(focus, 0.06)


## Round 1's ending card (the fallback until LxEpilogue lands).
static func show_card(f: LxSkyFinale) -> void:
	Lx.state.story_flags[LxFinale.FLAG_DONE] = true
	Lx.state.story_flags[LxDemoHunt.FLAG_DONE] = true
	LxCinematic.end(0.0, true, false, false)
	LxSuperLantern.disable(f.wick())
	f.wick().remove_meta(&"lx_float")
	f.wick().remove_meta(&"lx_fly")
	var demo: Node = LxDemoHunt.current.get_parent() if (LxDemoHunt.current != null and is_instance_valid(LxDemoHunt.current)) else null
	if demo != null and demo.has_method("show_thanks"):
		demo.call("show_thanks", false)
