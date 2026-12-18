shader_type canvas_item;
// Soft vignette + a dark gradient on the left (behind the panel) + a very slow golden light drift.
uniform float left_dark : hint_range(0.0, 1.0) = 0.55;
uniform float vignette : hint_range(0.0, 1.0) = 0.55;
void fragment() {
	vec2 uv = UV;
	float left = smoothstep(0.55, 0.0, uv.x) * left_dark;
	vec2 c = uv - 0.5;
	float v = smoothstep(0.35, 0.95, length(c * vec2(1.0, 1.25))) * vignette;
	float bottom = smoothstep(0.7, 1.0, uv.y) * 0.35;
	float drift = 0.5 + 0.5 * sin(TIME * 0.25 + uv.x * 3.0);
	vec3 tint = mix(vec3(0.02, 0.01, 0.05), vec3(0.10, 0.05, 0.0), drift * 0.35);
	COLOR = vec4(tint, clamp(left + v + bottom, 0.0, 0.92));
}
