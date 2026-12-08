shader_type canvas_item;
// D7 CHANDCLAR (blind round 5, C #2: "Dusk conceals the actors and targets"): the Chandelier's dark veil (draw.gd
// _draw_veil) as one rect with soft holes: the lantern's pool (as the old annuli: clear to ~50 px, a half band to
// ~72), and smaller holes round Wick while his lantern is away and round each live add, so their rims and glints read.
// Quantised to 6 steps (pixel art, no smooth gradient); world space from the vertex.
uniform vec4 veil_col : source_color = vec4(0.129, 0.102, 0.231, 0.8);
uniform vec2 lan = vec2(0.0);
uniform vec2 wick = vec2(0.0);
uniform float wick_k = 0.0;
uniform vec2 adds[6];
uniform int n_adds = 0;
varying vec2 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(wp) + 0.5;
	float d = distance(p, lan);
	float v = d < 52.0 ? 0.0 : (d < 70.0 ? 0.525 : 1.0);
	float vw = smoothstep(9.0, 24.0, distance(p, wick));
	v = min(v, 1.0 - wick_k * (1.0 - vw));
	for (int i = 0; i < 6; i++) {
		if (i >= n_adds) break;
		float va = smoothstep(8.0, 20.0, distance(p, adds[i]));
		v = min(v, 1.0 - 0.85 * (1.0 - va));
	}
	v = floor(v * 6.0 + 0.5) / 6.0;
	COLOR = vec4(veil_col.rgb, veil_col.a * v);
}
