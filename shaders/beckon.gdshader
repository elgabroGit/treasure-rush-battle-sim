// Invito: una luce dorata che gira sul bordo di un pulsante, alone che respira e riflesso che lo attraversa.
// Il riquadro e' piu' grande del pulsante di "margin" per lato; "box" e' la misura del riquadro in pixel.
shader_type canvas_item;
uniform vec2 box = vec2(400.0, 100.0);
uniform float margin = 26.0;
uniform float radius = 9.0;
uniform vec3 tint : source_color = vec3(1.0, 0.77, 0.3);
uniform float strength = 1.0;   // quanto si fa notare: sotto 1 gira piu' piano e brilla meno

void fragment() {
	vec2 p = (UV - 0.5) * box;
	vec2 half_size = box * 0.5 - margin;
	vec2 q = abs(p) - half_size + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;   // distanza dal bordo, negativa dentro
	// Due luci opposte che girano: l'angolo tiene conto della forma allungata
	float a = atan(p.y / half_size.y, p.x / half_size.x) / 6.2831853;
	float run = pow(fract(a * 2.0 - TIME * 0.45 * strength), 5.0);
	float breath = 0.5 + 0.5 * sin(TIME * 2.6);
	float line = smoothstep(3.5, 1.0, abs(d));
	float halo = exp(-max(d, 0.0) / 7.0) * step(0.0, d) * smoothstep(margin, margin * 0.4, d);
	// Riflesso obliquo, ogni tre secondi circa
	float sweep = fract(TIME * 0.32) * 2.4 - 0.7;
	float glint = smoothstep(0.09, 0.0, abs(UV.x + (UV.y - 0.5) * 0.12 - sweep)) * step(d, 0.0);
	float light = line * (0.45 + 0.25 * breath + run) + halo * (0.18 + 0.27 * breath + run * 0.6) + glint * 0.28;
	COLOR = vec4(mix(tint, mix(tint, vec3(1.0), 0.8), clamp(run * line + glint * 0.5, 0.0, 1.0)), clamp(light * strength, 0.0, 1.0));
}
