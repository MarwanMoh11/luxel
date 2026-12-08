class_name LxKnRange
extends LxInteractable
## A kitchen fire in the Manor Kitchen (1:manor_r4): the great cast-iron range on the north wall (look "range"), whose
## light holds the Valet's Workshop door (a moon gate) shut, and the scullery copper (look "copper"), whose small fire
## shows what a Dusk ring does to fire. Only a Dusk ring that reaches it puts it out (the house's rule: Dusk douses
## fire); bolts, the lantern and War do nothing, and nothing in the room lights it again. Doused, it steams, its grate
## dies to embers, it raises `sets_flag` and emits its signal. Saved.
## Props: look, size [w, h] (solid footprint centred on pos), light [x, y, reach, strength] (the pool while lit),
## sets_flag, dusk_douse (true, so moon gates thread to the Dusk bell).
## Its firelight is exact for the hearth dog (a roster firedog, luxel/enemies/firedog/heat.gd): `lights_point(p)` is warm
## within 75% of the light's reach on a clear line from the firebox, so the settles' high backs, the sink and the dresser
## cast real shadows, each LEE_LEN px long across the floor (not the andirons on the hearth); `fire` is where a cold dog
## goes to warm itself.

const SHEET_PATH: String = "res://luxel/art/props/manor_kitchen.json"
const STEAM_SECS: float = 1.6
const WARM_FRAC: float = 0.75   # the share of the light's reach that heats iron (the firedog's pool rule)
const LINE_STEP: float = 4.0
const LEE_LEN: float = 48.0     # how far across the floor a settle's high back throws its shadow (the fire sits low)

var lit: bool = true
var look: String = "range"
var dusk_douse: bool = true
var size: Vector2 = Vector2(64.0, 24.0)
var light: Vector4 = Vector4.ZERO
var fire: Vector2 = Vector2.ZERO   # the firebox mouth: a cold firedog walks here to heat up
var doused_count: int = 0
var _steam_t: float = 0.0
var _flare_t: float = 0.0
var _sheet: LxSpriteSheet = null


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "kn_range"
	look = str(props.get("look", "range"))
	dusk_douse = bool(props.get("dusk_douse", true))
	lit = bool(props.get("lit", true))
	size = LxMapFormat.to_vec2(props.get("size", [64, 24]), Vector2(64.0, 24.0))
	radius = maxf(2.0, float(props.get("radius", 12.0)))
	var l: Variant = props.get("light", [])
	if l is Array and (l as Array).size() >= 4:
		var la: Array = l as Array
		light = Vector4(float(la[0]), float(la[1]), float(la[2]), float(la[3]))
	else:
		light = Vector4(pos.x, pos.y, 96.0, 1.0)
	fire = Vector2(light.x, light.y)
	var sf: String = str(props.get("sets_flag", ""))
	if not sf.is_empty() and Lx.state != null and bool(Lx.state.story_flags.get(sf, false)):
		lit = false
	_sheet = LxSpriteSheet.load_sheet(SHEET_PATH)


func is_solid() -> bool:
	return active


func get_solid_rect() -> Rect2:
	return Rect2(pos - size * 0.5, size) if active else Rect2()


func on_ring(tone: String, _dir: Vector2) -> void:
	var t: String = tone.strip_edges().to_lower()
	if t == "dusk":
		douse()
	elif lit:
		_flare_t = 0.35   # the song shakes the flames, nothing more
		queue_redraw()


func douse() -> void:
	if not lit:
		return
	lit = false
	doused_count += 1
	_steam_t = STEAM_SECS
	raise_flag_prop()
	_emit_sfx("star_snuff")
	_notify_linked_targets(true)
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.12 if look == "range" else 0.05)
	if region != null and region.has_method("save_interactables_to_state"):
		region.call("save_interactables_to_state")
	queue_redraw()


func get_light_pool() -> Vector4:
	if not lit:
		return Vector4.ZERO
	var k: float = 1.0 + (0.12 * _flare_t / 0.35 if _flare_t > 0.0 else 0.0)
	return Vector4(light.x, light.y, light.z * k, light.w)


## Is `p` in this fire's warm light? Within 75% of the reach, with no wall tile and no sight-blocking furniture between
## the firebox and `p` (a blocker that `p` itself stands in, like the dog's place, doesn't shade it).
func lights_point(p: Vector2) -> bool:
	if not lit or not active:
		return false
	var c: Vector2 = Vector2(light.x, light.y)
	var d: float = c.distance_to(p)
	if d > light.z * WARM_FRAC:
		return false
	if d <= 10.0 or region == null or not (region is LxRegionLoader):
		return true
	var rl: LxRegionLoader = region as LxRegionLoader
	var shades: Array[Rect2] = []
	for it: LxInteractable in rl.get_interactables():
		if it == null or it == self or not it.active or not it.blocks_sight() or it is LxKnDogPlace:
			continue   # (the andirons on the hearth are slim iron: the fire shines past them)
		var r: Rect2 = it.get_solid_rect()
		if r.size.x > 0.0 and not r.grow(3.0).has_point(p) and _rect_dist(r, p) <= LEE_LEN:
			shades.append(r)
	var steps: int = maxi(1, int(ceil(d / LINE_STEP)))
	for i: int in range(1, steps):
		var pt: Vector2 = c.lerp(p, float(i) / float(steps))
		if pt.distance_to(c) < 8.0:
			continue   # the range's own body
		if LxMapFormat.blocks_sight_tile(rl.tile_at(pt)):
			return false
		for r2: Rect2 in shades:
			if r2.has_point(pt):
				return false
	return true


static func _rect_dist(r: Rect2, p: Vector2) -> float:
	var dx: float = maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dy: float = maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dy).length()


func save_state() -> Dictionary:
	return {"active": active, "lit": lit}


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	if d.has("lit"):
		lit = bool(d.get("lit", lit))
	queue_redraw()


func tick(dt: float) -> void:
	super.tick(dt)
	if _steam_t > 0.0:
		_steam_t = maxf(0.0, _steam_t - dt)
	if _flare_t > 0.0:
		_flare_t = maxf(0.0, _flare_t - dt)
	queue_redraw()


func _draw() -> void:
	if _sheet != null:
		_sheet.draw_prop(self, Vector2(0.0, size.y * 0.5), look, 0.0)
	var red: bool = LxHudFx.flash_reduced()
	var t: float = 0.0 if red else _clock
	# the firebox mouth, relative to pos (the sprites leave it dark): the range's is wide, the copper's small
	var fb: Rect2 = Rect2(-10.0, -2.0, 20.0, 8.0) if look == "range" else Rect2(-4.0, 2.0, 8.0, 4.0)
	if lit:
		var n: int = int(fb.size.x / 2.0)
		var boost: float = (_flare_t / 0.35) if _flare_t > 0.0 else 0.0
		for j: int in range(n):
			var x: float = fb.position.x + float(j) * 2.0
			var hmax: float = fb.size.y - 1.0
			var h: float = clampf(roundf(hmax * 0.6 + boost * 2.0 + (0.0 if red else 1.5 * sin(t * 9.0 + float(j) * 1.7))), 2.0, hmax)
			var y0: float = fb.position.y + fb.size.y - h
			draw_rect(Rect2(Vector2(x, y0), Vector2(2.0, h)), PAL["coral"] as Color)
			draw_rect(Rect2(Vector2(x, y0 + 1.0), Vector2(1.0, maxf(1.0, h - 2.0))), PAL["apricot"] as Color)
		draw_rect(Rect2(fb.position + Vector2(1.0, fb.size.y - 2.0), Vector2(fb.size.x - 2.0, 2.0)), PAL["gold"] as Color)
		draw_rect(Rect2(fb.position + Vector2(fb.size.x * 0.5 - 2.0, fb.size.y - 1.0), Vector2(4.0, 1.0)), PAL["cream"] as Color)
		if not red and look == "range":
			for s: int in range(2):
				var sp: float = fposmod(t * 0.8 + float(s) * 0.5, 1.0)
				draw_rect(Rect2(Vector2(roundf(sin(t * 2.7 + float(s) * 2.0) * 3.0), roundf(fb.position.y - 3.0 - sp * 10.0)), Vector2(1.0, 1.0)), PAL["apricot"] as Color)
	else:
		# dead grate: a few embers that fade, and steam rolling up out of the mouth just after the ring
		var ember_k: float = clampf(_steam_t / STEAM_SECS, 0.0, 1.0)
		draw_rect(Rect2(fb.position + Vector2(1.0, fb.size.y - 2.0), Vector2(fb.size.x - 2.0, 2.0)), PAL["night"] as Color)
		for j2: int in range(int(fb.size.x / 5.0)):
			var ex: float = fb.position.x + 2.0 + float(j2) * 5.0
			var c: Color = (PAL["coral"] if ember_k > 0.3 else PAL["wine"]) as Color
			draw_rect(Rect2(Vector2(ex, fb.position.y + fb.size.y - 2.0), Vector2(1.0, 1.0)), c)
		if _steam_t > 0.0:
			var u: float = 1.0 - _steam_t / STEAM_SECS
			for k2: int in range(6):
				var sx: float = fb.position.x + fb.size.x * (0.15 + 0.14 * float(k2))
				var sy: float = fb.position.y - 2.0 - u * (14.0 + float(k2 % 3) * 5.0)
				var c2: Color = (PAL["ice"] if u < 0.4 else (PAL["sky"] if u < 0.75 else PAL["mauve"])) as Color
				draw_rect(Rect2(Vector2(roundf(sx + sin(u * 6.0 + float(k2)) * 2.0), roundf(sy)), Vector2(2.0 if u < 0.5 else 1.0, 1.0)), c2)
