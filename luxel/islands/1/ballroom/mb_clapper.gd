class_name LxMbClapper
extends LxInteractable
## The Stolen Clapper (1:manor_r11): the Belfry's clapper, the bell-magic the Chandelier was hung on. Hidden while the
## Chandelier lives; when it falls (`manor_cleared`) the clapper rolls out of the wreck to its rest spot under the
## ceiling rose and glows until Wick takes it (`manor_clapper`). The Twin Clapper Seal still reads `manor_cleared`.
## Shown, not just granted (Marwan, 2026-12-03): it pops OUT of the falling Chandelier, arcs clear of the wreck to open
## floor south of the rose (toward the way in), bounces and rests there glowing (LxRewardDrop); Wick takes it by walking
## onto it (or the prompt). A half lantern the fall paid pops out beside it. The clapper's pos moves to where it lands.
## Taking it shows where it goes (mb_clapper_vision.gd); the forecourt door sends a spark from Wick to its niche.

const SHEET: String = "res://luxel/art/props/manor_ballroom.json"
const FLAG: String = "manor_clapper"

var _sheet: LxSpriteSheet = null
var _shown: bool = false
var _roll_from: Vector2 = Vector2.ZERO
var _roll_t: float = 0.0
var rest_pos: Vector2 = Vector2.ZERO
var _drop: LxRewardDrop = null
var _half_drop: LxRewardDrop = null
var _sig: Vector2i = Vector2i.ZERO
var _sig_watch: float = 0.0
var _vision_t: float = 0.0
var _vision_wait: float = 0.0 # D11: how long the picture has waited for the cards (never more than 8 s)
var _won_here: float = -1.0 # D4J: seconds since she fell in this visit (the relight wave plays first)
const LIVE_WAIT_S: float = 0.9


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	_sheet = LxSpriteSheet.load_sheet(SHEET)
	radius = 16.0
	rest_pos = pos
	_sig = LxRewardDrop.heart_sig()
	_shown = _flag("manor_cleared") and not _flag(FLAG)
	active = _shown
	visible = _shown
	if _shown:
		_spawn_drop(pos, true)


## Where it lands: open floor ~48 px south of the rose (toward the ballroom's way in), clear of the wreck; the same spot
## on every visit.
func land_spot() -> Vector2:
	if props.has("land"):
		return LxMapFormat.to_vec2(props.get("land"), rest_pos + Vector2(0.0, 46.0))
	var av: Array[Vector2] = [rest_pos, rest_pos + Vector2(0.0, -8.0)]
	return LxRewardDrop.pick_land(region, rest_pos, rest_pos + Vector2(0.0, 160.0), av)


func _spawn_drop(from_pos: Vector2, landed: bool) -> void:
	if _drop != null and is_instance_valid(_drop):
		return
	var land: Vector2 = land_spot()
	if not landed: # fresh: between the wreck and Wick, in his view
		var av: Array[Vector2] = [from_pos, rest_pos]
		land = LxRewardDrop.boss_land(region, from_pos, av)
	pos = land
	position = land.round()
	_drop = LxRewardDrop.spawn(self, LxRewardDrop.Look.CLAPPER, from_pos + Vector2(0.0, -12.0), land, {"on_take": _take_drop, "landed": landed})


func _take_drop() -> void:
	if _shown and not _flag(FLAG):
		interact(Lx.player)


func _flag(f: String) -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get(f, false))


func tick(dt: float) -> void:
	super.tick(dt)
	if not _shown and not _flag("manor_cleared"):
		_sig = LxRewardDrop.heart_sig()
		_roll_from = _wreck_pos()
	if not _shown and _flag("manor_cleared") and not _flag(FLAG) and not _live_wait(dt):
		_shown = true
		active = true
		visible = true
		_emit_sfx("stone_break")
		_spawn_drop(_roll_from if _roll_from != Vector2.ZERO else rest_pos, false)
		_sig_watch = 1.2
	if _drop != null and is_instance_valid(_drop):
		_drop.tick(dt)
	if _vision_t > 0.0:
		_vision_t -= dt
		if not is_in_group(LxRewardCard.SOON_GROUP): add_to_group(LxRewardCard.SOON_GROUP) # the exits wait for it (D11)
		var rc: LxRewardCard = LxRewardCard.live()
		if _vision_t <= 0.0 and rc != null and rc.due() and _vision_wait < 8.0: # D11 UXBUGS item 1: its card names it first
			_vision_t = 0.05; _vision_wait += 0.05
		elif _vision_t <= 0.0:
			remove_from_group(LxRewardCard.SOON_GROUP)
			LxMbClapperVision.show_over(Lx.ui if (Lx.ui != null and Lx.ui is Node and is_instance_valid(Lx.ui)) else get_tree().root)
	if _half_drop != null and is_instance_valid(_half_drop):
		_half_drop.tick(dt)
	if _sig_watch > 0.0:
		_sig_watch -= dt
		if LxRewardDrop.heart_sig() != _sig and _half_drop == null:
			_sig_watch = 0.0
			var av: Array[Vector2] = [rest_pos, pos, _roll_from]
			var hl: Vector2 = LxRewardDrop.pick_land(region, pos, pos + Vector2(40.0, 0.0), av, 30.0) # beside the clapper
			_half_drop = LxRewardDrop.spawn(self, LxRewardDrop.Look.HALF_LANTERN, _roll_from + Vector2(0.0, -12.0), hl, {"on_take": _take_half})
	queue_redraw()


## Won in this visit: the clapper waits LIVE_WAIT_S so the room's relight wave (mb_relight.gd) reads first (and her
## death beat: its stone-break and pop come once she has gone, D11 DEATHWAIT). A reload
## after the win shows it at once (setup).
func _live_wait(dt: float) -> bool:
	if LxBossDeathBeat.running(): return true # D11 DEATHWAIT: her fall (its death beat) first, then the wave's LIVE_WAIT_S
	_won_here = maxf(0.0, _won_here) + dt
	return _won_here < LIVE_WAIT_S


## The half lantern was paid at the fall (LxBossHud's card); taking the drop is when it is seen.
func _take_half() -> void:
	_emit_sfx("ember_pickup")


func _wreck_pos() -> Vector2:
	if region != null and region.has_method("get_enemies"):
		for e: LxEnemyBrain in (region.call("get_enemies") as Array):
			if is_instance_valid(e) and e.kind == "chandelier":
				return e.pos
	return pos


func interact(_actor: Node = null) -> bool:
	if not _shown or _flag(FLAG): return false
	_roll_t = 0.0
	Lx.state.story_flags[FLAG] = true
	_emit_sfx("half_lantern_pickup")
	if Lx.events != null:
		Lx.events.narration_requested.emit("ISL1_MB_CLAPPER", "title", 3.2)
		Lx.events.save_requested.emit("boss")
	if is_instance_valid(Lx.player) and Lx.player.has_method("spawn_ring"):
		Lx.player.call("spawn_ring", pos, 4.0, 30.0, 0.5, PAL["gold"] as Color, 2.0)
	# where it goes, wordless: the Belfry door's east niche takes it (LxMbClapperVision), after the hold-up over Wick
	_vision_t = LxRewardDrop.HOLD_SECS if (_drop != null and is_instance_valid(_drop)) else 0.001
	_shown = false
	active = false
	if _drop != null and is_instance_valid(_drop):
		_drop.take() # held up over Wick (the drop keeps drawing while this node stops)
	return true


func get_interact_prompt() -> String:
	return "PROMPT_MB_CLAPPER" if (_shown and active) else ""


func save_state() -> Dictionary: return {}
func load_state(_d: Dictionary) -> void: pass
func get_light_pool() -> Vector4:
	if _drop != null and is_instance_valid(_drop) and _shown and not _drop.waiting():
		return Vector4(_drop.item_pos.x, _drop.item_pos.y - 6.0, 48.0, 1.05)
	return Vector4(pos.x, pos.y - 6.0, 44.0, 1.05) if _shown else Vector4.ZERO


func _draw() -> void:
	if not _shown or (_drop != null and is_instance_valid(_drop)): return
	var off: Vector2 = Vector2.ZERO
	var rot: float = 0.0
	if _roll_t > 0.0:
		var k: float = 1.0 - _roll_t / 0.9
		off = (_roll_from - pos) * (1.0 - k)
		off.y -= sin(k * PI) * 10.0
		rot = (1.0 - k) * 6.0
	off = off.round()
	var fred: bool = LxHudFx.flash_reduced()
	var glow: float = 0.0 if fred else (sin(_clock * 3.0) * 0.5 + 0.5)
	draw_rect(Rect2(off + Vector2(-7.0, 0.0), Vector2(14.0, 3.0)), Color(PAL["void"] as Color, 0.35))
	if absf(rot) < 0.3 and _sheet != null and _sheet.draw_prop(self, off, "stolen_clapper", 0.0):
		pass
	else:
		draw_set_transform(off + Vector2(0, -5), rot, Vector2.ONE)
		draw_rect(Rect2(Vector2(-1.0, -8.0), Vector2(2.0, 10.0)), PAL["gold"] as Color)
		draw_rect(Rect2(Vector2(-3.0, 2.0), Vector2(6.0, 4.0)), PAL["apricot"] as Color)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _roll_t <= 0.0:
		for i: int in range(4):
			var a: float = _clock * 1.2 + float(i) * TAU / 4.0
			var p: Vector2 = (off + Vector2(cos(a) * 9.0, -6.0 + sin(a) * 4.0)).round()
			draw_rect(Rect2(p, Vector2.ONE), Color(PAL["cream"] as Color, 0.5 + glow * 0.5))
