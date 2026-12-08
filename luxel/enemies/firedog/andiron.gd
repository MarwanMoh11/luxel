class_name LxFiredogAndiron
extends RefCounted
## A firedog disguised as hearth furniture (opt-in: only the Manor kitchen's hearth dog has one; its place,
## luxel/islands/1/kitchen/kn_dog_place.gd, makes it and drives it). While the dog lies in its place it is drawn as the
## hearth's cast-iron andiron (sheet anim `andiron`: no eyes, no glow; blows ring off it as off any bench). Woken, it
## plays `transform` forward over UNFOLD_SECS: the iron creaks, the legs unfold, the head lifts, the eyes and coals
## ignite. That is its tell: its place holds its notice that long, so it can't act before it is a hound. Back home it
## plays `transform` backward over FOLD_SECS and is an andiron again. Drawing and timing only: damage, heat and
## attacks stay the brain's.

const UNFOLD_SECS: float = 0.76   # = the sheet's transform (110+110+120+130+140+150 ms)
const FOLD_SECS: float = 0.7

var morph: float = 0.0    # 0 = the andiron, 1 = the hound
var dir: float = 0.0      # +1 unfolding, -1 folding, 0 still
var unfolds: int = 0      # times it woke (tests read them)
var folds: int = 0


func set_furniture() -> void:
	morph = 0.0
	dir = 0.0


func set_hound() -> void:
	morph = 1.0
	dir = 0.0


func unfold() -> void:
	if morph < 1.0 and dir <= 0.0:
		dir = 1.0
		unfolds += 1


func fold() -> void:
	if morph > 0.0 and dir >= 0.0:
		dir = -1.0
		folds += 1


func tick(dt: float) -> void:
	if dir > 0.0:
		morph = minf(1.0, morph + dt / UNFOLD_SECS)
		if morph >= 1.0:
			dir = 0.0
	elif dir < 0.0:
		morph = maxf(0.0, morph - dt / FOLD_SECS)
		if morph <= 0.0:
			dir = 0.0


## Standing still as the andiron.
func is_furniture() -> bool:
	return morph <= 0.0 and dir == 0.0


func unfolding() -> bool:
	return dir > 0.0


## Seconds of the wake still to play.
func unfold_left() -> float:
	return (1.0 - morph) * UNFOLD_SECS


## Drawn as anything but the plain hound (the andiron, or a transform frame).
func showing() -> bool:
	return morph < 1.0


func anim() -> String:
	return "andiron" if morph <= 0.0 else "transform"


## Where in `transform` the sprite stands (forward on the wake, backward on lying down).
func anim_t(sheet: LxSpriteSheet) -> float:
	return morph * LxRosterAnim.anim_len(sheet, "transform") * 0.999


## A blow on the andiron: a few dull sparks off the iron, nothing more (the caller plays the clang).
static func spark(f: LxEnemyBrain, dir: Vector2) -> void:
	if f == null or Lx.player == null or not is_instance_valid(Lx.player) or not Lx.player.has_method("spawn_sparks"):
		return
	var d: Vector2 = -dir if dir.length_squared() > 0.01 else Vector2.UP
	Lx.player.call("spawn_sparks", f.pos + Vector2(0.0, -14.0), d, 2 if LxHudFx.flash_reduced() else 4,
		LxPalette.PAL["stone"] as Color, 24.0, 60.0, 0.22)
