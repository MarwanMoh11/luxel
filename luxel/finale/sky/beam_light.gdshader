// BEAM2: the beams light everything under them in stepped, Bayer-dithered pixel light (per world pixel, never a soft
// blur): lit surfaces pick up the colour, brighter ones more (the approved mock's beamlib.light()).
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec4 seg[3];   // light segments in world px: x0, y0, x1, y1
uniform vec4 col[3];   // rgb 0..1, strength
uniform float rad[3];
uniform int count = 0;
varying vec2 wp;

const float BAY[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 c = floor(wp) + 0.5;
	vec2 k = vec2(dFdx(SCREEN_UV.x) / dFdx(wp.x), dFdy(SCREEN_UV.y) / dFdy(wp.y));
	vec3 a = texture(screen_tex, SCREEN_UV + (c - wp) * k).rgb;
	ivec2 q = ivec2(mod(floor(wp), 4.0));
	float by = (BAY[q.y * 4 + q.x] + 0.5) / 16.0;
	vec3 add = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		if (i >= count) break;
		vec2 p0 = seg[i].xy;
		vec2 p1 = seg[i].zw;
		vec2 d = p1 - p0;
		float u = dot(d, d) > 0.0 ? clamp(dot(c - p0, d) / dot(d, d), 0.0, 1.0) : 0.0;
		vec2 e = c - (p0 + d * u);
		float dd = length(vec2(e.x, e.y * 1.15));
		float l = clamp(1.0 - dd / rad[i], 0.0, 1.0);
		add += floor(l * l * 4.0 + by) / 4.0 * col[i].a * col[i].rgb;
	}
	float lum = (a.r + a.g + a.b) / 3.0;
	COLOR = vec4(a + add * (0.35 + lum), 1.0);
}
