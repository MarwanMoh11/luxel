extends RefCounted
## The Chandelier swings like a pendulum (D4H BOSSMOTION, Marwan's OK on the trailer review: "the Chandelier only
## bobs"). She hangs by her tiara from the chains' hook, so when the hook moves her body lags behind it and swings
## from the tiara, overshoots and settles; her hoop-skirt cage lags the bodice (it swings again about her waist) and
## the candle flames trail. A damped pendulum driven by the hook's acceleration (plus a slow drive at its own period,
## so a hanging lady never quite stops); the sheet holds one frame per (angle, lag) in `pend` / `pend_p2`
## (tools/epic/creatures/chandelier.py PEND_ANG, PEND_LAG: keep in step) and this picks the frame.
## Drawing only: the hook (brain.hook_point, the chains drawn and shot), her position, every timer and the fight's
## dice stay the brain's; it never touches the global RNG. Shown where her stand or her settle would play (routine,
## phase 2, recover), never over a tell, a commit (they keep their own baked tilts), a stagger, a hurt pose, the tic,
## the intro, a phase shift, death or once she has fallen.

const BS := LxBossBase.BossState
const ES := LxEnemyBrain.State
const ANG_STEP: float = 3.0 ## degrees between the sheet's angle frames
const N_ANG: int = 11 ## -15 .. +15 degrees (chandelier.py PEND_ANG)
const MID: int = 5 ## the hanging-straight frame
const FRAME_S: float = 0.1 ## each frame's slot in the anim (chandelier.py PEND_MS)
const MAX_RAD: float = deg_to_rad(15.0)
const W0: float = TAU / 2.1 ## her own period, ~2.1 s: a heavy iron gown on a short chain
const DAMP: float = 0.85 ## 1/s
const L_PX: float = 60.0 ## how far a hook acceleration swings her: theta = a / (W0^2 * L_PX) under a steady push
const MAX_W: float = 2.6 ## rad/s: the hardest she swings (a sweep's start and stop are one-frame jolts)
const DRIVE: float = 0.20 ## rad/s^2 at her own period: about 4 degrees of idle swing
const Y_ROLL: float = 0.35 ## a push toward or away from the camera shows as this much roll (the sheet's end-on factor)
const HEM_PX: float = 33.0 ## tiara to hem
const LAG_V: float = 14.0 ## px/s of hem speed that shows the cage lagging and the flames trailing
const BAKED_END: Dictionary = {"wax": -6.0, "spin": 10.0} ## a move's last baked tilt (chandelier.py MOTION), its settle starts there

var theta: float = 0.0 ## rad, screen: + = the hem to screen left (the sheet's tilt sign)
var omega: float = 0.0
var showing: bool = false
var _hook: Vector2 = Vector2.INF
var _vel: Vector2 = Vector2.ZERO
var _t: float = 0.0
var _hem_v: float = 0.0
var _prev_state: int = -1


func reset() -> void:
	theta = 0.0; omega = 0.0; showing = false; _hook = Vector2.INF; _vel = Vector2.ZERO; _t = 0.0; _hem_v = 0.0
	_prev_state = -1


func tick(b: LxChandelierBoss, dt: float) -> void:
	if dt <= 0.0:
		return # a hit-stop freeze holds the swing
	_t += dt
	var hook: Vector2 = b.pos + Vector2(0.0, b.drop_y)
	var v: Vector2 = Vector2.ZERO if _hook == Vector2.INF else (hook - _hook) / dt
	if _hook != Vector2.INF and hook.distance_to(_hook) > 40.0:
		v = _vel # a placement (reset, retry), not a push
	_hook = hook
	var acc: Vector2 = (v - _vel) / dt
	_vel = v
	var f: Vector2 = Vector2.from_angle(b.facing)
	var ax: float = acc.x + acc.y * Y_ROLL * (1.0 if f.x >= 0.0 else -1.0)
	if b.floor_fx != null and b.floor_fx.lean_k > 0.0: # D4J: the floor leans and she swings to its low side
		ax -= b.floor_fx.lean_dir * b.floor_fx.lean_k * 120.0
	if b.state == ES.RECOVER and _prev_state == ES.COMMIT and BAKED_END.has(b.active_attack_id):
		var deg: float = float(BAKED_END[b.active_attack_id])
		theta = deg_to_rad(deg) * (-1.0 if (_side(f) and f.x < 0.0) else 1.0) * (1.0 if _side(f) else 0.5)
	elif b.state == ES.RECOVER and _prev_state == ES.COMMIT and b.active_attack_id == "plunge":
		omega += 1.4 * (1.0 if f.x >= 0.0 else -1.0) # the plunge's landing jolts her into a swing
	_prev_state = b.state
	var still: bool = str(b.get_meta(&"anim_override", "")) == "tic" or b.grounded
	var drive: float = 0.0 if (still or LxHudFx.flash_reduced()) else DRIVE * sin(W0 * _t)
	var a: float = -W0 * W0 * sin(theta) - (DAMP * (4.0 if still else 1.0)) * omega + ax / L_PX * cos(theta) + drive
	omega = clampf(omega + a * dt, -MAX_W, MAX_W)
	theta += omega * dt
	if absf(theta) > MAX_RAD:
		theta = signf(theta) * MAX_RAD
		omega *= -0.25 # the cage's own weight stops it short
	_hem_v = _vel.x - HEM_PX * cos(theta) * omega
	_pick(b)


## Sets the `pend` override where her stand or her settle would play, and takes it away elsewhere.
func _pick(b: LxChandelierBoss) -> void:
	var cur: String = str(b.get_meta(&"anim_override", ""))
	var mine: bool = cur.begins_with("pend")
	var want: String = "pend_p2" if b.phase >= 2 else "pend"
	var ok: bool = (cur == "" or mine) and not b.grounded and b._sprite_sheet != null \
		and b._sprite_sheet.animations.has(want) and b.state != ES.TELL and b.state != ES.COMMIT \
		and b.state != ES.STAGGER and b.state != ES.DEAD \
		and not (b.boss_state in [BS.INTRO, BS.PHASE_SHIFT, BS.DEATH])
	showing = ok
	if ok:
		b.set_meta(&"anim_override", want)
	elif mine:
		b.remove_meta(&"anim_override")


## Called from the boss's _visual_offset, i.e. at draw time just before the base draw picks the frame: sets the
## sprite clock so `local` time lands in this (angle, lag) frame's slot (LxBrainDraw.anim_time reads the same fields).
func sync_clock(b: LxChandelierBoss) -> void:
	var cur: String = str(b.get_meta(&"anim_override", ""))
	if not cur.begins_with("pend") or b.has_meta(&"lx_pose_hold"):
		return
	if b.state == ES.TELL or b.state == ES.COMMIT or b.state == ES.STAGGER or b.grounded:
		b.remove_meta(&"anim_override") # a tell that began after this tick's pick keeps its own frames
		showing = false
		return
	var fi: int = frame_index(b)
	b._anim_name = cur
	b._anim_state = b.state if LxEnemyBrain._STATE_ANIMS.has(b.state) else -1
	b._anim_t0 = b.anim_t - (float(fi) + 0.5) * FRAME_S
	b._anim_timer_last = b.state_timer


## The sheet frame for the swing now: angle index * 3 + lag index; a side view facing left is drawn mirrored.
func frame_index(b: LxChandelierBoss) -> int:
	var f: Vector2 = Vector2.from_angle(b.facing)
	var mir: float = -1.0 if (_side(f) and f.x < 0.0) else 1.0
	var ai: int = clampi(int(roundf(rad_to_deg(theta * mir) / ANG_STEP)) + MID, 0, N_ANG - 1)
	var hv: float = _hem_v * mir
	var li: int = 2 if hv > LAG_V else (0 if hv < -LAG_V else 1) # moving right: the cage and flames trail left
	if (li == 2 and ai >= MID + 3) or (li == 0 and ai <= MID - 3):
		li = 1 # agy round 2: body and cage together past ~20 degrees break the hoops into jaggies: no lag out there
	return ai * 3 + li


## The angle as drawn (screen, degrees, + = hem to the left), snapped to the sheet's frames.
func drawn_deg(b: LxChandelierBoss) -> float:
	var f: Vector2 = Vector2.from_angle(b.facing)
	var mir: float = -1.0 if (_side(f) and f.x < 0.0) else 1.0
	return float(floori(frame_index(b) / 3.0) - MID) * ANG_STEP * mir


static func _side(f: Vector2) -> bool:
	return absf(f.y) <= absf(f.x) * 1.15
