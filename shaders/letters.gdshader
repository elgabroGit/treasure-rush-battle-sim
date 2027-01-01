// Scritte della Scalata: metallo del colore scelto, piu' chiaro in alto, con un riflesso che passa ogni tanto.
// "rainbow" fa scorrere i colori, per le carte Segrete. Il contorno scuro della scritta resta scuro.
shader_type canvas_item;
uniform vec2 box = vec2(400.0, 60.0);
uniform vec3 tint : source_color = vec3(1.0, 0.77, 0.3);
uniform float rainbow = 0.0;
uniform float seed = 0.0;
varying vec2 local;

void vertex() { local = VERTEX; }
void fragment() {
	float ink = smoothstep(0.2, 0.7, max(COLOR.r, max(COLOR.g, COLOR.b)));
	float y = clamp(local.y / box.y, 0.0, 1.0);
	vec3 base = mix(tint, 0.62 + 0.38 * cos(6.2831853 * (vec3(0.0, 0.33, 0.67) + local.x / 260.0 - TIME * 0.25)), rainbow);
	vec3 col = mix(mix(base, vec3(1.0), 0.72), base * 0.72, smoothstep(0.28, 0.8, y));
	float s = (local.x + local.y * 0.6) / 620.0 - fract(TIME * 0.17 + seed) * 5.0 + 0.5;
	col += vec3(1.0) * exp(-pow(s / 0.045, 2.0)) * 0.75;
	COLOR = vec4(mix(COLOR.rgb, col, ink), COLOR.a);
}
