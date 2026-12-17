shader_type canvas_item;
render_mode blend_disabled;
// LxActorMask: each actor's drawn frame written flat into the mask, its opaque pixels carrying the actor's feet row
// (the draw's modulate: r = low byte, g = high byte, relative to the mask's top). Transparent pixels are skipped.
// A draw with b = 1 is a prop or toy drawn in front of an actor: its opaque pixels clear the mask again.

varying vec4 feet;

void vertex() {
	feet = COLOR;
}

void fragment() {
	if (texture(TEXTURE, UV).a < 0.5) {
		discard;
	}
	COLOR = feet.b > 0.5 ? vec4(0.0) : vec4(feet.rg, 0.0, 1.0); // b set: something drawn in front of an actor (erases)
}
