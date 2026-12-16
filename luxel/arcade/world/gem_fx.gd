extends RefCounted
## The lantern's sip: a ring that closes into the glass each time Wick's lantern drinks a gem (small) or a star
## (large). It plays at the lantern and follows it; at most MAX play at once, the oldest giving way.

const LIGHT := preload("res://luxel/arcade/run/arcade_light.gd")
const MAX := 12

var _small = null ## LIGHT.LightSheet
var _large = null
var _sips: Array = [] ## [big: bool, age_ms]


func setup() -> void:
	var table = LIGHT.new()
	table._read_table()
	_small = table.sheets.get("sip_small")
	_large = table.sheets.get("sip_large")
	reset()


func reset() -> void:
	_sips.clear()


## A sip at the lantern (the gem's own position doesn't matter: the glass drinks it).
func drink(_at: Vector2, big: bool) -> void:
	if _sips.size() >= MAX:
		_sips.remove_at(0)
	_sips.append([big, 0.0])


func step(dt: float) -> void:
	var i := 0
	while i < _sips.size():
		var s: Array = _sips[i]
		s[1] = float(s[1]) + dt * 1000.0
		var sheet = _large if bool(s[0]) else _small
		if sheet == null or float(s[1]) >= float(sheet.total):
			_sips.remove_at(i)
		else:
			i += 1


func draw(ci: CanvasItem, lantern: Vector2) -> void:
	for s: Array in _sips:
		var sheet = _large if bool(s[0]) else _small
		if sheet == null:
			continue
		var fr: int = sheet.frame(float(s[1]))
		var size: Vector2 = sheet.size
		ci.draw_texture_rect_region(sheet.tex, Rect2(lantern.round() - (sheet.origin as Vector2), size),
			Rect2(fr * size.x, 0.0, size.x, size.y))
