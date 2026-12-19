extends Node2D
## The arcade's touch controls (iPhone/iPad, or desktop with `-- touch`), drawn on the host's layer in real-screen
## pixels over the 320x180 arcade. In a night: a floating move stick under the left thumb (LxArcade.touch_move,
## read by arcade_player.gd), a tap anywhere on the right half dashes, II pauses. On the cards and menus a tap is a
## click on the arcade screen under the finger (one tap takes a card, the STALL keeps its tap-to-select, tap again
## to buy), a vertical drag scrolls (up/down), and pills cover what only a key did: LEAVE after a night,
## BACK (and REFUND in the STALL) in the start menu's pages, BACK out of a banish.
## Every press goes through the game's own input words (arcade_game.gd handle_event), so its guards still hold.
## Hollow rings in palette colours, like the main game's touch controls (luxel/ui/touch_controls.gd).

const GAME := preload("res://luxel/arcade/arcade_game.gd")
const STICK_R := 20.0 # knob travel, view pixels
const DEAD := 3.0
const SCROLL_STEP := 10.0 # px of vertical drag per up/down
const TAP_SLOP := 6.0
const PILL := Vector2(44.0, 13.0)
## Input words -> the key the game already reads for them (arcade_input.gd).
const WORD_KEYS := {"dash": KEY_SPACE, "back": KEY_ESCAPE, "pause": KEY_P, "restart": KEY_R, "up": KEY_UP,
	"down": KEY_DOWN, "accept": KEY_ENTER}

var host: Node ## arcade_host.gd
## finger index -> {"kind": "move"|"tap"|"held"|pill word, "origin": Vector2, "pos": Vector2, "scroll": float, "moved": bool}
var _fingers := {}
var _dash_lit := 0.0


## True when the arcade should read fingers (a phone, or the last input was a touch).
static func touchy() -> bool:
	return OS.has_feature("mobile") or (Lx.input != null and Lx.input.is_touch())


func _ready() -> void:
	z_index = 10


func _game() -> Node:
	return host.get("game") if host != null else null


func _flow() -> int:
	var g := _game()
	return int(g.get("flow")) if g != null else -1


func _screen() -> Vector2:
	return LxView.size() if LxView.look else get_viewport().get_visible_rect().size


func _process(delta: float) -> void:
	_dash_lit = maxf(_dash_lit - delta, 0.0)
	if _flow() != GAME.Flow.PLAY:
		LxArcade.touch_move = Vector2.ZERO
	visible = touchy() and not (host != null and is_instance_valid(host) and bool(host.call("transitioning")))
	queue_redraw()


# ---- fingers ----

func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if _game() == null:
		return
	if host != null and is_instance_valid(host) and bool(host.call("transitioning")):
		return # the way in or out is playing (the host skips it on a press)
	if LxView.look:
		var p: Vector2 = event.get("position")
		var local: Vector2 = host.call("local_point", p, event)
		event = event.xformed_by(Transform2D(0.0, local - p))
	else:
		event = make_input_local(event)
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_down(t.index, t.position)
		else:
			_up(t.index)
	else:
		var d := event as InputEventScreenDrag
		if _fingers.has(d.index):
			_drag(d.index, d.position)
	get_viewport().set_input_as_handled()


func _down(idx: int, p: Vector2) -> void:
	var f := {"kind": "tap", "origin": p, "pos": p, "scroll": 0.0, "moved": false}
	_fingers[idx] = f
	for pill: Array in _pills():
		if (pill[1] as Rect2).grow(3.0).has_point(p):
			f["kind"] = "held"
			_word(str(pill[0]))
			return
	if _flow() != GAME.Flow.PLAY:
		return
	if _pause_pos().distance_to(p) <= 12.0:
		f["kind"] = "held"
		_word("pause")
	elif p.x < _screen().x * 0.5:
		f["kind"] = "move"
	else:
		f["kind"] = "held"
		_dash_lit = 0.25
		_word("dash")


func _drag(idx: int, p: Vector2) -> void:
	var f: Dictionary = _fingers[idx]
	f["pos"] = p
	if (p - (f["origin"] as Vector2)).length() > TAP_SLOP:
		f["moved"] = true
	if str(f["kind"]) == "move":
		_update_stick()
	elif str(f["kind"]) == "tap" and _flow() != GAME.Flow.PLAY:
		var dy: float = p.y - (f["origin"] as Vector2).y - float(f["scroll"])
		while absf(dy) >= SCROLL_STEP:
			var step := SCROLL_STEP * signf(dy)
			_word("up" if step > 0.0 else "down") # drag down = the list moves down = earlier rows
			f["scroll"] = float(f["scroll"]) + step
			dy -= step


func _up(idx: int) -> void:
	if not _fingers.has(idx):
		return
	var f: Dictionary = _fingers[idx]
	_fingers.erase(idx)
	if str(f["kind"]) == "move":
		_update_stick()
	elif str(f["kind"]) == "tap" and not bool(f["moved"]) and _flow() != GAME.Flow.PLAY:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		_game().call("handle_event", click, (f["pos"] as Vector2) - _origin())


func _update_stick() -> void:
	LxArcade.touch_move = Vector2.ZERO
	for f: Dictionary in _fingers.values():
		if str(f["kind"]) != "move":
			continue
		var v: Vector2 = (f["pos"] as Vector2) - (f["origin"] as Vector2)
		if v.length() > STICK_R: # the stick follows a thumb that runs past its rim
			f["origin"] = (f["pos"] as Vector2) - v.normalized() * STICK_R
			v = v.normalized() * STICK_R
		LxArcade.touch_move = Vector2.ZERO if v.length() < DEAD else v / STICK_R
		return


func _word(w: String) -> void:
	var k := InputEventKey.new()
	k.keycode = WORD_KEYS[w]
	k.pressed = true
	_game().call("handle_event", k, Vector2(-1.0, -1.0))


# ---- layout ----

func _origin() -> Vector2:
	return host.call("origin") if host != null and host.has_method("origin") else Vector2.ZERO


func _pause_pos() -> Vector2:
	return Vector2(_screen().x - LxView.safe_r - 11.0, LxView.safe_t + 15.0) # under the XP gauge


func _dash_pos() -> Vector2:
	var s := _screen()
	return Vector2(s.x - LxView.safe_r - 30.0, s.y - LxView.safe_b - 34.0)


## The pills showing now: [word, rect, label].
func _pills() -> Array:
	var g := _game()
	if g == null:
		return []
	var s := _screen()
	var bl := Rect2(Vector2(LxView.safe_l + 4.0, s.y - LxView.safe_b - PILL.y - 4.0), PILL)
	var br := Rect2(Vector2(s.x - LxView.safe_r - PILL.x - 4.0, s.y - LxView.safe_b - PILL.y - 4.0), PILL)
	match _flow():
		GAME.Flow.OVER:
			return [["back", bl, "LEAVE"]] # a night's end only leaves (ARCWALK)
		GAME.Flow.START:
			var pg = g.get("screens").call("page")
			if pg != null and pg.get("_sub") != null:
				var out := [["back", bl, "BACK"]]
				if pg.get("_sub") == pg.get("_stall"):
					var refund := br
					refund.position.x -= PILL.x + 7.0
					out.append(["restart", refund, "REFUND"])
				out.append(["dash", br, "PLAY"])
				return out
			return [["back", bl, "LEAVE"]] # always findable: the arcade is a machine you can walk away from
		GAME.Flow.PICK:
			var run = g.get("run")
			if run != null and run.get("picker") != null and bool(run.get("picker").get("banish_mode")):
				return [["back", bl, "BACK"]]
	return []


# ---- drawing ----

func _c(n: String) -> Color:
	return LxPalette.PAL[n]


func _ring(c: Vector2, r: float, col: Color) -> void:
	draw_arc(c.round(), r, 0.0, TAU, maxi(16, int(r * 1.6)), _c("night"), 3.0)
	draw_arc(c.round(), r, 0.0, TAU, maxi(16, int(r * 1.6)), col, 1.0)


func _draw() -> void:
	if not touchy():
		return
	for pill: Array in _pills():
		var r: Rect2 = pill[1]
		draw_rect(r, _c("night"))
		draw_rect(r, _c("gold"), false, 1.0)
		LxPixelFont.draw_centered(self, str(pill[2]), r.get_center().x, r.position.y + 4.0, _c("cream"))
	if _flow() != GAME.Flow.PLAY:
		return
	var pp := _pause_pos()
	_ring(pp, 8.0, _c("stone"))
	LxPixelFont.draw_centered(self, "II", pp.x, pp.y - 2.0, _c("cream"))
	var g := _game()
	var ready := 1.0
	var run = g.get("run")
	if run != null and run.get("player") != null:
		ready = float(run.get("player").call("dash_ready"))
	var dp := _dash_pos()
	var col := _c("cream") if _dash_lit > 0.0 else (_c("gold") if ready >= 1.0 else _c("dusk"))
	_ring(dp, 14.0, col)
	if ready < 1.0:
		draw_arc(dp.round(), 11.0, -PI * 0.5, -PI * 0.5 + TAU * ready, 24, _c("gold"), 1.0)
	LxPixelFont.draw_centered(self, "DASH", dp.x, dp.y - 2.0, col)
	if not _fingers.values().any(func(f: Dictionary) -> bool: return f["kind"] == "move"):
		var home := Vector2(LxView.safe_l + 32.0, _dash_pos().y)
		_ring(home, STICK_R, _c("stone"))
		LxPixelFont.draw_centered(self, "MOVE", home.x, home.y - 2.0, _c("cream"))
	for f: Dictionary in _fingers.values():
		if str(f["kind"]) != "move":
			continue
		var o: Vector2 = f["origin"]
		_ring(o, STICK_R, _c("stone"))
		_ring(o + LxArcade.touch_move * STICK_R, 6.0, _c("cream"))
