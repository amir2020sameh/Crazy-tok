shader_type spatial;
// Procedural Egyptian apartment-block facade.  Mesh data contract (see city_generator.gd):
//   UV  = (metres along the wall, metres above ground)      COLOR.rgb = paint colour (linear)
//   UV2 = (random seed 0..1, flags/16)   flags: 1 = shops on ground floor, 2 = raw red brick, 4 = roof, 8 = blank party wall
uniform float night : hint_range(0.0, 1.0) = 0.0;
const float GROUND_H = 4.2;
const float FLOOR_H = 3.1;
const float BAY_W = 3.2;

float h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float rect(vec2 p, vec2 c, vec2 hs, float aa) {
	vec2 d = abs(p - c) - hs;
	return 1.0 - smoothstep(-aa, aa, max(d.x, d.y));
}

void fragment() {
	vec2 uv = UV;
	float seed = UV2.x;
	int flags = int(floor(UV2.y * 16.0 + 0.5));
	bool shops = (flags & 1) != 0;
	bool brick = (flags & 2) != 0;
	bool roof = (flags & 4) != 0;
	bool party = (flags & 8) != 0;
	vec3 wall = COLOR.rgb;
	float px = max(fwidth(uv.x), fwidth(uv.y)) + 1e-5;   // metres covered by one pixel
	float lod = smoothstep(0.10, 0.45, px);                // 0 = full detail, 1 = flat colour
	vec3 albedo = wall;
	float rough = 0.92;
	float spec = 0.25;
	float metal = 0.0;
	vec3 emis = vec3(0.0);

	float grain = h21(floor(uv * 7.0) + seed * 37.0);
	albedo *= 0.965 + 0.07 * mix(grain, 0.5, lod);

	if (roof) {
		albedo = mix(vec3(0.42, 0.40, 0.37), wall * 0.7, 0.35) * (0.9 + 0.2 * grain);
	} else if (party) {
		// blank side wall: dirty plaster, a few water stains
		float stain = h21(floor(vec2(uv.x * 0.6, 0.0)) + seed * 13.0);
		albedo *= 0.88 - 0.12 * stain * smoothstep(0.0, 8.0, uv.y);
		albedo *= 0.75 + 0.25 * smoothstep(0.0, 3.0, uv.y);
	} else {
		float ux = uv.x + seed * 11.7;
		float y = uv.y;
		bool ground_floor = y < GROUND_H;
		float fi = ground_floor ? 0.0 : floor((y - GROUND_H) / FLOOR_H) + 1.0;
		float vy = ground_floor ? y : (y - GROUND_H - (fi - 1.0) * FLOOR_H);
		float fh = ground_floor ? GROUND_H : FLOOR_H;
		float bi = floor(ux / BAY_W);
		vec2 cell = vec2(ux - (bi + 0.5) * BAY_W, vy);
		float cs = h21(vec2(bi, fi) + seed * 91.0);
		float cs2 = h21(vec2(bi * 1.7, fi * 3.1) + seed * 17.0);

		// concrete slab line between floors
		float slab = 1.0 - smoothstep(0.0, 0.05 + px, abs(vy - 0.05) - 0.12);
		vec3 slab_col = vec3(0.72, 0.70, 0.66);

		vec3 detail = albedo;
		float d_rough = rough;
		float d_spec = spec;
		vec3 d_emis = vec3(0.0);

		if (brick) {
			float row = floor(uv.y / 0.075);
			float off = mod(row, 2.0) * 0.1;
			float bx = fract((uv.x + off) / 0.2);
			float by = fract(uv.y / 0.075);
			float mortar = step(bx, 0.04) + step(by, 0.08);
			vec3 b = mix(vec3(0.50, 0.21, 0.14), vec3(0.62, 0.30, 0.20), h21(vec2(floor((uv.x + off) / 0.2), row)));
			detail = mix(b, vec3(0.62, 0.60, 0.56), clamp(mortar, 0.0, 1.0));
			// concrete columns
			float col_x = abs(mod(ux, 3.8) - 1.9);
			float col = 1.0 - smoothstep(0.17, 0.2, col_x);
			detail = mix(detail, vec3(0.55, 0.54, 0.52), col);
			detail = mix(detail, slab_col, slab);
			// open window holes (no glass)
			if (!ground_floor) {
				float hole = rect(cell, vec2(0.0, 1.5), vec2(0.5, 0.65), px);
				detail = mix(detail, vec3(0.04, 0.04, 0.05), hole * (1.0 - col));
			}
		} else if (ground_floor && shops) {
			float SB = 4.4;
			float si = floor(ux / SB);
			vec2 sc = vec2(ux - (si + 0.5) * SB, y);
			float ss = h21(vec2(si, 5.0) + seed * 53.0);
			float ss2 = h21(vec2(si, 9.0) + seed * 29.0);
			// pillars between shops
			float pil = 1.0 - smoothstep(0.22, 0.26, abs(sc.x) - (SB * 0.5 - 0.28));
			detail = wall;
			// sign band
			float band = rect(sc, vec2(0.0, 3.55), vec2(SB * 0.5 - 0.15, 0.42), px);
			vec3 sign_col = ss < 0.2 ? vec3(0.10, 0.28, 0.62) : (ss < 0.4 ? vec3(0.75, 0.12, 0.10) : (ss < 0.6 ? vec3(0.08, 0.45, 0.25) : (ss < 0.8 ? vec3(0.95, 0.80, 0.15) : vec3(0.92, 0.92, 0.90))));
			float txt = step(0.5, h21(floor(vec2(sc.x * 5.0, 1.0)) + si * 7.0)) * step(abs(sc.y - 3.55), 0.17);
			vec3 txt_col = ss > 0.8 || (ss > 0.4 && ss < 0.6 && false) ? vec3(0.1) : vec3(0.97);
			detail = mix(detail, mix(sign_col, txt_col, txt * (1.0 - lod)), band);
			// opening
			float open_m = rect(sc, vec2(0.0, 1.45), vec2(SB * 0.5 - 0.45, 1.45), px);
			bool closed = ss2 < 0.55;
			vec3 shutter = ss2 < 0.18 ? vec3(0.45, 0.47, 0.50) : (ss2 < 0.36 ? vec3(0.20, 0.38, 0.55) : vec3(0.55, 0.30, 0.18));
			float lines = 0.85 + 0.15 * step(0.5, fract(y * 9.0));
			vec3 inside = vec3(0.10, 0.09, 0.08);
			// goods on display in open shops
			float g = step(0.62, h21(floor(vec2(sc.x * 4.0, y * 4.0)) + si)) * step(0.4, y) * step(y, 2.0);
			vec3 goods = mix(vec3(0.9, 0.5, 0.1), vec3(0.2, 0.6, 0.3), h21(floor(vec2(sc.x * 4.0, y * 4.0)) + si * 3.0));
			vec3 opening = closed ? shutter * lines : mix(inside, goods, g * 0.9 * (1.0 - lod));
			detail = mix(detail, opening, open_m);
			detail = mix(detail, vec3(0.62, 0.60, 0.56), pil);
			d_emis = (!closed ? 1.0 : 0.0) * open_m * vec3(1.0, 0.82, 0.5) * night * 0.9;
			if (!closed) { d_spec = 0.5; }
		} else {
			// upper floors (and shop-less ground floors): windows, shutters, balcony doors
			float is_door = step(0.72, cs);
			vec2 hs = is_door > 0.5 ? vec2(0.52, 1.0) : vec2(0.55, 0.72);
			float cy = is_door > 0.5 ? 1.15 : 1.5;
			float frame = rect(cell, vec2(0.0, cy), hs + 0.07, px);
			float glass = rect(cell, vec2(0.0, cy), hs, px);
			vec3 frame_col = cs2 < 0.5 ? vec3(0.88, 0.87, 0.84) : vec3(0.22, 0.20, 0.18);
			bool shutters = cs < 0.30;
			vec3 gl = mix(vec3(0.07, 0.11, 0.15), vec3(0.33, 0.46, 0.58), smoothstep(0.0, 3.1, vy) * 0.7);
			if (cs2 > 0.7) { gl = mix(gl, vec3(0.78, 0.70, 0.55), 0.7); }        // curtain
			if (shutters) {
				float slat = 0.8 + 0.2 * step(0.5, fract((vy) * 14.0));
				vec3 sh = cs2 < 0.5 ? vec3(0.16, 0.38, 0.24) : vec3(0.42, 0.26, 0.14);
				gl = sh * slat;
			}
			detail = mix(detail, frame_col, frame);
			detail = mix(detail, gl, glass);
			// sill
			float sill = rect(cell, vec2(0.0, cy - hs.y - 0.1), vec2(hs.x + 0.14, 0.05), px);
			detail = mix(detail, vec3(0.78, 0.76, 0.72), sill);
			float lit = step(0.55, h21(vec2(bi * 3.3, fi * 5.7) + seed * 61.0)) * glass * (shutters ? 0.35 : 1.0);
			d_emis = lit * mix(vec3(1.0, 0.78, 0.42), vec3(0.75, 0.85, 1.0), step(0.8, cs2)) * night * 1.1;
			d_rough = mix(0.9, 0.08, glass * (shutters ? 0.0 : 1.0));
			d_spec = mix(0.25, 0.9, glass * (shutters ? 0.0 : 1.0));
			// ground floor entrance door in one bay
			if (ground_floor) {
				float door = rect(cell, vec2(0.0, 1.2), vec2(0.7, 1.2), px);
				detail = mix(detail, vec3(0.25, 0.17, 0.10), door * step(0.5, cs));
			}
		}
		detail = mix(detail, slab_col, slab * (brick ? 0.0 : 1.0) * (ground_floor ? 0.0 : 1.0));
		// dirt gradient near the ground and under the roofline
		detail *= 0.72 + 0.28 * smoothstep(0.0, 2.5, uv.y);
		albedo = mix(detail, wall * 0.92, lod);
		rough = mix(d_rough, 0.92, lod);
		spec = mix(d_spec, 0.25, lod);
		emis = d_emis * (1.0 - lod * 0.6);
	}
	ALBEDO = albedo;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
	EMISSION = emis;
}
