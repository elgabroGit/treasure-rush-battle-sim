// Scudo delle Carte Vuoto: cupola di esagoni.
shader_type canvas_item;
render_mode blend_add;
uniform float t = 0.0;

float hex_edge(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 hc = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - hc.xy * s, p - (hc.zw + 0.5) * s);
	vec2 q = abs(dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw);
	return 0.5 - max(dot(q, s * 0.5), q.x);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0; float r = length(p);
	float line = 1.0 - smoothstep(0.0, 0.09, hex_edge(p * 5.0));
	float hit = exp(-pow((r - t * 1.1) / 0.22, 2.0));
	float rim = exp(-abs(r - 0.9) * 22.0);
	float inside = 1.0 - smoothstep(0.88, 0.94, r);
	float fade = 1.0 - t * t;
	COLOR = vec4(vec3(0.72, 0.6, 1.0) * (line * inside * (0.25 + hit * 1.4) + rim) * fade, 1.0);
}
