shader_type canvas_item;
// D11 LIGHTDIR-REFINE (`-- look=refine`; LxFoeWarmEdge): a foe's outer pixels that face its nearest real light, in a
// warm palette colour (never gold: gold is Wick's). Modulate: r, g = the light's direction in the frame (0.5 = none),
// b = how much of the edge goes cream (a strong, close light), a = strength.
uniform vec4 c_warm : source_color;
uniform vec4 c_hot : source_color;
varying vec4 v_mod;

void vertex() {
	v_mod = COLOR;
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 outc = vec4(0.0);
	if (t.a > 0.5 && v_mod.a > 0.004) {
		vec2 n = vec2(0.0);
		if (texture(TEXTURE, UV - vec2(0.0, px.y)).a < 0.5) n += vec2(0.0, -1.0);
		if (texture(TEXTURE, UV + vec2(0.0, px.y)).a < 0.5) n += vec2(0.0, 1.0);
		if (texture(TEXTURE, UV - vec2(px.x, 0.0)).a < 0.5) n += vec2(-1.0, 0.0);
		if (texture(TEXTURE, UV + vec2(px.x, 0.0)).a < 0.5) n += vec2(1.0, 0.0);
		vec2 dir = v_mod.rg * 2.0 - 1.0;
		if (dot(n, n) > 0.0 && dot(dir, dir) > 0.01) {
			float k = smoothstep(0.10, 0.70, dot(normalize(n), normalize(dir)));
			if (k > 0.0) {
				outc = vec4(mix(c_warm.rgb, c_hot.rgb, clamp(v_mod.b, 0.0, 1.0)), v_mod.a * k);
			}
		}
	}
	COLOR = outc;
}
