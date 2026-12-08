shader_type canvas_item;
// D8 FOEREAD (2026-12-07, Marwan after playing D7: "the sprites are glowing, yes, but their features should be made
// out, even in the dark ... because they're too black"). Drawn by LxFoeRead on LxFoeLights' overlay (layer 7, above
// the night, under the rims): each foe's own recorded frame, its colours lifted part of the way from what the night
// left on screen back toward its own art, so faces, props and clothes read while the body stays well under lit things
// (the night crushes every dark palette colour to one void floor: the drawn detail was gone, only rim and glint read).
//  - out = screen + (art - screen) * k * key, only where the night took most of the art's light (the screen holds
//    under gate_lo-gate_hi of the art's brightness): a foe a light already shows, Wick or a lit thing in front of it, keep
//    the screen; partly lit pixels take part of the lift. Never darkens.
//  - key: a soft moonlight from above, full at the top of the body, `key_low` at the feet (the feet sink into the
//    ground, the head and hands catch the moon).
// modulate: a = k (0..1), g = the frame's height above the feet / 256 (the key's span), r = detail (how much the art's
// own edges are sharpened against their neighbours before the lift; 0 = none).
//  - tone: the art's darkest parts (void, night) take only dark_share of the lift, its mid-tones and lights all of it,
//    so the features come up out of a body that stays dark (blind round: "move contrast inward ... the eyes and one
//    interior edge").
// restore = true (the occluder pass): an occluder drawn in front of a lifted foe (Wick, a tall prop) writes the screen
// copy back in its own silhouette, so a foe behind it is never lifted through it.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform bool restore = false;
uniform float key_low : hint_range(0.0, 1.0) = 0.70;
uniform vec3 moon = vec3(0.94, 0.97, 1.04); // the lift is moonlight: a touch cooler than the art's own colours
uniform float dark_share : hint_range(0.0, 1.0) = 0.50; // the darkest parts of the art (void, night) take this share of the lift
uniform float tone_lo = 0.06; // art luma where the lift starts rising from dark_share ...
uniform float tone_hi = 0.34; // ... to the full lift (faces, hands, trim, props: the drawn detail)
uniform float highlight = 0.35; // the art's upper mid-tones (lilac, rose, mauve: eyes, folds, trims) catch the moon a little above their own colour
uniform float baked_rim = 0.20; // the art's own baked cool rim (sky, blue: saturated blues) takes only this share: the overlay rims draw the edge
uniform vec3 rim_to = vec3(0.47, 0.29, 0.50); // ... and in the dark it turns this muted plum (a lit plane, not a blue outline; blind rounds: "move the rim pixels inward as muted plum")
uniform float rim_recolour : hint_range(0.0, 1.0) = 1.0;
uniform float gate_lo = 0.70; // the screen's share of the art's light under which a pixel takes the whole lift ...
uniform float gate_hi = 0.95; // ... and over which none (a light already shows it)
// D11 KEEPREAD2 (modulate b = 1, the Curfew Keeper only, Refine look): the SINK, the value split. His body capped near
// the void so the readable floor can't match it (blind v19: "his dark navy body blends into the floor"); his art's
// lighter parts (the bell, a coat fold) a step over the cap so the form stays; never brighter than the screen was.
uniform vec3 sink_col = vec3(0.05098, 0.04314, 0.11765); // void
uniform float sink_lo = 0.75; // the cap at the art's darkest (x sink_col) ...
uniform float sink_hi = 1.30; // ... and at its lighter parts (bell bronze, trims)
uniform float sink_lit = 0.50; // where a light shows his art (the screen keeps most of its light) he keeps this share of it:
// his detail stays readable in the lantern and he is still a clear step under the lit floor round him

varying vec4 v_mod;
varying float v_y;

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void vertex() {
	v_mod = COLOR;
	v_y = VERTEX.y; // frame px relative to the feet line (the anchor): 0 at the feet, negative above
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	if (t.a < 0.5) {
		discard;
	}
	vec3 scr = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	if (restore) {
		COLOR = vec4(scr, 1.0);
	} else if (v_mod.b > 0.5) {
		vec3 cap = sink_col * mix(sink_lo, sink_hi, smoothstep(0.10, 0.45, luma(t.rgb)));
		float lit_px = smoothstep(0.30, 0.80, luma(scr) / max(luma(t.rgb), 0.004)); // the screen's share of the art's own light
		vec3 tgt = mix(min(scr, cap), max(min(scr, cap), scr * sink_lit), lit_px);
		COLOR = vec4(mix(scr, tgt, v_mod.a), 1.0);
	} else {
		float h = max(v_mod.g * 256.0, 1.0);
		float f = clamp(1.0 + v_y / h, 0.0, 1.0); // 0 at the top of the body, 1 at the feet
		float key = mix(1.0, key_low, f * f);
		// the drawn detail a little crisper: the texel against the mean of its opaque neighbours in the art (r = how much)
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec4 n0 = texture(TEXTURE, UV + vec2(px.x, 0.0));
		vec4 n1 = texture(TEXTURE, UV - vec2(px.x, 0.0));
		vec4 n2 = texture(TEXTURE, UV + vec2(0.0, px.y));
		vec4 n3 = texture(TEXTURE, UV - vec2(0.0, px.y));
		float na = step(0.5, n0.a) + step(0.5, n1.a) + step(0.5, n2.a) + step(0.5, n3.a);
		vec3 mean = na > 0.5 ? (n0.rgb * step(0.5, n0.a) + n1.rgb * step(0.5, n1.a) + n2.rgb * step(0.5, n2.a) + n3.rgb * step(0.5, n3.a)) / na : t.rgb;
		vec3 sharp = clamp(t.rgb + v_mod.r * (t.rgb - mean), vec3(0.0), vec3(1.0));
		float tl = luma(t.rgb);
		float hl = smoothstep(0.20, 0.34, tl) * (1.0 - smoothstep(0.55, 0.75, tl)); // not the eyes and stolen lights (already bright)
		vec3 art = min(sharp * moon * (1.0 + highlight * hl), vec3(1.0));
		// only where the night took most of the art's light (the screen's share of it): a foe a light already shows keeps
		// its look, partly lit pixels take part of the lift
		float share = luma(scr) / max(luma(art), 0.004);
		float rimness = smoothstep(0.18, 0.30, t.b - t.r); // the baked blue edge (ice eyes are pale, not saturated: not it)
		art = mix(art, rim_to, rimness * rim_recolour);
		// the dark mass stays the creature's dark, its mid-tones and lights (the features) come up
		key *= mix(dark_share, 1.0, smoothstep(tone_lo, tone_hi, tl));
		key *= mix(1.0, mix(baked_rim, 1.0, rim_recolour), rimness);
		vec3 tgt = scr + (art - scr) * (v_mod.a * key);
		float w = 1.0 - smoothstep(gate_lo, gate_hi, share);
		COLOR = vec4(mix(scr, tgt, w), 1.0);
	}
}
