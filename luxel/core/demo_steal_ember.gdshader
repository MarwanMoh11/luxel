shader_type canvas_item;
render_mode unshaded;
// CUT_KEEPER: the Keeper's outline lit from inside by the stolen light (demo_steal_ember.gd). Drawn over the black of
// the steal's last-light dark: only his edge (and his body near the ember) shows, in palette colours, dithered on a
// world-locked 4x4 grid so it stays pixel art. amount 0..1 is the beat's strength.
uniform vec4 rim_hot : source_color;
uniform vec4 rim_cold : source_color;
uniform vec4 core_col : source_color;
uniform vec2 ember = vec2(0.0);
uniform float amount = 0.0;
uniform float reach = 70.0;
varying vec2 wpos;

void vertex() {
	wpos = VERTEX;
}

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(floor(p), 4.0));
	int i = q.x + q.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void fragment() {
	float a = texture(TEXTURE, UV).a;
	if (a < 0.5 || amount <= 0.001) {
		discard;
	}
	vec2 px = TEXTURE_PIXEL_SIZE;
	float n = min(min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a));
	float near = clamp(1.0 - distance(wpos, ember) / reach, 0.0, 1.0);
	float th = bayer4(wpos);
	if (n < 0.5) {
		float v = amount * (1.1 + 0.6 * near); // solid at a full beat, breaking up as it fades
		if (v <= th) {
			discard;
		}
		COLOR = vec4((near * amount > 0.45 ? rim_hot : rim_cold).rgb, 1.0);
	} else {
		float v = amount * near * 1.15;
		if (v <= th) {
			discard;
		}
		COLOR = vec4((v > 0.55 ? core_col : rim_cold).rgb, 1.0);
	}
}
