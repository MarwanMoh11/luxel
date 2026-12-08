shader_type canvas_item;
// D4L round 3 (LxHitVisible, docs/fullgame/compete/work/D4L_BOLTFEEL.md "Round 3"): a struck foe's own frame, pixel for
// pixel, lifted most of the way to one palette colour for 2 frames with its outline and darkest features kept (it reads
// as the foe flashing, not a flat shape), redrawn onto an overlay above the night, so a dark foe in the dark flashes as plainly
// as one in the light. The draw's modulate carries the colour (rgb) and the
// pattern: a > 0.75 every body pixel, otherwise every other pixel (the Reduced flashes setting). Read in vertex(),
// where COLOR is the modulate on every renderer (as foe_rim.gdshader).

varying vec4 v_mod;

void vertex() {
	v_mod = COLOR;
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	if (t.a < 0.5) {
		discard;
	}
	if (v_mod.a < 0.75) {
		vec2 tx = floor(UV / TEXTURE_PIXEL_SIZE);
		if (mod(tx.x + tx.y, 2.0) > 0.5) {
			discard;
		}
	}
	// the 1 px outline and the darkest features stay as drawn; every other pixel is lifted 65% toward the colour
	float l = dot(t.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(l < 0.09 ? t.rgb : mix(t.rgb, v_mod.rgb, 0.65), 1.0);
}
