class_name LxMbClapperVision
extends Node2D
## Where the Stolen Clapper goes, shown once and wordless (Marwan's play-test: "when I take the clapper it should be
## obvious what to do with it"). For a few seconds after Wick takes it (mb_clapper.gd), a framed picture over the HUD
## shows the Grand Belfry's great door (the forecourt, belfry_forecourt) with its two empty niches; the east one blinks
## coral in the clapper's outline, the clapper flies up into it, the niche fills and chimes. The forecourt's door
## (luxel/islands/1/forecourt/bf_belfry_door.gd) draws the same niche and takes the clapper home when Wick arrives.

const DUR: float = 3.6
const DOOR_SHEET: String = "res://luxel/art/props/belfry_forecourt.json"
const NICHE_E: Vector2 = Vector2(32.0, -22.0)
const NICHE_W: Vector2 = Vector2(-32.0, -22.0)
const FLY_A: float = 0.9
const FLY_B: float = 2.0

var _t: float = 0.0
var _sheet: LxSpriteSheet = null
var _chimed: bool = false


static func show_over(host: Node) -> void:
	if host == null or not is_instance_valid(host):
		return
	var layer := CanvasLayer.new()
	layer.name = "ClapperVision"
	layer.layer = 24
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_to_group(&"lx_card_overlay") # a card in its own right: the HUD's named reward card steps aside (D10 HUDFLOW)
	var v := LxMbClapperVision.new()
	v.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(v)
	host.add_child(layer)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sheet = LxSpriteSheet.load_sheet(DOOR_SHEET)


func _process(delta: float) -> void:
	_t += delta
	if _t >= FLY_B and not _chimed:
		_chimed = true
		if Lx.audio != null:
			Lx.audio.play_sfx("prop_chime", Vector2.ZERO, false)
	if _t >= DUR:
		var p: Node = get_parent()
		(p if p is CanvasLayer else self).queue_free()
		return
	modulate.a = clampf(minf(_t / 0.25, (DUR - _t) / 0.4), 0.0, 1.0)
	queue_redraw()


func _clapper(p: Vector2, body: Color, hi: Color) -> void:
	var c: Vector2 = p.round()
	draw_rect(Rect2(c + Vector2(-1, -6), Vector2(2, 1)), hi)
	draw_rect(Rect2(c + Vector2(0, -5), Vector2(1, 5)), hi)
	for r: Rect2 in [Rect2(-2, 0, 4, 1), Rect2(-3, 1, 6, 3), Rect2(-2, 4, 4, 1)]:
		draw_rect(Rect2(c + r.position, r.size), body)


func _draw() -> void:
	var red: bool = LxHudFx.flash_reduced()
	var cx: float = roundf(LxView.width() * 0.5)
	if LxView.look: # the wide look draws this layer at the UI scale: centre on the real screen (round 2, UI.md Asks)
		cx = roundf(LxView.screen_rect(self).get_center().x)
	var box := Rect2(cx - 52.0, 12.0, 104.0, 62.0)
	draw_rect(Rect2(box.position + Vector2(1.0, box.size.y), Vector2(box.size.x, 1.0)), Color(LxPalette.PAL["void"] as Color, 0.7))
	draw_rect(box, Color(LxPalette.PAL["night"] as Color, 0.94)) # a 1 px drop, no 2 px dark frame (D3_UI.md)
	draw_rect(Rect2(box.position, Vector2(box.size.x, 1.0)), LxPalette.PAL["gold"] as Color)
	draw_rect(Rect2(box.position + Vector2(0.0, box.size.y - 1.0), Vector2(box.size.x, 1.0)), LxPalette.PAL["gold"] as Color)
	var o: Vector2 = Vector2(cx, box.end.y - 6.0)
	if _sheet != null:
		_sheet.draw_prop(self, o, "door_closed", 0.0)
	var coral: Color = LxPalette.PAL["coral"] as Color
	var dusk: Color = LxPalette.PAL["dusk"] as Color
	var ne: Vector2 = o + NICHE_E
	# the west niche stays an outline (the Undercroft's piece); the east one is the clapper's
	if _t < FLY_B:
		var blink: bool = red or sin(_t * 5.0) > -0.2 # slow: the niche glows and dims (was a 3 Hz blink)
		_clapper(ne, coral if blink else dusk, coral if blink else dusk)
		var k: float = clampf((_t - FLY_A) / (FLY_B - FLY_A), 0.0, 1.0)
		if _t >= FLY_A:
			var from: Vector2 = Vector2(cx, 92.0) # rises from Wick (the camera keeps him at the centre)
			var p: Vector2 = from.lerp(ne, k) + Vector2(0.0, -sin(k * PI) * 16.0)
			_clapper(p, LxPalette.PAL["apricot"] as Color, LxPalette.PAL["gold"] as Color)
	else:
		draw_rect(Rect2(ne + Vector2(-4.0, -5.0), Vector2(8.0, 11.0)), Color(coral, 0.45))
		_clapper(ne, coral, LxPalette.PAL["cream"] as Color)
		var u: float = clampf((_t - FLY_B) / 0.7, 0.0, 1.0)
		if u < 1.0 and not red:
			draw_arc(ne, roundf(6.0 + u * 14.0), 0.0, TAU, 16, Color(LxPalette.PAL["gold"] as Color, 1.0 - u), 1.0)

