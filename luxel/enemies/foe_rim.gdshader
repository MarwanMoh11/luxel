shader_type canvas_item;
// A dark foe's moon rim (D4H READABLE), drawn by LxFoeLights on an overlay above the darkness so it reads on the
// darkest floor at 1x. Redraws the foe's own sprite frame and keeps only the silhouette's outermost pixel on its lit
// side (texture top and left, the side the sheets bake their cool rim on): a flat top in `c_top`, the rest in `c_rim`.
// Never a full outline: the shadow side (right, bottom) stays dark, and only an edge with 3 px of body behind it
// catches the moon (thin limbs, staffs and hems stay dark), so it reads as moonlight from above, not a selection.
// LxFoeLights draws a frame in bands (the part below the feet, a baked shadow, is never drawn): the draw's modulate
// says how much shows (a) and how the band keeps its left edge (g: 1 = all of it, 0.5 = every other pixel, the taper
// down the legs, 0 = none). Read in vertex(), where COLOR is the modulate on every renderer.
// D4L READABLE2: the modulate's r turns the rim on (> 0.5) and b the glints: the frame's own eye glints, kept in
// their own colour above the night (b > 0.5): an ice or cream pixel inside the body (all four neighbours body) or a
// sky pupil in a dark hole (two void neighbours or more). b between 0.5 and 0.8 also keeps the gold and apricot core
// of the light the foe took (the eyeless kinds: the blind eagle, the faceless lamp staff). Pixels are matched to the palette by
// colour, so nothing else of the body is drawn: the body stays dark.
// D5 DARKREAD (2026-12-05, Marwan: "darker yard, readable him"): three more modes for the few kinds LxFoeLights lights
// in the darker look. modulate r in (0.2, 0.5) = EDGE: every outer pixel of the silhouette in `c_edge` (the shadow
// side every other pixel: edge light, not a selection outline). b in (0.2, 0.45) with r < 0.2 = WASH: the frame's own pixels at alpha a (its own colours above the night;
// the floor stays dark). r < 0.2, b < 0.2, g > 0.5 = MOUTH: the frame's void pixels glow (g > 0.75 blue, else wine):
// the Keeper's bell mouth round his eye.
// D6 DARKEDGE (2026-12-06, Marwan: "Faint rim always"): EDGE with g > 0.5 draws in `c_faint` instead of `c_edge`: the
// thin dim moon edge every foe, boss and add keeps in full dark (and Wick, in his own colour, while his lantern is away).

uniform vec4 c_rim : source_color;
uniform vec4 c_top : source_color;
uniform vec4 c_edge : source_color;
uniform vec4 c_faint : source_color;
// D7 RIMREAD (blind round 5: "DARKEDGE's faint rim isn't enough at 1x ... a steady minimum rim, held through wind-ups"):
// a second material with min_mode on draws the STEADY RIM every non-boss foe and add keeps: every outer pixel of the
// silhouette, the lit side (top, left) in c_min_lit, the shadow side in c_min_shadow, whole (no taper, no depth rule:
// whatever pose the frame shows keeps its edge), and a 1 px dark halo just outside it (c_halo) so it also holds on a
// bright floor (a stove, a lamp pool). modulate: a = the rim's strength, r = threat (0..1: the whole edge toward
// c_threat while the foe's danger shape shows), b = locked (threat toward c_lock), g = the halo's strength.
uniform bool min_mode = false;
uniform vec4 c_min_lit : source_color;
uniform vec4 c_min_shadow : source_color;
uniform vec4 c_threat : source_color;
uniform vec4 c_lock : source_color;
uniform vec4 c_halo : source_color;

varying vec4 v_mod;

const vec3 P_ICE = vec3(0.78039, 0.89804, 0.93725);   // #c7e5ef
const vec3 P_CREAM = vec3(1.0, 0.95686, 0.86275);     // #fff4dc
const vec3 P_SKY = vec3(0.47059, 0.66275, 0.85490);   // #78a9da
const vec3 P_GOLD = vec3(1.0, 0.85098, 0.54902);      // #ffd98c
const vec3 P_APRICOT = vec3(0.96078, 0.66275, 0.41569); // #f5a96a
const vec3 P_VOID = vec3(0.05098, 0.04314, 0.11765);  // #0d0b1e
const vec3 P_NIGHT = vec3(0.12941, 0.10196, 0.23137); // #211a3b
const vec3 P_BLUE = vec3(0.24314, 0.42745, 0.69020);  // #3e6db0
const vec3 P_WINE = vec3(0.62745, 0.27451, 0.41569);  // #a0466a

bool is_col(vec3 a, vec3 b) {
	vec3 d = abs(a - b);
	return max(d.r, max(d.g, d.b)) < 0.035;
}

float void_of(vec4 s) {
	return (s.a > 0.5 && is_col(s.rgb, P_VOID)) ? 1.0 : 0.0;
}

void vertex() {
	v_mod = COLOR;
}

void fragment() {
	vec4 outc = vec4(0.0);
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 t = texture(TEXTURE, UV);
	if (min_mode) {
		float mu = texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		float ml = texture(TEXTURE, UV - vec2(px.x, 0.0)).a;
		float md = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
		float mr = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
		if (t.a > 0.5) {
			if (mu < 0.5 || ml < 0.5 || md < 0.5 || mr < 0.5) {
				bool lit_side = mu < 0.5 || ml < 0.5;
				vec3 col = lit_side ? c_min_lit.rgb : c_min_shadow.rgb;
				// locked: the lit side snaps to c_lock, the shadow side stays the threat colour (a snap, not a white trace)
				vec3 hot = lit_side ? mix(c_threat.rgb, c_lock.rgb, clamp(v_mod.b, 0.0, 1.0)) : c_threat.rgb;
				outc = vec4(mix(col, hot, clamp(v_mod.r, 0.0, 1.0)), v_mod.a);
			}
		} else if (v_mod.g > 0.004 && (mu > 0.5 || ml > 0.5 || md > 0.5 || mr > 0.5)) {
			outc = vec4(c_halo.rgb, v_mod.g);
		}
	} else if (t.a > 0.5 && v_mod.a > 0.004) {
		float up = texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		float lf = texture(TEXTURE, UV - vec2(px.x, 0.0)).a;
		if (v_mod.r > 0.2 && v_mod.r < 0.5) {
			float dn = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
			float rt = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
			vec2 ex = floor(UV / px);
			if (v_mod.g > 0.5) {
				// D6 faint: moonlight from above: the top edge whole, the left side every other pixel, the shadow side
				// every other pixel at a little over half (a broken edge, never a traced line)
				bool odd = mod(ex.x + ex.y, 2.0) < 0.5;
				if (up < 0.5) {
					outc = vec4(c_faint.rgb, v_mod.a);
				} else if (lf < 0.5 && odd) {
					outc = vec4(c_faint.rgb, v_mod.a);
				} else if ((dn < 0.5 || rt < 0.5) && odd) {
					outc = vec4(c_faint.rgb, v_mod.a * 0.55);
				}
			} else if (up < 0.5 || lf < 0.5) {
				outc = vec4(c_edge.rgb, v_mod.a); // the lit side, whole (the rim draws over most of it)
			} else if ((dn < 0.5 || rt < 0.5) && mod(ex.x + ex.y, 2.0) < 0.5) {
				outc = vec4(c_edge.rgb, v_mod.a); // the shadow side every other pixel: edge light, not an outline
			}
		} else if (v_mod.r < 0.2 && v_mod.b > 0.2 && v_mod.b < 0.45) {
			outc = vec4(t.rgb, v_mod.a);
		} else if (v_mod.r < 0.2 && v_mod.b < 0.2 && v_mod.g > 0.5) {
			if (is_col(t.rgb, P_VOID) || is_col(t.rgb, P_NIGHT)) {
				outc = vec4(v_mod.g > 0.75 ? P_BLUE : P_WINE, v_mod.a);
			}
		}
		if (v_mod.r > 0.5) {
			// only where body mass stands behind the edge (3 px deep): thin legs, staffs, hems and spindly limbs stay dark
			bool deep_v = texture(TEXTURE, UV + vec2(0.0, px.y)).a > 0.5 && texture(TEXTURE, UV + vec2(0.0, 2.0 * px.y)).a > 0.5;
			bool deep_h = texture(TEXTURE, UV + vec2(px.x, 0.0)).a > 0.5 && texture(TEXTURE, UV + vec2(2.0 * px.x, 0.0)).a > 0.5;
			if (up < 0.5 && deep_v) {
				// a flat run of top edge catches the moon full on; a step or slope stays the rim colour
				float ul = texture(TEXTURE, UV + vec2(-px.x, -px.y)).a;
				float ur = texture(TEXTURE, UV + vec2(px.x, -px.y)).a;
				float r = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
				bool flat_top = ul < 0.5 && ur < 0.5 && lf > 0.5 && r > 0.5;
				outc = vec4(flat_top ? c_top.rgb : c_rim.rgb, v_mod.a);
			} else if (lf < 0.5 && up > 0.5 && deep_h && v_mod.g > 0.25) {
				vec2 tx = floor(UV / px);
				bool keep = v_mod.g > 0.75 || mod(tx.x + tx.y, 2.0) < 0.5;
				if (keep) {
					outc = vec4(c_rim.rgb, v_mod.a);
				}
			}
		}
		if (v_mod.b > 0.5 && outc.a <= 0.0) {
			float dn = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
			float rt = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
			if (up > 0.5 && lf > 0.5 && dn > 0.5 && rt > 0.5) {
				bool glint = is_col(t.rgb, P_ICE) || is_col(t.rgb, P_CREAM);
				if (!glint && is_col(t.rgb, P_SKY)) {
					float voids = void_of(texture(TEXTURE, UV - vec2(0.0, px.y))) + void_of(texture(TEXTURE, UV + vec2(0.0, px.y)))
						+ void_of(texture(TEXTURE, UV - vec2(px.x, 0.0))) + void_of(texture(TEXTURE, UV + vec2(px.x, 0.0)));
					glint = voids > 1.5;
				}
				if (!glint && v_mod.b < 0.8) {
					glint = is_col(t.rgb, P_GOLD) || is_col(t.rgb, P_APRICOT);
				}
				if (glint) {
					outc = vec4(t.rgb, v_mod.a);
				}
			}
		}
	}
	COLOR = outc;
}
