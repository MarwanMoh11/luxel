shader_type canvas_item;
// The danger shapes above the night (LxTellOverlay's top layer, D4L WARNSTYLE): never painted over the bodies of the
// foes drawing them or of Wick, so a shape lies under whoever stands in it while the night can't dim it. The overlay
// draws in world (canvas) coordinates with an identity transform, so VERTEX is the world point.

uniform vec4 boxes[32]; // x, y, w, h in world px
uniform int box_count = 0;
uniform bool dither = false; // the overlay's dither item: only the world checker's even pixels (x + y even)
// The actor mask (LxActorMask, Refine look): when it is on, a box only clears the pixels an actor's drawn frame covers,
// so the wash lies round the body, not round its box (Marwan, 2026-12-18: a lit square round Wick in a rush lane).
uniform bool act_on = false;
uniform sampler2D act_mask : filter_nearest, repeat_disable;
uniform vec2 act_origin = vec2(0.0);

varying vec2 wpos;

void vertex() {
	wpos = VERTEX;
}

void fragment() {
	if (dither && mod(floor(wpos.x) + floor(wpos.y), 2.0) > 0.5) {
		discard;
	}
	for (int i = 0; i < 32; i++) {
		if (i >= box_count) {
			break;
		}
		vec4 b = boxes[i];
		if (wpos.x >= b.x && wpos.y >= b.y && wpos.x < b.x + b.z && wpos.y < b.y + b.w) {
			if (!act_on) {
				discard;
			}
			ivec2 q = ivec2(floor(wpos - act_origin));
			ivec2 ms = textureSize(act_mask, 0);
			if (q.x >= 0 && q.y >= 0 && q.x < ms.x && q.y < ms.y && texelFetch(act_mask, q, 0).a > 0.5) {
				discard;
			}
		}
	}
}
