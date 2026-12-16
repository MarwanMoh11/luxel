shader_type canvas_item;
// Shadows one palette step darker than the ground they fall on. Whatever is drawn with this material only marks
// where a shadow is (alpha >= 0.5); the colour comes from the screen under it: the nearest of the 20 Last Light
// colours, swapped for its darker partner (set from LxPalette by arcade_view.gd), fully opaque.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec3 colours[20];
uniform vec3 partners[20];

void fragment() {
	vec4 mark = texture(TEXTURE, UV) * COLOR;
	if (mark.a < 0.5) {
		discard;
	}
	vec3 under = texture(screen_tex, SCREEN_UV).rgb;
	float best = 1.0e9;
	vec3 out_col = partners[0];
	for (int i = 0; i < 20; i++) {
		vec3 d = under - colours[i];
		float e = dot(d, d);
		if (e < best) {
			best = e;
			out_col = partners[i];
		}
	}
	COLOR = vec4(out_col, 1.0);
}
