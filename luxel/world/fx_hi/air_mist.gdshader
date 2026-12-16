shader_type canvas_item;
// Big screens D2 `-- air=1` (LxAirMist): fine drifting mist at screen resolution, drawn in the world under the actors,
// so the night veil grades it like the floor (it can never light the night up). Two noise octaves drifting at different
// speeds, the finer one with a little parallax against the camera; ground mist outdoors (base_a), thicker over voids,
// pits and water edges (void_mask, a bilinear tile mask), none indoors except over voids.

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D void_mask : filter_linear, repeat_disable;
uniform vec2 map_px = vec2(320.0, 180.0);
uniform vec2 cam = vec2(0.0);
uniform float time = 0.0;
uniform float base_a = 0.0;
uniform float void_a = 0.0;
uniform vec4 tint : source_color = vec4(0.62, 0.70, 0.86, 1.0);
uniform vec4 tint_deep : source_color = vec4(0.36, 0.42, 0.62, 1.0);

varying vec2 world;

void vertex() {
	world = VERTEX;
}

void fragment() {
	vec2 w = world;
	float n1 = texture(noise_tex, w / 230.0 + vec2(time * 0.0055, time * 0.0018)).r;
	float n2 = texture(noise_tex, (w + cam * 0.06) / 96.0 + vec2(-time * 0.0040, time * 0.0029) + 0.37).r;
	float n3 = texture(noise_tex, (w + cam * 0.12) / 41.0 + vec2(time * 0.0090, -time * 0.0021) + 0.71).r;
	float m = smoothstep(0.30, 0.78, n1 * 0.58 + n2 * 0.30 + n3 * 0.12);
	float v = texture(void_mask, w / map_px).r;
	float a = m * (base_a + v * void_a);
	vec3 c = mix(tint_deep.rgb, tint.rgb, clamp(n2 * 1.2 - 0.1, 0.0, 1.0));
	COLOR = vec4(c, a);
}
