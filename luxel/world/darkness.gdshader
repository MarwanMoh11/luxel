shader_type canvas_item;
// Smooth atmospheric twilight, biome-aware Last Light grading, vignette, and
// camera-prioritized warm lantern pools for Luxel 1.0 (GL Compatibility safe).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 cam_origin = vec2(0.0, 0.0);
uniform vec2 view_size = vec2(320.0, 180.0);
uniform float darkness_strength : hint_range(0.0, 1.0) = 0.56;
uniform float wave_radius = 0.0;
uniform vec2 wave_origin = vec2(640.0, 180.0);
uniform float wave_active = 0.0;

// Biome twilight shadow tint and subtle darkness-scaled corner vignette
uniform vec3 biome_tint = vec3(0.42, 0.40, 0.64);
uniform float vignette_strength : hint_range(0.0, 0.5) = 0.14;
uniform float danger_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float transition_fade : hint_range(0.0, 1.0) = 0.0;
uniform float dungeon_shafts : hint_range(0.0, 1.0) = 0.0;
uniform float shader_clock = 0.0;
uniform float phase_flash : hint_range(0.0, 1.0) = 0.0;
uniform float focus_flash : hint_range(0.0, 1.0) = 0.0;
uniform int biome_id = 1;
uniform float biome_phase : hint_range(0.0, 1.0) = 0.5;

// Up to 24 camera-prioritized light pools: xy = world pos, z = radius (px), w = intensity (0..2)
uniform vec4 lights[24];
uniform int light_count = 0;
uniform bool demo_lighting = false;
uniform int lantern_count = 0;
// Dawn, Dusk and War in order. XY is the world origin, Z radius, W strength.
uniform vec4 bell_lights[3];
// Bell Isle night (N3, 2026-12-04): indoor = candle-lit house, outdoor = moonlit air. Knobs: night_cool_* (how
// much of the art survives outside the light, per channel), night_far (extra dark away from the lantern), night_haze
// (warm spill round lights), night_mist (slow drifting air over outdoor ground), night_shape (darks sink, light tops hold).
uniform float indoor : hint_range(0.0, 1.0) = 0.0;
uniform vec3 night_cool_out = vec3(0.21, 0.26, 0.44); // darker 2026-12-04 (was 0.30, 0.36, 0.58): the world sits nearer the dark foes
uniform vec3 night_cool_in = vec3(0.21, 0.175, 0.28); // was 0.30, 0.25, 0.38
uniform float night_far : hint_range(0.0, 1.0) = 0.38;
uniform float night_haze : hint_range(0.0, 0.5) = 0.16;
uniform float night_mist : hint_range(0.0, 0.3) = 0.08;
uniform float night_shape : hint_range(0.0, 1.0) = 0.40;
// How deep the night starts (Marwan, 2026-12-04: "originally darker, as dark as when you ring the bell ... the light
// eventually lights it up one by one"): 1 = the Dusk bell's night everywhere, falling as beacons are lit. Lamps and the
// lantern still light their pools (only the Dusk bell itself drains them).
uniform float night_depth : hint_range(0.0, 1.0) = 0.0;

// Up to 8 feathered zone relight rectangles: xy = top-left world pos, zw = size (world px)
uniform vec4 lit_zones[8];
uniform float lit_zone_fade[8];
uniform int lit_zone_count = 0;
// D5 (2026-12-05): light runs out FROM each lit source (LxLightLift). Each: xy, reach, strength; front = how far its
// light has run out so far. Depth per pixel = product of (1 - strength * falloff * front); the third beacon's flood
// sources reach everything at strength 1 (the island lit).
uniform bool lift_spatial = false;
uniform vec4 lift_src[24];
uniform float lift_front[24];
uniform int lift_count = 0;
uniform float lit_level = 0.30;
// D5: a lit beacon's fire warms the stones of its own footing (x, y, reach, strength), so beacon and ground read as one.
uniform vec4 warm_pools[3];
uniform int warm_count = 0;
// D5 spooky night (LxSpookyLook; spooky_on false = the look before 2026-12-05): see D5_DARKTEST.md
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
uniform vec4 sp_foes[4]; // engaged foes: x, y, radius, strength (the dark eases round them)
uniform int sp_foe_count = 0;
uniform float sp_lamp = 1.0;
uniform float sp_shade = 0.0;
// D10 LITFLOOR (LxFightFloor, fight_floor.gd): while a fight's foes are awake its arena floor lifts to a mid value
// (the art x fight_tint), the world outside stays dark. Rects xywh (world), corner round, fade; Dusk's night still wins.
uniform vec4 fight_rects[6];
uniform float fight_round[6];
uniform float fight_fade[6];
uniform int fight_count = 0;
uniform float fight_feather = 28.0;
uniform vec3 fight_tint_out = vec3(0.62, 0.70, 0.92);
uniform vec3 fight_tint_in = vec3(0.76, 0.64, 0.80);
uniform sampler2D fight_mask : hint_default_white, filter_linear; // walkable floor 1, walls ~0.4, void 0 (a texel a tile)
uniform vec2 fight_mask_px = vec2(1.0, 1.0);
// Big screens C (LxLightField, WP_C.md): on the big canvas the light is worked out at each screen pixel's own world
// position (no game-pixel rounding) with a fine dither; false = the code as before.
uniform bool px_smooth = false;
uniform float px_dither = 1.0;
// ... and (outside the Bell Isle night, demo_lighting false) the relit zones and the light pools come from LxLightField's
// light field (light_field.gdshader field_mode 1: tile 0 r lit, a warm_glow * 4), read bilinear: no per-pixel loops.
uniform bool use_field = false;
uniform sampler2D field_tex : hint_default_black, filter_linear, repeat_disable;
uniform vec2 field_origin = vec2(0.0);
uniform vec2 field_tile = vec2(326.0, 186.0);
uniform float field_res = 1.0;

// Locked Last Light palette tint colours
uniform vec3 col_void = vec3(0.05098, 0.04314, 0.11765);   // #0d0b1e
uniform vec3 col_night = vec3(0.12941, 0.10196, 0.23137);  // #211a3b
uniform vec3 col_wine = vec3(0.62745, 0.27451, 0.41569);   // #a0466a
uniform vec3 col_coral = vec3(0.88627, 0.44706, 0.35686);  // #e2725b
uniform vec3 col_apricot = vec3(0.96078, 0.66275, 0.41569); // #f5a96a
uniform vec3 col_sky = vec3(0.47059, 0.66275, 0.85490);    // #78a9da
uniform vec3 col_jade = vec3(0.29804, 0.61961, 0.47059);   // #4c9e78
uniform vec3 col_rose = vec3(0.92549, 0.62353, 0.65882);   // #ec9fa8
uniform vec3 col_gold = vec3(1.0, 0.85098, 0.54902);       // #ffd98c
uniform vec3 col_cream = vec3(1.0, 0.95686, 0.86275);      // #fff4dc
uniform vec3 col_deep = vec3(0.14902, 0.21961, 0.45098);   // #263873
uniform vec3 col_dusk = vec3(0.23922, 0.17255, 0.36078);   // #3d2c5c
uniform vec3 col_plum = vec3(0.41569, 0.23922, 0.43529);   // #6a3d6f

float bell_reach(vec4 wave, vec2 world_px) {
	return wave.w * (1.0 - smoothstep(wave.z - 48.0, wave.z, distance(world_px, wave.xy)));
}

// The strongest lit fight floor over a world pixel: a rounded rect per arena, its edge feathered across the border.
float fight_weight(vec2 p) {
	float w = 0.0;
	for (int i = 0; i < 6; i++) {
		if (i >= fight_count) break;
		vec4 r = fight_rects[i];
		vec2 half_sz = r.zw * 0.5;
		float rr = min(fight_round[i], min(half_sz.x, half_sz.y));
		vec2 q = abs(p - (r.xy + half_sz)) - (half_sz - vec2(rr));
		float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - rr;
		w = max(w, (1.0 - smoothstep(-fight_feather * 0.5, fight_feather * 0.5, sd)) * fight_fade[i]);
	}
	return w;
}

void fragment() {
	vec3 src = texture(screen_tex, SCREEN_UV).rgb;
	// Subtle per-island atmospheric color mood (even in relit/lit zones) using Last Light palette accents
	vec3 mood_tint = vec3(1.0);
	if (biome_id == 2) {
		mood_tint = vec3(0.95, 1.01, 1.05); // Tidewater Harbor: crisp briny sea-teal air
	} else if (biome_id == 3) {
		mood_tint = vec3(0.94, 1.04, 0.96); // Thornwood Hollow: living emerald canopy filter
	} else if (biome_id == 4) {
		mood_tint = vec3(1.03, 0.99, 1.02); // Mirefen Gardens: luminous rose-mist conservatory
	} else if (biome_id == 5) {
		mood_tint = vec3(0.95, 0.97, 1.07); // Starfall Observatory: deep royal astral cosmos
	} else if (biome_id == 6) {
		mood_tint = vec3(1.07, 0.96, 0.93); // Ashen Kiln: warm volcanic smelter glow
	} else if (biome_id == 7) {
		mood_tint = vec3(0.96, 1.00, 1.08); // Moon Shoals: pale silver-ice lunar sheen
	} else if (biome_id == 8) {
		mood_tint = mix(vec3(1.03, 0.99, 0.94), vec3(0.96, 0.92, 1.05), clamp(darkness_strength * 1.4, 0.0, 1.0)); // Long Night: eclipse plum -> golden dawn
	}
	vec3 graded_src = clamp(src * mood_tint, vec3(0.0), vec3(1.0));
	if (darkness_strength <= 0.001 && wave_active < 0.5 && danger_pulse <= 0.001 && transition_fade <= 0.001 && phase_flash <= 0.001 && focus_flash <= 0.001) {
		COLOR = vec4(graded_src, 1.0);
	} else {
		src = graded_src;
		vec2 screen_px = px_smooth ? UV * view_size : floor(UV * view_size) + vec2(0.5);
		vec2 world_px = cam_origin + screen_px;
		float dawn = 0.0;
		float dusk = 0.0;
		float war = 0.0;
		if (demo_lighting) {
			dawn = bell_reach(bell_lights[0], world_px);
			dusk = bell_reach(bell_lights[1], world_px);
			war = bell_reach(bell_lights[2], world_px);
		}

		// Softly feathered relit zones (wide 84 px smoothstep avoids hard rectangle edges)
		float lit = 0.0;
		float field_glow = 0.0;
		if (use_field) {
			vec2 ft = (world_px - field_origin) * field_res;
			vec4 fz = texture(field_tex, vec2(ft.x / (5.0 * field_tile.x), ft.y / field_tile.y));
			lit = fz.r;
			field_glow = fz.a * 0.25;
		} else
		for (int i = 0; i < 8; i++) {
			if (i >= lit_zone_count) break;
			float f = lit_zone_fade[i];
			if (f <= 0.001) continue;
			vec4 r = lit_zones[i];
			vec2 dxy = max(max(r.xy - world_px, world_px - (r.xy + r.zw)), vec2(0.0));
			float edge_dist = length(dxy);
			float zone_l = (1.0 - smoothstep(0.0, 84.0, edge_dist)) * f;
			lit = max(lit, zone_l);
		}
		if (demo_lighting) {
			lit *= mix(0.30, 0.03, dusk);
		}

		// Expanding dawn relight wave
		float wave_rim = 0.0;
		if (wave_active > 0.5) {
			float wd = distance(world_px, wave_origin);
			float inside = 1.0 - smoothstep(wave_radius - 16.0, wave_radius + 4.0, wd);
			lit = max(lit, inside);
			float rim_d = abs(wd - wave_radius);
			if (rim_d < 12.0) {
				wave_rim = 1.0 - smoothstep(0.0, 12.0, rim_d);
			}
		}

		// Smooth radial light pools (Wick lantern, thrown lantern, beacons, lamps, bursts)
		float warm_glow = 0.0;
		float lantern_light = 0.0;
		float night_haze_amt = 0.0;
		float near_lantern = lantern_count > 0 ? 0.0 : 0.5;
		for (int i = 0; i < 24; i++) {
			if (use_field || i >= light_count) break;
			vec4 L = lights[i];
			if (L.z <= 1.0 || L.w <= 0.001) continue;
			float dist = distance(world_px, L.xy);
			if (demo_lighting) {
				if (i < lantern_count) {
					if (spooky_on) {
						L.z *= sp_pool * (1.0 + sp_flick * (sin(shader_clock * 11.3 + float(i)) * 0.6 + sin(shader_clock * 3.7) * 0.4));
						vec2 dv = world_px - L.xy;
						float ang = atan(dv.y, dv.x);
						dist *= 1.0 + sp_ragged * (sin(ang * 7.0 + shader_clock * 3.1) * 0.6 + sin(ang * 13.0 - shader_clock * 5.3) * 0.4);
					}
					L.z *= mix(0.86, 0.55, dusk);
					L.w *= mix(1.0, 0.72, dusk);
					float nd = clamp(1.0 - dist / (L.z * 2.3), 0.0, 1.0);
					near_lantern = max(near_lantern, nd * nd * (3.0 - 2.0 * nd));
				} else {
					L.w *= mix(0.85, 0.08, dusk) * (spooky_on ? sp_lamp : 1.0);
				}
				float hz = clamp(1.0 - dist / (L.z * 1.45), 0.0, 1.0);
				night_haze_amt = max(night_haze_amt, hz * hz * hz * min(L.w, 1.2));
			}
			if (dist >= L.z) continue;
			float n = 1.0 - dist / L.z;
			float smooth_n = n * n * (3.0 - 2.0 * n);
			float contrib = (demo_lighting ? pow(smooth_n, 1.25 + ((spooky_on && i < lantern_count) ? sp_soft : 0.0)) : smooth_n) * L.w;
			float pool_light = clamp(contrib * 1.35, 0.0, 1.0);
			lit = max(lit, pool_light);
			if (demo_lighting && i < lantern_count) {
				lantern_light = max(lantern_light, pool_light);
			}
			float halo = smoothstep(0.0, 0.55, n) * (1.0 - smoothstep(0.55, 1.0, n));
			warm_glow = max(warm_glow, halo * min(L.w, 1.2) * 0.14);
		}

		warm_glow = max(warm_glow, field_glow);
		float nd = demo_lighting ? night_depth : 0.0;
		float shade_base = darkness_strength;
		float lift_rim = 0.0;
		if (demo_lighting && lift_spatial) {
			float keep = 1.0;
			for (int i = 0; i < 24; i++) {
				if (i >= lift_count) break;
				vec4 S = lift_src[i];
				float fr = lift_front[i];
				float d = distance(world_px, S.xy);
				float f = 1.0 - smoothstep(fr - 56.0, fr, d);
				float fall = 1.0 - smoothstep(S.z * 0.25, S.z, d);
				keep *= 1.0 - S.w * fall * f;
				if (S.z >= 150.0) {
					// a warm rim on the edge of the light as it runs out (fades as the front nears its reach)
					float rim_fade = S.w >= 0.99 ? (1.0 - smoothstep(900.0, 1500.0, fr)) : (1.0 - smoothstep(S.z * 0.45, S.z, fr));
					float edge = 1.0 - smoothstep(0.0, 7.0, abs(d - (fr - 26.0)));
					float trail = (d < fr - 26.0) ? (1.0 - smoothstep(0.0, 80.0, fr - 26.0 - d)) * 0.45 : 0.0; // warm wash behind the edge
					lift_rim = max(lift_rim, max(edge, trail) * rim_fade * S.w * fall);
				}
			}
			nd = keep;
			shade_base = mix(lit_level, darkness_strength, nd);
		}
		float deep = max(dusk, nd);
		float shade = mix(shade_base, 0.99, deep);
		float sp_ease = 0.0;
		if (spooky_on) {
			for (int i = 0; i < 4; i++) {
				if (i >= sp_foe_count) break;
				vec4 F = sp_foes[i];
				sp_ease = max(sp_ease, (1.0 - smoothstep(F.z * 0.45, F.z, distance(world_px, F.xy))) * F.w);
			}
			shade = max(shade, sp_shade * mix(0.85, 1.0, nd) * (1.0 - 0.35 * sp_ease)); // lit places keep only a little of their lift
		}
		float shadow_amt = clamp((1.0 - lit) * shade, 0.0, 1.0);
		vec3 out_col = src;

		if (shadow_amt > 0.002) {
			float luma = dot(src, vec3(0.299, 0.587, 0.114));
			float bright_guard = smoothstep(0.58, 0.84, luma);
			float floor_guard = smoothstep(0.065, 0.115, luma);
			if (demo_lighting) {
				// Keep tonal separation in the floor even where the bell drains the lamps.
				// Dusk is a real night: everything outside the lantern's pool drops to a deep blue-black (Marwan, 2026-12-01).
				vec3 dusk_cool = vec3(0.09, 0.14, 0.34);
				float keep = mix(1.0, 0.42, deep);
				vec3 ambient_old = max(src * mix(vec3(0.36, 0.44, 0.64), dusk_cool, dusk) + col_night * (0.11 * floor_guard * keep),
					col_deep * (0.32 * floor_guard * keep));
				// N3: a deeper, calmer night. Moonlit blue outdoors, plum candle-dark indoors; darks sink while light
				// tops hold (depth), and the night deepens away from the lantern.
				vec3 cool = mix(mix(night_cool_out, night_cool_in, indoor), dusk_cool, deep);
				float shape = 1.0 - night_shape * 0.5 + night_shape * luma;
				vec3 base_tint = mix(col_deep, (col_dusk + col_plum) * 0.5, indoor);
				vec3 ambient = max(src * cool * shape + col_night * (mix(0.08, 0.06, indoor) * floor_guard * keep),
					base_tint * (0.19 * floor_guard * keep)); // floor of the dark, was 0.26
				ambient *= 1.0 - night_far * (1.0 - near_lantern);
				if (night_mist > 0.0 && indoor < 0.5) {
					// Slow world-anchored air: banks of mist drift over the ground, lightening it a little toward moon-blue.
					float m = 0.5 + 0.5 * sin(world_px.x * 0.011 + shader_clock * 0.07 + sin(world_px.y * 0.017 - shader_clock * 0.05) * 1.7);
					m *= 0.5 + 0.5 * sin(world_px.y * 0.009 - shader_clock * 0.04 + world_px.x * 0.004);
					ambient = mix(ambient, ambient + col_deep * 0.35, m * night_mist * floor_guard * (1.0 - deep));
				}
				// Accents (tells, eyes, cool rims, pickups: saturated or near-white pixels) never sink below the old night.
				float chroma = max(src.r, max(src.g, src.b)) - min(src.r, min(src.g, src.b));
				float accent = max(smoothstep(0.40, 0.52, chroma), smoothstep(0.80, 0.92, luma));
				ambient = mix(ambient, max(ambient, ambient_old), accent);
				float guard = bright_guard * mix(0.38, 0.15, deep);
				if (spooky_on) {
					// D5: colder, blacker shadow; accents (tells, foe rims) keep sp_accent of their floor and no cold grade.
					float a_luma = dot(ambient, vec3(0.299, 0.587, 0.114));
					ambient = mix(ambient, vec3(a_luma) * vec3(0.55, 0.70, 1.25), sp_cold * (1.0 - accent) * (1.0 - 0.6 * sp_ease));
					float amb_k = mix(sp_ambient, max(sp_ambient, 0.75), sp_ease);
					ambient = max(ambient * mix(amb_k, sp_accent, accent), col_void * (0.9 * floor_guard));
					guard *= 1.0 - sp_cold * 0.8 * (1.0 - accent);
				}
				out_col = mix(src, ambient, shadow_amt * (1.0 - guard));
			} else {
				// Preserve emissive tells and keep dungeon bricks above the shadow floor.
				float eff = shadow_amt * (1.0 - bright_guard * 0.88);
				vec3 night_graded = max(src * biome_tint + col_night * (0.14 * floor_guard), col_night * (0.85 * floor_guard));
				vec3 deep_tint = biome_tint * vec3(0.88, 0.88, 0.94);
				vec3 deep_graded = max(mix(src * deep_tint, col_night, 0.16 * floor_guard), col_night * (0.78 * floor_guard));
				vec3 dark_col = mix(night_graded, deep_graded, smoothstep(0.48, 1.0, eff));
				out_col = mix(src, dark_col, eff);
			}
		}

		// D10 LITFLOOR: an awake fight's arena floor at a mid value (never darker than it was), under the Dusk bell's night.
		float ff = 0.0;
		if (demo_lighting && fight_count > 0) {
			ff = fight_weight(world_px) * (1.0 - dusk) * texture(fight_mask, world_px / fight_mask_px).r;
			if (ff > 0.001) {
				vec3 lit_floor = src * mix(fight_tint_out, fight_tint_in, indoor);
				out_col = mix(out_col, max(out_col, lit_floor), ff);
			}
		}

		if (demo_lighting) {
			// Candlelight reveals the nearby art, with gold falloff over the floor.
			float wax = lantern_light * (1.0 - 0.48 * dusk);
			// Pool a little dimmer (Marwan, 2026-12-04: the lit ground sat a couple of shades above the dark foes): was (1.16, 1.05, 0.82), 0.78.
			// D10 LITFLOOR: on a lit fight floor the pool stays the brightest, warmest thing (agy: "the lantern barely registers").
			out_col = mix(out_col, src * vec3(0.98, 0.89, 0.72) * (1.0 + 0.18 * ff) + col_gold * (0.10 + 0.08 * ff), wax * (0.70 + 0.12 * ff));
			// Warm spill and haze round every light, only where it is dark.
			float hz_a = night_haze_amt * shadow_amt * night_haze;
			out_col = out_col + col_gold * hz_a * 0.45 + (out_col * vec3(1.12, 1.03, 0.88) - out_col) * hz_a * 2.0;
			float warm_f = 0.0;
			for (int wi = 0; wi < 3; wi++) {
				if (wi >= warm_count) break;
				vec4 Wp = warm_pools[wi];
				float wd = length((world_px - Wp.xy) * vec2(1.0, 1.55)) / Wp.z;
				warm_f = max(warm_f, (1.0 - smoothstep(0.30, 1.0, wd)) * Wp.w);
			}
			out_col = mix(out_col, src * vec3(1.06, 0.90, 0.66) + col_gold * 0.07, warm_f * 0.55 * (1.0 - lantern_light * 0.5));
			// D5: the rim of light running out from a beacon (or the island flood) over the dark ground.
			out_col = mix(out_col, src * vec3(1.22, 1.02, 0.74) + col_gold * 0.24, lift_rim * 0.75 * (1.0 - lantern_light));
			// The Dusk bell's dark runs out as a front: a thin cold rim on the edge of the falling night.
			float dusk_d = distance(world_px, bell_lights[1].xy);
			float dusk_rim = bell_lights[1].w * (1.0 - smoothstep(0.0, 5.0, abs(dusk_d - (bell_lights[1].z - 24.0))))
				* (1.0 - smoothstep(300.0, 410.0, bell_lights[1].z));
			out_col = mix(out_col, vec3(0.47, 0.66, 0.85), dusk_rim * 0.5 * (1.0 - lantern_light));
			float gold_falloff = 1.0 - smoothstep(22.0, 154.0, distance(world_px, bell_lights[0].xy));
			vec3 gold_light = src * vec3(1.12, 1.02, 0.81) + col_gold * 0.10;
			out_col = mix(out_col, gold_light, dawn * gold_falloff);

			// Windblown soot and sparse embers under a desaturated, iron-red sky.
			if (war > 0.001) {
				float luma = dot(out_col, vec3(0.299, 0.587, 0.114));
				vec3 ash = mix(vec3(luma), out_col, 0.22) * vec3(1.24, 0.82, 0.75);
				vec2 drift = world_px + vec2(-shader_clock * 28.0, shader_clock * 9.0);
				float smoke = smoothstep(0.12, 0.85,
					sin(drift.y * 0.046 + sin(drift.x * 0.025) * 1.2) * sin(drift.x * 0.011 + drift.y * 0.034));
				ash = mix(ash, col_wine * 0.44 + col_void * 0.56, 0.18 + smoke * 0.47);
				vec2 cell = floor(drift / vec2(31.0, 23.0));
				vec2 ember = fract(sin(vec2(dot(cell, vec2(31.3, 29.7)),
					dot(cell, vec2(18.9, 63.5)))) * 4375.13);
				vec2 pixel = floor(mod(drift, vec2(31.0, 23.0)));
				float spark = step(abs(pixel.x - floor(ember.x * 29.0)), 0.0)
					* step(abs(pixel.y - floor(ember.y * 21.0)), 0.0);
				ash = mix(ash, col_apricot, spark * 0.61);
				out_col = mix(out_col, ash, war * (1.0 - lantern_light * 0.64));
			}
			if (spooky_on) {
				// D5: fog drifting through the lantern's edge, cold fog in the dark, a vignette (far eyes dropped: they read as foes).
				vec2 fp = world_px + vec2(shader_clock * 9.0, -shader_clock * 3.5);
				float f1 = 0.5 + 0.5 * sin(fp.x * 0.031 + sin(fp.y * 0.043 + shader_clock * 0.4) * 2.1);
				float f2 = 0.5 + 0.5 * sin(fp.y * 0.027 - shader_clock * 0.3 + sin(fp.x * 0.019) * 1.6);
				float fog = smoothstep(0.35, 0.95, f1 * f2 * 1.6);
				float edge = near_lantern * (1.0 - lantern_light * 0.85);
				float in_dark = shadow_amt * (1.0 - lantern_light);
				fog *= (1.0 - 0.5 * sp_ease) * (1.0 - 0.5 * ff);
				out_col = mix(out_col, mix(col_dusk, col_apricot, 0.25) * 0.55, fog * edge * sp_fog * 0.85);
				out_col = mix(out_col, col_deep * 0.42, fog * in_dark * (1.0 - edge) * sp_fog * 0.45);
				vec2 uv_s = (UV - vec2(0.5)) * vec2(1.0, 0.92);
				float sv = smoothstep(0.30, 0.74, length(uv_s)) * sp_vig * (1.0 - lantern_light) * (1.0 - 0.45 * ff);
				out_col = mix(out_col, col_void, clamp(sv, 0.0, 0.6));
			}
		}

		// Warm candlelight transition bloom at pool rims in shadowed areas
		if (warm_glow > 0.003 && shadow_amt > 0.03) {
			out_col = mix(
				out_col,
				out_col * vec3(1.10, 1.05, 0.94) + col_gold * 0.12,
				warm_glow * min(shadow_amt * 2.4, 1.0)
			);
		}

		// Subtle corner vignette proportional to darkness_strength (vanishes cleanly at dawn)
		if (vignette_strength > 0.001 && darkness_strength > 0.001) {
			vec2 uv_c = (UV - vec2(0.5)) * vec2(1.0, 0.92);
			float edge_r = length(uv_c);
			float vig = smoothstep(0.42, 0.78, edge_r) * vignette_strength * darkness_strength;
			vig *= (1.0 - lit * 0.55);
			out_col = mix(out_col, col_void, clamp(vig, 0.0, 0.35));
		}

		// Radiant 3-band Last Light biome-accent -> gold -> cream dawn relight wave crest
		if (wave_rim > 0.01) {
			vec3 wave_edge = col_apricot;
			if (biome_id == 2 || biome_id == 5 || biome_id == 7) {
				wave_edge = col_sky;
			} else if (biome_id == 3) {
				wave_edge = col_jade;
			} else if (biome_id == 4 || biome_id == 8) {
				wave_edge = col_rose;
			} else if (biome_id == 6) {
				wave_edge = col_coral;
			}
			vec3 warm_band = mix(wave_edge, col_gold, smoothstep(0.18, 0.62, wave_rim));
			vec3 rim_col = mix(warm_band, col_cream, smoothstep(0.68, 0.94, wave_rim));
			float rim_a = clamp(wave_rim * 0.86, 0.0, 0.86);
			out_col = mix(out_col, rim_col, rim_a);
		}

		// Subtle Last Light wine edge heartbeat when Wick is on their last heart
		if (danger_pulse > 0.002) {
			vec2 duv = (UV - vec2(0.5)) * vec2(1.0, 0.92);
			float dvig = smoothstep(0.38, 0.76, length(duv)) * danger_pulse * 0.22;
			out_col = mix(out_col, col_wine, clamp(dvig, 0.0, 0.22));
		}

		// Biome-matched world-anchored diagonal skylight/hearth shafts (gentle 0.85 parallax)
		if (dungeon_shafts > 0.01 && shadow_amt > 0.08) {
			vec2 shaft_px = world_px * 0.85;
			float diag = (shaft_px.x * 0.58 + shaft_px.y * 0.82) / 56.0;
			float band = pow(max(0.0, sin(diag + shader_clock * 0.18)), 6.0);
			float vfade = 0.55 + 0.45 * sin(shaft_px.y * 0.022);
			float shaft_a = band * vfade * dungeon_shafts * shadow_amt * 0.17;
			vec3 shaft_col = col_sky;
			if (biome_id == 1) {
				shaft_col = mix(col_apricot, col_gold, 0.55);
			} else if (biome_id == 3) {
				shaft_col = mix(col_jade, col_gold, 0.35);
			} else if (biome_id == 4) {
				shaft_col = mix(col_rose, col_sky, 0.45);
			} else if (biome_id == 5) {
				shaft_col = mix(col_sky, col_gold, 0.50);
			} else if (biome_id == 6) {
				shaft_col = mix(col_coral, col_apricot, 0.55);
			} else if (biome_id == 7) {
				shaft_col = mix(col_sky, col_cream, 0.55);
			} else if (biome_id == 8) {
				shaft_col = mix(col_wine, col_gold, 0.35);
			}
			out_col = mix(out_col, mix(out_col, shaft_col, 0.48) + shaft_col * 0.05, clamp(shaft_a, 0.0, 0.19));
		}

		// World-anchored per-island atmospheric shader signature (no screen-sliding glass patterns)
		if (biome_id == 1 && !demo_lighting && shadow_amt > 0.06) {
			float chime_w = pow(max(0.0, sin((world_px.x * 0.028 + world_px.y * 0.036) - shader_clock * 0.38)), 6.0);
			out_col = mix(out_col, col_apricot * 0.55 + col_gold * 0.45, chime_w * shadow_amt * 0.06);
		} else if (biome_id == 2 && shadow_amt > 0.06) {
			float mist = pow(max(0.0, sin((world_px.y * 0.065) + sin(world_px.x * 0.026 + shader_clock * 0.55))), 4.0);
			out_col = mix(out_col, col_sky, mist * shadow_amt * (0.08 + 0.05 * biome_phase));
		} else if (biome_id == 3 && shadow_amt > 0.06) {
			float canopy = pow(max(0.0, sin((world_px.x * 0.042 - world_px.y * 0.028) + shader_clock * 0.22)), 5.0);
			out_col = mix(out_col, mix(col_jade, col_gold, 0.38), canopy * shadow_amt * 0.09);
		} else if (biome_id == 4 && shadow_amt > 0.06) {
			float caust = pow(max(0.0, sin(world_px.x * 0.075 + shader_clock * 0.85) * cos(world_px.y * 0.075 - shader_clock * 0.65)), 3.0);
			out_col = mix(out_col, mix(col_rose, col_sky, 0.55), caust * shadow_amt * 0.09);
		} else if (biome_id == 5 && shadow_amt > 0.06) {
			vec2 wp_cell = floor(world_px);
			float h = fract(sin(dot(wp_cell, vec2(127.1, 311.7))) * 43758.5453);
			float dust = step(0.996, h) * (0.45 + 0.55 * sin(shader_clock * 1.5 + h * 62.8));
			float neb = 0.5 + 0.5 * sin(world_px.x * 0.016 + sin(world_px.y * 0.019));
			vec2 auv = (UV - vec2(0.5)) * vec2(1.0, 0.92);
			float avig = smoothstep(0.30, 0.78, length(auv)) * 0.09;
			vec3 astral_col = mix(col_sky, col_gold, 0.22 + 0.25 * neb);
			out_col = mix(out_col, astral_col, clamp((avig * (0.65 + 0.35 * neb) + dust * 0.18) * shadow_amt, 0.0, 0.16));
		} else if (biome_id == 6 && shadow_amt > 0.04) {
			float thermal = 0.5 + 0.5 * sin(world_px.y * 0.024 + sin(world_px.x * 0.018) * 1.4 + shader_clock * 0.9);
			float heat = thermal * (0.60 + 0.40 * sin(shader_clock * 1.6 + biome_phase * 6.283));
			out_col = mix(out_col, col_coral, clamp(heat * shadow_amt * 0.15, 0.0, 0.15));
		} else if (biome_id == 7 && shadow_amt > 0.04) {
			float sheen = 0.65 + 0.35 * sin(world_px.x * 0.022 - world_px.y * 0.018 + shader_clock * 0.35);
			out_col = mix(out_col, col_sky * 0.8 + col_cream * 0.2, biome_phase * sheen * shadow_amt * 0.10);
		} else if (biome_id == 8 && shadow_amt > 0.04) {
			float ec_r = length((UV - vec2(0.5)) * vec2(1.0, 0.92));
			float ec_w = 0.70 + 0.30 * sin(world_px.x * 0.020 + world_px.y * 0.020 - shader_clock * 0.4);
			float ec_ring = smoothstep(0.34, 0.74, ec_r) * biome_phase * ec_w * 0.20;
			out_col = mix(out_col, col_wine * 0.65 + col_void * 0.35, clamp(ec_ring, 0.0, 0.18));
		}

		// Dramatic crimson-gold rim pulse on Boss Phase 2/3/4 escalations
		if (phase_flash > 0.002) {
			vec2 puv = (UV - vec2(0.5)) * vec2(1.0, 0.92);
			float pvig = smoothstep(0.28, 0.76, length(puv)) * phase_flash * 0.34;
			out_col = mix(out_col, mix(col_wine, col_coral, phase_flash * 0.65), clamp(pvig, 0.0, 0.32));
		}

		// Crisp biome-harmonized golden rim focus shimmer on Perfect Dodge & Sunflare
		if (focus_flash > 0.002) {
			vec2 fuv = (UV - vec2(0.5)) * vec2(1.0, 0.92);
			float fvig = smoothstep(0.34, 0.78, length(fuv)) * focus_flash * 0.24;
			vec3 f_accent = col_gold;
			if (biome_id == 2 || biome_id == 5 || biome_id == 7) {
				f_accent = col_sky;
			} else if (biome_id == 3) {
				f_accent = col_jade;
			} else if (biome_id == 4 || biome_id == 8) {
				f_accent = col_rose;
			} else if (biome_id == 6) {
				f_accent = col_coral;
			}
			out_col = mix(out_col, mix(col_gold, f_accent, 0.38), clamp(fvig, 0.0, 0.22));
		}

		// Velvety room/region arrival fade from Last Light void
		if (transition_fade > 0.002) {
			out_col = mix(out_col, col_void, clamp(transition_fade, 0.0, 1.0));
		}

		if (px_smooth) {
			vec2 fq = FRAGCOORD.xy;
			float dn = fract(52.9829189 * fract(0.06711056 * fq.x + 0.00583715 * fq.y))
				+ fract(52.9829189 * fract(0.06711056 * (fq.x + 17.0) + 0.00583715 * (fq.y + 59.0))) - 1.0;
			out_col = clamp(out_col + vec3(dn * px_dither / 255.0), vec3(0.0), vec3(1.0));
		}
		COLOR = vec4(out_col, 1.0);
	}
}
