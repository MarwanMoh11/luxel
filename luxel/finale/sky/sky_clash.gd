extends RefCounted
## The last stand (LxSkyFinale stage "clash"): the Keeper becomes one huge maw over the arena and pulls; Wick's
## light meets his dark in a beam clash. Hold fire (or mash it) to push the light back down his throat; let go and
## the dark slides toward Wick; every few seconds the maw flares coral and surges (shown first). If the dark reaches
## Wick it bites (a heart, logged as warned: the front is on screen the whole time). At the top the light goes in
## and he bursts. Pip's lime surges in the beam on every press.

const Maw := preload("res://luxel/finale/sky/sky_maw.gd")
const Flow := preload("res://luxel/finale/sky/sky_flow.gd")
const PUSH_HOLD: float = 0.100
const PUSH_TAP: float = 0.035
const SLIP: float = 0.12
const SURGE_EVERY: float = 2.6
const SURGE_TELL: float = 0.6
const SURGE: float = 0.16
const START_P: float = 0.42
const WICK_Y: float = 76.0

var p: float = START_P
var t: float = 0.0
var surge_t: float = 0.0
var held_prev: bool = false
var surge_tell: float = -1.0
var bites: int = 0
var lime: float = 0.0
var won: bool = false
var maw: Vector2 = Vector2.ZERO
var wick_at: Vector2 = Vector2.ZERO


func start(f: LxSkyFinale) -> void:
	var k: LxSkyKeeper = f.keeper
	k.visible = false
	k.hazards.clear()
	maw = Maw.throat(Maw.clash_face(f.floor_rect)) # MAWFIX: his open mouth (sky_maw.gd): the beams meet in it
	wick_at = f.floor_rect.get_center() + Vector2(0, WICK_Y) # BEAM2: the mock's framing (his mouth high, Wick low)
	Lx.camera.set_cinematic_focus(f.floor_rect.get_center(), 0.55)
	f.kit.set_beam_clash_mode(true, contact())
	LxBeamClash.ensure(f) # BEAM2: the clash's drawing (beam_clash.gd)
	var w: LxWick = f.wick()
	if w != null:
		w.move_dash.cancel()
		w.set_move_locked("dash", true)
	# The maw stage (sky_flow.gd) already roared and shook as his face opened.


func _held() -> bool:
	return Lx.input != null and Lx.input.is_action_active("lx_fire")


func contact() -> Vector2:
	return maw.lerp(wick_at, 1.0 - p).round()


func tick(f: LxSkyFinale, dt: float) -> void:
	if won:
		return
	t += dt
	var w: LxWick = f.wick()
	if w != null:
		wick_at = Flow.band(wick_at) # SKYFIX2: his spot stays between the bars (the beam's foot follows it)
		var bc: LxBeamClash = LxBeamClash.current()
		var down: Vector2 = Vector2(0.0, roundf(bc.wick_dy)) if bc != null else Vector2.ZERO # driven down on his shoves
		w.global_position = w.global_position.move_toward(wick_at + down, 320.0 * dt)
		Flow.keep_in_band(w)
		w.facing = Vector2.UP
	var push := f.kit.get_beam_push()
	var held := push > 0.05
	lime = maxf(0.0, lime - dt * 3.0)
	if held:
		p += PUSH_HOLD * push * dt
		if not held_prev:
			p += PUSH_TAP
			lime = 1.0

		if int(t * 6.0) != int((t - dt) * 6.0) and Lx.input != null:
			Lx.input.rumble(0.15, 0.25, 0.08)
	else:
		p -= SLIP * dt
	held_prev = held
	surge_t += dt
	if surge_tell < 0.0 and surge_t >= SURGE_EVERY:
		surge_tell = 0.0
	if surge_tell >= 0.0:
		surge_tell += dt
		if surge_tell >= f.keeper.tell(SURGE_TELL):
			p -= SURGE
			surge_tell = -1.0
			surge_t = 0.0
			if Lx.events != null:
				Lx.events.shake_requested.emit(0.06)
				Lx.events.sfx_requested.emit("keeper_toll", maw, false)
	if p <= 0.0:
		bites += 1
		f.keeper.deal(1.0, maw, "clash_bite", t, SURGE_TELL)
		p = 0.35
	f.kit.set_clash_point(contact(), p)
	if p >= 1.0:
		won = true
		p = 1.0
		if w != null:
			w.set_move_locked("dash", false)
		f.kit.set_beam_clash_mode(false)
		LxSkyWin.begin(f) # FINALE3 ENDING: the explosion, the white, his cloak and his escape (sky_win.gd)


## BEAM2: the clash draws itself on its own layer (beam_clash.gd: the Keeper, the beams, the light, the impacts).
func draw_world(_f: LxSkyFinale, _ci: CanvasItem) -> void:
	pass
