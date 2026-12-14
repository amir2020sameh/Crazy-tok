shader_type spatial;
// Sidewalk platform: interlocking tiles on top, black/white painted curb on the bevel.
// COLOR.a = 1 on the top surface, 0 on the curb bevel.  UV = world metres (x, z) on top, (metres along edge, 0) on the bevel.
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
void fragment() {
	vec3 col;
	if (COLOR.a > 0.5) {
		vec2 p = wpos.xz;
		float px = max(fwidth(p.x), fwidth(p.y)) + 1e-5;
		float lod = smoothstep(0.1, 0.5, px);
		vec2 t = p / 0.4;
		vec2 id = floor(t);
		vec2 f = fract(t);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float grout = 1.0 - smoothstep(0.0, 0.07 + px * 2.5, edge);
		float r = h21(id);
		vec3 tile = r < 0.5 ? vec3(0.55, 0.50, 0.44) : vec3(0.47, 0.30, 0.24);
		tile *= 0.88 + 0.18 * h21(id + 11.0);
		col = mix(tile, vec3(0.30, 0.29, 0.28), grout * 0.8);
		col = mix(col, vec3(0.50, 0.42, 0.36), lod);
		col *= 0.9 + 0.1 * h21(floor(p * 0.05));
	} else {
		float k = step(0.5, fract(UV.x / 2.0));
		col = mix(vec3(0.08), vec3(0.85), k);
	}
	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
