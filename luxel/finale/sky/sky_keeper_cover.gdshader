shader_type canvas_item;
// FINALE3 KEEPFIGHT (sky_keeper_cover.gd): Wick's super lantern is drawn on its own layer above the night, so when Wick
// stood behind the Keeper it showed through his body (Marwan: "I dont like how you can see through him and see the
// lantern at all times"). This mask hides the lantern's pixels wherever the Keeper's drawn frame covers them while Wick is
// behind him, so the lantern sits at Wick's depth like Wick himself.

uniform bool on = false;
uniform sampler2D mask_tex : filter_nearest;
uniform vec4 src_rect;      // the drawn frame's region on the sheet, px (x, y, w, h)
uniform vec2 sheet_size;
uniform vec2 origin;        // world point the frame's anchor is drawn at
uniform vec2 anchor;        // the anchor inside the frame, px
uniform float flip = 1.0;   // -1 when the frame is drawn mirrored
uniform vec4 clip;          // world rect the mask may act in (round the hand lantern)

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	if (on && world.x >= clip.x && world.y >= clip.y && world.x < clip.x + clip.z && world.y < clip.y + clip.w) {
		vec2 fp = vec2((world.x - origin.x) * flip, world.y - origin.y) + anchor;
		if (fp.x >= 0.0 && fp.y >= 0.0 && fp.x < src_rect.z && fp.y < src_rect.w) {
			if (texture(mask_tex, (src_rect.xy + floor(fp) + 0.5) / sheet_size).a > 0.5) {
				discard;
			}
		}
	}
	COLOR = c;
}
