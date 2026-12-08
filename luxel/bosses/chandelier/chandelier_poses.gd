extends RefCounted
## D4J: her new poses (ART_CONTRACT A in docs/fullgame/compete/work/D4J_CHANDELIER.md), each with a fallback to frames
## the sheet already has, so the fight plays the same before and after the art lands. Drawing only.
##   strain     a cracked-through chain is braked: she hauls against it (until she tears it)    fallback `tell`
##   torn       her own move tears the chain (0.6 s), then her stagger                            fallback `hurt_stagger`
##   drink      the Last Dance's opening (1.6 s, the phase shift)                                 fallback `phase2`
##   promenade  the promenade and the figure of eight's commits                                    fallback `swing`
##   pirouette  the pirouette's commit                                                             fallback `spin`
## One-shot poses ride the base draw's `anim_override` meta (the hurt pose, the tic and the pendulum use it too): a
## pose here only takes the override when it is free or already one of ours, and gives it back when it ends.

const MINE: PackedStringArray = ["strain", "torn", "drink", "tell", "hurt_stagger", "phase2"]
const FALLBACK: Dictionary = {"strain": "tell", "torn": "hurt_stagger", "drink": "phase2", "promenade": "swing", "pirouette": "spin"}

var pose: String = ""
var pose_t: float = 0.0
var _set: String = ""


func reset(b: LxChandelierBoss) -> void:
	pose = ""; pose_t = 0.0
	_give_back(b)
	b.set_meta(&"commit_anims", {"swing": "swing", "galop": "swing", "wax": "wax", "spin": "spin",
		"promenade": name_for(b, "promenade"), "figure8": name_for(b, "promenade"), "pirouette": name_for(b, "pirouette")})


static func name_for(b: LxChandelierBoss, want: String) -> String:
	var sh: LxSpriteSheet = b._sprite_sheet
	if sh != null and sh.animations.has(want): return want
	return str(FALLBACK.get(want, want))


func play(b: LxChandelierBoss, want: String, secs: float) -> void:
	pose = want; pose_t = secs
	b._anim_name = "" # from its first frame


func tick(b: LxChandelierBoss, dt: float) -> void:
	pose_t = maxf(0.0, pose_t - dt)
	if pose_t <= 0.0:
		pose = ""
		# the brake's strain is a held pose, not a one-shot: shown while a braked chain waits to be torn
		if b.ordeal.strain_t > 0.0 and not b.ordeal.tearable(b).is_empty() and b.state != LxEnemyBrain.State.TELL \
				and b.state != LxEnemyBrain.State.COMMIT and b.boss_state != LxBossBase.BossState.STAGGER:
			pose = "strain"
	if b.has_meta(&"commit_anims"): # the sheet swaps with the damage level: names re-checked against it
		var ca: Dictionary = b.get_meta(&"commit_anims") as Dictionary
		ca["promenade"] = name_for(b, "promenade"); ca["figure8"] = ca["promenade"]; ca["pirouette"] = name_for(b, "pirouette")


## At draw time, just before the base draw picks the frame (after the pendulum's own pick).
func sync(b: LxChandelierBoss) -> void:
	if pose.is_empty() or b.state == LxEnemyBrain.State.DEAD:
		_give_back(b)
		return
	if pose == "drink" and b.boss_state != LxBossBase.BossState.PHASE_SHIFT:
		pose = ""; _give_back(b)
		return
	var cur: String = str(b.get_meta(&"anim_override", ""))
	var free: bool = cur.is_empty() or cur.begins_with("pend") or cur == "tic" or cur == _set
	if not free and pose != "torn": return
	var nm: String = name_for(b, pose)
	if cur != nm:
		b.set_meta(&"anim_override", nm)
		if b.has_meta(&"lx_pose_hold"): b.remove_meta(&"lx_pose_hold")
	_set = nm


func _give_back(b: LxChandelierBoss) -> void:
	if not _set.is_empty() and str(b.get_meta(&"anim_override", "")) == _set:
		b.remove_meta(&"anim_override")
	_set = ""
