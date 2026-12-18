class_name LxRewardCard
extends RefCounted
## D10 HUDFLOW (GAP_TO_MINA #1, like Mina @ 34.5 "Cloak Upgrade: Vitality Vest / Increases Max health by 25%"): a key
## pickup is NAMED on a framed card: the item's own art in a sunk well, its name, ONE plain line of what it does, ~2 s.
## Covers the Shutter Hood, the Stolen Clapper, ember pieces, half lanterns, new hearts and the demo shop's buys.
## Words are allowed on these cards only (DEMO_STANDARDS 6). The card replaces the old one-line pickup title (the
## narration hands its cue over through claims()), so nothing says the same thing twice.
## Rules: out of combat only (queued while a foe near Wick is fighting or a boss is awake, then a short calm); never
## over another card, title, letterboxed scene or the clapper's vision; one at a time, in the order found; any skip key
## closes it after 0.3 s. While it shows it is a ceremony (LxHudFx): foes freeze and the HUD's map and kit step aside.

const DUR: float = 2.0
const CALM_S: float = 0.8 # seconds of calm before a queued card may open
const SKIP_AFTER: float = 0.3
const Y: float = 30.0
const TOPS: Array[float] = [128.0, 30.0, 76.0] # below Wick first (a held item rises over his head), then above, then mid
const H: float = 46.0
const WELL: float = 38.0
## The cues a card takes over, and the card each one names.
const CUES: Dictionary = {"ISL1_POW_HOOD": "hood", "ISL1_MB_CLAPPER": "clapper", "CUE_EMBER_FOUND": "ember", "CUE_HALF_LANTERN": "half_lantern", "CUE_HEART_GAINED": "heart"}
## look: LxRewardDrop.Look (art in luxel/world/reward_drop_art.gd); kit: a sprite of luxel/art/ui/shop_kit.png.
const ITEMS: Dictionary = {
	"hood": {"look": 1, "name": "CARD_HOOD_NAME", "line": "CARD_HOOD_LINE", "accent": "ice"},
	"clapper": {"look": 2, "name": "CARD_CLAPPER_NAME", "line": "CARD_CLAPPER_LINE", "accent": "gold"},
	"ember": {"look": 3, "name": "CUE_EMBER_FOUND", "line": "CARD_EMBER_LINE_FMT", "accent": "coral"},
	"half_lantern": {"look": 3, "name": "CUE_EMBER_FOUND", "line": "CARD_EMBER_LINE_FMT", "accent": "coral"}, # D11: a boss's piece is an EMBER PIECE (Marwan)
	"heart": {"kit": "heart", "name": "CARD_HEART_NAME", "line": "CARD_HEART_LINE", "accent": "rose"},
}
const OVERLAY_GROUP: StringName = &"lx_card_overlay" # another full-screen picture (the clapper's vision) is a card too

var _queue: Array[Dictionary] = []
var _cur: Dictionary = {}
var _calm: float = 0.0
var _known_max: int = -1
var _clock: float = 0.0
const DROP_GRACE: float = 1.5 # a half lantern's card waits this long for its drop to appear (it pops a beat after the death)
var shown: Array[String] = [] # every card opened this session, in order (tests and captures read it)


func reset() -> void:
	_queue.clear(); _cur = {}; _calm = 0.0; _known_max = -1


func is_active() -> bool: return not _cur.is_empty()
func queued() -> int: return _queue.size()
func current() -> Dictionary: return _cur


## The live HUD's card queue, or null (no HUD: a bare narration under test keeps its old title).
static func live() -> LxRewardCard:
	if Lx.ui == null or not is_instance_valid(Lx.ui): return null
	var hud: Variant = Lx.ui.get("hud")
	if not (hud is LxHud) or not is_instance_valid(hud): return null
	return ((hud as LxHud).ceremony.named) if (hud as LxHud).ceremony != null else null


## LxNarration asks first: true = this pickup's title becomes a card (the narration drops the title).
static func claims(string_id: String) -> bool:
	if not CUES.has(string_id): return false
	var rc: LxRewardCard = live()
	return rc != null and rc.claim_cue(string_id)


## A demo shop buy (luxel/ui/rest_shop_demo.gd): its own art, name and line, shown once the shop has closed.
static func push_shop(it: Dictionary) -> void:
	var rc: LxRewardCard = live()
	if rc == null or it.is_empty(): return
	var heart: bool = str(it.get("kind", "")) == "heart"
	rc.push("heart" if heart else "shop:" + str(it.get("id", "")), -1, str(it.get("icon", "")),
		LxStrings.text(str(it.get("name_key", ""))), LxStrings.text(str(it.get("card_key", ""))), "rose" if heart else "gold")


func claim_cue(string_id: String) -> bool:
	var kind: String = str(CUES.get(string_id, ""))
	var it: Dictionary = ITEMS.get(kind, {}) as Dictionary
	if it.is_empty() or Lx.state == null: return false
	var nm: String = LxStrings.text(str(it["name"]))
	var ln: String = LxStrings.text(str(it["line"]))
	match kind:
		"heart": # only a real new heart (a spare wick's revive says NEW HEART! too, and keeps its title)
			if _known_max < 0 or Lx.state.max_hearts <= _known_max: return false
			_known_max = Lx.state.max_hearts
		"ember", "half_lantern": # D11 UXBUGS item 3: one name, one count (the heart track, LxCollectCount)
			var cnt: String = LxCollectCount.counted("CUE_EMBER_FOUND")
			if not cnt.is_empty(): nm = cnt
			ln = LxStrings.fmt("CARD_EMBER_LINE_FMT", [maxi(1, int(Lx.get_decision("half_lanterns_per_heart", 8)))])
	push(kind, int(it.get("look", -1)), str(it.get("kit", "")), nm, ln, str(it.get("accent", "gold")))
	if kind == "half_lantern" and not _queue.is_empty(): # granted at the death: its card waits for Wick to take the drop
		for q: Dictionary in _queue:
			if str(q["key"]) == kind: q["wait_drop"] = true
	return true


## LxRewardDrop: Wick took a half lantern; its card no longer waits.
static func drop_taken() -> void:
	var rc: LxRewardCard = live()
	if rc == null: return
	for q: Dictionary in rc._queue:
		q.erase("wait_drop")



## Queues a card; the same item queued twice is one card (its words refreshed). A heart completed by the piece found
## in the same frame waits behind that piece's card (EMBER PIECE 8/8, then NEW HEART).
func push(key: String, look: int, kit: String, name_text: String, line_text: String, accent: String) -> void:
	var c: Dictionary = {"key": key, "look": look, "kit": kit, "name": name_text, "line": line_text,
		"accent": accent if LxPalette.is_valid_color(accent) else "gold", "t": 0.0, "frame": Engine.get_process_frames(), "born": _clock}
	if key == "heart" and Lx.state != null: _known_max = maxi(_known_max, Lx.state.max_hearts)
	for q: Dictionary in _queue:
		if str(q["key"]) == key:
			q["name"] = name_text; q["line"] = line_text; return
	var at: int = _queue.size()
	if key != "heart" and at > 0 and str(_queue[at - 1]["key"]) == "heart" and int(_queue[at - 1]["frame"]) == int(c["frame"]):
		at -= 1
	_queue.insert(at, c)


## D11 UXBUGS item 1 (blind round 7: the Chandelier's STOLEN CLAPPER card opened in the forecourt, after Wick had walked
## out): while a card shows, one is due, or a full-screen picture is up or about to be (group SOON_GROUP: the clapper's
## vision during its hold-up), the room's walking exits hold like a locked arena's (LxRegionLoader), at most HOLD_MAX.
const SOON_GROUP: StringName = &"lx_card_soon"
const HOLD_MAX: float = 12.0
static var _hold: bool = false
static var _hold_frame: int = -100
var _hold_t: float = 0.0


## True while the walking exits wait for the cards (fresh this frame or the last two; false without a ticking HUD).
static func exit_held() -> bool:
	return _hold and Engine.get_process_frames() - _hold_frame <= 2


## A card shows, or the next one may open as soon as it is calm (not one waiting for its drop to be taken).
func due() -> bool:
	return not _cur.is_empty() or _next_ready() >= 0


func _next_ready() -> int:
	for i: int in range(_queue.size()):
		if not (bool(_queue[i].get("wait_drop", false)) and (_clock - float(_queue[i]["born"]) < DROP_GRACE or LxRewardDrop.half_lantern_waiting())):
			return i
	return -1


func _tick_hold(delta: float) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var busy: bool = _overlay_up() or (tree != null and tree.get_first_node_in_group(SOON_GROUP) != null) or (due() and not fighting())
	_hold_t = (_hold_t + delta) if busy else 0.0
	_hold = busy and _hold_t < HOLD_MAX
	_hold_frame = Engine.get_process_frames()


func tick(delta: float) -> void:
	_clock += delta
	_tick_hold(delta)
	if Lx.state != null:
		if _known_max < 0 or Lx.state.max_hearts < _known_max: _known_max = Lx.state.max_hearts # a new game or a load
		_known_max = maxi(_known_max, Lx.state.max_hearts)
	if not _cur.is_empty():
		_cur["t"] = float(_cur["t"]) + delta
		if _overlay_up() and float(_cur["t"]) < DUR - 0.2: _cur["t"] = DUR - 0.2 # the clapper's vision takes over
		if float(_cur["t"]) >= DUR: _cur = {}
		return
	_calm = 0.0 if fighting() else _calm + delta
	if _queue.is_empty() or _calm < CALM_S or LxHudFx.is_ceremony_active() or _overlay_up(): return
	var at: int = _next_ready() # D11: a card waiting for its drop no longer holds up the ones behind it (the clapper's)
	if at < 0: return
	_cur = _queue[at]; _queue.remove_at(at)
	_cur["t"] = 0.0
	_cur["y"] = card_top(wick_screen_y()) # never over Wick and the item held over his head
	shown.append(str(_cur["key"]))


## The card's top for Wick's feet at screen y `sy`: the first band clear of him and the item held over his head
## (sy - 56 .. sy + 4), else the one that covers least.
static func card_top(sy: float) -> float:
	var best: float = TOPS[0]; var least: float = INF
	for top: float in TOPS:
		var ov: float = maxf(0.0, minf(top + H, sy + 4.0) - maxf(top, sy - 56.0))
		if ov < least: least = ov; best = top
		if ov <= 0.0: return top
	return best


## Wick's feet on screen (0..180), or the middle when there is no Wick.
static func wick_screen_y() -> float:
	if not (Lx.player is Node2D) or not is_instance_valid(Lx.player) or not (Lx.player as Node2D).is_inside_tree(): return 90.0
	var n: Node2D = Lx.player as Node2D
	if LxUiScale.on() and Lx.ui != null and is_instance_valid(Lx.ui) and Lx.ui.hud != null: # the UI scale: in the UI layer's units
		return LxView.world_to_ui(Lx.ui.hud, n.global_position).y
	return (n.get_viewport().get_canvas_transform() * n.global_position).y / LxView.layer_k


## A foe near Wick is in a fight with him, or a boss is awake in the room (the same test pickup titles wait on).
static func fighting() -> bool:
	if LxNarration.fight_near(): return true
	for b: LxEnemyBrain in LxBossHud.get_live_bosses(Lx.world, 2):
		if not b.has_meta(&"lx_boss_dormant"): return true
	return false


func _overlay_up() -> bool:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree != null and tree.get_first_node_in_group(OVERLAY_GROUP) != null


## Another card is about to open (a learned move's card): this one steps aside at once.
func close_now() -> void:
	if not _cur.is_empty(): _cur["t"] = maxf(float(_cur["t"]), DUR - 0.18)


func try_skip() -> bool:
	if _cur.is_empty() or float(_cur["t"]) < SKIP_AFTER: return false
	_cur["t"] = maxf(float(_cur["t"]), DUR - 0.18)
	return true


func draw(ci: CanvasItem) -> void:
	if _cur.is_empty(): return
	var t: float = float(_cur["t"])
	var nm: String = str(_cur["name"]); var ln: String = str(_cur["line"])
	var acc: String = str(_cur["accent"])
	var tw: float = maxf(float(LxPixelFont.width(nm, 2)), float(LxPixelFont.width(ln, 1)))
	var w: float = roundf(minf(300.0, 10.0 + WELL + 8.0 + tw + 10.0))
	# D11 UXBUGS item 2 (blind round 7: the HALF LANTERN card read as "an empty dialogue box" while it opened about its
	# middle): the card arrives whole, words and art in its first frame, 2 px low, and settles; it leaves whole too.
	var settle: float = 0.0 if LxHudFx.flash_reduced() else roundf(2.0 * clampf(1.0 - t / 0.1, 0.0, 1.0))
	var full := Rect2(roundf(160.0 - w * 0.5), float(_cur.get("y", Y)) + settle, w, H)
	ci.draw_rect(Rect2(full.position + Vector2(2.0, 2.0), full.size), LxPalette.PAL["void"] as Color)
	LxRestShopDemoDraw.frame(ci, full, "night", "cream" if (t < 0.08 and not LxHudFx.flash_reduced()) else acc, "cream" if acc != "cream" else "gold", "dusk")
	var well := Rect2(full.position.x + 4.0, full.position.y + 4.0, WELL, WELL)
	LxRestShopDemoDraw.frame(ci, well, "void", "dusk", "night", "plum") # a sunk well (dark lit edge, plum shade)
	_draw_art(ci, well, t)
	var tx: float = well.end.x + 8.0
	LxPixelFont.draw_left(ci, nm, Vector2(tx, full.position.y + 11.0), LxPalette.PAL["gold"] as Color, 2)
	LxPixelFont.draw_left(ci, ln, Vector2(tx, full.position.y + 29.0), LxPalette.PAL["cream"] as Color, 1)


## The item in its well, as big as the well allows in whole pixels, with a cream rim so it reads on the dark.
func _draw_art(ci: CanvasItem, well: Rect2, t: float) -> void:
	var kit: String = str(_cur["kit"])
	var c: Vector2 = well.get_center().round()
	if not kit.is_empty():
		LxRestShopDemoDraw.sprite(ci, kit, c - Vector2(10.0, 10.0))
		return
	var look: int = int(_cur["look"])
	if look < 0: return
	var h: float = 18.0 if look == 2 else LxRewardDropArt.height(look) # the clapper as its bold drawn art (the prop sprite is thin)
	var sc: float = 2.0 if h * 2.0 <= WELL - 2.0 else 1.0
	var bob: float = 0.0 if LxHudFx.flash_reduced() else roundf(sin(t * 4.0))
	var foot := Vector2(c.x, roundf(c.y + h * sc * 0.5) + bob)
	var sheet: LxSpriteSheet = null
	if look != 0:
		var rim := Color(LxPalette.PAL["cream"] as Color, 0.9)
		for o: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			ci.draw_set_transform(foot + o, 0.0, Vector2(sc, sc))
			LxRewardDropArt.draw(ci, look, rim, null)
	ci.draw_set_transform(foot, 0.0, Vector2(sc, sc))
	LxRewardDropArt.draw(ci, look, Color(0, 0, 0, 0), sheet)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
