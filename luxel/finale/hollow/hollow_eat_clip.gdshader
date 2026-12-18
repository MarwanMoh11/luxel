shader_type canvas_item;
// FINALE3 PULL: the lantern inside the Keeper's open maw: only what lies inside the opening (an ellipse, canvas
// pixels, tested per art pixel) is drawn, so once past the lip it is in the dark of the bell, never on top of it.
uniform vec2 centre = vec2(0.0);
uniform vec2 radii = vec2(8.0, 10.0);
uniform float px = 1.0;
uniform vec2 org = vec2(0.0);

void fragment() {
	vec2 p = (floor((FRAGCOORD.xy - org) / px) + vec2(0.5)) * px + org;
	vec2 d = (p - centre) / max(radii, vec2(1.0));
	if (dot(d, d) > 1.0) { discard; }
	// COLOR is already the drawn colour (vertex colour x texture)
}
