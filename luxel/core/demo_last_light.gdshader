shader_type canvas_item;
// The demo's last scene (demo_steal.gd): the lantern as the one light left. A pool that falls off to dark, shadows
// cast by the Keeper and by Wick away from it, the Keeper's eye as a glint; `ambient` keeps the rest of the room
// visible while it fades in. Same look as the trailer's last scene (tests/luxel/trailer_demo_capture.gd).
uniform vec2 light = vec2(160.0, 90.0);
uniform float radius = 120.0;
uniform float power = 1.0;
uniform float ambient = 1.0;
uniform vec3 occ_a = vec3(0.0);
uniform vec3 occ_b = vec3(0.0);
uniform vec3 glint = vec3(0.0);
uniform float px = 1.0; // canvas pixels per art pixel (CUT CINEMA: a cutscene's bigger canvas)
uniform vec2 org = vec2(0.0); // where art pixel (0, 0) lands on the canvas
uniform vec3 dark_col = vec3(0.051, 0.043, 0.118);

float shade(vec2 p, vec2 l, vec3 o) {
	if (o.z <= 0.0) return 0.0;
	vec2 d = p - l;
	float t = dot(o.xy - l, d) / max(dot(d, d), 0.001);
	if (t <= 0.0 || t >= 1.0) return 0.0;
	float off = length(o.xy - (l + d * t));
	float past = smoothstep(-2.0, 5.0, length(d) - length(o.xy - l));
	return (1.0 - smoothstep(o.z * 0.7, o.z * 1.3, off)) * past;
}

void fragment() {
	vec2 p = (floor((FRAGCOORD.xy - org) / px) + vec2(0.5)) * px + org; // one value per art pixel
	float n = clamp(1.0 - distance(p, light) / max(radius, 1.0), 0.0, 1.0);
	float lit = n * n * (3.0 - 2.0 * n) * power;
	lit *= 1.0 - 0.9 * max(shade(p, light, occ_a), shade(p, light, occ_b));
	if (glint.z > 0.0) lit = max(lit, 0.8 * (1.0 - smoothstep(0.0, glint.z, distance(p, glint.xy))));
	COLOR = vec4(dark_col, 1.0 - clamp(max(lit, ambient), 0.0, 1.0));
}
