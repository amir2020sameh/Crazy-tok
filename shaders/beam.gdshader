shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// Soft stage light beam: bright at the lamp, fading towards the floor and towards the edges of the cone.
uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.55, 1.0);
uniform float strength = 0.32;
void fragment() {
	float along = clamp(UV.y, 0.0, 1.0);                       // 0 = top (lamp), 1 = bottom (floor)
	float fade = pow(1.0 - along, 1.4) * 0.9 + 0.1;
	vec3 n = normalize(NORMAL);
	float edge = pow(abs(dot(n, normalize(VIEW))), 1.3);       // brighter in the middle of the cone
	float flick = 0.92 + 0.08 * sin(TIME * 3.1 + UV.x * 6.0);
	ALBEDO = tint.rgb;
	ALPHA = fade * edge * strength * flick;
}
