class_name LxMnButlerGloves
extends LxLoreStone
## Clue #1 in the pantry safe (1:manor_r3): the Butler's white gloves folded on a silver salver, spotless (no brass
## dust), beside the pantry lock-up book whose last line is the dusk bell. Reads like a lore stone (string_id, signal,
## persist: the room's event sets `clue_butler`) but it sits on the safe's shelf, out of reach and undrawn until the
## safe is open (props.requires_flag), and gives off no light. Review: docs/fullgame/level_qa/manor_r3_review.md.
## Since D4M (the portrait safe redesign) Wick never has to fetch them: the safe lifts them off its shelf and flies them
## to him after Key 1 (`lifted` while in flight), and reading them on arrival takes them: once read they are gone from
## the shelf. Reading raises props.sets_flag (clue_butler) itself too, so the clue holds even when the room unloads.

const SHEET: String = "res://luxel/art/props/manor_pantry.json"

var requires_flag: String = ""
var delivering: bool = false ## the open safe is sending them to Wick: no prompt over the swinging door (PANTRY_WHEEL)
var lifted: bool = false: ## in flight to Wick (mn_pantry_safe draws them): not drawn on the shelf
	set(v):
		lifted = v
		queue_redraw()
var _sheet: LxSpriteSheet = null


func _toy_setup() -> void:
	super._toy_setup()
	requires_flag = str(props.get("requires_flag", "")).strip_edges()
	_sheet = LxSpriteSheet.load_sheet(SHEET)
	radius = 12.0
	_sync_active()


func _sync_active() -> void:
	var want: bool = requires_flag.is_empty() or (Lx.state != null and bool(Lx.state.story_flags.get(requires_flag, false)))
	if want != active:
		active = want
		queue_redraw()


func tick(dt: float) -> void:
	_sync_active()
	super.tick(dt)


func is_solid() -> bool:
	return false


func interact(actor: Node = null) -> bool:
	var ok: bool = super.interact(actor)
	if ok:
		raise_flag_prop()
		queue_redraw()
	return ok


func get_interact_prompt() -> String:
	return "" if (read_done or lifted or delivering) else super.get_interact_prompt()


func get_solid_rect() -> Rect2:
	return Rect2()


func get_light_pool() -> Vector4:
	return Vector4.ZERO


func _draw() -> void:
	if not active or read_done or lifted:
		return
	if _sheet == null:
		super._draw()
		return
	_sheet.draw_prop(self, Vector2.ZERO, "butler_gloves", 0.0)
	var red: bool = LxHudFx.flash_reduced()
	if _hover or (not red and fmod(_clock, 2.4) < 0.16):
		for p: Vector2 in [Vector2(-2.0, -4.0), Vector2(1.0, -5.0)]:
			draw_rect(Rect2(p, Vector2.ONE), PAL["cream"] as Color)
