// Portale dell'Officina: i Frammenti ci entrano quando si sbriciola e ne escono quando si crea.
shader_type canvas_item;
uniform float open = 0.0;      // 0 chiuso, 1 aperto
uniform float way = 1.0;       // 1 risucchia, -1 butta fuori
uniform vec4 tint : source_color = vec4(0.4, 0.8, 1.0, 1.0);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float fade = 1.0 - smoothstep(0.82, 1.0, length(p));
	p.y *= 1.12;
	float r = length(p) / max(open, 0.001);
	float a = atan(p.y, p.x);
	float rim = 0.62 + 0.03 * sin(a * 5.0 + TIME * 3.0) + 0.02 * sin(a * 9.0 - TIME * 5.0);
	float inside = 1.0 - smoothstep(rim - 0.1, rim, r);
	float depth = log(r + 0.04);
	float arms = 0.5 + 0.5 * sin(a * 3.0 + depth * 5.0 + way * TIME * 7.0);
	float thin = 0.5 + 0.5 * sin(a * 7.0 + depth * 9.0 + way * TIME * 11.0);
	vec3 col = vec3(0.015, 0.0, 0.06) + tint.rgb * (pow(arms, 2.5) * 0.85 + pow(thin, 6.0) * 0.5) * smoothstep(0.03, 0.55, r);
	col += mix(tint.rgb, vec3(1.0), 0.6) * exp(-r * 11.0);
	float ring = exp(-pow((r - rim) / 0.045, 2.0));
	float halo = exp(-max(r - rim, 0.0) * 6.0) * 0.55;
	col = col * inside + mix(tint.rgb, vec3(1.0), 0.55) * ring * 1.4 + tint.rgb * halo * (1.0 - inside);
	COLOR = vec4(col, clamp(inside * 0.96 + ring + halo, 0.0, 1.0) * fade * smoothstep(0.0, 0.12, open));
}
