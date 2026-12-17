shader_type canvas_item;
render_mode blend_disabled, unshaded; // the veil is opaque: no destination read
// BIG SCREENS C (docs/fullgame/bigscreen/WP_C.md): the split composite. Everything above `fragment` down to cls_at is
// darkness_refine.gdshader's own header, copied unchanged (light_field_check holds the two uniform lists equal): the
// darkness layer sends the same uniforms to one material and LxLightRefine.shader_for swaps this shader in while
// LxLightField's split runs. Below the header: the composite (see its comment).
//
// darkness_refine.gdshader's header follows.
// D11 LIGHTDIR-REFINE (docs/fullgame/compete/work/LIGHT_DIR_REFINE.md): today's Bell Isle night (darkness.gdshader's
// demo branch) evolved, behind `-- look=refine` (LxLightRefine; the darkness layer swaps this shader in only while the
// Bell Isle night look is on). Kept: the smooth pool falloff, the night colour and level, bells, the beacons' spatial
// lift and its flood rim, the spooky pool shape, fog in the dark, vignettes. Changed:
//  1. light stops at walls (a per-room tile mask, a short march from the pixel to each light) and lights a wall only on
//     its face (the wall rows standing on floor, as if lit at their foot, fading up); wall tops take rf_top; void none;
//  2. a light has a tint (light_tint) and reveals the art in it: no additive gold, no fog in the pool's edge, and the
//     art's own colour is restored where light falls (no grey between the warm pool and the cool night);
//  3. one darkness level per place: mix(rf_lit_shade, rf_dark_shade, depth), depth = the Dusk bell or the place's
//     light-is-progress (share, or the beacons' spatial lift); no lit zones, no fight easing, no lit fight floor.
// Same uniforms as darkness.gdshader for the parts it keeps (LxDarknessLayer sets both the same way).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 cam_origin = vec2(0.0, 0.0);
uniform vec2 view_size = vec2(320.0, 180.0);
uniform float darkness_strength : hint_range(0.0, 1.0) = 0.56;
uniform float wave_radius = 0.0;
uniform vec2 wave_origin = vec2(640.0, 180.0);
uniform float wave_active = 0.0;
uniform float vignette_strength : hint_range(0.0, 0.5) = 0.14;
uniform float danger_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float transition_fade : hint_range(0.0, 1.0) = 0.0;
uniform float dungeon_shafts : hint_range(0.0, 1.0) = 0.0;
uniform float shader_clock = 0.0;
uniform float phase_flash : hint_range(0.0, 1.0) = 0.0;
uniform float focus_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 lights[24];
uniform int light_count = 0;
uniform int lantern_count = 0;
uniform vec4 bell_lights[3];
uniform float indoor : hint_range(0.0, 1.0) = 0.0;
uniform vec3 night_cool_out = vec3(0.21, 0.26, 0.44);
uniform vec3 night_cool_in = vec3(0.21, 0.175, 0.28);
uniform float night_far : hint_range(0.0, 1.0) = 0.38;
uniform float night_haze : hint_range(0.0, 0.5) = 0.16;
uniform float night_mist : hint_range(0.0, 0.3) = 0.08;
uniform float night_shape : hint_range(0.0, 1.0) = 0.40;
uniform float night_depth : hint_range(0.0, 1.0) = 0.0;
uniform bool lift_spatial = false;
uniform vec4 lift_src[24];
uniform float lift_front[24];
uniform int lift_count = 0;
uniform float lit_level = 0.30;
uniform vec4 warm_pools[3];
uniform int warm_count = 0;
uniform bool spooky_on = false;
uniform float sp_pool = 1.0;
uniform float sp_soft = 0.0;
uniform float sp_ragged = 0.0;
uniform float sp_flick = 0.0;
uniform float sp_ambient = 1.0;
uniform float sp_accent = 1.0;
uniform float sp_cold = 0.0;
uniform float sp_fog = 0.0;
uniform float sp_vig = 0.0;
uniform float sp_lamp = 1.0;
// Refine (LxLightRefine.send)
uniform vec3 light_tint[24];
uniform vec4 light_ex[24]; // xy: where the light leaves from (pushed out of the wall it hangs on), z: 1 = walls stop it
uniform sampler2D occ_soft : hint_default_black, filter_linear; // one texel a tile: r wall, g floor or water, b void
uniform sampler2D occ_cls : hint_default_black, filter_nearest; // the same texture, read per tile
uniform vec2 occ_px = vec2(1.0, 1.0);
uniform float occ_tile = 16.0;
uniform float occ_on = 0.0;
uniform float rf_lit_shade = 0.70;
uniform float rf_dark_shade = 0.985;
uniform float rf_top = 0.14;
// Outdoors the solid tiles are mostly hedges, bushes, woods and ledges painted like the ground round them: they take more
// of a light from above, stop only part of it, and keep part of the readable floor (no tile-shaped seams in the grass).
uniform float rf_top_out = 0.60;
uniform float rf_block_out = 0.60;
uniform float rf_wallfloor_out = 0.50;
uniform float rf_face_fall = 0.55;
uniform float rf_restore = 0.80;
uniform float rf_guard = 0.50;
// Readable floor (Marwan's pick 2026-12-08, "in between": today's mood, Practical's readable floors): walkable ground keeps
// the art about two steps down in the night's hue (moon blue out, violet in), walls and masses stay near-black; a place
// whose lights are lit brings its floor up a step more; the Dusk bell takes it back.
uniform vec3 rf_floor_out = vec3(0.27, 0.32, 0.50);
uniform vec3 rf_floor_in = vec3(0.42, 0.34, 0.52);
uniform float rf_floor = 0.85;
uniform float rf_floor_lit = 1.0;
uniform float rf_floor_litk = 0.35; // the readable-floor lift left once every light of the place is lit (indoors)
uniform float rf_floor_litk_out = 0.0; // outdoors none: a lit island has its own lift (the flood read as a wash with it)
const float LIFT_SOFT = 150.0; // the lift front's width (px): light runs out soft, no hard circle (light_lift.gd FRONT_SOFT)
const float LIFT_MOON = 0.70; // how much of the painted colour the lift alone (no fire near) gives back to the night's hue
const float LIFT_WARM_R = 210.0; // how far a lifting light's own warmth reaches
const float LIFT_SHADE_OUT = 0.80; // the darkness left where the beacons' pools lift it fully, outdoors; rooms keep rf_lit_shade
// LIGHTMATCH (2026-12-08, Marwan on v20e's kitchen: "too dark should be like other rooms high quality lighting with dark
// areas ... the floors lit up should be dark normally with lights on it"): every interior has one look in every state. The
// base no longer swings from flat-lit (shade 0.52 everywhere once the place's share of lights is lit) to near-black (0.985):
// a readable night base (floor and walls lifted from their own art), darker the further from any light, and pools only
// where the room's real lights fall. Lit vs unlit still differs (fewer pools, a step lower base) so a doused fire reads.
uniform float in_shade_lit = 0.90;   // indoors: the darkness outside any pool, every light of the room lit
uniform float in_shade_dark = 0.955; // and none lit
uniform float in_floor_lit = 1.00;   // the readable floor lift, lit / unlit
uniform float in_floor_dark = 0.90;
uniform float in_wall = 0.75;        // walls and wall tops take this much of the floor lift (muted, readable)
uniform float in_far = 0.22;         // how much darker the base is far from every light (corners, edges)
uniform float in_floor_gain = 1.12;  // the readable base's level indoors (x the floor lift's colour)
uniform float in_dusk_floor = 0.0;   // the Dusk bell takes this much of the base (0: it drains the lamps and cools the room, never black)
uniform float rf_core = 0.22; // a light's core stands a little above the art (the pool stays the brightest thing on the floor)
// DARKFIX (2026-12-16, Marwan on the big screen: "the dark areas ... its ugly"): in the deep night the ground art's own
// two-tone dithers (grass shading, cliff faces, the sky's nebulae) read as a halftone dot screen. There the art is read
// through a small edge-keeping blur (a 3x3 world-px tent, taps weighted by how close they are to the pixel's own tone)
// on isolated pixels only (a dither dot or checker cell: no orthogonal neighbour of its tone): the dots merge, lines,
// mortar, outlines and flat art stay as painted, faded in only where the night is deep: pools stay crisp.
uniform float night_smooth = 1.0;
// DARKFIX round 2: the drop per world px from the painted cliff edge (LxDropMask; walls keep the tile mask), and a
// blurred copy of the ground that a drop's dithers are laid over in the deep night. drop_on 0 = the tile drop.
uniform sampler2D drop_tex : hint_default_black, filter_linear;
uniform sampler2D mason_tex : hint_default_black, filter_linear;
uniform vec2 drop_px = vec2(1.0, 1.0);
uniform float drop_on = 0.0;
uniform sampler2D sky_tex : hint_default_black, filter_linear;

uniform vec3 col_void = vec3(0.05098, 0.04314, 0.11765);
uniform vec3 col_night = vec3(0.12941, 0.10196, 0.23137);
uniform vec3 col_wine = vec3(0.62745, 0.27451, 0.41569);
uniform vec3 col_coral = vec3(0.88627, 0.44706, 0.35686);
uniform vec3 col_apricot = vec3(0.96078, 0.66275, 0.41569);
uniform vec3 col_sky = vec3(0.47059, 0.66275, 0.85490);
uniform vec3 col_gold = vec3(1.0, 0.85098, 0.54902);
uniform vec3 col_cream = vec3(1.0, 0.95686, 0.86275);
uniform vec3 col_deep = vec3(0.14902, 0.21961, 0.45098);
uniform vec3 col_dusk = vec3(0.23922, 0.17255, 0.36078);
uniform vec3 col_plum = vec3(0.41569, 0.23922, 0.43529);

float lum(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// DARKFIX: the art at `suv` through the edge-keeping 3x3 world-px tent (a 1-px checker comes out flat), `k` of the way (see night_smooth).
vec3 night_soft(vec3 src, vec2 suv, float k) {
	if (k <= 0.004) {
		return src;
	}
	vec2 o = vec2(1.0) / view_size; // one world px in screen uv
	float l = lum(src);
	// The four edge taps first: a pixel with two or more orthogonal neighbours of its own tone is a line, mortar or flat
	// art (most pixels): kept as painted, no more taps. A dither dot or checker cell has at most one.
	vec3 e0 = texture(screen_tex, suv + vec2(-o.x, 0.0)).rgb;
	vec3 e1 = texture(screen_tex, suv + vec2(o.x, 0.0)).rgb;
	vec3 e2 = texture(screen_tex, suv + vec2(0.0, -o.y)).rgb;
	vec3 e3 = texture(screen_tex, suv + vec2(0.0, o.y)).rgb;
	vec4 de = abs(vec4(lum(e0), lum(e1), lum(e2), lum(e3)) - vec4(l));
	vec4 sim4 = vec4(1.0) - smoothstep(vec4(0.02), vec4(0.05), de);
	float iso = 1.0 - smoothstep(1.2, 2.0, sim4.x + sim4.y + sim4.z + sim4.w);
	if (iso <= 0.004) {
		return src;
	}
	vec4 we = 2.0 * (vec4(1.0) - smoothstep(vec4(0.17), vec4(0.30), de));
	vec3 acc = src * 4.0 + e0 * we.x + e1 * we.y + e2 * we.z + e3 * we.w;
	float ws = 4.0 + we.x + we.y + we.z + we.w;
	for (int i = 0; i < 4; i++) { // the corners (a 3x3 tent: a 1-px checker comes out flat, a lone dot at a quarter)
		vec3 s = texture(screen_tex, suv + vec2(i % 2 == 0 ? -o.x : o.x, i < 2 ? -o.y : o.y)).rgb;
		float w = 1.0 - smoothstep(0.17, 0.30, abs(lum(s) - l));
		acc += s * w;
		ws += w;
	}
	return mix(src, acc / ws, k * iso);
}

float drop_at(vec2 wp) {
	vec2 uv = wp / drop_px;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x >= 1.0 || uv.y >= 1.0) {
		return 0.0;
	}
	return texture(drop_tex, uv).r;
}

vec2 drop_at2(vec2 wp) { // r drop, g masonry (a wall tile's pixels that aren't painted as ground)
	vec2 uv = wp / drop_px;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x >= 1.0 || uv.y >= 1.0) {
		return vec2(0.0);
	}
	return vec2(texture(drop_tex, uv).r, texture(mason_tex, uv).r);
}

// DARKFIX r2: in the deep night a drop's painted dithers (the sky's gradients, the cliff's speckle) are laid over the
// blurred ground: one smooth dark. Stars, props and actors (far from the blur's tone) stay as drawn.
vec3 night_drop(vec3 src, vec2 wp, float k) {
	if (drop_on < 0.5 || k <= 0.004) {
		return src;
	}
	float dv = drop_at(wp);
	if (dv <= 0.01) {
		return src;
	}
	vec3 sk = texture(sky_tex, wp / drop_px).rgb;
	float near = 1.0 - smoothstep(0.05, 0.12, abs(lum(src) - lum(sk)));
	return mix(src, sk, dv * near * k);
}

// PANTRY_WHEEL rounds 3-4 (LxActorLight / LxActorMask): every actor's drawn pixels (Wick, foes, bosses, Pip) are lit as
// the floor it stands on (same column, its feet's row, read from the mask), so a body in front of a wall no longer takes
// the wall's dark tone above the tile line.
uniform bool act_on = false;
uniform sampler2D act_mask : filter_nearest, repeat_disable;
uniform vec2 act_origin = vec2(0.0);
vec2 act_floor(vec2 wp) {
	if (!act_on) {
		return wp;
	}
	ivec2 q = ivec2(floor(wp - act_origin));
	ivec2 ms = textureSize(act_mask, 0);
	if (q.x < 0 || q.y < 0 || q.x >= ms.x || q.y >= ms.y) {
		return wp;
	}
	vec4 m = texelFetch(act_mask, q, 0);
	if (m.a < 0.5) {
		return wp;
	}
	float feet = act_origin.y + floor(m.r * 255.0 + 0.5) + 256.0 * floor(m.g * 255.0 + 0.5);
	return wp.y < feet - 2.0 ? vec2(wp.x, feet - 2.0) : wp; // 2 px over the feet: the floor under the body, not its edge
}

float bell_reach(vec4 wave, vec2 world_px) {
	return wave.w * (1.0 - smoothstep(wave.z - 48.0, wave.z, distance(world_px, wave.xy)));
}

// The tile under a world point: r wall, g floor or water, b void. Outside the map reads as floor.
vec3 cls_at(vec2 wp) {
	vec2 uv = wp / occ_px;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x >= 1.0 || uv.y >= 1.0) {
		return vec3(0.0, 1.0, 0.0);
	}
	return texture(occ_cls, uv).rgb;
}

// The split composite, run per screen pixel. The light field (light_field.gdshader, rendered by LxLightField at one texel a world px)
// carries everything that needs the 24-light loop, the march over the wall mask and the beacons' lift; it is read here
// with bilinear filtering at the pixel's continuous world position, so pools, rims and fronts fall off smoothly instead
// of in game-pixel blocks. Everything cheap and per pixel (the tile class and wall faces, the bell waves, the lantern's
// nearness, mist, fog, vignettes) is worked out here at screen resolution. The colour rules below are the same code as
// darkness_refine.gdshader's fragment, line for line, with the field values in place of the loop's. A fine dither
// (about one 8-bit step, triangular) keeps the dark gradients from banding on big screens.

uniform sampler2D field_tex : hint_default_black, filter_linear, repeat_disable;
uniform vec2 field_origin = vec2(0.0); // world px of the field's top-left texel corner
uniform vec2 field_tile = vec2(326.0, 186.0); // one tile, texels (five side by side)
uniform float field_res = 1.0; // texels per world px
uniform float split_dither = 1.0;

vec4 lx_field(float tile, vec2 wp) {
	vec2 t = (wp - field_origin) * field_res;
	return texture(field_tex, vec2((tile * field_tile.x + t.x) / (5.0 * field_tile.x), t.y / field_tile.y));
}

// One texel, unfiltered (texelFetch: the field texture is bound once, filter_linear; a second nearest sampler of the same
// texture flipped GL compat's per-texture filter for both reads).
float lx_field_near(float tile, vec2 wp) {
	ivec2 t = ivec2(floor((wp - field_origin) * field_res));
	ivec2 ts = ivec2(field_tile);
	t = clamp(t, ivec2(0), ts - ivec2(1));
	return texelFetch(field_tex, ivec2(int(tile) * ts.x + t.x, t.y), 0).b;
}

float lx_ign(vec2 p) {
	return fract(52.9829189 * fract(0.06711056 * p.x + 0.00583715 * p.y));
}

vec3 lx_split(vec3 src0, vec2 uv, vec2 frag, vec2 suv) {
	vec3 src = src0;
	if (darkness_strength <= 0.001 && wave_active < 0.5 && danger_pulse <= 0.001 && transition_fade <= 0.001 && phase_flash <= 0.001 && focus_flash <= 0.001) {
		return src;
	}
	vec2 world_px = cam_origin + uv * view_size;
	vec2 act_px = act_floor(world_px);
	if (act_px != world_px && lx_field(4.0, act_px).g > 0.5) { // only when the ground under the actor is floor
		world_px = act_px;
	}
	float dawn = bell_lights[0].w > 0.0 ? bell_reach(bell_lights[0], world_px) : 0.0;
	float dusk = bell_lights[1].w > 0.0 ? bell_reach(bell_lights[1], world_px) : 0.0;
	float r_c = length((uv - vec2(0.5)) * vec2(1.0, 0.92)); // every vignette's radius

	// What this pixel is (light_field.gdshader tile 4): how much light it takes, floor weight (bilinear), a wall (nearest:
	// the art's own tile edges stay crisp).
	vec4 fe = lx_field(4.0, world_px);
	float recv = fe.r;
	float on_floor = fe.g;
	float is_wall = indoor > 0.5 ? lx_field_near(4.0, world_px) : fe.b; // DARKFIX: outdoors soft (the field fades it in)
	float wall_out = is_wall * (1.0 - indoor) * rf_wallfloor_out;
	vec4 fa = lx_field(0.0, world_px);
	float lit = fa.r;
	float wave_rim = 0.0;
	if (wave_active > 0.5) {
		float wd = distance(world_px, wave_origin);
		lit = max(lit, 1.0 - smoothstep(wave_radius - 16.0, wave_radius + 4.0, wd));
		float rim_d = abs(wd - wave_radius);
		if (rim_d < 12.0) {
			wave_rim = 1.0 - smoothstep(0.0, 12.0, rim_d);
		}
	}
	float lantern_light = fa.g;
	float night_haze_amt = fa.b * 1.2;
	float warm_glow = fa.a * 0.25;
	vec4 fb = (lit > 0.0 || indoor > 0.0) ? lx_field(1.0, world_px) : vec4(0.8, 0.8, 0.8, 0.0); // tint and near_any
	vec3 tint = fb.rgb * 1.25;
	float near_any = fb.a;
	vec4 fd = lx_field(3.0, world_px); // mist, fog, shaft band, the lantern's nearness
	float near_lantern = fd.a;

	float nd = night_depth;
	float lift_rim = 0.0;
	float lift_warm = 0.0;
	float warm_f = 0.0;
	if (lift_spatial || warm_count > 0) {
		vec4 fc = lx_field(2.0, world_px);
		if (lift_spatial) {
			nd = fc.r;
			lift_rim = fc.g * 0.32;
			lift_warm = fc.b;
		}
		warm_f = fc.a;
	}
	float deep = max(dusk, nd);
	float shade = mix(rf_lit_shade, rf_dark_shade, deep);
	if (indoor > 0.5) {
		shade = mix(in_shade_lit, in_shade_dark, deep);
	}
	if (lift_spatial) {
		shade = mix(LIFT_SHADE_OUT, rf_dark_shade, deep);
	}
	float shadow_amt = clamp((1.0 - lit) * shade, 0.0, 1.0);
	src = night_soft(src, suv, night_smooth * smoothstep(0.35, 0.80, shadow_amt));
	src = night_drop(src, world_px, smoothstep(0.35, 0.80, shadow_amt));

	float tint_k = clamp(lit * 1.6, 0.0, 1.0) * (1.0 - 0.48 * dusk);
	float pale = smoothstep(0.45, 0.85, lum(src));
	vec3 lit_src = clamp(src * mix(vec3(1.0), tint, tint_k * (1.0 - 0.6 * pale)) * (1.0 + rf_core * smoothstep(0.55, 1.0, lit) * recv * (1.0 - pale)), vec3(0.0), vec3(1.0));
	vec3 out_col = lit_src;

	if (shadow_amt > 0.002) {
		float luma = lum(src);
		float bright_guard = smoothstep(0.58, 0.84, luma);
		float floor_guard = smoothstep(0.065, 0.115, luma);
		vec3 dusk_cool = vec3(0.09, 0.14, 0.34);
		float keep = mix(1.0, 0.42, deep);
		vec3 ambient_old = max(src * mix(vec3(0.36, 0.44, 0.64), dusk_cool, dusk) + col_night * (0.11 * floor_guard * keep),
			col_deep * (0.32 * floor_guard * keep));
		vec3 cool = mix(mix(night_cool_out, night_cool_in, indoor), dusk_cool, deep);
		float shape = 1.0 - night_shape * 0.5 + night_shape * luma;
		vec3 base_tint = mix(col_deep, (col_dusk + col_plum) * 0.5, indoor);
		vec3 ambient = max(src * cool * shape + col_night * (mix(0.08, 0.06, indoor) * floor_guard * keep),
			base_tint * (0.19 * floor_guard * keep));
		float near_f = mix(near_lantern, max(near_lantern, near_any), indoor);
		ambient *= 1.0 - mix(night_far, in_far * 0.5, indoor) * (1.0 - near_f);
		if (night_mist > 0.0 && indoor < 0.5) {
			float m = fd.r;
			ambient = mix(ambient, ambient + col_deep * 0.35, m * night_mist * floor_guard * (1.0 - deep));
		}
		float chroma = max(src.r, max(src.g, src.b)) - min(src.r, min(src.g, src.b));
		float accent = max(smoothstep(0.46, 0.58, chroma), smoothstep(0.82, 0.94, luma));
		ambient = mix(ambient, max(ambient, ambient_old), accent);
		float guard = bright_guard * mix(0.38, 0.15, deep) * rf_guard;
		if (spooky_on) {
			float a_luma = lum(ambient);
			ambient = mix(ambient, vec3(a_luma) * vec3(0.55, 0.70, 1.25), sp_cold * (1.0 - accent));
			ambient = max(ambient * mix(sp_ambient, sp_accent, accent), col_void * (0.9 * floor_guard));
			guard *= 1.0 - sp_cold * 0.8 * (1.0 - accent);
		}
		float fw = max(max(on_floor, wall_out * nd), indoor * in_wall * is_wall);
		if (fw > 0.01) {
			float fk = (1.0 - dusk) * mix(mix(rf_floor_litk, rf_floor_litk_out, 1.0 - indoor), 1.0, nd);
			float far_k = 1.0 - night_far * 0.45 * (1.0 - near_lantern);
			if (indoor > 0.5) {
				fk = mix(in_floor_lit, in_floor_dark, nd) * (1.0 - in_dusk_floor * dusk);
				far_k = 1.0 - in_far * (1.0 - near_f);
			}
			vec3 fl = src * mix(rf_floor_out, rf_floor_in * in_floor_gain, indoor) * mix(rf_floor_lit, 1.0, nd) * far_k;
			ambient = mix(ambient, max(ambient, fl), rf_floor * fw * fk);
		}
		out_col = mix(lit_src, ambient, shadow_amt * (1.0 - guard));
		float lit_amt = lift_spatial ? clamp(lit, 0.0, 1.0) : clamp(1.0 - shadow_amt, 0.0, 1.0);
		float ys = lum(lit_src);
		if (ys > 0.01 && lit_amt > 0.02) {
			vec3 want = clamp(lit_src * (lum(out_col) / ys), vec3(0.0), vec3(1.0));
			out_col = mix(out_col, want, lit_amt * rf_restore);
		}
	}

	float hz_a = night_haze_amt * shadow_amt * night_haze;
	out_col = out_col + col_gold * hz_a * 0.45 + (out_col * vec3(1.12, 1.03, 0.88) - out_col) * hz_a * 2.0;
	out_col = mix(out_col, src * vec3(1.10, 0.92, 0.68), warm_f * 0.55 * (1.0 - lantern_light * 0.5) * recv);
	if (lift_spatial) {
		float moon = (1.0 - nd) * (1.0 - clamp(lit, 0.0, 1.0)) * (1.0 - 0.25 * clamp(lift_warm, 0.0, 1.0)) * (1.0 - dusk);
		vec3 moon_col = vec3(lum(out_col)) * vec3(0.90, 0.97, 1.16);
		out_col = mix(out_col, moon_col, LIFT_MOON * moon);
	}
	float fire_k = clamp(lift_warm, 0.0, 1.0) * (1.0 - lantern_light * 0.5) * max(recv, 0.3);
	if (fire_k > 0.0) {
		out_col = mix(out_col, out_col * vec3(1.06, 0.92, 0.70), fire_k * 0.50);
		out_col = mix(out_col, vec3(lum(out_col)) * vec3(1.22, 0.96, 0.66), fire_k * 0.30);
	}
	if (lift_rim > 0.0) {
		out_col = mix(out_col, out_col * vec3(1.20, 1.00, 0.76) + col_gold * 0.05, lift_rim * (1.0 - lantern_light));
	}
	if (bell_lights[1].w > 0.0) {
		float dusk_d = distance(world_px, bell_lights[1].xy);
		float dusk_rim = bell_lights[1].w * (1.0 - smoothstep(0.0, 5.0, abs(dusk_d - (bell_lights[1].z - 24.0))))
			* (1.0 - smoothstep(300.0, 410.0, bell_lights[1].z));
		out_col = mix(out_col, vec3(0.47, 0.66, 0.85), dusk_rim * 0.5 * (1.0 - lantern_light));
	}
	if (dawn > 0.0) {
		float gold_falloff = 1.0 - smoothstep(22.0, 154.0, distance(world_px, bell_lights[0].xy));
		out_col = mix(out_col, src * vec3(1.16, 1.04, 0.82), dawn * gold_falloff * max(recv, 0.25));
	}
	if (spooky_on) {
		float fog = fd.g;
		float in_dark = shadow_amt * (1.0 - lit) * (1.0 - near_lantern);
		out_col = mix(out_col, col_deep * 0.42, fog * in_dark * sp_fog * 0.45);
		float sv = smoothstep(0.30, 0.74, r_c) * sp_vig * (1.0 - lantern_light);
		out_col = mix(out_col, col_void, clamp(sv, 0.0, 0.6));
	}
	if (warm_glow > 0.003 && shadow_amt > 0.03) {
		out_col = mix(out_col, out_col * vec3(1.10, 1.05, 0.94) + col_gold * 0.12, warm_glow * min(shadow_amt * 2.4, 1.0));
	}
	if (vignette_strength > 0.001 && darkness_strength > 0.001) {
		float vig = smoothstep(0.42, 0.78, r_c) * vignette_strength * darkness_strength * (1.0 - lit * 0.55);
		out_col = mix(out_col, col_void, clamp(vig, 0.0, 0.35));
	}
	if (wave_rim > 0.01) {
		vec3 rim_col = mix(mix(col_apricot, col_gold, smoothstep(0.18, 0.62, wave_rim)), col_cream, smoothstep(0.68, 0.94, wave_rim));
		out_col = mix(out_col, rim_col, clamp(wave_rim * 0.86, 0.0, 0.86));
	}
	if (danger_pulse > 0.002) {
		out_col = mix(out_col, col_wine, clamp(smoothstep(0.38, 0.76, r_c) * danger_pulse * 0.22, 0.0, 0.22));
	}
	if (dungeon_shafts > 0.01 && shadow_amt > 0.08) {
		float shaft_a = fd.b * dungeon_shafts * shadow_amt * 0.17;
		vec3 shaft_col = mix(col_apricot, col_gold, 0.55);
		out_col = mix(out_col, mix(out_col, shaft_col, 0.48) + shaft_col * 0.05, clamp(shaft_a, 0.0, 0.19));
	}
	if (phase_flash > 0.002) {
		float pvig = smoothstep(0.28, 0.76, r_c) * phase_flash * 0.34;
		out_col = mix(out_col, mix(col_wine, col_coral, phase_flash * 0.65), clamp(pvig, 0.0, 0.32));
	}
	if (focus_flash > 0.002) {
		out_col = mix(out_col, col_gold, clamp(smoothstep(0.34, 0.78, r_c) * focus_flash * 0.24, 0.0, 0.22));
	}
	if (transition_fade > 0.002) {
		out_col = mix(out_col, col_void, clamp(transition_fade, 0.0, 1.0));
	}
	// Triangular dither, about one 8-bit step: smooth dark gradients stay smooth on a big screen.
	float dn = lx_ign(frag) + lx_ign(frag + vec2(17.0, 59.0)) - 1.0;
	return clamp(out_col + vec3(dn * split_dither / 255.0), vec3(0.0), vec3(1.0));
}

void fragment() {
	COLOR = vec4(lx_split(texture(screen_tex, SCREEN_UV).rgb, UV, FRAGCOORD.xy, SCREEN_UV), 1.0);
}
