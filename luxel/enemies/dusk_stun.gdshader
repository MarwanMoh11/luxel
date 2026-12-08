shader_type canvas_item;
// The bell stun on a foe's own silhouette (LxDuskStun sets it as the foe's material while it is stunned). Since D4C
// the light bell (Dawn) stuns, and every foe is a piece of the night: the stun reads as the foe caught in light,
// dazzled. Only textured draws change (the sprite frame); untextured draws (shadow, rings, bars) pass through.
// The sprite is re-coloured onto a warm light ramp of Last Light colours by its brightness (void outline kept, the
// dark body lit up through dusk / mauve / stone, highlights gold), its top edges caught by the light in cream and its
// side edges a step brighter, a slow glint of light sweeping across it and a few cream sparkles. `amount` dissolves
// the light in through an ordered 4x4 dither; at the thaw LxDuskStun pulses it off and on while `shiver` shakes the foe
// 1 px, then drops it. Coral (the danger colour) is never used.

uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float thawing : hint_range(0.0, 1.0) = 0.0;
uniform float shiver = 0.0; // px: the foe shakes the dazzle off as it thaws
uniform float clock = 0.0;
uniform bool reduced = false;
uniform vec4 c_r0 : source_color; // outline (void)
uniform vec4 c_r1 : source_color; // shadowed body (dusk)
uniform vec4 c_r2 : source_color; // body (mauve)
uniform vec4 c_r3 : source_color; // lit body (stone)
uniform vec4 c_r4 : source_color; // highlights (gold)
uniform vec4 c_r5 : source_color; // the light's edge (cream)
uniform vec4 c_glint : source_color; // sparkles (cream)

varying vec4 v_mod;

void vertex() {
	v_mod = COLOR;
	VERTEX.x += shiver;
}

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 ramp(int s) {
	if (s <= 0) return c_r0.rgb;
	if (s == 1) return c_r1.rgb;
	if (s == 2) return c_r2.rgb;
	if (s == 3) return c_r3.rgb;
	if (s == 4) return c_r4.rgb;
	return c_r5.rgb;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	bool textured = TEXTURE_PIXEL_SIZE.x < 0.1 && TEXTURE_PIXEL_SIZE.y < 0.1;
	// A hit's overbright flash (hit_react's self_modulate) still shows; a plain sprite tint is dropped so the
	// light ramp stays on palette.
	vec3 mod_rgb = max(max(v_mod.r, v_mod.g), v_mod.b) > 1.05 ? v_mod.rgb : vec3(1.0);
	vec4 outc = tex * v_mod;
	if (textured && tex.a > 0.01 && amount > 0.0) {
		vec2 texel = floor(UV / TEXTURE_PIXEL_SIZE);
		float l = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		// a dark body is lifted into the light: near-black stays the void outline (it keeps the shape), the dark coat
		// (night, dusk, deep) becomes mauve, its mid-tones (plum, wine, mauve) stone, its brightest pixels (an eye, the stolen glow) gold;
		// dusk (c_r1) is used only by the glint stepping up from the outline
		int s = l < 0.07 ? 0 : (l < 0.24 ? 2 : (l < 0.50 ? 3 : 4));
		// the light's edge: a texel lit from above (top neighbour empty) in cream, sides a step brighter
		float up = texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
		float lf = texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a;
		float rt = texture(TEXTURE, UV + vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a;
		bool rim_top = up < 0.5;
		if (rim_top) {
			s = 5;
		} else if ((lf < 0.5 || rt < 0.5) && s < 4) {
			s += 1;
		}
		if (!reduced) {
			// a slow diagonal glint of light sweeping across it
			float d = mod(texel.x + texel.y - clock * 16.0, 44.0);
			if (d < 2.0 && s >= 1 && s < 5) {
				s += 1;
			}
		}
		vec3 col = ramp(s);
		if (!reduced && s >= 2 && !rim_top) {
			float h = hash2(texel + vec2(floor(clock * 4.0) * 7.0, 3.0));
			if (h > 0.985) {
				col = c_glint.rgb;
			}
		}
		float b = bayer4(texel);
		if (b < amount) {
			outc = vec4(col * mod_rgb, tex.a * v_mod.a);
		}
	}
	COLOR = outc;
}
