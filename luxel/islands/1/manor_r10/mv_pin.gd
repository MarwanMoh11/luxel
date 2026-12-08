class_name LxMvPin
extends LxPhysPullRing
## The Velvet Vault (1:manor_r10a): a drop-pin on one of the two shackles that anchor the Chandelier's chain across the
## ballroom stair. Pulled like any ring (throw + recall, or zip) along its axis. The chain (mv_chain.gd, the pin's
## `target_id`) decides what happens next: a pin pulled out on its own is slammed back home by the chain's weight
## (slam_back); pulled out together with its partner in one stroke of the lantern, both stay out (free_out).
## Props as pull_ring, plus `cut_flag` (default chandelier_chain_cut): once set, the pin loads already out, and
## `scrape` (px, default 0): a worn groove in the flags running from the pin the way it is drawn out, ending in a brass stud
## where a lantern thrown along the line still carries past both pins (the Ketsu's standing spot; compete WP5b).

var freed: bool = false
var scrape: float = 0.0
var _slam_t: float = 0.0


func _toy_setup() -> void:
	super._toy_setup()
	latch = true
	persist = false
	radius = 12.0
	scrape = maxf(0.0, float(props.get("scrape", 0.0)))
	freed = false
	_slam_t = 0.0
	var flag: String = str(props.get("cut_flag", "chandelier_chain_cut"))
	if Lx.state != null and bool(Lx.state.story_flags.get(flag, false)):
		free_out()


func on_lantern_pull(pull_dir: Vector2, source: String = "recall") -> void:
	if freed or _slam_t > 0.0:
		return
	super.on_lantern_pull(pull_dir, source)


## The chain's weight drives the pin home: no signal, the chain already knows.
func slam_back() -> void:
	if freed:
		return
	pull_dist = 0.0
	pos = origin_pos
	position = pos.round()
	_was_triggered = false
	powered = false
	_slam_t = 0.35
	_emit_sfx("crystal_clank")
	queue_redraw()


func free_out() -> void:
	freed = true
	pull_dist = dist
	pos = origin_pos + axis * dist
	position = pos.round()
	_was_triggered = true
	powered = true
	queue_redraw()


func tick(dt: float) -> void:
	super.tick(dt)
	if _slam_t > 0.0:
		_slam_t = maxf(0.0, _slam_t - dt)
		queue_redraw()


func get_interact_prompt() -> String:
	return "" if freed else super.get_interact_prompt()


func _draw() -> void:
	# the shackle's lug under the pin: a dark iron bow with a brass rim, rattling while the chain slams the pin home
	var jit: float = 0.0
	if _slam_t > 0.0 and LxHudFx.shake_enabled():
		jit = 1.0 if int(floorf(_slam_t * 30.0)) % 2 == 0 else -1.0
	var o: Vector2 = (origin_pos - pos).round() + Vector2(jit, 0.0)
	var c_void: Color = PAL["void"] as Color
	if scrape > 0.0:
		# the groove: dashes along the pull line (the way the pin is drawn out), then the brass stud
		var back: Vector2 = axis.normalized()
		var k: float = 9.0
		while k < scrape - 3.0:
			draw_rect(Rect2((o + back * k).round() + Vector2(0.0, 1.0), Vector2(2.0, 1.0)), PAL["dusk"] as Color)
			k += 5.0
		var stud: Vector2 = (o + back * scrape).round()
		draw_rect(Rect2(stud + Vector2(-2.0, -1.0), Vector2(4.0, 3.0)), c_void)
		draw_rect(Rect2(stud + Vector2(-1.0, 0.0), Vector2(2.0, 1.0)), PAL["apricot"] as Color)
		draw_rect(Rect2(stud + Vector2(-1.0, -1.0), Vector2(1.0, 1.0)), PAL["gold"] as Color)
	draw_rect(Rect2(o + Vector2(-6.0, -12.0), Vector2(12.0, 9.0)), c_void)
	draw_rect(Rect2(o + Vector2(-5.0, -11.0), Vector2(10.0, 7.0)), PAL["night"] as Color)
	draw_rect(Rect2(o + Vector2(-5.0, -11.0), Vector2(10.0, 1.0)), PAL["mauve"] as Color)
	draw_rect(Rect2(o + Vector2(-2.0, -9.0), Vector2(4.0, 4.0)), c_void if not freed else PAL["dusk"] as Color)
	super._draw()
