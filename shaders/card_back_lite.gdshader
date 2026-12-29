// Dorso fermo, al posto di card_back quando "Riflessi sulle carte" e' spento. Stessi parametri.
shader_type canvas_item;
uniform vec4 accent : source_color = vec4(0.55, 0.35, 1.0, 1.0);
uniform float dissolve = 0.0;

float hexd(vec2 p, float r) { p = abs(p); return max(p.x * 0.866 + p.y * 0.5, p.y) - r; }
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, 1.4577);
	vec3 col = mix(vec3(0.05, 0.04, 0.14), vec3(0.11, 0.07, 0.27), 1.0 - length(p));
	col += accent.rgb * 0.7 * (1.0 - smoothstep(0.006, 0.014, abs(hexd(p, 0.27))));
	col = mix(col, mix(accent.rgb, vec3(1.0), 0.25), 1.0 - smoothstep(0.0, 0.006, hexd(p, 0.095)));
	vec2 b = abs(p) - vec2(0.5, 0.72885);
	col += accent.rgb * (1.0 - smoothstep(0.008, 0.016, abs(max(b.x, b.y) + 0.035)));
	COLOR = vec4(col, (1.0 - smoothstep(0.044, 0.05, length(max(b + 0.05, 0.0)))) * (1.0 - dissolve));
}
