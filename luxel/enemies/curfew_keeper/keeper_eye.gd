class_name LxKeeperEye
extends RefCounted
## FINALE3 PULL: the Curfew Keeper's eye, one look everywhere it is drawn over him (Marwan, Dec 17: "his blue light
## deserves an uplift, should be more ominous and mysterious and also shouldn't poke weirdly through his hood").
## The old overlays were plain rectangles at a point: an ice cross boxed in void (the dread flare), a sky halo round a
## 2x2 eye (the night overlay), a teal slit pasted on the hood (the pull). At his frame's edge or on a turned head they
## stuck out past his silhouette or sat on the crown. Now the eye is light inside him: a patch of his own current frame
## is redrawn through keeper_eye.gdshader, which lights only his dark pixels round the eye (the hollow of the bell, the
## shadow under the hood) in stepped cold bands, with a hot pupil. It breathes slowly, now and then the light sinks
## away as if a lid closed, and a faint vapour drifts up through the dark of the bell. Seeing Wick deepens it (`flare`).
## Phase 2 burns coral. Behind the finale switch (`on()`): with it off every caller draws exactly as before.

const SHADER: Shader = preload("res://luxel/enemies/curfew_keeper/keeper_eye.gdshader")
const RADIUS: float = 7.0
const BLINK_EVERY: float = 6.3   # seconds between the slow lid-falls
const BLINK_S: float = 0.28


static var force_old: bool = false # checks' A/B only (`eye=old`): the round 2 overlays


static func on() -> bool:
	return LxFinale.enabled() and not force_old


static func _v4(key: String) -> Color:
	return LxPalette.color(key)


## The material a canvas needs before it can draw the eye (one per canvas: the uniforms are per draw).
static func ensure(node: CanvasItem) -> ShaderMaterial:
	if node.material is ShaderMaterial and (node.material as ShaderMaterial).shader == SHADER:
		return node.material as ShaderMaterial
	var m := ShaderMaterial.new()
	m.shader = SHADER
	node.material = m
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return m


## The breath and the lid, 0..1 (Reduced Flashes: a slower, shallower breath; the lid still falls: it isn't a flash).
static func pulse(clock: float, seed_i: int = 0) -> float:
	var fred := LxHudFx.flash_reduced()
	var breath := (0.86 + 0.14 * sin(clock * 1.1)) if fred else (0.76 + 0.24 * sin(clock * 1.7) * sin(clock * 0.53 + 1.0))
	var ph := fposmod(clock + float(seed_i) * 1.7, BLINK_EVERY)
	if ph < BLINK_S:
		breath *= 0.08 + 0.92 * absf(ph / BLINK_S * 2.0 - 1.0)
	return breath


## Draws the eye on `node` (its material set by `ensure`) from a recorded sheet draw `rec` = [tex, dst, src, origin,
## scale] in `xf`'s space (node-local = xf * (origin + scale * dst-local)), the eye at `eye_px` (frame pixels from the
## frame's top-left). `strength` 0..1, `flare` 0..1, `hot_phase` = phase 2 (coral).
static func draw(node: CanvasItem, xf: Transform2D, rec: Array, eye_px: Vector2, strength: float, flare: float,
		hot_phase: bool, clock: float, radius: float = RADIUS) -> void:
	if rec.size() < 5 or not (rec[0] is Texture2D) or not eye_px.is_finite() or strength <= 0.01:
		return
	var m := ensure(node)
	var tex := rec[0] as Texture2D
	var dst := rec[1] as Rect2
	var src := rec[2] as Rect2
	var r := ceilf(radius * 1.7) + 2.0
	var patch := Rect2((eye_px - Vector2(r, r * 1.4)).floor(), Vector2(r * 2.0, r * 2.4).ceil()).intersection(Rect2(Vector2.ZERO, src.size))
	if patch.size.x < 1.0 or patch.size.y < 1.0:
		return
	m.set_shader_parameter("eye", src.position + eye_px)
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("strength", clampf(strength, 0.0, 1.0))
	m.set_shader_parameter("flare", clampf(flare, 0.0, 1.0))
	m.set_shader_parameter("clock", clock)
	m.set_shader_parameter("core", _v4("apricot" if hot_phase else "ice"))
	m.set_shader_parameter("halo", _v4("coral" if hot_phase else "blue"))
	m.set_shader_parameter("deep", _v4("wine" if hot_phase else "deep"))
	m.set_shader_parameter("hot", _v4("cream"))
	m.set_shader_parameter("shade", _v4("night"))
	node.draw_set_transform_matrix(xf * Transform2D(0.0, rec[4] as Vector2, 0.0, rec[3] as Vector2))
	node.draw_texture_rect_region(tex, Rect2(dst.position + patch.position, patch.size), Rect2(src.position + patch.position, patch.size))
	node.draw_set_transform_matrix(Transform2D.IDENTITY)
