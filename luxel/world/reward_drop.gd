class_name LxRewardDrop
extends Node2D
## A boss drop or key item that is SHOWN, not just granted (Marwan, 2026-12-03: "when a boss dies you need to make it
## very obvious they dropped an item"). Notes: docs/fullgame/compete/work/D3_DROPS.md.
## The item pops out of `from` (a flash and sparks), flies in an arc to `land`, bounces twice and rests there: a slow
## bob, a pulsing glow pool (the darkness layer's burst light, so it shows in dark rooms), a ground ring, rising
## sparkles, a glint and a column of light over it; a pip at the screen edge while it is off screen. Wick takes it by
## walking onto it: it rises over his head with rays (the owner's name card and sound play), and for a key a spark
## flies up to the HUD's key count. Everything is drawn on a layer above the dark (layer 6, as the gaze overlays), so
## it is never lost under the night, a corpse or a prop.
## The owner grants the reward in `on_take` (or before, if its own flow already gave it) and drives `tick` from its own
## tick; `self_tick` drops (owned by a flow, not a room toy) tick themselves and free themselves on a region change.
## Seated drops (opts `seat`, the Valet's Hood, D4B_E2): after the pop the item RISES out of the body while light gathers
## into it (a climbing D harmonic minor arpeggio), HANGS turning, flies a long arc onto its pedestal and SEATS with a
## clasp, a light pillar and a chord; it rests there and Wick takes it at the pedestal's foot (`land`).
## Homing drops (opts `home`, the pantry's Key 1, D4M): after the pop the item hovers a beat over where it came out, then
## arcs to Wick wherever he is (re-aimed every frame) and is taken on arrival: it can't be missed or left behind.

enum Look { KEY, HOOD, CLAPPER, EMBER, HALF_LANTERN }
enum St { POP, FLY, BOUNCE, REST, HOLD, DONE, RISE, HANG, SEAT, WAIT }

const PAL: Dictionary = LxPalette.PAL
const POP_SECS: float = 0.3
const FLY_SECS: float = 0.8
const BOUNCE_SECS: float = 0.55
const HOLD_SECS: float = 2.0
const TOUCH_R: float = 13.0
const LIGHT_EVERY: float = 0.32
const RISE_SECS: float = 0.6
const HANG_SECS: float = 0.6
const SEAT_FLY_SECS: float = 1.05
const SEAT_SECS: float = 0.6
const SEAT_TOUCH_R: float = 20.0
const HOME_HOVER: float = 0.35 # a homing drop shows itself over its source this long before it flies
const HOME_AT: Vector2 = Vector2(0.0, -14.0) # where on Wick a homing drop arrives (his chest)
const BALLROOM_SHEET: String = "res://luxel/art/props/manor_ballroom.json"

var look: int = Look.KEY
var from: Vector2 = Vector2.ZERO
var land: Vector2 = Vector2.ZERO
var state: int = St.POP
var t: float = 0.0
var item_pos: Vector2 = Vector2.ZERO
var on_take: Callable = Callable()
var self_tick: bool = false
var hud_spark: bool = false
var takes: int = 0
var seat: Vector2 = Vector2.INF # finite = a seated drop: rests on its pedestal here, taken at `land`
var home: bool = false # a homing drop: flies to Wick and is taken on arrival
var _fly_s: float = FLY_SECS
var _turn: float = 1.0
var _pillar: float = 0.0
var _note_i: int = 0
var _note_t: float = 0.0
var _voices: Array[AudioStreamPlayer] = []
var _clock: float = 0.0
var _light_t: float = 0.0
var _region_id: String = ""
var _trail: PackedVector2Array = PackedVector2Array()
var _layer: CanvasLayer = null
var _ov: Node2D = null
var _sheet: LxSpriteSheet = null
var _sil: Color = Color(0, 0, 0, 0)
static var _live: Array[LxRewardDrop] = []


## Spawns a drop under `host` (a room toy, or the region for a flow's drop). opts: on_take (Callable, called once when
## Wick walks onto it), landed (true = already resting: a reload), hud_spark (a key: a spark to the HUD key count),
## self_tick (tick from _process and free on a region change).
static func spawn(host: Node, item_look: int, from_pos: Vector2, land_pos: Vector2, opts: Dictionary = {}) -> LxRewardDrop:
	if host == null or not is_instance_valid(host):
		return null
	var d := LxRewardDrop.new()
	d.look = item_look
	d.from = from_pos
	d.land = land_pos
	d.item_pos = from_pos
	d.on_take = opts.get("on_take", Callable()) as Callable
	d.hud_spark = bool(opts.get("hud_spark", false))
	d.self_tick = bool(opts.get("self_tick", false))
	d.seat = opts.get("seat", Vector2.INF) as Vector2
	d.home = bool(opts.get("home", false))
	if bool(opts.get("landed", false)):
		d.state = St.REST
		d.item_pos = d.seat if d.seated() else land_pos
	elif LxBossDeathBeat.running():
		d.state = St.WAIT # D11 DEATHWAIT: a boss's fall plays first; unseen until its beat ends, then the pop as before
	host.add_child(d)
	return d


## A spot on open floor about 44 px from `from`, as near the direction of `toward` as the room allows: clear of walls,
## pits, water, solid props and the `avoid` points (a corpse, another drop), so the item never lands hidden.
## `prefer` > 0 tries that distance first (a boss drop lands between the boss and Wick, in his view).
static func pick_land(region: Node, from_pos: Vector2, toward: Vector2, avoid: Array[Vector2] = [], prefer: float = 0.0) -> Vector2:
	var base_a: float = (toward - from_pos).angle() if toward.distance_to(from_pos) > 1.0 else PI * 0.5
	var dists: Array[float] = [44.0, 36.0, 54.0, 64.0, 28.0, 76.0]
	if prefer > 0.0:
		dists = [prefer, prefer - 12.0, prefer + 12.0, prefer - 24.0, 44.0, 36.0, 54.0, 64.0, 28.0]
	for dist: float in dists:
		for k: int in range(16):
			var stp: int = ((k + 1) >> 1) * (1 if k % 2 == 1 else -1)
			var p: Vector2 = (from_pos + Vector2.from_angle(base_a + float(stp) * TAU / 16.0) * dist).round()
			if spot_clear(region, p, avoid):
				return p
	return from_pos


static func spot_clear(region: Node, p: Vector2, avoid: Array[Vector2] = []) -> bool:
	if region == null or not is_instance_valid(region) or not region.has_method("tile_at"):
		return true
	for o: Vector2 in [Vector2.ZERO, Vector2(-11, 0), Vector2(11, 0), Vector2(0, -12), Vector2(0, 9), Vector2(-8, -8), Vector2(8, -8), Vector2(-8, 7), Vector2(8, 7)]:
		var q: Vector2 = p + o
		if LxMapFormat.is_solid_tile(str(region.call("tile_at", q))) or (region.has_method("is_lethal_void_at") and bool(region.call("is_lethal_void_at", q))):
			return false
	for a: Vector2 in avoid:
		if a.distance_to(p) < 26.0:
			return false
	if region.has_method("get_interactables"):
		for it: Variant in (region.call("get_interactables") as Array):
			if it is LxInteractable and is_instance_valid(it):
				var li: LxInteractable = it as LxInteractable
				if li.active and li.is_solid() and li.get_solid_rect().grow(8.0).has_point(p):
					return false
	return true


## Where the first drop not yet taken lands (Pip's `code:reward_drop` hint, the solution bot's `reward_drop`), or INF.
static func spot() -> Vector2:
	for d: LxRewardDrop in _live:
		if is_instance_valid(d) and d.state != St.HOLD and d.state != St.DONE and d.takes == 0 and d.look != Look.HALF_LANTERN:
			return d.land
	return Vector2.INF


func _exit_tree() -> void:
	_live.erase(self)


## A half lantern still out on the floor (D10 HUDFLOW: its named card waits until Wick takes it).
static func half_lantern_waiting() -> bool:
	for d: LxRewardDrop in _live:
		if is_instance_valid(d) and d.look == Look.HALF_LANTERN and d.takes == 0 and d.state != St.HOLD and d.state != St.DONE:
			return true
	return false


## (half lanterns, max hearts): an owner snapshots this before its boss falls; a change after it means the fall also
## paid a half lantern or a heart (LxBossHud), which is then shown as a drop too.
static func heart_sig() -> Vector2i:
	if Lx.state == null:
		return Vector2i.ZERO
	return Vector2i(int(Lx.state.get("half_lanterns")), int(Lx.state.get("max_hearts")))


## The distance a boss drop should fly toward Wick: about 56 px short of him (clear of his sprite), 44-110 px out.
static func toward_wick(from_pos: Vector2) -> Vector2:
	if Lx.player != null and is_instance_valid(Lx.player) and Lx.player is Node2D:
		return (Lx.player as Node2D).global_position
	return from_pos + Vector2(0.0, 60.0)


static func prefer_for(from_pos: Vector2, wick_at: Vector2) -> float:
	return clampf(from_pos.distance_to(wick_at) - 56.0, 44.0, 110.0)


## Where a boss drop lands: in Wick's view and never on him. Far from him (100 px+), ~56 px short of him on the line
## from the boss; close, out to the boss's side (the sweep picks the open side).
static func boss_land(region: Node, from_pos: Vector2, avoid: Array[Vector2] = []) -> Vector2:
	var wp: Vector2 = toward_wick(from_pos)
	var av: Array[Vector2] = avoid.duplicate()
	av.append(wp)
	av.append(wp + Vector2(0.0, -10.0))
	if from_pos.distance_to(wp) >= 100.0:
		return pick_land(region, from_pos, wp, av, prefer_for(from_pos, wp))
	var side: Vector2 = (wp - from_pos).orthogonal() if from_pos.distance_to(wp) > 1.0 else Vector2.RIGHT
	return pick_land(region, from_pos, from_pos + side, av, 46.0)


func _ready() -> void:
	top_level = true
	global_position = Vector2.ZERO
	if not _live.has(self):
		_live.append(self)
	if Lx.world != null and is_instance_valid(Lx.world):
		_region_id = str(Lx.world.get("current_region_id"))
	if look == Look.CLAPPER:
		_sheet = LxSpriteSheet.load_sheet(BALLROOM_SHEET)
	_layer = CanvasLayer.new()
	_layer.name = "RewardDropOverlay"
	_layer.layer = 6
	_layer.follow_viewport_enabled = true
	add_child(_layer)
	_ov = Node2D.new()
	_layer.add_child(_ov)
	_ov.draw.connect(_draw_drop)
	if state == St.POP:
		_pop_fx()


func _pop_fx() -> void:
	_sfx("shrine_unlock")
	_burst(from, 84.0, 1.4, 0.7)
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.08 if LxHudFx.flash_reduced() else 0.16)


func _process(dt: float) -> void:
	if self_tick:
		if Lx.world == null or not is_instance_valid(Lx.world) or str(Lx.world.get("current_region_id")) != _region_id:
			queue_free()
			return
		tick(dt)


func is_resting() -> bool:
	return state == St.REST


func seated() -> bool:
	return seat.is_finite()


## Where it is shown resting: on its pedestal (seated) or on the floor.
func rest_at() -> Vector2:
	return seat if seated() else land


func is_done() -> bool:
	return state == St.DONE


## Shows the pickup over Wick without calling on_take (the owner already granted it another way).
func take() -> void:
	if state == St.HOLD or state == St.DONE:
		return
	state = St.HOLD
	t = 0.0
	_burst(_wick_pos() + Vector2(0, -24), 72.0, 1.2, 0.9)
	if look == Look.HALF_LANTERN: LxRewardCard.drop_taken() # its named card shows now (D10 HUDFLOW)


## Waiting unseen for a boss's death beat to end (D11 DEATHWAIT).
func waiting() -> bool:
	return state == St.WAIT


func tick(dt: float) -> void:
	if state == St.WAIT:
		if LxBossDeathBeat.running():
			return
		state = St.POP # the beat is over: the pop starts now, as it did at the kill
		t = 0.0
		_pop_fx()
		return
	_clock += dt
	t += dt
	var wp: Vector2 = _wick_pos()
	match state:
		St.POP:
			item_pos = from + Vector2(0.0, -10.0 * clampf(t / POP_SECS, 0.0, 1.0))
			if t >= POP_SECS + (HOME_HOVER if home else 0.0):
				state = St.RISE if seated() else St.FLY
				t = 0.0
				if home and wp.x > -9000.0:
					_fly_s = clampf(0.45 + from.distance_to(wp) / 360.0, 0.55, 1.3)
		St.RISE, St.HANG:
			var top: Vector2 = from + Vector2(0.0, -36.0)
			if state == St.RISE:
				var e: float = 1.0 - pow(1.0 - clampf(t / RISE_SECS, 0.0, 1.0), 3.0)
				item_pos = (from + Vector2(0.0, -10.0)).lerp(top, e)
			else:
				item_pos = top + Vector2(0.0, -roundf(sin(t * TAU / HANG_SECS)))
				_turn = cos(t * TAU * 1.67)
			_note_t -= dt
			if _note_t <= 0.0 and _note_i < 9:
				_note_t = (RISE_SECS + HANG_SECS) / 9.0
				LxRewardDropSeat.note(self, "shard_gem", _note_i, -7.0 + float(_note_i) * 0.4)
				_note_i += 1
				_burst(item_pos + Vector2(0, -8), 30.0 + 4.0 * float(_note_i), 0.6 + 0.08 * float(_note_i), 0.25)
			if state == St.RISE and t >= RISE_SECS:
				state = St.HANG
				t = 0.0
			elif state == St.HANG and t >= HANG_SECS:
				state = St.FLY
				t = 0.0
				_turn = 1.0
				from = top + Vector2(0.0, 10.0) # the arc starts where it hung
				_sfx("gust_whoosh")
		St.FLY:
			var k: float = clampf(t / (SEAT_FLY_SECS if seated() else (_fly_s if home else FLY_SECS)), 0.0, 1.0)
			var a: Vector2 = from + Vector2(0.0, -10.0)
			var to: Vector2 = (wp + HOME_AT) if (home and wp.x > -9000.0) else rest_at()
			var h: float = (44.0 + a.distance_to(to) * 0.35) if seated() else (30.0 + a.distance_to(land) * 0.3)
			if seated():
				k = k * k * (3.0 - 2.0 * k) # eases off the hang and into the seat
			item_pos = a.lerp(to, k) + Vector2(0.0, -h * 4.0 * k * (1.0 - k))
			_trail.append(item_pos)
			if _trail.size() > 12:
				_trail.remove_at(0)
			_light_t -= dt
			if _light_t <= 0.0:
				_light_t = 0.12
				_burst(item_pos, 34.0, 0.9, 0.3)
			if k >= 1.0 and seated():
				state = St.SEAT
				t = 0.0
				_trail.clear()
				LxRewardDropSeat.seat_lock(self)
			elif k >= 1.0 and home:
				takes += 1
				if on_take.is_valid():
					on_take.call()
				take()
			elif k >= 1.0:
				state = St.BOUNCE
				t = 0.0
				_sfx("prop_chime")
		St.BOUNCE:
			var u: float = clampf(t / BOUNCE_SECS, 0.0, 1.0)
			var hop: float = 9.0 * sin(clampf(u / 0.62, 0.0, 1.0) * PI) if u < 0.62 else 3.0 * sin(clampf((u - 0.62) / 0.38, 0.0, 1.0) * PI)
			item_pos = land + Vector2(0.0, -hop)
			if _trail.size() > 0:
				_trail.remove_at(0)
			if u >= 1.0:
				state = St.REST
				t = 0.0
				_trail.clear()
				_sfx("prop_chime")
				_burst(land, 60.0, 1.1, 0.8)
		St.SEAT:
			var su: float = clampf(t / SEAT_SECS, 0.0, 1.0)
			item_pos = seat + Vector2(0.0, -roundf(3.0 * maxf(0.0, sin(su * PI * 2.0)) * (1.0 - su))) # a settle hop
			if su >= 1.0:
				state = St.REST
				t = 0.0
		St.REST:
			item_pos = seat if seated() else land + Vector2(0.0, -roundf(2.0 + 2.0 * sin(_clock * TAU / 1.4)))
			_light_t -= dt
			if _light_t <= 0.0:
				_light_t = LIGHT_EVERY
				_burst(rest_at() + Vector2(0, -4), 58.0, 1.05, 0.9)
			var near: bool = wp.distance_to(land) <= TOUCH_R or (seated() and wp.distance_to(seat + Vector2(0.0, 16.0)) <= SEAT_TOUCH_R)
			if wp.x > -9000.0 and near:
				takes += 1
				if on_take.is_valid():
					on_take.call()
				take()
		St.HOLD:
			item_pos = wp + Vector2(0.0, -28.0 - 4.0 * clampf(t / 0.25, 0.0, 1.0))
			if t >= HOLD_SECS:
				state = St.DONE
				queue_free()
	_pillar = maxf(0.0, _pillar - dt / 1.1)
	if _ov != null:
		_ov.visible = is_visible_in_tree()
		_ov.queue_redraw()



func _wick_pos() -> Vector2:
	if Lx.player != null and is_instance_valid(Lx.player) and Lx.player is Node2D:
		return (Lx.player as Node2D).global_position
	return Vector2(-99999.0, -99999.0)


func _sfx(id: String) -> void:
	if Lx.events != null:
		Lx.events.sfx_requested.emit(id, item_pos, true)


func _burst(p: Vector2, r: float, i: float, dur: float) -> void:
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.add_burst_light(p, r, i * (0.7 if LxHudFx.flash_reduced() else 1.0), dur)


func _accent() -> Color:
	match look:
		Look.HOOD: return PAL["ice"] as Color
		Look.EMBER, Look.HALF_LANTERN: return PAL["coral"] as Color # D11: one EMBER PIECE look
	return PAL["gold"] as Color


# --- drawing (on the overlay, in world coordinates) ---------------------------------------------------------------

func _draw_drop() -> void:
	if state == St.WAIT:
		return
	var red: bool = LxHudFx.flash_reduced()
	var acc: Color = _accent()
	var c_cream: Color = PAL["cream"] as Color
	var c_void: Color = PAL["void"] as Color
	match state:
		St.POP:
			var u: float = clampf(t / POP_SECS, 0.0, 1.0)
			_ov.draw_circle(from.round(), roundf(lerpf(3.0, 16.0, u)), Color(c_cream, (0.5 if red else 0.9) * (1.0 - u)))
			LxTellFx.arc(_ov, from.round(), roundf(lerpf(6.0, 26.0, u)), 0.0, TAU, acc, 1.0 - u, 1.0) # 1 px (D3_UI.md)
			for i: int in range(10):
				var a: float = TAU * float(i) / 10.0 + 0.3
				var p: Vector2 = from + Vector2.from_angle(a) * lerpf(4.0, 30.0, u)
				_ov.draw_rect(Rect2(p.round(), Vector2(2, 2)), c_cream if i % 2 == 0 else acc)
			_draw_item(item_pos, 0.0, u)
		St.RISE, St.HANG:
			LxRewardDropSeat.draw_gather(self, acc)
			_draw_item(item_pos, 0.0, 1.0)
		St.SEAT:
			LxRewardDropSeat.draw_pillar(self, acc)
			_draw_item(item_pos, 0.0, 1.0)
			_draw_edge_pip(acc, c_cream, c_void)
		St.FLY:
			for i: int in range(_trail.size()):
				var k: float = float(i + 1) / float(_trail.size())
				_ov.draw_rect(Rect2(_trail[i].round() - Vector2(1, 1), Vector2(2, 2)), Color(c_cream if i % 2 == 0 else acc, 0.2 + 0.7 * k))
			if not seated() and not home: _draw_shadow(land, 0.35 + 0.5 * clampf(t / FLY_SECS, 0.0, 1.0))
			_draw_item(item_pos, t * 10.0 if (look == Look.KEY or look == Look.CLAPPER) else 0.0, 1.0)
			if seated(): _draw_edge_pip(acc, c_cream, c_void) # where it is going, while the camera stays on Wick
		St.BOUNCE:
			var u2: float = clampf(t / BOUNCE_SECS, 0.0, 1.0)
			_draw_shadow(land, 1.0)
			_ov.draw_arc(land.round(), roundf(lerpf(4.0, 18.0, u2)), 0.0, TAU, 20, Color(c_cream, 0.8 * (1.0 - u2)), 1.0)
			_draw_item(item_pos, 0.0, 1.0)
		St.REST:
			_draw_rest(red, acc, c_cream, c_void)
		St.HOLD:
			_draw_hold(red, acc, c_cream)


func _draw_shadow(p: Vector2, a: float) -> void:
	_ov.draw_rect(Rect2(p.round() + Vector2(-6, 1), Vector2(12, 2)), Color(PAL["void"] as Color, 0.55 * a))
	_ov.draw_rect(Rect2(p.round() + Vector2(-4, 3), Vector2(8, 1)), Color(PAL["void"] as Color, 0.4 * a))


func _draw_ellipse(c: Vector2, r: float, col: Color, w: float) -> void:
	_ov.draw_set_transform(c.round(), 0.0, Vector2(1.0, 0.45))
	_ov.draw_arc(Vector2.ZERO, roundf(r), 0.0, TAU, 28, col, w)
	_ov.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_rest(red: bool, acc: Color, c_cream: Color, c_void: Color) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_clock * TAU / 1.1)
	var base: Vector2 = rest_at().round()
	if _pillar > 0.0:
		LxRewardDropSeat.draw_pillar(self, acc)
	# the column of light over it (the eye-puller): a steady soft beam, dashes rising through it
	_ov.draw_rect(Rect2(base + Vector2(-2.0, -86.0), Vector2(5.0, 78.0)), Color(acc, 0.10 if red else 0.16))
	_ov.draw_rect(Rect2(base + Vector2(0.0, -86.0), Vector2(1.0, 78.0)), Color(c_cream, 0.22 if red else 0.35))
	for i: int in range(14):
		var yy: float = fmod(_clock * 22.0 + float(i) * 5.0, 70.0)
		var fade: float = 1.0 - yy / 70.0
		var col: Color = Color(c_cream if i % 3 == 0 else acc, (0.35 if red else 0.6) * fade)
		_ov.draw_rect(Rect2(base + Vector2(-1.0 if i % 2 == 0 else 0.0, -10.0 - yy), Vector2(2.0 if i % 3 == 0 else 1.0, 3.0)), col)
	# the ground: a glow pool, a steady ring and a ring that runs out every 1.2 s
	_ov.draw_set_transform(base + Vector2(0, 2), 0.0, Vector2(1.0, 0.45))
	_ov.draw_circle(Vector2.ZERO, 14.0, Color(acc, 0.16 + 0.12 * pulse))
	_ov.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_ellipse(base + Vector2(0, 2), 12.0, Color(acc, 0.85), 1.0)
	var ru: float = fmod(_clock, 1.2) / 1.2
	_draw_ellipse(base + Vector2(0, 2), lerpf(8.0, 26.0, ru), Color(c_cream, 0.7 * (1.0 - ru)), 1.0)
	if not seated(): _draw_shadow(land, 1.0)
	# rising sparkles
	for i: int in range(5):
		var ph: float = fmod(_clock * 0.8 + float(i) * 0.37, 1.0)
		var sx: float = roundf(sin(float(i) * 2.1 + _clock * 1.3) * (6.0 + float(i)))
		var sp: Vector2 = base + Vector2(sx, -4.0 - ph * 26.0)
		var sc: Color = Color(c_cream if i % 2 == 0 else acc, 1.0 - ph)
		if i % 2 == 0 and ph < 0.5:
			_ov.draw_rect(Rect2(sp + Vector2(-1, 0), Vector2(3, 1)), sc)
			_ov.draw_rect(Rect2(sp + Vector2(0, -1), Vector2(1, 3)), sc)
		else:
			_ov.draw_rect(Rect2(sp, Vector2.ONE), sc)
	# a halo behind the item, then the item, then its glint
	var hc: Vector2 = item_pos.round() + Vector2(0, -7)
	_ov.draw_circle(hc, 13.0 + 1.5 * pulse, Color(acc, 0.24 if red else 0.36))
	_ov.draw_arc(hc, roundf(11.0 + 1.5 * pulse), 0.0, TAU, 20, Color(c_cream, 0.35 + 0.35 * pulse), 1.0)
	_draw_item(item_pos, 0.0, 1.0)
	var gu: float = fmod(_clock, 1.6) / 0.35
	if gu < 1.0 and not red:
		var gx: float = lerpf(-8.0, 8.0, gu)
		for j: int in range(5):
			_ov.draw_rect(Rect2(hc + Vector2(roundf(gx) + float(j) - 2.0, 4.0 - float(j) * 3.0), Vector2.ONE), Color(c_cream, 0.9))
	if fmod(_clock, 1.6) > 1.25:
		var st: Vector2 = hc + Vector2(6, -7)
		_ov.draw_rect(Rect2(st + Vector2(-2, 0), Vector2(5, 1)), c_cream)
		_ov.draw_rect(Rect2(st + Vector2(0, -2), Vector2(1, 5)), c_cream)
	_draw_edge_pip(acc, c_cream, c_void)


func _draw_hold(red: bool, acc: Color, c_cream: Color) -> void:
	var u: float = clampf(t / HOLD_SECS, 0.0, 1.0)
	var c: Vector2 = item_pos.round() + Vector2(0, -7)
	var fade: float = 1.0 if u < 0.75 else (1.0 - u) / 0.25
	if u < 0.4:
		var b: float = u / 0.4
		_ov.draw_arc(c, roundf(lerpf(6.0, 34.0, b)), 0.0, TAU, 24, Color(c_cream, (0.5 if red else 0.9) * (1.0 - b)), 1.0)
	for i: int in range(8):
		var a: float = _clock * 1.6 + TAU * float(i) / 8.0
		var r0: float = 10.0
		var r1: float = 18.0 + (2.0 if i % 2 == 0 else 0.0)
		for s: int in range(int(r1 - r0)):
			if s % 2 == 0:
				_ov.draw_rect(Rect2((c + Vector2.from_angle(a) * (r0 + float(s))).round(), Vector2.ONE), Color(c_cream if i % 2 == 0 else acc, 0.75 * fade))
	_ov.draw_circle(c, 9.0, Color(acc, 0.3 * fade))
	_draw_item(item_pos, 0.0, 1.0)
	# a key: a spark flies up to the HUD's key count (top right)
	if hud_spark and u > 0.45:
		var k: float = clampf((u - 0.45) / 0.35, 0.0, 1.0)
		var inv: Transform2D = _ov.get_viewport().get_canvas_transform().affine_inverse()
		var vs: Vector2 = _ov.get_viewport().get_visible_rect().size
		var dest: Vector2 = inv * Vector2(vs.x - 22.0, 14.0)
		var p: Vector2 = c.lerp(dest, k) + Vector2(0.0, -20.0 * sin(k * PI))
		if k < 1.0:
			_ov.draw_rect(Rect2(p.round() - Vector2(1, 1), Vector2(3, 3)), PAL["gold"] as Color)
			_ov.draw_rect(Rect2(p.round(), Vector2.ONE), c_cream)
		else:
			var ku: float = clampf((u - 0.8) / 0.2, 0.0, 1.0)
			_ov.draw_arc(dest.round(), roundf(lerpf(3.0, 12.0, ku)), 0.0, TAU, 16, Color(c_cream, 1.0 - ku), 1.0)


## Off screen while it rests: a pip at the nearest screen edge, in the item's colour, pulsing.
func _draw_edge_pip(acc: Color, c_cream: Color, c_void: Color) -> void:
	var vp: Viewport = _ov.get_viewport()
	if vp == null:
		return
	var inv: Transform2D = vp.get_canvas_transform().affine_inverse()
	var vs: Vector2 = vp.get_visible_rect().size
	var view := Rect2(inv * Vector2.ZERO, inv.basis_xform(vs))
	var land: Vector2 = rest_at()
	if view.grow(-4.0).has_point(land):
		return
	var inner: Rect2 = view.grow(-8.0)
	var c: Vector2 = view.get_center()
	var d: Vector2 = land - c
	var s: float = 1.0
	if absf(d.x) > 0.001:
		s = minf(s, (inner.size.x * 0.5) / absf(d.x))
	if absf(d.y) > 0.001:
		s = minf(s, (inner.size.y * 0.5) / absf(d.y))
	var p: Vector2 = (c + d * s).round()
	var r: float = 4.0 # steady (was a size blink)
	var dia := PackedVector2Array([p + Vector2(0, -r - 1), p + Vector2(r + 1, 0), p + Vector2(0, r + 1), p + Vector2(-r - 1, 0)])
	_ov.draw_colored_polygon(dia, c_void)
	var dia2 := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
	_ov.draw_colored_polygon(dia2, acc)
	_ov.draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), c_cream)


## The item itself at `p` (its foot), `rot` radians, `grow` 0..1 as it appears. Each is 1x pixel art, 12-20 px tall.
func _draw_item(p: Vector2, rot: float, grow: float) -> void:
	var sc: float = 1.0 if grow >= 1.0 else maxf(0.25, grow)
	var tw: float = signf(_turn) * maxf(0.2, absf(_turn)) if state == St.HANG else 1.0 # turning as it hangs
	# a crisp cream rim one pixel round the whole item, so it reads on any floor (dark plum velvet included); not the
	# key: it is the wick_key's own look, void-outlined, read against its halo (D4C_N5)
	if look != Look.KEY and (look != Look.CLAPPER or _sheet == null):
		_sil = Color(PAL["cream"] as Color, 0.9)
		for o: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_ov.draw_set_transform(p.round() + o, rot, Vector2(sc * tw, sc))
			_draw_icon()
		_sil = Color(0, 0, 0, 0)
	_ov.draw_set_transform(p.round(), rot, Vector2(sc * tw, sc))
	_draw_icon()
	_ov.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_icon() -> void:
	LxRewardDropArt.draw(_ov, look, _sil, _sheet) # the one item art (luxel/world/reward_drop_art.gd), also on the HUD card
