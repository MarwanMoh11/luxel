class_name LxFxHi
extends RefCounted
## Big screens D2 (docs/fullgame/bigscreen/WP_D2.md): three richness extras drawn at screen resolution on top of the
## crisp pixel art (Octopath / HD-2D). Each has its own flag and is OFF by default; with all three off nothing of
## fx_hi is created or drawn and the picture is today's exactly.
##   `-- softshadow=1`   soft contact shadows under Wick, foes, Pip, NPCs/movers and grounded props (LxSoftShadows)
##   `-- air=1`          drifting ground mist outdoors, mist over voids, fine dust in indoor light pools (LxAirMist)
##   `-- fineparticles=1` ambient motes, embers, sparks, shard orbs drawn sub-pixel and finer (LxFineParticles)
## The static vars may also be set at run time (an options row, a test); every drawer reads them each frame.
## Effects may use in-between colours (Marwan, 2026-12-15); sprites keep the palette. Flash Reduction halves their
## alpha; with screen shake off (the game's only motion-comfort setting) drift runs at a third of the speed.

static var soft_shadow: bool = false
static var air: bool = false
static var fine_particles: bool = false
static var _args_read: bool = false
static var _dot: Texture2D = null
static var _ellipse: Texture2D = null


static func read_args() -> void:
	if _args_read:
		return
	_args_read = true
	for raw: String in OS.get_cmdline_user_args():
		match raw:
			"softshadow=1": soft_shadow = true
			"softshadow=0": soft_shadow = false
			"air=1": air = true
			"air=0": air = false
			"fineparticles=1": fine_particles = true
			"fineparticles=0": fine_particles = false
			"fxhi=1":
				soft_shadow = true; air = true; fine_particles = true


static func shadows_on() -> bool:
	read_args()
	return soft_shadow


static func air_on() -> bool:
	read_args()
	return air


static func fine_on() -> bool:
	read_args()
	return fine_particles


## Alpha factor for effects (Flash Reduction halves glows and motes).
static func alpha_k() -> float:
	return 0.5 if LxHudFx.flash_reduced() else 1.0


## Drift speed factor: slower with screen shake off.
static func motion_k() -> float:
	return 1.0 if LxHudFx.shake_enabled() else 0.35


## A soft round dot (white, alpha falling off smoothly to 0 at the rim), drawn stretched with linear filtering.
static func dot() -> Texture2D:
	if _dot == null:
		_dot = _radial(32, [0.0, 0.25, 0.55, 1.0], [1.0, 0.82, 0.30, 0.0])
	return _dot


## A contact-shadow ellipse: a dense core and a long soft fall-off (umbra into penumbra).
static func ellipse() -> Texture2D:
	if _ellipse == null:
		_ellipse = _radial(64, [0.0, 0.30, 0.62, 0.86, 1.0], [1.0, 0.88, 0.46, 0.12, 0.0])
	return _ellipse


static func _radial(size: int, offs: Array[float], alphas: Array[float]) -> Texture2D:
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var c: float = float(size) * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var d: float = clampf(Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length() / c, 0.0, 1.0)
			var a: float = 0.0
			for i: int in range(offs.size() - 1):
				if d <= offs[i + 1]:
					var t: float = (d - offs[i]) / maxf(0.0001, offs[i + 1] - offs[i])
					a = lerpf(alphas[i], alphas[i + 1], t * t * (3.0 - 2.0 * t))
					break
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


## Draws `tex` stretched over an ellipse of semi-axes `r` round `c` (the item needs TEXTURE_FILTER_LINEAR).
static func blot(ci: CanvasItem, tex: Texture2D, c: Vector2, r: Vector2, col: Color) -> void:
	ci.draw_texture_rect(tex, Rect2(c - r, r * 2.0), false, col)
