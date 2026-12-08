class_name LxCfMould
extends LxInteractable
## A bell mould in its iron casting flask (1:cliff_foundry). A Dawn song lights the fire in its pouring cup; alone it
## flares and dies down again (FLARE_SECS). The furnace (LxCfFurnace) catches only when one and the same Dawn ring has
## all three burning, and then keeps them blazing. Iron flasks: bolts, the lantern and War/Dusk songs only clink.
## Solid for Wick; song passes over it (it never shades another mould).

const SHEET_PATH: String = "res://luxel/art/props/foundry.json"
const FLARE_SECS: float = 1.6

var flare_t: float = 0.0
var wave_id: int = 0          # instance id of the Dawn ring that lit the current flare
var blaze: bool = false        # set by the furnace once it has caught
var size: Vector2 = Vector2(16.0, 14.0)
var _sheet: LxSpriteSheet = null
var _clink_t: float = 0.0


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "cf_mould"
	radius = 8.0
	_sheet = LxSpriteSheet.load_sheet(SHEET_PATH)
	z_index = 0


func is_solid() -> bool:
	return active


func blocks_sight() -> bool:
	return false


func get_solid_rect() -> Rect2:
	return Rect2(pos - size * 0.5, size) if active else Rect2()


func burning() -> bool:
	return blaze or flare_t > 0.0


func on_ring_wave(wave: LxRingWave, in_tone: String, _dir: Vector2) -> void:
	if not active:
		return
	if in_tone != "dawn":
		_clink()
		return
	flare_t = FLARE_SECS
	wave_id = wave.get_instance_id() if wave != null else 0
	_emit_sfx("brazier_lit")
	queue_redraw()


func on_ring(in_tone: String, dir: Vector2) -> void:
	on_ring_wave(null, in_tone, dir)


func on_hit(hit: LxHit) -> bool:
	if hit == null or not active:
		return false
	_clink()
	return true


func _clink() -> void:
	if blaze:
		return
	_clink_t = 0.2
	_emit_sfx("bolt_chip")
	queue_redraw()


func tick(dt: float) -> void:
	super.tick(dt)
	if flare_t > 0.0:
		flare_t = maxf(0.0, flare_t - dt)
		if flare_t <= 0.0:
			wave_id = 0
			if not blaze:
				_emit_sfx("star_snuff")
	if _clink_t > 0.0:
		_clink_t = maxf(0.0, _clink_t - dt)
	if burning() or _clink_t > 0.0:
		queue_redraw()


func get_light_pool() -> Vector4:
	if blaze:
		return Vector4(pos.x, pos.y - 8.0, 46.0, 0.85)
	if flare_t > 0.0:
		var k: float = flare_t / FLARE_SECS
		return Vector4(pos.x, pos.y - 8.0, 18.0 + 30.0 * k, 0.5 + 0.4 * k)
	return Vector4.ZERO


func _draw() -> void:
	if _sheet == null:
		return
	var c_void: Color = PAL["void"] as Color
	draw_rect(Rect2(Vector2(-8.0, 5.0), Vector2(17.0, 3.0)), Color(c_void, 0.3))
	_sheet.draw_prop(self, Vector2(0.0, 7.0), "mould", 0.0)
	if burning():
		_draw_fire()
	elif _clink_t > 0.0:
		draw_rect(Rect2(Vector2(2.0, -6.0), Vector2(1.0, 1.0)), PAL["cream"] as Color)


## Fire in the pouring cup (the sprite's cup mouth is x -2..1, y -8 from the toy's position).
func _draw_fire() -> void:
	var red: bool = LxHudFx.flash_reduced()
	var k: float = 1.0 if blaze else clampf(flare_t / FLARE_SECS, 0.0, 1.0)
	var t: float = 0.0 if red else _clock
	var tall: float = roundf(2.0 + 6.0 * k + (0.0 if red else sin(t * 11.0 + pos.x) * 1.0))
	var c_coral: Color = PAL["coral"] as Color
	var c_apr: Color = PAL["apricot"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_cream: Color = PAL["cream"] as Color
	draw_rect(Rect2(Vector2(-2.0, -8.0), Vector2(4.0, 1.0)), c_gold)            # the cup's mouth glowing
	draw_rect(Rect2(Vector2(-3.0, -8.0 - tall), Vector2(6.0, tall)), c_coral)
	draw_rect(Rect2(Vector2(-2.0, -8.0 - tall + 1.0), Vector2(4.0, tall - 1.0)), c_apr)
	if tall >= 4.0:
		draw_rect(Rect2(Vector2(-1.0, -8.0 - tall + 2.0), Vector2(2.0, tall - 3.0)), c_gold)
	if k > 0.6:
		draw_rect(Rect2(Vector2(0.0, -9.0), Vector2(1.0, 1.0)), c_cream)
