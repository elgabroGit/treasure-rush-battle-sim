// Sfondo fermo e leggero, al posto di nebula quando "Sfondo animato" e' spento. Stessi parametri.
shader_type canvas_item;
uniform float mood : hint_range(-1.0, 1.0) = 0.0;
uniform float aspect = 1.7778;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	vec3 violet = mix(vec3(0.30, 0.10, 0.62), mood > 0.0 ? vec3(0.05, 0.34, 0.60) : vec3(0.60, 0.05, 0.22), abs(mood) * 0.7);
	vec3 col = vec3(0.022, 0.02, 0.065);
	col += violet * 0.42 * max(0.0, 1.0 - length(p - vec2(-0.45, 0.2)) * 1.3);
	col += vec3(0.03, 0.20, 0.38) * 0.6 * max(0.0, 1.0 - length(p - vec2(0.5, -0.25)) * 1.4);
	COLOR = vec4(col, 1.0);
}
