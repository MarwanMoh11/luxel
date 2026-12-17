class_name LxMnBellBoard
extends LxLoreStone
## The servants' bell board on the front of the Grand Foyer's gallery (1:manor_r1), hung beside the three suspects:
## three staff bells over tabs in the suspects' colours (the Butler plum, the Choir master blue, the Steward coral).
## Read like a lore stone (string_id, signal, persist): it states the case, not a rule. It hangs from the gallery's
## handrail on two brass rail hooks and chains (LxMnRailHang; its pos is the read point on the hall floor below), so it
## blocks nothing; once read its bells catch the light. `auto_read` (s): on the first
## visit, that long after Wick comes in, the board rings its three bells and says its line by itself (no E), so the
## case reaches every player; read once, it stays read (saved like any persist lore stone).

const FOYER_SHEET: String = "res://luxel/art/props/manor_foyer.json"

var auto_read: float = -1.0
var _sheet: LxSpriteSheet = null
var _auto_t: float = -1.0
var _said_ms: int = -1
var _calm_t: float = 1.5 # calm from the start: only a fight resets it
const CALM_S: float = 1.5
const REPEAT_QUIET_MS: int = 15000
# D7 PUZZLE3 (blind round 5 B #7: "give the board a readable silhouette at corridor distance"; his rule 2026-12-06: a
# hint fades for good once its step is done). Until the board has been read, it beckons across the dark hall: a soft
# light pool on it, its frame outlined above the dark and its three bells lit in the suspects' colours (Butler plum,
# Choir master sky, Steward coral: the same colours that mark their ways). Once read it fades out (BECKON_FADE_S) for
# good; a read board (saved) never beckons again. Look only.
const BECKON_FADE_S: float = 1.0
const TAB_COLS: Array[String] = ["plum", "sky", "coral"]
const BELL_XS: Array[float] = [-7.0, 0.0, 7.0]
const HOOK_XS: Array[float] = [-9.0, 8.0] # the board's two screw eyes
const BOARD_W: float = 24.0
const BOARD_H: float = 16.0
var beckon_a: float = -1.0
var _bk_ov: LxMnPantryOverlay = null


func _toy_setup() -> void:
	super._toy_setup()
	_sheet = LxSpriteSheet.load_sheet(FOYER_SHEET)
	radius = maxf(16.0, radius)
	auto_read = float(props.get("auto_read", -1.0))
	_auto_t = auto_read
	# Hung on the gallery wall, so it always draws behind whoever walks under it (sorting by its floor read point drew
	# it over Wick's head when he stood just north of that point; Marwan, 2026-12-17). Same layer as hung portraits.
	z_index = -4


func tick(dt: float) -> void:
	super.tick(dt)
	_tick_beckon(dt)
	if _auto_t < 0.0 or read_done or not active:
		return
	if wick_pos().x <= -9000.0 or (Lx.player is Node and bool((Lx.player as Node).get("dead") == true)):
		return
	# D4M (blind round 2, item 5): never says the case in the middle of a fight; it waits until the hall has been calm
	# for a moment (a foe's short stagger between attacks doesn't count as calm).
	if _fight_near():
		_calm_t = 0.0
		return
	_calm_t += dt
	_auto_t -= dt
	if _auto_t <= 0.0 and _calm_t >= CALM_S:
		_auto_t = -1.0
		interact(null)
		_said_ms = Time.get_ticks_msec()


## Any live foe within a screen of Wick that is fighting him (noticing, closing in, waiting its turn, telling,
## striking or recovering; a foe on its round, walking home or held in a stagger is not).
func _fight_near() -> bool:
	if Lx.world == null or not Lx.world.has_method("get_enemies"):
		return false
	var wp: Vector2 = wick_pos()
	for e_v: Variant in Lx.world.call("get_enemies"):
		if not is_instance_valid(e_v) or not (e_v is LxEnemyBrain):
			continue
		var e: LxEnemyBrain = e_v as LxEnemyBrain
		if not e.is_alive() or not e.visible:
			continue
		if not (e.state in [LxEnemyBrain.State.NOTICE, LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN,
				LxEnemyBrain.State.TELL, LxEnemyBrain.State.COMMIT, LxEnemyBrain.State.RECOVER]):
			continue
		if e.global_position.distance_to(wp) <= 230.0:
			return true
	return false


## Read again soon after it said the case by itself, the board rings and glows but does not repeat the line word
## for word (blind round 2: it said it twice within 11 s).
func interact(actor: Node = null) -> bool:
	if actor != null and _said_ms >= 0 and Time.get_ticks_msec() - _said_ms < REPEAT_QUIET_MS and active:
		_glow_t = 1.2
		_emit_sfx("prop_chime")
		queue_redraw()
		return true
	return super.interact(actor)


func is_solid() -> bool:
	return false


func get_solid_rect() -> Rect2:
	return Rect2()


func get_light_pool() -> Vector4:
	var cy: float = pos.y + _top() + BOARD_H * 0.5
	if _glow_t > 0.0:
		return Vector4(pos.x, cy, 36.0, 0.7)
	if beckon_a > 0.0 and active:
		return Vector4(pos.x, cy, 30.0, 0.55 * beckon_a)
	return Vector4.ZERO


func _tick_beckon(dt: float) -> void:
	if beckon_a < 0.0:
		beckon_a = 0.0 if read_done else 1.0
	elif read_done:
		beckon_a = maxf(0.0, beckon_a - dt / BECKON_FADE_S)
	var show: bool = beckon_a > 0.0 and active and is_visible_in_tree()
	if show and _bk_ov == null:
		_bk_ov = LxMnPantryOverlay.make(self, _board_rect().grow(3.0), _draw_beckon)
	if _bk_ov != null:
		_bk_ov.refresh(show)


## The board's top edge in local space (it hangs from the handrail, whatever its read point on the floor).
func _top() -> float:
	return LxMnRailHang.top_local(pos.y)


## The board in world space (its outline included).
func _board_rect() -> Rect2:
	return Rect2(pos + Vector2(-BOARD_W * 0.5 - 1.0, _top() - 1.0), Vector2(BOARD_W + 2.0, BOARD_H + 2.0))


## Art box for tests/luxel/demo_overlap_check: the board and the hooks over the rail (local).
func get_draw_rect() -> Rect2:
	return Rect2(Vector2(-BOARD_W * 0.5 - 1.0, LxMnRailHang.RAIL_Y - roundf(pos.y) - 2.0),
		Vector2(BOARD_W + 3.0, LxMnRailHang.TOP_Y - LxMnRailHang.RAIL_Y + BOARD_H + 4.0))


## Above the dark: the board's outline (void, then gold breathing) and its three bells lit in the suspects' colours.
func _draw_beckon() -> void:
	if _bk_ov == null or beckon_a <= 0.0:
		return
	var red: bool = LxHudFx.flash_reduced()
	var br: float = 1.0 if red else 0.7 + 0.3 * sin(_clock * 2.2)
	var a: float = beckon_a
	var r: Rect2 = _board_rect()
	_bk_ov.draw_rect(r.grow(2.0), Color(PAL["void"] as Color, 0.7 * a), false, 1.0)
	_bk_ov.draw_rect(r.grow(1.0), Color(PAL["gold"] as Color, 0.85 * a * br), false, 1.0)
	for i: int in range(BELL_XS.size()):
		var b: Vector2 = (pos + Vector2(BELL_XS[i], _top() + 6.0)).round()
		_bk_ov.draw_rect(Rect2(b - Vector2(2.0, 1.0), Vector2(5.0, 5.0)), Color(PAL["void"] as Color, 0.8 * a))
		_bk_ov.draw_rect(Rect2(b - Vector2(1.0, 0.0), Vector2(3.0, 3.0)), Color(LxPalette.color(TAB_COLS[i]), a))
		_bk_ov.draw_rect(Rect2(b, Vector2.ONE), Color(PAL["cream"] as Color, a * br))


func _draw() -> void:
	if _sheet == null:
		super._draw()
		return
	var top: float = _top()
	LxMnRailHang.draw_shadow(self, Rect2(-BOARD_W * 0.5, top, BOARD_W, BOARD_H))
	_sheet.draw_prop(self, Vector2(0.0, top), "bell_board", 0.0, Color.WHITE, -1)
	LxMnRailHang.draw_hooks(self, pos.y, HOOK_XS)
	var red: bool = LxHudFx.flash_reduced()
	if read_done or _hover or (not red and fmod(_clock, 3.1) < 0.16):
		var c_cream: Color = PAL["cream"] as Color
		for bx: float in BELL_XS:
			draw_rect(Rect2(bx - 1.0, top + 6.0, 1.0, 1.0), c_cream)
