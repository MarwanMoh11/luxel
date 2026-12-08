class_name LxPipStoryFx
extends RefCounted
## One-shot Pip speech-bubble story reactions on region arrival and Dawn Ending cameo.
## Strictly 20 Last Light colours (LxPalette.PAL) and integer pixel-snapped drawing.

const REGION_REACTIONS: Dictionary = {
	"0:overworld": {"key": "PIP_REACT_HUB", "sfx": "pip_happy"},
	"3:overworld": {"key": "PIP_REACT_I3", "sfx": "pip_curious"},
	"4:overworld": {"key": "PIP_REACT_I4", "sfx": "pip_curious"},
	"5:overworld": {"key": "PIP_REACT_I5", "sfx": "pip_happy"},
	"6:overworld": {"key": "PIP_REACT_I6", "sfx": "pip_curious"},
	"7:overworld": {"key": "PIP_REACT_I7", "sfx": "pip_whisper"},
	"8:overworld": {"key": "PIP_REACT_I8", "sfx": "pip_whisper"},
	"8:sanctum_r6": {"key": "PIP_REACT_HUSH", "sfx": "pip_whisper"},
}


static func on_region_entered(island_id: int, region_id: String) -> bool:
	if Lx.state == null or not LxFireflyState.is_joined() or LxHudFx.is_ceremony_active():
		return false
	var rk: String = "%d:%s" % [island_id, region_id]
	if not REGION_REACTIONS.has(rk):
		return false
	var spec: Dictionary = REGION_REACTIONS[rk] as Dictionary
	var key: String = str(spec.get("key", ""))
	var sfx: String = str(spec.get("sfx", "pip_chirp"))
	var flag: String = "pip_react:" + key
	if bool(Lx.state.story_flags.get(flag, false)):
		return false
	Lx.state.story_flags[flag] = true
	if Lx.companion != null and is_instance_valid(Lx.companion) and Lx.companion.has_method("show_bubble"):
		Lx.companion.call("show_bubble", key, sfx, 2.8, true)
	elif Lx.events != null:
		Lx.events.sfx_requested.emit(sfx, Vector2.ZERO, false)
	return true


static func draw_ending_pip(ci: CanvasItem, t: float) -> void:
	if Lx.state != null and not LxFireflyState.is_joined():
		return
	var pal: Dictionary = LxPalette.PAL
	var void_c: Color = pal["void"] as Color
	var tint: Dictionary = LxFireflyState.get_tint_colors()
	var c_core: Color = tint["core"] as Color
	var c_glow: Color = tint["glow"] as Color
	var c_wing: Color = tint["wing"] as Color
	var c_rim: Color = tint["rim"] as Color
	var fred: bool = LxHudFx.flash_reduced()
	# Gentle non-periodic drift beside Wick's lantern at dawn
	var hx: float = 34.0 if fred else roundf(34.0 + cos(t * 1.31) * 1.4 + sin(t * 2.17) * 0.8)
	var hy: float = 137.0 if fred else roundf(137.0 + sin(t * 1.73) * 1.1 + cos(t * 2.91) * 0.7)
	var c := Vector2(hx, hy)
	var flap: float = 0.0 if fred else (1.0 if (int(floorf(t * 13.0)) % 2 == 0) else -1.0)

	ci.draw_rect(Rect2(c + Vector2(-4.0, -3.0 + flap), Vector2(3.0, 3.0)), void_c)
	ci.draw_rect(Rect2(c + Vector2(1.0, -3.0 - flap), Vector2(3.0, 3.0)), void_c)
	ci.draw_rect(Rect2(c + Vector2(-2.0, -2.0), Vector2(5.0, 6.0)), void_c)
	ci.draw_rect(Rect2(c + Vector2(-3.0, -2.0 + flap), Vector2(2.0, 1.0)), c_wing)
	ci.draw_rect(Rect2(c + Vector2(2.0, -2.0 - flap), Vector2(2.0, 1.0)), c_wing)
	ci.draw_rect(Rect2(c + Vector2(-1.0, -1.0), Vector2(3.0, 2.0)), c_rim)
	ci.draw_rect(Rect2(c + Vector2(-1.0, 1.0), Vector2(3.0, 2.0)), c_glow)
	ci.draw_rect(Rect2(c + Vector2(0.0, 1.0), Vector2(1.0, 2.0)), c_core)

	for i: int in range(2):
		var u: float = (0.35 + float(i) * 0.35) if fred else fmod(t * 0.52 + float(i) * 0.5, 1.0)
		var mx: float = roundf(c.x + 2.0 + u * 8.0 + (0.0 if fred else sin(t * 1.9 + float(i) * 2.4) * 1.4))
		var my: float = roundf(c.y - 3.0 - u * 12.0)
		ci.draw_rect(Rect2(mx, my, 1.0, 1.0), c_core if u < 0.35 else (c_glow if i == 0 else (pal["gold"] as Color)))


static func draw_results_pip_badge(_ci: CanvasItem, _panel: Rect2, _t: float) -> void:
	# Nectar & charms summary badge retired; kept as no-op for ending_art.gd compatibility.
	pass
