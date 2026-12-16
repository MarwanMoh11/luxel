// The arena's night (Bell Isle's night look for the Arcade): the props, lamps and anything else using this material
// are dimmed to the cold night tint except inside the light pools (Wick's lantern, the lit lamps).
shader_type canvas_item;

#include "res://luxel/arcade/world/arena_night.gdshaderinc"

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(c.rgb * tint_at(floor(world) + vec2(0.5)), c.a);
}
