// Luce che gira dietro una carta Rara o Segreta appena trovata.
shader_type canvas_item;
render_mode blend_add;
uniform vec4 tint : source_color = vec4(1.0, 0.77, 0.3, 1.0);
uniform float rainbow = 0.0;
uniform float power = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float rays = pow(0.5 + 0.5 * sin(a * 9.0 + TIME * 0.7), 3.0) * 0.7 + pow(0.5 + 0.5 * sin(a * 14.0 - TIME * 1.1), 4.0) * 0.6;
	float fade = smoothstep(1.0, 0.25, r);
	vec3 many = 0.5 + 0.5 * cos(6.2831 * (a / 6.2831 * 2.0 + r * 0.6 - TIME * 0.25 + vec3(0.0, 0.33, 0.67)));
	vec3 c = mix(tint.rgb, many, rainbow);
	COLOR = vec4(c * (rays * fade + exp(-r * 3.0) * 0.7) * fade * power, 1.0);
}
