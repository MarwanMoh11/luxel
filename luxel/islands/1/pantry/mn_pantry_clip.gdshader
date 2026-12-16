shader_type canvas_item;
// The pantry's above-the-night layers (LxMnPantryOverlay: the safe's wheel and studs, the eye's danger band): the tell
// overlay's box cut-out (tell_clip.gdshader) plus Wick's exact drawn frame (PANTRY_WHEEL round 3), so what lies on the
// wall or floor behind him is hidden only where his art is, never in a box round him (his hand on the wheel's rim
// covers the rim, not a square of wheel). The layer draws in world coordinates with an identity transform.

uniform vec4 boxes[32]; // x, y, w, h in world px
uniform int box_count = 0;
uniform bool act_on = false; // Wick's frame (LxActorLight's record)
uniform sampler2D act_tex : filter_nearest;
uniform vec4 act_x = vec4(1.0, 0.0, 0.0, 1.0); // world -> his frame's space: x.x, x.y, y.x, y.y
uniform vec2 act_o = vec2(0.0);
uniform vec4 act_dst = vec4(0.0);
uniform vec4 act_src = vec4(0.0);

varying vec2 wpos;

void vertex() {
	wpos = VERTEX;
}

void fragment() {
	for (int i = 0; i < 32; i++) {
		if (i >= box_count) {
			break;
		}
		vec4 b = boxes[i];
		if (wpos.x >= b.x && wpos.y >= b.y && wpos.x < b.x + b.z && wpos.y < b.y + b.w) {
			discard;
		}
	}
	if (act_on) {
		vec2 p = floor(wpos) + vec2(0.5);
		vec2 l = vec2(act_x.x * p.x + act_x.z * p.y, act_x.y * p.x + act_x.w * p.y) + act_o - act_dst.xy;
		if (l.x >= 0.0 && l.y >= 0.0 && l.x < act_dst.z && l.y < act_dst.w
				&& texelFetch(act_tex, ivec2(floor(act_src.xy + l)), 0).a > 0.5) {
			discard;
		}
	}
}
