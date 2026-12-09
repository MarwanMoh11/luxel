extends RefCounted
## Damage numbers over the world (JUICE, ARCADE_VS_SPEC.md 5.3): from events.foe_hit, in the 3x5 font, the shown
## value dmg / 10 rounded up (the hp scale is x10). Cream, gold from GOLD_DMG raw damage, rose on a kill; they rise
## RISE px over LIFE s and turn mauve in their last third. A pool of POOL; hits within MERGE_R px and MERGE_T s add
## into one number; at most PER_STEP new numbers a step, the rest dropped (a bomb's swarm kills never show).

const POOL := 48
const LIFE := 0.5
const RISE := 8.0
const MERGE_R := 6.0
const MERGE_T := 0.12
const PER_STEP := 12
const GOLD_DMG := 100 ## raw (x10) damage from which a number is gold: a shown 10

var on := true ## the META option damage_numbers
var pos := PackedVector2Array()
var dmg := PackedInt32Array()
var age := PackedFloat32Array() ## s; >= LIFE = free
var kill := PackedByteArray()
var shown := 0 ## numbers started this night (the check)
var dropped := 0 ## hits that found no room this step
var _new := 0


func _init() -> void:
	pos.resize(POOL)
	dmg.resize(POOL)
	age.resize(POOL)
	kill.resize(POOL)
	reset()


func reset() -> void:
	for i in POOL:
		age[i] = LIFE
		dmg[i] = 0
		kill[i] = 0
	shown = 0
	dropped = 0
	_new = 0


## A hit of `d` raw damage at `at` (`killed` = it died of it).
func add(at: Vector2, d: int, killed: bool, weapon: String) -> void:
	if not on or d <= 0 or (weapon == "bomb" and d >= 9999):
		return
	var oldest := 0
	var free := -1
	for i in POOL:
		var a := age[i]
		if a >= LIFE:
			if free < 0:
				free = i
			continue
		if a < MERGE_T and absf(pos[i].x - at.x) <= MERGE_R and absf(pos[i].y - at.y) <= MERGE_R:
			dmg[i] += d
			if killed:
				kill[i] = 1
			return
		if a > age[oldest] or age[oldest] >= LIFE:
			oldest = i
	if _new >= PER_STEP:
		dropped += 1
		return
	var k := free if free >= 0 else oldest
	pos[k] = at
	dmg[k] = d
	age[k] = 0.0
	kill[k] = 1 if killed else 0
	_new += 1
	shown += 1


func step(dt: float) -> void:
	_new = 0
	for i in POOL:
		if age[i] < LIFE:
			age[i] += dt


func live() -> int:
	var n := 0
	for i in POOL:
		if age[i] < LIFE:
			n += 1
	return n


## World coordinates; only numbers inside `rect`.
func draw(ci: CanvasItem, rect: Rect2) -> void:
	for i in POOL:
		var a := age[i]
		if a >= LIFE or not rect.has_point(pos[i]):
			continue
		var u := a / LIFE
		var colour := "rose" if kill[i] == 1 else "gold" if dmg[i] >= GOLD_DMG else "cream"
		if u > 0.66:
			colour = "mauve"
		var at := pos[i] + Vector2(0, -6.0 - RISE * (1.0 - (1.0 - u) * (1.0 - u)))
		LxPixelFont.draw_centered(ci, str(ceili(dmg[i] / 10.0)), roundf(at.x), roundf(at.y), LxPalette.PAL[colour])
