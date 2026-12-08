class_name LxBellNight
extends RefCounted
## The Dusk bell's night rides its own ring wave (Marwan, 2026-12-05: "the dark rides the wave"). Before, the night
## (darkness.gdshader's Dusk front) ran out from the bell at 260 px/s while the bell's ring wave, the thing that
## actually does what Dusk does (douses, brakes, snuffs, freezes), runs at its own speed (135 px/s by default), so a
## lantern pool closed a second before the song reached anything. Now the front is the wave's radius while the wave
## runs, then carries on at its speed once the wave is spent (the night still reaches as far as before). Each spot
## keeps its night as long as before: the slower front stays that much longer. Drawing only: no rule reads the
## shader's front (rules work off the ring wave's own arrival). Used by LxDarknessLayer (darkness_layer.gd).

const OLD_SPEED: float = 260.0 ## the front's old fixed speed (px/s)
const REACH: float = 420.0 ## the Dusk night's reach (darkness_layer: every tone but Dawn)


## A ride record for a ring (empty: the old fixed front): only Dusk rides its wave.
static func ride(tone: String, wave: Object) -> Dictionary:
	if tone != "dusk" or wave == null or not is_instance_valid(wave) or not ("radius" in wave and "speed" in wave):
		return {}
	return {"w": weakref(wave), "r": float(wave.get("radius")), "v": maxf(24.0, float(wave.get("speed")))}


## Seconds the night must hold longer, so the far side gets as long a night as the old fast front gave it.
static func hold_extra(r: Dictionary) -> float:
	if r.is_empty(): return 0.0
	return maxf(0.0, REACH / float(r["v"]) - REACH / OLD_SPEED)


## The front's radius now: the wave's while it runs, then on at its speed (else the old timed front, `fallback`).
static func radius(r: Dictionary, reach: float, fallback: float, dt: float) -> float:
	if r.is_empty(): return fallback
	var wv: Object = (r["w"] as WeakRef).get_ref()
	if wv != null and is_instance_valid(wv) and not bool(wv.get("done")):
		r["r"] = float(wv.get("radius"))
	else:
		r["r"] = float(r["r"]) + float(r["v"]) * dt
	return minf(reach, float(r["r"]))
