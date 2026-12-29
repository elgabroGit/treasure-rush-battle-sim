// Tavolo: griglia esagonale incisa, percorsa da un impulso che parte dal centro.
shader_type canvas_item;
uniform vec2 size = vec2(1180.0, 660.0);
uniform vec4 low : source_color = vec4(0.16, 0.85, 1.0, 1.0);
uniform vec4 high : source_color = vec4(1.0, 0.25, 0.62, 1.0);

float hex_edge(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 hc = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - hc.xy * s, p - (hc.zw + 0.5) * s);
	vec2 q = abs(dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw);
	return 0.5 - max(dot(q, s * 0.5), q.x);
}
void fragment() {
	vec2 p = (UV - 0.5) * size;
	vec2 b = abs(p) - size * 0.5;
	float cut = (abs(p.x) + abs(p.y)) - (size.x + size.y) * 0.5 + 60.0;
	float d = max(max(b.x, b.y), cut * 0.7071);
	float inside = 1.0 - smoothstep(-2.0, 0.0, d);
	float line = 1.0 - smoothstep(0.0, 0.045, hex_edge(p / 46.0));
	float r = length(p * vec2(0.75, 1.0));
	float pulse = exp(-pow((r - fract(TIME * 0.14) * 900.0) / 55.0, 2.0));
	vec3 tint = mix(high.rgb, low.rgb, smoothstep(0.25, 0.75, UV.y));
	float border = exp(-abs(d + 5.0) * 0.45);
	vec3 col = vec3(0.025, 0.028, 0.075) + tint * (line * (0.10 + 0.55 * pulse) + border * 0.9);
	COLOR = vec4(col, inside * clamp(0.62 + border + line * pulse * 0.4, 0.0, 1.0));
}
