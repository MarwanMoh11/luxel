class_name LxRestShopDemo
extends RefCounted
## The Bell Isle demo's shop (U1, docs/fullgame/compete/work/D3_U1.md): one screen of cards, one press buys.
## LxRestShop hands its input and drawing here while LxDemo.active(). Items: luxel/data/demo_shop.json.
## An upgrade card sets the full game's upgrade rank (so effects and saves reuse game_state's getters);
## a heart card raises max hearts. Bought hearts are counted in world_vars[VAR].

const DATA_PATH: String = "res://luxel/data/demo_shop.json"
const VAR: String = "demo_shop_bought"
const COLS: int = 3
const CARD_W: float = 84.0
const CARD_H: float = 43.0
const GRID_X: float = 28.0
const GRID_Y: float = 37.0
const GAP: float = 6.0
const ROW_GAP: float = 4.0

static var _items_cache: Array[Dictionary] = []

var shop: Node2D = null
var _idx: int = 0
var _hover_leave: bool = false
var _feedback_key: String = ""
var _feedback_args: Array = []
var _feedback_col: String = "lime"
var _feedback_t: float = 0.0
var _fb_idx: int = -1
var _spark_i: int = -1
var _spark_t: float = 0.0
var _deny_i: int = -1
var _deny_t: float = 0.0
var _elapsed: float = 0.0
# D4B_E1 purchase juice: the price leaves the header count as gold flakes that rain onto the card one by one (each a
# falling note: money rolling down), the count rolls down with them, and the last one lands as a jackpot chord.
## D4M (blind round 2, item 7): the buy jingle ran about 2 s and grated (16 ticks, a 4-note chord, a 1.7 s cascade).
## Now at most 8 softer ticks over ~0.55 s and a two-note close: about 1 s with its tail.
const FLAKE_GAP_S: float = 0.04
const FLAKE_FLY_S: float = 0.28
const FLAKE_MAX: int = 8
const UiJuice := preload("res://luxel/ui/ui_juice.gd")
var _shown: float = -1.0
var _flakes: Array[Dictionary] = [] # {t0, from, to, val, landed}
var _land_i: int = -1
var _land_t: float = 0.0


func _init(owner_shop: Node2D) -> void:
	shop = owner_shop


# ---------- data and rules (static: tests call these) ----------

static func all_items() -> Array[Dictionary]:
	if _items_cache.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if raw is Dictionary:
			for it: Variant in ((raw as Dictionary).get("items", []) as Array):
				if it is Dictionary: _items_cache.append(it as Dictionary)
	return _items_cache


## The cards a player sees now: a card whose move isn't learned yet stays off the shelf (no locked rows).
static func shelf() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it: Dictionary in all_items():
		var req: String = str(it.get("requires_move", ""))
		if req.is_empty() or (Lx.state != null and Lx.state.has_move(req)): out.append(it)
	return out


static func item(item_id: String) -> Dictionary:
	for it: Dictionary in all_items():
		if str(it.get("id", "")) == item_id: return it
	return {}


static func levels(it: Dictionary) -> int: return (it.get("prices", []) as Array).size()


static func level(it: Dictionary) -> int:
	if Lx.state == null: return 0
	if str(it.get("kind", "")) == "heart":
		var bought: Variant = Lx.state.world_vars.get(VAR, {})
		return int((bought as Dictionary).get(str(it.get("id", "")), 0)) if bought is Dictionary else 0
	return mini(Lx.state.get_upgrade_rank(str(it.get("upgrade", ""))), levels(it))


static func owned(it: Dictionary) -> bool: return level(it) >= levels(it)


static func price(it: Dictionary) -> int:
	var p: Array = it.get("prices", []) as Array
	var lv: int = level(it)
	return int(p[lv]) if lv < p.size() else 0


static func affordable(it: Dictionary) -> bool:
	return Lx.state != null and not owned(it) and Lx.state.shards >= price(it)


static func can_afford_any() -> bool:
	for it: Dictionary in shelf():
		if affordable(it): return true
	return false


## Buys one level. Returns "" on success, else "owned" or "shards".
static func buy(it: Dictionary) -> String:
	if Lx.state == null or it.is_empty(): return "shards"
	if owned(it): return "owned"
	var cost: int = price(it)
	if Lx.state.shards < cost: return "shards"
	Lx.state.shards -= cost
	var lv: int = level(it) + 1
	if str(it.get("kind", "")) == "heart":
		var bought: Dictionary = (Lx.state.world_vars.get(VAR, {}) as Dictionary).duplicate() if Lx.state.world_vars.get(VAR, {}) is Dictionary else {}
		bought[str(it.get("id", ""))] = lv
		Lx.state.world_vars[VAR] = bought
		Lx.state.max_hearts = mini(Lx.state.max_hearts + 1, int(Lx.get_decision("hearts_max", 12)))
		Lx.state.heal_full()
	else:
		var uid: String = str(it.get("upgrade", ""))
		Lx.state.upgrades[uid] = lv
		if Lx.events != null: Lx.events.upgrade_purchased.emit(uid, lv)
	return ""


## Now / next numbers for the info line: [now, next] as display strings.
static func stat_pair(it: Dictionary) -> PackedStringArray:
	var st: LxGameState = Lx.state
	if st == null: return PackedStringArray(["", ""])
	if str(it.get("kind", "")) == "heart":
		return PackedStringArray([str(st.max_hearts), str(st.max_hearts + (0 if owned(it) else 1))])
	var uid: String = str(it.get("upgrade", ""))
	var vals: Array = Lx.get_upgrade_data(uid).get("values", []) as Array
	var lv: int = level(it)
	var now: float = 0.0
	match uid:
		"bolt_damage": now = st.get_effective_bolt_damage()
		"bolt_rate": now = st.get_effective_bolt_cooldown()
		"dash_cooldown": now = st.get_effective_dash_cooldown()
		"throw_damage": now = st.get_effective_throw_damage()
	var nxt: float = float(vals[lv]) if (not owned(it) and lv < vals.size()) else now
	return PackedStringArray([_fmt(uid, now), _fmt(uid, nxt)])


## D4M (blind round 2, item 7): damage reads as a share of the starting power (BOLT DAMAGE 100% -> 126%), not the raw
## float (0.35 -> 0.44).
static func _fmt(uid: String, v: float) -> String:
	match uid:
		"bolt_rate": return "%.1f" % (1.0 / maxf(0.01, v)) # shots per second
		"dash_cooldown": return LxStrings.fmt("DSHOP_SEC_FMT", ["%.2f" % v])
		"bolt_damage": return LxStrings.fmt("DSHOP_PCT_FMT", [roundi(100.0 * v / maxf(0.001, float(Lx.get_move_data("bolt").get("damage", 0.35))))])
		"throw_damage": return LxStrings.fmt("DSHOP_PCT_FMT", [roundi(100.0 * v / maxf(0.001, float(Lx.get_move_data("throw").get("throw_damage", 2.0))))])
	return "%.2f" % v


# ---------- screen ----------

func open() -> void:
	_idx = 0; _feedback_t = 0.0; _spark_t = 0.0; _deny_t = 0.0; _elapsed = 0.0; _hover_leave = false
	_flakes.clear(); _land_t = 0.0; _shown = float(Lx.state.shards) if Lx.state != null else 0.0
	var sh: Array[Dictionary] = shelf()
	for i: int in range(sh.size()): # start on the first card the player can buy
		if affordable(sh[i]): _idx = i; break


func process(delta: float) -> void:
	_elapsed += delta
	_feedback_t = maxf(0.0, _feedback_t - delta)
	_spark_t = maxf(0.0, _spark_t - delta)
	_deny_t = maxf(0.0, _deny_t - delta)
	_land_t = maxf(0.0, _land_t - delta)
	_tick_flakes()


## The header count shown: it rolls down as each flake leaves (never below the real count).
func shown_shards() -> int:
	var real: int = Lx.state.shards if Lx.state != null else 0
	if _shown < 0.0: _shown = float(real)
	if _flakes.is_empty(): _shown = move_toward(_shown, float(real), maxf(1.0, absf(_shown - float(real)) * 0.25))
	return maxi(real, int(roundf(_shown)))


func flake_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for f: Dictionary in _flakes:
		var u: float = (_elapsed - float(f["t0"])) / FLAKE_FLY_S
		if u < 0.0 or u >= 1.0: continue
		var a: Vector2 = f["from"] as Vector2; var b: Vector2 = f["to"] as Vector2
		var e: float = u * u # falls: slow off the count, fast onto the card
		out.append((a.lerp(b, e) + Vector2(sin(u * PI) * float(f["sway"]), -sin(u * PI) * 10.0)).round())
	return out


func land_card() -> int: return _land_i if _land_t > 0.0 else -1


func _start_flakes(i: int, cost: int) -> void:
	_flakes.clear()
	var n: int = clampi(cost / 15, 5, FLAKE_MAX)
	var to: Vector2 = card_rect(i).position + Vector2(LxRestShopDemoDraw.NAME_X + 3.0, 22.0) # onto the price gem
	var per: float = float(cost) / float(n)
	for k: int in range(n):
		_flakes.append({"t0": _elapsed + FLAKE_GAP_S * float(k), "from": Vector2(276.0 - float(k % 3) * 3.0, 23.0),
			"to": to + Vector2(float(k % 4) * 2.0, 0.0), "val": per, "left": false, "sway": float((k % 5) - 2) * 4.0})
	_land_i = i


func _tick_flakes() -> void:
	if _flakes.is_empty(): return
	var n: int = _flakes.size()
	var all_done: bool = true
	for k: int in range(n):
		var f: Dictionary = _flakes[k]
		var age: float = _elapsed - float(f["t0"])
		if age >= 0.0 and not bool(f["left"]):
			f["left"] = true; _shown -= float(f["val"])
			UiJuice.note("shard_tick", 9 - k, 0.0, -6.0) # each flake a step lower: the money rolls down (softer, D4M)
		if age < FLAKE_FLY_S: all_done = false
	if all_done:
		_flakes.clear(); _land_t = 0.45; _spark_i = _land_i; _spark_t = LxRestShopDraw.SPARK_DUR
		UiJuice.arp("shard_crystal", [0, 4], 0.06, 0.0, -2.0) # a short two-note close as the last flake lands (was a 4-note chord + a 1.7 s cascade)


## Card i's place. A short last row (DASH not learned yet, or the fifth card) is centred under the full one.
func card_rect(i: int) -> Rect2:
	var n: int = shelf().size()
	var row: int = i / COLS
	var in_row: int = mini(COLS, n - row * COLS)
	var x0: float = GRID_X + float(COLS - in_row) * (CARD_W + GAP) * 0.5
	return Rect2(x0 + float(i % COLS) * (CARD_W + GAP), GRID_Y + float(row) * (CARD_H + ROW_GAP), CARD_W, CARD_H)


## LEAVE: the cancel key and the word in the footer's right corner (one click target).
func leave_rect() -> Rect2: return Rect2(246.0, 148.0, 47.0, 15.0)


func handle_input(event: InputEvent) -> void:
	var vp: Viewport = shop.get_viewport()
	var n: int = shelf().size()
	if event is InputEventMouseMotion:
		if LxTouchUi.on(): return
		var p: Vector2 = (event as InputEventMouseMotion).position
		var hl: bool = leave_rect().has_point(p)
		if hl != _hover_leave: _hover_leave = hl; if hl: _sfx("ui_move")
		for i: int in range(n):
			if card_rect(i).has_point(p) and _idx != i: _idx = i; _sfx("ui_move")
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed: return
		if mb.button_index == MOUSE_BUTTON_RIGHT: _close(); vp.set_input_as_handled(); return
		if mb.button_index != MOUSE_BUTTON_LEFT: return
		if LxTouchUi.hits(leave_rect(), mb.position): _close(); vp.set_input_as_handled(); return
		for i: int in range(n):
			if LxTouchUi.hits(card_rect(i), mb.position):
				if LxTouchUi.on() and _idx != i: _idx = i; _sfx("ui_move") # touch: tap picks, tap again buys
				else: _idx = i; _try_buy()
				vp.set_input_as_handled(); return
		return
	var step: int = 0
	if event.is_action_pressed("lx_move_left") or LxRestShop._key_just(event, KEY_LEFT): step = -1
	elif event.is_action_pressed("lx_move_right") or LxRestShop._key_just(event, KEY_RIGHT): step = 1
	elif event.is_action_pressed("lx_move_up") or LxRestShop._key_just(event, KEY_UP): step = -COLS
	elif event.is_action_pressed("lx_move_down") or LxRestShop._key_just(event, KEY_DOWN): step = COLS
	if step != 0:
		if n > 0:
			var nx: int = _idx + step
			if absi(step) == COLS: nx = clampi(nx, 0, n - 1) if (nx >= 0 and nx < n) else _idx
			else: nx = (nx + n) % n
			if nx != _idx: _idx = nx; _sfx("ui_move")
		vp.set_input_as_handled(); return
	if event.is_action_pressed("lx_ui_accept") or LxRestShop._key_just(event, KEY_ENTER) or LxRestShop._key_just(event, KEY_SPACE):
		_try_buy(); vp.set_input_as_handled()
	elif event.is_action_pressed("lx_ui_cancel") or event.is_action_pressed("lx_pause") or LxRestShop._key_just(event, KEY_ESCAPE):
		_close(); vp.set_input_as_handled()


func _try_buy() -> void:
	var sh: Array[Dictionary] = shelf()
	if _idx < 0 or _idx >= sh.size(): return
	var it: Dictionary = sh[_idx]
	_fb_idx = _idx # D10 HUDFLOW (round 6 A #9): this line belongs to this card; moving the focus drops it at once
	var short: int = price(it) - (Lx.state.shards if Lx.state != null else 0)
	var cost: int = price(it)
	var err: String = buy(it)
	if err.is_empty():
		_feedback_key = "DSHOP_BOUGHT"; _feedback_args = []; _feedback_col = "lime"; _feedback_t = 1.3
		_spark_i = _idx; _spark_t = 0.0 # the sparkle waits for the last flake to land (_tick_flakes)
		_start_flakes(_idx, cost)
		_sfx("heart_pickup" if str(it.get("kind", "")) == "heart" else "shop_buy")
		if Lx.events != null: Lx.events.save_requested.emit("upgrade")
		shop.emit_signal("upgrade_bought", str(it.get("upgrade", it.get("id", ""))), level(it))
		LxRewardCard.push_shop(it) # D10 HUDFLOW: named on a card once the shop closes
	else:
		_feedback_key = "DSHOP_OWNED" if err == "owned" else "DSHOP_NEED_FMT"; _feedback_args = [short]
		_feedback_col = "stone" if err == "owned" else "coral"; _feedback_t = 1.2
		_deny_i = _idx; _deny_t = 0.22
		_sfx("denied")


func _close() -> void:
	_sfx("menu_close"); shop.emit_signal("closed")


func _sfx(id: String) -> void:
	if Lx.audio != null: Lx.audio.play_sfx(id, Vector2.ZERO, false, true)


func draw() -> void:
	LxRestShopDemoDraw.draw_screen(shop, self, shelf(), info())


## What the screen draws this frame (also read by tests/luxel/demo_shop_capture.gd).
func info() -> Dictionary:
	return {"idx": _idx, "shards": shown_shards(), "flakes": flake_points(), "land_i": land_card(), "land_t": _land_t, "elapsed": _elapsed, "spark_i": _spark_i if _spark_t > 0.0 else -1,
		"spark_t": _spark_t, "deny_i": _deny_i if _deny_t > 0.0 else -1, "deny_t": _deny_t, "hover_leave": _hover_leave,
		"feedback": "" if _fb_idx != _idx else (LxStrings.fmt(_feedback_key, _feedback_args) if (_feedback_t > 0.0 and not _feedback_args.is_empty()) \
			else (LxStrings.text(_feedback_key) if _feedback_t > 0.0 else "")), "feedback_col": _feedback_col}
