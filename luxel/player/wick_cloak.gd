class_name LxWickCloak
extends RefCounted
## Wick in the Shutter Hood (session HOOD, Marwan 2026-12-17: "when you let go of the lantern you wear the cloak and
## become invisible or something"; then "only you can trigger the cloak ... using space for a limited time"). While the
## cloak is worn (LxHoodCloak.active(): the Hood, the lantern out of hand, Space; timed), his sprite plays the sheet's
## `hood_on` frames (the cowl drops like a shutter, the cloak runs down), then `hood_idle` / `hood_walk`, drawn
## see-through and cool with a faint shimmer that drifts across him. Taking the lantern back plays `hood_on` backwards.
## Sounds: cloth and a whisper as it goes on, cloth as it comes off. Drawing only: what sees him is the rule's business.
## Frames: tools/epic/creatures/wick_hood.py (rows 18-26 of luxel/art/wick/wick.png).

const ON_S: float = 0.36         # hood_on: 6 frames x 60 ms
const HIDDEN_A: float = 0.58     # how much of him still shows once hooded
const META: StringName = &"lx_cloak"


static func cloaked() -> bool:
	return LxHoodCloak.active() # hood_cloak.gd: Space, timed


## 0 = bare, 1 = fully hooded; for checks and captures.
static func amount(w: Object) -> float:
	var st: Variant = w.get_meta(META, null) if w != null else null
	return float((st as Dictionary).get("u", 0.0)) if st is Dictionary else 0.0


## Draws Wick's body for wick_fx.gd: the ordinary sprite when bare, the hood frames otherwise. Returns false if nothing
## could be drawn (wick_fx then draws its fallback moth).
static func draw(sheet: LxSpriteSheet, wick: LxWick, origin: Vector2, anim_name: String, has_lan: bool, clock_t: float, mod: Color, dscale: Vector2, anim_t: float = -1.0) -> bool:
	var ok: bool = _body(sheet, wick, origin, anim_name, has_lan, clock_t, mod, dscale, anim_t)
	if has_lan and not LxHoodCloak.has_keeper_cloak() and LxHoodCloak.has_hood() and LxHoodCloak.lantern_out(wick):
		_draw_meter(wick, origin, clock_t)
	elif LxHoodCloak.keeper_cloak_key_due() and not LxCinematic.on(): # FINALE2: SPACE once, until the first toggle
		LxCueFx.keycap(wick, (origin + Vector2(0.0, -35.0 + roundf(sin(clock_t * 4.0)))).round(), "HOOD" if LxTouchUi.on() else "SPACE", true, 1.0)
	return ok


## Over his head while the lantern is out: the cloak's time left (ice, draining), its rest (stone, filling), and until
## the first use a SPACE keycap so the move is found where it works.
static func _draw_meter(wick: LxWick, origin: Vector2, clock_t: float) -> void:
	var top: Vector2 = (origin + Vector2(0.0, -33.0)).round()
	var c_void: Color = LxPalette.color("void")
	if LxHoodCloak.active() or LxHoodCloak.cool > 0.0:
		var on: bool = LxHoodCloak.active()
		var f: float = LxHoodCloak.fraction() if on else 1.0 - LxHoodCloak.cool / maxf(0.01, LxHoodCloak.cool_max)
		var r := Rect2(top + Vector2(-7.0, 0.0), Vector2(14.0, 3.0))
		wick.draw_rect(r, Color(c_void, 0.8))
		var fill: Color = LxPalette.color("ice") if on else Color(LxPalette.color("stone"), 0.8)
		if on and LxHoodCloak.left < LxHoodCloak.WARN_S and fmod(clock_t * 6.0, 1.0) < 0.5:
			fill = LxPalette.color("cream")
		wick.draw_rect(Rect2(r.position + Vector2.ONE, Vector2(roundf(12.0 * clampf(f, 0.0, 1.0)), 1.0)), fill)
	elif Lx.state != null and not bool(Lx.state.story_flags.get(LxHoodCloak.FLAG_LEARNED, false)):
		var pad: bool = Lx.input != null and str(Lx.input.get("last_device")) == "gamepad"
		LxCueFx.keycap(wick, top + Vector2(0.0, -2.0 + roundf(sin(clock_t * 4.0))), "L3" if pad else "HOOD" if LxTouchUi.on() else "SPACE", true, 1.0)


static func _body(sheet: LxSpriteSheet, wick: LxWick, origin: Vector2, anim_name: String, has_lan: bool, clock_t: float, mod: Color, dscale: Vector2, anim_t: float = -1.0) -> bool:
	if LxFists.drawing(wick): return LxFistsDraw.body(sheet, wick, origin, clock_t, mod, dscale) # FINALE: bare hands
	if has_lan and LxFists.floating(wick, anim_name): anim_name = LxFists.sky_anim(wick) # FINALE2: fly / glide in the sky
	var st: Dictionary = wick.get_meta(META, {"u": 0.0, "t": clock_t, "on": false}) as Dictionary
	var dt: float = clampf(clock_t - float(st["t"]), 0.0, 0.1)
	var kc_on: bool = LxHoodCloak.keeper_cloak_active()
	var has_kc_rows: bool = sheet.animations.has("kcloak_on")
	var want: bool = (kc_on or (cloaked() and has_lan)) and (has_kc_rows or sheet.animations.has("hood_on"))
	if want != bool(st["on"]):
		_sound(wick, want)
	var u: float = move_toward(float(st["u"]), 1.0 if want else 0.0, dt / ON_S)
	wick.set_meta(META, {"u": u, "t": clock_t, "on": want})
	if u <= 0.0:
		if not has_lan: # before the lantern: his own breathing / hopping empty-handed rows (wick_side.py), not a frozen throw frame
			if sheet.animations.has("empty_idle"):
				anim_name = "empty_walk" if (wick.velocity.length() > 10.0 or wick.is_dashing()) else "empty_idle"
			else:
				anim_name = "throw"; clock_t = 1.0
		return LxWickHurtBeat.draw_sprite(sheet, wick, origin, anim_name, wick.facing, anim_t if (has_lan and anim_t >= 0.0) else clock_t, mod, dscale)
	var use_kc: bool = kc_on or (LxHoodCloak.has_keeper_cloak() and u > 0.0)
	var anim: String = ("kcloak_on" if has_kc_rows else "hood_on") if use_kc else "hood_on"
	var t: float = (minf(floorf(u * 6.0), 5.0) + 0.5) * 0.06   # pick the frame by how far the hood has come
	if u >= 1.0:
		if use_kc and has_kc_rows:
			anim = "kcloak_dash" if (wick.is_dashing() or wick.is_zipping()) else ("kcloak_walk" if wick.velocity.length() > 10.0 else "kcloak_idle")
		else:
			anim = "hood_walk" if (wick.velocity.length() > 10.0 or wick.is_dashing() or wick.is_zipping()) else "hood_idle"
		t = clock_t
	var flash_red: bool = Lx.save != null and bool(Lx.save.settings.get("flash_reduction", false))
	if use_kc:
		# Keeper's cloak: full solid presence (void/night cloth, plum fold, coral-rose hem) with subtle cold-blue glint.
		var km: Color = mod if has_kc_rows else Color(mod.r * lerpf(1.0, 0.62, u), mod.g * lerpf(1.0, 0.52, u), mod.b * lerpf(1.0, 0.78, u), mod.a)
		if not LxWickHurtBeat.draw_sprite(sheet, wick, origin, anim, wick.facing, t, km, dscale):
			return false
		if not has_kc_rows and u >= 0.75:
			# Fallback Keeper's cloak accents (snuffer-cone crown tip + coral-rose hem) until WICK's kcloak_* rows land.
			var p: Vector2 = origin.round()
			wick.draw_rect(Rect2(p + Vector2(-5.0, -3.0), Vector2(10.0, 1.0)), Color(LxPalette.color("coral"), mod.a))
			wick.draw_rect(Rect2(p + Vector2(-4.0, -4.0), Vector2(8.0, 1.0)), Color(LxPalette.color("rose"), mod.a * 0.85))
			wick.draw_rect(Rect2(p + Vector2(-2.0, -25.0), Vector2(4.0, 2.0)), Color(LxPalette.color("void"), mod.a))
			wick.draw_rect(Rect2(p + Vector2(-1.0, -27.0), Vector2(2.0, 2.0)), Color(LxPalette.color("dusk"), mod.a))
		if u >= 1.0 and not flash_red:
			var g: float = fmod(clock_t * 0.55, 1.0)
			if g < 0.30:
				var gp: Vector2 = (origin + Vector2(-4.0 + g * 24.0, -3.0 - g * 26.0)).round()
				wick.draw_rect(Rect2(gp, Vector2.ONE), Color(LxPalette.color("sky"), 0.55 * (1.0 - g / 0.30)))
		return true
	var a: float = lerpf(1.0, HIDDEN_A, u)
	if u >= 1.0 and LxHoodCloak.left > 0.0 and LxHoodCloak.left < LxHoodCloak.WARN_S: # running out: he flickers back
		a = HIDDEN_A if fmod(clock_t * (3.0 if flash_red else 8.0), 1.0) < 0.5 else 0.86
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
