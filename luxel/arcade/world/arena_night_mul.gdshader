// The arena's night over the ground: a multiply pass (the Night node draws one rect over the view), so the painted
// ground dims to the night tint outside the light pools and keeps its colour inside them.
shader_type canvas_item;
render_mode blend_mul;

#include "res://luxel/arcade/world/arena_night.gdshaderinc"

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	COLOR = vec4(tint_at(floor(world) + vec2(0.5)), 1.0);
}
