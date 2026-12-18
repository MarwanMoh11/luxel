class_name LxKeeperCloakPickup
extends LxInteractable
## The Keeper's cloak resting on Bell Isle's Sundial Plaza after Beat 12a's descent.
## Shows native E: TAKE prompt; interacting starts the pickup ceremony, sets FLAG_CLOAK & FLAG_CLOAK_ON,
## and unlocks THE KEEPER in Luxel Arcade.

const ITEM_ID: String = "fin_keeper_cloak_pickup"
const PLAZA_POS: Vector2 = LxEpilogue.CLOAK_POS

var taken: bool = false
var on_take: Callable = Callable()


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "keeper_cloak_pickup"
	radius = 22.0
	taken = LxFinale.flag(LxFinale.FLAG_CLOAK)
	active = not taken
	visible = not taken
	z_index = 4
	queue_redraw()


func tick(dt: float) -> void:
	super.tick(dt)
	if taken or not visible:
		return
	if LxFinale.flag(LxFinale.FLAG_CLOAK):
		taken = true
		active = false
		visible = false
		return
	queue_redraw()


func interact(_actor: Node = null) -> bool:
	if taken or not active:
		return false
	taken = true
	active = false
	visible = false
	queue_redraw()
	if on_take.is_valid():
		on_take.call()
	else:
		LxEpilogue.start_cloak_pickup_ceremony(region, Lx.player as LxWick)
	return true


func get_interact_prompt() -> String:
	return "PROMPT_PICKUP" if (active and not taken and visible) else ""


func get_light_pool() -> Vector4:
	if not visible or taken:
		return Vector4.ZERO
	return Vector4(pos.x, pos.y - 4.0, 30.0, 0.55)


func _draw() -> void:
	if not visible or taken:
		return
	LxEpilogueDraw.draw_cloak_item(self, Vector2.ZERO, 0.0, true, _clock, LxHudFx.flash_reduced())


static func spawn_in_region(reg: Node, at: Vector2 = PLAZA_POS, cb: Callable = Callable()) -> LxKeeperCloakPickup:
	if reg == null or not is_instance_valid(reg) or LxFinale.flag(LxFinale.FLAG_CLOAK):
		return null
	if reg.has_method("find_interactable"):
		var existing: Variant = reg.call("find_interactable", ITEM_ID)
		if existing is LxKeeperCloakPickup and is_instance_valid(existing):
			(existing as LxKeeperCloakPickup).on_take = cb
			return existing as LxKeeperCloakPickup
	var item := LxKeeperCloakPickup.new()
	item.region = reg
	item.island_id = int(reg.get("current_island_id")) if reg.get("current_island_id") != null else 1
	item.region_id = str(reg.get("current_region_id")) if reg.get("current_region_id") != null else "overworld"
	item.on_take = cb
	item.setup({"id": ITEM_ID, "kind": "keeper_cloak_pickup", "pos": [at.x, at.y]})
	var root_v: Variant = reg.get("_interactables_root")
	if root_v is Node and is_instance_valid(root_v):
		(root_v as Node).add_child(item)
	else:
		reg.add_child(item)
	var list_v: Variant = reg.get("_interactables")
	if list_v is Array:
		(list_v as Array).append(item)
	var by_id_v: Variant = reg.get("_interactables_by_id")
	if by_id_v is Dictionary:
		(by_id_v as Dictionary)[ITEM_ID] = item
	return item
