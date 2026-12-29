// Titolo dell'avvio: compare con una lama di luce, passa da blu a viola con l'onda e infine diventa
// oro. Con gold = 1 e' uguale a "title".
shader_type canvas_item;
uniform float zoom = 1.0;       // quanto e' piu' grande del titolo del menu
uniform float reveal = 0.0;
uniform float wave = -0.4;
uniform float gold = 0.0;
varying vec2 local;

void vertex() { local = VERTEX / zoom; }
void fragment() {
	float y = clamp(local.y / 150.0, 0.0, 1.0);
	float g = smoothstep(0.2, 0.85, y);
	vec3 blue = mix(vec3(0.80, 0.96, 1.0), vec3(0.08, 0.36, 1.0), g);
	vec3 violet = mix(vec3(0.97, 0.84, 1.0), vec3(0.52, 0.16, 0.98), g);
	float dist = length(local - vec2(360.0, 75.0)) * zoom / 1080.0;
	vec3 col = mix(blue, violet, 1.0 - smoothstep(wave - 0.3, wave, dist));
	col += vec3(0.7, 0.6, 1.0) * exp(-pow((dist - wave + 0.1) / 0.07, 2.0));
	vec3 metal = mix(vec3(1.0, 0.93, 0.66), vec3(0.86, 0.45, 0.12), g);
	float s = local.x / 700.0 + y * 0.25 - fract(TIME * 0.22) * 2.2 + 0.4;
	metal += vec3(1.0) * exp(-pow(s / 0.05, 2.0)) * 0.8;
	col = mix(col, metal, gold);
	float edge = reveal * 1.45 - local.x / 720.0 - y * 0.15;   // positivo: gia' scoperto
	col += vec3(0.8, 0.95, 1.0) * exp(-max(edge, 0.0) * 9.0) * 1.5 * (1.0 - gold);
	COLOR = vec4(col, COLOR.a * smoothstep(0.0, 0.06, edge));
}
