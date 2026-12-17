class_name LxWickCloak
extends RefCounted
## Wick in the Shutter Hood (session HOOD, Marwan 2026-12-17: "when you let go of the lantern you wear the cloak and
## become invisible or something"). While Bell Isle's rule says Wick is cloaked (the Hood is his and the lantern is out
## of his hand: LxIsland1Rule.is_wick_cloaked, the same test every Manor watcher uses), his sprite plays the sheet's
## `hood_on` frames (the cowl drops like a shutter, the cloak runs down), then `hood_idle` / `hood_walk`, drawn
## see-through and cool with a faint shimmer that drifts across him. Taking the lantern back plays `hood_on` backwards.
## Sounds: cloth and a whisper as it goes on, cloth as it comes off. Drawing only: what sees him is the rule's business.
## Frames: tools/epic/creatures/wick_hood.py (rows 18-26 of luxel/art/wick/wick.png).

const ON_S: float = 0.36         # hood_on: 6 frames x 60 ms
const HIDDEN_A: float = 0.58     # how much of him still shows once hooded
const META: StringName = &"lx_cloak"


static func cloaked() -> bool:
	return LxIsland1Rule.active_instance != null and LxIsland1Rule.active_instance.is_wick_cloaked()


## 0 = bare, 1 = fully hooded; for checks and captures.
static func amount(w: Object) -> float:
	var st: Variant = w.get_meta(META, null) if w != null else null
	return float((st as Dictionary).get("u", 0.0)) if st is Dictionary else 0.0


## Draws Wick's body for wick_fx.gd: the ordinary sprite when bare, the hood frames otherwise. Returns false if nothing
## could be drawn (wick_fx then draws its fallback moth).
static func draw(sheet: LxSpriteSheet, wick: LxWick, origin: Vector2, anim_name: String, has_lan: bool, clock_t: float, mod: Color, dscale: Vector2) -> bool:
	var st: Dictionary = wick.get_meta(META, {"u": 0.0, "t": clock_t, "on": false}) as Dictionary
	var dt: float = clampf(clock_t - float(st["t"]), 0.0, 0.1)
	var want: bool = cloaked() and has_lan and sheet.animations.has("hood_on")
	if want != bool(st["on"]):
		_sound(wick, want)
	var u: float = move_toward(float(st["u"]), 1.0 if want else 0.0, dt / ON_S)
	wick.set_meta(META, {"u": u, "t": clock_t, "on": want})
	if u <= 0.0:
		return LxWickHurtBeat.draw_sprite(sheet, wick, origin, "throw" if not has_lan else anim_name, wick.facing, 1.0 if not has_lan else clock_t, mod, dscale)
	var anim: String = "hood_on"
	var t: float = (minf(floorf(u * 6.0), 5.0) + 0.5) * 0.06   # pick the frame by how far the hood has come
	if u >= 1.0:
		anim = "hood_walk" if (wick.velocity.length() > 10.0 or wick.is_dashing() or wick.is_zipping()) else "hood_idle"
		t = clock_t
	var flash_red: bool = Lx.save != null and bool(Lx.save.settings.get("flash_reduction", false))
	var a: float = lerpf(1.0, HIDDEN_A, u)
	var m: Color = Color(mod.r * lerpf(1.0, 0.86, u), mod.g * lerpf(1.0, 0.92, u), mod.b * lerpf(1.0, 1.12, u), mod.a * a)
	if not LxWickHurtBeat.draw_sprite(sheet, wick, origin, anim, wick.facing, t, m, dscale):
		return false
	if u >= 1.0 and not flash_red:
		# the shimmer: a faint ice copy of him that drifts a pixel either side, as air over a flame
		var sh: float = sin(clock_t * 2.6)
		if absf(sh) > 0.55:
			var ice: Color = LxPalette.color("ice")
			ice.a = 0.16 * mod.a
			LxWickHurtBeat.draw_sprite(sheet, wick, origin + Vector2(signf(sh), 0.0), anim, wick.facing, t, ice, dscale)
		# and now and then a glint climbs his cloak
		var g: float = fmod(clock_t * 0.7, 1.0)
		if g < 0.35:
			var gp: Vector2 = (origin + Vector2(-4.0 + g * 20.0, -2.0 - g * 30.0)).round()
			wick.draw_rect(Rect2(gp, Vector2.ONE), Color(LxPalette.color("ice"), 0.55 * (1.0 - g / 0.35)))
	return true


static func _sound(wick: LxWick, _on: bool) -> void:
	if Lx.events == null:
		return
	Lx.events.sfx_requested.emit("prop_rustle", wick.global_position, false) # the whisper as it goes on is the rule's (sync_shutter_hood)
