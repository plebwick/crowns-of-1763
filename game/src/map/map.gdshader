shader_type canvas_item;
// Province map renderer.
// id_map stores a province id per texel (R + G*256). Colours and owners are
// looked up per id in small LUT textures, so recolouring the whole map
// (mapmode change, ownership change) only rewrites a few thousand texels.
// Borders are found by comparing ids one *screen* pixel away, which keeps
// them crisp and constant-width at every zoom level.

uniform sampler2D id_map : filter_nearest, repeat_enable;
uniform sampler2D color_lut : filter_nearest;
uniform sampler2D owner_lut : filter_nearest;   // RG = owner+1, BA = occupier+1 (0 = none)
uniform sampler2D country_lut : filter_nearest; // colour per country index
uniform bool show_occupation = true;
uniform sampler2D water_map : filter_linear, repeat_enable;
uniform sampler2D relief_map : filter_linear, repeat_enable;
uniform float relief_strength : hint_range(0.0, 2.0) = 1.1;
uniform int lut_width = 256;
uniform int sea_start = 65535;      // ids from here on are sea zones (drawn as water)
uniform float sea_border_strength : hint_range(0.0, 1.0) = 0.0;

uniform int hovered_id = -1;
uniform int selected_id = -1;
uniform int highlight_owner = -1;  // country index + 1, or -1
uniform float province_border_strength : hint_range(0.0, 1.0) = 0.6;
uniform float country_band_strength : hint_range(0.0, 1.0) = 0.55;

uniform vec4 water_deep : source_color = vec4(0.075, 0.16, 0.26, 1.0);
uniform vec4 water_shallow : source_color = vec4(0.22, 0.42, 0.50, 1.0);
uniform vec4 coast_color : source_color = vec4(0.07, 0.09, 0.10, 1.0);
uniform vec4 country_border_color : source_color = vec4(0.09, 0.07, 0.06, 1.0);
uniform vec4 select_color : source_color = vec4(1.0, 0.86, 0.42, 1.0);

int id_at(vec2 uv) {
	vec4 c = texture(id_map, uv);
	return int(c.r * 255.0 + 0.5) + int(c.g * 255.0 + 0.5) * 256;
}

ivec2 lut_pos(int id) {
	return ivec2(id % lut_width, id / lut_width);
}

int owner_of(int id) {
	vec4 o = texelFetch(owner_lut, lut_pos(id), 0);
	return int(o.r * 255.0 + 0.5) + int(o.g * 255.0 + 0.5) * 256;
}

int controller_of(int id) {
	vec4 o = texelFetch(owner_lut, lut_pos(id), 0);
	return int(o.b * 255.0 + 0.5) + int(o.a * 255.0 + 0.5) * 256;
}

// Cheap value noise for paper grain and water ripples.
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += vnoise(p) * a;
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

bool is_water(int id) {
	return id == 0 || id >= sea_start;
}

void fragment() {
	vec2 uv = UV;
	vec2 tsize = vec2(textureSize(id_map, 0));
	vec2 texel = 1.0 / tsize;
	vec2 d = max(fwidth(uv), texel);
	vec2 mp = uv * tsize;   // map pixel coordinates

	int id = id_at(uv);
	int n0 = id_at(uv + vec2(d.x, 0.0));
	int n1 = id_at(uv - vec2(d.x, 0.0));
	int n2 = id_at(uv + vec2(0.0, d.y));
	int n3 = id_at(uv - vec2(0.0, d.y));

	if (is_water(id)) {
		float w = texture(water_map, uv).r;
		// deep ocean to shallow shelf, with a lighter band right at the coast
		vec3 col = mix(water_shallow.rgb, water_deep.rgb, smoothstep(0.0, 0.6, w));
		col = mix(col, water_shallow.rgb * 1.25, (1.0 - smoothstep(0.0, 0.06, w)) * 0.5);
		// slow drifting ripples and large-scale colour variation
		float t = TIME * 0.015;
		float r1 = fbm(mp * 0.0035 + vec2(t, t * 0.6));
		float r2 = fbm(mp * 0.06 - vec2(t * 1.7, -t));
		col *= 0.95 + 0.06 * r1 + 0.035 * r2;
		// polar seas a little colder and darker
		float lat = abs(uv.y - 0.45) * 2.0;
		col = mix(col, col * vec3(0.85, 0.92, 1.0), smoothstep(0.6, 1.0, lat));
		bool coast = false;
		bool sea_edge = false;
		int ns[4] = int[](n0, n1, n2, n3);
		for (int i = 0; i < 4; i++) {
			if (!is_water(ns[i])) {
				coast = true;
			} else if (ns[i] != id) {
				sea_edge = true;
			}
		}
		if (id != 0) {
			vec4 tint = texelFetch(color_lut, lut_pos(id), 0);
			col = mix(col, tint.rgb, tint.a);
			if (id == hovered_id) {
				col = mix(col, vec3(1.0), 0.10);
			}
			if (id == selected_id) {
				col = mix(col, select_color.rgb, 0.15);
			}
			if (sea_edge) {
				col = mix(col, vec3(0.75, 0.85, 0.95), sea_border_strength *
					((id == selected_id || id == hovered_id) ? 3.0 : 1.0));
			}
		}
		if (coast) {
			col = mix(col, coast_color.rgb, 0.8);
		}
		COLOR = vec4(col, 1.0);
	} else {
		vec3 col = texelFetch(color_lut, lut_pos(id), 0).rgb;
		int own = owner_of(id);
		// watercolour wash: soft large-scale variation plus fine paper grain
		float wash = fbm(mp * 0.02);
		col *= 0.93 + 0.12 * wash;
		col *= 0.97 + 0.04 * hash(floor(mp));
		float relief = texture(relief_map, uv).r;
		col *= clamp(1.0 + (relief - 0.5) * relief_strength, 0.55, 1.3);

		bool province_edge = false;
		bool country_edge = false;
		bool coast_edge = false;
		int ns[4] = int[](n0, n1, n2, n3);
		for (int i = 0; i < 4; i++) {
			int n = ns[i];
			if (n != id) {
				if (is_water(n)) {
					coast_edge = true;
				} else {
					province_edge = true;
					if (owner_of(n) != own) {
						country_edge = true;
					}
				}
			}
		}
		// a band inside each realm's frontier, a few screen pixels wide
		float band = 0.0;
		if (!country_edge) {
			for (int k = 2; k <= 4; k++) {
				float s = float(k);
				int m0 = id_at(uv + vec2(d.x * s, 0.0));
				int m1 = id_at(uv - vec2(d.x * s, 0.0));
				int m2 = id_at(uv + vec2(0.0, d.y * s));
				int m3 = id_at(uv - vec2(0.0, d.y * s));
				int ms[4] = int[](m0, m1, m2, m3);
				for (int i = 0; i < 4; i++) {
					if (!is_water(ms[i]) && ms[i] != id && owner_of(ms[i]) != own) {
						band = max(band, 1.0 - (s - 2.0) / 3.0);
					}
				}
			}
		}

		if (show_occupation) {
			int occ = controller_of(id);
			if (occ > 0) {
				// diagonal stripes in the occupier's colour, constant on screen
				vec2 px = uv / max(fwidth(uv), vec2(1e-6));
				if (fract((px.x + px.y) / 14.0) < 0.45) {
					vec3 oc = texelFetch(country_lut, ivec2((occ - 1) % lut_width, (occ - 1) / lut_width), 0).rgb;
					col = mix(col, oc, 0.85);
				}
			}
		}
		if (highlight_owner >= 0) {
			if (own == highlight_owner) {
				col = mix(col, vec3(1.0), 0.18);
			} else {
				col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))), 0.55) * 0.8;
			}
		}
		if (id == hovered_id) {
			col = mix(col, vec3(1.0), 0.2);
		}
		col = mix(col, col * 0.62, band * country_band_strength);
		if (province_edge && !country_edge) {
			col = mix(col, col * 0.5, province_border_strength);
		}
		if (country_edge) {
			col = mix(col, country_border_color.rgb, 0.88);
		}
		if (coast_edge) {
			col = mix(col, coast_color.rgb, 0.7);
		}
		if (id == selected_id) {
			col = (province_edge || country_edge || coast_edge) ? select_color.rgb : mix(col, select_color.rgb, 0.16);
		}
		COLOR = vec4(col, 1.0);
	}
}
