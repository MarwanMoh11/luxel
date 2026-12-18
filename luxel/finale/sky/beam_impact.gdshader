// BEAM2: an impact frame. The whole scene in two colours at the meeting of the beams (cream on void, then void on
// coral), per world pixel. mix_k < 1: the milder Reduced Flashes version.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform bool inv = false;
uniform float mix_k = 1.0;
uniform vec3 c_void = vec3(0.051, 0.043, 0.118);
uniform vec3 c_cream = vec3(1.0, 0.957, 0.863);
uniform vec3 c_coral = vec3(0.886, 0.447, 0.357);
varying vec2 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 c = floor(wp) + 0.5;
	vec2 k = vec2(dFdx(SCREEN_UV.x) / dFdx(wp.x), dFdy(SCREEN_UV.y) / dFdy(wp.y));
	vec3 a = texture(screen_tex, SCREEN_UV + (c - wp) * k).rgb;
	bool hi = dot(a, vec3(0.3, 0.59, 0.11)) > 70.0 / 255.0;
	vec3 o = inv ? (hi ? c_void : c_coral) : (hi ? c_cream : c_void);
	COLOR = vec4(mix(a, o, mix_k), 1.0);
}
