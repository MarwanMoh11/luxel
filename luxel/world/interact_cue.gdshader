shader_type canvas_item;
// INTERACT (2026-12-17, docs/fullgame/opengame/notes/INTERACT.md): the use cue above the night. LxInteractCue draws its
// mask (one texel per world pixel: r = a cued object's drawn silhouette, g = its outline strength, b = its light lift /
// press flash) as one texture rect in world coordinates; this keeps only the ring one pixel outside each silhouette
// (lit cream where the light falls on a top edge, gold down the sides) and the faint lift inside it. Its glints are
// untextured draws and pass through. Never painted over Wick's body (boxes, world px), so he stays in front.

uniform vec4 c_side : source_color;
uniform vec4 c_top : source_color;
uniform vec4 c_fill : source_color;
uniform vec4 boxes[8];
uniform int box_count = 0;

varying vec2 wpos;
varying vec4 vcol;

void vertex() {
	wpos = VERTEX;
	vcol = COLOR;
}

void fragment() {
	for (int i = 0; i < 8; i++) {
		if (i >= box_count) {
			break;
		}
		vec4 b = boxes[i];
		if (wpos.x >= b.x && wpos.y >= b.y && wpos.x < b.x + b.z && wpos.y < b.y + b.w) {
			discard;
		}
	}
	bool textured = TEXTURE_PIXEL_SIZE.x < 0.1 && TEXTURE_PIXEL_SIZE.y < 0.1;
	if (!textured) {
		COLOR = vcol;
	} else {
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec4 c = texture(TEXTURE, UV);
		if (c.a > 0.5) {
			if (c.b < 0.02) {
				discard;
			}
			COLOR = vec4(c_fill.rgb, c.b * 0.55);
		} else {
			vec4 up = texture(TEXTURE, UV - vec2(0.0, px.y));
			vec4 dn = texture(TEXTURE, UV + vec2(0.0, px.y));
			vec4 lf = texture(TEXTURE, UV - vec2(px.x, 0.0));
			vec4 rt = texture(TEXTURE, UV + vec2(px.x, 0.0));
			float m = max(max(up.a, dn.a), max(lf.a, rt.a));
			if (m < 0.5) {
				discard;
			}
			float inten = max(max(up.g * step(0.5, up.a), dn.g * step(0.5, dn.a)), max(lf.g * step(0.5, lf.a), rt.g * step(0.5, rt.a)));
			float fl = max(max(up.b * step(0.5, up.a), dn.b * step(0.5, dn.a)), max(lf.b * step(0.5, lf.a), rt.b * step(0.5, rt.a)));
			bool top = dn.a > 0.5 && up.a < 0.5;
			vec3 col = top ? c_top.rgb : c_side.rgb;
			col = mix(col, c_top.rgb, clamp(fl * 1.6, 0.0, 1.0));
			float a = clamp(inten + fl * 0.8, 0.0, 1.0);
			if (a < 0.02) {
				discard;
			}
			COLOR = vec4(col, a);
		}
	}
}
