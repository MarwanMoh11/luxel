class_name LxHitReact
extends Node2D
## Hit feel on the struck foe, visuals only (no damage, HP, AI or tell numbers change).
## One child per foe, made on its first hit by LxEnemyBrain._emit_enemy_hit, so every foe and boss gets it
## whatever its own _draw does. Quiet since D4_W2 (Marwan 2026-12-04: "way more subtle"; "the squishing ... way too
## exaggerated"): a short white blink (0.035 s chip / 0.06 s heavy), a 1 px nudge along the hit, a slight lean and a
## faint warm fade on heavy blows only, never a squash or stretch, no hit-stop or shake of its own. This node draws
## one small glint at the contact (a spark on a heavy hit, a small ring and two chips on a kill) and on bosses the
## battle damage (static cracks, a wisp now and then) by HP thresholds. Blocked and glanced hits: nothing here (the
## rejection is LxDeflectFx), so shields still read as shields.
##
## Per-boss hooks (all optional, on the host brain; no edit here needed to add a boss):
## - own damage art: meta `has_damage_art` = true or a method `has_damage_art() -> bool`: no generic cracks or
##   sputter (its sheets show the damage); meta / method `damage_leaks` = true keeps the smoke and spark leaks;
##   meta `hit_flash_cap` (seconds) shortens the white flash and drops the bruise so the damage art shows between hits.
## - no damaged state (unkillable by design): meta / method `no_damage_state` = true: no cracks, smoke, falling chips,
##   embers or sputter; the flash and recoil stay. `no_hit_react` = true: nothing at all from here (the Curfew Keeper
##   swallows the light in luxel/enemies/curfew_keeper/keeper_swallow.gd).
## - own impact: `hit_impact(hr, contact, centre, dir, power, big, killed) -> bool`, called on a landed hit with
##   points in this node's space; it may call add_anim() (a drawn impact strip), add_bit() (a tumbling sprite chip),
##   add_part() / add_ring(). Return true to replace the generic star, ring, sparks and chips.

const PAL: Dictionary = LxPalette.PAL
const MAX_PARTS: int = 72
const NODE_NAME: StringName = &"LxHitReact"

static var _centre_cache: Dictionary = {}
static var _strip_cache: Dictionary = {} ## json path -> [Texture2D, meta Dictionary] for add_anim / add_bit

var host: LxEnemyBrain = null
var t: float = 99.0 ## seconds since the last landed reaction
var power: float = 0.0 ## 0.3 (bolt chip) .. 1.6 (heavy opener)
var dir: Vector2 = Vector2.RIGHT ## travel direction of the hit
var landed: bool = true ## false: blocked / glanced shiver only
var opened: bool = false
var killed: bool = false
var big_hit: bool = false ## heavy / opener / kill outside the rate limit: the only hits that move the body
var jolt: bool = false ## D4L BOLTFEEL: a first-contact bolt or a big hit on a regular foe: a held 2 px flinch
var flash_len: float = 0.0
var coral_len: float = 0.0
var _big_cd: float = 0.0 ## rate limit for the heavy extras (beam ticks, bolt streams)
var _flash_cd: float = 0.0
var _applied: Vector2 = Vector2.ZERO
var _last_set: Vector2 = Vector2.INF
var _base_scale: Vector2 = Vector2.ONE
var _base_rot: float = 0.0
var _base_mod: Color = Color.WHITE
var _touched: bool = false
var parts: Array[Dictionary] = []
var _smoke_cd: float = 0.0
var _spark_cd: float = 0.0
var _seed: int = 0
var _rng := RandomNumberGenerator.new() ## own stream: never moves the global RNG seeded runs rely on
var flinch_t: float = 99.0 ## D11 HITLAND: s since a boss's flinch inside its opening (LxHitLand)
var flinch_px: float = 0.0
var flinch_dir: Vector2 = Vector2.RIGHT
var flinches: int = 0 ## flinches shown (checks read it)
var flinch_only: bool = false ## the Curfew Keeper: only his drawn body moves (he swallows the light: no flash, no marks)


static func react(enemy: LxEnemyBrain, hit: Object, result: int) -> void:
	if enemy == null or hit == null or not is_instance_valid(enemy) or not enemy.is_inside_tree(): return
	enemy.set_meta(&"lx_hit_ms", Time.get_ticks_msec()) # LxTellFx.hp_bar shows the hp for a moment after a hit
	if _flag(enemy, &"no_hit_react"): # it shows hits its own way (the Curfew Keeper swallows the light)
		if LxHitLand.enabled() and LxHitLand.in_opening(enemy, result): # D11: but his body flinches in his recovery
			var kr: LxHitReact = _of(enemy)
			kr.flinch_only = true
			kr.flinch(hit, _hit_dir(enemy, hit))
		return
	_of(enemy).on_hit(hit, result)


static func _of(enemy: LxEnemyBrain) -> LxHitReact:
	var hr: LxHitReact = enemy.get_node_or_null(NodePath(String(NODE_NAME))) as LxHitReact
	if hr == null:
		hr = LxHitReact.new()
		hr.name = NODE_NAME
		hr.host = enemy
		enemy.add_child(hr)
	return hr


## The hit's travel direction (from its origin through the foe when it carries none).
static func _hit_dir(e: LxEnemyBrain, hit: Object) -> Vector2:
	var d_v: Variant = hit.get("dir")
	var d: Vector2 = (d_v as Vector2) if d_v is Vector2 else Vector2.ZERO
	if d.length_squared() < 0.001:
		var o_v: Variant = hit.get("origin")
		d = (e.pos - (o_v as Vector2)) if o_v is Vector2 else Vector2.from_angle(e.facing + PI)
	return d.normalized() if d.length_squared() > 0.001 else Vector2.RIGHT


## D11 HITLAND: a landed hit inside a boss's opening jolts its drawn body (LxHitLand.FLINCH_*), re-jolting at most
## every FLINCH_RETRIG s so a bolt stream reads as blows, never a buzz.
func flinch(hit: Object, d: Vector2) -> void:
	if flinch_t < LxHitLand.FLINCH_RETRIG:
		flinch_px = maxf(flinch_px, LxHitLand.flinch_px(hit))
		return
	flinch_t = 0.0
	flinch_px = LxHitLand.flinch_px(hit)
	flinch_dir = d
	flinches += 1
	_wake()


static func is_boss_like(e: LxEnemyBrain) -> bool:
	return e.is_boss or not e.boss_id.is_empty() or e.max_hp >= 20.0


## 0 = the generic battle damage, 1 = the foe's own damage art, 2 = no damaged state (see the header).
static func damage_mode(e: Object) -> int:
	if e == null:
		return 0
	if _flag(e, &"no_damage_state") or str(e.get("kind")) == "curfew_keeper":
		return 2
	return 1 if _flag(e, &"has_damage_art") else 0


static func _flag(e: Object, key: StringName) -> bool:
	if e.has_meta(key) and bool(e.get_meta(key)):
		return true
	return e.has_method(key) and bool(e.call(key))


func _ready() -> void:
	if host == null:
		host = get_parent() as LxEnemyBrain
	_seed = int(get_instance_id() % 9973)
	_rng.seed = _seed
	set_process(false)


func on_hit(hit: Object, result: int) -> void:
	if host == null:
		return
	var dmg: float = float(hit.get("damage")) if hit.get("damage") != null else 0.0
	dir = _hit_dir(host, hit)
	var heavy: bool = hit.has_method("is_heavy") and bool(hit.call("is_heavy"))
	var resisted: bool = hit.get("resisted") == true
	var boss: bool = is_boss_like(host)
	var fred: bool = LxHudFx.flash_reduced()
	var c: Vector2 = centre()
	var contact: Vector2 = ((hit.get_meta(&"lx_contact") as Vector2) - _base_pos()) if hit.has_meta(&"lx_contact") else c - dir * extent() * 0.7
	if result <= LxEnemyBrain.HitResult.BLOCKED or (result == LxEnemyBrain.HitResult.CHIPPED and resisted):
		# Held: the foe doesn't flinch at all (Hollow Knight); the rejection is drawn at the face by LxDeflectFx.
		return
	landed = true
	killed = result == LxEnemyBrain.HitResult.KILLED
	if boss and LxHitLand.enabled():
		if not host.has_meta(&"lx_rec_draws"): host.set_meta(&"lx_rec_draws", []) # what it drew: its death beat's last look
		if LxHitLand.in_opening(host, result): flinch(hit, dir)
		elif killed: LxBossDeathBeat.aim(host, dir)
	opened = result == LxEnemyBrain.HitResult.OPENED
	var big: bool = (heavy or opened or killed) and _big_cd <= 0.0
	var ref: float = 1.0 if boss else 0.6
	power = clampf(0.3 + dmg / maxf(0.05, ref) * 0.5, 0.3, 1.0)
	if big:
		power = clampf(power + 0.55, 0.9, 1.6)
		_big_cd = 0.22
	elif heavy:
		power = clampf(power + 0.2, 0.5, 1.0) # beam ticks and repeats inside the window stay small
	t = 0.0
	big_hit = big
	jolt = not boss and (big or hit.get_meta(&"lx_first_land", false) == true) and LxBoltFx.enabled()
	var weighty: bool = LxHitVisible.is_blow(hit, result) # D6 HITFEEL: throw, zip, recall, dash and back hits hit harder
	if LxHitVisible.on_landed(self, host, hit, result, heavy or opened, boss): # D4L round 3: 2-frame flash above the night + a shove
		jolt = false # a real shove: no drawn flinch on top
	# Quiet by design (D4_W2, Marwan 2026-12-04: "way more subtle"): a short white blink, a 1 px nudge, one small
	# mark. A flash at most every 0.09 s, so a bolt stream or a beam never strobes.
	if _flash_cd <= 0.0 or big:
		flash_len = (0.06 if big else 0.035) * (0.7 if fred else 1.0)
		_flash_cd = 0.09
		# A hit lights the foe up (Marwan, 2026-12-04: "almost as if I'm lighting up the enemies ... very subtle"): a
		# small, short pool of light at the contact, so a dark foe shows for an instant in the night. Nothing on the Keeper.
		if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
			LxDarknessLayer.active_instance.add_burst_light(_base_pos() + contact, (40.0 if weighty else 30.0) if big else 22.0, (0.50 if big else 0.34) * (0.7 if fred else 1.0), 0.20 if big else 0.14)
	else:
		flash_len = 0.0
	var cap: float = float(host.get_meta(&"hit_flash_cap", 9.0)) # a boss whose damage art must show between hits caps it
	flash_len = minf(flash_len, cap); coral_len = (0.05 if big else 0.0) * (0.0 if cap < 1.0 else 1.0) # a faint warm fade, heavy hits only
	var own: bool = host.has_method(&"hit_impact") and bool(host.call(&"hit_impact", self, contact, c, dir, power, big, killed))
	# D6 HITFEEL: a heavy blow from Wick's kit (not a bolt: its own star comes from LxBoltFx.impact) lands as the big
	# white-hot burst above the night, in place of the small glint under it.
	var slam: bool = big and not own and LxHitVisible.HEAVY_BLOWS.has(str(hit.get("source"))) and LxBoltFx.hitfeel()
	if slam:
		LxBoltFx.slam(host.global_position + contact, dir, killed, host)
	_spawn_contact(contact, c, big, boss, fred, own or slam)
	if big:
		_big_feel(contact, boss, fred)
	_wake()


func centre() -> Vector2:
	## Body centre in the host's local space (sprite body_centre minus its anchor, plus the host's air offset).
	var off: Vector2 = host._visual_offset()
	var key: String = host.kind
	if not _centre_cache.has(key):
		var cv: Vector2 = Vector2(0.0, -host.body_radius * 0.8) if host._sprite_sheet != null else Vector2.ZERO
		var hr: float = 0.0
		for p: String in ["res://luxel/art/enemies/%s.json" % key, "res://luxel/art/bosses/%s.json" % key]:
			if FileAccess.file_exists(p):
				var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
				if j is Dictionary and (j as Dictionary).has("body_centre"):
					var bc: Array = (j as Dictionary)["body_centre"] as Array
					var an: Array = (j as Dictionary).get("anchor", [0, 0]) as Array
					var bcv := Vector2(float(bc[0]), float(bc[1]))
					var anv := Vector2(float(an[0]), float(an[1]))
					cv = bcv if (bcv.y < 0.0 or (is_zero_approx(bcv.x) and anv.x > 0.0)) else bcv - anv
					hr = float((j as Dictionary).get("hit_radius", 0.0))
				break
		_centre_cache[key] = [cv, hr]
	return off + ((_centre_cache[key] as Array)[0] as Vector2) * host._sprite_scale.y


## A hit that turned out resisted (known after take_hit): no hurt flash, bruise or fresh debris; the foe barely moves.
func soften() -> void:
	flash_len = 0.0; coral_len = 0.0; power = minf(power, 0.15); landed = false
	parts = parts.filter(func(q: Dictionary) -> bool: return float(q["life"]) < float(q["max"]) - 0.0001)


func extent() -> float:
	centre()
	var hr: float = float((_centre_cache[host.kind] as Array)[1]) * host._sprite_scale.y
	return maxf(host.body_radius, hr) * (1.15 if is_boss_like(host) else 1.0)


func _wake() -> void:
	if not _touched:
		_base_scale = host.scale; _base_rot = host.rotation; _base_mod = host.self_modulate
		_touched = true
	set_process(true)


func _spawn_contact(contact: Vector2, c: Vector2, big: bool, boss: bool, fred: bool, own: bool = false) -> void:
	## One small mark per hit (Minishoot' / Hollow Knight): a 1 px four-point glint at the contact. A heavy hit gets
	## a slightly bigger glint and one spark through the body; a kill a small coral ring and two chips. No dust, no
	## chip showers, no rings on ordinary hits.
	if own: # the boss drew its own impact: only the kill ring
		if killed:
			_add_ring(c, 2.0, 9.0, 0.12, PAL["coral"] as Color, 1.0)
		return
	small_mark(contact, big or killed, fred)
	if killed:
		_add_ring(c, 2.0, 9.0, 0.12, PAL["coral"] as Color, 1.0)
		var chip_cols: Array[Color] = [PAL["night"] as Color, PAL["mauve"] as Color]
		if boss:
			chip_cols = [PAL["dusk"] as Color, PAL["stone"] as Color]
		for i: int in range(2):
			var cv: Vector2 = dir.rotated(_rng.randf_range(-1.0, 1.0)) * _rng.randf_range(20.0, 45.0)
			var part: Dictionary = _add_part("chip", Vector2(c.x + _rng.randf_range(-2.0, 2.0), _rng.randf_range(-1.0, 2.0)), cv, _rng.randf_range(0.35, 0.5), chip_cols[i], 1.0, 0.0)
			if not part.is_empty():
				part["z"] = maxf(2.0, -c.y); part["vz"] = _rng.randf_range(20.0, 45.0)
	elif big:
		_add_part("spark", c + dir * 2.0, dir.rotated(_rng.randf_range(-0.4, 0.4)) * _rng.randf_range(60.0, 90.0), 0.12, PAL["ice"] as Color, 1.0, 0.0) # D6: impacts never the bolt's gold


## The standard hit mark at `contact` (this node's space): public so a boss's own impact hook can use it for its
## light hits and keep its drawn impact strip for the heavy ones.
func small_mark(contact: Vector2, heavier: bool, fred: bool = false) -> void:
	_add_part("star", contact, Vector2.ZERO, 0.06 if heavier else 0.045, (PAL["ice"] if fred else PAL["cream"]) as Color, 3.0 if heavier else 2.0, 0.0)


func _big_feel(contact: Vector2, boss: bool, fred: bool) -> void:
	## No extra hit-stop or shake here (the player's own hit-stop and kick already mark the blow): a small camera
	## nudge on a boss opener or kill, and a small, short light so a heavy hit still reads in a dark room.
	var world_pt: Vector2 = host.global_position + contact
	if boss and (opened or killed) and Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("add_kick"):
		Lx.camera.call("add_kick", dir, 0.8)
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.add_burst_light(world_pt, 16.0 if boss else 12.0, 0.4 if fred else 0.6, 0.10)


func _add_ring(p: Vector2, r0: float, r1: float, life: float, col: Color, w: float) -> void:
	var part: Dictionary = _add_part("ring", p, Vector2.ZERO, life, col, w, 0.0)
	if not part.is_empty():
		part["r0"] = r0; part["r1"] = r1


func _add_part(kind: String, p: Vector2, v: Vector2, life: float, col: Color, sz: float, drag: float) -> Dictionary:
	if parts.size() >= MAX_PARTS:
		parts.pop_front()
	# Particles live in the host's resting frame at spawn (world-fixed: they don't ride the host's knockback).
	var base: Vector2 = _base_pos()
	var d: Dictionary = {"k": kind, "p": p + base, "v": v, "life": life, "max": life, "col": col, "sz": sz, "drag": drag, "z": 0.0, "vz": 0.0}
	parts.append(d)
	return d


## Public for the per-boss hooks (see the header).
func add_part(kind: String, p: Vector2, v: Vector2, life: float, col: Color, sz: float) -> Dictionary:
	return _add_part(kind, p, v, life, col, sz, 0.0)


func add_ring(p: Vector2, r0: float, r1: float, life: float, col: Color, w: float) -> void:
	_add_ring(p, r0, r1, life, col, w)


static func _strip(json_path: String) -> Array:
	if not _strip_cache.has(json_path):
		var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path)) if FileAccess.file_exists(json_path) else null
		var tex: Texture2D = null
		if meta is Dictionary:
			tex = load(json_path.get_base_dir().path_join(str((meta as Dictionary).get("sheet", "")))) as Texture2D
		_strip_cache[json_path] = [tex, meta if meta is Dictionary else {}]
	return _strip_cache[json_path] as Array


## A drawn impact strip (row 0 of a sheet made by tools/epic/creatures/boss_impacts.py) played once at `p`.
## It is drawn bursting toward +x; `flip` mirrors it so it bursts toward -x. Reduced flashes skip its flash frame.
func add_anim(json_path: String, p: Vector2, flip: bool) -> void:
	var st: Array = _strip(json_path)
	if st[0] == null:
		return
	var m: Dictionary = st[1] as Dictionary
	var ms: Array = m.get("ms", []) as Array
	var total: float = 0.0
	for v: Variant in ms:
		total += float(v) / 1000.0
	var q: Dictionary = _add_part("strip", p, Vector2.ZERO, total, Color.WHITE, 1.0, 0.0)
	q["tex"] = st[0]; q["meta"] = m; q["flip"] = flip; q["skip0"] = LxHudFx.flash_reduced()


## A loose bit (row 1 cell `idx` of the same sheet) thrown as a chip that arcs, bounces and tumbles.
func add_bit(json_path: String, idx: int, p: Vector2, v: Vector2, lift: float, vz: float, life: float) -> void:
	var st: Array = _strip(json_path)
	if st[0] == null:
		return
	var q: Dictionary = _add_part("chip", p, v, life, Color.WHITE, 1.0, 0.0)
	q["tex"] = st[0]; q["bits"] = (st[1] as Dictionary).get("bits", {}); q["bit"] = idx
	q["z"] = lift; q["vz"] = vz


func _base_pos() -> Vector2:
	if host == null:
		return Vector2.ZERO
	return host.position - _applied if host.position == _last_set else host.position


func _shake_mul() -> float:
	var s: float = 1.0
	if Lx.save != null:
		s = clampf(float(Lx.save.settings.get("screen_shake", 1.0)), 0.0, 1.0)
	return s * (0.5 if LxHudFx.flash_reduced() else 1.0)


func _process(delta: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	var dt: float = minf(delta, 0.05)
	t += dt
	_big_cd = maxf(0.0, _big_cd - dt)
	flinch_t += dt
	_flash_cd = maxf(0.0, _flash_cd - dt)
	var alive: bool = host.state != LxEnemyBrain.State.DEAD and host.hp > 0.001
	var body_live: bool = alive and _apply_body()
	if not alive and _touched:
		_restore()
	_tick_parts(dt)
	var dmg_stage: int = _damage_stage() if alive and host.visible else 0
	if dmg_stage > 0 and (damage_mode(host) == 0 or _flag(host, &"damage_leaks")):
		_leak(dt, dmg_stage)
	queue_redraw()
	if not body_live and parts.is_empty() and dmg_stage == 0:
		set_process(false)


func _apply_body() -> bool:
	## Drives the host's own transform and tint; returns true while the reaction still runs.
	var boss: bool = is_boss_like(host)
	var fred: bool = LxHudFx.flash_reduced()
	var telling: bool = _telling()
	var sm: float = _shake_mul()
	var off := Vector2.ZERO
	var rot: float = 0.0
	var sc := Vector2.ONE
	var mod: Color = Color.WHITE
	var running: bool = t < 0.2
	if flinch_only:
		running = false
	elif landed and running:
		# A 1 px nudge along the hit that springs back (none on a boss's chip hits), a slight lean on a heavy blow,
		# never a squash or stretch. Nothing moves while the foe tells or commits.
		var nudge: float = 2.0 * sm if jolt else ((1.0 if boss else 1.5) if big_hit else (0.0 if boss else 1.0)) * sm
		if flinch_t < LxHitLand.FLINCH_S: nudge = 0.0 # D11: the opening's flinch (below) replaces the quiet nudge
		if nudge > 0.0 and not telling: # D4L: a jolt snaps out in a frame and holds ~4 frames, so the flinch is seen at 1x
			var rec: float = (minf(1.0, t / 0.017) if t < 0.07 else exp(-(t - 0.07) * 18.0)) if jolt else ((t / 0.025) if t < 0.025 else exp(-(t - 0.025) * 18.0))
			off += dir * nudge * rec
		if big_hit and not telling and not boss: # no squash at all (Marwan 2026-12-04: "the squishing ... way too exaggerated")
			var lean: float = 0.03 * signf(dir.x if absf(dir.x) > 0.15 else 0.4)
			rot = lean * (1.0 - exp(-t * 60.0)) * exp(-t * (8.0 if opened else 14.0))
		# White blink (an overbright modulate clips the sprite to white; its night outline stays darker), then on a
		# heavy hit a faint warm fade. Reduced flashes: a soft gold lift instead of the white.
		if t < flash_len:
			# A warm lift, not a white clip: the foe looks lit by the lantern's light for an instant (was 2.6 / 4.0 white).
			var k: float = (1.3 if fred else (1.5 if telling else (1.9 if not big_hit else 2.5)))
			mod = Color(k, k * 0.90, k * 0.66, 1.0)
		elif t < flash_len + coral_len:
			var u: float = 1.0 - (t - flash_len) / maxf(0.01, coral_len)
			mod = Color.WHITE.lerp((PAL["coral"] as Color).lerp(Color.WHITE, 0.3), 0.3 * u * (0.6 if fred else 1.0))
	else:
		running = false
	if flinch_t < LxHitLand.FLINCH_S and alive_body() and not telling: # D11 HITLAND: snaps out in a frame, holds, settles
		var fk: float = 1.0 if flinch_t < LxHitLand.FLINCH_HOLD else 1.0 - (flinch_t - LxHitLand.FLINCH_HOLD) / (LxHitLand.FLINCH_S - LxHitLand.FLINCH_HOLD)
		off += flinch_dir * flinch_px * clampf(fk, 0.0, 1.0) * maxf(sm, 0.5)
		running = true
	off = off.round()
	var base: Vector2 = _base_pos()
	host.position = base + off
	_applied = off
	_last_set = host.position
	LxInterpDraw.draw_offset(host, base) # big screens A2: the flinch is this frame's look only; LxInterp keeps blending the foe
	if not flinch_only:
		host.rotation = _base_rot + rot
		host.scale = Vector2(_base_scale.x * sc.x, _base_scale.y * sc.y)
		host.self_modulate = Color(_base_mod.r * mod.r, _base_mod.g * mod.g, _base_mod.b * mod.b, _base_mod.a)
	# Keep this node in the host's resting frame so particles don't ride the squash and lean.
	transform = host.transform.affine_inverse() * Transform2D(0.0, base)
	if not running:
		_restore()
		if not flinch_only: host.self_modulate = Color(_base_mod.r * mod.r, _base_mod.g * mod.g, _base_mod.b * mod.b, _base_mod.a)
	return running


func alive_body() -> bool:
	return host.state != LxEnemyBrain.State.DEAD and host.hp > 0.001


func _telling() -> bool:
	## Mid-attack (tell or commit): no lean, no recoil, no full white, so the warning it draws stays where it is.
	if host is LxBossBase:
		var bs: int = (host as LxBossBase).boss_state
		if bs == LxBossBase.BossState.TELL or bs == LxBossBase.BossState.COMMIT:
			return true
	return host.state == LxEnemyBrain.State.TELL or host.state == LxEnemyBrain.State.COMMIT


func _restore() -> void:
	if host == null or not _touched:
		return
	var base: Vector2 = _base_pos()
	host.position = base
	_applied = Vector2.ZERO
	_last_set = Vector2.INF
	if not flinch_only:
		host.rotation = _base_rot
		host.scale = _base_scale
		host.self_modulate = _base_mod
	transform = host.transform.affine_inverse() * Transform2D(0.0, base)


func _tick_parts(dt: float) -> void:
	var i: int = parts.size() - 1
	while i >= 0:
		var q: Dictionary = parts[i]
		q["life"] = float(q["life"]) - dt
		if float(q["life"]) <= 0.0:
			parts.remove_at(i)
			i -= 1
			continue
		var k: String = str(q["k"])
		var v: Vector2 = q["v"] as Vector2
		q["p"] = (q["p"] as Vector2) + v * dt
		if k == "chip":
			var z: float = float(q["z"]) + float(q["vz"]) * dt
			var vz: float = float(q["vz"]) - 260.0 * dt
			if z <= 0.0:
				z = 0.0
				vz = absf(vz) * 0.35 if absf(vz) > 22.0 else 0.0
				v *= 0.55
			q["z"] = z; q["vz"] = vz
			q["v"] = v * (1.0 - 1.5 * dt)
		elif k == "spark":
			q["v"] = v * (1.0 - 5.0 * dt)
		elif k == "dust":
			q["v"] = v * (1.0 - 4.0 * dt)
		elif k == "smoke" or k == "ember":
			q["v"] = v * (1.0 - 0.8 * dt)
		i -= 1


func _damage_stage() -> int:
	if not is_boss_like(host) or host.max_hp <= 0.01 or damage_mode(host) == 2:
		return 0
	var r: float = host.hp / host.max_hp
	return 3 if r <= 0.25 else (2 if r <= 0.5 else (1 if r <= 0.75 else 0))


func _leak(dt: float, stage: int) -> void:
	## A worn boss leaks now and then, never a constant stream: one thin wisp from a crack every ~1.5 s from half
	## HP, and near the end a single spark pop every ~2.5 s. No falling chips, no ember rain, no sputter.
	var fred: bool = LxHudFx.flash_reduced()
	_smoke_cd -= dt
	_spark_cd -= dt
	if stage < 2:
		return
	var c: Vector2 = centre()
	var e: float = extent()
	if _smoke_cd <= 0.0:
		_smoke_cd = (1.7 if stage == 2 else 1.2) + _rng.randf_range(0.0, 0.4)
		var cp: Vector2 = c + _crack_spot(_rng.randi() % 4, e)
		_add_part("smoke", cp, Vector2(_rng.randf_range(-4.0, 4.0), _rng.randf_range(-14.0, -8.0)), _rng.randf_range(0.6, 0.8), PAL["stone"] as Color, 1.0, 0.0)
	if stage >= 3 and _spark_cd <= 0.0:
		_spark_cd = 2.5 * (1.5 if fred else 1.0)
		var sp: Vector2 = c + _crack_spot(_rng.randi() % 4, e)
		_add_part("spark", sp, Vector2.from_angle(_rng.randf_range(-PI, 0.0)) * _rng.randf_range(25.0, 45.0), 0.14, PAL["apricot"] as Color, 1.0, 0.0)


func _crack_spot(i: int, e: float) -> Vector2:
	# Four fixed places on the body, picked once per foe from its id.
	var a: float = float((_seed * (i + 3) * 37) % 628) / 100.0
	var rr: float = e * (0.35 + 0.12 * float((_seed + i * 11) % 4))
	var v := Vector2(cos(a) * rr, sin(a) * rr * 0.9)
	if cos(host.facing) < 0.0:
		v.x = -v.x
	return v


func _draw() -> void:
	LxHitReactDraw.draw(self)
