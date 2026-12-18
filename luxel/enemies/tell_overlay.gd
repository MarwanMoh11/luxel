class_name LxTellOverlay
extends Node2D
## Where the danger shapes of every foe and boss tell are painted (D4H WARNINGS, docs/fullgame/compete/work/D4H_WARNINGS.md):
##   - the ABOVE layer (a world-space CanvasLayer over the darkness, DEMO_STANDARDS section 6: "tells, danger shapes ...
##     are never dimmed") carries their glowing rims and ripples, so a shape reads on the darkest floor.
##     Since D4L WARNSTYLE it carries their washes too (the night swallowed them, leaving a bare outline), cut out under
##     the drawn bodies of the foes drawing shapes and of Wick (tell_clip.gdshader), so they still lie under the actors;
##   - the GROUND layer (a node in the world at z -1: over the floor and its decals, under every y-sorted actor, Wick
##     included) carries a faint spill of each shape onto the floor round it (Pipistrello paints its warnings under the
##     actors the same way).
## A foe still calls LxTellFx.zone_* from its own _draw with its own local points; LxTellFx turns them into world points
## and pushes them here under the foe's id. Each owner's list is replaced on its next redraw (its `draw` signal fires
## before its _draw), so a shape lives exactly as long as the foe keeps drawing it: nothing lags, nothing lingers.
## Painting is LxTellPaint (one GPU primitive per row; dithered rows on a child item, palette colours only). Drawing only: no timer, hitbox or hit is read here.

const LAYER: int = 6 # above the darkness (5), below the HUD (10), as the dusk-stun and reward-drop overlays
const LAYER_NAME: String = "GazeOverlay" # the world-overlay name the capture tools keep visible (trailer, room atlases)

const GROUND_Z: int = -1 # over the ground decals (-2), under the y-sorted world (0)
const CLIP_SHADER: Shader = preload("res://luxel/enemies/tell_clip.gdshader")
const MAX_BOXES: int = 32 # tell_clip.gdshader's array

static var _inst: LxTellOverlay = null # above the night: edges
static var _ground: LxTellOverlay = null # in the world under the actors: fills

var under: bool = false

var _lists: Dictionary = {} # owner instance id -> {"ep": int, "cmds": Array}
var _dither_mat: ShaderMaterial = null # above the night only: the material of the child item the dithered rows go on
var _dither: RID = RID()
var _dither_parent: RID = RID() # the canvas item the dither item hangs under (this node, or the PIXTELLS painter)
var _clip_mat: ShaderMaterial = null # above the night only: the body cut-out (on this node, or on the painter)
var _pix: LxTellPix = null # PIXTELLS: the game-resolution painter while the world is drawn bigger than its pixels
var _epoch: Dictionary = {} # owner instance id -> its redraw count since it first drew a shape
var _brain_of: Dictionary = {} # D7 RIMREAD: owner instance id -> the LxEnemyBrain it draws for (itself or an ancestor), 0 = none

## D7 RIMREAD (docs/fullgame/compete/work/D7_RIMREAD.md): who is telling right now, so the warning is tied to its owner.
## brain instance id -> [process frame last painted, locked (a cream rim: the lock or the strike)]. LxFoeLights reads it
## to light the owner's whole edge rose (cream once locked) for as long as its shape shows; the edge cue below points
## at an owner drawing a shape from off screen. Drawing only.
static var telling: Dictionary = {}
const CUE_INSET: float = 5.0 ## px in from the screen edge where the off-frame cue sits
const CUE_REACH: float = 64.0 ## a shape this far off screen still earns a cue (it is about to sweep in)
const CUE_NEAR: float = 240.0 ## or its owner this near Wick
const CUE_BEYOND: float = 32.0
static var cues: Array[Vector2] = [] ## the edge cues drawn on the last paint (world points; tests read it) ## a shape no foe owns earns a cue when its far end is this far beyond the frame


## Queues one paint command for `owner` (a CanvasItem drawing its tell this frame), in world (canvas) coordinates, on the
## ground layer (`under`) or above the night. False when that layer can't exist (no tree, no world): the caller then
## paints straight onto the owner.
## Which layers an owner paints on, resolved once per owner per frame (a shape pushes a dozen commands).
static var _c_id: int = 0
static var _c_frame: int = -1
static var _c_above: LxTellOverlay = null
static var _c_ground: LxTellOverlay = null


static func push(owner: CanvasItem, cmd: Array, under_actors: bool = false) -> bool:
	_resolve(owner)
	var o: LxTellOverlay = _c_ground if under_actors else _c_above
	if o == null:
		return false
	o._add(owner, cmd)
	return true


static func _resolve(owner: CanvasItem) -> void:
	var fr: int = Engine.get_process_frames()
	var id: int = owner.get_instance_id() if owner != null else 0
	if id != _c_id or fr != _c_frame or not _alive(_c_above) or (_c_ground != null and not _alive(_c_ground)):
		_c_id = id
		_c_frame = fr
		_c_above = _for(owner)
		_c_ground = _ground_for(owner)


## Whether `owner` has a layer above the night to paint on (else LxTellFx paints onto it).
static func has_layer(owner: CanvasItem) -> bool:
	_resolve(owner)
	return _c_above != null


## A whole shape's commands at once (LxTellFx._flush). False when the layer above the night can't exist: the caller
## paints the shape onto its owner. Spills with no ground layer (a canvas above the world) go above with the rest.
static func push_many(owner: CanvasItem, above: Array, ground: Array) -> bool:
	_resolve(owner)
	if _c_above == null:
		return false
	if not ground.is_empty():
		if _c_ground != null:
			_c_ground._add_many(owner, ground)
		else:
			above.append_array(ground)
	_c_above._add_many(owner, above)
	return true


static func _alive(o: LxTellOverlay) -> bool:
	return o != null and is_instance_valid(o) and not o.is_queued_for_deletion()


static func _for(owner: CanvasItem) -> LxTellOverlay:
	if owner == null or not owner.is_inside_tree():
		return null
	var vp: Viewport = owner.get_viewport()
	if vp == null:
		return null
	if _alive(_inst):
		var lay: Node = _inst.get_parent()
		if lay != null and lay.get_parent() == vp:
			return _inst
		if lay != null and lay.get_parent() == null:
			return _inst # still waiting for its deferred add
	var cl := CanvasLayer.new()
	cl.name = LAYER_NAME
	cl.layer = LAYER
	cl.follow_viewport_enabled = true
	var o := LxTellOverlay.new()
	o.name = "TellOverlay"
	o.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new() # D4L: never over the bodies of the foes drawing shapes, nor Wick's
	m.shader = CLIP_SHADER
	o.material = m
	o._clip_mat = m
	o._dither_mat = ShaderMaterial.new() # its dithered rows: the same cut-out, and only the world checker's even pixels
	o._dither_mat.shader = CLIP_SHADER
	o._dither_mat.set_shader_parameter("dither", true)
	cl.add_child(o)
	vp.add_child.call_deferred(cl) # never inside another node's draw
	_inst = o
	return o


## The ground layer lives in the world node (Lx.world) the owner belongs to; none for an owner outside it.
static func _ground_for(owner: CanvasItem) -> LxTellOverlay:
	if owner == null or not owner.is_inside_tree():
		return null
	var w: Node = Lx.world
	if w == null or not is_instance_valid(w) or not (w is Node2D) or not w.is_ancestor_of(owner):
		return null
	if owner.get_canvas() != (w as Node2D).get_canvas():
		return null # drawn on a layer above the world (a boss's blackout overlay): its fills stay on that layer
	if _alive(_ground) and (_ground.get_parent() == w or (_ground.get_parent() == null and _ground.get_meta(&"lx_for", null) == w)):
		return _ground
	var o := LxTellOverlay.new()
	o.name = "TellGround"
	o.under = true
	o.z_index = GROUND_Z
	o.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	o.set_meta(&"lx_for", w)
	w.add_child.call_deferred(o)
	_ground = o
	return o


## Big screens A2: with render interpolation on, every owner showing a shape redraws each rendered frame (its _draw then
## pushes the shape from where it is drawn), so a shape never trails its foe between ticks. Off: nothing (as before).
func _process(_d: float) -> void:
	_pix_sync()
	if under or not LxInterpDraw.on(): # the layer above the night asks for both layers' owners
		return
	for id: Variant in _lists.keys():
		if int((_lists[id] as Dictionary)["ep"]) == int(_epoch.get(id, -1)):
			var o: Object = instance_from_id(int(id))
			if o is CanvasItem and (o as CanvasItem).is_visible_in_tree():
				(o as CanvasItem).queue_redraw()
	var g: LxTellOverlay = _ground if _alive(_ground) else null
	if g != null:
		for id: Variant in g._lists.keys():
			var o2: Object = instance_from_id(int(id))
			if o2 is CanvasItem and (o2 as CanvasItem).is_visible_in_tree() and int((g._lists[id] as Dictionary)["ep"]) == int(g._epoch.get(id, -1)):
				(o2 as CanvasItem).queue_redraw()


func _exit_tree() -> void:
	if _dither.is_valid():
		RenderingServer.free_rid(_dither)
		_dither = RID()
	if _inst == self:
		_inst = null
	if _ground == self:
		_ground = null


func _add(owner: CanvasItem, cmd: Array) -> void:
	_add_many(owner, [cmd])


func _add_many(owner: CanvasItem, cmds: Array) -> void:
	var id: int = owner.get_instance_id()
	if not _epoch.has(id):
		_epoch[id] = 1 # its draw signal for this frame already fired: this draw is epoch 1
		owner.draw.connect(_on_owner_draw.bind(id))
		owner.visibility_changed.connect(queue_redraw)
		owner.tree_exiting.connect(_forget.bind(id))
		_brain_of[id] = _find_brain(owner)
	var ep: int = int(_epoch[id])
	var l: Variant = _lists.get(id)
	if l == null or int((l as Dictionary)["ep"]) != ep:
		_lists[id] = {"ep": ep, "cmds": cmds.duplicate()}
	else:
		((l as Dictionary)["cmds"] as Array).append_array(cmds)
	queue_redraw()


## The owner is redrawing: whatever it pushed last time is stale until it pushes again.
func _on_owner_draw(id: int) -> void:
	_epoch[id] = int(_epoch.get(id, 0)) + 1
	queue_redraw()


func _forget(id: int) -> void:
	var owner: Object = instance_from_id(id)
	if owner != null and owner is CanvasItem:
		var ci: CanvasItem = owner as CanvasItem
		for sig: Array in [[ci.draw, _on_owner_draw], [ci.visibility_changed, queue_redraw], [ci.tree_exiting, _forget]]:
			for con: Dictionary in (sig[0] as Signal).get_connections():
				var cb: Callable = con["callable"] as Callable
				if cb.get_object() == self and cb.get_method() == (sig[1] as Callable).get_method():
					(sig[0] as Signal).disconnect(cb)
	_lists.erase(id)
	_epoch.erase(id)
	_brain_of.erase(id)
	queue_redraw()


## The foe a tell's owner draws for: the owner itself, or the nearest LxEnemyBrain above it (a boss's draw child).
static func _find_brain(owner: Node) -> int:
	var n: Node = owner
	for _i: int in 4:
		if n == null:
			break
		if n is LxEnemyBrain:
			return n.get_instance_id()
		n = n.get_parent()
	return 0


## D7 RIMREAD: 0 = not telling, 1 = a danger shape shows, 2 = it is locked or striking (its rim went cream). Fresh for
## two frames after the shape was last painted (the rims tick before the draw).
static func tell_state(brain: Object) -> int:
	if brain == null:
		return 0
	var t: Variant = telling.get(brain.get_instance_id())
	if t == null or Engine.get_process_frames() - int((t as Array)[0]) > 2:
		return 0
	return 2 if bool((t as Array)[1]) else 1


static var paint_usec: int = 0 ## total time spent painting shapes (both layers), for tell_perf_probe


func _draw() -> void:
	if _pix != null and is_instance_valid(_pix): # PIXTELLS: the shapes are painted at game resolution, shown here
		_pix.track(self)
		var any: bool = _any_live()
		_pix.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if any else SubViewport.UPDATE_DISABLED
		if any:
			if under:
				draw_set_transform_matrix(get_global_transform().affine_inverse())
			draw_texture_rect(_pix.vp.get_texture(), _pix.rect(), false)
		_pix.queue_redraw()
		return
	paint_into(self)


## PIXTELLS (DEMO_STANDARDS section 6): while this overlay's world is drawn bigger than its game pixels (the big canvas,
## a cutscene's zoom), its shapes go to an LxTellPix painter one texel per game pixel, so they step like pixel art;
## back on the classic canvas the painter goes and this node paints itself exactly as before.
func _pix_sync() -> void:
	var want: bool = LxTellPix.wanted(self)
	var on: bool = _pix != null and is_instance_valid(_pix)
	if want and not on:
		_pix = LxTellPix.make(self)
		_pix.material = _clip_mat
		material = LxTellPix.premult()
		queue_redraw()
	elif on and not want:
		if _dither.is_valid():
			RenderingServer.canvas_item_set_parent(_dither, get_canvas_item())
			_dither_parent = get_canvas_item()
		_pix.vp.queue_free()
		_pix = null
		material = _clip_mat
		queue_redraw()
	elif on:
		var w: Array = _pix.where(self)
		if w[0] != _pix.origin or w[1] != _pix.px:
			queue_redraw()


## Any owner still drawing a shape this frame.
func _any_live() -> bool:
	for id: Variant in _lists.keys():
		if int((_lists[id] as Dictionary)["ep"]) == int(_epoch.get(id, -1)):
			return true
	return false


## Paints every live shape onto `ci`: this node (classic canvas) or its PIXTELLS painter (world coordinates as is).
func paint_into(ci: CanvasItem) -> void:
	var t0: int = Time.get_ticks_usec()
	_paint_all(ci)
	paint_usec += Time.get_ticks_usec() - t0


func _paint_all(ci: CanvasItem) -> void:
	if under and ci == self: # commands are in world (canvas) coordinates; this node sits somewhere in the world
		draw_set_transform_matrix(get_global_transform().affine_inverse())
	var live: Array[Array] = []
	var boxes: Array[Vector4] = []
	for id: Variant in _lists.keys():
		var l: Dictionary = _lists[id] as Dictionary
		if int(l["ep"]) != int(_epoch.get(id, -1)):
			continue # the owner redrew without this shape: the tell is over
		var owner: Object = instance_from_id(int(id))
		if owner == null or not (owner is CanvasItem) or not (owner as CanvasItem).is_visible_in_tree():
			continue
		live.append(l["cmds"] as Array)
		if not under:
			_note_telling(int(id), l["cmds"] as Array)
		for cmd: Variant in (l["cmds"] as Array): # D4L: the drawn bodies the shapes lie under (LxTellFx K_CLIP)
			if int((cmd as Array)[0]) == LxTellFx.K_CLIP:
				for b: Rect2 in ((cmd as Array)[1] as Array):
					if boxes.size() < MAX_BOXES and not boxes.has(Vector4(b.position.x, b.position.y, b.size.x, b.size.y)):
						boxes.append(Vector4(b.position.x, b.position.y, b.size.x, b.size.y))
	if not under: # D10 TELLS2: every foe's body near the shapes stays clear of the washes (floor effects under actors)
		LxTellReach.add_bystanders(live, boxes, MAX_BOXES)
	if _dither_mat != null and not _dither.is_valid():
		_dither = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_material(_dither, _dither_mat.get_rid())
	if _dither.is_valid():
		if _dither_parent != ci.get_canvas_item():
			_dither_parent = ci.get_canvas_item()
			RenderingServer.canvas_item_set_parent(_dither, _dither_parent)
		RenderingServer.canvas_item_clear(_dither)
	var mk: LxActorMask = LxActorLight.mask() if LxActorLight.sent else null # bodies by their drawn pixels, not boxes
	for mat: Variant in [_clip_mat, _dither_mat]:
		if mat is ShaderMaterial:
			(mat as ShaderMaterial).set_shader_parameter("act_on", mk != null)
			if mk != null:
				(mat as ShaderMaterial).set_shader_parameter("act_mask", mk.get_texture())
				(mat as ShaderMaterial).set_shader_parameter("act_origin", mk.origin)
			(mat as ShaderMaterial).set_shader_parameter("box_count", boxes.size())
			if not boxes.is_empty():
				var pk := PackedVector4Array(boxes)
				pk.resize(MAX_BOXES) # the shader's array is fixed; box_count says how many count
				(mat as ShaderMaterial).set_shader_parameter("boxes", pk)
	for cmds: Array in live:
		for cmd: Variant in cmds:
			LxTellPaint.paint(ci, cmd as Array, _dither)
	if not under:
		_edge_cues(ci)


## Records that the owner `id` showed a shape this frame (and whether its rim is cream: locked or striking).
func _note_telling(id: int, cmds: Array) -> void:
	var bid: int = int(_brain_of.get(id, 0))
	if bid == 0:
		return
	var locked: bool = _is_locked(cmds)
	var fr: int = Engine.get_process_frames()
	var prev: Variant = telling.get(bid)
	if prev != null and int((prev as Array)[0]) == fr:
		locked = locked or bool((prev as Array)[1])
	telling[bid] = [fr, locked, id]


## D7 RIMREAD: a sweep or blow whose owner stands beyond the frame gets a cue on the screen edge toward it (blind
## round 5, C #5: "crossing sweeps can enter from beyond the frame"): a rose chevron with a dark rim, cream once
## locked, from the tell's first frame to its strike. Not the Curfew Keeper (his own off-screen markers).
func _edge_cues(ci: CanvasItem) -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var view: Rect2 = vp.get_canvas_transform().affine_inverse() * LxPresent.veil_rect(vp, vp.get_visible_rect().size) # the seen view (not the fill's margin)
	var wick: Vector2 = view.get_center()
	if Lx.player != null and is_instance_valid(Lx.player):
		wick = (Lx.player as Node2D).global_position
	var done: Dictionary = {}
	cues.clear()
	for id: Variant in _lists.keys():
		var l: Dictionary = _lists[id] as Dictionary
		if int(l["ep"]) != int(_epoch.get(id, -1)):
			continue
		var owner: Object = instance_from_id(int(id))
		if owner == null or not (owner is CanvasItem) or not (owner as CanvasItem).is_visible_in_tree():
			continue
		var bid: int = int(_brain_of.get(id, 0))
		var b: Object = instance_from_id(bid) if bid != 0 else null
		if b is LxCurfewKeeperBrain or (bid != 0 and done.has(bid)):
			continue
		var cmds: Array = l["cmds"] as Array
		var shape: Rect2 = _cmds_rect(cmds)
		if shape.size == Vector2.ZERO:
			continue
		var locked: bool = _is_locked(cmds)
		if b is LxEnemyBrain:
			var e: LxEnemyBrain = b as LxEnemyBrain
			var feet: Vector2 = e.global_position
			var body: Vector2 = feet + Vector2(0.0, -maxf(6.0, e.body_radius))
			if view.grow(-2.0).has_point(feet) or view.grow(-2.0).has_point(body):
				continue # on screen: its own rim carries it
			if feet.distance_to(wick) > CUE_NEAR and not shape.intersects(view.grow(CUE_REACH)):
				continue
			done[bid] = true
			_cue(ci, view, body, locked)
		else:
			# a shape drawn by no foe on screen (a boss's overlay: the Chandelier's crossing lanes): when it reaches
			# well beyond the frame, the cue sits toward its far end, where the sweep comes from
			if not shape.intersects(view.grow(CUE_REACH)):
				continue
			var far: Vector2 = _far_point(cmds, view)
			if _beyond(far, view) < CUE_BEYOND:
				continue
			_cue(ci, view, far, locked)


## How far `p` lies outside `view` (0 inside).
static func _beyond(p: Vector2, view: Rect2) -> float:
	return maxf(0.0, maxf(maxf(view.position.x - p.x, p.x - view.end.x), maxf(view.position.y - p.y, p.y - view.end.y)))


## The point of a shape furthest outside the view: a polygon's or line's vertices; a ring only by its centre, and only
## when that centre is off frame (a big ring round Wick spills past the edges without coming from anywhere).
static func _far_point(cmds: Array, view: Rect2) -> Vector2:
	var best: Vector2 = view.get_center()
	var bd: float = -1.0
	for cv: Variant in cmds:
		var cmd: Array = cv as Array
		if cmd[1] is PackedVector2Array:
			for p: Vector2 in (cmd[1] as PackedVector2Array):
				var d: float = _beyond(p, view)
				if d > bd:
					bd = d
					best = p
		elif cmd[1] is Vector2:
			var c: Vector2 = cmd[1] as Vector2
			var d2: float = _beyond(c, view)
			if d2 > bd:
				bd = d2
				best = c
	return best


## Whether a shape's rim is cream (locked or striking).
static func _is_locked(cmds: Array) -> bool:
	var cream: Color = LxPalette.PAL["cream"] as Color
	for cv: Variant in cmds:
		var cmd: Array = cv as Array
		var k: int = int(cmd[0])
		if (k == LxTellFx.K_LINE or k == LxTellFx.K_CIRC) and cmd.back() is Color and (int(cmd[3]) & LxTellReach.F_FRONT) == 0:
			var c: Color = cmd.back() as Color # (a travelling front's cream is not the lock: D10 TELLS2)
			if c.a > 0.5 and absf(c.r - cream.r) + absf(c.g - cream.g) + absf(c.b - cream.b) < 0.05:
				return true
	return false


## The bounds of a shape's commands (world space).
static func _cmds_rect(cmds: Array) -> Rect2:
	var r: Rect2 = Rect2()
	var first: bool = true
	for cv: Variant in cmds:
		var cmd: Array = cv as Array
		var k: int = int(cmd[0])
		var b: Rect2
		if cmd[1] is PackedVector2Array and (cmd[1] as PackedVector2Array).size() > 0:
			var pts: PackedVector2Array = cmd[1] as PackedVector2Array
			b = Rect2(pts[0], Vector2.ZERO)
			for p: Vector2 in pts:
				b = b.expand(p)
		elif cmd[1] is Vector2 and cmd.size() > 2 and (k == LxTellFx.K_DISC or k == LxTellFx.K_CIRC or k == LxTellFx.K_GDISC):
			var rr: float = float(cmd[2])
			b = Rect2(cmd[1] as Vector2 - Vector2(rr, rr), Vector2(rr, rr) * 2.0)
		else:
			continue
		r = b if first else r.merge(b)
		first = false
	return r


## One chevron on the screen edge, on the line from the screen's centre to `at`, pointing out toward it.
func _cue(ci: CanvasItem, view: Rect2, at: Vector2, locked: bool) -> void:
	var c: Vector2 = view.get_center()
	var d: Vector2 = at - c
	if d.length() < 1.0:
		return
	var inner: Rect2 = view.grow(-CUE_INSET)
	var tx: float = INF if absf(d.x) < 0.001 else ((inner.end.x if d.x > 0.0 else inner.position.x) - c.x) / d.x
	var ty: float = INF if absf(d.y) < 0.001 else ((inner.end.y if d.y > 0.0 else inner.position.y) - c.y) / d.y
	var p: Vector2 = (c + d * minf(tx, ty)).round()
	cues.append(p)
	var u: Vector2 = d.normalized()
	var n: Vector2 = Vector2(-u.y, u.x)
	var pal: Dictionary = LxPalette.PAL
	var tip: Vector2 = p + u * 3.0
	var tri := PackedVector2Array([tip, p - u * 3.0 + n * 4.0, p - u * 1.0, p - u * 3.0 - n * 4.0])
	var rim := PackedVector2Array([tip + u, p - u * 4.0 + n * 5.0, p - u * 2.0, p - u * 4.0 - n * 5.0])
	ci.draw_colored_polygon(rim, Color(pal["void"] as Color, 0.85))
	ci.draw_colored_polygon(tri, (pal["cream"] if locked else pal["rose"]) as Color)
	var back: Vector2 = (p - u * 7.0).round() # a second, dimmer chevron behind it: "from there, coming in"
	ci.draw_colored_polygon(PackedVector2Array([back + u * 2.0, back - u * 2.0 + n * 3.0, back - u * 0.5, back - u * 2.0 - n * 3.0]),
		Color(pal["wine"] as Color, 0.9))


## Shapes currently on screen (for checks): owner id -> number of paint commands.
func live_counts() -> Dictionary:
	var out: Dictionary = {}
	for id: Variant in _lists.keys():
		var l: Dictionary = _lists[id] as Dictionary
		if int(l["ep"]) == int(_epoch.get(id, -1)):
			out[id] = (l["cmds"] as Array).size()
	return out


static func instance(under_actors: bool = false) -> LxTellOverlay:
	var o: LxTellOverlay = _ground if under_actors else _inst
	return o if (o != null and is_instance_valid(o)) else null
