shader_type canvas_item;
// BIG SCREENS E (docs/fullgame/bigscreen/AUDIT.md 3E, LxPresent): an in-between window size. The game is drawn at the
// largest whole scale into the middle of a window-sized canvas (`view_rect`, canvas px); this magnifies it about the
// canvas centre by `k` (1 < k < 2) with sharp-bilinear sampling (the cutscene zoom's: every source pixel stays a square
// k pixels wide, only the seam between two pixels gets a one-screen-pixel blend), and paints bars outside the view.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float k = 1.0;
uniform vec4 view_rect = vec4(0.0, 0.0, 320.0, 180.0);
uniform vec4 bar_col : source_color = vec4(0.05098, 0.04314, 0.11765, 1.0);

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 c = size * 0.5;
	vec2 s = c + (SCREEN_UV * size - c) / k; // where this screen pixel looks on the drawn canvas
	if (s.x < view_rect.x || s.y < view_rect.y || s.x > view_rect.x + view_rect.z || s.y > view_rect.y + view_rect.w) {
		COLOR = bar_col;
	} else {
		vec2 seam = floor(s + 0.5);
		vec2 t = seam + clamp((s - seam) * k, -0.5, 0.5);
		vec2 a = floor(t - 0.5);
		vec2 w = t - 0.5 - a;
		ivec2 lo = ivec2(view_rect.xy);
		ivec2 hi = ivec2(view_rect.xy + view_rect.zw) - ivec2(1);
		ivec2 i0 = clamp(ivec2(a), lo, hi);
		ivec2 i1 = clamp(ivec2(a) + ivec2(1), lo, hi);
		vec4 c00 = texelFetch(screen_tex, i0, 0);
		vec4 c10 = texelFetch(screen_tex, ivec2(i1.x, i0.y), 0);
		vec4 c01 = texelFetch(screen_tex, ivec2(i0.x, i1.y), 0);
		vec4 c11 = texelFetch(screen_tex, i1, 0);
		COLOR = vec4(mix(mix(c00.rgb, c10.rgb, w.x), mix(c01.rgb, c11.rgb, w.x), w.y), 1.0);
	}
}
