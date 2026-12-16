shader_type canvas_item;

// Clean-room 2D silhouette rim and flash/freeze overlay for Arcade light-thieves.
// mode = 0: 1 px outer silhouette rim painted in modulate color (steady night rim, rose tell, cream lock, gold open).
// mode = 1: solid silhouette tint painted in modulate color (2-frame hit flash, ice freeze tint).
uniform int mode = 0;
varying vec4 v_mod;

void vertex() {
	v_mod = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (mode == 1) {
		if (c.a < 0.5) {
			discard;
		}
		COLOR = vec4(v_mod.rgb, v_mod.a * c.a);
	} else {
		if (c.a >= 0.5) {
			discard;
		}
		vec2 px = TEXTURE_PIXEL_SIZE;
		float near_a = max(
			max(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			max(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		if (near_a < 0.5) {
			discard;
		}
		COLOR = v_mod;
	}
}
