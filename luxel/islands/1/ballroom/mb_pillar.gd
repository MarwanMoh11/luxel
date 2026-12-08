class_name LxMbPillar
extends LxInteractable
## A ballroom pillar (1:manor_r11): a marble column with an iron pulley on its capital, where one of the Chandelier's
## guy chains is made fast, and a wall-sconce bracket whose candles light that corner of the dance floor.
## - The Chandelier (luxel/bosses/chandelier/brain.gd) reads chain_anchor(), snuffs the sconce (snuff) after drawing
##   its flame across the room (draw_toward), and calls chain_snapped() when its chain parts.
## - The Dawn bell's song relights it (on_ring). Nothing else does: bolts and the lantern can't reach the bracket.
## - `verdict_cut`: the chain the Velvet Vault worked loose (`chandelier_chain_cut`): it still hangs here, connected,
##   its links cracked (the Chandelier draws that; Marwan, 2026-12-05: "all ropes connected starting off"). A chain end
##   hangs from a pulley only once its chain parts in the fight; every broken end swings (one just snapped swings wide
##   and settles).
## - The Chandelier sets chain_cut to match its chains whenever it builds them (set_chain_cut), so a retry that keeps
##   the chains snapped before Wick's death keeps their broken ends too.
## - Once `manor_cleared` is set: lit for good, a wider pool, every chain end hangs broken, and the ballroom's dark
##   zone lifts (the light comes back).
## - D4J: the Dusk bell brakes the pillar pulleys (the Chandelier calls set_braked): a frost-blue clamp shoe closes on
##   the pulley (prop `pulley_clamp` from the ballroom sheet once the art lands; a code-drawn shoe until then). The Dusk
##   song's night is the Chandelier's to bring (it snuffs the sconces), so a pillar ignores Dusk itself.
## Not saved: the fight starts fresh on every load (dark until The Ball has played once in this save).

const SHEET: String = "res://luxel/art/props/manor_ballroom.json"
const Ball := preload("res://luxel/bosses/chandelier/chandelier_ball.gd")
const CAPITAL_Y: float = -40.0
const SCONCE := Vector2(0.0, -21.0)

var lit: bool = true
var chain_cut: bool = false
var _end_swing: float = 0.0 # extra swing (rad) of a freshly parted end, dying away
var _sheet: LxSpriteSheet = null
var _ignite_t: float = 0.0
var _smoke_t: float = 0.0
var _pull_to: Vector2 = Vector2.ZERO
var _pull_t: float = 0.0
var _pull_dur: float = 1.0
var _cleared: bool = false
var _zone_lifted: bool = false
var _wave_hold: float = 0.0 # seconds the victory relight waits for the relight wave (her death)
var _out_in: float = 0.0 # a snuffed flame still drawn until the Dusk wave reaches it (snuff)
var braked: bool = false
var _brake_k: float = 0.0 # 0 open .. 1 clamped (the shoe closes over 0.25 s)
var _brake_delay: float = 0.0


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	_sheet = LxSpriteSheet.load_sheet(SHEET)
	radius = 10.0
	lit = true
	chain_cut = false
	_cleared = _flag("manor_cleared")
	if _cleared:
		chain_cut = true
	elif Ball.pending():
		lit = false # CUT BALL: before her first entrance the ballroom is dark; The Ball lights the sconces one by one
	z_index = 0


func _flag(f: String) -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get(f, false))


func chain_anchor() -> Vector2:
	return pos + Vector2(0.0, CAPITAL_Y)


## `out_in`: the sconce is out now (the room's rules), but its flame and light last until the Dusk bell's own wave
## reaches it (Marwan, 2026-12-05: "the dark rides the wave"; the Chandelier passes the delay). Drawing only.
func snuff(out_in: float = 0.0) -> void:
	if _cleared or not lit: return
	lit = false
	_out_in = maxf(0.0, out_in)
	_smoke_t = 1.2 + _out_in
	_pull_t = 0.0
	queue_redraw()


## The flame as drawn: lit, or snuffed but its going-out still on its way (snuff's `out_in`).
func flame_shown() -> bool:
	return lit or _out_in > 0.0


## Her death (D4J): the room's relight wave (mb_relight.gd) lights this sconce when its front arrives; until then the
## victory relight below waits (a safety time-out lets it go anyway).
func hold_for_wave(secs: float = 4.0) -> void:
	_wave_hold = secs


func relight(victory: bool = false, sfx_id: String = "brazier_lit") -> void:
	if victory:
		_cleared = true
		chain_cut = true
	if lit and not victory: return
	if not victory and Ball.pending(): return # CUT BALL: dark until The Ball lights it (her reset relights every sconce)
	lit = true
	_ignite_t = 0.45
	_emit_sfx(sfx_id)
	queue_redraw()


func draw_toward(p: Vector2, dur: float) -> void:
	_pull_to = p
	_pull_dur = maxf(0.2, dur)
	_pull_t = _pull_dur


## `delay`: the shoes close once the Dusk song reaches this pulley (drawing only; the brake itself is the ordeal's).
func set_braked(on: bool, delay: float = 0.0) -> void:
	braked = on and not _cleared
	_brake_delay = delay if braked else 0.0
	queue_redraw()


## The Chandelier's chains as built (a fresh fight, a retry): the hanging end shows only where its chain is cut.
func set_chain_cut(on: bool) -> void:
	chain_cut = on or _cleared
	queue_redraw()


func chain_snapped() -> void:
	chain_cut = true
	_end_swing = 0.55
	if is_instance_valid(Lx.player) and Lx.player.has_method("spawn_sparks"):
		Lx.player.call("spawn_sparks", chain_anchor(), Vector2.DOWN, 6, PAL["gold"] as Color, 20.0, 60.0, 0.3)
	queue_redraw()


func on_ring(tone: String, _dir: Vector2) -> void:
	if tone == "dawn" and not lit:
		relight(false, "lamp_lit") # D4J feedback: as a lamp, so the world's lamp chime climbs the scale sconce by sconce


func save_state() -> Dictionary: return {}
func load_state(_d: Dictionary) -> void: pass
func is_solid() -> bool: return true
func blocks_sight() -> bool: return true
func get_solid_rect() -> Rect2: return Rect2(pos + Vector2(-7.0, -5.0), Vector2(14.0, 9.0))


func get_light_pool() -> Vector4:
	if not flame_shown(): return Vector4.ZERO
	var surge: float = clampf(_ignite_t / 0.45, 0.0, 1.0)
	return Vector4(pos.x, pos.y + SCONCE.y, (190.0 if _cleared else 150.0) + surge * 30.0, 1.12 + surge * 0.3)


func tick(dt: float) -> void:
	super.tick(dt)
	_ignite_t = maxf(0.0, _ignite_t - dt)
	_smoke_t = maxf(0.0, _smoke_t - dt)
	_pull_t = maxf(0.0, _pull_t - dt)
	_brake_delay = maxf(0.0, _brake_delay - dt)
	_brake_k = move_toward(_brake_k, 1.0 if (braked and _brake_delay <= 0.0) else 0.0, dt / (0.08 if braked else 0.25)) # D4J feedback: they bite
	_wave_hold = maxf(0.0, _wave_hold - dt)
	_out_in = 0.0 if lit else maxf(0.0, _out_in - dt)
	_end_swing = maxf(0.0, _end_swing - dt * 0.18)
	if not _cleared and _flag("manor_cleared") and _wave_hold <= 0.0:
		_cleared = true
		chain_cut = true
		if not lit: relight(true)
	if _cleared and not _zone_lifted:
		_zone_lifted = true
		_lift_zone_dark()
	queue_redraw()


## The ballroom's own zone stops being dark once the Manor is cleared (the veil fades out over about a second).
func _lift_zone_dark() -> void:
	if region == null or not region.has_method("get_zones"): return
	for z: Dictionary in (region.call("get_zones") as Array):
		if str(z.get("id", "")) == str(props.get("zone", "mn_ballroom")):
			z["dark"] = false


func _draw() -> void:
	var c_void: Color = PAL["void"] as Color
	draw_rect(Rect2(Vector2(-8.0, -1.0), Vector2(16.0, 4.0)), Color(c_void, 0.35))
	if _sheet == null or not _sheet.draw_prop(self, Vector2.ZERO, "ballroom_pillar", 0.0):
		draw_rect(Rect2(Vector2(-6.0, -40.0), Vector2(12.0, 40.0)), PAL["mauve"] as Color)
	var fred: bool = LxHudFx.flash_reduced()
	var sc: Vector2 = SCONCE
	if flame_shown():
		var fl: int = 0 if fred else int(_clock * 9.0 + float(id.hash() % 5)) % 3
		var h: float = 4.0 + float(fl == 1) + (3.0 if _ignite_t > 0.0 else 0.0)
		for ox: float in [-3.0, 3.0]:
			var base: Vector2 = sc + Vector2(ox, -2.0)
			draw_rect(Rect2(base + Vector2(-1.0, -h), Vector2(2.0, h)), PAL["apricot"] as Color)
			draw_rect(Rect2(base + Vector2(0.0, -h + 1.0), Vector2(1.0, h - 2.0)), PAL["gold"] as Color)
			draw_rect(Rect2(base + Vector2(0.0, -h - 1.0), Vector2.ONE), PAL["cream"] as Color)
		if _pull_t > 0.0:
			# the flames lean and stream towards the Chandelier: the snuff's tell
			var k: float = 1.0 - _pull_t / _pull_dur
			var to: Vector2 = (_pull_to + Vector2(0.0, -40.0)) - (pos + sc)
			var n: int = 6
			for i: int in range(n):
				var u: float = fmod(k * 1.6 + float(i) / float(n), 1.0) * k
				var p: Vector2 = (sc + to * u + Vector2(0.0, -4.0)).round()
				draw_rect(Rect2(p - Vector2.ONE, Vector2(2.0, 2.0)), (PAL["gold"] if i % 2 == 0 else PAL["apricot"]) as Color)
	else:
		for ox: float in [-3.0, 3.0]:
			draw_rect(Rect2(sc + Vector2(ox, -3.0), Vector2(1.0, 1.0)), PAL["dusk"] as Color)
		if _smoke_t > 0.0 and not fred:
			var k2: float = 1.0 - _smoke_t / 1.2
			for i: int in range(3):
				var p2: Vector2 = (sc + Vector2(sin(k2 * 6.0 + float(i)) * 2.0, -5.0 - k2 * 14.0 - float(i) * 3.0)).round()
				draw_rect(Rect2(p2, Vector2.ONE), PAL["mauve"] as Color)
	if _brake_k > 0.0 and not chain_cut:
		_draw_clamp()
	if chain_cut:
		_draw_broken_end(fred)


## The broken end hangs from the pulley and swings (a pendulum about it, toward the dance floor's side), ending in the
## parted link's coral seam (the crack the fight made).
func _draw_broken_end(fred: bool) -> void:
	var top: Vector2 = Vector2(0.0, CAPITAL_Y + 2.0)
	var side: float = 1.0 if pos.x < 272.0 else -1.0 # toward the dance floor, where the chain ran
	var ph: float = _clock * 2.4 + float(id.hash() % 7)
	var amp: float = 0.0 if fred else 0.10 + _end_swing
	var ang: float = side * 0.22 + amp * sin(ph)
	var dir: Vector2 = Vector2(sin(ang), cos(ang))
	var n: int = 8
	for i: int in range(n):
		var p3: Vector2 = (top + dir * float(i) * 3.0).round()
		draw_rect(Rect2(p3 - Vector2(2.0, 1.0), Vector2(4.0, 4.0)), PAL["void"] as Color)
		draw_rect(Rect2(p3 - Vector2(1.0, 0.0), Vector2(2.0, 2.0)), (PAL["stone"] if i % 2 == 0 else PAL["night"]) as Color)
	var end: Vector2 = (top + dir * float(n) * 3.0).round()
	# the parted link: an open hook, the seam still warm
	draw_rect(Rect2(end + Vector2(-1.0, 0.0), Vector2(1.0, 3.0)), PAL["coral"] as Color)
	draw_rect(Rect2(end + Vector2(1.0, 0.0), Vector2(1.0, 2.0)), PAL["coral"] as Color)
	draw_rect(Rect2(end + Vector2(-1.0, 3.0), Vector2(2.0, 1.0)), PAL["apricot"] as Color)


## The Dusk brake on the pulley: two iron shoes closing on it, frost-blue once they hold.
func _draw_clamp() -> void:
	var cap: Vector2 = Vector2(0.0, CAPITAL_Y)
	var fr: int = 2 if _brake_k >= 1.0 else (1 if _brake_k > 0.3 else 0)
	if _sheet != null and _sheet.props.has("pulley_clamp") and _sheet.draw_prop(self, cap, "pulley_clamp", 0.0, Color.WHITE, fr):
		return
	var gap: float = roundf(lerpf(5.0, 2.0, _brake_k))
	var col: Color = (PAL["sky"] if _brake_k >= 1.0 else PAL["deep"]) as Color
	for sd: float in [-1.0, 1.0]:
		var x: float = sd * gap - (2.0 if sd < 0.0 else 0.0)
		draw_rect(Rect2(cap + Vector2(x, -3.0), Vector2(3.0, 6.0)), PAL["void"] as Color)
		draw_rect(Rect2(cap + Vector2(x, -2.0), Vector2(2.0, 4.0)), col)
	if _brake_k >= 1.0:
		draw_rect(Rect2(cap + Vector2(-1.0, -4.0), Vector2(3.0, 1.0)), PAL["ice"] as Color)
