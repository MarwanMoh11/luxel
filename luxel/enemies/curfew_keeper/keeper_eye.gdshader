shader_type canvas_item;
// FINALE3 PULL (Marwan: "his blue light deserves an uplift, should be more ominous and mysterious and also shouldn't poke
// weirdly through his hood"). The Keeper's eye light, drawn by redrawing a patch of his own current frame round the eye:
// every output pixel is one of HIS pixels (alpha from his art), so nothing ever shows past his silhouette; the cold light
// gathers only in his dark pixels (the hollow of the bell mouth, the shadow under the hood), never on the lit crown.
// Where his art's own eye pixel sits on his outline (some poses put it on the hood's edge) it is painted out and the
// pupil burns on the nearest inner pixels instead. Stepped into four bands like the palette (no smooth glow).
uniform vec2 eye = vec2(0.0);          // atlas pixels: the eye's centre
uniform float radius = 7.0;            // atlas pixels: how far the cold light gathers in his dark
uniform float strength = 1.0;          // 0..1 (breath, lid, flare multiply in)
uniform float flare = 0.0;             // 0..1: he sees you (the glow deepens and widens a little, no cross)
uniform float clock = 0.0;
uniform vec4 core : source_color = vec4(0.78, 0.9, 0.94, 1.0);   // ice
uniform vec4 halo : source_color = vec4(0.24, 0.43, 0.69, 1.0);  // blue
uniform vec4 deep : source_color = vec4(0.15, 0.22, 0.45, 1.0);  // deep
uniform vec4 hot : source_color = vec4(1.0, 0.96, 0.86, 1.0);    // cream
uniform vec4 shade : source_color = vec4(0.13, 0.1, 0.23, 1.0);  // night: paints out an eye pixel on the outline

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.5) { discard; }
	vec2 ts = TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV / ts) + vec2(0.5);
	vec2 d = px - eye;
	float dist = length(d * vec2(1.0, 1.25));
	float nb = min(min(texture(TEXTURE, UV + vec2(ts.x, 0.0)).a, texture(TEXTURE, UV - vec2(ts.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, ts.y)).a, texture(TEXTURE, UV - vec2(0.0, ts.y)).a));
	bool edge = nb < 0.5;
	float lum = dot(tex.rgb, vec3(0.3, 0.59, 0.11));
	bool eyecol = tex.b > 0.6 && lum > 0.55; // his art's own ice/cream eye pixels
	float r = radius * (1.0 + 0.4 * flare);
	float fall = clamp(1.0 - dist / max(r, 1.0), 0.0, 1.0);
	float dark = 1.0 - smoothstep(0.2, 0.42, lum);
	// a cold vapour rising slowly through the dark of the bell
	float rise = hash(vec2(px.x, floor(px.y + clock * 2.5)));
	float vapour = (d.y < -1.0 && abs(d.x) < 3.5 && rise > 0.84) ? 0.6 * clamp(1.0 + d.y / (r * 1.8), 0.0, 1.0) : 0.0;
	float g = max(fall * (0.55 + 0.45 * fall) * dark, vapour * dark) * strength;
	float band = floor(g * 4.0 + 0.4) / 4.0;
	vec3 col = deep.rgb;
	float a = 0.0;
	if (band >= 0.75) { col = core.rgb; a = 1.0; }
	else if (band >= 0.5) { col = halo.rgb; a = 1.0; }
	else if (band >= 0.25) { col = deep.rgb; a = 0.9; }
	if (edge && eyecol && dist < 3.0) { col = shade.rgb; a = 1.0; } // never on his outline
	// the pupil: the nearest inner pixels to the eye point
	if (!edge && dist < 1.6 && strength > 0.12) {
		col = (dist < 0.9) ? mix(core.rgb, hot.rgb, clamp(flare + 0.5 * strength, 0.0, 1.0)) : core.rgb;
		a = 1.0;
	}
	if (a <= 0.0) { discard; }
	COLOR = vec4(col, a);
}
