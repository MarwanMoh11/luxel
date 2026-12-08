shader_type canvas_item;
// A bell-stunned foe's lit edge (D4C: the light bell stuns; gold sides, cream flat top), drawn by LxDuskStun on an overlay above the darkness (so it reads in the
// darkest Dusk night). Redraws the foe's own sprite frame and keeps only the 1 px ring just outside its silhouette
// where moonlight from above would reach it (nothing of the sprite in the 5 px straight above): its flat top in ice,
// slopes and upper sides in sky; the underside stays dark, so it reads as moonlight, not an outline. Untextured draws on the
// same node (stars, moon, frost, pool) pass through untouched.

uniform vec4 c_rim : source_color;
uniform vec4 c_top : source_color;
uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	bool textured = TEXTURE_PIXEL_SIZE.x < 0.1 && TEXTURE_PIXEL_SIZE.y < 0.1;
	if (textured) {
		vec4 t = texture(TEXTURE, UV);
		vec4 outc = vec4(0.0);
		if (t.a < 0.5 && amount > 0.5) {
			vec2 px = TEXTURE_PIXEL_SIZE;
			float dn = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
			float lf = texture(TEXTURE, UV - vec2(px.x, 0.0)).a;
			float rt = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
			float above = 0.0;
			for (int k = 1; k <= 5; k++) {
				above = max(above, texture(TEXTURE, UV - vec2(0.0, px.y * float(k))).a);
			}
			if (above < 0.5) {
				if (dn > 0.5) {
					// ice only where the top runs flat; a slope steps down to sky
					float dl = texture(TEXTURE, UV + vec2(-px.x, px.y)).a;
					float dr = texture(TEXTURE, UV + vec2(px.x, px.y)).a;
					outc = (dl > 0.5 && dr > 0.5) ? c_top : c_rim;
				} else if (lf > 0.5 || rt > 0.5) {
					outc = c_rim;
				}
			}
		}
		COLOR = outc;
	}
}
