// Tracciato del segnalino: due energie che si contendono la sfera centrale.
shader_type canvas_item;
uniform vec2 size = vec2(900.0, 100.0);
uniform float pos : hint_range(-1.0, 1.0) = 0.0;
uniform float goal = 3.0;
uniform float charge = 0.0;
uniform vec4 mine : source_color = vec4(0.16, 0.85, 1.0, 1.0);
uniform vec4 foe : source_color = vec4(1.0, 0.25, 0.62, 1.0);

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float reach = size.x * 0.5 - 50.0;
	float orb = pos * reach;
	float on_line = 1.0 - smoothstep(reach, reach + 3.0, abs(p.x));
	float wave = sin(p.x * 0.045 - TIME * 6.0) * 3.0 + sin(p.x * 0.11 + TIME * 9.0) * 1.6;
	float swell = exp(-abs(p.x - orb) * 0.012);
	float beam = exp(-abs(p.y - wave * swell) * (0.34 - 0.16 * swell));
	// A sinistra della sfera spinge il giocatore, a destra resiste l'avversario.
	vec3 side = p.x < orb ? mine.rgb : foe.rgb;
	vec3 col = side * beam * on_line * 1.1;
	float a = beam * on_line;
	for (float k = -goal; k <= goal; k += 1.0) {
		float x = k / goal * reach;
		float r = abs(k) == goal ? 15.0 : 7.0;
		float d = abs(p.x - x) + abs(p.y);
		float ring = exp(-abs(d - r) * 0.55);
		vec3 tc = k == goal ? mine.rgb : (k == -goal ? foe.rgb : vec3(0.75, 0.75, 1.0));
		col += tc * ring; a += ring;
	}
	vec2 o = p - vec2(orb, 0.0);
	float r = length(o);
	float swirl = 0.5 + 0.5 * sin(atan(o.y, o.x) * 3.0 + r * 0.35 - TIME * 5.0);
	float core = 1.0 - smoothstep(17.0, 20.0, r);
	vec3 gold = mix(vec3(1.0, 0.62, 0.15), vec3(1.0, 0.95, 0.7), swirl);
	col = mix(col, gold, core);
	a = max(a, core);
	float halo = exp(-max(r - 18.0, 0.0) * (0.11 - 0.05 * charge));
	col += vec3(1.0, 0.7, 0.25) * halo * (0.55 + charge); a += halo * 0.6;
	COLOR = vec4(col, clamp(a, 0.0, 1.0));
}
