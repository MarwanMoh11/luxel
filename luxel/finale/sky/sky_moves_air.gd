extends RefCounted
## The finale Keeper's sky moves (LxSkyKeeper, mode "sky": above Bell Isle among the drifting rubble).
##   hurl    a chunk of the island flies up into his claw; a dotted line to Wick locks; he throws it. Shoot it in
##           flight and it shatters back into him (shrapnel: a real hit and a flinch); dodge it and it sails on
##   dive    he plunges into the cloud sea; a shadow hunts Wick, locks (cream), and he erupts there; then he hangs
##           in the air, open (the punish)
##   essence he wrings a drop of his own dark out of the night (FINALE3: no bells fall): its shadow on Wick's spot grows,
##           it lands with a splash and a ring of tar droplets rolls out (gaps to slip through), then a pool lingers
##   toll / toll_x / snuff / rush   shared with the ground (sky_moves.gd); toll_x = a whorl of his dark answers across
## Assist scales every tell.

const G := preload("res://luxel/finale/sky/sky_moves.gd")
const ChunkScript := preload("res://luxel/finale/sky/sky_chunk.gd")

const HURL_TELL: float = 0.9
const HURL_LOCK: float = 0.28
const HURL_SPEED: float = 175.0
const DIVE_SINK: float = 0.55
const DIVE_HUNT: float = 1.6
const DIVE_LOCK: float = 0.6
const DIVE_R: float = 26.0
const DIVE_HANG: float = 1.3
const ESSENCE_TELL: float = 1.35
const ESSENCE_R: float = 30.0


static func begin(k: LxSkyKeeper, pick: String) -> void:
	k.step_id = "tell"; k.mt = 0.0
	match pick:
		"hurl":
			k.body_anim = "volley_tell"
			k.emit("keeper_volley_tell")
			k.mv["n"] = 2 if k.phase2 else 1
			k.mv["thrown"] = 0
		"dive":
			k.emit("keeper_vault_tell")
			k.body_anim = "pounce_tell_p2"
		"essence":
			k.body_anim = "snuff_tell"
		_:
			G.begin(k, pick)
	k.body_t = 0.0


static func step(k: LxSkyKeeper, dt: float) -> void:
	match k.atk:
		"hurl": _hurl(k, dt)
		"dive": _dive(k, dt)
		"essence": _essence(k, dt)
		_: G.step(k, dt)


# ---- hurl ---------------------------------------------------------------------------------------------------

static func hand(k: LxSkyKeeper) -> Vector2:
	return k.pos + Vector2(10.0 * signf(cos(k.facing)) if absf(cos(k.facing)) > 0.2 else 10.0, -58.0 - k.lift)


static func _hurl(k: LxSkyKeeper, _dt: float) -> void:
	var wp: Vector2 = k.wpos()
	match k.step_id:
		"tell":
			k.body_t = minf(k.mt, 0.45)
			var lock_at: float = k.tell(HURL_TELL) - HURL_LOCK
			if k.mt < lock_at:
				k.facing = (wp - k.pos).angle()
				k.mv["aim"] = wp
			k.mv["chunk_rise"] = clampf(k.mt / (lock_at * 0.7), 0.0, 1.0)
			if k.mt >= k.tell(HURL_TELL):
				_throw(k)
				k.step_id = "commit"; k.mt = 0.0; k.state = LxEnemyBrain.State.COMMIT
				k.body_anim = "volley_commit"
		"commit":
			k.body_t = k.mt
			if k.mt >= 0.35 and k.chunks.is_empty():
				if int(k.mv["thrown"]) < int(k.mv["n"]):
					k.step_id = "tell"; k.mt = 0.0; k.state = LxEnemyBrain.State.TELL
					k.body_anim = "volley_tell"
					k.emit("keeper_volley_tell")
					k.tell_start = k.clock
				else:
					k.step_id = "recover"; k.mt = 0.0; k.state = LxEnemyBrain.State.RECOVER
					k.body_anim = "guard_p2"
		"recover":
			k.body_t = k.mt
			if k.mt >= 0.8:
				k.after_attack(0.4)


static func _throw(k: LxSkyKeeper) -> void:
	k.mv["thrown"] = int(k.mv["thrown"]) + 1
	k.mv["chunk_rise"] = 0.0
	var from: Vector2 = k.pos
	var aim: Vector2 = k.mv.get("aim", k.wpos()) as Vector2
	var c: LxEnemyBrain = ChunkScript.new() as LxEnemyBrain
	var id: String = "sky_chunk_%d" % int(k.clock * 100.0)
	c.setup({"kind": "sky_chunk", "id": id, "pos": [from.x, from.y], "shard_drop": 0}, null, k.world_ctx)
	c.set("keeper", k)
	c.set("vel", (aim - from).normalized() * HURL_SPEED)
	c.set("z", 58.0 + k.lift)
	c.set("aim", aim)
	c.set("lead", k.clock - k.tell_start)
	c.set("minimum", k.tell(HURL_TELL))
	k.chunks.append(c)
	LxSkyFinale.add_brain(k.world_ctx, c)
	k.emit("keeper_volley")


# ---- dive: under the clouds ---------------------------------------------------------------------------------

static func _dive(k: LxSkyKeeper, dt: float) -> void:
	match k.step_id:
		"tell":
			k.body_t = k.mt
			if k.mt >= k.tell(0.5):
				k.step_id = "sink"; k.mt = 0.0; k.state = LxEnemyBrain.State.COMMIT
				k.body_anim = "pounce_air_p2"
				k.mv["submerged"] = true
				k.emit("keeper_vault_air")
		"sink":
			k.lift = lerpf(k.lift, -60.0, clampf(k.mt / DIVE_SINK, 0.0, 1.0))
			k.mv["splash"] = k.mt
			if k.mt >= DIVE_SINK:
				k.step_id = "hunt"; k.mt = 0.0
				k.hidden_t = 99.0
				k.mv["disc"] = k.hazards.disc(k.wpos(), DIVE_R, k.tell(DIVE_HUNT) + k.tell(DIVE_LOCK), 2.0, "dive", true, k.tell(DIVE_LOCK))
		"hunt":
			var d: Dictionary = k.mv["disc"] as Dictionary
			k.pos = d["c"] as Vector2
			if bool(d["done"]):
				k.hidden_t = 0.0
				k.mv["submerged"] = false
				k.step_id = "erupt"; k.mt = 0.0
				k.body_anim = "vault_air"
				k.emit("keeper_vault_land")
				if Lx.events != null: Lx.events.shake_requested.emit(0.08)
				var w: LxWick = k.wick()
				if w != null:
					w.spawn_sparks(k.pos, Vector2.UP, 16, LxPalette.color("ice"), 40.0, 140.0, 0.5)
		"erupt":
			k.body_t = k.mt
			k.lift = lerpf(-30.0, 30.0, clampf(k.mt / 0.35, 0.0, 1.0))
			if k.mt >= 0.35:
				k.step_id = "recover"; k.mt = 0.0; k.state = LxEnemyBrain.State.RECOVER
				k.body_anim = "stagger_p2"
		"recover":
			k.body_t = k.mt
			k.lift = move_toward(k.lift, 12.0, 30.0 * dt)
			if k.mt >= DIVE_HANG:
				k.after_attack(0.4)


# ---- the falling dark essence (FINALE3: was a bell) ----------------------------------------------------------

static func _essence(k: LxSkyKeeper, _dt: float) -> void:
	match k.step_id:
		"tell":
			k.body_t = k.mt
			if not k.mv.has("disc"):
				var at: Vector2 = k.clamp_arena(k.wpos(), 24.0)
				k.mv["at"] = at
				k.mv["disc"] = k.hazards.disc(at, ESSENCE_R, k.tell(ESSENCE_TELL), 2.0, "essence")
				k.emit("keeper_cap_tell")
			var d: Dictionary = k.mv["disc"] as Dictionary
			k.mv["fall"] = clampf(float(d["t"]) / float(d["warn"]), 0.0, 1.0)
			if bool(d["done"]):
				k.step_id = "commit"; k.mt = 0.0; k.state = LxEnemyBrain.State.COMMIT
				k.body_anim = "snuff_hold_p2"
				var at2: Vector2 = k.mv["at"] as Vector2
				var rg: Dictionary = k.hazards.ring(at2, 100.0, G.gaps_for(k, 1, at2), 1.0, 220.0, ESSENCE_R + 2.0)
				rg["look"] = "tar"
				k.emit("keeper_vault_land"); k.emit("keeper_drink")
				if Lx.events != null: Lx.events.shake_requested.emit(0.12 if not LxHudFx.flash_reduced() else 0.06)
		"commit":
			k.body_t = k.mt
			k.mv["landed"] = k.mt
			if k.mt >= 0.6:
				k.step_id = "recover"; k.mt = 0.0; k.state = LxEnemyBrain.State.RECOVER
				k.body_anim = "guard_p2"
		"recover":
			k.body_t = k.mt
			k.mv["landed"] = 0.6 + k.mt
			if k.mt >= 0.8:
				k.after_attack(0.5)
