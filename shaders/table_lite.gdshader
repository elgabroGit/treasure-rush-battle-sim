// Tavolo senza esagoni ne' impulsi, al posto di table quando "Sfondo animato" e' spento. Stessi parametri.
shader_type canvas_item;
uniform vec2 size = vec2(1180.0, 660.0);
uniform vec4 low : source_color = vec4(0.16, 0.85, 1.0, 1.0);
uniform vec4 high : source_color = vec4(1.0, 0.25, 0.62, 1.0);

void fragment() {
	vec2 p = abs((UV - 0.5) * size);
	vec2 b = p - size * 0.5;
	float d = max(max(b.x, b.y), (p.x + p.y - (size.x + size.y) * 0.5 + 60.0) * 0.7071);
	float inside = 1.0 - smoothstep(-2.0, 0.0, d);
	float border = 1.0 - smoothstep(2.0, 5.0, abs(d + 5.0));
	vec3 tint = mix(high.rgb, low.rgb, UV.y);
	COLOR = vec4(vec3(0.025, 0.028, 0.075) + tint * border * 0.9, inside * (0.62 + border * 0.38));
}
