class_name LxShardDrops
extends CanvasLayer
## Every kill bursts shards out of the body (S1, 2026-12-03; Marwan: "very, very satisfying to collect, like a
## casino"). They arc, bounce, glint, then magnet to Wick and are collected with a chime that climbs the scale
## (LxShardAudio); the HUD counter rolls up one pickup at a time (it shows Lx.state.shards - pending()).
## The shards are CREDITED at the kill (saves, shop and bots never wait on the animation; nothing can be lost);
## the pieces are the visible part. Uncollected pieces fly home after AUTO_S, and all of them land at once when the
## room or region changes. Drawn on a world-following layer above the night (layer 6) so they glint in the dark.
## Entry points: drop(enemy, amount) from the brains' death; burst_at(pos, amount, tier) for any other reward.

signal piece_collected(value: int, tier: int)
signal burst_done(tier: int, total: int)

const LAYER: int = 6
const GRAVITY: float = 440.0
const MAGNET_DELAY: Array[float] = [0.42, 0.55, 0.9]
const STAGGER_S: float = 0.022        # jackpot pieces leave the pile one after another
const MAGNET_ACCEL: float = 1100.0
const MAGNET_MAX: float = 460.0
const WALK_PICK_R: float = 22.0       # walking over a landed piece takes it at once
const COLLECT_R: float = 6.0
const AUTO_S: float = 3.2             # whatever is still out flies home after this
const HARD_S: float = 5.0             # and is taken after this, whatever happens
const MAX_LIVE: int = 220

static var _inst: LxShardDrops = null
static var jackpot_seq: int = 0     # bumps when a jackpot's last piece lands (the HUD counter's flourish)

var _pieces: Array[Dictionary] = []
var _pending: int = 0
var _held: int = 0                    # credited, shown later (hold / release_held)
var _canvas: Node2D = null
var _audio: LxShardAudio = null
var _clock: float = 0.0
var _jackpot_left: int = 0            # pieces of the last jackpot still out (the counter flourish waits on it)
var _jackpot_total: int = 0
var _events: LxEventBus = null
var collected_total: int = 0          # for checks
var bursts: int = 0


## Shards still in the air (already in Lx.state.shards). The HUD subtracts this to roll the counter up.
static func pending() -> int:
	return _inst._pending if _inst != null and is_instance_valid(_inst) else 0


static func instance() -> LxShardDrops:
	if _inst != null and is_instance_valid(_inst): return _inst
	var host: Node = Lx.world if Lx.world != null and is_instance_valid(Lx.world) else null
	if host == null: return null
	_inst = LxShardDrops.new()
	_inst.name = "ShardDrops"
	host.add_child(_inst)
	return _inst


## Shards credited now but shown later (the Curfew Keeper's jackpot pops out as he finishes falling, keeper_death.gd):
## the HUD counter keeps them back until release_held(), then the burst (or shard_collected if Wick has left) rolls it up.
static func hold(total: int) -> void:
	var d: LxShardDrops = instance()
	if d != null and total > 0:
		d._held += total; d._pending += total


static func release_held(total: int) -> void:
	if _inst != null and is_instance_valid(_inst):
		var n: int = mini(total, _inst._held)
		_inst._held -= n; _inst._pending = maxi(0, _inst._pending - n)


## Called from LxEnemyBrain._die / LxBossBase._finalize_death in place of add_shards.
static func drop(enemy: Object, amount: int) -> void:
	if Lx.state == null: return
	var tier: int = LxShardValue.tier_of(enemy)
	var total: int = LxShardValue.payout(enemy, amount, tier)
	if total <= 0: return
	var at: Vector2 = enemy.get("pos") as Vector2 if enemy != null and is_instance_valid(enemy) else Vector2.ZERO
	if LxBossDeathBeat.defer_shards(enemy, at, total, tier): return # D11 DEATHWAIT: a boss's jackpot waits for its fall
	burst_at(at, total, tier)


## Credits `total` shards now and shows them as a burst of pickups at `at` (world position).
static func burst_at(at: Vector2, total: int, tier: int) -> void:
	if Lx.state == null or total <= 0: return
	Lx.state.shards = maxi(0, Lx.state.shards + total)
	var d: LxShardDrops = instance()
	if d == null:
		if Lx.events != null: Lx.events.shard_collected.emit(total)
		return
	d._spawn(at, total, tier)


func _ready() -> void:
	layer = LAYER
	follow_viewport_enabled = true
	_canvas = Node2D.new()
	_canvas.name = "Pieces"
	add_child(_canvas)
	_canvas.draw.connect(_draw_pieces)
	_audio = LxShardAudio.new()
	_audio.name = "ShardAudio"
	add_child(_audio)
	_bind_events()


func _exit_tree() -> void:
	_unbind_events()
	_pieces.clear(); _pending = 0
	if _inst == self: _inst = null


func _bind_events() -> void:
	_events = Lx.events
	if _events == null: return
	if not _events.region_entered.is_connected(_on_region_entered): _events.region_entered.connect(_on_region_entered)
	if not _events.room_changed.is_connected(_on_room_changed): _events.room_changed.connect(_on_room_changed)


func _unbind_events() -> void:
	if _events == null: return
	if _events.region_entered.is_connected(_on_region_entered): _events.region_entered.disconnect(_on_region_entered)
	if _events.room_changed.is_connected(_on_room_changed): _events.room_changed.disconnect(_on_room_changed)
	_events = null


func _on_region_entered(_i: int, _r: String) -> void: collect_all(false)
func _on_room_changed(_i: int, _r: String) -> void: collect_all(true)


## Takes every piece still out at once (leaving the room or region). `sound`: one chime for the lot.
func collect_all(sound: bool) -> void:
	if _pieces.is_empty(): return
	var best: int = 0; var sum: int = 0
	for p: Dictionary in _pieces:
		sum += int(p["v"]); best = maxi(best, int(p["t"]))
	_pieces.clear()
	_pending = _held; collected_total += sum
	if Lx.events != null: Lx.events.shard_collected.emit(sum)
	piece_collected.emit(sum, best)
	if _jackpot_left > 0:
		_jackpot_left = 0; burst_done.emit(LxShardValue.Tier.JACKPOT, _jackpot_total); jackpot_seq += 1
	if sound and _audio != null: _audio.pickup(best)
	_canvas.queue_redraw()


func live_count() -> int:
	return _pieces.size()


func _spawn(at: Vector2, total: int, tier: int) -> void:
	var vals: Array[Vector2i] = LxShardValue.split(total, tier)
	if _pieces.size() + vals.size() > MAX_LIVE:
		collect_all(false)  # never more than MAX_LIVE out: the oldest land at once
	bursts += 1
	var fred: bool = LxHudFx.flash_reduced()
	var big: bool = tier == LxShardValue.Tier.JACKPOT
	var n: int = vals.size()
	for i: int in n:
		var v: int = vals[i].x
		var pt: int = vals[i].y
		var ang: float = randf() * TAU
		var spd: float = randf_range(26.0, 58.0) if not big else randf_range(30.0, 105.0)
		var vz: float = randf_range(70.0, 120.0) if not big else randf_range(120.0, 215.0)
		if tier == LxShardValue.Tier.RICH: spd *= 1.15; vz *= 1.1
		_pieces.append({
			"p": at + Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0)), "v": v, "t": pt,
			"vel": Vector2.from_angle(ang) * spd, "z": 6.0 if big else 3.0, "vz": vz,
			"age": 0.0, "delay": MAGNET_DELAY[clampi(tier, 0, 2)] + (float(i) * STAGGER_S if big else randf() * 0.12),
			"mag": false, "ms": 0.0, "ph": randf() * TAU, "land": false,
		})
	_pending += total
	if big:
		_jackpot_left = n; _jackpot_total = total
	if _audio != null: _audio.spill(big)
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		var li: float = (1.25 if big else (0.75 if tier == LxShardValue.Tier.RICH else 0.45)) * (0.6 if fred else 1.0)
		LxDarknessLayer.active_instance.add_burst_light(at, 70.0 if big else 34.0, li, 0.9 if big else 0.4)
	_canvas.queue_redraw()


func _wick_pos() -> Variant:
	if Lx.player == null or not is_instance_valid(Lx.player) or not (Lx.player is Node2D): return null
	return (Lx.player as Node2D).global_position + Vector2(0.0, -6.0)


func _process(delta: float) -> void:
	if _pieces.is_empty(): return
	_clock += delta
	var wp_v: Variant = _wick_pos()
	var i: int = _pieces.size() - 1
	while i >= 0:
		var p: Dictionary = _pieces[i]
		var age: float = float(p["age"]) + delta
		p["age"] = age
		var pos: Vector2 = p["p"] as Vector2
		if not bool(p["mag"]):
			# arc and bounce on the ground plane (z is the height above it)
			var vz: float = float(p["vz"]) - GRAVITY * delta
			var z: float = float(p["z"]) + vz * delta
			if z <= 0.0:
				z = 0.0
				if absf(vz) > 34.0:
					vz = -vz * 0.42; p["vel"] = (p["vel"] as Vector2) * 0.62
				else:
					vz = 0.0; p["land"] = true
			p["z"] = z; p["vz"] = vz
			var vel: Vector2 = p["vel"] as Vector2
			if z <= 0.0: vel = vel.move_toward(Vector2.ZERO, 160.0 * delta)
			p["vel"] = vel
			pos += vel * delta
			var near: bool = wp_v != null and bool(p["land"]) and pos.distance_to(wp_v as Vector2) <= WALK_PICK_R
			if (age >= float(p["delay"]) or near or age >= AUTO_S) and wp_v != null:
				p["mag"] = true
		elif wp_v != null:
			var wp: Vector2 = wp_v as Vector2
			var ms: float = minf(MAGNET_MAX, float(p["ms"]) + MAGNET_ACCEL * delta)
			p["ms"] = ms
			var z2: float = maxf(0.0, float(p["z"]) - 40.0 * delta)
			p["z"] = z2
			var to: Vector2 = wp - pos
			var dist: float = to.length()
			if dist <= COLLECT_R + ms * delta:
				_collect(i); i -= 1; continue
			pos += to / dist * ms * delta
		if age >= HARD_S:
			p["p"] = pos; _collect(i); i -= 1; continue
		p["p"] = pos
		i -= 1
	_canvas.queue_redraw()


func _collect(i: int) -> void:
	var p: Dictionary = _pieces[i]
	_pieces.remove_at(i)
	var v: int = int(p["v"]); var t: int = int(p["t"])
	_pending = maxi(0, _pending - v); collected_total += v
	if Lx.events != null: Lx.events.shard_collected.emit(v)
	piece_collected.emit(v, t)
	if _audio != null: _audio.pickup(t)
	if _jackpot_left > 0:
		_jackpot_left -= 1
		if _jackpot_left == 0:
			burst_done.emit(LxShardValue.Tier.JACKPOT, _jackpot_total); jackpot_seq += 1
			if _audio != null: _audio.tally()


func _draw_pieces() -> void:
	var fred: bool = LxHudFx.flash_reduced()
	for p: Dictionary in _pieces:
		LxShardDraw.piece(_canvas, p, _clock, fred)
