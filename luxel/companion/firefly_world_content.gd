class_name LxFireflyWorldContent
extends Node2D
## Region hook for Pip: story reactions on arrival, Pip's first meeting on 2:overworld
## (LxPipMeeting, directed by the arrival scene LxPipIntro) and the eight hidden firefly spots (LxPipSecrets).
## Nectar Blooms, Pollen Relays, Perches, Shrine puzzles, the Terrarium and the Flight Trial stay retired.
## Kept as a clean interface so LxRegionLoader and LxDarknessLayer stay compatible.

static var active_instance: LxFireflyWorldContent = null

var current_island_id: int = -1
var current_region_id: String = ""
var has_terrarium: bool = false
var meeting: LxPipMeeting = null
var intro: LxPipIntro = null
var secret: LxPipSecrets = null


func _ready() -> void:
	z_index = 1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	active_instance = self


func _exit_tree() -> void:
	clear_content()
	if active_instance == self:
		active_instance = null


func setup_for_region(island_id: int, region_id: String, _region_loader: Node) -> void:
	active_instance = self
	clear_content()
	current_island_id = island_id
	current_region_id = region_id
	var rk: String = "%d:%s" % [island_id, region_id]
	if LxPipMeeting.wants_region(island_id, region_id):
		meeting = LxPipMeeting.new()
		meeting.name = "PipMeeting"
		add_child(meeting)
		meeting.begin()
		intro = LxPipIntro.new()
		intro.name = "PipIntro"
		add_child(intro)
		intro.setup(meeting)
	if LxFireflyState.SECRET_SPOTS.has(rk):
		secret = LxPipSecrets.new()
		secret.name = "PipSecret"
		add_child(secret)
		secret.setup(rk)
	LxPipStoryFx.on_region_entered(island_id, region_id)


func clear_content() -> void:
	has_terrarium = false
	if intro != null and is_instance_valid(intro): # before the meeting: it releases the hold, bars and camera
		remove_child(intro)
		intro.queue_free()
	intro = null
	if meeting != null and is_instance_valid(meeting):
		if LxPipMeeting.active == meeting:
			LxPipMeeting.active = null
		remove_child(meeting)
		meeting.queue_free()
	meeting = null
	if secret != null and is_instance_valid(secret):
		if Lx.companion is LxFireflyCompanion and (Lx.companion as LxFireflyCompanion).act_driver == secret:
			(Lx.companion as LxFireflyCompanion).act_driver = null
		remove_child(secret)
		secret.queue_free()
	secret = null


func tick(dt: float, player_pos: Vector2) -> void:
	if intro != null and is_instance_valid(intro) and Lx.player is LxWick:
		intro.tick(dt, Lx.player as LxWick)
	if secret != null and is_instance_valid(secret):
		secret.tick(dt, player_pos)


func is_sanctuary_buff_active() -> bool:
	return false


func on_pip_pass(_pip_pos: Vector2, _prev_pos: Vector2, _radius: float, _pip: Node) -> bool:
	return false


func try_interact(_actor: Node, _actor_pos: Vector2, _reach: float = 24.0) -> bool:
	return false


func get_interact_prompt_info(_actor_pos: Vector2, _reach: float = 24.0) -> Dictionary:
	return {}


func get_interact_prompt_near(_actor_pos: Vector2, _reach: float = 24.0) -> String:
	return ""


func find_nearest_sense_target(_from_pos: Vector2, _max_dist: float) -> Vector2:
	return Vector2.INF


func get_light_pools() -> Array[Vector4]:
	var out: Array[Vector4] = []
	if secret != null and is_instance_valid(secret):
		out.append(secret.get_light_pool())
	if intro != null and is_instance_valid(intro):
		out.append_array(intro.get_light_pools())
	return out
