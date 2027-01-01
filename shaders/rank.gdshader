// Stemma dei rank della Scalata: uno scudo di metallo con una gemma. Salendo di divisione cambia metallo e gli crescono
// le ali, una piuma per lato alla volta; Maestro ha anche la corona. Sotto, da una a tre gemme: il sotto rank.
shader_type canvas_item;
uniform int division = 0;      // 0 Bronzo ... 4 Maestro
uniform int grade = 1;         // 1, 2 o 3; 0 tutte spente
uniform float seed = 0.0;
uniform float earned = 1.0;   // 0: non ancora raggiunto, resta di pietra scura

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float cover(float d) { float a = fwidth(d) + 0.003; return smoothstep(a, -a, d); }

// Scudo con il bordo alto dritto e la punta in basso. Negativo dentro.
float shield(vec2 p, float r) {
	p /= r;
	float x = abs(p.x);
	float side = p.y > 0.0 ? x - 0.78 : x - 0.78 * sqrt(max(0.0, 1.0 - pow(-p.y / 1.12, 1.9)));
	float top = p.y - 0.82 + 0.13 * sin(x * 4.0);
	return max(max(side, top), -p.y - 1.12) * r * 0.8;
}
float diamond(vec2 p, vec2 r) { p = abs(p) / r; return (p.x + p.y - 1.0) * min(r.x, r.y) * 0.72; }

// Una piuma: lama curva che parte dal fianco dello scudo.
float feather(vec2 p, float a, float len) {
	p -= vec2(0.34, 0.0);
	p = vec2(p.x * cos(a) + p.y * sin(a), -p.x * sin(a) + p.y * cos(a));
	float x = clamp(p.x / len, 0.0, 1.0);
	p.y -= 0.10 * x * x;
	float w = 0.105 * sqrt(x + 0.05) * (1.0 - x * x);
	return max(abs(p.y) - w, max(-p.x, p.x - len)) * 0.8;
}

void fragment() {
	float t = TIME + seed;
	vec2 p = (UV - 0.5) * 2.0;
	p.y = -p.y;
	vec3 dark = vec3(0.30, 0.13, 0.05), mid = vec3(0.78, 0.42, 0.18), light = vec3(1.0, 0.78, 0.52), gem = vec3(1.0, 0.45, 0.15);
	if (division == 1) { dark = vec3(0.20, 0.24, 0.33); mid = vec3(0.62, 0.69, 0.80); light = vec3(0.97, 0.99, 1.0); gem = vec3(0.25, 0.65, 1.0); }
	if (division == 2) { dark = vec3(0.42, 0.20, 0.03); mid = vec3(0.98, 0.68, 0.16); light = vec3(1.0, 0.95, 0.65); gem = vec3(1.0, 0.25, 0.22); }
	if (division == 3) { dark = vec3(0.03, 0.25, 0.31); mid = vec3(0.30, 0.80, 0.84); light = vec3(0.88, 1.0, 1.0); gem = vec3(0.25, 1.0, 0.72); }
	if (division == 4) { dark = vec3(0.17, 0.04, 0.33); mid = vec3(0.58, 0.28, 0.95); light = vec3(1.0, 0.84, 1.0); gem = vec3(1.0, 0.76, 0.25); }
	vec2 c = p - vec2(0.0, 0.08);
	float d = shield(c, 0.60);
	vec3 col = vec3(0.0);
	float alpha = 0.0;

	// Bagliore dietro, sempre piu' forte
	float power = 0.10 + 0.09 * float(division);
	float halo = exp(-max(d, 0.0) * 5.0) * power * (0.9 + 0.1 * sin(t * 1.8));
	if (division == 4) { halo *= 0.75 + 0.9 * noise(vec2(atan(p.x, p.y) * 4.0, length(p) * 3.0 - t * 0.9)); }
	col = mix(mid, gem, 0.35);
	alpha = halo * smoothstep(1.0, 0.45, length(p));   // si spegne prima del bordo del riquadro

	// Ali
	vec2 w = vec2(abs(c.x), c.y);
	for (int i = division - 1; i >= 0; i--) {
		float f = feather(w - vec2(0.0, 0.16 - 0.17 * float(i)), 0.62 - 0.27 * float(i), 0.60 - 0.07 * float(i));
		float in_f = cover(f);
		vec3 fc = mix(dark, light, clamp(0.25 + (w.x - 0.3) * 1.1 + w.y * 0.35, 0.0, 1.0));
		fc = mix(fc, dark * 0.5, smoothstep(-0.022, -0.004, f));
		col = mix(col, fc, in_f);
		alpha = max(alpha, in_f);
	}
	// Corona di Maestro
	if (division == 4) {
		vec2 q = c - vec2(0.0, 0.53);
		float spikes = 0.15 + 0.13 * abs(fract(q.x * 3.4 + 0.5) - 0.5) * 2.0;
		float cr = max(max(abs(q.x) - 0.30 - q.y * 0.25, q.y - 0.30 + spikes * 0.7), -q.y) * 0.8;
		float in_c = cover(cr);
		vec3 cc = mix(vec3(0.75, 0.42, 0.06), vec3(1.0, 0.93, 0.6), clamp(q.y * 3.6 + 0.15 * sin(q.x * 20.0), 0.0, 1.0));
		col = mix(col, mix(cc, vec3(0.3, 0.14, 0.0), smoothstep(-0.02, -0.004, cr)), in_c);
		alpha = max(alpha, in_c);
	}
	// Scudo: bordo di metallo e campo scuro
	float inside = cover(d);
	float facet = c.x > 0.0 ? 0.12 : -0.06;
	vec3 metal = mix(dark, light, clamp(0.45 + c.y * 0.55 + facet, 0.0, 1.0));
	metal = mix(metal, mid, 0.35);
	float field = smoothstep(-0.075, -0.088, d);
	vec3 body = mix(dark * 0.28, dark * 1.25, clamp(0.5 + c.y * 0.6 + facet, 0.0, 1.0)) + gem * 0.22 * exp(-dot(c, c) * 9.0);
	vec3 sh = mix(metal, body, field);
	sh = mix(sh, light, smoothstep(0.012, 0.0, abs(d + 0.078)) * 0.8);
	sh = mix(sh, dark * 0.35, smoothstep(-0.018, -0.002, d));
	// Gemma al centro
	vec2 g = c - vec2(0.0, 0.06);
	float gd = diamond(g, vec2(0.215, 0.285));
	float cut = (g.x > 0.0 ? 0.25 : 0.0) + (g.y > 0.0 ? 0.35 : 0.0);
	vec3 jewel = gem * (0.45 + cut) + vec3(1.0) * smoothstep(0.02, 0.0, abs(diamond(g, vec2(0.11, 0.145)))) * 0.35;
	jewel += vec3(1.0) * pow(0.5 + 0.5 * sin(t * 1.5), 8.0) * exp(-dot(g - vec2(-0.05, 0.1), g - vec2(-0.05, 0.1)) * 120.0);
	sh = mix(sh, mix(light, jewel, smoothstep(-0.008, -0.02, gd)), cover(gd));
	// Lampo che attraversa lo scudo
	float sweep = c.x + c.y * 0.6 - (fract(t * 0.2) * 5.0 - 2.5);
	sh += light * exp(-sweep * sweep * 60.0) * 0.55;
	col = mix(col, sh, inside);
	alpha = max(alpha, inside);
	// Gemme del sotto rank
	for (int i = 0; i < 3; i++) {
		vec2 q = p - vec2((float(i) - 1.0) * 0.27, -0.80 + 0.05 * abs(float(i) - 1.0));
		float pd = diamond(q, vec2(0.105, 0.125));
		float in_p = cover(pd);
		bool lit = i < grade;
		vec3 pc = lit ? gem * (0.7 + (q.y > 0.0 ? 0.5 : 0.0)) + 0.12 : vec3(0.05, 0.05, 0.10);
		col = mix(col, mix(lit ? light : dark, pc, smoothstep(-0.008, -0.022, pd)), in_p);
		alpha = max(alpha, in_p * (lit ? 1.0 : 0.8));
	}
	vec2 e = smoothstep(vec2(0.0), vec2(0.06), UV) * smoothstep(vec2(0.0), vec2(0.06), 1.0 - UV);
	col = mix(vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(0.30, 0.33, 0.45), col, earned);
	alpha *= mix(smoothstep(0.3, 0.9, alpha) * 0.8, 1.0, earned);
	COLOR = vec4(col, alpha * e.x * e.y);
}
