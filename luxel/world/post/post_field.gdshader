shader_type canvas_item;
render_mode blend_disabled, unshaded;
// BIG SCREENS D1 (docs/fullgame/bigscreen/WP_D1.md): the extras' field, drawn by LxPostFx in its own SubViewport only
// while `-- glow=1` or `-- shafts=1` is on (with both off this pass doesn't exist). World-aligned like the light field
// (light_field.gdshader), one texel a world px, two tiles side by side (RGBA8, transparent target, written unblended):
//   tile 0 GLOW:   rgb the glow's colour x its amount, a the amount. A soft two-lobe halo round each real light (the
//                  darkness layer's light list: lantern, bolts, lamps, braziers, the beacon fire, foes' stolen lights),
//                  sized by the script (glow_p: x weight, y radius in px), never a whole-frame bloom.
//   tile 1 SHAFTS: rgb the shafts' colour x amount, a the amount. Beams from real openings (a window, a doorway to the
//                  night) and slow rays round a lit beacon's crown, from LxPostShafts' list.
// The composite (darkness_composite.gdshader) reads both bilinear at each screen pixel's world position.

uniform vec2 post_origin = vec2(0.0); // world px of the first texel corner
uniform vec2 post_tile = vec2(336.0, 192.0); // one tile, texels
uniform float post_res = 1.0; // texels per world px
uniform float shader_clock = 0.0;
uniform bool do_glow = false;
uniform bool do_shafts = false;

uniform vec4 lights[24];
uniform int light_count = 0;
uniform vec3 light_tint[24];
uniform vec2 glow_p[24]; // x weight (0 = no glow), y halo radius (world px)

uniform vec4 shaft_a[8]; // xy origin (world px), zw direction (unit)
uniform vec4 shaft_b[8]; // x length, y width at the origin (beam) / inner radius (rays), z spread, w strength
uniform vec4 shaft_c[8]; // rgb colour, a kind: 0 beam, 1 rays round a point
uniform int shaft_count = 0;
uniform float shaft_breathe = 1.0; // 0 under Flash Reduction: no slow pulse

vec3 glow_colour(vec3 tint) {
	// Warm fire by default; a cold light (the Keeper's eye, a moon tint) glows ice blue.
	return mix(vec3(1.0, 0.70, 0.36), vec3(0.58, 0.78, 1.0), smoothstep(-0.02, 0.22, tint.b - tint.r));
}

void fragment() {
	vec2 tex = floor(UV * vec2(post_tile.x * 2.0, post_tile.y));
	float tile = floor(tex.x / post_tile.x);
	vec2 local = vec2(tex.x - tile * post_tile.x, tex.y);
	vec2 wp = post_origin + (local + vec2(0.5)) / post_res;
	vec3 acc = vec3(0.0);
	float amt = 0.0;
	if (tile < 0.5) {
		if (do_glow) {
			for (int i = 0; i < 24; i++) {
				if (i >= light_count) break;
				vec4 L = lights[i];
				vec2 gp = glow_p[i];
				if (L.z <= 1.0 || L.w <= 0.001 || gp.x <= 0.001) continue;
				float rg = max(gp.y, 1.0);
				float d = distance(wp, L.xy);
				if (d > rg * 3.4) continue;
				float q = d / rg;
				float g = min(L.w, 1.0) * gp.x * (0.55 * exp(-q * q * 1.6) + 0.45 * exp(-q * q * 0.32));
				acc += glow_colour(light_tint[i]) * g;
				amt += g;
			}
		}
	} else if (do_shafts) {
		for (int i = 0; i < 8; i++) {
			if (i >= shaft_count) break;
			vec4 A = shaft_a[i];
			vec4 B = shaft_b[i];
			vec4 C = shaft_c[i];
			vec2 rel = wp - A.xy;
			float breathe = 1.0 - shaft_breathe * 0.12 * (0.5 + 0.5 * sin(shader_clock * 0.37 + float(i) * 1.7));
			float a = 0.0;
			if (C.a < 0.5) {
				float t = dot(rel, A.zw);
				if (t < -3.0 || t > B.x) continue;
				float s = dot(rel, vec2(-A.w, A.z));
				float hw = B.y * 0.5 + max(t, 0.0) * B.z;
				float u = s / max(hw, 0.5);
				if (abs(u) >= 1.0) continue;
				float edge = 1.0 - smoothstep(0.45, 1.0, abs(u));
				float along = smoothstep(-3.0, 8.0, t) * pow(1.0 - clamp(t / B.x, 0.0, 1.0), 1.35);
				float streak = 0.60 + 0.40 * sin(u * 8.5 + shader_clock * 0.21 + sin(u * 3.7 - shader_clock * 0.13) * 1.4);
				a = edge * along * streak;
			} else {
				float d = length(rel);
				if (d > B.x) continue;
				float ang = atan(rel.y, rel.x);
				float rays = pow(0.5 + 0.5 * sin(ang * 9.0 + shader_clock * 0.10 + sin(ang * 4.0 - shader_clock * 0.07) * 1.6), 3.0);
				float fall = (1.0 - smoothstep(B.y, B.x, d)) * smoothstep(B.y * 0.35, B.y, d);
				a = (0.25 + 0.75 * rays) * fall * fall;
			}
			a *= B.w * breathe;
			acc += C.rgb * a;
			amt += a;
		}
	}
	float outa = 1.0 - exp(-amt); // soft saturation: overlapping halos never clip
	vec3 col = amt > 0.0001 ? acc / amt : vec3(0.0);
	COLOR = vec4(clamp(col * outa, vec3(0.0), vec3(1.0)), clamp(outa, 0.0, 1.0));
}
