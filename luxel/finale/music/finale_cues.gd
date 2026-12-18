class_name LxFinaleCues
extends RefCounted
## Cue catalog, 160 BPM musical grid, and beat-sync landmarks for the FINALE2 soundtrack.

const DIR: String = "res://luxel/finale/music/"

const BPM: float = 160.0
const BEAT_S: float = 60.0 / BPM             # 0.375 s exact
const BAR_S: float = BEAT_S * 4.0            # 1.500 s exact (66,150 samples at 44.1 kHz)

# Beat-sync landmarks (seconds from bar 0 of each one-shot cue)
const PULL_HANG_S: float = 5.250             # bar 3.5: floor gives, Wick hangs by chain
const PULL_SNAP_S: float = BAR_S * 5.0       # 7.500 s (bar 5, beat 1): link snaps -> vacuum drop-out
const REUNITE_LOCK_S: float = 2.250          # bar 1, beat 3: split link hooks lantern handle
const REUNITE_LIFT_S: float = BAR_S * 2.0    # 3.000 s (bar 2, beat 1): chain taut -> light returns
const FUSION_HIT_S: float = BAR_S * 5.0      # 7.500 s (bar 5, beat 1): Rebirth Flash (+2 st Dm -> Em)
const FUSION_BURST_S: float = BAR_S * 6.0    # 9.000 s (bar 6, beat 1): Brood-scatter radial burst
const ESCAPE_LAUNCH_S: float = BAR_S * 2.0   # 3.000 s (bar 2, beat 1): Keeper bolts up shaft
const ESCAPE_SKY_S: float = BAR_S * 5.0      # 7.500 s (bar 5, beat 1): Full Sky Reveal burst
const ESCAPE_COUGH_S: float = BAR_S * 7.0    # 10.500 s (bar 7, beat 1): Keeper coughs lantern out
const ESCAPE_WINGBEAT_S: float = BAR_S * 8.0 # 12.000 s (bar 8, beat 1): Wick's first wingbeat handoff
const COST_CATCH_S: float = 3.375            # bar 2, beat 2: Wick catches hurt Pip
const COST_PULSE_S: float = 5.250            # bar 3, beat 3: Pip's single living pulse
const AFTERIMAGE_TOLL_S: float = BAR_S * 4.0 # 6.000 s (bar 4, beat 1): Distant bell toll answer
const HOME_DAWN_S: float = BAR_S * 1.0       # 1.500 s (bar 1, beat 1): First golden D-major dawn bloom

const CUES: PackedStringArray = [
	"pull",
	"hollow",
	"reunite",
	"hopeless",
	"fusion",
	"battle",
	"escape",
	"first_flight",
	"sky",
	"clash",
	"cost",
	"afterimage",
	"home",
	"dawn_roam",
	"dawn",
]

## Per-cue specification: file, bars, loop, runtime trim_db (on top of -16 LUFS master).
const CUE_META: Dictionary = {
	"pull":         {"file": "finale_pull.ogg",       "bars": 7,  "loop": false, "trim_db": -1.0},
	"hollow":       {"file": "finale_hollow.ogg",     "bars": 16, "loop": true,  "trim_db": -2.0},
	"reunite":      {"file": "finale_reunite.ogg",    "bars": 4,  "loop": false, "trim_db": -0.5},
	"hopeless":     {"file": "finale_hopeless.ogg",   "bars": 16, "loop": true,  "trim_db": -1.5},
	"fusion":       {"file": "finale_fusion.ogg",     "bars": 7,  "loop": false, "trim_db":  0.0},
	"battle":       {"file": "finale_battle.ogg",     "bars": 32, "loop": true,  "trim_db":  0.0},
	"escape":       {"file": "finale_escape.ogg",     "bars": 8,  "loop": false, "trim_db":  0.5},
	"first_flight": {"file": "finale_sky.ogg",        "bars": 32, "loop": true,  "trim_db":  0.5},
	"sky":          {"file": "finale_sky.ogg",        "bars": 32, "loop": true,  "trim_db":  0.5},
	"clash":        {"file": "finale_clash.ogg",      "bars": 16, "loop": true,  "trim_db":  1.0},
	"cost":         {"file": "finale_cost.ogg",       "bars": 5,  "loop": false, "trim_db": -2.0},
	"afterimage":   {"file": "finale_afterimage.ogg", "bars": 6,  "loop": false, "trim_db": -1.5},
	"home":         {"file": "finale_home.ogg",       "bars": 10, "loop": false, "trim_db": -1.0},
	"dawn_roam":    {"file": "finale_dawn_roam.ogg",  "bars": 16, "loop": true,  "trim_db": -2.5},
	"dawn":         {"file": "finale_dawn.ogg",       "bars": 9,  "loop": false, "trim_db": -0.5},
}

const CUE_ALIASES: Dictionary = {
	"flight":    "first_flight",
	"way_home":  "home",
	"roam":      "dawn_roam",
	"bell_dawn": "dawn_roam",
}

## Cues sharing the exact 32-bar E-minor battle/flight phrase grid (carry playback bar on switch).
const PHRASE_LOCKED_PAIRS: Array = [
	["battle", "sky"],
	["battle", "first_flight"],
	["sky", "first_flight"],
]


static func resolve(cue: String) -> String:
	if CUE_META.has(cue):
		return cue
	return str(CUE_ALIASES.get(cue, ""))


static func has_cue(cue: String) -> bool:
	return not resolve(cue).is_empty()


static func meta(cue: String) -> Dictionary:
	var cid: String = resolve(cue)
	return CUE_META.get(cid, {}) as Dictionary


static func length_s(cue: String) -> float:
	return float(bars(cue)) * BAR_S


static func bars(cue: String) -> int:
	return int(meta(cue).get("bars", 0))


static func is_loop(cue: String) -> bool:
	return bool(meta(cue).get("loop", false))


static func trim_db(cue: String) -> float:
	return float(meta(cue).get("trim_db", 0.0))


static func is_phrase_locked(a: String, b: String) -> bool:
	var ra: String = resolve(a)
	var rb: String = resolve(b)
	if ra.is_empty() or rb.is_empty() or ra == rb:
		return false
	for pair: Array in PHRASE_LOCKED_PAIRS:
		if (pair[0] == ra and pair[1] == rb) or (pair[0] == rb and pair[1] == ra):
			return true
	return false
