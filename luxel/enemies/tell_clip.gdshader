shader_type canvas_item;
// The danger shapes above the night (LxTellOverlay's top layer, D4L WARNSTYLE): never painted over the bodies of the
// foes drawing them or of Wick, so a shape lies under whoever stands in it while the night can't dim it. The overlay
// draws in world (canvas) coordinates with an identity transform, so VERTEX is the world point.

uniform vec4 boxes[32]; // x, y, w, h in world px
uniform int box_count = 0;
uniform bool dither = false; // the overlay's dither item: only the world checker's even pixels (x + y even)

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
			discard;
		}
	}
}
