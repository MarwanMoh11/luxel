shader_type canvas_item;
// D10 LITFLOOR (LxFightFloor): an awake fight's arena floor lifted to a mid value, drawn just above the ground and under
// every actor (z -3 in the world canvas): the screen copy here holds only the floor (the painted ground and floor toys
// drawn before it; no other world item reads the screen), so the floor lifts while foes, Wick, props and tells keep
// their own darker values. Each floor pixel under lift_mid rises toward it (lift_k of the way; brighter art is left as
// it is), keeping its own hue (a gain, at most lift_smax); what a near-black pixel can't get from its own colour comes
// in the night's colour (fill_col: deep outdoors, plum indoors). The night shader then grades it (fight_tint). The rect is the arena grown by feather / 2 on each
// side; the edge falls off across the arena's border, matching darkness.gdshader's fight_weight.
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec3 fill_col = vec3(0.24, 0.17, 0.36);
uniform float lift_mid = 0.42;
uniform float lift_k = 0.60;
uniform float lift_smax = 2.0;
uniform float edge_fall = 0.30; // the lift falls this much from the arena's middle to its edge (depth)
uniform vec2 arena_size = vec2(100.0, 100.0);
uniform float round_r = 12.0;
uniform float feather = 28.0;
uniform float fade = 0.0;
// the room's floor mask (LxFightFloor._build_mask): only walkable ground lifts; walls (mask_wall) and void stay dark
uniform sampler2D floor_mask : hint_default_white, filter_linear;
uniform vec2 mask_px = vec2(1.0, 1.0);
uniform float mask_wall = 0.4;
uniform vec2 rect_origin = vec2(0.0, 0.0);

void fragment() {
	vec2 full = arena_size + vec2(feather);
	vec2 p = UV * full - full * 0.5;
	vec2 half_sz = arena_size * 0.5;
	float rr = min(round_r, min(half_sz.x, half_sz.y));
	vec2 q = abs(p) - (half_sz - vec2(rr));
	float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - rr;
	float w = (1.0 - smoothstep(-feather * 0.5, feather * 0.5, sd)) * fade;
	w *= 1.0 - edge_fall * smoothstep(0.55, 1.15, length(p / max(half_sz, vec2(1.0))));
	w *= clamp((texture(floor_mask, (rect_origin + UV * full) / mask_px).r - mask_wall) / (1.0 - mask_wall), 0.0, 1.0);
	vec3 scr = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	const vec3 LW = vec3(0.299, 0.587, 0.114);
	float l = dot(scr, LW);
	float lt = l + max(0.0, lift_mid - l) * lift_k;
	float g = min(lt / max(l, 0.0001), lift_smax);
	vec3 lifted = scr * g + fill_col / max(dot(fill_col, LW), 0.0001) * max(0.0, lt - l * g);
	COLOR = vec4(mix(scr, clamp(lifted, vec3(0.0), vec3(1.0)), w), 1.0);
}
