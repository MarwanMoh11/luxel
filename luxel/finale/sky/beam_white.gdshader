// BEAM2: the win's white swelling out of his mouth with a dithered rim (per world pixel) until the screen is white.
shader_type canvas_item;
render_mode unshaded;

uniform vec2 center;
uniform float rad = 0.0;
uniform vec3 c_cream = vec3(1.0, 0.957, 0.863);
varying vec2 wp;

const float BAY[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 c = floor(wp) + 0.5;
	ivec2 q = ivec2(mod(floor(wp), 4.0));
	float by = (BAY[q.y * 4 + q.x] + 0.5) / 16.0;
	float dd = length(vec2(c.x - center.x, (c.y - center.y) * 1.2));
	float edge = clamp((rad - dd) / 18.0 + 0.5, 0.0, 1.0);
	if (edge <= by) {
		COLOR = vec4(0.0);
	} else {
		COLOR = vec4(edge < 0.75 ? c_cream : vec3(1.0), 1.0);
	}
}
