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
	wick_at = f.floor_rect.get_center() + Vector2(0, 58)
	Lx.camera.set_cinematic_focus(f.floor_rect.get_center(), 0.55)
	f.kit.set_beam_clash_mode(true, contact())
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
		w.global_position = w.global_position.move_toward(wick_at, 320.0 * dt)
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


func draw_world(f: LxSkyFinale, ci: CanvasItem) -> void:
	var fred: bool = LxHudFx.flash_reduced()
	var w: LxWick = f.wick()
	var from: Vector2 = (w.global_position + Vector2(3.0, -10.0)).round() if w != null else wick_at
	_draw_maw(ci, f.keeper, fred)
	preload("res://luxel/finale/sky/beam_clash.gd").draw(ci, f, fred)
	# how to win, shown while the light is losing ground (and the first moments)
	if t < 3.0 or (not _held() and p < 0.5):
		var g: String = Lx.input.get_glyph("lx_fire") if Lx.input != null else "LMB"
		var txt: String = "HOLD " + g
		var pos: Vector2 = (from + Vector2(-float(LxPixelFont.width(txt)) * 0.5, 12.0)).round()
		var blink: bool = fred or int(t * 3.0) % 2 == 0
		LxPixelFont.draw_panel(ci, Rect2(pos - Vector2(4, 3), Vector2(float(LxPixelFont.width(txt)) + 8.0, 11.0)), "night", "gold" if blink else "mauve", "void")
		LxPixelFont.draw_left(ci, txt, pos, LxPalette.color("gold"), 1, Color(0.0, 0.0, 0.0, 0.0))


func _beam(ci: CanvasItem, a: Vector2, b: Vector2, width: float, outer: Color, mid: Color, core: Color) -> void:
	var y := minf(a.y, b.y)
	var length := absf(b.y - a.y)
	var half := roundf(width * 0.5)
	ci.draw_rect(Rect2(a.x - half, y, half * 2, length), outer)
	ci.draw_rect(Rect2(a.x - half + 2, y, half * 2 - 4, length), mid)
	for i: int in ceili(length / 3.0):
		var x := roundf(sin(t * 14.0 - i * 0.5) * 2.0)
		ci.draw_rect(Rect2(a.x + x - 1, y + i * 3, 2, 3), core)


## MAWFIX: his own open mouth (sky_maw.gd), pinned where the beams meet: it breathes, the stolen light burns in it,
## and on a surge the jaws strain shut against Wick's beam and flare coral.
func _draw_maw(ci: CanvasItem, k: LxSkyKeeper, fred: bool) -> void:
	var surge := clampf(surge_tell / SURGE_TELL, 0.0, 1.0)
	var tint := Color.WHITE.lerp(LxPalette.color("coral"), surge * (0.35 if fred else 0.6))
	var mouth: Vector2 = maw + Vector2(0.0, roundf(sin(t * 3.2) - 2.0 * surge))
	var anim: String = "maw_hold"
	var fi: int = int(t / 0.14) % 4
	if surge > 0.0:
		anim = "maw_strain"
		fi = mini(3, int(surge * 4.0))
	Maw.draw_mouth_frame(ci, k, mouth, Maw.BIG, anim, fi, tint)
	Maw.draw_throat(ci, mouth, Maw.BIG, 1.0 - 0.4 * surge, t, clampf(p - 0.6, 0.0, 0.4) * 2.5)
