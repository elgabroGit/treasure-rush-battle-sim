// Dorso: gemma esagonale con energia che ruota.
shader_type canvas_item;
uniform vec4 accent : source_color = vec4(0.55, 0.35, 1.0, 1.0);
uniform float dissolve = 0.0;

float hexd(vec2 p, float r) { p = abs(p); return max(p.x * 0.866 + p.y * 0.5, p.y) - r; }
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, 1.4577);
	float a = atan(p.y, p.x); float r = length(p);
	vec3 col = mix(vec3(0.05, 0.04, 0.14), vec3(0.11, 0.07, 0.27), 1.0 - r);
	col += accent.rgb * 0.12 * (0.5 + 0.5 * sin(a * 6.0 + r * 34.0 - TIME * 1.4));
	for (int i = 0; i < 3; i++) {
		float d = abs(hexd(p, 0.15 + float(i) * 0.115));
		col += accent.rgb * (0.0035 / (d + 0.003)) * (0.55 + 0.45 * sin(TIME * 1.6 - float(i) * 1.2));
	}
	float gem = hexd(p, 0.095);
	float facet = 0.72 + 0.28 * cos(floor((a + 3.14159) / 1.0472) * 1.9 + 0.6);
	col = mix(col, mix(accent.rgb, vec3(1.0), 0.35) * facet, 1.0 - smoothstep(0.0, 0.006, gem));
	vec2 b = abs(p) - vec2(0.5, 0.72885);
	col += accent.rgb * 1.2 * exp(-abs(max(b.x, b.y) + 0.035) * 130.0);
	vec2 q = b + 0.05;
	float alpha = 1.0 - smoothstep(0.044, 0.05, length(max(q, 0.0)));
	COLOR = vec4(col, alpha * (1.0 - dissolve));
}
