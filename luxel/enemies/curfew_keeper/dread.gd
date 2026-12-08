extends CanvasLayer
## The Curfew Keeper's dread (FRONTIER_GUARDIAN.md R2.2, R2.7): a screen-space cold vignette and dim that close in
## when Wick steps into its yard, plus the music switches (dead air, keeper_dread / _p2, the region's own music back).
## Layer 6: over the darkness layer (5), under the sold-settings FX (7) and the HUD (10). Palette colours only;
## flash_reduced keeps it 30% lighter. No text.

const LAYER: int = 6
const BAND_MAX: float = 26.0
const DIM_MAX: float = 0.22

var keeper: LxCurfewKeeperBrain = null
var level: float = 0.0 # keeper.dread_shown (eased in sim time by the brain)
var _canvas: Node2D = null


static func attach(k: LxCurfewKeeperBrain) -> CanvasLayer:
	var layer: CanvasLayer = (load("res://luxel/enemies/curfew_keeper/dread.gd") as GDScript).new() as CanvasLayer
	layer.set("keeper", k)
	layer.name = "KeeperDread"
	k.add_child(layer)
	return layer


func _ready() -> void:
	layer = LAYER
	_canvas = Node2D.new()
	add_child(_canvas)
	_canvas.draw.connect(_paint)


func _process(_dt: float) -> void:
	level = keeper.dread_shown if (keeper != null and is_instance_valid(keeper)) else 0.0
	visible = level > 0.004 and _in_play_flow()
	if visible and _canvas != null:
		_canvas.queue_redraw()


func _paint() -> void:
	var fred: bool = LxHudFx.flash_reduced()
	var lv: float = level * (0.7 if fred else 1.0)
	var sr: Rect2 = LxView.screen_rect(_canvas) # the real view, wherever the layer sits
	var sz: Vector2 = sr.size
	var pal: Dictionary = LxEnemyBrain.PAL
	var scream: float = 0.0
	if keeper != null and is_instance_valid(keeper) and keeper.scream_t >= 0.0 and keeper.scream_t < 0.6:
		scream = (1.0 - keeper.scream_t / 0.6) * (0.5 if fred else 1.0)
	var dim: float = clampf(DIM_MAX * lv + 0.10 * scream, 0.0, 0.4)
	_canvas.draw_rect(sr, Color(pal["void"] as Color, dim))
	# Graded bands from the edges inward: void outside, night (cold) on the inner edge.
	var band: float = roundf(BAND_MAX * lv)
	if band < 1.0:
		return
	var steps: int = 4
	var bw: float = maxf(1.0, roundf(band / float(steps)))
	for i: int in range(steps):
		var inset: float = bw * float(i)
		var a: float = lv * (0.78 - 0.17 * float(i))
		var col: Color = Color((pal["night"] if i == steps - 1 else pal["void"]) as Color, a)
		var r := Rect2(sr.position + Vector2(inset, inset), sz - Vector2(inset, inset) * 2.0)
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			break
		_canvas.draw_rect(Rect2(r.position, Vector2(r.size.x, bw)), col)
		_canvas.draw_rect(Rect2(Vector2(r.position.x, r.end.y - bw), Vector2(r.size.x, bw)), col)
		_canvas.draw_rect(Rect2(Vector2(r.position.x, r.position.y + bw), Vector2(bw, r.size.y - bw * 2.0)), col)
		_canvas.draw_rect(Rect2(Vector2(r.end.x - bw, r.position.y + bw), Vector2(bw, r.size.y - bw * 2.0)), col)
	# Corners close in further: a stepped void wedge in each.
	var cw: float = roundf(band * 1.4)
	var wedge: Color = Color(pal["void"] as Color, lv * 0.45)
	for left: bool in [true, false]:
		for top: bool in [true, false]:
			for s: int in range(3):
				var w: float = roundf(cw * (1.0 - float(s) / 3.0))
				var x: float = sr.position.x if left else sr.end.x - w
				var y: float = band + bw * float(s) if top else sz.y - band - bw * float(s + 1)
				_canvas.draw_rect(Rect2(x, y, w, bw), wedge)


# ---- music (no pack boss meta: the brain switches it here) ------------------------------------------------

static func music_cut() -> void:
	if Lx.audio != null and is_instance_valid(Lx.audio):
		Lx.audio.silence_music(0.15)


static func music_cue(p2: bool) -> void:
	if Lx.audio != null and is_instance_valid(Lx.audio):
		Lx.audio.play_cue("keeper_dread_p2" if p2 else "keeper_dread")


## The region's own music, the way a room load starts it (main.gd: start_region_music with the room's data).
static func music_restore() -> void:
	if Lx.audio == null or not is_instance_valid(Lx.audio) or Lx.state == null:
		return
	var rd: Dictionary = {}
	if Lx.world != null and is_instance_valid(Lx.world) and Lx.world.get("region_data") is Dictionary:
		rd = Lx.world.get("region_data") as Dictionary
	Lx.audio.start_region_music(Lx.state.island_id, Lx.state.region_id, rd)


## Main.Flow PLAY, PAUSE, MAP or DEATH: never over the title, intro, shop, ending or credits.
func _in_play_flow() -> bool:
	if Lx.root == null or not is_instance_valid(Lx.root):
		return true
	var f: Variant = Lx.root.get("flow")
	return not (f is int) or [2, 3, 4, 6].has(int(f))
