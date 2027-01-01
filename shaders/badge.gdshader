// Medaglia di un premio della Scalata: un disco di metallo con un simbolo. Il metallo dice quanto e' difficile,
// il colore e il simbolo che cosa premia.
shader_type canvas_item;
uniform int icon = 0;         // 0 carte, 1 raccolta completa, 2 bustina, 3 Token, 4 Frammenti, 5 vittorie, 6 fulmine
uniform int tier = 0;         // 0 bronzo, 1 argento, 2 oro, 3 platino, 4 viola e oro, con i raggi
uniform float earned = 1.0;
uniform float seed = 0.0;

float cover(float d) { float a = fwidth(d) + 0.003; return smoothstep(a, -a, d); }
mat2 turn(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }
float box(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
float diamond(vec2 p, vec2 r) { p = abs(p) / r; return (p.x + p.y - 1.0) * min(r.x, r.y) * 0.72; }
float segment(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, e = b - a; return length(q - e * clamp(dot(q, e) / dot(e, e), 0.0, 1.0)); }
float tri(vec2 p, vec2 a, vec2 b, vec2 c) {
	vec2 e0 = b - a, e1 = c - b, e2 = a - c, v0 = p - a, v1 = p - b, v2 = p - c;
	float s = sign(e0.x * e2.y - e0.y * e2.x);
	float d = min(min(segment(p, a, b), segment(p, b, c)), segment(p, c, a));
	float k = min(min(s * (v0.x * e0.y - v0.y * e0.x), s * (v1.x * e1.y - v1.y * e1.x)), s * (v2.x * e2.y - v2.y * e2.x));
	return k > 0.0 ? -d : d;
}

// Mette una figura sopra il resto: bordo scuro, poi il colore.
void put(inout vec3 col, float d, vec3 c, vec3 edge) { col = mix(col, edge, cover(d - 0.03)); col = mix(col, c, cover(d)); }

void fragment() {
	float t = TIME + seed;
	vec2 p = (UV - 0.5) * 2.0;
	p.y = -p.y;
	vec3 dark = vec3(0.30, 0.13, 0.05), mid = vec3(0.78, 0.42, 0.18), light = vec3(1.0, 0.78, 0.52);
	if (tier == 1) { dark = vec3(0.20, 0.24, 0.33); mid = vec3(0.62, 0.69, 0.80); light = vec3(0.97, 0.99, 1.0); }
	if (tier == 2) { dark = vec3(0.42, 0.20, 0.03); mid = vec3(0.98, 0.68, 0.16); light = vec3(1.0, 0.95, 0.65); }
	if (tier == 3) { dark = vec3(0.03, 0.25, 0.31); mid = vec3(0.30, 0.80, 0.84); light = vec3(0.88, 1.0, 1.0); }
	if (tier == 4) { dark = vec3(0.36, 0.10, 0.45); mid = vec3(0.80, 0.42, 1.0); light = vec3(1.0, 0.88, 0.62); }
	vec3 tint = vec3(0.25, 0.55, 1.0);
	if (icon == 1) { tint = vec3(0.30, 0.90, 0.55); }
	if (icon == 2) { tint = vec3(1.0, 0.45, 0.30); }
	if (icon == 3) { tint = vec3(1.0, 0.30, 0.50); }
	if (icon == 4) { tint = vec3(0.35, 0.90, 1.0); }
	if (icon == 5) { tint = vec3(1.0, 0.72, 0.22); }
	if (icon == 6) { tint = vec3(0.95, 0.90, 0.35); }

	float r = length(p), a = atan(p.x, p.y);
	// Bordo a smerli: piu' fitto salendo
	float d = r - 0.74 - 0.022 * cos(a * float(10 + tier * 2));
	float inside = cover(d);
	vec3 col = mix(mid, tint, 0.4);
	float alpha = exp(-max(d, 0.0) * 9.0) * (0.14 + 0.08 * float(tier)) * (0.9 + 0.1 * sin(t * 1.9));
	if (tier == 4) { alpha *= 0.7 + 0.9 * pow(0.5 + 0.5 * cos(a * 12.0 + t * 0.7), 2.0); }
	alpha *= smoothstep(1.0, 0.8, r);

	vec3 metal = mix(dark, light, clamp(0.5 + p.y * 0.55 - p.x * 0.18, 0.0, 1.0));
	metal = mix(metal, mid, 0.3);
	metal = mix(metal, dark * 0.4, smoothstep(-0.03, -0.004, d));
	vec3 field = mix(tint * 0.13, tint * 0.42, clamp(0.5 + p.y * 0.6, 0.0, 1.0)) + tint * 0.25 * exp(-r * r * 5.0);
	vec3 m = mix(field, metal, cover(0.60 - r));
	m = mix(m, light, smoothstep(0.018, 0.0, abs(r - 0.60)) * 0.8);

	vec3 edge = tint * 0.10, face = mix(tint, vec3(1.0), 0.55) * (0.78 + 0.35 * p.y), pale = mix(tint, vec3(1.0), 0.85);
	if (icon == 0) {
		put(m, box(turn(0.28) * (p - vec2(0.12, 0.0)), vec2(0.18, 0.27), 0.04), face * 0.62, edge);
		put(m, box(turn(-0.16) * (p + vec2(0.10, 0.02)), vec2(0.19, 0.28), 0.04), face, edge);
		put(m, diamond(turn(-0.16) * (p + vec2(0.10, 0.02)), vec2(0.09, 0.13)), tint * 0.6, tint * 0.6);
	} else if (icon == 1) {
		for (int i = -1; i <= 1; i++) {
			vec2 q = turn(float(i) * 0.42) * (p + vec2(0.0, 0.38));
			put(m, box(q - vec2(0.0, 0.46), vec2(0.145, 0.235), 0.035), face * (i == 1 ? 1.0 : (i == 0 ? 0.82 : 0.64)), edge);
		}
		put(m, min(segment(p, vec2(-0.16, -0.24), vec2(-0.04, -0.36)), segment(p, vec2(-0.04, -0.36), vec2(0.22, -0.10))) - 0.05, vec3(1.0), edge);
	} else if (icon == 2) {
		float teeth = 0.03 * abs(fract(p.x * 9.0) - 0.5) * 2.0;
		put(m, max(abs(p.x) - 0.25, abs(p.y) - 0.37 + teeth), face, edge);
		m = mix(m, edge * 3.0, cover(abs(abs(p.y) - 0.26) - 0.010) * cover(abs(p.x) - 0.25));
		put(m, diamond(p, vec2(0.13, 0.17)), pale, tint * 0.5);
	} else if (icon == 3) {
		float g = diamond(p, vec2(0.34, 0.42));
		put(m, g, tint * (0.55 + (p.x > 0.0 ? 0.25 : 0.0) + (p.y > 0.0 ? 0.4 : 0.0)), edge);
		m = mix(m, pale, smoothstep(0.018, 0.0, abs(diamond(p, vec2(0.18, 0.23)))) * 0.7);
	} else if (icon == 4) {
		put(m, tri(p, vec2(-0.36, -0.20), vec2(-0.12, 0.36), vec2(-0.02, -0.14)), face, edge);
		put(m, tri(p, vec2(0.05, -0.02), vec2(0.20, 0.34), vec2(0.37, 0.04)), face * 0.8, edge);
		put(m, tri(p, vec2(0.00, -0.38), vec2(0.12, -0.10), vec2(0.32, -0.28)), face * 0.65, edge);
	} else if (icon == 5) {
		for (int i = -1; i <= 1; i += 2) {
			vec2 q = vec2(p.x * float(i), p.y);
			float blade = segment(q, vec2(-0.20, -0.20), vec2(0.30, 0.34)) - 0.05;
			float guard = segment(q, vec2(-0.28, -0.06), vec2(-0.06, -0.28)) - 0.04;
			float grip = segment(q, vec2(-0.20, -0.20), vec2(-0.32, -0.33)) - 0.045;
			put(m, blade, i < 0 ? vec3(0.72, 0.78, 0.9) : vec3(0.95, 0.98, 1.0), edge);
			put(m, min(guard, grip), face * 0.9, edge);
		}
	} else {
		float b = min(tri(p, vec2(0.14, 0.44), vec2(-0.26, -0.06), vec2(0.06, -0.02)), tri(p, vec2(-0.14, -0.44), vec2(0.26, 0.08), vec2(-0.06, 0.02)));
		put(m, b, mix(vec3(1.0, 0.75, 0.15), vec3(1.0, 1.0, 0.75), clamp(0.5 + p.y, 0.0, 1.0)) * (1.0 + 0.35 * pow(0.5 + 0.5 * sin(t * 3.1), 10.0)), edge);
	}
	float sweep = p.x + p.y * 0.6 - (fract(t * 0.17) * 6.0 - 3.0);
	m += light * exp(-sweep * sweep * 55.0) * 0.5;
	col = mix(col, m, inside);
	alpha = max(alpha, inside);
	if (earned < 0.5) {
		col = vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(0.30, 0.34, 0.48);
		alpha = inside * 0.75;
	}
	COLOR = vec4(col, alpha);
}
