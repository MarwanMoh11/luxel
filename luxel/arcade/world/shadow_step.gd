extends RefCounted
## Builds the material for shadow_step.gdshader: the 20 palette colours and, for each, the colour one step darker
## (the art style's darkening rule). Shared by the view's shadow layer and the swarm's shadows.

const SHADER := preload("res://luxel/arcade/world/shadow_step.gdshader")
const ORDER: Array[String] = ["void", "night", "dusk", "plum", "wine", "coral", "apricot", "gold", "cream", "pine",
	"teal", "jade", "lime", "deep", "blue", "sky", "ice", "mauve", "stone", "rose"]
const DARKER := {
	"void": "void", "night": "void", "dusk": "night", "plum": "dusk", "wine": "plum", "coral": "wine",
	"apricot": "coral", "gold": "apricot", "cream": "stone", "pine": "night", "teal": "pine", "jade": "teal",
	"lime": "jade", "deep": "night", "blue": "deep", "sky": "blue", "ice": "sky", "mauve": "dusk", "stone": "mauve",
	"rose": "wine",
}

static var _shared: ShaderMaterial = null


## One material for every shadow layer (the uniforms never change).
static func material() -> ShaderMaterial:
	if _shared != null:
		return _shared
	var cols := PackedVector3Array()
	var darks := PackedVector3Array()
	for n in ORDER:
		var c: Color = LxPalette.PAL[n]
		var d: Color = LxPalette.PAL[DARKER[n]]
		cols.append(Vector3(c.r, c.g, c.b))
		darks.append(Vector3(d.r, d.g, d.b))
	_shared = ShaderMaterial.new()
	_shared.shader = SHADER
	_shared.set_shader_parameter("colours", cols)
	_shared.set_shader_parameter("partners", darks)
	return _shared
