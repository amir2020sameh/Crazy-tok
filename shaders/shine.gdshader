shader_type canvas_item;
// A diagonal sheen sweeping across a rounded button (put it on a ColorRect that sits on top of the button).
uniform vec2 size = vec2(320.0, 88.0);
uniform float radius = 22.0;
uniform float speed = 0.45;
uniform float strength = 0.45;
void fragment() {
	vec2 p = (UV - 0.5) * size;
	vec2 q = abs(p) - (size * 0.5 - vec2(radius));
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float mask = 1.0 - smoothstep(-1.5, 0.5, d);
	float t = fract(TIME * speed);
	float pos = mix(-0.4, 1.4, t);
	float diag = UV.x + UV.y * 0.35;
	float band = exp(-pow((diag - pos) / 0.07, 2.0));
	float pulse = 0.5 + 0.5 * sin(TIME * 2.2);
	COLOR = vec4(1.0, 0.97, 0.85, mask * (band * strength + pulse * 0.025));
}
