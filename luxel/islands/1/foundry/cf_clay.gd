class_name LxCfClay
extends LxInteractable
## Fired clay in the Sunken Foundry (1:cliff_foundry) that only a War song breaks (the island's rule: War shatters).
## look "cope": the unbroken bell mould sitting in the casting pit, on the Dawn cart's rail. Solid and song-proof, so it
## stops the cart and the Dawn ring both. look "cores": a stack of spent mould cores by the fire shutter; the first War
## ring that opens the shutter bursts them too, which is how the room shows that War breaks clay.
## Bolts, the lantern and Dawn/Dusk songs only clink off it. Broken stays broken (saved).
## Props: look ("cope" | "cores"), size [w, h].

const SHEET_PATH: String = "res://luxel/art/props/foundry.json"
const BURST_SECS: float = 0.55

var look: String = "cope"
var size: Vector2 = Vector2(32.0, 32.0)
var broken: bool = false
var _sheet: LxSpriteSheet = null
var _burst_t: float = 0.0
var _clink_t: float = 0.0
var _burst_dir: Vector2 = Vector2.DOWN


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "cf_clay"
	look = str(props.get("look", "cope"))
	size = LxMapFormat.to_vec2(props.get("size", [32, 32]), Vector2(32.0, 32.0))
	radius = maxf(size.x, size.y) * 0.5
	_sheet = LxSpriteSheet.load_sheet(SHEET_PATH)
	z_index = 0


func is_solid() -> bool:
	return active and not broken


func blocks_sight() -> bool:
	return active and not broken


func get_solid_rect() -> Rect2:
	return Rect2(pos - size * 0.5, size) if is_solid() else Rect2()


func on_ring_wave(_wave: LxRingWave, in_tone: String, dir: Vector2) -> void:
	on_ring(in_tone, dir)


func on_ring(in_tone: String, dir: Vector2) -> void:
	if broken or not active:
		return
	if in_tone == "war":
		shatter(dir)
	else:
		_clink()


func on_hit(hit: LxHit) -> bool:
	if hit == null or broken or not active:
		return false
	_clink()
	return true


func shatter(dir: Vector2 = Vector2.DOWN) -> void:
	if broken:
		return
	broken = true
	_burst_t = BURST_SECS
	_burst_dir = dir.normalized() if dir.length_squared() > 0.01 else Vector2.DOWN
	_emit_sfx("stone_break")
	if Lx.player is LxWick:
		(Lx.player as LxWick).spawn_ring(pos, 4.0, size.x * 0.9, 0.3, PAL["coral"] as Color, 1.4)
	if look == "cope" and Lx.events != null:
		Lx.events.shake_requested.emit(0.35)
	if region != null and region.has_method("save_interactables_to_state"):
		region.call("save_interactables_to_state")
	queue_redraw()


func _clink() -> void:
	_clink_t = 0.22
	_emit_sfx("bolt_chip")
	queue_redraw()


func save_state() -> Dictionary:
	return {"broken": true} if broken else {}


func load_state(d: Dictionary) -> void:
	if bool(d.get("broken", false)):
		broken = true
		_burst_t = 0.0
		queue_redraw()


func tick(dt: float) -> void:
	super.tick(dt)
	if _burst_t > 0.0 or _clink_t > 0.0:
		_burst_t = maxf(0.0, _burst_t - dt)
		_clink_t = maxf(0.0, _clink_t - dt)
		queue_redraw()


func _draw() -> void:
	if _sheet == null:
		return
	var c_void: Color = PAL["void"] as Color
	var base: Vector2 = Vector2(0.0, size.y * 0.5)
	if broken:
		_sheet.draw_prop(self, base, look + "_broken", 0.0)
		if _burst_t > 0.0 and not LxHudFx.flash_reduced():
			_draw_burst(c_void)
		return
	draw_rect(Rect2(Vector2(-size.x * 0.5 + 1.0, size.y * 0.5 - 2.0), Vector2(size.x, 3.0)), Color(c_void, 0.32))
	_sheet.draw_prop(self, base, look, 0.0)
	if _clink_t > 0.0:
		var c_cream: Color = PAL["cream"] as Color
		draw_rect(Rect2(Vector2(-1.0, -size.y * 0.25), Vector2(2.0, 2.0)), c_cream)


## Terracotta chips flying out from the song's side, falling back over half a second.
func _draw_burst(c_void: Color) -> void:
	var k: float = 1.0 - _burst_t / BURST_SECS
	var cols: Array[Color] = [PAL["coral"] as Color, PAL["wine"] as Color, PAL["apricot"] as Color, PAL["plum"] as Color]
	for i: int in range(10):
		var a: float = TAU * float(i) / 10.0 + 0.4
		var d: Vector2 = Vector2(cos(a), sin(a)) * 0.7 + _burst_dir * 0.5
		var p: Vector2 = d * (6.0 + size.x * 0.6 * k) + Vector2(0.0, -size.y * 0.2 + 18.0 * k * k)
		var c: Color = cols[i % cols.size()]
		draw_rect(Rect2(p.round() - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), c)
		draw_rect(Rect2(p.round() + Vector2(1.0, 0.0), Vector2(1.0, 1.0)), c_void)
