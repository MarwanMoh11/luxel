extends LxInteractable
## The Arcade booth on Bell Isle's overworld (1:overworld, beside the river road east of the Sundial Plaza): a
## night-fair lantern booth with a striped canopy, a lamp-ringed ARCADE marquee and a little lantern wheel (sheet
## luxel/art/props/arcade_booth, drawn by tools/epic/themes/props/sets_arcade_booth.py). Its own warm pool lights the
## lawn; sparkles twinkle round the marquee and the wheel; a soft chime plays when Wick comes near and the lamps chase
## faster. E: PLAY THE ARCADE plays the way in (booth_scene.gd: Wick steps to the counter, the camera eases onto the
## booth, its little screen powers on, the arcade host dives into that screen) and opens LUXEL ARCADE over the island
## (LxArcade.launch("booth")); leaving powers the picture off and pulls back out of the screen to Wick here, and any
## shards the night earned for the main game (LxArcadePayout.take()) burst out of the booth with a jackpot flourish.

const SHEET_PATH := "res://luxel/art/props/arcade_booth.json"
const PROP_KEY := "arcade_booth"
const GLOW_KEY := "arcade_booth_glow" ## its lamps, letters and lanterns alone, drawn again above the night
const GLOW_LAYER := 6 ## the world-following layer above the night (as the shards use)
const PAYOUT_PATH := "res://luxel/arcade/meta/arcade_payout.gd"
const SCENE := preload("res://luxel/arcade/booth_scene.gd")
## The booth's little arcade screen inside its opening (local px, 16:9 at 1x): it powers on before the dive and the
## host's picture grows out of it (and shrinks back into it on the way out).
const SCREEN := Rect2(-12.0, -37.0, 24.0, 14.0)
const NEAR_R := 84.0 ## px: Wick this close wakes the chime and the faster chase
const CHIME_GAP := 7.0 ## s between two near-chimes
const JACKPOT_TIME := 2.6 ## s of the payout flourish
const SOLID := Rect2(-20.0, -9.0, 66.0, 9.0) ## the counter and the wheel's trestle feet, local to `pos`
const ART := Rect2(-23.0, -70.0, 74.0, 72.0) ## the frame, local to `pos` (anchor = the counter's front middle)
const MARQUEE := Vector2(0.0, -58.0) ## the board's middle
const WHEEL := Vector2(35.0, -32.0) ## the wheel's hub
## Sparkle spots round the marquee and the wheel (local px); each twinkles on its own beat.
const GLINTS: Array[Vector2] = [Vector2(-20, -66), Vector2(18, -68), Vector2(-24, -52), Vector2(22, -50),
	Vector2(35, -47), Vector2(48, -34), Vector2(22, -30), Vector2(35, -18), Vector2(0, -74), Vector2(-26, -36)]

var _sheet: LxSpriteSheet = null
var _anim := 0.0 # the sheet's clock: runs faster while Wick is near
var _near := 0.0 # 0..1, eased
var _chime_t := 0.0
var _was_near := false
var _launched := false # E pressed: the arcade is opening or open
var _back := false # the arcade this booth opened has closed: pay out on the next tick (the island is awake again)
var _jackpot := -1.0 # s into the payout flourish (-1 = none)
var _jackpot_n := 0
var _motes: Array[Dictionary] = [] # luxels rising off the marquee: {p, v, life, c}
var _glow_layer: CanvasLayer = null
var _glow: Node2D = null
var _scene: RefCounted = null # booth_scene.gd: the way in and out
var _watching := false


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "arcade_booth"
	radius = 22.0
	_sheet = LxSpriteSheet.load_sheet(SHEET_PATH)
	z_index = 0
	_glow_layer = CanvasLayer.new()
	_glow_layer.name = "ArcadeBoothGlow"
	_glow_layer.layer = GLOW_LAYER
	_glow_layer.follow_viewport_enabled = true
	_glow = Node2D.new()
	_glow.draw.connect(_draw_glow)
	_glow_layer.add_child(_glow)
	add_child(_glow_layer)
	_scene = SCENE.new(self)


## The lit pixels over the night, so the booth glows the way the beacons' fires do; the motes and the payout's count
## ride here too.
func _draw_glow() -> void:
	if _sheet != null:
		_sheet.draw_prop(_glow, Vector2.ZERO, GLOW_KEY, _anim)
	var c := PAL
	# twinkles: a 1 px cross that grows for a beat, on its own clock per spot
	for i in GLINTS.size():
		var ph := fposmod(_clock * (0.7 + 0.13 * i) + i * 0.37, 1.0)
		if ph > 0.22:
			continue
		var g: Vector2 = GLINTS[i]
		var arm := 2 if ph < 0.11 and _near > 0.3 else 1
		var col: Color = c["cream"] if ph < 0.08 else c["gold"]
		_glow.draw_rect(Rect2(g, Vector2.ONE), col)
		for k in range(1, arm + 1):
			_glow.draw_rect(Rect2(g + Vector2(k, 0), Vector2.ONE), c["gold"])
			_glow.draw_rect(Rect2(g + Vector2(-k, 0), Vector2.ONE), c["gold"])
			_glow.draw_rect(Rect2(g + Vector2(0, k), Vector2.ONE), c["apricot"])
			_glow.draw_rect(Rect2(g + Vector2(0, -k), Vector2.ONE), c["apricot"])

	if _scene != null and float(_scene.get("screen")) > 0.0:
		_draw_screen(_glow, c, float(_scene.get("screen")))
	for m: Dictionary in _motes:
		var p := (m["p"] as Vector2).round()
		_glow.draw_rect(Rect2(p, Vector2.ONE * (2.0 if float(m["life"]) > 0.5 else 1.0)), c[str(m["c"])])
	if _jackpot >= 0.0:
		_draw_jackpot(_glow, c, LxHudFx.flash_reduced())


func is_solid() -> bool:
	return true


func get_solid_rect() -> Rect2:
	return Rect2(pos + SOLID.position, SOLID.size)


func blocks_sight() -> bool:
	return false


func get_draw_rect() -> Rect2:
	return ART


func get_light_pool() -> Vector4:
	if not active:
		return Vector4.ZERO
	var boost := 0.0
	if _jackpot >= 0.0:
		boost = clampf(1.0 - _jackpot / JACKPOT_TIME, 0.0, 1.0)
	return Vector4(pos.x + 8.0, pos.y - 22.0, 78.0 + 24.0 * boost + 8.0 * _near, 0.95 + 0.25 * boost)


func get_interact_prompt() -> String:
	if not active or _launched or _jackpot >= 0.0 or LxArcade.running() or not LxArcade.available():
		return ""
	if _scene != null and bool(_scene.call("busy")):
		return ""
	return "ARCADE_PROMPT_PLAY"


func interact(_actor: Node = null) -> bool:
	if not active or _launched or LxArcade.running() or not LxArcade.available():
		return false
	_launched = true
	_back = false
	_watching = false
	_emit_sfx("shrine_claimed")
	_scene.call("start_in")
	return true


func _watch_host() -> void:
	var h := LxArcade.host
	if h == null or not is_instance_valid(h):
		_launched = false # it never opened (a build without the arcade): forget the press
		_watching = false
		_scene.call("abort")
		return
	if not h.tree_exited.is_connected(_on_host_gone):
		h.tree_exited.connect(_on_host_gone, CONNECT_ONE_SHOT)


func _on_host_gone() -> void:
	_back = true


func save_state() -> Dictionary:
	return {"active": active}


func tick(dt: float) -> void:
	super.tick(dt)
	var w := Lx.player as Node2D if Lx.player is Node2D and is_instance_valid(Lx.player) else null
	var d := INF if w == null else w.global_position.distance_to(pos + Vector2(8.0, -8.0))
	var near := d <= NEAR_R
	_near = move_toward(_near, 1.0 if near else 0.0, dt * 2.5)
	_anim += dt * (1.0 + 0.8 * _near + (1.2 if _jackpot >= 0.0 else 0.0))
	_chime_t = maxf(0.0, _chime_t - dt)
	if near and not _was_near and _chime_t <= 0.0 and not _launched:
		_emit_sfx("prop_chime")
		_chime_t = CHIME_GAP
		_spray(4, 26.0)
	_was_near = near
	_tick_scene(dt)
	_tick_launch(dt)
	if _jackpot >= 0.0:
		_jackpot += dt
		if int((_jackpot - dt) * 8.0) != int(_jackpot * 8.0) and _jackpot < JACKPOT_TIME * 0.7:
			_spray(3, 46.0)
		if _jackpot >= JACKPOT_TIME:
			_jackpot = -1.0
	elif randf() < dt * (0.9 + 1.6 * _near):
		_spray(1, 14.0)
	for m: Dictionary in _motes:
		m["life"] = float(m["life"]) - dt
		m["v"] = (m["v"] as Vector2) + Vector2(0.0, 26.0) * dt
		m["p"] = (m["p"] as Vector2) + (m["v"] as Vector2) * dt
	_motes = _motes.filter(func(m: Dictionary) -> bool: return float(m["life"]) > 0.0)
	queue_redraw()
	if _glow != null:
		_glow.global_position = global_position
		_glow.visible = visible and active
		_glow.queue_redraw()


## The way in and back (booth_scene.gd); the lamps race while it plays.
func _tick_scene(dt: float) -> void:
	if _scene == null:
		return
	var was := float(_scene.get("screen"))
	_scene.call("tick", dt)
	var phase := str(_scene.get("phase"))
	if phase == "in" and was <= 0.0 and float(_scene.get("screen")) > 0.0:
		_emit_sfx("prop_chime")
		_spray(6, 34.0)
	if phase != "":
		_anim += dt * 1.6
	if phase == "away" and not _watching:
		_watching = true
		_watch_host.call_deferred() # queued after the launch's own deferred open, so the host exists by then
	if _launched and _watching and not _back and phase == "" and not LxArcade.running():
		_launched = false # the way back has ended: PLAY again
		_watching = false


## Once the arcade the booth opened has closed, Wick is back here: the way back plays and pays out on its way.
func _tick_launch(_dt: float) -> void:
	if not _back:
		return
	_back = false
	_scene.call("start_back")


## The way back's payout beat (booth_scene.gd): the night's shards burst out of the booth.
func pay_out() -> void:
	_on_return()


func _on_return() -> void:
	var n := take_payout()
	if n <= 0:
		_spray(5, 30.0)
		return
	_jackpot = 0.0
	_jackpot_n = n
	LxShardDrops.burst_at(pos + Vector2(0.0, -14.0), n, LxShardValue.Tier.JACKPOT if n >= 30 else LxShardValue.Tier.RICH)
	_emit_sfx("shrine_claimed")
	_emit_sfx("prop_chime")
	_spray(10, 60.0)
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.25 * (0.5 if LxHudFx.flash_reduced() else 1.0))


## The shards the last arcade night earned for the main game (ARCMETA's LxArcadePayout.take(), cleared as it is
## read); 0 when that code isn't in this build.
static func take_payout() -> int:
	if not ResourceLoader.exists(PAYOUT_PATH):
		return 0
	var s := load(PAYOUT_PATH) as GDScript
	if s == null or not s.can_instantiate():
		return 0
	var has_take := false
	for m: Dictionary in s.get_script_method_list():
		has_take = has_take or str(m.get("name", "")) == "take"
	if not has_take:
		return 0
	return maxi(0, int(Callable(s, "take").call()))


func _spray(count: int, speed: float) -> void:
	var cols := ["gold", "cream", "apricot", "rose", "lime"]
	for i in count:
		var from := MARQUEE + Vector2(randf_range(-16.0, 16.0), randf_range(-6.0, 4.0))
		if randf() < 0.35:
			from = WHEEL + Vector2.from_angle(randf() * TAU) * 11.0
		var a := -PI * 0.5 + randf_range(-0.8, 0.8)
		_motes.append({"p": from, "v": Vector2.from_angle(a) * randf_range(speed * 0.5, speed),
			"life": randf_range(0.6, 1.3), "c": cols[randi() % cols.size()]})
	if _motes.size() > 60:
		_motes = _motes.slice(_motes.size() - 60)


## The booth's little screen (above the night, inside its opening): a dot, a line, then the picture opens; on the
## way back it dims out.
func _draw_screen(ci: CanvasItem, c: Dictionary, k: float) -> void:
	var r := SCREEN
	var mid := r.get_center().round()
	ci.draw_rect(r.grow(1.0), c["dusk"]) # its bezel
	ci.draw_rect(r, c["void"])
	if k < 0.2: # a dot that grows
		var d := 2.0 + roundf(k / 0.2 * 2.0)
		ci.draw_rect(Rect2(mid - Vector2(d, d) * 0.5, Vector2(d, d)), c["cream"])
		return
	if k < 0.45: # the line across
		var w := maxf(2.0, roundf(r.size.x * (k - 0.2) / 0.25))
		ci.draw_rect(Rect2(Vector2(mid.x - roundf(w * 0.5), mid.y - 1.0), Vector2(w, 2.0)), c["cream"])
		return
	var h := maxf(2.0, roundf(r.size.y * minf(1.0, (k - 0.45) / 0.4)))
	var band := Rect2(Vector2(r.position.x, mid.y - roundf(h * 0.5)), Vector2(r.size.x, h))
	ci.draw_rect(band, c["night"])
	# the picture: the arcade's night, a ring of foes round a light (2 px dots, the game's grid)
	if k > 0.6:
		for i in 8:
			var a := TAU * float(i) / 8.0 + _clock * 0.8
			var p := (mid + Vector2(cos(a) * 8.0, sin(a) * 4.0)).round()
			if band.has_point(p):
				ci.draw_rect(Rect2(p, Vector2(2, 2)), c["coral"] if i % 2 == 0 else c["rose"])
		ci.draw_rect(Rect2(mid - Vector2(1, 1), Vector2(2, 2)), c["gold"])
	ci.draw_rect(Rect2(band.position, Vector2(band.size.x, 1.0)), c["cream"]) # the opening's bright edges
	ci.draw_rect(Rect2(Vector2(band.position.x, band.end.y - 1.0), Vector2(band.size.x, 1.0)), c["cream"])


func _draw() -> void:
	var c := PAL
	if _sheet == null or not _sheet.draw_prop(self, Vector2.ZERO, PROP_KEY, _anim):
		draw_rect(Rect2(-20, -40, 40, 40), c["plum"])

func _draw_jackpot(ci: CanvasItem, c: Dictionary, reduced: bool) -> void:
	var u := _jackpot / JACKPOT_TIME
	# the marquee blazes: a ring of light out from the board; the count rises over the canopy (clear of the HUD's top
	# band when Wick stands at the counter)
	if u < 0.5 and not reduced:
		var r := 6.0 + u * 2.0 * 46.0
		ci.draw_arc(MARQUEE, r, 0.0, TAU, 40, c["gold"] if u < 0.25 else c["apricot"], 1.0)
	if int(_jackpot * 10.0) % 2 == 0 or reduced:
		ci.draw_rect(Rect2(MARQUEE + Vector2(-17, -6), Vector2(34, 1)), c["cream"])
		ci.draw_rect(Rect2(MARQUEE + Vector2(-17, 5), Vector2(34, 1)), c["cream"])
	var f := clampf(minf(_jackpot * 3.0, (JACKPOT_TIME - _jackpot) * 2.0), 0.0, 1.0)
	if f > 0.0:
		var word := "+%d" % _jackpot_n
		var at := (MARQUEE + Vector2(0.0, 16.0 - 6.0 * u)).round()
		var w := float(word.length() * 4 + 3)
		ci.draw_rect(Rect2(at + Vector2(-w * 0.5, -1.0), Vector2(w, 7.0)), Color(c["night"] as Color, 0.85 * f))
		LxPixelFont.draw_faded(ci, word, at, f, "gold", 1, HORIZONTAL_ALIGNMENT_CENTER)
