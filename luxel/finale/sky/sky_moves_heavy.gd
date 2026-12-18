extends RefCounted
## FINALE3 KEEPFIGHT: the ground moves that make the Hollow fight a fight (Marwan: "the keeper needs to attack more and
## spawn minions and be more dangerous right now its just shoot him sim"). LxSkyKeeper, mode "ground" (and summon in
## the sky). Each move: a tell that paints exactly where it will hurt from its first frame, a commit, a recover that is
## the punish window. Assist scales every tell (LxSkyKeeper.tell).
##   leap    he crouches (vault_tell), a shadow follows Wick and locks (cream), he vaults (vault_air) and smashes down
##           on it (vault_land): 2 hearts inside the shadow, then a shockwave ring with two gaps rolls out; he kneels
##           to pull himself up (vault_recover): the longest opening he gives
##   sweep   Wick too close: the snuffer pole swings round his front (sweep_tell -> sweep_commit), a wedge painted
##           from the first frame; step back or dash through behind him
##   summon  he lifts his bell and tolls it (toll_tell -> toll_commit): his brood rise out of pools of his tar on
##           Wick's flanks (sky_brood_call.gd); while he rings he is open

const LEAP_TELL: float = 1.05     # crouch 0.45 s + the vault; the shadow locks LEAP_LOCK before he lands
const LEAP_CROUCH: float = 0.45
const LEAP_LOCK: float = 0.38
const LEAP_R: float = 24.0
const LEAP_RECOVER: float = 1.25
const LEAP_HIGH: float = 46.0
const SWEEP_TELL: float = 0.62
const SWEEP_R: float = 62.0
const SWEEP_HALF: float = 1.15
const SWEEP_RECOVER: float = 0.85
const SUMMON_TELL: float = 0.75
const SUMMON_RECOVER: float = 1.1
const NAMES: Array[String] = ["leap", "sweep", "summon"]


static func begin(k: LxSkyKeeper, pick: String) -> void:
	k.step_id = "tell"
	k.mt = 0.0
	k.body_t = 0.0
	match pick:
		"leap":
			k.body_anim = "vault_tell"
			k.emit("keeper_vault_tell")
			k.mv["from"] = k.pos
			k.mv["disc"] = k.hazards.disc(k.clamp_arena(k.wpos(), 20.0), LEAP_R, k.tell(LEAP_TELL), 2.0, "leap", true, LEAP_LOCK)
		"sweep":
			k.body_anim = "sweep_tell_p2" if k.phase2 else "sweep_tell"
			k.emit("keeper_sweep_tell")
			var to_w: Vector2 = k.wpos() - k.pos
			var ang: float = to_w.angle() if to_w.length() > 1.0 else k.facing
			k.facing = ang
			k.mv["cone"] = k.hazards.cone(k.pos, ang, SWEEP_HALF, SWEEP_R, k.tell(SWEEP_TELL), 1.0)
		"summon":
			k.body_anim = "toll_tell"
			k.emit("keeper_toll_tell")


static func step(k: LxSkyKeeper, dt: float) -> void:
	match k.atk:
		"leap": _leap(k, dt)
		"sweep": _sweep(k, dt)
		"summon": _summon(k, dt)
		_: k.after_attack()


# ---- leap smash ------------------------------------------------------------------------------------------------

static func _leap(k: LxSkyKeeper, _dt: float) -> void:
	var d: Dictionary = k.mv.get("disc", {}) as Dictionary
	match k.step_id:
		"tell":
			var warn: float = float(d.get("warn", 1.0))
			var crouch: float = k.tell(LEAP_CROUCH)
			if k.mt < crouch:
				k.body_t = k.mt
			else: # in the air: he arcs from where he crouched to the shadow (it may still be following Wick)
				if k.body_anim != "vault_air":
					k.body_anim = "vault_air"
					k.emit("keeper_vault_air")
					k.state = LxEnemyBrain.State.COMMIT
				var u: float = clampf((k.mt - crouch) / maxf(0.05, warn - crouch), 0.0, 1.0)
				k.body_t = k.mt - crouch
				var from: Vector2 = k.mv["from"] as Vector2
				k.pos = from.lerp(d["c"] as Vector2, u * u * (3.0 - 2.0 * u))
				k.lift = sin(u * PI) * LEAP_HIGH
			if bool(d.get("done", false)) or k.mt >= warn + 0.05:
				k.pos = d["c"] as Vector2
				k.lift = 0.0
				k.step_id = "land"; k.mt = 0.0; k.state = LxEnemyBrain.State.COMMIT
				k.body_anim = "vault_land"; k.body_t = 0.0
				var gaps: Array[Vector2] = [Vector2(randf() * TAU, 0.6), Vector2(0.0, 0.6)] # wider (was 0.42), 2026-12-18
				gaps[1].x = gaps[0].x + PI
				k.hazards.ring(k.pos, 96.0, gaps, 1.0, 150.0, LEAP_R + 2.0) # slower (was 118)
				k.emit("keeper_vault_land")
				if Lx.events != null:
					Lx.events.shake_requested.emit(0.07 if LxHudFx.flash_reduced() else 0.16)
				LxDamageFx.boss_impact(k.pos, 0.06, 40.0, 46.0, 36.0, 1.0, 0.18)
		"land":
			k.body_t = k.mt
			if k.mt >= 0.3:
				k.step_id = "recover"; k.mt = 0.0; k.state = LxEnemyBrain.State.RECOVER
				k.body_anim = "vault_recover"
		"recover":
			k.body_t = k.mt
			if k.mt >= LEAP_RECOVER:
				k.after_attack(0.35)


static func airborne(k: LxSkyKeeper) -> bool:
	return k.atk == "leap" and k.step_id == "tell" and k.lift > 20.0


# ---- the pole sweep ----------------------------------------------------------------------------------------------

static func _sweep(k: LxSkyKeeper, _dt: float) -> void:
	var c: Dictionary = k.mv.get("cone", {}) as Dictionary
	match k.step_id:
		"tell":
			k.body_t = k.mt
			if bool(c.get("fired", false)) or k.mt >= float(c.get("warn", 0.6)) + 0.02:
				k.step_id = "commit"; k.mt = 0.0; k.state = LxEnemyBrain.State.COMMIT
				k.body_anim = "sweep_commit"; k.body_t = 0.0
				k.emit("keeper_sweep")
		"commit":
			k.body_t = k.mt
			if k.mt >= 0.24:
				k.step_id = "recover"; k.mt = 0.0; k.state = LxEnemyBrain.State.RECOVER
				k.body_anim = "sweep_recover"
		"recover":
			k.body_t = k.mt
			if k.mt >= SWEEP_RECOVER:
				k.after_attack(0.3)


# ---- the summon: his bell calls the brood up out of his tar -----------------------------------------------------

static func _summon(k: LxSkyKeeper, _dt: float) -> void:
	match k.step_id:
		"tell":
			k.body_t = k.mt
			if k.mt >= k.tell(SUMMON_TELL):
				k.step_id = "commit"; k.mt = 0.0; k.state = LxEnemyBrain.State.COMMIT
				k.body_anim = "toll_commit"; k.body_t = 0.0
				k.emit("keeper_toll")
				if k.on_summon.is_valid():
					k.on_summon.call()
		"commit":
			k.body_t = fmod(k.mt, 0.45)
			if k.mt >= 0.5:
				k.step_id = "recover"; k.mt = 0.0; k.state = LxEnemyBrain.State.RECOVER
				k.body_anim = "guard_p2"
		"recover":
			k.body_t = k.mt
			if k.mt >= SUMMON_RECOVER:
				k.after_attack(0.3)
