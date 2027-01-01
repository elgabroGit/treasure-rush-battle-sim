// Sfondo fermo e leggero, al posto di nebula quando "Sfondo animato" e' spento. Stessi parametri.
shader_type canvas_item;
uniform float mood : hint_range(-1.0, 1.0) = 0.0;
uniform float dark : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 1.7778;
uniform float evil : hint_range(0.0, 1.0) = 0.0;
uniform float rank = 0.0;      // Scalata: 1 colora tutto con i due colori del rank (sky() di ui/awards.gd)
uniform vec3 rank_a : source_color = vec3(0.5);
uniform vec3 rank_b : source_color = vec3(0.3);
uniform float rainbow = 0.0;   // Maestro: i colori scorrono uno dopo l'altro

vec3 hue(float h) { return 0.5 + 0.5 * cos(6.2831853 * (h + vec3(0.0, 0.67, 0.33))); }

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float k = smoothstep(0.0, 0.6, abs(mood)) * (1.0 - 0.45 * rank);
	vec3 first = mix(rank_a, hue(p.x * 0.5 + 0.1), rainbow);
	vec3 second = mix(rank_b, hue(p.x * 0.5 + p.y * 0.3 + 0.35), rainbow);
	float win = mood > 0.0 ? k : 0.0;
	float lose = k - win;
	vec3 violet = mix(mix(mix(vec3(0.30, 0.10, 0.62), first, rank), vec3(0.85, 0.54, 0.14), win), vec3(0.45, 0.01, 0.03), lose);
	vec3 col = mix(vec3(0.022, 0.02, 0.065), vec3(0.016, 0.003, 0.007), lose);
	col += violet * 0.42 * max(0.0, 1.0 - length(p - vec2(-0.45, 0.2)) * 1.3);
	col += mix(mix(mix(vec3(0.03, 0.20, 0.38), second, rank), vec3(0.75, 0.64, 0.42), win), vec3(0.30, 0.0, 0.02), lose) * 0.6 * max(0.0, 1.0 - length(p - vec2(0.5, -0.25)) * 1.4);
	col = mix(col, mix(vec3(0.50, 0.40, 0.62) * dot(col, vec3(0.35, 0.4, 0.25)), col, 0.22) * 0.7, dark);
	col = mix(col, col * vec3(0.38, 0.2, 0.32) + vec3(0.10, 0.0, 0.03) * smoothstep(0.3, 1.0, length(p)), evil);
	COLOR = vec4(col, 1.0);
}
