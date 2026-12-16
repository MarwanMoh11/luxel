extends RefCounted
## The passives' effect on the stat block (BUILDS, ARCADE_VS_SPEC.md 3.3) and each card's line. Static.
## Stat conventions every stream reads (run.build.stats):
## - might, area, duration, speed, magnet, luck, growth, greed, curse: multipliers, 1.0 at rest (ranks add);
## - cooldown: multiplier, 1.0 at rest, ranks subtract, never below 0.5;
## - amount, max_hearts, revival, reroll, skip, banish: counts;
## - regen: hearts per second while hurt (EMBER HEART rank r adds 1 / (85 - 10 r); META's period p adds 1 / p);
## - armor: TIN WARD's rank (0 = no ward; the ward recharges in 46 - 6 r seconds);
## - dash: x the dash cooldown (SWIFT WINGS: 0.92 per rank).

const PER_RANK := {"might": 0.10, "area": 0.10, "cooldown": -0.08, "duration": 0.15, "speed": 0.08,
	"magnet": 0.30, "luck": 0.10, "growth": 0.08, "greed": 0.15}
const DASH_STEP := 0.92
const COOLDOWN_FLOOR := 0.5


static func apply(stats: Dictionary, id: String, rank: int) -> void:
	if rank <= 0:
		return
	if PER_RANK.has(id):
		stats[id] = float(stats[id]) + float(PER_RANK[id]) * rank
	match id:
		"amount":
			stats["amount"] = int(stats["amount"]) + rank
		"max_hearts":
			stats["max_hearts"] = int(stats["max_hearts"]) + rank
		"regen":
			stats["regen"] = float(stats["regen"]) + 1.0 / regen_period(rank)
		"armor":
			stats["armor"] = int(stats["armor"]) + rank
		"speed":
			stats["dash"] = float(stats.get("dash", 1.0)) * pow(DASH_STEP, rank)
	stats["cooldown"] = maxf(float(stats["cooldown"]), COOLDOWN_FLOOR)


static func regen_period(rank: int) -> float:
	return 85.0 - 10.0 * rank


static func ward_period(rank: int) -> float:
	return 46.0 - 6.0 * rank


## The card's line for taking passive `id` from rank `from` to `from + 1`.
static func line(id: String, from: int) -> String:
	var to := from + 1
	match id:
		"might", "area", "duration", "speed", "magnet", "luck", "growth", "greed":
			var per: float = PER_RANK[id]
			return LxStrings.fmt("ARCADE_B_L_MULT", [_x(1.0 + per * from), _x(1.0 + per * to)])
		"cooldown":
			return LxStrings.fmt("ARCADE_B_L_MULT", [_x(1.0 - 0.08 * from), _x(maxf(1.0 - 0.08 * to, COOLDOWN_FLOOR))])
		"amount":
			return LxStrings.text("ARCADE_B_L_AMOUNT")
		"max_hearts":
			return LxStrings.text("ARCADE_B_L_HEART")
		"regen":
			return LxStrings.fmt("ARCADE_B_L_REGEN", [int(regen_period(to))])
		"armor":
			return LxStrings.fmt("ARCADE_B_L_WARD", [int(ward_period(to))])
	return ""


## The card's second line: what the passive is about.
static func about(id: String) -> String:
	match id:
		"might":
			return LxStrings.text("ARCADE_B_A_MIGHT")
		"area":
			return LxStrings.text("ARCADE_B_A_AREA")
		"cooldown":
			return LxStrings.text("ARCADE_B_A_COOLDOWN")
		"duration":
			return LxStrings.text("ARCADE_B_A_DURATION")
		"speed":
			return LxStrings.text("ARCADE_B_A_SPEED")
		"magnet":
			return LxStrings.text("ARCADE_B_A_MAGNET")
		"luck":
			return LxStrings.text("ARCADE_B_A_LUCK")
		"growth":
			return LxStrings.text("ARCADE_B_A_GROWTH")
		"greed":
			return LxStrings.text("ARCADE_B_A_GREED")
	return ""


static func _x(v: float) -> String:
	return "%.2f" % v if not is_equal_approx(snappedf(v, 0.1), v) else "%.1f" % v
