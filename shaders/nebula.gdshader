// Sfondo: nebulosa animata con stelle. "mood": rosso cupo che pulsa se stai perdendo, oro e luce se vinci.
// Con mood, dark, evil e rank = 0 e' identico al fondo di "intro".
shader_type canvas_item;
uniform float mood : hint_range(-1.0, 1.0) = 0.0;
uniform float dark : hint_range(0.0, 1.0) = 0.0;   // Storia Segreta: quasi tutto nero, con vene viola
uniform float aspect = 1.7778;
uniform float evil : hint_range(0.0, 1.0) = 0.0;   // una Nera in campo: fumo nero dai bordi e vene rosse che pulsano
uniform float rank = 0.0;      // Scalata: 1 colora tutto con i due colori del rank (sky() di ui/awards.gd)
uniform vec3 rank_a : source_color = vec3(0.5);
uniform vec3 rank_b : source_color = vec3(0.3);
uniform float rainbow = 0.0;   // Maestro: i colori scorrono uno dopo l'altro

vec3 hue(float h) { return 0.5 + 0.5 * cos(6.2831853 * (h + vec3(0.0, 0.67, 0.33))); }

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
	float k = smoothstep(0.0, 0.6, abs(mood)) * (1.0 - 0.45 * rank);   // nella Scalata il colore del rank resta sempre
	float win = mood > 0.0 ? k : 0.0;
	float lose = k - win;
	float beat = pow(0.5 + 0.5 * sin(TIME * 2.4), 2.0);   // un battito lento, ogni 2,6 secondi
	vec3 first = mix(rank_a, hue(n * 1.5 + p.x * 0.35 - TIME * 0.07) * 1.15, rainbow);
	vec3 second = mix(rank_b, hue(m * 1.3 - p.y * 0.5 + TIME * 0.05 + 0.4), rainbow);
	vec3 col = mix(vec3(0.022, 0.02, 0.065), vec3(0.016, 0.003, 0.007), lose);
	vec3 violet = mix(mix(mix(vec3(0.30, 0.10, 0.62), first, rank), vec3(1.05, 0.66, 0.17), win), vec3(0.75, 0.015, 0.04), lose);
	col += violet * pow(n, 2.2) * 1.15;
	col += mix(mix(mix(vec3(0.03, 0.26, 0.48), second, rank), vec3(1.15, 0.98, 0.66), win), vec3(0.16, 0.0, 0.015), lose) * pow(m, 2.8) * 1.2;
	col += mix(mix(mix(vec3(0.85, 0.35, 0.75), first + 0.25, rank), vec3(1.0, 0.9, 0.66), win), vec3(0.8, 0.08, 0.03), lose) * pow(max(n * m * 2.0 - 0.45, 0.0), 2.0);
	// Maestro: nastri di luce, come un'aurora
	float ribbon = pow(1.0 - abs(2.0 * fbm(p * vec2(1.1, 2.4) + vec2(t * 3.0, warp)) - 1.0), 9.0);
	col += hue(p.x * 0.55 + n * 0.8 - TIME * 0.11) * ribbon * 0.42 * rainbow * rank * (1.0 - 0.6 * lose);
	col += vec3(0.8, 0.88, 1.0) * (stars(p + t * 0.15, 28.0, 0.12) * 0.8 + stars(p + t * 0.3, 14.0, 0.08));
	col += vec3(1.0, 0.85, 0.5) * (stars(p - t * 0.4, 21.0, 0.16 * win) + stars(p + t * 0.6, 11.0, 0.12 * win));
	col *= 1.0 - smoothstep(0.35, 1.15, length(p)) * 0.8;
	col *= 1.0 - lose * (0.5 - 0.4 * beat);
	col += vec3(0.62, 0.0, 0.03) * lose * (0.2 + 0.8 * beat) * smoothstep(0.35, 1.05, length(p)) * n * n;
	float light = dot(col, vec3(0.35, 0.4, 0.25));
	float vein = pow(1.0 - abs(2.0 * n - 0.95), 22.0) * (0.5 + 0.5 * sin(TIME * 0.7 + m * 9.0));
	vec3 night = mix(vec3(0.50, 0.40, 0.62) * light, col, 0.22) * 0.62 + vec3(0.34, 0.06, 0.62) * vein * 0.30;
	col = mix(col, night, dark);
	float smoke = smoothstep(0.15, 0.95, length(p) + (n - 0.5) * 1.3);
	float crack = pow(1.0 - abs(2.0 * m - 1.0 + (warp - 0.5) * 0.5), 20.0) * (0.45 + 0.55 * pow(0.5 + 0.5 * sin(TIME * 1.3 + n * 5.0), 2.0));
	vec3 hell = mix(vec3(dot(col, vec3(0.3, 0.45, 0.25))), col, 0.4) * vec3(0.42, 0.26, 0.40) * (1.0 - 0.8 * smoke);
	hell += vec3(0.62, 0.015, 0.09) * crack * 0.75 + vec3(0.09, 0.0, 0.15) * n * n;
	col = mix(col, hell, evil);
	COLOR = vec4(col, 1.0);
}
