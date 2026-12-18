class_name LxFinale
extends RefCounted
## The new demo ending (Dec 17): after the Curfew Keeper swallows the lantern Wick falls into the Hollow under the
## Bell, fights 4-5 rooms with his fists, finds the lantern, the Keeper returns, Pip fuses into the lantern, the
## ground explodes, the fight rises into the sky, Wick wins, dawn. Brief: docs/fullgame/opengame/BRIEF_FINALE.md.
## OFF by default until Marwan approves it: `-- finale=1` turns it on. `-- finale_at=<stage>` jumps (each stage's
## owner implements its jump): hollow1..hollow5, lantern, fusion, sky.

## Flip to true once Marwan says yes (the coordinator's call, never a builder's).
const ON: bool = false

## Story flags shared by every stage (saved with the slot).
const FLAG_LOST: String = "fin_lantern_lost"     # swallowed: Wick is bare-handed
const FLAG_FOUND: String = "fin_lantern_found"   # picked up again in the last Hollow room
const FLAG_FUSED: String = "fin_pip_fused"       # Pip is inside the lantern: the super lantern is on
const FLAG_SKY: String = "fin_sky"               # the ground has exploded, the fight is in the air
const FLAG_DONE: String = "fin_done"             # the Keeper is beaten, dawn has come
const FLAG_CLOAK: String = "fin_cloak"           # round 2: the Keeper's cloak taken on Bell Isle
const FLAG_CLOAK_ON: String = "fin_cloak_on"     # round 2: the cloak is worn (no enemy attacks Wick)


static func enabled() -> bool:
	if ON:
		return true
	for a: String in OS.get_cmdline_user_args():
		if a == "finale=1":
			return true
	return false


## The stage named by `-- finale_at=<stage>`, or "".
static func jump_to() -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("finale_at="):
			var stage: String = a.get_slice("=", 1)
			return "hollow2" if stage == "chain" else stage  # CHAIN's jump: the first chain fight
	return ""


static func flag(id: String) -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get(id, false))


## True from the steal until the Keeper is beaten (the Hollow, the brood, the ground and sky fights): shared fx that
## read wrong in the finale (the opened-kill star decal, the opened-kill disc spiral) step aside (SKYFIX).
static func playing() -> bool:
	return enabled() and ((flag(FLAG_LOST) and not flag(FLAG_DONE)) or LxSkyFinale.running())


## His ask (2026-12-18): in the finale the music sits above the gunshots. Shots and bolt impacts are trimmed this much
## while the finale plays (LxFinaleMusic also lifts its cues 3 dB): measured, the sky fight's shot stream was ~6 dB over
## its music, now ~5 dB under.
const SHOT_TRIM_DB: float = -8.0
const SHOT_IDS: PackedStringArray = ["bolt", "lead", "bolt_fire", "e5_bolt_lead", "bolt_land", "bolt_land_stream",
	"bolt_chip", "super_bolt", "super_explode", "comet_launch", "dash_fire"]


static func shot_db(sfx_id: String) -> float:
	return SHOT_TRIM_DB if SHOT_IDS.has(sfx_id) and playing() else 0.0
