shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Walking pedestrians: ONE mesh per type, drawn with a MultiMesh.  The walk cycle (swinging legs / arms, bob) and the
// "knocked over" fall are done here in the vertex shader, so 70 people cost 3 draw calls and no per-bone CPU work.
// Per-instance data (INSTANCE_CUSTOM): x = walk phase, y = random seed (clothes colours), z = walking amount 0..1, w = fall 0..1
// Mesh data: UV.x = limb code (0 rigid, +-1 leg, +-2 arm: sign = swing direction), UV.y = colour group
//            (0 as-is, 1 shirt, 2 trousers, 3 robe, 4 headscarf, 5 abaya)

varying vec3 v_col;

vec3 pastel(float h) {
	vec3 c = 0.5 + 0.5 * cos(6.2831 * (h + vec3(0.0, 0.33, 0.67)));
	return mix(vec3(0.55), c, 0.75);
}

void vertex() {
	vec4 cd = INSTANCE_CUSTOM;
	float limb = UV.x;
	float grp = UV.y;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float swing = sin(cd.x) * 0.75 * cd.z;
	if (abs(limb) > 0.5) {
		float pivot = abs(limb) > 1.5 ? 1.42 : 0.88;
		float ang = swing * sign(limb);
		float cs = cos(ang);
		float sn = sin(ang);
		vec3 p = v - vec3(0.0, pivot, 0.0);
		v = vec3(p.x, p.y * cs - p.z * sn, p.y * sn + p.z * cs) + vec3(0.0, pivot, 0.0);
		n = vec3(n.x, n.y * cs - n.z * sn, n.y * sn + n.z * cs);
	}
	v.y += abs(sin(cd.x)) * 0.035 * cd.z;
	// fall: tip over backwards around the feet
	float fa = cd.w * 1.45;
	float fc = cos(fa);
	float fs = sin(fa);
	v = vec3(v.x, v.y * fc - v.z * fs, v.y * fs + v.z * fc);
	n = vec3(n.x, n.y * fc - n.z * fs, n.y * fs + n.z * fc);
	VERTEX = v;
	NORMAL = n;
	// colours
	vec3 col = COLOR.rgb;
	float s = cd.y;
	if (grp > 0.5 && grp < 1.5) {
		col *= pastel(s);
	} else if (grp > 1.5 && grp < 2.5) {
		col *= mix(vec3(0.10, 0.11, 0.15), vec3(0.34, 0.30, 0.24), fract(s * 7.31));
	} else if (grp > 2.5 && grp < 3.5) {
		float k = fract(s * 5.17);
		vec3 robe = k < 0.35 ? vec3(0.93, 0.91, 0.84) : (k < 0.6 ? vec3(0.62, 0.66, 0.72) : (k < 0.8 ? vec3(0.30, 0.38, 0.52) : vec3(0.55, 0.47, 0.36)));
		col *= robe;
	} else if (grp > 3.5 && grp < 4.5) {
		col *= pastel(fract(s * 3.7 + 0.31));
	} else if (grp > 4.5) {
		float k = fract(s * 9.13);
		col *= k < 0.6 ? vec3(0.07, 0.07, 0.09) : (k < 0.85 ? vec3(0.16, 0.14, 0.22) : vec3(0.28, 0.18, 0.14));
	}
	v_col = col;
}

void fragment() {
	ALBEDO = v_col;
	ROUGHNESS = 0.9;
}
