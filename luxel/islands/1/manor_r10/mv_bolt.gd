class_name LxMvBolt
extends LxPhysPullRing
## The Velvet Vault (1:manor_r10a): one of the two drop-bolts of the vault door. A brass rod runs from the bolt's pull
## ring up into a keeper on its own door leaf (props.plate, world), so the two rings read as the door's two bolts, not
## as two chains (Marwan's play-test, photo 5: "is there two chains on purpose"). Pulled like any ring (throw + recall
## or zip, along `axis`): the rod slides out of its keeper and the keeper lights; the door (`target_id`, a switch_door
## that requires both bolts) opens when both are out. The rings hang one behind the other on the runner, so one recall
## up the runner drags through both: the lesson the shackle pins upstairs need.
## Props as pull_ring, plus `plate` [x, y] (where the rod enters the door).

var plate: Vector2 = Vector2.ZERO


func _toy_setup() -> void:
	super._toy_setup()
	var pv: Variant = props.get("plate", null)
	plate = Vector2(float((pv as Array)[0]), float((pv as Array)[1])) if pv is Array and (pv as Array).size() >= 2 \
			else origin_pos + Vector2(0.0, -14.0)


func is_drawn() -> bool:
	return _was_triggered or pull_dist >= dist * 0.85


## Art box for tests/luxel/demo_overlap_check: the keeper, the rod and the ring.
func get_draw_rect() -> Rect2:
	var top: Vector2 = (plate - pos).round()
	return Rect2(top + Vector2(-4.0, -3.0), Vector2(8.0, 6.0)).merge(Rect2(-7.0, -7.0, 14.0, 14.0)).merge(
			Rect2(Vector2(top.x - 1.0, top.y), Vector2(3.0, maxf(1.0, -top.y))))


func _draw() -> void:
	var c_void: Color = PAL["void"] as Color
	var drawn: bool = is_drawn()
	var red: bool = LxHudFx.flash_reduced()
	var keeper: Vector2 = (plate - pos).round()                  # moves away from the ring as it is pulled
	var rod_top: Vector2 = (plate - origin_pos).round()          # rigid with the ring
	# the keeper on the door leaf: iron while the bolt is shot, gold once it is drawn (that leaf is free)
	draw_rect(Rect2(keeper + Vector2(-4.0, -3.0), Vector2(8.0, 6.0)), c_void)
	draw_rect(Rect2(keeper + Vector2(-3.0, -2.0), Vector2(6.0, 4.0)), (PAL["gold"] if drawn else PAL["night"]) as Color)
	draw_rect(Rect2(keeper + Vector2(-1.0, -1.0), Vector2(2.0, 2.0)), (PAL["cream"] if drawn else c_void) as Color)
	# the rod: from the ring's eye up into (or, drawn, short of) the keeper
	var rod_a: Vector2 = Vector2(rod_top.x, rod_top.y)
	var rod_b: Vector2 = Vector2(0.0, -5.0)
	if rod_b.y > rod_a.y:
		draw_line(rod_a, rod_b, c_void, 4.0)
		draw_line(rod_a, rod_b, PAL["apricot"] as Color, 2.0)
		draw_line(rod_a + Vector2(-1.0, 0.0), rod_b + Vector2(-1.0, 0.0), PAL["gold"] as Color, 1.0)
	# the pull ring
	var body: Color = (PAL["cream"] if (_tug_fx_t > 0.0 or drawn) else PAL["gold"]) as Color
	draw_arc(Vector2(1.0, 2.0), 5.0, 0.0, TAU, 14, Color(c_void, 0.42), 3.0)
	draw_arc(Vector2.ZERO, 5.0, 0.0, TAU, 14, c_void, 5.0)
	draw_arc(Vector2.ZERO, 5.0, 0.0, TAU, 14, PAL["wine"] as Color, 3.0)
	draw_arc(Vector2.ZERO, 5.0, PI * 0.85, PI * 2.15, 12, PAL["apricot"] as Color, 2.0)
	draw_arc(Vector2.ZERO, 5.0, PI * 1.05, PI * 1.90, 10, body, 1.0)
	draw_rect(Rect2(Vector2(-3.0, -6.0), Vector2(3.0, 1.0)), PAL["cream"] as Color)
	# which way it draws: chevrons along the axis until it is out
	if not drawn:
		var hi: int = 0 if red else int(floorf(_clock * 4.0)) % 3
		var a: Vector2 = axis.normalized() if axis.length_squared() > 0.001 else Vector2.DOWN
		for ti: int in range(2):
			LxPhysDraw.draw_chevron(self, (a * (9.0 + float(ti) * 4.0)).round(), a,
					(PAL["cream"] if ti == hi else PAL["stone"]) as Color, c_void, 2.2)
	_draw_signal_pulses()
