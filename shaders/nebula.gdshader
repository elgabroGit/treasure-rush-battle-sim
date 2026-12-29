// Sfondo: nebulosa animata con stelle. "mood" vira al rosso se stai perdendo, al ciano se vinci.
shader_type canvas_item;
uniform float mood : hint_range(-1.0, 1.0) = 0.0;
uniform float aspect = 1.7778;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p = p * 2.03 + vec2(17.1, 9.2); a *= 0.5; }
	return v;
}
float stars(vec2 p, float scale, float density) {
	p *= scale; vec2 id = floor(p); float h = hash(id);
	vec2 c = vec2(hash(id + 3.1), hash(id + 7.7)) * 0.7 + 0.15;
	float tw = 0.6 + 0.4 * sin(TIME * (1.0 + h * 3.0) + h * 40.0);
	return step(1.0 - density, h) * (1.0 - smoothstep(0.0, 0.07, length(fract(p) - c))) * tw;
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float t = TIME * 0.02;
	float warp = fbm(p * 2.2 + vec2(t, -t));
	float n = fbm(p * 3.0 + warp * 1.6 + vec2(-t * 1.5, t));
	float m = fbm(p * 1.6 - warp + 5.0);
	vec3 col = vec3(0.022, 0.02, 0.065);
	vec3 violet = mix(vec3(0.30, 0.10, 0.62), mood > 0.0 ? vec3(0.05, 0.34, 0.60) : vec3(0.60, 0.05, 0.22), abs(mood) * 0.7);
	col += violet * pow(n, 2.2) * 1.15;
	col += vec3(0.03, 0.26, 0.48) * pow(m, 2.8) * 1.2;
	col += vec3(0.85, 0.35, 0.75) * pow(max(n * m * 2.0 - 0.45, 0.0), 2.0);
	col += vec3(0.8, 0.88, 1.0) * (stars(p + t * 0.15, 28.0, 0.12) * 0.8 + stars(p + t * 0.3, 14.0, 0.08));
	col *= 1.0 - smoothstep(0.35, 1.15, length(p)) * 0.8;
	COLOR = vec4(col, 1.0);
}
