class_name LxBeaconCeremony
extends RefCounted
## Lighting a Bell Isle beacon (D5_BEACON, 2026-12-05; D10_BEACON, 2026-12-07: Marwan, "the beacon light up is very
## cheap just three drawn lines do an expensive cutscene or animation"). A staged, letterboxed beat: Wick never emits
## light; the flame goes lantern -> cradle -> up the pillar course by course -> the brazier draws breath -> the crown
## bursts, and the light rolls out over the land from it (LxLightLift) while the road lamps catch one by one.
##
##   0.00  PERSON: letterbox in, the camera frames Wick and the beacon together, input held; Wick steps aside and
##         lifts the lantern; it arcs into the cradle niche   (THROWN: the thrown lantern slides in; LIGHT: no lantern)
##   0.80  seated: a clack and a glint; the flame catches in the cradle and licks up the niche (frames cradle_0..3)
##   1.40  the flame climbs the pillar in three stages; each brass band flares as it passes and the stone warms course
##         by course (body_climb_0..3), a hot head (head_0..3) spitting sparks with a heat haze over it (D, F, A)
##   2.90  the brazier draws breath: motes pulled into the bowl, kindling (D')
##   3.30  CATCH, on the score's next bar line (the climb stretches up to one bar to land it): the crown bursts out of
##         the cage (burst_0..5; the third beacon burst_big_0..7 then its great flame), sparks spray, whoomph + low
##         toll + the chord; the beacon commits; the light front rolls out over the ground and the lamps catch
##   +1.25 the lantern lifts out and flies home; letterbox out (the third beacon holds +2.6 s through its great flame)
## Beacons after the first in a save can be skipped by holding E / Space / Enter (to the catch, then out).

enum Mode { PERSON, THROWN, LIGHT }
const T_SEAT: float = 0.80
const T_CRADLE: float = 1.40
const T_BOWL: float = 2.90
const T_CATCH: float = 3.30
const POST: float = 1.25
const POST_BIG: float = 2.6
const T_MAX_AFTER: float = 2.4          # input is free by catch + POST + this at the latest
const BAR_S: float = 4.0 * 60.0 / 144.0  # Bell Isle's explore score: 144 BPM, 4/4
const SKIP_HOLD: float = 0.45
const STOPS: Array[float] = [-21.0, -26.0, -36.0, -44.0]  # niche top, lower band, upper band, the bowl's lip
const ART := preload("res://luxel/world/interactables/beacon_bell_art.gd")

static var _last_catch_ms: int = -100000

var beacon: LxBeacon = null
var mode: int = Mode.PERSON
var t: float = -1.0
var gift_dash: bool = false   # the Orchard beacon: the coral dash emblem drops into the lantern on the catch
var big: bool = false         # the third beacon: the island's finale
var skippable: bool = false   # a beacon after the first in this save
var t_bowl: float = T_BOWL
var t_catch: float = T_CATCH
var _t0: float = 0.0
var _from: Vector2 = Vector2.ZERO
var _own_lantern: bool = false
var _returned: bool = false
var _held: bool = false
var _boxed: bool = false
var _hud_was: bool = true
var _fired: Dictionary = {}
var _step_from: Vector2 = Vector2.INF
var _step_to: Vector2 = Vector2.INF
var _skip_t: float = 0.0
var _skipped: bool = false
var _ui: LxBeaconSkipUi = null


static func recent(secs: float = 3.5) -> bool:
	return Time.get_ticks_msec() - _last_catch_ms < int(secs * 1000.0)


## Seconds a reward card (the dash) should still wait so it doesn't cover the catch or the letterbox.
static func cards_wait_s() -> float:
	return maxf(0.0, POST + 0.3 - float(Time.get_ticks_msec() - _last_catch_ms) / 1000.0)


func active() -> bool:
	return t >= 0.0


func committed() -> bool:
	return _fired.has("catch")


func post() -> float:
	return POST_BIG if big else POST


func start(b: LxBeacon, m: int) -> void:
	beacon = b
	mode = m
	_fired.clear()
	_returned = false
	var w: LxWick = _wick()
	var lan: LxLantern = w.lantern if w != null else null
	_own_lantern = m != Mode.LIGHT and lan != null and is_instance_valid(lan) and (Lx.state == null or Lx.state.has_lantern())
	if m == Mode.PERSON and w != null:
		_plan_step(w)
	if _own_lantern:
		var start_w: Vector2 = (w.global_position + Vector2(0.0, -5.0)) if lan.is_in_hand() else (lan.pos + Vector2(0.0, -5.0))
		_from = start_w - b.pos
	t = 0.0 if m == Mode.PERSON else (T_SEAT - 0.18 if m == Mode.THROWN and _own_lantern else T_SEAT)
	_t0 = t
	_sync_to_bar()
	if m == Mode.PERSON and w != null:
		var stand: Vector2 = _step_to if _step_to.is_finite() else w.global_position
		if Lx.input != null:
			Lx.input.set_cinematic_hold(true, (b.pos + ART.SEAT - (stand + Vector2(0.0, -6.0))))
			_held = true
		w.throw_anim_t = 0.32
		_box(true, stand)
	_drive_lantern()


## The catch lands on the explore score's next bar line: the climb stretches by up to one bar (never in headless runs,
## never without music), so the whoomph and the chord fall on a downbeat.
func _sync_to_bar() -> void:
	t_bowl = T_CRADLE + (T_BOWL - T_CRADLE) * _pace()
	t_catch = T_CRADLE + (T_CATCH - T_CRADLE) * _pace()
	if Lx.audio == null or DisplayServer.get_name() == "headless" or not Lx.audio.is_music_playing():
		return
	var at: float = Lx.audio.get_music_position() + (t_catch - t)
	var half: float = BAR_S * 0.5   # the bar's strong beats (1 and 3): the wait is never more than half a bar
	var rem: float = half - fposmod(at, half)
	if rem > half - 0.04:
		rem = 0.0
	var k: float = (_pace() * (T_CATCH - T_CRADLE) + rem) / (T_CATCH - T_CRADLE)
	t_bowl = T_CRADLE + (T_BOWL - T_CRADLE) * k
	t_catch = T_CRADLE + (T_CATCH - T_CRADLE) * k


func tick(dt: float, snd: LxBeaconSound) -> void:
	if t < 0.0:
		return
	t += dt
	_tick_skip(dt)
	_tick_step()
	_drive_lantern()
	if _cue("seat", T_SEAT) and _own_lantern:
		snd.play("e4_hook_clack", 0.0, -5.0)
		snd.play("lantern_land", -2.0, -12.0)
		_burst(beacon.pos + ART.SEAT, 40.0, 0.9, 0.3)
	if _cue("cradle", T_SEAT + 0.08):
		snd.play("bramble_burn", 5.0, -13.0)                     # the flame takes in the cradle
		snd.play("e4_lamp_note", 0.0, -5.0)                      # D
	if _cue("climb", T_CRADLE):
		snd.play("silk_spark_run", -2.0, -16.0)                  # the fuse runs
	for s: int in range(1, 3):
		if _cue("band%d" % s, _stop_time(s)):
			snd.play("e4_lamp_note", 3.0 if s == 1 else 7.0, -4.0)   # F, A
			snd.play("prop_chime", 2.0 * float(s), -15.0)
			_burst(beacon.pos + Vector2(0.0, ART.BANDS[s - 1]), 34.0, 0.8, 0.25)
	if _cue("bowl", t_bowl):
		snd.play("e4_lamp_note", 12.0, -3.0)                     # D'
		snd.play("forge_gust", -5.0, -11.0)                      # the brazier draws breath
	if _cue("catch", t_catch):
		_catch(snd)
	if _cue("return", t_catch + post()):
		_return_lantern()
		_box(false)
	var w: LxWick = _wick()
	var lan_home: bool = not _own_lantern or (w != null and w.lantern != null and is_instance_valid(w.lantern) and w.lantern.is_in_hand())
	var t_max: float = t_catch + post() + T_MAX_AFTER
	if _held and ((_returned and lan_home) or t >= t_max):
		_release()
	if t >= t_max or (_returned and lan_home and t >= t_catch + post() + 0.2):
		t = -1.0
		_release()
		_box(false)


func _catch(snd: LxBeaconSound) -> void:
	_last_catch_ms = Time.get_ticks_msec()
	snd.play("furnace_draw", -5.0, -3.0)                          # the whoomph
	snd.play("bell_toll_heavy", -5.0, -12.0 if big else -14.0)    # a low D under it
	snd.play("star_ignite", 0.0, -12.0)
	snd.chord("e4_lamp_note", [7.0, 12.0, 15.0], -6.0, 0.06, 0.05)
	snd.play("e4_solve", 0.0, -8.0, 0.30)
	for k: int in range(4):                                       # the fire's crackle after it takes
		snd.play("bramble_burn", -3.0 + float(k), -17.0 - float(k) * 1.5, 0.35 + float(k) * 0.42)
	if big:
		snd.play("great_lamp_bloom", -2.0, -8.0, 0.05)
		snd.play("magma_crack", -7.0, -14.0, 0.02)
	if Lx.hitstop != null:
		Lx.hitstop.trigger(0.09 if big else 0.07)
	if big and LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.trigger_focus_flash(0.3 if LxHudFx.flash_reduced() else 0.6)
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.add_kick(Vector2.UP, 3.0 if big else 2.0)
	if Lx.events != null:
		Lx.events.shake_requested.emit((0.22 if big else 0.12) * (0.5 if LxHudFx.flash_reduced() else 1.0))
	# a local flash at the crown only: the land lights by the front rolling out from it (LxLightLift), never all at once
	_burst(beacon.pos + ART.CROWN, 84.0 if big else 66.0, 1.6, 0.7 if big else 0.55)
	beacon.commit_from_ceremony()


## The third beacon's climb runs faster (the player has seen it twice; the payoff is the burst).
func _pace() -> float:
	return 0.62 if big else 1.0


func _stop_time(s: int) -> float:
	return T_CRADLE + (t_bowl - T_CRADLE) * float(s) / 3.0


## Ends a ceremony at once (region unload, death): commits if it had not, frees the input and the lantern.
func finish_now() -> void:
	if t < 0.0:
		return
	if not committed():
		_fired["catch"] = true
		beacon.commit_from_ceremony()
	if _own_lantern and not _returned:
		var w: LxWick = _wick()
		if w != null and w.lantern != null and is_instance_valid(w.lantern):
			w.lantern.visible = true
			w.lantern.reset_to_hand(w.global_position)
		_returned = true
	_release()
	_box(false)
	t = -1.0


func _cue(key: String, at: float) -> bool:
	if _fired.has(key) or t < at:
		return false
	_fired[key] = true
	return true


## Hold E / Space / Enter (pressed after the beat began) to skip a beacon after the first: straight to the catch,
## then out. The catch itself always plays (its commit, the chord and the burst).
func _tick_skip(dt: float) -> void:
	if not skippable or _skipped or not _boxed or t >= t_catch:
		_skip_t = 0.0
		return
	var down: bool = Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) \
			or Input.is_action_pressed("lx_interact") or (t > 0.35 and LxTouchUi.skip_pressed(self))
	_skip_t = _skip_t + dt if (down and t > 0.35) else 0.0
	if _skip_t < SKIP_HOLD:
		return
	_skipped = true
	for key: String in ["seat", "cradle", "climb", "band1", "band2", "bowl"]:
		_fired[key] = true
	var shift: float = t_catch - 0.05 - t
	if shift > 0.0:
		t += shift
	if _own_lantern:
		_from = ART.SEAT


func skip_ratio() -> float:
	return clampf(_skip_t / SKIP_HOLD, 0.0, 1.0)


func skip_visible() -> bool:
	return skippable and not _skipped and _boxed and t > 0.6 and t < t_catch


func _release() -> void:
	if not _held:
		return
	_held = false
	if Lx.input != null:
		Lx.input.set_cinematic_hold(false)
	if is_instance_valid(Lx.player) and Lx.player.has_method("prime_input_edges"):
		Lx.player.call("prime_input_edges")


## The letterboxed beat: bars in, the HUD out, the camera framing Wick and the beacon (crown to feet) together.
func _box(on: bool, stand: Vector2 = Vector2.INF) -> void:
	if on == _boxed:
		return
	_boxed = on
	var nar: Variant = Lx.ui.get("narration") if Lx.ui != null else null
	if nar is Object and is_instance_valid(nar) and (nar as Object).has_method("set_letterbox"):
		(nar as Object).call("set_letterbox", on, 0.35)
	var hud: Variant = Lx.ui.get("hud") if Lx.ui != null else null
	if on:
		if hud is CanvasItem and is_instance_valid(hud):
			_hud_was = (hud as CanvasItem).visible
			(hud as CanvasItem).visible = false
		if Lx.camera != null and is_instance_valid(Lx.camera):
			var feet: Vector2 = stand if stand.is_finite() else beacon.pos
			var focus: Vector2 = (feet + beacon.pos + Vector2(0.0, -58.0 if big else -46.0)) * 0.5
			# the third beacon: when the place it opens is close (the demo's Manor latch beside the bridge beacon), the
			# frame takes it in too, so the hand-off is seen; Wick stays inside the letterboxed view
			var nxt: Vector2 = LxBeaconFinale.handoff_target
			if big and nxt.is_finite() and nxt.distance_to(beacon.pos) < 240.0:
				var both: Vector2 = (beacon.pos + Vector2(0.0, -30.0) + nxt) * 0.5
				if absf(both.x - feet.x) < 140.0 and absf(both.y - feet.y) < 60.0:
					focus = both
			Lx.camera.set_cinematic_focus(focus.round(), 0.45)
		if skippable and _ui == null and is_instance_valid(beacon):
			_ui = LxBeaconSkipUi.new()
			_ui.cer = self
			beacon.add_child(_ui)
	else:
		if hud is CanvasItem and is_instance_valid(hud):
			(hud as CanvasItem).visible = _hud_was
		if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.is_cinematic():
			Lx.camera.clear_cinematic_focus(0.5)
		if _ui != null and is_instance_valid(_ui):
			_ui.queue_free()
		_ui = null


func _wick() -> LxWick:
	return Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null


## A stand spot beside the plinth on Wick's side (free of walls), so the lantern's lift into the niche is not hidden
## behind him. He takes two short steps there in 0.22 s; if neither side is free he stays where he is.
func _plan_step(w: LxWick) -> void:
	var side: float = 1.0 if w.global_position.x >= beacon.pos.x else -1.0
	for s: float in [side, -side]:
		var p: Vector2 = beacon.pos + Vector2(23.0 * s, 8.0)
		var ok: bool = Lx.world != null and Lx.world.has_method("collide")
		if ok:
			ok = (Lx.world.call("collide", p, LxWick.BODY_RADIUS) as Vector2).distance_to(p) < 0.5
		if ok:
			_step_from = w.global_position
			_step_to = p
			return


func _tick_step() -> void:
	if not _step_to.is_finite() or t > 0.24:
		return
	var w: LxWick = _wick()
	if w == null:
		return
	var u: float = clampf(t / 0.22, 0.0, 1.0)
	var p: Vector2 = _step_from.lerp(_step_to, u * u * (3.0 - 2.0 * u))
	w.global_position = p
	w.last_pos = p
	w.facing = Vector2(signf(beacon.pos.x - p.x), 0.0) if absf(beacon.pos.x - p.x) > 2.0 else Vector2.UP
	if _own_lantern and t < 0.05:
		_from = p + Vector2(0.0, -5.0) - beacon.pos


## Beacon-local glass centre of the lantern while the ceremony holds it (a lift, then an arc into the niche).
func lantern_local() -> Vector2:
	if t >= T_SEAT:
		return ART.SEAT
	var t1: float = maxf(_t0, 0.24) if mode == Mode.PERSON else _t0
	var u: float = clampf((t - t1) / maxf(0.05, T_SEAT - t1), 0.0, 1.0)
	var e: float = u * u * (3.0 - 2.0 * u)
	return _from.lerp(ART.SEAT, e) + Vector2(0.0, -sin(e * PI) * (20.0 if mode == Mode.PERSON else 3.0))


func _drive_lantern() -> void:
	if not _own_lantern or _returned:
		return
	var w: LxWick = _wick()
	if w == null or w.lantern == null or not is_instance_valid(w.lantern):
		return
	var lan: LxLantern = w.lantern
	lan.state = LxLantern.State.HANGING
	lan.pos = beacon.pos + lantern_local() + Vector2(0.0, 5.0)
	lan.prev_pos = lan.pos
	lan.vel = Vector2.ZERO
	lan.carrier = null
	lan.hang_timer = lan.hang_max
	lan.global_position = lan.pos.round()
	lan.visible = false


func _return_lantern() -> void:
	if not _own_lantern or _returned:
		return
	_returned = true
	var w: LxWick = _wick()
	if w == null or w.lantern == null or not is_instance_valid(w.lantern):
		return
	var lan: LxLantern = w.lantern
	lan.visible = true
	lan.pos = beacon.pos + ART.SEAT + Vector2(0.0, 5.0)
	lan.state = LxLantern.State.HANGING
	lan.start_recall(w, Lx.world)
	lan.harmless_recall = true


func _burst(at: Vector2, r: float, i: float, d: float) -> void:
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.add_burst_light(at, r, i * (0.7 if LxHudFx.flash_reduced() else 1.0), d)


## The climbing flame's head (beacon-local y), and 0..1 for how far the stone has warmed.
func head_y() -> float:
	if t < T_CRADLE:
		return STOPS[0]
	if t >= t_bowl:
		return STOPS[3]
	var span: float = (t_bowl - T_CRADLE) / 3.0
	var s: int = clampi(int((t - T_CRADLE) / span), 0, 2)
	var u: float = clampf(((t - T_CRADLE) - float(s) * span) / (span * 0.7), 0.0, 1.0)
	return lerpf(STOPS[s], STOPS[s + 1], u * u * (3.0 - 2.0 * u))


## The light pool the beacon casts during the ceremony. Vector4(x, y, r, strength).
func light_pool() -> Vector4:
	var p: Vector2 = beacon.pos
	if t < T_SEAT:
		return Vector4(p.x, p.y - 18.0, 30.0, 0.7)
	if t < T_CRADLE:
		var u: float = (t - T_SEAT) / (T_CRADLE - T_SEAT)
		return Vector4(p.x, p.y - 17.0, 22.0 + 16.0 * u, 0.75 + 0.3 * u)
	if t < t_bowl:
		return Vector4(p.x, p.y + head_y() + 2.0, 50.0 + (STOPS[0] - head_y()) * 0.5, 1.25)
	if t < t_catch:
		return Vector4(p.x, p.y - 42.0, 40.0, 0.9)
	var s: float = clampf((t - t_catch) / 0.6, 0.0, 1.0)   # the pool grows with the front instead of popping
	return Vector4(p.x, p.y - 26.0, lerpf(60.0, 138.0, s), 1.45 + (1.0 - s) * 0.4)


func _climb_body() -> String:
	if t >= t_catch:
		return "body_lit"
	if t >= t_bowl:
		return "body_climb_3"
	if t >= _stop_time(2):
		return "body_climb_2"
	if t >= _stop_time(1):
		return "body_climb_1"
	if t >= T_SEAT + 0.25:
		return "body_climb_0"
	return "body_unlit"


func draw(ci: CanvasItem, clock: float, fred: bool) -> void:
	var caught: bool = t >= t_catch
	var ft: float = t - t_catch
	ART.body_shimmer(ci, _climb_body(), clock, (0.0 if fred else (1.0 if caught else 0.0)))
	# the cradle: the flame catches and licks up the niche, then keeps burning there as the pilot
	if t >= T_SEAT and (_own_lantern or mode == Mode.LIGHT):
		var cu: float = clampf((t - T_SEAT) / (T_CRADLE - T_SEAT), 0.0, 1.0)
		if cu >= 1.0:
			ART.loop(ci, "pilot", clock, 10.0)
		else:
			ART.frame(ci, "cradle_%d" % mini(3, int(cu * 4.0)))
	if not caught:
		ART.frame(ci, "ember_%d" % (int(clock * 2.6) % 4))
		if t >= T_CRADLE:
			# V20B BEACONFIX (Marwan: no spread-out fire part way up, "it feels like the fire gets lit up in between"):
			# ONE flame front climbs from the cradle, a dim burnt trail behind it, nothing lit ahead of it, no
			# particles; the roaring fire waits for the crown.
			var hy: float = head_y()
			ART.draw_trail(ci, hy)
			if t < t_bowl:
				ART.loop(ci, "head", clock, 12.0, Vector2(0.0, hy))
		if t >= t_bowl: # the bowl catching: the kindling flares higher and higher, never a lull before the burst
			var ku: float = (t - t_bowl) / maxf(0.1, t_catch - t_bowl)
			ART.frame(ci, ("burst_0" if (int(clock * (8.0 + 14.0 * ku)) % 3 != 0 and ku > 0.25) else "kindle_%d" % (int(clock * 14.0) % ART.count("kindle"))))
			if not fred:
				ART.draw_inhale(ci, (t - t_bowl) / maxf(0.1, t_catch - t_bowl), clock)
	else:
		var bt: float = 0.11 if big else 0.1
		var nb: int = 8 if big else 6
		var bk: int = int(ft / bt)
		if bk < nb:
			ART.frame(ci, ("burst_big_%d" if big else "burst_%d") % bk)
		elif big and ft < post() + 0.6:
			ART.loop(ci, "great", clock, 12.0)
		else:
			ART.loop(ci, "fire", clock, 12.0)
		ART.draw_sparks(ci, ft, (10 if fred else (26 if big else 18)), big)
		if big and not fred:
			ART.draw_ember_rain(ci, ft, 40)
		if gift_dash and ft >= 0.35 and ft < 0.95:
			_draw_gift(ci, (ft - 0.35) / 0.6)
	if _own_lantern and t >= T_SEAT and t < T_SEAT + 0.16:
		ci.draw_arc(ART.SEAT, 5.0 if t < T_SEAT + 0.08 else 7.0, 0.0, TAU, 14, LxPalette.PAL["cream" if t < T_SEAT + 0.08 else "gold"] as Color, 1.0, false)
	if _own_lantern and not _returned and t < T_SEAT and t > 0.26: # a glint trail behind the lantern's arc
		for k: int in range(1, 4):
			var tb: float = t - float(k) * 0.05
			if tb > 0.24:
				var keep: float = t
				t = tb
				var p: Vector2 = lantern_local()
				t = keep
				ART.px(ci, p, "gold" if k == 1 else ("apricot" if k == 2 else "coral"))
	if _own_lantern and not _returned:
		var flame: float = 1.0 - clampf((t - T_SEAT) / (T_CRADLE - T_SEAT), 0.0, 1.0) * 0.4 if not caught else 1.0
		ART.draw_lantern_seated(ci, lantern_local(), clock, flame)


## Ground ring (drawn by the beacon's ground node, under the actors): the light front rolling out from the catch.
func draw_ground(ci: CanvasItem, fred: bool) -> void:
	if t < t_catch:
		return
	ART.draw_ground_ring(ci, (t - t_catch) * LxLightLift.FRONT_SPEED, 230.0 if big else 196.0, fred)
	if big:
		ART.draw_ground_ring(ci, (t - t_catch - 0.25) * LxLightLift.FRONT_SPEED, 200.0, fred)


## The Orchard beacon's gift: the coral dash emblem drops out of the fire into the seated lantern.
func _draw_gift(ci: CanvasItem, u: float) -> void:
	var e: float = u * u
	var c: Vector2 = (ART.CROWN + Vector2(0.0, -12.0)).lerp(ART.SEAT + Vector2(0.0, -2.0), e).round()
	for r: Rect2 in [Rect2(-4.0, -2.0, 3.0, 1.0), Rect2(-3.0, 0.0, 4.0, 1.0), Rect2(-4.0, 2.0, 3.0, 1.0)]:
		ci.draw_rect(Rect2(c + r.position, r.size), LxPalette.PAL["coral"] as Color)
	for k: int in range(3):
		ci.draw_rect(Rect2(c + Vector2(1.0 + float(k), -float(2 - k)), Vector2.ONE), LxPalette.PAL["cream"] as Color)
		ci.draw_rect(Rect2(c + Vector2(1.0 + float(k), float(2 - k)), Vector2.ONE), LxPalette.PAL["cream"] as Color)
