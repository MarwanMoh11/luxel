shader_type canvas_item;
render_mode blend_disabled, unshaded;
// BIG SCREENS C (docs/fullgame/bigscreen/WP_C.md): the light field. darkness_refine.gdshader's per-light work (the 24-light
// loop with its march to each light over the wall mask, the beacons' spatial lift) moved out of the per-screen-pixel pass
// and done here once per world pixel (field_res texels a world px), world-aligned, into a SubViewport that
// darkness_refine.gdshader's split composite samples with bilinear filtering. LxLightField (light_field.gd) copies the
// uniforms below from the darkness layer's material every rendered frame, so the two can't drift; the maths here is the
// same code as darkness_refine.gdshader's fragment (cls_at, transmit, the light loop, the lift loop), unchanged.
// Smooth world-space terms the composite would otherwise work out per screen pixel (mist, fog, shafts, the lantern's
// nearness, the beacons' warm footings) are done here too: the field costs next to nothing, the composite is per pixel.
// Four tiles side by side, field_tile texels each (RGBA8, alpha used: the SubViewport is transparent and this pass
// writes without blending):
//   tile 0: r lit (pools only, max), g lantern_light, b night_haze_amt / 1.2, a warm_glow * 4
//   tile 1: rgb the lights' tint / 1.25 (1.0 where no light falls), a near_any
//   tile 2: r night depth (the beacons' spatial lift, or night_depth), g lift_rim / 0.32, b lift_warm, a warm_f
//   tile 3: r mist (m), g fog, b dungeon shaft band, a near_lantern
//   tile 4: r recv (how much a pixel takes: floor 1, wall top, a face by its height), g on_floor, b is_wall (a wall,
//           not the void; read nearest), a 0. With no tile mask (occ_on 0): 1, 0, 0.

uniform vec2 field_origin = vec2(0.0); // world px of the field's top-left texel corner
uniform vec2 field_tile = vec2(326.0, 186.0); // one tile, texels
uniform float field_res = 1.0; // texels per world px
// 0: Bell Isle's night (darkness_refine.gdshader's work, the tiles below); 1: darkness.gdshader outside the Bell Isle night
// (demo_lighting false): tile 0 r = max(relit zones, pools), a = warm_glow * 4; other tiles 0.
uniform int field_mode = 0;
uniform vec4 lit_zones[8];
uniform float lit_zone_fade[8];
uniform int lit_zone_count = 0;

uniform vec4 lights[24];
uniform int light_count = 0;
uniform int lantern_count = 0;
uniform vec4 bell_lights[3];
uniform float indoor : hint_range(0.0, 1.0) = 0.0;
uniform float shader_clock = 0.0;
uniform bool lift_spatial = false;
uniform vec4 lift_src[24];
uniform float lift_front[24];
uniform int lift_count = 0;
uniform float night_depth : hint_range(0.0, 1.0) = 0.0;
uniform bool spooky_on = false;
uniform float sp_pool = 1.0;
uniform float sp_soft = 0.0;
uniform float sp_ragged = 0.0;
uniform float sp_flick = 0.0;
uniform float sp_lamp = 1.0;
uniform vec3 light_tint[24];
uniform vec4 light_ex[24];
uniform sampler2D occ_soft : hint_default_black, filter_linear;
uniform sampler2D occ_cls : hint_default_black, filter_nearest;
uniform vec2 occ_px = vec2(1.0, 1.0);
uniform float occ_tile = 16.0;
uniform float occ_on = 0.0;
uniform float rf_top = 0.14;
uniform float rf_top_out = 0.60;
uniform float rf_block_out = 0.60;
uniform float rf_face_fall = 0.55;
uniform vec4 warm_pools[3];
uniform int warm_count = 0;
// DARKFIX round 2: the drop per world px from the painted cliff edge (LxDropMask; walls keep the tile mask), and a
// blurred copy of the ground that a drop's dithers are laid over in the deep night. drop_on 0 = the tile drop.
uniform sampler2D drop_tex : hint_default_black, filter_linear;
uniform sampler2D mason_tex : hint_default_black, filter_linear;
uniform vec2 drop_px = vec2(1.0, 1.0);
uniform float drop_on = 0.0;
const float LIFT_SOFT = 150.0;
const float LIFT_WARM_R = 210.0;

float bell_reach(vec4 wave, vec2 world_px) {
	return wave.w * (1.0 - smoothstep(wave.z - 48.0, wave.z, distance(world_px, wave.xy)));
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

vec3 cls_at(vec2 wp) {
	vec2 uv = wp / occ_px;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x >= 1.0 || uv.y >= 1.0) {
		return vec3(0.0, 1.0, 0.0);
	}
	return texture(occ_cls, uv).rgb;
}

float transmit(vec2 a, vec2 b, float blk) {
	vec2 d = b - a;
	float len = length(d);
	if (len < 8.0) {
		return 1.0;
	}
	int n = int(clamp(len / 7.0, 2.0, 18.0));
	float t_acc = 1.0;
	for (int k = 1; k < 18; k++) {
		if (k >= n) break;
		float t = float(k) / float(n);
		if ((1.0 - t) * len < 9.0) break;
		vec2 uv = (a + d * t) / occ_px;
		float w = (uv.x < 0.0 || uv.y < 0.0 || uv.x >= 1.0 || uv.y >= 1.0) ? 0.0 : texture(occ_soft, uv).r;
		t_acc *= 1.0 - blk * smoothstep(0.30, 0.80, w);
		if (t_acc < 0.02) return 0.0;
	}
	return t_acc;
}

void fragment() {
	vec2 tex = floor(UV * vec2(field_tile.x * 5.0, field_tile.y));
	float tile = floor(tex.x / field_tile.x);
	vec2 local = vec2(tex.x - tile * field_tile.x, tex.y);
	vec2 world_px = field_origin + (local + vec2(0.5)) / field_res;
	if (field_mode == 1) {
		// darkness.gdshader's zones and pools, demo_lighting false (its own code, unchanged).
		float lit = 0.0;
		float warm_glow = 0.0;
		if (tile < 0.5) {
			for (int i = 0; i < 8; i++) {
				if (i >= lit_zone_count) break;
				float f = lit_zone_fade[i];
				if (f <= 0.001) continue;
				vec4 r = lit_zones[i];
				vec2 dxy = max(max(r.xy - world_px, world_px - (r.xy + r.zw)), vec2(0.0));
				lit = max(lit, (1.0 - smoothstep(0.0, 84.0, length(dxy))) * f);
			}
			for (int i = 0; i < 24; i++) {
				if (i >= light_count) break;
				vec4 L = lights[i];
				if (L.z <= 1.0 || L.w <= 0.001) continue;
				float dist = distance(world_px, L.xy);
				if (dist >= L.z) continue;
				float n = 1.0 - dist / L.z;
				float smooth_n = n * n * (3.0 - 2.0 * n);
				lit = max(lit, clamp(smooth_n * L.w * 1.35, 0.0, 1.0));
				float halo = smoothstep(0.0, 0.55, n) * (1.0 - smoothstep(0.55, 1.0, n));
				warm_glow = max(warm_glow, halo * min(L.w, 1.2) * 0.14);
			}
		}
		COLOR = vec4(clamp(lit, 0.0, 1.0), 0.0, 0.0, clamp(warm_glow * 4.0, 0.0, 1.0));
	} else if (tile > 3.5) {
		float recv = 1.0;
		float on_floor = 0.0;
		float is_wall = 0.0;
		if (occ_on > 0.5) {
			vec3 c = cls_at(world_px);
			vec2 fuv = world_px / occ_px;
			float g_soft = (fuv.x < 0.0 || fuv.y < 0.0 || fuv.x >= 1.0 || fuv.y >= 1.0) ? 1.0 : texture(occ_soft, fuv).g;
			if (drop_on > 0.5) { // DARKFIX r2: the drop and the masonry where the art paints them (LxDropMask, outdoors)
				vec2 dm = drop_at2(world_px);
				c = dm.r > 0.5 ? vec3(0.0, 0.0, 1.0) : (dm.g > 0.5 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0));
				g_soft = clamp(1.0 - dm.r - dm.g, 0.0, 1.0);
			}
			on_floor = smoothstep(0.35, 0.90, g_soft);
			if (c.r > 0.5 || c.b > 0.5) {
				is_wall = c.b > 0.5 ? 0.0 : 1.0;
				recv = c.b > 0.5 ? 0.0 : mix(rf_top, rf_top_out, 1.0 - indoor);
				for (int j = 1; j <= 4; j++) {
					vec2 q = world_px + vec2(0.0, float(j) * 12.0);
					if (cls_at(q).g > 0.5) {
						float foot_y = floor(q.y / occ_tile) * occ_tile + 1.0;
						recv = (1.0 - rf_face_fall * smoothstep(2.0, 46.0, foot_y - world_px.y)) * (c.b > 0.5 ? 0.85 : 1.0);
						break;
					}
				}
				recv = mix(recv, 1.0, smoothstep(0.15, 0.60, g_soft));
			}
			if (indoor < 0.5) {
				// DARKFIX: outdoors the walls are woods, hedges and ledges painted like the ground: their share of the
				// readable floor fades in over the tile's edge (bilinear), not in tile-shaped steps.
				float r_soft = drop_on > 0.5 ? drop_at2(world_px).g : ((fuv.x < 0.0 || fuv.y < 0.0 || fuv.x >= 1.0 || fuv.y >= 1.0) ? 0.0 : texture(occ_soft, fuv).r);
				is_wall = smoothstep(0.35, 0.90, r_soft);
			}
		}
		COLOR = vec4(clamp(recv, 0.0, 1.0), on_floor, is_wall, 0.0);
	} else if (tile > 2.5) {
		float dusk3 = bell_reach(bell_lights[1], world_px);
		float m = 0.5 + 0.5 * sin(world_px.x * 0.011 + shader_clock * 0.07 + sin(world_px.y * 0.017 - shader_clock * 0.05) * 1.7);
		m *= 0.5 + 0.5 * sin(world_px.y * 0.009 - shader_clock * 0.04 + world_px.x * 0.004);
		vec2 fp = world_px + vec2(shader_clock * 9.0, -shader_clock * 3.5);
		float f1 = 0.5 + 0.5 * sin(fp.x * 0.031 + sin(fp.y * 0.043 + shader_clock * 0.4) * 2.1);
		float f2 = 0.5 + 0.5 * sin(fp.y * 0.027 - shader_clock * 0.3 + sin(fp.x * 0.019) * 1.6);
		float fog = smoothstep(0.35, 0.95, f1 * f2 * 1.6);
		vec2 shaft_px = world_px * 0.85;
		float band = pow(max(0.0, sin((shaft_px.x * 0.58 + shaft_px.y * 0.82) / 56.0 + shader_clock * 0.18)), 6.0);
		float shaft = band * (0.55 + 0.45 * sin(shaft_px.y * 0.022));
		float near_lantern = lantern_count > 0 ? 0.0 : 0.5;
		for (int i = 0; i < 24; i++) {
			if (i >= lantern_count || i >= light_count) break;
			vec4 L = lights[i];
			if (L.z <= 1.0 || L.w <= 0.001) continue;
			if (spooky_on) {
				L.z *= sp_pool * (1.0 + sp_flick * (sin(shader_clock * 11.3 + float(i)) * 0.6 + sin(shader_clock * 3.7) * 0.4));
			}
			L.z *= mix(0.86, 0.55, dusk3);
			float ndl = clamp(1.0 - distance(world_px, L.xy) / (L.z * 2.3), 0.0, 1.0);
			near_lantern = max(near_lantern, ndl * ndl * (3.0 - 2.0 * ndl));
		}
		COLOR = vec4(clamp(m, 0.0, 1.0), clamp(fog, 0.0, 1.0), clamp(shaft, 0.0, 1.0), clamp(near_lantern, 0.0, 1.0));
	} else if (tile > 1.5) {
		// The beacons' spatial lift (darkness_refine.gdshader "One darkness per place"), else the place's one depth.
		float nd = night_depth;
		float lift_rim = 0.0;
		float lift_warm = 0.0;
		if (lift_spatial) {
			float keep = 1.0;
			for (int i = 0; i < 24; i++) {
				if (i >= lift_count) break;
				vec4 S = lift_src[i];
				float fr = lift_front[i];
				float d = distance(world_px, S.xy);
				float f = 1.0 - smoothstep(fr - LIFT_SOFT, fr, d);
				float fall = 1.0 - smoothstep(S.z * 0.25, S.z, d);
				keep *= 1.0 - S.w * fall * f;
				float wr = min(S.z, LIFT_WARM_R);
				lift_warm = max(lift_warm, S.w * f * pow(1.0 - smoothstep(0.0, wr, d), 1.6));
				if (S.z >= 150.0) {
					float rim_fade = S.w >= 0.99 ? (1.0 - smoothstep(700.0, 1300.0, fr)) : (1.0 - smoothstep(S.z * 0.45, S.z, fr));
					float band = 1.0 - smoothstep(0.0, LIFT_SOFT * 0.55, abs(d - (fr - LIFT_SOFT * 0.5)));
					lift_rim = max(lift_rim, band * band * rim_fade * S.w * fall * 0.30);
				}
			}
			nd = keep;
		}
		float warm_f = 0.0;
		for (int wi = 0; wi < 3; wi++) {
			if (wi >= warm_count) break;
			vec4 Wp = warm_pools[wi];
			float wd = length((world_px - Wp.xy) * vec2(1.0, 1.55)) / Wp.z;
			warm_f = max(warm_f, (1.0 - smoothstep(0.30, 1.0, wd)) * Wp.w);
		}
		COLOR = vec4(clamp(nd, 0.0, 1.0), clamp(lift_rim / 0.32, 0.0, 1.0), clamp(lift_warm, 0.0, 1.0), clamp(warm_f, 0.0, 1.0));
	} else {
		float dusk = bell_reach(bell_lights[1], world_px);
		float recv = 1.0;
		vec2 recv_p = world_px;
		float face = 0.0;
		bool march = occ_on > 0.5;
		if (occ_on > 0.5) {
			vec3 c = cls_at(world_px);
			vec2 fuv = world_px / occ_px;
			float g_soft = (fuv.x < 0.0 || fuv.y < 0.0 || fuv.x >= 1.0 || fuv.y >= 1.0) ? 1.0 : texture(occ_soft, fuv).g;
			if (drop_on > 0.5) { // DARKFIX r2: the drop and the masonry where the art paints them (LxDropMask, outdoors)
				vec2 dm = drop_at2(world_px);
				c = dm.r > 0.5 ? vec3(0.0, 0.0, 1.0) : (dm.g > 0.5 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0));
				g_soft = clamp(1.0 - dm.r - dm.g, 0.0, 1.0);
			}
			if (c.r > 0.5 || c.b > 0.5) {
				recv = c.b > 0.5 ? 0.0 : mix(rf_top, rf_top_out, 1.0 - indoor);
				march = false;
				for (int j = 1; j <= 4; j++) {
					vec2 q = world_px + vec2(0.0, float(j) * 12.0);
					if (cls_at(q).g > 0.5) {
						float foot_y = floor(q.y / occ_tile) * occ_tile + 1.0;
						recv = (1.0 - rf_face_fall * smoothstep(2.0, 46.0, foot_y - world_px.y)) * (c.b > 0.5 ? 0.85 : 1.0);
						recv_p = vec2(world_px.x, foot_y);
						face = 1.0;
						march = true;
						break;
					}
				}
				recv = mix(recv, 1.0, smoothstep(0.15, 0.60, g_soft));
			}
		}
		float lit = 0.0;
		float warm_glow = 0.0;
		float lantern_light = 0.0;
		float night_haze_amt = 0.0;
		float near_any = 0.0;
		vec3 tint_acc = vec3(0.0);
		float tint_w = 0.0;
		for (int i = 0; i < 24; i++) {
			if (i >= light_count) break;
			vec4 L = lights[i];
			if (L.z <= 1.0 || L.w <= 0.001) continue;
			float dist = distance(recv_p, L.xy);
			if (i < lantern_count) {
				if (spooky_on) {
					L.z *= sp_pool * (1.0 + sp_flick * (sin(shader_clock * 11.3 + float(i)) * 0.6 + sin(shader_clock * 3.7) * 0.4));
					vec2 dv = recv_p - L.xy;
					float ang = atan(dv.y, dv.x);
					dist *= 1.0 + sp_ragged * (sin(ang * 7.0 + shader_clock * 3.1) * 0.6 + sin(ang * 13.0 - shader_clock * 5.3) * 0.4);
				}
				L.z *= mix(0.86, 0.55, dusk);
				L.w *= mix(1.0, 0.72, dusk);
			} else {
				L.w *= mix(0.85, 0.08, dusk) * (spooky_on ? sp_lamp : 1.0);
			}
			if (dist >= L.z * 1.45 || recv <= 0.001) continue;
			vec4 ex = light_ex[i];
			float tr = recv;
			if (face > 0.5) {
				tr *= smoothstep(-4.0, 10.0, ex.y - recv_p.y);
			}
			if (march && ex.z > 0.5 && tr > 0.001) {
				tr *= transmit(recv_p, ex.xy, mix(1.0, rf_block_out, 1.0 - indoor));
			}
			if (tr <= 0.001) continue;
			float hz = clamp(1.0 - dist / (L.z * 1.45), 0.0, 1.0);
			near_any = max(near_any, hz * hz * (3.0 - 2.0 * hz) * min(L.w, 1.0) * tr);
			night_haze_amt = max(night_haze_amt, hz * hz * hz * min(L.w, 1.2) * tr);
			if (dist >= L.z) continue;
			float n = 1.0 - dist / L.z;
			float smooth_n = n * n * (3.0 - 2.0 * n);
			float contrib = pow(smooth_n, 1.25 + ((spooky_on && i < lantern_count) ? sp_soft : 0.0)) * L.w;
			float pool_light = clamp(contrib * 1.35, 0.0, 1.0) * tr;
			lit = max(lit, pool_light);
			tint_acc += light_tint[i] * pool_light;
			tint_w += pool_light;
			if (i < lantern_count) {
				lantern_light = max(lantern_light, pool_light);
			}
			float halo = smoothstep(0.0, 0.55, n) * (1.0 - smoothstep(0.55, 1.0, n));
			warm_glow = max(warm_glow, halo * min(L.w, 1.2) * 0.14 * tr);
		}
		if (tile < 0.5) {
			COLOR = vec4(clamp(lit, 0.0, 1.0), clamp(lantern_light, 0.0, 1.0), clamp(night_haze_amt / 1.2, 0.0, 1.0), clamp(warm_glow * 4.0, 0.0, 1.0));
		} else {
			vec3 tint = tint_w > 0.001 ? tint_acc / tint_w : vec3(1.0);
			COLOR = vec4(clamp(tint / 1.25, vec3(0.0), vec3(1.0)), clamp(near_any, 0.0, 1.0));
		}
	}
}
