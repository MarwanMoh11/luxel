extends RefCounted
## MAWFIX (beat 10): the Keeper OPENS HIS MOUTH. His bell/hood cap gapes into the fanged maw of his own `eat` swallow,
## front-on, the light he ate blazing in his throat (sheet rows maw_open / maw_hold / maw_strain / maw_burst, made by
## tools/epic/creatures/curfew_keeper.py). Marwan, on SKYFIX's split halves: "the keeper should have the mouth open
## ... You have to fire the beam into the hood cap". He turns to Wick, roars as the cap splits open top to bottom like
## jaws, and looms 1x -> 2x. In the clash Wick's beam runs into that mouth and his counter-light pushes out of it; on a
## surge the jaws strain shut against the beam. At the win the beam floods the mouth, the jaws can't close, he bursts.
## Drawn on the controller's overlay from his sheet (his node is hidden), so no fight outline traces him here.

const BIG: float = 2.0         # his scale once open (the clash)
const ANCHOR := Vector2(56.0, 92.0)
const CUT_Y: float = 56.0      # source row under his chest: solid above, his coat fading out below
const FADE_END: float = 70.0   # source row where the coat is gone (Wick's head sits about here in the clash)
## The maw's centre per frame, relative to the anchor (the sheet json's points.maw_mouth; x is 0 in every frame).
const MOUTH_Y: Dictionary = {
	"maw_open": [-48, -49, -51, -52, -53, -53],
	"maw_hold": [-53, -53, -52, -53],
	"maw_strain": [-52, -50, -49, -49],
	"maw_burst": [-54, -55, -55, -54],
	"float": [-48, -48, -48, -48, -48, -48, -48, -48],
}
const STOLEN: Array = ["gold", "ice", "lime", "apricot"]


static func c(key: String, a: float = 1.0) -> Color:
	var col: Color = LxPalette.color(key)
	col.a = a
	return col


static func _u(t: float, a: float, b: float) -> float:
	return clampf((t - a) / maxf(0.001, b - a), 0.0, 1.0)


static func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


## Where the clash's mouth sits for a fight floor (high over the arena, Wick below it).
static func clash_face(floor_rect: Rect2) -> Vector2:
	return (floor_rect.get_center() + Vector2(0.0, -50.0)).round() # BEAM2: high, as the approved mock frames it


## The mouth itself: where Wick's beam goes in and his dark comes out (the face point IS the mouth now).
static func throat(face: Vector2, _sc: float = BIG) -> Vector2:
	return face.round()


## The face for a throat point (the inverse of throat()).
static func clash_face_at(throat_p: Vector2, _sc: float = BIG) -> Vector2:
	return throat_p.round()


static func _rect(k: LxSkyKeeper, anim: String, i: int) -> Rect2:
	var sheet: LxSpriteSheet = k._sprite_sheet
	if sheet == null or not sheet.animations.has(anim):
		return Rect2()
	var rects: Array = (((sheet.animations[anim] as Dictionary)["dirs"] as Dictionary)["front"] as Dictionary)["rects"] as Array
	return LxSpriteSheet._to_rect2(rects[clampi(i, 0, rects.size() - 1)])


static func _count(anim: String) -> int:
	return (MOUTH_Y[anim] as Array).size()


## One frame of him with its mouth pinned at `mouth` (world), at scale sc. The hem trails off into the night.
static func draw_mouth_frame(ci: CanvasItem, k: LxSkyKeeper, mouth: Vector2, sc: float, anim: String, i: int,
		tint: Color = Color.WHITE) -> void:
	if k == null or not is_instance_valid(k) or k._sprite_sheet == null:
		return
	var n: int = _count(anim)
	i = clampi(i, 0, n - 1)
	var src: Rect2 = _rect(k, anim, i)
	if src.size.x <= 0.0:
		return
	var my: float = ANCHOR.y + float((MOUTH_Y[anim] as Array)[i]) # the mouth's source row
	var tex: Texture2D = k._sprite_sheet.tex
	ci.draw_set_transform(mouth.round(), 0.0, Vector2(sc, sc))
	var top: float = -my
	ci.draw_texture_rect_region(tex, Rect2(-ANCHOR.x, top, src.size.x, CUT_Y), Rect2(src.position, Vector2(src.size.x, CUT_Y)), tint)
	# his coat below the chest fades into the night in 2 px bands, gone before Wick's head in the clash
	var y: float = CUT_Y
	while y < FADE_END:
		var band: Color = tint
		band.a *= 1.0 - (y - CUT_Y + 1.0) / (FADE_END - CUT_Y)
		ci.draw_texture_rect_region(tex, Rect2(-ANCHOR.x, top + y, src.size.x, 2.0),
			Rect2(src.position + Vector2(0.0, y), Vector2(src.size.x, 2.0)), band)
		y += 2.0
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The stolen lights circling in his throat, and its heat (world space, over the sheet's blaze). open 0..1 widens them.
static func draw_throat(ci: CanvasItem, mouth: Vector2, sc: float, open: float, t: float, heat: float = 0.0) -> void:
	if open <= 0.05:
		return
	var fred: bool = LxHudFx.flash_reduced()
	var rx: float = 8.5 * sc * open
	var ry: float = 5.5 * sc * open
	var pulse: float = 1.0 if fred else 0.85 + 0.15 * sin(t * 6.0)
	LxSkyDraw.glow(ci, mouth, (14.0 + 8.0 * heat) * sc * open * pulse, c("apricot", 0.22 + 0.25 * heat))
	for i: int in 8:
		var a: float = t * (1.4 + 0.3 * float(i % 3)) + float(i) * 2.3
		var q: Vector2 = (mouth + Vector2(cos(a) * rx, sin(a) * ry)).round()
		ci.draw_rect(Rect2(q - Vector2(1, 1), Vector2(2, 2)), c(STOLEN[i % 4], 0.9))
	if heat > 0.0:
		ci.draw_rect(Rect2(mouth.round() - Vector2(2, 2), Vector2(4, 4)), c("cream", heat))


# ---- the beat itself (stage "maw", 3.75 s) -----------------------------------------------------------------------

## 0-0.7 s he hangs in his sky pose and turns to Wick; 0.7-2.0 s the cap splits open top to bottom (the roar at 1.9);
## then he holds the maw wide while he looms closer (1x -> 2x by 3.3 s).
static func timeline(t: float) -> Dictionary:
	var open: float = _u(t, 0.7, 2.0)
	var sc: float = lerpf(1.0, 1.25, _u(t, 0.0, 1.4))
	sc = lerpf(sc, BIG, _ease(_u(t, 1.4, 3.3)))
	var anim: String = "float"
	var fi: int = int(t / 0.15) % 8
	if t >= 0.7 and open < 1.0:
		anim = "maw_open"
		fi = mini(5, int(open * 6.0))
	elif open >= 1.0:
		anim = "maw_hold"
		fi = int((t - 2.0) / 0.14) % 4
	return {"open": open, "sc": sc, "anim": anim, "fi": fi}


static func draw_maw_stage(f: LxSkyFinale, ci: CanvasItem) -> void:
	if f.stage != "maw" or not f.sd.has("head0"):
		return
	var k: LxSkyKeeper = f.keeper
	var t: float = f.t
	var tl: Dictionary = timeline(t)
	var sc: float = float(tl["sc"])
	var head0: Vector2 = f.sd["head0"]
	var mouth: Vector2 = head0.lerp(clash_face(f.floor_rect), _ease(_u(t, 0.0, 3.2)))
	if not LxHudFx.flash_reduced() and t > 1.5 and t < 2.4:
		mouth.x += float(int(t * 30.0) % 3 - 1) # the roar shakes him
	var anim: String = str(tl["anim"])
	if anim == "float":
		draw_mouth_frame(ci, k, mouth, sc, anim, int(tl["fi"]))
		return
	# BEAM2: in the finale his warm cracks and his mouth read cold; the hood opens onto a cold blue glow
	var tf: float = t * 12.0
	LxBeamClash.Keeper.draw(ci, k, mouth.round(), anim, int(tl["fi"]), tf, int(tf), 0.2 + 0.3 * float(tl["open"]), 0.0, 1.0, sc)
	var open: float = _ease(float(tl["open"]))
	if open > 0.45:
		LxBeamClash.Paint.mouth_glow(ci, Vector2i(mouth.round()), tf, int(tf), clampf((open - 0.45) / 0.55, 0.15, 1.0) * sc / BIG)


## The win's first half second: the beam floods his mouth, the jaws can't close, he bursts open wider and fades into
## his rupture (SKY2's win plays on from there: lights fly home, cloak hangs dim, Pip's release, the epilogue).
static func draw_win_close(f: LxSkyFinale, ci: CanvasItem) -> void:
	if f.stage != "win" or f.clash == null:
		return
	var k: LxSkyKeeper = f.keeper
	k.modulate.a = _u(f.t, 0.3, 0.45)
	if f.t >= 0.45:
		return
	var u: float = _u(f.t, 0.0, 0.45)
	var mouth: Vector2 = clash_face(f.floor_rect)
	var a: float = 1.0 - _u(f.t, 0.3, 0.45)
	draw_mouth_frame(ci, k, mouth, BIG + 0.15 * u, "maw_burst", mini(3, int(u * 4.0)), Color(1, 1, 1, a))
	draw_throat(ci, mouth, BIG, 1.0 + 0.3 * u, k.vis_t, a)
	if not LxHudFx.flash_reduced(): # light spilling out of the jaws that can't close
		for i: int in 10:
			var ang: float = float(i) / 10.0 * TAU + 0.3
			var r0: float = 18.0 + 40.0 * u
			var p: Vector2 = (mouth + Vector2(cos(ang), sin(ang) * 0.75) * r0).round()
			ci.draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), c("cream" if i % 2 else "gold", a))
