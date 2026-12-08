class_name LxPipIntroShots
extends RefCounted
## Pure staging maths for Pip's arrival opening (LxPipIntro): where scripted Pip is at time t, where it
## startles to before the gull strikes, and the two-shot framing. No state; LxPipIntro owns the clock.

const PEEKS: Array[float] = [1.3, 2.1]
const OUT_T: float = 2.6 # Pip comes out from behind the crates
const FLY_S: float = 0.8 # flight out toward the lantern when the crates are far (else Pip waits)
const HOP_T0: float = 3.4
const HOP_STEP: float = 0.42
const HOP_AIR: float = 0.32
const CIRCLE_T: float = 4.7
const STARTLE_T: float = 5.3
const STARTLE_S: float = 0.3


## The hop landings (for the opening's chirps).
static func hop_landings() -> Array[float]:
	var out: Array[float] = []
	for i: int in range(3):
		out.append(HOP_T0 + float(i) * HOP_STEP + HOP_AIR)
	return out


## Scripted Pip at opening time `t` with Wick's lantern at `lp`: {pos, vis, r}.
static func pip_at(t: float, lp: Vector2) -> Dictionary:
	var crates: Vector2 = LxPipMeeting.CRATES
	var pos: Vector2 = crates
	var vis: bool = false
	var r: float = 18.0
	var sx: float = signf(lp.x - crates.x) if absf(lp.x - crates.x) > 1.0 else -1.0
	for p0: float in PEEKS:
		if t >= p0 and t < p0 + 0.45:
			var k: float = clampf(minf((t - p0) / 0.1, (p0 + 0.45 - t) / 0.1), 0.0, 1.0)
			pos = crates + Vector2(6.0 * sx, -3.0) * k
			vis = true
	var goal: Vector2 = lp + Vector2(12.0, -6.0)
	var c: Vector2 = lp + Vector2(0.0, -6.0)
	var hop_from: Vector2 = goal + (crates - goal).limit_length(3.0 * LxPipIntro.HOP_LEN)
	if t >= OUT_T:
		vis = true
		r = lerpf(18.0, 24.0, clampf((t - OUT_T) / 2.1, 0.0, 1.0))
		if t < HOP_T0: # a low flight out from the crates to where the hops start
			var f: float = clampf((t - OUT_T) / FLY_S, 0.0, 1.0)
			var e: float = f * f * (3.0 - 2.0 * f)
			var lift: float = sin(f * PI) * minf(8.0, crates.distance_to(hop_from) * 0.1)
			pos = crates.lerp(hop_from, e) + Vector2(0.0, -lift)
		else:
			var kt: float = t - HOP_T0
			var i: int = mini(int(kt / HOP_STEP), 2)
			var local: float = kt - float(i) * HOP_STEP
			var p_from: Vector2 = hop_from.lerp(goal, float(i) / 3.0)
			var p_to: Vector2 = hop_from.lerp(goal, float(i + 1) / 3.0)
			if local < HOP_AIR:
				var u: float = local / HOP_AIR
				pos = p_from.lerp(p_to, u * u * (3.0 - 2.0 * u)) + Vector2(0.0, -sin(u * PI) * LxPipIntro.HOP_ARC[i])
			else:
				pos = p_to
	if t >= CIRCLE_T:
		var u2: float = clampf((t - CIRCLE_T) / 0.6, 0.0, 1.0)
		var rx: float = lerpf(12.0, 9.0, minf(1.0, u2 * 4.0))
		var ang: float = u2 * TAU
		pos = c + Vector2(cos(ang) * rx, sin(ang) * 5.0)
		r = 26.0
	if t >= STARTLE_T: # the shadow passes: Pip darts off the lantern toward the open quay, then hovers
		var s: float = clampf((t - STARTLE_T) / STARTLE_S, 0.0, 1.0)
		var from: Vector2 = c + Vector2(9.0, 0.0)
		pos = from.lerp(startle_target(lp), s * s * (3.0 - 2.0 * s)) + Vector2(0.0, -sin(s * PI) * 4.0)
	return {"pos": pos.round(), "vis": vis, "r": r}


## Where Pip hovers when the gull strikes: STARTLE_D off the lantern, seaward (toward the piling).
static func startle_target(lp: Vector2) -> Vector2:
	var from: Vector2 = lp + Vector2(9.0, -6.0)
	var away: Vector2 = LxPipMeeting.PILING - lp
	away = away.normalized() if away.length_squared() > 1.0 else Vector2.RIGHT
	return (from + away * LxPipIntro.STARTLE_D).round()


## A two-shot centre for Wick (feet `wp`) and a subject standing at `other`: the middle of the box from
## Wick's head to the subject's feet (bird/Pip above it), so neither sits against a letterbox bar.
static func two_shot(wp: Vector2, other: Vector2) -> Vector2:
	var top: float = minf(wp.y - 16.0, other.y - 24.0)
	var bot: float = maxf(wp.y + 2.0, other.y + 8.0)
	return Vector2((wp.x + other.x) * 0.5, (top + bot) * 0.5).round()
