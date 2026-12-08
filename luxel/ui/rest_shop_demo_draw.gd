class_name LxRestShopDemoDraw
extends RefCounted
## Drawing for LxRestShopDemo, redrawn in D4H SHOP (docs/fullgame/compete/work/D4H_SHOP.md): a brass-framed panel,
## a header plaque with the rest's brazier, the name and the shard purse, five cards (the item's picture from
## luxel/art/ui/shop_kit.png in a sunk well, its name, the price on the gem, one plain line), a ledger strip with the
## now -> next numbers, and a footer of keycaps in the restored old style (night face, gold rim, a drop under).
## Card states: picked = raised a pixel, gold rim, corner brackets; can buy = warm well, gold price; not yet = sunk
## night face, cold well, coral price; owned = the picture dimmed in a pine well and a check. Blinks <= 1 Hz.

const HEART_ICON: Array[String] = [".rr.rr.", "rcrrrrr", "rrrrrrr", "rrrrrrw", ".rrrrw.", "..rrw..", "...w..."]
const KIT_PNG: String = "res://luxel/art/ui/shop_kit.png"
const KIT_JSON: String = "res://luxel/art/ui/shop_kit.json"
const NAME_X: float = 32.0 # card-local x of the name and the price row (right of the picture well)
const DESC_X: float = 5.0
const DESC_Y: float = 33.0
const STRIP := Rect2(28.0, 131.0, 264.0, 15.0)
const FOOT_Y: float = 150.0
## [face, rim, lit bevel, shade bevel, name, line] per card state.
const LOOKS: Dictionary = {
	"pick": ["plum", "gold", "mauve", "dusk", "gold", "ice"],
	"buy": ["dusk", "apricot", "plum", "night", "cream", "sky"],
	"wait": ["night", "mauve", "dusk", "void", "stone", "stone"],
	"owned": ["night", "pine", "teal", "void", "stone", "mauve"],
}

static var _kit: Texture2D = null
static var _reg: Dictionary = {}


static func draw_screen(cv: CanvasItem, ds: LxRestShopDemo, sh: Array[Dictionary], info: Dictionary) -> void:
	var el: float = float(info["elapsed"])
	var shards: int = int(info.get("shards", Lx.state.shards if Lx.state != null else 0)) # rolls down on a buy (D4B_E1)
	var all_owned: bool = true
	for it: Dictionary in sh:
		if not LxRestShopDemo.owned(it): all_owned = false
	_draw_panel(cv, LxRestShopDraw.PANEL_RECT)
	_draw_header(cv, info, shards, el)
	for i: int in range(sh.size()):
		if i != int(info["idx"]): _draw_card(cv, ds.card_rect(i), sh[i], i, info)
	var si: int = int(info["idx"])
	if si >= 0 and si < sh.size(): _draw_card(cv, ds.card_rect(si), sh[si], si, info) # the picked card on top
	_draw_info(cv, sh, info, shards, all_owned)
	_draw_footer(cv, ds, info, el)
	_draw_flakes(cv, info)


# ---------- sprites and frames ----------

static func _region(id: String) -> Rect2:
	if _kit == null:
		_kit = load(KIT_PNG) as Texture2D
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(KIT_JSON))
		if raw is Dictionary: _reg = (raw as Dictionary).get("regions", {}) as Dictionary
	var a: Array = _reg.get(id, []) as Array
	return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3])) if a.size() == 4 else Rect2()


## Draws kit sprite `id` with its top-left at `at`. Returns its size (zero if missing).
static func sprite(cv: CanvasItem, id: String, at: Vector2) -> Vector2:
	var src: Rect2 = _region(id)
	if _kit == null or src.size == Vector2.ZERO: return Vector2.ZERO
	cv.draw_texture_rect_region(_kit, Rect2(at.round(), src.size), src)
	return src.size


static func _c(name: String) -> Color: return LxPalette.color(name)


## A bevelled frame: 1 px void outline, 1 px rim, the face with a lit top-left edge and a shaded bottom-right edge.
static func frame(cv: CanvasItem, r: Rect2, face: String, rim: String, lit: String, shade: String) -> void:
	var p := Rect2(r.position.round(), r.size.round())
	cv.draw_rect(p, _c("void"))
	cv.draw_rect(p.grow(-1.0), _c(rim))
	var f: Rect2 = p.grow(-2.0)
	cv.draw_rect(f, _c(face))
	cv.draw_rect(Rect2(f.position.x, f.end.y - 1.0, f.size.x, 1.0), _c(shade))
	cv.draw_rect(Rect2(f.end.x - 1.0, f.position.y, 1.0, f.size.y), _c(shade))
	cv.draw_rect(Rect2(f.position, Vector2(f.size.x - 1.0, 1.0)), _c(lit))
	cv.draw_rect(Rect2(f.position, Vector2(1.0, f.size.y - 1.0)), _c(lit))


## The panel: void, a wine rim, a brass bevel (apricot lit, coral shade), a dark groove, the night face, brass corners.
static func _draw_panel(cv: CanvasItem, r: Rect2) -> void:
	cv.draw_rect(Rect2(r.position + Vector2(2.0, r.size.y), Vector2(r.size.x - 2.0, 1.0)), Color(_c("void"), 0.8))
	cv.draw_rect(r, _c("void"))
	cv.draw_rect(r.grow(-1.0), _c("wine"))
	var b: Rect2 = r.grow(-2.0)
	cv.draw_rect(b, _c("coral"))
	cv.draw_rect(Rect2(b.position, Vector2(b.size.x - 1.0, 1.0)), _c("apricot"))
	cv.draw_rect(Rect2(b.position, Vector2(1.0, b.size.y - 1.0)), _c("apricot"))
	cv.draw_rect(r.grow(-3.0), _c("void"))
	cv.draw_rect(r.grow(-4.0), _c("night"))
	for k: int in range(4): # brass corner plates with a rivet
		var x: float = r.position.x if k % 2 == 0 else r.end.x - 7.0
		var y: float = r.position.y if k < 2 else r.end.y - 7.0
		cv.draw_rect(Rect2(x, y, 7.0, 7.0), _c("void"))
		cv.draw_rect(Rect2(x + 1.0, y + 1.0, 5.0, 5.0), _c("apricot"))
		cv.draw_rect(Rect2(x + 1.0, y + 1.0, 4.0, 1.0), _c("gold"))
		cv.draw_rect(Rect2(x + 1.0, y + 1.0, 1.0, 4.0), _c("gold"))
		cv.draw_rect(Rect2(x + 2.0, y + 5.0, 4.0, 1.0), _c("coral"))
		cv.draw_rect(Rect2(x + 5.0, y + 2.0, 1.0, 4.0), _c("coral"))
		cv.draw_rect(Rect2(x + 3.0, y + 3.0, 1.0, 1.0), _c("cream"))


# ---------- header ----------

static func _draw_header(cv: CanvasItem, info: Dictionary, shards: int, el: float) -> void:
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	var plaque := Rect2(26.0, 16.0, 268.0, 15.0)
	frame(cv, plaque, "dusk", "plum", "mauve", "night")
	var buying: bool = int(info["spark_i"]) >= 0 or not (info.get("flakes", []) as Array).is_empty()
	LxRestShopDraw.draw_brazier_icon(cv, Vector2(30.0, 19.0), isl, el, buying)
	LxPixelFont.draw_left(cv, LxStrings.text("SHOP_TITLE"), Vector2(41.0, 21.0), _c("gold"), 1, _c("void"))
	# the purse: a sunk well on the plaque's right with the big gem and the count (flakes leave from here, D4B_E1)
	var txt: String = LxStrings.fmt("HUD_SHARDS_FMT", [shards])
	var tw: float = float(LxPixelFont.width(txt, 2))
	var purse := Rect2(292.0 - tw - 19.0, 17.0, tw + 18.0, 13.0)
	frame(cv, purse, "void", "night", "void", "dusk")
	sprite(cv, "gem", Vector2(purse.position.x + 3.0, 19.0))
	_twinkle(cv, Vector2(purse.position.x + 11.0, 20.0), el, 0.0)
	LxPixelFont.draw_right(cv, txt, purse.end.x - 3.0, 19.0, _c("cream") if buying else _c("gold"), 2, _c("void"))
	# a brass rule under the plaque with a small gem at its middle
	cv.draw_rect(Rect2(30.0, 32.0, 260.0, 1.0), _c("plum"))
	cv.draw_rect(Rect2(156.0, 31.0, 8.0, 3.0), _c("night"))
	cv.draw_rect(Rect2(159.0, 31.0, 2.0, 3.0), _c("apricot"))
	cv.draw_rect(Rect2(158.0, 32.0, 4.0, 1.0), _c("gold"))


## A one-pixel glint that comes and goes once a second (none with flashes reduced).
static func _twinkle(cv: CanvasItem, at: Vector2, el: float, phase: float) -> void:
	if LxHudFx.flash_reduced(): return
	var u: float = fposmod(el + phase, 1.0)
	if u < 0.35:
		cv.draw_rect(Rect2(at, Vector2.ONE), _c("cream"))
		if u > 0.1 and u < 0.25:
			for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				cv.draw_rect(Rect2(at + d, Vector2.ONE), _c("gold"))


# ---------- cards ----------

static func _draw_card(cv: CanvasItem, r: Rect2, it: Dictionary, i: int, info: Dictionary) -> void:
	var el: float = float(info["elapsed"])
	var fr: bool = LxHudFx.flash_reduced()
	var sel: bool = i == int(info["idx"]) and not bool(info["hover_leave"]) # LEAVE hovered: it alone has the focus
	var denied: bool = i == int(info["deny_i"])
	var own: bool = LxRestShopDemo.owned(it)
	var aff: bool = LxRestShopDemo.affordable(it)
	if i == int(info.get("land_i", -1)) and float(info.get("land_t", 0.0)) > 0.3: # the bought card dips as the last flake lands
		r.position.y += 1.0
	if denied and LxHudFx.shake_enabled(): r.position.x += roundf(sin(float(info["deny_t"]) * 54.0) * 1.6)
	var look: Array = LOOKS["pick" if sel else ("owned" if own else ("buy" if aff else "wait"))] as Array
	if sel:
		r.position.y -= 1.0 # raised: its drop shadow shows under it
		cv.draw_rect(Rect2(r.position.x + 2.0, r.end.y, r.size.x - 1.0, 2.0), Color(_c("void"), 0.85))
	frame(cv, r, str(look[0]), "coral" if denied else str(look[1]), str(look[2]), str(look[3]))
	# the picture well: warm when it can be bought, cold when not yet, pine when owned
	var wp: Vector2 = r.position + Vector2(3.0, 3.0)
	sprite(cv, "well_owned" if own else ("well_warm" if aff else "well_cold"), wp)
	var art: String = str(it.get("icon", ""))
	sprite(cv, art + "_dim" if (own or not aff) else art, wp + Vector2(3.0, 3.0)) # dim: owned, or not yet
	var nx: float = r.position.x + NAME_X
	LxPixelFont.draw_left(cv, LxStrings.text(str(it.get("name_key", ""))), Vector2(nx, r.position.y + 5.0), _c(str(look[4])), 2, _c("void"))
	var py: float = r.position.y + 18.0
	if own:
		sprite(cv, "check", Vector2(nx, py + 1.0))
		LxPixelFont.draw_left(cv, LxStrings.text("DSHOP_OWNED"), Vector2(nx + 12.0, py + 3.0), _c("lime"), 1, _c("void"))
	else:
		sprite(cv, "gem" if aff else "gem_dim", Vector2(nx, py))
		if aff: _twinkle(cv, Vector2(nx + 7.0, py), el, float(i) * 0.23)
		LxPixelFont.draw_left(cv, str(LxRestShopDemo.price(it)), Vector2(nx + 11.0, py + 2.0), _c("gold") if aff else _c("coral"), 1, _c("void"))
	var lv_n: int = LxRestShopDemo.levels(it)
	if lv_n > 1: # e.g. HEART: one pip per buy, filled when owned
		var lv: int = LxRestShopDemo.level(it)
		for p: int in range(lv_n):
			_pip(cv, Vector2(r.end.x - 10.0 - float((lv_n - 1 - p) * 7), py + 2.0), p < lv)
	LxPixelFont.draw_left(cv, LxStrings.text(str(it.get("card_key", ""))), r.position + Vector2(DESC_X, DESC_Y), _c(str(look[5])), 1, _c("void"))
	if sel: _draw_brackets(cv, r, el, fr)
	if i == int(info["spark_i"]):
		LxRestShopDraw.draw_purchase_sparkle(cv, wp + Vector2(13.0, 13.0), Lx.state.island_id if Lx.state != null else 1, float(info["spark_t"]))


## A level pip (HEART's two buys): 6x6 with a void edge; bought = filled gold, not yet = empty with a mauve rim.
static func _pip(cv: CanvasItem, at: Vector2, filled: bool) -> void:
	var r := Rect2(at, Vector2(6.0, 6.0))
	cv.draw_rect(r, _c("void"))
	if filled:
		cv.draw_rect(r.grow(-1.0), _c("apricot"))
		cv.draw_rect(Rect2(at + Vector2(1.0, 1.0), Vector2(3.0, 3.0)), _c("gold"))
		cv.draw_rect(Rect2(at + Vector2(2.0, 2.0), Vector2(1.0, 1.0)), _c("cream"))
		return
	cv.draw_rect(r.grow(-1.0), _c("mauve"))
	cv.draw_rect(r.grow(-2.0), _c("void"))


## The cursor: cream corner brackets just outside the picked card, breathing out a pixel once a second.
static func _draw_brackets(cv: CanvasItem, r: Rect2, el: float, fr: bool) -> void:
	var g: float = 2.0 if (fr or fposmod(el, 1.0) < 0.5) else 3.0
	var o: Rect2 = r.grow(g)
	var c: Color = _c("cream")
	var sh: Color = _c("void")
	for k: int in range(4):
		var sx: float = 1.0 if k % 2 == 0 else -1.0
		var sy: float = 1.0 if k < 2 else -1.0
		var x: float = o.position.x if k % 2 == 0 else o.end.x - 1.0
		var y: float = o.position.y if k < 2 else o.end.y - 1.0
		cv.draw_rect(Rect2(x + sx, y + sy, 1.0, 1.0), sh)
		for d: int in range(4):
			cv.draw_rect(Rect2(x + sx * float(d), y, 1.0, 1.0), c)
			cv.draw_rect(Rect2(x, y + sy * float(d), 1.0, 1.0), c)


# ---------- ledger strip ----------

static func _draw_info(cv: CanvasItem, sh: Array[Dictionary], info: Dictionary, shards: int, all_owned: bool) -> void:
	var rect: Rect2 = STRIP
	frame(cv, rect, "void", "dusk", "void", "night")
	var cy: float = rect.position.y + 5.0
	var fb: String = str(info["feedback"])
	if not fb.is_empty():
		LxPixelFont.draw_centered(cv, fb, rect.get_center().x, cy, LxPalette.color(str(info["feedback_col"])), 1, _c("void"))
		return
	if all_owned:
		LxPixelFont.draw_centered(cv, LxStrings.text("DSHOP_ALL_OWNED"), rect.get_center().x, cy, _c("lime"), 1, _c("void"))
		return
	var i: int = int(info["idx"])
	if i < 0 or i >= sh.size() or bool(info["hover_leave"]): return
	var it: Dictionary = sh[i]
	var own: bool = LxRestShopDemo.owned(it)
	var label: String = LxStrings.text(str(it.get("stat_key", "")))
	LxPixelFont.draw_left(cv, label, Vector2(rect.position.x + 6.0, cy), _c("stone"), 1, _c("void"))
	var x: float = rect.position.x + 6.0 + float(LxPixelFont.width(label, 1)) + 6.0
	var pair: PackedStringArray = LxRestShopDemo.stat_pair(it)
	if str(it.get("kind", "")) == "heart":
		var now_h: int = int(pair[0])
		for h: int in range(int(pair[1])):
			_draw_icon(cv, Vector2(x + float(h) * 9.0, cy - 1.0), "heart", 1, h >= now_h)
	else:
		LxPixelFont.draw_left(cv, pair[0], Vector2(x, cy), _c("cream"), 1, _c("void"))
		if not own:
			var ax: float = x + float(LxPixelFont.width(pair[0], 1)) + 4.0
			var ac: Color = _c("apricot")
			cv.draw_rect(Rect2(ax, cy + 2.0, 5.0, 1.0), ac); cv.draw_rect(Rect2(ax + 3.0, cy + 1.0, 1.0, 3.0), ac)
			cv.draw_rect(Rect2(ax + 2.0, cy, 1.0, 1.0), ac); cv.draw_rect(Rect2(ax + 2.0, cy + 4.0, 1.0, 1.0), ac)
			LxPixelFont.draw_left(cv, pair[1], Vector2(ax + 8.0, cy), _c("gold"), 1, _c("void"))
	_pill(cv, rect, shards, -1 if own else LxRestShopDemo.price(it))


## The purse after this buy, at the strip's right end: gem, shards now -> after (gold if it can be paid, else coral);
## `cost` < 0 shows OWNED instead.
static func _pill(cv: CanvasItem, strip: Rect2, shards: int, cost: int) -> void:
	var y: float = strip.position.y + 2.0
	if cost < 0:
		var t: String = LxStrings.text("DSHOP_OWNED")
		var bw: float = float(LxPixelFont.width(t, 1)) + 10.0
		var b := Rect2(strip.end.x - 4.0 - bw, y, bw, 11.0)
		frame(cv, b, "void", "pine", "void", "void")
		LxPixelFont.draw_centered(cv, t, b.get_center().x, y + 3.0, _c("lime"), 1, _c("void"))
		return
	var ok: bool = shards >= cost
	if not ok: # D10 HUDFLOW (round 6 A #9: "60 -> -20 beside a disabled buy"): say what is missing
		var nt: String = LxStrings.fmt("DSHOP_NEED_FMT", [cost - shards])
		var nw: float = float(LxPixelFont.width(nt, 1)) + 17.0
		var nb := Rect2(strip.end.x - 4.0 - nw, y, nw, 11.0)
		frame(cv, nb, "void", "coral", "void", "void")
		sprite(cv, "gem_small", Vector2(nb.position.x + 3.0, y + 2.0))
		LxPixelFont.draw_left(cv, nt, Vector2(nb.position.x + 12.0, y + 3.0), _c("coral"), 1, _c("void"))
		return
	var a: String = LxStrings.fmt("HUD_SHARDS_FMT", [shards])
	var z: String = LxStrings.fmt("HUD_SHARDS_FMT", [shards - cost])
	var w: float = 30.0 + float(LxPixelFont.width(a, 1) + LxPixelFont.width(z, 1))
	var p := Rect2(strip.end.x - 4.0 - w, y, w, 11.0)
	frame(cv, p, "void", "gold" if ok else "coral", "void", "void")
	sprite(cv, "gem_small", Vector2(p.position.x + 3.0, y + 2.0))
	var x: float = p.position.x + 12.0
	LxPixelFont.draw_left(cv, a, Vector2(x, y + 3.0), _c("stone"), 1, _c("void"))
	var ax: float = x + float(LxPixelFont.width(a, 1)) + 3.0
	var ac: Color = _c("apricot") if ok else _c("coral")
	cv.draw_rect(Rect2(ax, y + 5.0, 5.0, 1.0), ac); cv.draw_rect(Rect2(ax + 3.0, y + 4.0, 1.0, 3.0), ac)
	cv.draw_rect(Rect2(ax + 2.0, y + 3.0, 1.0, 1.0), ac); cv.draw_rect(Rect2(ax + 2.0, y + 7.0, 1.0, 1.0), ac)
	LxPixelFont.draw_left(cv, z, Vector2(ax + 8.0, y + 3.0), _c("gold") if ok else _c("coral"), 1, _c("void"))


## A 7x7 icon at `scale` px per cell; "heart" is drawn here, the rest come from LxRestShopDraw.ICONS.
## `glow` draws the heart as the one about to be bought (gold rim).
static func _draw_icon(cv: CanvasItem, at: Vector2, icon_id: String, scale: int, glow: bool = false) -> void:
	var rows: Array = HEART_ICON if icon_id == "heart" else (LxRestShopDraw.ICONS.get(icon_id, LxRestShopDraw.DEFAULT_ICON) as Array)
	var s: float = float(scale)
	for ry: int in range(rows.size()):
		var row: String = str(rows[ry])
		for cx: int in range(row.length()):
			var ch: String = row[cx]
			if ch == ".": continue
			var key: String = str(LxRestShopDraw.ICON_PAL.get(ch, "cream"))
			if glow: key = "gold" if ch == "r" else ("apricot" if ch == "w" else "cream")
			cv.draw_rect(Rect2(at.x + float(cx) * s, at.y + float(ry) * s, s, s), LxPalette.color(key))


# ---------- footer: keycaps ----------

static func _draw_footer(cv: CanvasItem, ds: LxRestShopDemo, info: Dictionary, el: float) -> void:
	var lr: Rect2 = ds.leave_rect()
	var hov: bool = bool(info["hover_leave"])
	if LxTouchUi.on():
		LxPixelFont.draw_left(cv, LxTouchUi.hint("SHOP_BUY_HINT"), Vector2(30.0, FOOT_Y + 3.0), _c("stone"), 1, _c("void"))
		frame(cv, lr, "plum" if hov else "night", "gold" if hov else "mauve", "dusk", "void")
		LxPixelFont.draw_centered(cv, LxStrings.text("DSHOP_LEAVE"), lr.get_center().x, lr.position.y + 4.0, _c("gold") if hov else _c("cream"), 1, _c("void"))
		return
	var pad: bool = Lx.input != null and Lx.input.last_device == "gamepad"
	var sh: Array[Dictionary] = LxRestShopDemo.shelf()
	var si: int = int(info["idx"])
	var can: bool = not hov and si >= 0 and si < sh.size() and LxRestShopDemo.affordable(sh[si])
	var x: float = 30.0
	x += key_glyph(cv, Vector2(x, FOOT_Y), "lx_ui_accept", pad, false, not can) + 3.0
	if not pad: # the mouse buys too: a click on a card
		LxCueFx.mouse(cv, Vector2(x + 4.0, FOOT_Y + 5.0), false, false, 1.0 if can else 0.45)
		x += 12.0
	LxPixelFont.draw_left(cv, LxStrings.text("DSHOP_BUY"), Vector2(x, FOOT_Y + 3.0), _c("cream") if can else _c("mauve"), 1, _c("void"))
	# LEAVE: the cancel key and the word, one click target (leave_rect); hover lights it
	if hov: frame(cv, lr, "plum", "gold", "mauve", "dusk")
	var kx: float = lr.position.x + 2.0
	var kw: float = key_glyph(cv, Vector2(kx, FOOT_Y), "lx_ui_cancel", pad, hov)
	LxPixelFont.draw_left(cv, LxStrings.text("DSHOP_LEAVE"), Vector2(kx + kw + 3.0, FOOT_Y + 3.0), _c("gold") if hov else _c("cream"), 1, _c("void"))


## The key for `action` at `at` (top-left, 11 px tall), in the old boxed style: a night keycap with a gold rim and a
## drop under it (Enter as the return arrow, other keys by name), or a round pad button. Returns its width.
static func key_glyph(cv: CanvasItem, at: Vector2, action: String, pad: bool, lit: bool, dim: bool = false) -> float:
	var g: String = Lx.input.get_glyph(action) if Lx.input != null else ("A" if action == "lx_ui_accept" else "ESC")
	if g == "ESCAPE": g = "ESC"
	g = LxStrings.sanitize(g, 5)
	if pad:
		var ok: bool = action == "lx_ui_accept"
		var r := Rect2(at, Vector2(11.0, 11.0))
		cv.draw_rect(Rect2(r.position + Vector2(2.0, 11.0), Vector2(8.0, 1.0)), Color(_c("void"), 0.8))
		cv.draw_rect(Rect2(r.position + Vector2(2.0, 0.0), Vector2(7.0, 11.0)), _c("void"))
		cv.draw_rect(Rect2(r.position + Vector2(0.0, 2.0), Vector2(11.0, 7.0)), _c("void"))
		cv.draw_rect(Rect2(r.position + Vector2(1.0, 1.0), Vector2(9.0, 9.0)), _c("void"))
		var rim: Color = _c("cream") if lit else (_c("mauve") if dim else (_c("lime") if ok else _c("coral")))
		cv.draw_rect(Rect2(r.position + Vector2(2.0, 1.0), Vector2(7.0, 9.0)), rim)
		cv.draw_rect(Rect2(r.position + Vector2(1.0, 2.0), Vector2(9.0, 7.0)), rim)
		cv.draw_rect(Rect2(r.position + Vector2(2.0, 2.0), Vector2(7.0, 7.0)), _c("night"))
		LxPixelFont.draw_centered(cv, g, r.position.x + 5.5, r.position.y + 3.0, _c("stone") if dim else _c("cream"), 1, Color(0.0, 0.0, 0.0, 0.0))
		return 11.0
	var enter: bool = g == "ENTER"
	var w: float = 15.0 if enter else maxf(11.0, float(LxPixelFont.width(g, 1)) + 8.0)
	var kr := Rect2(at, Vector2(w, 11.0))
	cv.draw_rect(Rect2(kr.position + Vector2(1.0, 11.0), Vector2(w - 1.0, 1.0)), Color(_c("void"), 0.8))
	LxPixelFont.draw_panel(cv, kr, "night", "cream" if lit else ("mauve" if dim else "gold"), "void")
	cv.draw_rect(Rect2(kr.position + Vector2(2.0, 2.0), Vector2(w - 4.0, 1.0)), _c("dusk")) # the key's top face
	var c: Color = _c("stone") if dim else _c("cream")
	if enter: # the return arrow
		var o: Vector2 = kr.position + Vector2(5.0, 3.0)
		cv.draw_rect(Rect2(o + Vector2(4.0, 0.0), Vector2(1.0, 4.0)), c)
		cv.draw_rect(Rect2(o + Vector2(1.0, 3.0), Vector2(4.0, 1.0)), c)
		cv.draw_rect(Rect2(o + Vector2(1.0, 2.0), Vector2(1.0, 3.0)), c)
		cv.draw_rect(Rect2(o + Vector2(0.0, 3.0), Vector2(1.0, 1.0)), c)
	else:
		LxPixelFont.draw_centered(cv, g, kr.position.x + w * 0.5, kr.position.y + 3.0, c, 1, Color(0.0, 0.0, 0.0, 0.0))
	return w


# ---------- D4B_E1 purchase juice ----------

## The price in flight, gold flakes falling from the purse onto the card (2 px with a dark drop, a cream glint every
## third), and the card's landing settle drawn in _draw_card.
static func _draw_flakes(cv: CanvasItem, info: Dictionary) -> void:
	var pts: Array = info.get("flakes", []) as Array
	for k: int in pts.size():
		var p: Vector2 = pts[k] as Vector2
		cv.draw_rect(Rect2(p + Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(_c("void"), 0.7))
		cv.draw_rect(Rect2(p, Vector2(2.0, 2.0)), _c("gold"))
		cv.draw_rect(Rect2(p, Vector2.ONE), _c("cream") if k % 3 == 0 else _c("apricot"))
