// The arena's night tint (arena_night.gdshader, arena_night_mul.gdshader share it): the cold night outside the
// light pools, the art's own colour inside them with a warm edge, in four steps.
const int MAX_LIGHTS = 24;

uniform vec3 night = vec3(0.30, 0.33, 0.56);
uniform vec3 warm = vec3(1.0, 0.93, 0.80);
uniform int light_count = 0;
uniform vec4 lights[MAX_LIGHTS]; // x, y (world px), radius (px), strength 0..1

vec3 tint_at(vec2 p) {
	float lit = 0.0;
	for (int i = 0; i < MAX_LIGHTS; i++) {
		if (i >= light_count) {
			break;
		}
		vec4 l = lights[i];
		float d = distance(p, l.xy) / max(l.z, 1.0);
		// a soft edge in four steps (the pixel look: the pool reads as rings, not a gradient)
		float f = clamp((1.0 - d) * 2.2, 0.0, 1.0);
		f = floor(f * 4.0 + 0.5) / 4.0;
		lit = max(lit, f * l.w);
	}
	vec3 edge = mix(night, warm, 0.6);
	vec3 c = lit < 0.5 ? mix(night, edge, lit * 2.0) : mix(edge, vec3(1.0), (lit - 0.5) * 2.0);
	return c;
}

