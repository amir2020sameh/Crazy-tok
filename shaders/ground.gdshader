shader_type spatial;
// Open desert / dirt ground around the city.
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
	vec2 p = wpos.xz;
	float px = max(fwidth(p.x), fwidth(p.y)) + 1e-5;
	float lod = smoothstep(0.3, 4.0, px);
	float big = vnoise(p * 0.004);
	float mid = vnoise(p * 0.05);
	float fine = vnoise(p * 1.7);
	vec3 sand = vec3(0.66, 0.55, 0.38);
	vec3 dust = vec3(0.50, 0.40, 0.28);
	vec3 col = mix(sand, dust, big * 0.8 + mid * 0.3);
	col *= 0.9 + 0.2 * mix(fine, 0.5, lod);
	// sparse dry-grass patches
	float g = smoothstep(0.62, 0.75, vnoise(p * 0.02 + 3.0));
	col = mix(col, vec3(0.36, 0.40, 0.20), g * 0.45);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
