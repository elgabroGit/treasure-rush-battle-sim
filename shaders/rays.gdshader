// Raggi del finale di partita.
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(1.0, 0.75, 0.3, 1.0);
uniform float power = 0.0;
uniform float aspect = 1.7778;
uniform vec2 center = vec2(0.5, 0.33);

void fragment() {
	vec2 p = (UV - center) * vec2(aspect, 1.0);
	float a = atan(p.y, p.x); float r = length(p);
	float k = 0.5 + 0.5 * sin(a * 10.0 + TIME * 0.5);
	k *= 0.6 + 0.4 * sin(a * 7.0 - TIME * 0.7);
	float light = k * exp(-r * 1.6) + exp(-r * 6.0) * 0.8;
	COLOR = vec4(tint.rgb * (0.05 + light), power * clamp(0.55 + light * 0.4, 0.0, 0.92));
}
