shader_type spatial;
// Asphalt with lane markings.  UV = (metres along the road, metres across from the centre line),
// UV2 = (segment length, road width).  COLOR.g: 1 = avenue (median + lane lines), COLOR.b: 1 = junction (no markings),
// COLOR.r: 1 = draw zebra crossings at both ends of the segment.
uniform float night : hint_range(0.0, 1.0) = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float len = UV2.x;
	float w = UV2.y;
	bool avenue = COLOR.g > 0.5;
	bool junction = COLOR.b > 0.5;
	float px = max(fwidth(u), fwidth(v)) + 1e-5;
	float lod = smoothstep(0.15, 0.6, px);
	float n = vnoise(wpos.xz * 0.9) * 0.6 + vnoise(wpos.xz * 4.1) * 0.4;
	float coarse = vnoise(wpos.xz * 0.07);
	vec3 asphalt = mix(vec3(0.10, 0.10, 0.108), vec3(0.19, 0.19, 0.195), n);
	asphalt *= 0.85 + 0.3 * coarse;
	// aggregate grain (fades out with distance so it never shimmers) + hairline cracks + stone speckle
	float grain = vnoise(wpos.xz * 18.0);
	asphalt *= 1.0 + (grain - 0.5) * 0.35;
	float crk = abs(vnoise(wpos.xz * vec2(0.9, 0.35) + 11.0) - 0.5);
	float cracks = 1.0 - smoothstep(0.0, 0.018, crk);
	asphalt *= 1.0 - 0.45 * cracks;

	vec3 col = asphalt;
	float rough = 0.88;
	if (!junction) {
		float half_w = w * 0.5;
		// worn tyre tracks
		float lanes = 6.0;
		float lane_w = w / lanes;
		float lc = (floor((v + half_w) / lane_w) + 0.5) * lane_w - half_w;
		float track = exp(-pow((abs(v - lc) - lane_w * 0.22) / 0.35, 2.0));
		col *= 1.0 - 0.28 * track * (1.0 - lod);
		// oil / rubber polish in the middle of each lane
		float lane_mid = exp(-pow((v - lc) / 0.5, 2.0));
		col *= 1.0 - 0.10 * lane_mid * (1.0 - lod);
		// wind-blown sand creeping in from both road edges
		float sand_n = vnoise(vec2(u * 0.35, v * 1.5) + 21.0);
		float sand = smoothstep(half_w - 1.1 - sand_n * 1.6, half_w, abs(v)) * smoothstep(0.35, 0.8, vnoise(vec2(u * 0.08, 5.0)));
		col = mix(col, vec3(0.55, 0.46, 0.33) * (0.9 + 0.2 * sand_n), sand * 0.55);
		vec3 white = vec3(0.82, 0.82, 0.78);
		float mark = 0.0;
		// edge lines
		mark = max(mark, 1.0 - smoothstep(0.0, px + 0.02, abs(abs(v) - (half_w - 0.35)) - 0.07));
		if (avenue) {
			// dashed lane lines at +-quarter width (median sits on the centre)
			float dash = step(fract(u / 6.0), 0.5);
			mark = max(mark, dash * (1.0 - smoothstep(0.0, px + 0.02, abs(abs(v) - half_w * 0.34) - 0.07)));
			mark = max(mark, dash * (1.0 - smoothstep(0.0, px + 0.02, abs(abs(v) - half_w * 0.67) - 0.07)));
		} else {
			float dash = step(fract(u / 6.0), 0.5);
			mark = max(mark, 1.0 - smoothstep(0.0, px + 0.02, abs(abs(v) - 0.12) - 0.07));       // double centre line
			mark = max(mark, dash * (1.0 - smoothstep(0.0, px + 0.02, abs(abs(v) - half_w * 0.34) - 0.07)));
			mark = max(mark, dash * (1.0 - smoothstep(0.0, px + 0.02, abs(abs(v) - half_w * 0.67) - 0.07)));
		}
		// zebra crossing at both ends
		if (COLOR.r > 0.5) {
			float de = min(u, len - u);
			float zone = step(1.2, de) * step(de, 4.2);
			float stripes = step(0.5, fract(v / 0.9 + 0.25));
			mark = max(mark, zone * stripes * step(abs(v), half_w - 0.4));
		}
		float wear = 0.55 + 0.45 * h21(floor(wpos.xz * 6.0));
		mark *= mix(wear, 0.8, lod);
		vec3 paint = mix(vec3(0.86, 0.86, 0.82), white, vnoise(wpos.xz * 3.0));
		col = mix(col, paint, mark * 0.92);
		EMISSION = paint * mark * night * 0.10;      // retro-reflective paint catches the headlights at night
	}
	// patches / cracks
	float patch = step(0.93, vnoise(wpos.xz * 0.35 + 7.0));
	col *= 1.0 - 0.25 * patch * (1.0 - lod);
	ALBEDO = col;
	ROUGHNESS = rough - 0.12 * cracks * 0.0;
	SPECULAR = 0.35;
}
