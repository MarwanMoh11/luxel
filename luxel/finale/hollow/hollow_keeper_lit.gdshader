shader_type canvas_item;
// FINALE2 HOLLOWFIX: the Keeper as the last light shows him (hollow_keeper_lit.gd). Drawn above the steal's last-light
// dark: his own art where the lantern's pool reaches (warmed toward the flame, falling off to nothing at the pool's
// edge), a warm 1 px edge on the side of his silhouette that faces the light, and a faint cold edge on the rest so his
// shape holds in the dark without a lit body. One value per art pixel, like the last light.
uniform vec2 light = vec2(160.0, 90.0);   // canvas pixels
uniform float radius = 100.0;              // canvas pixels
uniform float strength = 1.0;
uniform float px = 1.0;                    // canvas pixels per art pixel
uniform vec2 org = vec2(0.0);
uniform float flip = 1.0;                  // -1 when the sheet frame is drawn mirrored
uniform float edge_floor = 0.32;           // how much of his outline shows away from the light
uniform vec3 warm = vec3(1.0, 0.82, 0.62);
uniform vec3 rim_lit = vec3(0.976, 0.659, 0.459);  // apricot
uniform vec3 rim_cold = vec3(0.420, 0.333, 0.502); // mauve

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// FINALE3 PULL: the eat frames' teal slit on the cowl read as an eye on his hood; his eye is in the maw now
	if (distance(tex.rgb, vec3(0.169, 0.420, 0.408)) < 0.05) { tex.rgb = vec3(0.541, 0.431, 0.569); }
	vec2 p = (floor((FRAGCOORD.xy - org) / px) + vec2(0.5)) * px + org;
	float n = clamp(1.0 - distance(p, light) / max(radius, 1.0), 0.0, 1.0);
	float lit = n * n * (3.0 - 2.0 * n) * strength;
	vec2 to_l = normalize(light - p + vec2(0.001, 0.0));
	float edge = 0.0;
	float face = -1.0;
	if (tex.a > 0.5) {
		vec2 ts = TEXTURE_PIXEL_SIZE;
		vec2 dirs[4] = vec2[](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0));
		for (int i = 0; i < 4; i++) {
			vec2 d = dirs[i];
			if (texture(TEXTURE, UV + vec2(d.x * flip, d.y) * ts).a < 0.5) {
				edge = 1.0;
				face = max(face, dot(d, to_l));
			}
		}
	}
	vec3 body = tex.rgb * mix(vec3(1.0), warm * 1.3, 0.55 * lit);
	float a = tex.a * clamp(lit * 1.15, 0.0, 1.0);
	vec3 col = body;
	if (edge > 0.5) {
		// warm only where the light reaches and only on the side that faces it; a faint cold edge everywhere else
		float w = clamp(lit * 1.3, 0.0, 1.0) * clamp((face - 0.2) * 2.0, 0.0, 1.0);
		col = mix(mix(rim_cold, body, clamp(lit * 1.5, 0.0, 1.0)), rim_lit, w);
		a = max(a, max(edge_floor, 0.8 * w) * strength);
	}
	COLOR = vec4(col, a);
}
