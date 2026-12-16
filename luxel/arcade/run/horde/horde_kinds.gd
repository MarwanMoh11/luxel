extends RefCounted
## The swarm's kinds (ARCADE_VS_SPEC.md 2.2), data only. hp is x10 scale (the light-thieves' scale); contact always
## costs 1 heart. `look` = "code" (baked by horde_draw.gd from PIXELS below) or "snuffer" (the swarm Snuffer's clips,
## snuffer_kit.gd, in the looks listed). `cy` = the hit centre's height over the feet, `r` = the body radius around it.
## Owned by HORDE.

## Kind index = position here (the swarm's `kind` array holds the index).
const IDS: Array[String] = ["mite", "snuff", "moth", "husk", "wisp", "cinder"]
const MITE := 0
const SNUFF := 1
const MOTH := 2
const HUSK := 3
const WISP := 4
const CINDER := 5

## hp (x10), speed px/s, radius px, gem xp, knockback taken, flyer, look, the Snuffer looks, centre height, score points.
const KINDS: Array[Dictionary] = [
	{"hp": 8, "speed": 40.0, "r": 3.0, "xp": 1.0, "knock": 1.0, "flyer": false, "look": "code", "cy": 4.0, "points": 5},
	{"hp": 20, "speed": 32.0, "r": 5.0, "xp": 1.0, "knock": 1.0, "flyer": false, "look": "snuffer",
		"looks": ["tin", "soot"], "cy": 8.0, "points": 10},
	{"hp": 6, "speed": 75.0, "r": 3.0, "xp": 1.0, "knock": 0.5, "flyer": true, "look": "code", "cy": 9.0, "points": 5},
	{"hp": 140, "speed": 24.0, "r": 6.0, "xp": 5.0, "knock": 0.3, "flyer": false, "look": "snuffer",
		"looks": ["dent"], "cy": 8.0, "points": 40},
	{"hp": 16, "speed": 55.0, "r": 3.0, "xp": 2.0, "knock": 1.0, "flyer": true, "look": "code", "cy": 8.0, "points": 10},
	{"hp": 50, "speed": 36.0, "r": 5.0, "xp": 3.0, "knock": 0.6, "flyer": false, "look": "code", "cy": 4.0, "points": 20},
]
const SNUFF_LATE_XP := 2.0 ## a snuff's gem from LATE_XP_AT s on
const LATE_XP_AT := 240.0
const HP_LINEAR := 0.05 ## hp x (1 + HP_LINEAR m + HP_SQUARE m^2), m = minutes on the clock: x1.7 at 4:00, x4.5 at 10:00,
const HP_SQUARE := 0.03 ## x7.6 at 14:00 (0.10 / 0.012 was tuned while invisible walls held half the swarm back)
const EARLY_SLOW := 0.12 ## the swarm walks this much slower at 0:00, none by EARLY_MIN minutes
const EARLY_MIN := 4.0
const SPEED_PER_MIN := 0.03 ## speed x (1 + this m), at most SPEED_MAX (INTEGRATE: was 0.01 / 1.15; a weak build
const SPEED_MAX := 1.3 ## out-walked a full field of 600 for minutes; now the late swarm closes in)

## The code-drawn kinds' frames: rows of palette keys (one char per pixel, "." = clear). Each kind's frames share a
## size; the atlas adds a flash twin (every pixel cream), an elite twin (a 1 px gold rim) and an ice twin (frozen).
const KEYS := {"v": "void", "n": "night", "d": "dusk", "p": "plum", "w": "wine", "c": "coral", "a": "apricot",
	"g": "gold", "e": "cream", "i": "ice", "s": "sky", "m": "mauve", "t": "stone", "r": "rose", "b": "blue"}
const PIXELS := {
	"mite": [
		[".rmmmmr.", "mmvvvvmm", "mvevvevm", "mvevvevm", "mvvvvvvm", ".mvvvvm.", ".v.vv.v."],
		["........", ".rmmmmr.", "mmvvvvmm", "mvevvevm", "mvevvevm", "mvvvvvvm", "v.v..v.v"],
	],
	"moth": [
		["m.....m", "mmtrtmm", ".mtttm.", "..ttt..", "...v..."],
		["...r...", ".mtttm.", "mmtttmm", "m.ttt.m", "...v..."],
	],
	"wisp": [
		[".iii.", "iseei", "ieeei", "iseei", ".iii."],
		[".sis.", "seees", "ieeei", "seees", ".sis."],
	],
	"cinder": [
		["..a...", ".aga..", ".agca.", "acccca", "aeccca", "cwwwwc", ".wvvw."],
		["...a..", "..aga.", ".acga.", "acccca", "accgca", "cwwwwc", ".wvvw."],
	],
}
## Frames a second of the code kinds' 2-frame loops.
const FPS := {"mite": 6.0, "moth": 12.0, "wisp": 5.0, "cinder": 8.0}
## The death pop of a code kind: 4 palette pixels burst out over POP_TIME.
const POP_COLOURS := {"mite": ["plum", "ice", "void", "plum"], "moth": ["mauve", "stone", "rose", "mauve"],
	"wisp": ["ice", "cream", "sky", "ice"], "cinder": ["apricot", "coral", "gold", "wine"]}
const POP_TIME := 0.22


static func index(id: String) -> int:
	return IDS.find(id)


## A new foe's hp at `m` minutes on the clock (x10 scale), times `mult` (curse, moonless, a ring's own factor).
static func hp_at(k: int, m: float, mult := 1.0) -> int:
	return maxi(ceili(float(KINDS[k]["hp"]) * (1.0 + HP_LINEAR * m + HP_SQUARE * m * m) * mult), 1)


## The kind's speed at `m` minutes (x `mult`).
static func speed_at(k: int, m: float, mult := 1.0) -> float:
	return float(KINDS[k]["speed"]) * minf(1.0 + SPEED_PER_MIN * m, SPEED_MAX) * mult \
		* (1.0 - EARLY_SLOW * maxf(1.0 - m / EARLY_MIN, 0.0))


## The gem a kill of kind `k` drops at clock `t` s.
static func xp_at(k: int, t: float) -> float:
	if k == SNUFF and t >= LATE_XP_AT:
		return SNUFF_LATE_XP
	return float(KINDS[k]["xp"])


static func flyer(k: int) -> bool:
	return bool(KINDS[k]["flyer"])
