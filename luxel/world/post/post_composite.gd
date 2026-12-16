class_name LxPostComposite
extends RefCounted
## BIG SCREENS D1 (docs/fullgame/bigscreen/WP_D1.md): the night veil's composite WITH the extras (glow, shafts, grade).
## darkness_composite.gdshader itself is never edited: adding code to it moves the GPU compiler's rounding (one 8-bit
## step on single pixels), and with every flag off the picture must stay today's byte for byte. Instead this builds a
## copy of that shader at run time, patching four anchors (asserted present: post_fx_check fails if package C moves
## them), and LxPostFx draws the veil with it only while a flag is on. So the extras follow any change to the composite.

const ANCHOR_UNIFORMS: String = "uniform float split_dither = 1.0;\n"
const ANCHOR_SPLIT: String = "vec3 lx_split(vec3 src, vec2 uv, vec2 frag) {"
const ANCHOR_VIGNETTE: String = "\tif (vignette_strength > 0.001 && darkness_strength > 0.001) {"
const ANCHOR_CALL: String = "COLOR = vec4(lx_split(texture(screen_tex, SCREEN_UV).rgb, UV, FRAGCOORD.xy), 1.0);"

const UNIFORMS: String = """// BIG SCREENS D1 (docs/fullgame/bigscreen/WP_D1.md): the extras (LxPostComposite patched them into a copy of
// darkness_composite.gdshader; LxPostFx puts this copy on the veil only while a flag is on).
uniform bool post_glow = false;   // `-- glow=1`: soft bloom round real lights (post_tex tile 0) + their brightest art
uniform bool post_shafts = false; // `-- shafts=1`: beams from openings, rays round a lit beacon (post_tex tile 1)
uniform bool post_grade = false;  // `-- grade=1`: the place's colour grade (luxel/data/grades.json)
uniform sampler2D post_tex : hint_default_black, filter_linear, repeat_disable;
uniform vec2 post_origin = vec2(0.0);
uniform vec2 post_tile = vec2(336.0, 192.0);
uniform float post_res = 1.0;
uniform float glow_k = 0.0;      // glow strength (Flash Reduction lowers it)
uniform float glow_cap = 0.45;   // the most a glow may add (screen blend), never a white-out
uniform float glow_emis = 0.0;   // the brightest art pixels near a light bloom too (0 = halo only)
uniform float shaft_k = 0.0;
uniform vec3 grade_shadow = vec3(1.0); // split tone, multipliers (luma 1): shadows ...
uniform vec3 grade_high = vec3(1.0);   // ... and lights
uniform float grade_sat = 1.0;
uniform vec3 grade_gain = vec3(1.0);
uniform vec3 grade_gamma = vec3(1.0);  // exponents (> 1 deepens)
uniform vec3 grade_lift = vec3(0.0);   // signed; never reaches black (night stays night)
uniform float grade_k = 0.0;           // blend in (eases on a place change)
"""

const FUNCS: String = """vec4 lx_post(float tile, vec2 wp) {
	vec2 t = (wp - post_origin) * post_res;
	return texture(post_tex, vec2((tile * post_tile.x + t.x) / (2.0 * post_tile.x), t.y / post_tile.y));
}

// D1 GLOW: the field's halo (tile 0), plus, inside it, the brightest saturated art pixels (a flame, a lamp's glass, an eye
// that holds stolen light) spread over two game px. Screen blend, capped: it can't white out or lift the night.
vec3 lx_glow(vec3 col, vec2 wp, vec2 suv) {
	vec4 g = lx_post(0.0, wp);
	if (g.a <= 0.002) {
		return col;
	}
	vec3 gc = g.rgb / g.a;
	float ge = g.a * glow_k;
	if (glow_emis > 0.0 && g.a > 0.05) {
		vec2 o = vec2(2.0) / view_size;
		float e = 0.0;
		for (int k = 0; k < 8; k++) {
			float an = float(k) * 0.785398 + 0.39;
			vec3 s = texture(screen_tex, suv + vec2(cos(an), sin(an)) * o * (k % 2 == 0 ? 1.0 : 0.6)).rgb;
			float ch = max(s.r, max(s.g, s.b)) - min(s.r, min(s.g, s.b));
			e += smoothstep(0.62, 0.92, lum(s)) * smoothstep(0.22, 0.42, ch);
		}
		ge += e * 0.125 * glow_emis * smoothstep(0.05, 0.35, g.a);
	}
	return vec3(1.0) - (vec3(1.0) - col) * (vec3(1.0) - gc * min(ge, glow_cap));
}

// D1 GRADE: split tone, saturation, gain, gamma and a lift that fades out toward black.
vec3 lx_grade(vec3 col) {
	float y = lum(col);
	vec3 c = col * mix(grade_shadow, grade_high, smoothstep(0.06, 0.55, y));
	c = mix(vec3(lum(c)), c, grade_sat);
	c = pow(max(c * grade_gain, vec3(0.0)), grade_gamma);
	c = c + grade_lift * (vec3(1.0) - c) * smoothstep(0.0, 0.12, y);
	return mix(col, clamp(c, vec3(0.0), vec3(1.0)), grade_k);
}

"""

const BLOCKS: String = """	if (post_glow) {
		out_col = lx_glow(out_col, world_px, suv);
	}
	if (post_shafts) {
		vec4 sh = lx_post(1.0, world_px);
		if (sh.a > 0.002) {
			float sk = shaft_k * mix(0.55, 1.0, shadow_amt) * (0.35 + 0.65 * on_floor) * (1.0 - 0.6 * lantern_light);
			// the beam shows the floor's own colour in its tint (moonlight on the boards), then a soft screen of its light
			out_col = mix(out_col, max(out_col, src * (sh.rgb / sh.a) * 0.95), clamp(sh.a * sk * 3.0, 0.0, 0.6));
			out_col = vec3(1.0) - (vec3(1.0) - out_col) * (vec3(1.0) - sh.rgb * min(sk, 1.0));
		}
	}
	if (post_grade) {
		out_col = lx_grade(out_col);
	}
"""

static var _shader: Shader = null
static var error: String = ""


## The patched shader (built once), or null if an anchor is missing (`error` says which).
static func shader() -> Shader:
	if _shader != null:
		return _shader
	var code: String = LxLightRefine.COMPOSITE.code
	for a: String in [ANCHOR_UNIFORMS, ANCHOR_SPLIT, ANCHOR_VIGNETTE, ANCHOR_CALL]:
		if code.count(a) != 1:
			error = "darkness_composite.gdshader: the D1 anchor `%s` occurs %d times (want 1)" % [a.strip_edges(), code.count(a)]
			push_warning("LxPostComposite: " + error)
			return null
	code = code.replace(ANCHOR_UNIFORMS, ANCHOR_UNIFORMS + UNIFORMS)
	code = code.replace(ANCHOR_SPLIT, FUNCS + "vec3 lx_split(vec3 src, vec2 uv, vec2 frag, vec2 suv) {")
	code = code.replace(ANCHOR_VIGNETTE, BLOCKS + ANCHOR_VIGNETTE)
	code = code.replace(ANCHOR_CALL, "COLOR = vec4(lx_split(texture(screen_tex, SCREEN_UV).rgb, UV, FRAGCOORD.xy, SCREEN_UV), 1.0);")
	var sh := Shader.new()
	sh.code = code
	_shader = sh
	return _shader
