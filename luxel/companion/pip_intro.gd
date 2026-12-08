class_name LxPipIntro
extends Node2D
## Pip's arrival on 2:overworld (docs/fullgame/epic/PIP_INTRO_PLAN.md). Plays by itself the first time
## Wick is at the Tidewater landing: a wordless, letterboxed OPENING (Pip peeks from the crates, hops to the
## lantern, the gull snatches it), then PLAY (the player throws the lantern as bait, the Bell Isle rule),
## then the RESCUE (the gull bites the lantern, Pip falls, wakes and chooses Wick via complete_meeting()).
## Wick is held during the scripted parts (LxInputService cinematic hold), stays in frame, and the camera
## always hands back to Wick-follow. Skip = hold a skip input SKIP_HOLD once the chevrons show (LxPipIntroOverlay);
## skip never fires a bolt or throw and never skips the play part. Wick is invulnerable while held (LxWick).
## The gull and Pip are driven by LxPipMeeting; this node only directs.

signal phase_changed(phase: int)

enum Phase { ARMED, OPENING, PLAY, RESCUE, DONE }

const START_R: float = 120.0
const START_DY: float = 112.0 # Wick within this of the piling's y, so the perched gull fits the two-shot
const STAGE_C: Vector2 = Vector2(172.0, 288.0)
const ARRIVE_DELAY: float = 0.6
const SKIP_GLYPH_T: float = 1.2 # chevrons show (and the hold counts) from here
const SKIP_HOLD: float = 0.7
const MOUSE_DELAY: float = 1.5
const MOUSE_DELAY_KNOWN: float = 4.0 # once Wick has baited the Bell Isle Snatcher (tut_bait_done)
const MOUSE_AFTER_RECALL: float = 4.0
const CUE_R: float = 200.0
const OPENING_LEN: float = 9.4
const RESCUE_TIMEOUT: float = 9.0
const NO_THROW_WAIT: float = 1.0
const FRAME_HALF: Vector2 = Vector2(148.0, 62.0) # keeps Wick >= 12 px inside the 320x148 letterboxed view
const HOP_ARC: Array[float] = [12.0, 10.0, 8.0]
const HOP_LEN: float = 16.0 # Pip's three hops are this long at most; from farther it flies out first
const STARTLE_D: float = 22.0 # Pip darts this far off the lantern, seaward, before the gull strikes

static var active: LxPipIntro = null

var phase: Phase = Phase.ARMED
var t: float = 0.0 ## seconds in the current phase
var meeting: LxPipMeeting = null
var staged: bool = false ## the no-throw fallback is playing

var _prev_t: float = 0.0
var _armed_t: float = 0.0
var _clock: float = 0.0
var _wick: LxWick = null
var _hold: bool = false
var _letterbox: bool = false
var _silenced: bool = false
var _cam_cleared: bool = true
var _cue_w: float = 0.0
var _cue_t: float = 0.0
var _mouse_need: float = MOUSE_DELAY
var _lantern_was_out: bool = false
var _no_throw_t: float = 0.0
var _swell_r: float = 0.0
var _bitten: bool = false
var _bait: Vector2 = LxPipMeeting.BAIT_FALLBACK
var _overlay: LxPipIntroOverlay = null
var _skip_hold: float = 0.0


func _ready() -> void:
	top_level = true
	global_position = Vector2.ZERO
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overlay = LxPipIntroOverlay.new()
	_overlay.intro = self
	add_child(_overlay)


## Region change: load_island_region restarts the music itself.
func _exit_tree() -> void:
	teardown(false)
	if active == self:
		active = null


## Ends a scripted part now, as on a region change: hold, camera, letterbox, chevrons, lure gate. The music
## restarts only if `restore_music` (quit to title leaves the title cue to enter_title). In the tree the scene
## re-arms from the saved stage, so it replays if the game comes back here.
func teardown(restore_music: bool) -> void:
	if _letterbox:
		var nar: Object = _narration()
		if nar != null:
			nar.call("set_letterbox", false, 0.0)
			if nar.has_method("clear_transient"):
				nar.call("clear_transient")
		_letterbox = false
	_set_hold(false)
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.clear_cinematic_focus(0.0)
	_cam_cleared = true
	if restore_music:
		_restore_music()
	_silenced = false
	_swell_r = 0.0
	_cue_w = 0.0
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.release_all()
		_overlay.visible = false
	_skip_hold = 0.0
	var live: bool = phase == Phase.OPENING or phase == Phase.RESCUE
	if meeting != null and is_instance_valid(meeting):
		meeting.lure_enabled = true
		if live and is_inside_tree() and not meeting.is_finished():
			meeting.begin()
			staged = false
			phase = Phase.PLAY if meeting.beat != LxPipMeeting.Beat.SCRIPT else Phase.ARMED
			t = 0.0
			_prev_t = 0.0
			_armed_t = 0.0


func is_scene_live() -> bool:
	return _hold or _letterbox or not _cam_cleared or _silenced or phase == Phase.OPENING or phase == Phase.RESCUE


func flow_id() -> int:
	return _flow()


func modal_open() -> bool:
	return _modal_open()


## A skip input pressed now starts a hold (LxPipIntroOverlay tracks it).
func skip_window_open() -> bool:
	if not _letterbox or (phase != Phase.OPENING and phase != Phase.RESCUE) or _flow() != 2 or _modal_open():
		return false
	return meeting != null and is_instance_valid(meeting) and not meeting.is_finished()


func skip_glyph_visible() -> bool:
	return skip_window_open() and t >= SKIP_GLYPH_T


func skip_hold_ratio() -> float:
	return clampf(_skip_hold / SKIP_HOLD, 0.0, 1.0)


func reset_skip_hold() -> void:
	_skip_hold = 0.0


## Stage 0 (Pip still hidden) arms the opening; stage 1 (the gull has Pip) goes straight to PLAY.
func setup(m: LxPipMeeting) -> void:
	meeting = m
	active = self
	if Lx.state != null and bool(Lx.state.story_flags.get("tut_bait_done", false)):
		_mouse_need = MOUSE_DELAY_KNOWN
	m.snatched.connect(_on_snatched)
	m.lantern_bitten.connect(_on_bitten)
	m.joined.connect(_on_joined)
	_enter(Phase.PLAY if m.beat != LxPipMeeting.Beat.SCRIPT else Phase.ARMED)


func is_holding() -> bool:
	return _hold


func is_letterboxed() -> bool:
	return _letterbox


func cue_visible() -> bool:
	return _cue_w > 0.08 and (phase == Phase.OPENING or phase == Phase.PLAY)


func mouse_visible() -> bool:
	return phase == Phase.PLAY and cue_visible() and _cue_t >= _mouse_need


func is_music_silenced() -> bool:
	return _silenced


func get_light_pools() -> Array[Vector4]:
	var out: Array[Vector4] = []
	if _swell_r >= 1.0 and _wick != null and is_instance_valid(_wick):
		var lp: Vector2 = _lantern_point(_wick)
		out.append(Vector4(lp.x, lp.y, roundf(_swell_r), 0.30))
	if meeting != null and is_instance_valid(meeting) and meeting.beat == LxPipMeeting.Beat.CAUGHT:
		if meeting.gull == LxPipMeeting.Gull.CLIMB or meeting.gull == LxPipMeeting.Gull.PERCH: # Pip in the beak
			var pp: Vector2 = meeting.pip_pos()
			out.append(Vector4(pp.x, pp.y - 1.0, 12.0, 0.34))
	if meeting != null and is_instance_valid(meeting) and meeting.gull == LxPipMeeting.Gull.PERCH:
		if (phase == Phase.OPENING and t >= 7.4) or meeting.gulps > 0:
			var gp: Vector2 = meeting.gull_pos()
			out.append(Vector4(gp.x, gp.y - 4.0, 10.0, 0.30))
	return out


# ---- Ticked by LxFireflyWorldContent inside step_sim (freezes with pause, menus and modals) ----

func tick(dt: float, wick: LxWick) -> void:
	if meeting == null or not is_instance_valid(meeting) or wick == null or not is_instance_valid(wick):
		return
	_wick = wick
	_clock += dt
	_prev_t = t
	t += dt
	_bait = meeting.bait_point(wick)
	if _overlay != null and _overlay.is_held() and skip_glyph_visible():
		_skip_hold += dt
		if _skip_hold >= SKIP_HOLD:
			_overlay.release_all() # a fresh press is needed for the next scripted part
			skip()
	match phase:
		Phase.ARMED: _tick_armed(dt, wick)
		Phase.OPENING: _tick_opening(dt, wick)
		Phase.PLAY: _tick_play(dt, wick)
		Phase.RESCUE: _tick_rescue(wick)
	queue_redraw()


## Skips the scripted part now (public so tests can call it). OPENING -> PLAY (the gull holds Pip on
## the piling); RESCUE or the no-throw fallback -> joined. Returns false before the chevrons show.
func skip() -> bool:
	if not _letterbox or t < SKIP_GLYPH_T or meeting == null or not is_instance_valid(meeting):
		return false
	var wick: LxWick = _wick if (_wick != null and is_instance_valid(_wick)) else (Lx.player as LxWick)
	if phase == Phase.OPENING and not staged and wick != null and _can_throw(wick):
		meeting.force_caught()
		_set_letterbox(false, 0.25)
		_clear_cam(0.3)
		_restore_music()
		_enter(Phase.PLAY)
		return true
	if phase == Phase.OPENING or phase == Phase.RESCUE:
		if meeting.is_finished():
			return false
		_set_letterbox(false, 0.25)
		meeting.force_join(Lx.companion as LxFireflyCompanion, wick) # -> _on_joined
		return true
	return false


# ---- Phases ----

func _enter(p: Phase) -> void:
	phase = p
	t = 0.0
	_prev_t = 0.0
	_skip_hold = 0.0
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.release_all()
	if meeting != null and is_instance_valid(meeting):
		meeting.lure_enabled = p != Phase.OPENING
	match p:
		Phase.PLAY:
			_swell_r = 0.0
			_set_hold(false)
			_cue_t = 0.0
			if Lx.events != null:
				Lx.events.save_requested.emit("pip_intro")
		Phase.DONE:
			_swell_r = 0.0
			_cue_w = 0.0
	phase_changed.emit(int(p))


func _tick_armed(dt: float, wick: LxWick) -> void:
	if meeting.beat != LxPipMeeting.Beat.SCRIPT:
		_enter(Phase.PLAY)
		return
	if not _gates_ok(wick):
		_armed_t = 0.0
		return
	_armed_t += dt
	var wp: Vector2 = wick.global_position
	if _armed_t >= ARRIVE_DELAY and wp.distance_to(STAGE_C) <= START_R and absf(wp.y - LxPipMeeting.PILING.y) <= START_DY:
		_begin_opening(wick)


func _begin_opening(wick: LxWick) -> void:
	if wick.lantern != null and is_instance_valid(wick.lantern) and wick.lantern.is_out() and wick.has_lantern():
		wick.lantern.reset_to_hand(wick.global_position) # the opening needs the lantern in hand
	_enter(Phase.OPENING)
	if Lx.state != null:
		Lx.state.story_flags.erase(LxPipMeeting.FLAG_SPOT)
	_set_hold(true, LxPipMeeting.CRATES - wick.global_position)
	_set_letterbox(true, 0.5)
	var nar: Object = _narration()
	if nar != null and nar.has_method("unsay"):
		nar.call("unsay", "main") # the island's arrival line never sits in the wordless opening's bar
	_silence(1.2)
	_cam_cleared = false
	if Lx.camera != null:
		Lx.camera.set_cinematic_focus(wick.global_position, 0.3)
	_swell_r = 30.0


func _tick_opening(dt: float, wick: LxWick) -> void:
	var wp: Vector2 = wick.global_position
	var lp: Vector2 = wp + Vector2(0.0, -6.0)
	var throw_ok: bool = _can_throw(wick)
	if t < 9.0:
		_swell_r = lerpf(30.0, 38.0, clampf(t / 0.8, 0.0, 1.0))
	elif throw_ok:
		_swell_r = lerpf(38.0, 0.0, clampf((t - 9.0) / 0.4, 0.0, 1.0))
	if _at(0.8): _focus(wp, wp.lerp(LxPipMeeting.CRATES, 0.55), 1.2)
	if _at(2.6): _focus(wp, lp.lerp(LxPipMeeting.CRATES, 0.3), 1.0)
	if _at(6.35): _focus(wp, LxPipIntroShots.two_shot(wp, LxPipMeeting.PILING), 0.9)
	if meeting.beat == LxPipMeeting.Beat.SCRIPT:
		_script_pip(lp)
	if _at(1.3): _sfx("pip_chirp", LxPipMeeting.CRATES)
	var hops: Array[float] = LxPipIntroShots.hop_landings()
	for hi: int in range(hops.size()):
		if _at(hops[hi]): _sfx("pip_chirp" if hi == 1 else "pip_curious", meeting.script_pip_pos)
	if _at(4.75):
		_sfx("pip_happy", meeting.script_pip_pos)
		meeting.burst(meeting.script_pip_pos, 6, "gold", 18.0)
	if _at(LxPipIntroShots.STARTLE_T):
		var pp: Vector2 = LxPipIntroShots.startle_target(lp)
		meeting.shadow_pass(pp + Vector2(72.0, 26.0), pp + Vector2(2.0, 8.0), 0.45)
		_sfx("gull_dodge", pp)
	if _at(5.75) and meeting.beat == LxPipMeeting.Beat.SCRIPT:
		meeting.start_snatch_at(meeting.script_pip_pos, 0.6)
	if t >= 6.35 and Lx.input != null:
		Lx.input.set_cinematic_aim(meeting.gull_pos() - wp)
	if _at(7.9) or _at(8.7):
		meeting.lean_now()
	if t >= 8.6 and throw_ok:
		_cue_w = move_toward(_cue_w, 0.5, dt * 2.0)
	if _at(9.0) and throw_ok:
		_clear_cam(0.7)
		_set_letterbox(false, 0.4)
		_restore_music()
	if t < OPENING_LEN:
		return
	if meeting.beat == LxPipMeeting.Beat.SCRIPT or meeting.gull != LxPipMeeting.Gull.PERCH:
		meeting.force_caught() # never leave the scene half-staged
	if throw_ok:
		_enter(Phase.PLAY)
	else:
		_start_staged(wick)


## The opening's Pip (LxPipIntroShots): peeks twice, comes out, three short hops to the lantern, circles
## it, then darts seaward when the gull's shadow passes.
func _script_pip(lp: Vector2) -> void:
	var sp: Dictionary = LxPipIntroShots.pip_at(t, lp)
	meeting.script_pip_pos = sp["pos"] as Vector2
	meeting.script_pip_visible = bool(sp["vis"])
	meeting.script_pip_pose = LxFireflyCompanion.Pose.NORMAL
	meeting.script_light_r = float(sp["r"])


func _tick_play(dt: float, wick: LxWick) -> void:
	if meeting.beat == LxPipMeeting.Beat.FALL or meeting.gull == LxPipMeeting.Gull.LUNGE:
		_start_rescue(wick)
		return
	if meeting.is_finished():
		_enter(Phase.DONE)
		return
	var near: bool = wick.global_position.distance_to(LxPipMeeting.PILING) <= CUE_R
	var throw_ok: bool = _can_throw(wick)
	if not throw_ok and near and meeting.gull == LxPipMeeting.Gull.PERCH and _gates_ok(wick):
		_no_throw_t += dt # a stage-1 save without the throw: never stall
		if _no_throw_t >= NO_THROW_WAIT:
			_start_staged(wick)
			return
	else:
		_no_throw_t = 0.0
	var out: bool = _lantern_out(wick)
	if out:
		_lantern_was_out = true
		_cue_t = 0.0
	elif _lantern_was_out:
		_lantern_was_out = false
		_mouse_need = MOUSE_AFTER_RECALL
		_cue_t = 0.0
	var busy: bool = LxHudFx.is_ceremony_active() or _modal_open() or _flow() != 2 or _letterbox
	var want: bool = throw_ok and not out and near and not busy and meeting.gull == LxPipMeeting.Gull.PERCH
	if want:
		_cue_t += dt
	_cue_w = move_toward(_cue_w, 1.0 if want else 0.0, dt * 3.0)


func _start_staged(wick: LxWick) -> void:
	staged = true
	if meeting.beat != LxPipMeeting.Beat.CAUGHT or meeting.gull != LxPipMeeting.Gull.PERCH:
		meeting.force_caught()
	meeting.staged_lure()
	_start_rescue(wick)


func _start_rescue(wick: LxWick) -> void:
	var lp: Vector2 = _lantern_point(wick)
	_enter(Phase.RESCUE)
	_bitten = false
	_cue_w = 0.0
	_set_hold(true, lp - wick.global_position)
	if not _letterbox:
		_set_letterbox(true, 0.3)
	_silence(0.5)
	_cam_cleared = false
	_focus(wick.global_position, wick.global_position.lerp(lp, 0.5), 0.5)
	_swell_r = 38.0 if staged else 0.0


func _tick_rescue(wick: LxWick) -> void:
	if staged and not _bitten:
		_swell_r = lerpf(38.0, 60.0, clampf(t / 0.5, 0.0, 1.0))
	elif _swell_r > 0.0:
		_swell_r = maxf(0.0, _swell_r - 120.0 * (t - _prev_t))
	if meeting.gull == LxPipMeeting.Gull.LUNGE and Lx.input != null:
		Lx.input.set_cinematic_aim(meeting.gull_pos() - wick.global_position)
	if meeting.beat == LxPipMeeting.Beat.CHOOSE and meeting.beat_time() >= 1.7:
		_clear_cam(0.8) # Pip has looked out to sea and starts flying to Wick
	var looping: bool = meeting.beat == LxPipMeeting.Beat.CHOOSE and meeting.beat_time() >= 2.6
	if _letterbox and (looping or meeting.is_finished()):
		_set_letterbox(false, 0.4) # off before the join: the lantern bubble refuses during a ceremony
	if t >= RESCUE_TIMEOUT and not meeting.is_finished():
		_set_letterbox(false, 0.25)
		meeting.force_join(Lx.companion as LxFireflyCompanion, wick)


# ---- Meeting signals ----

func _on_snatched() -> void:
	if Lx.camera != null and _wick != null and is_instance_valid(_wick):
		Lx.camera.add_kick(LxPipMeeting.PILING - _wick.global_position, 2.0)


func _on_bitten() -> void:
	_bitten = true
	if Lx.hitstop != null:
		Lx.hitstop.trigger(0.06)
	if Lx.camera != null and _wick != null and is_instance_valid(_wick):
		Lx.camera.add_kick(meeting.gull_pos() - _wick.global_position, 2.0)


func _on_joined() -> void:
	if _letterbox:
		_set_letterbox(false, 0.3)
	_clear_cam(0.6)
	_set_hold(false)
	if Lx.audio != null:
		Lx.audio.play_stinger("stinger_lamp")
	_silenced = true # force the island music back on after the stinger
	_restore_music()
	_enter(Phase.DONE)


# ---- Helpers ----

## Fires once when the phase clock crosses `t0`.
func _at(t0: float) -> bool:
	return _prev_t < t0 and t >= t0


## The framing rule: the camera centre never strays more than FRAME_HALF from Wick.
func _frame(wp: Vector2, shot: Vector2) -> Vector2:
	return wp + (shot - wp).clamp(-FRAME_HALF, FRAME_HALF)


func _focus(wp: Vector2, shot: Vector2, secs: float) -> void:
	if Lx.camera != null:
		Lx.camera.set_cinematic_focus(_frame(wp, shot), secs)
		_cam_cleared = false


func _clear_cam(secs: float) -> void:
	if Lx.camera != null and not _cam_cleared:
		Lx.camera.clear_cinematic_focus(secs)
	_cam_cleared = true


func _set_hold(on: bool, aim: Vector2 = Vector2.ZERO) -> void:
	if Lx.input == null:
		return
	if on:
		Lx.input.set_cinematic_hold(true, aim)
		_hold = true
	elif _hold:
		_hold = false
		Lx.input.set_cinematic_hold(false)
		var w: LxWick = _wick if (_wick != null and is_instance_valid(_wick)) else (Lx.player as LxWick)
		if w != null and is_instance_valid(w):
			w.prime_input_edges() # a button still held after the release never fires


func _set_letterbox(on: bool, secs: float) -> void:
	var nar: Object = _narration()
	if nar != null:
		nar.call("set_letterbox", on, secs)
	_letterbox = on


func _silence(secs: float) -> void:
	if Lx.audio != null:
		Lx.audio.silence_music(secs)
		_silenced = true


func _restore_music() -> void:
	if _silenced and Lx.audio != null:
		Lx.audio.start_region_music(2, "overworld")
	_silenced = false


func _can_throw(wick: LxWick) -> bool:
	if Lx.state == null or not Lx.state.has_move("throw") or not wick.has_lantern():
		return false
	return not (wick.move_throw != null and wick.move_throw.locked)


func _lantern_out(wick: LxWick) -> bool:
	return wick.lantern != null and is_instance_valid(wick.lantern) and wick.lantern.is_lure_active()


func _lantern_point(wick: LxWick) -> Vector2:
	if _lantern_out(wick):
		return wick.lantern.pos
	return wick.global_position + Vector2(0.0, -6.0)


func _gates_ok(wick: LxWick) -> bool:
	if _flow() != 2 or _modal_open() or wick.dead or wick.is_mounted() or LxHudFx.is_ceremony_active():
		return false
	var lt: LxLantern = wick.lantern
	if lt != null and is_instance_valid(lt) and lt.state == LxLantern.State.CARRIED:
		return false # a thief has it: wait until it is back
	var hud: Object = Lx.ui.get("hud") as Object if Lx.ui != null else null
	var cer: Object = hud.get("ceremony") as Object if (hud != null and is_instance_valid(hud)) else null
	if cer != null and cer.has_method("has_skippable") and bool(cer.call("has_skippable")):
		return false
	var w: Node = Lx.world
	return not (w != null and is_instance_valid(w) and w.has_method("is_arena_locked") and bool(w.call("is_arena_locked")))


func _flow() -> int:
	if Lx.root == null or Lx.root.get("flow") == null:
		return -1
	return int(Lx.root.get("flow"))


func _modal_open() -> bool:
	return Lx.ui != null and Lx.ui.has_method("is_modal_open") and bool(Lx.ui.call("is_modal_open"))


func _narration() -> Object:
	if Lx.ui == null:
		return null
	var nar: Object = Lx.ui.get("narration") as Object
	return nar if (nar != null and is_instance_valid(nar) and nar.has_method("set_letterbox")) else null


func _sfx(id: String, at: Vector2) -> void:
	if Lx.events != null:
		Lx.events.sfx_requested.emit(id, at, true)


# ---- Drawing: the bait cue in the world (the skip chevrons are LxPipIntroOverlay) ----

func _draw() -> void:
	if _cue_w <= 0.08 or _wick == null or not is_instance_valid(_wick):
		return
	if (LxHudFx.is_ceremony_active() and not (_letterbox and phase == Phase.OPENING)) or _modal_open():
		return # the opening's own letterbox doesn't hide the guide that fades in at 8.6
	var fred: bool = LxHudFx.flash_reduced()
	var lp: Vector2 = _lantern_point(_wick)
	LxIsland1TutorialGlyphs.draw_bait_guide(self, lp, _bait, _cue_w, _clock, fred)
	if mouse_visible() and not _lantern_out(_wick):
		var mc: Vector2 = (_wick.global_position + Vector2(14.0, -18.0)).round()
		if Lx.input != null and Lx.input.last_device == "gamepad":
			LxIsland1TutorialGlyphs.draw_gamepad_glyph(self, mc, "lx_throw", _cue_w, _clock, fred)
		else:
			LxIsland1TutorialGlyphs.draw_pixel_mouse(self, mc, true, _cue_w, _clock, fred)

