extends LxInteractable
## The old switch on Bell Isle's lost islet (1:overworld, below the south-west cliff, at the lip beside the dash
## ledge's ember chest: a dash or a zip across the gap; nothing points to it). A brass lever on a mossy plinth with a cold lamp. Pulled (or shot), it throws with a
## clack, the lamp catches, a ring and a fountain of luxels go up, LUXEL ARCADE is unlocked for good (LxArcade, not
## the slot), and from then on the switch offers PLAY ARCADE: the arcade opens over the island and leaving it puts
## Wick back here.

const THROW_TIME := 0.18 # s the lever takes to throw
const REWARD_TIME := 2.4 # s of the reward moment (the ring, the luxels, the words over the plinth)
const OFFER_AT := 1.6 # s into it the PLAY ARCADE prompt shows
const RING_TIME := 0.9
const LUXELS := 14

var on := false ## the arcade is unlocked (the lever is down, the lamp lit)
var _throw := 0.0 # 0 = lever up .. 1 = down
var _reward := -1.0 # s into the reward moment (-1 = none)
var _bits: Array[Dictionary] = [] # the luxel fountain: {p, v, c}


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "arcade_switch"
	radius = 6.0
	on = LxArcade.unlocked()
	_throw = 1.0 if on else 0.0


func get_interact_prompt() -> String:
	if _reward >= 0.0 and _reward < OFFER_AT:
		return ""
	if on:
		return "ARCADE_PROMPT_PLAY" if LxArcade.available() else ""
	return "ARCADE_PROMPT_PULL"


func get_draw_rect() -> Rect2:
	return Rect2(-5.0, -16.0, 10.0, 17.0)


func interact(_actor: Node = null) -> bool:
	if not active:
		return false
	if not on:
		_flip()
		return true
	if (_reward >= 0.0 and _reward < OFFER_AT) or not LxArcade.available():
		return false
	LxArcade.launch("island")
	return true


## A bolt or the thrown lantern throws it too (a curious shot is as good as a hand).
func on_hit(hit: LxHit) -> bool:
	if hit == null or not active or on:
		return false
	if hit.source in ["bolt", "prism_bolt", "throw", "recall", "beam"]:
		_flip()
		return true
	return false


func save_state() -> Dictionary:
	return {"active": active}


func _flip() -> void:
	on = true
	var first := LxArcade.unlock()
	_reward = 0.0
	_bits.clear()
	for i in LUXELS:
		var a := -PI * 0.5 + randf_range(-0.9, 0.9)
		_bits.append({"p": Vector2(0, -12), "v": Vector2.from_angle(a) * randf_range(30.0, 70.0),
			"c": ["gold", "cream", "apricot", "lime"][i % 4]})
	_emit_sfx("switch_eye")
	_emit_sfx("shrine_claimed")
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.35)
		Lx.events.hitstop_requested.emit(0.08)
		if first:
			Lx.events.narration_requested.emit("ARCADE_UNLOCKED", "title", 3.0)
	queue_redraw()


func tick(dt: float) -> void:
	super.tick(dt)
	if on and _throw < 1.0:
		_throw = minf(1.0, _throw + dt / THROW_TIME)
	if _reward >= 0.0:
		_reward += dt
		for b: Dictionary in _bits:
			b["v"] = (b["v"] as Vector2) + Vector2(0, 70.0) * dt
			b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2) * dt
		if _reward >= REWARD_TIME:
			_reward = -1.0
			_bits.clear()
	queue_redraw()


func _draw() -> void:
	_draw_ground_shadow(5.0, 2.0)
	var c := PAL
	# the plinth: an old mossy stone block
	draw_rect(Rect2(-4, -6, 8, 7), c["mauve"])
	draw_rect(Rect2(-4, -6, 8, 1), c["stone"])
	draw_rect(Rect2(-4, 0, 8, 1), c["night"])
	draw_rect(Rect2(-4, -6, 1, 7), c["dusk"])
	draw_rect(Rect2(-3, -2, 2, 1), c["jade"])
	draw_rect(Rect2(1, -4, 2, 1), c["jade"])
	# the slot and the lever (up = off, down = on)
	draw_rect(Rect2(0, -8, 2, 2), c["night"])
	var ang := lerpf(-1.2, 0.35, _throw)
	var tip := Vector2(1, -7) + Vector2.from_angle(ang - PI * 0.5) * 7.0
	draw_line(Vector2(1, -7), tip.round(), c["apricot"], 1.0)
	draw_rect(Rect2(tip.round() - Vector2(1, 1), Vector2(2, 2)), c["coral"] if on else c["wine"])
	# the cold lamp on the plinth's corner, lit once the switch is on
	var lamp := Vector2(-3, -11)
	draw_rect(Rect2(lamp + Vector2(-1, 0), Vector2(3, 5)), c["night"])
	if on:
		var flick := 1.0 if int(_clock * 6.0) % 3 != 0 else 0.0
		draw_rect(Rect2(lamp + Vector2(0, 1), Vector2(1, 3)), c["gold"])
		draw_rect(Rect2(lamp + Vector2(-1, -1 - flick), Vector2(3, 1)), c["apricot"])
	else:
		draw_rect(Rect2(lamp + Vector2(0, 1), Vector2(1, 3)), c["dusk"])
	if _reward >= 0.0:
		_draw_reward(c)


func _draw_reward(c: Dictionary) -> void:
	var u := _reward / RING_TIME
	if u < 1.0:
		var r := 4.0 + u * 34.0
		draw_arc(Vector2(0, -6), r, 0.0, TAU, 28, c["gold"] if u < 0.5 else c["apricot"], 1.0)
	for b: Dictionary in _bits:
		draw_rect(Rect2((b["p"] as Vector2).round(), Vector2(2, 2)), c[str(b["c"])])
	var f := clampf(minf(_reward * 3.0, (REWARD_TIME - _reward) * 2.0), 0.0, 1.0)
	if f > 0.0:
		LxPixelFont.draw_faded(self, LxStrings.text("ARCADE_WORD"), Vector2(0, -32), f, "gold", 1,
			HORIZONTAL_ALIGNMENT_CENTER)
