shader_type canvas_item;
// INTERACT: the pen of LxInteractCue's mask. Writes a cued object's drawn frame flat (its opaque texels only): r = 1,
// g = outline strength, b = light lift / press flash (from the draw's modulate r and g). Untextured shapes (the foot
// ellipse of a thing drawn in code) are written whole.

varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

void fragment() {
	bool textured = TEXTURE_PIXEL_SIZE.x < 0.5 && TEXTURE_PIXEL_SIZE.y < 0.5;
	float a = textured ? texture(TEXTURE, UV).a : 1.0;
	if (a < 0.5) {
		discard;
	}
	COLOR = vec4(1.0, vcol.r, vcol.g, 1.0);
}
