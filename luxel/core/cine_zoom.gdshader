shader_type canvas_item;
// CUT CINEMA (docs/fullgame/compete/work/CUT_CINEMA.md): a cutscene's smooth zoom. The world under this pass is drawn
// at a whole number of screen pixels per art pixel; this magnifies it about the screen centre by `k` (>= 1) with
// sharp-bilinear sampling: every source pixel stays a square k pixels wide, and only the seam between two different
// pixels gets a one-screen-pixel blend (no art pixel drawn 2 and 3 pixels wide side by side).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float k = 1.0;

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 c = size * 0.5;
	vec2 s = c + (SCREEN_UV * size - c) / k; // where this screen pixel looks in the drawn world
	vec2 seam = floor(s + 0.5);
	vec2 t = seam + clamp((s - seam) * k, -0.5, 0.5); // the blend spans one output pixel at each seam
	vec2 a = floor(t - 0.5);
	vec2 w = t - 0.5 - a;
	ivec2 hi = ivec2(size) - ivec2(1);
	ivec2 i0 = clamp(ivec2(a), ivec2(0), hi);
	ivec2 i1 = clamp(ivec2(a) + ivec2(1), ivec2(0), hi);
	vec4 c00 = texelFetch(screen_tex, i0, 0);
	vec4 c10 = texelFetch(screen_tex, ivec2(i1.x, i0.y), 0);
	vec4 c01 = texelFetch(screen_tex, ivec2(i0.x, i1.y), 0);
	vec4 c11 = texelFetch(screen_tex, i1, 0);
	COLOR = vec4(mix(mix(c00.rgb, c10.rgb, w.x), mix(c01.rgb, c11.rgb, w.x), w.y), 1.0);
}
