// Slot: cornice runica. "active" quando ci puoi giocare, "blocked" con Blocco.
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.16, 0.85, 1.0, 1.0);
uniform float active = 0.0;
uniform float blocked = 0.0;

void fragment() {
	vec2 half_size = vec2(0.5, 0.72885);
	vec2 p = (UV - 0.5) * vec2(1.0, 1.4577);
	vec2 q = abs(p) - half_size + 0.07;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.04;
	float run = 0.5 + 0.5 * sin(atan(p.y, p.x) * 6.0 + TIME * 2.2);
	float corner = smoothstep(0.62, 0.72, abs(p.x) + abs(p.y) * 0.6);
	float line = exp(-abs(d) * 150.0);
	vec3 col = mix(tint.rgb, vec3(1.0, 0.78, 0.3), active);
	float a = line * (0.25 + 0.45 * corner + active * (0.4 + 0.6 * run));
	a += exp(-abs(d) * 22.0) * active * (0.22 + 0.10 * sin(TIME * 4.0));
	a += (1.0 - smoothstep(-0.01, 0.0, d)) * (0.05 + active * 0.05);
	float hatch = step(0.5, fract((p.x + p.y) * 9.0 - TIME * 0.25)) * (1.0 - smoothstep(-0.01, 0.0, d));
	col = mix(col, vec3(1.0, 0.2, 0.25), blocked);
	a += hatch * blocked * 0.35;
	COLOR = vec4(col, clamp(a, 0.0, 1.0));
}
