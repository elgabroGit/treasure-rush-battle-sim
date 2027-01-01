// I premi: una stella d'oro sfaccettata, oppure (dark) una stella nera che fuma. Il riquadro e' piu' grande
// della stella, per lasciare posto al bagliore e al fumo. Con "earned" a zero ne resta solo la sagoma.
shader_type canvas_item;
uniform float dark = 0.0;
uniform float earned = 1.0;
uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.3 + noise(p * 4.3 + 1.7) * 0.15; }

// Distanza dal bordo di una stella a cinque punte, negativa dentro.
float star(vec2 p, float r, float rf) {
	const vec2 k1 = vec2(0.809016994, -0.587785252);
	const vec2 k2 = vec2(-0.809016994, -0.587785252);
	p.x = abs(p.x);
	p -= 2.0 * max(dot(k1, p), 0.0) * k1;
	p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x);
	p.y -= r;
	vec2 ba = rf * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

void fragment() {
	float t = TIME + seed;
	vec2 p = (UV - vec2(0.5, 0.54)) * 2.0;
	p.y = -p.y;
	float d = star(p, 0.66, 0.46);
	float aa = fwidth(d) + 0.004;
	float inside = smoothstep(aa, -aa, d);
	float rim = smoothstep(0.075, 0.03, abs(d + 0.035)) * inside;
	// Ogni punta ha una faccia in luce e una in ombra
	float a = atan(p.x, p.y) / 6.2831853 * 10.0;
	float facet = mod(floor(a + 10.0), 2.0);
	vec3 col;
	float alpha;
	if (dark < 0.5) {
		col = mix(vec3(0.80, 0.42, 0.09), vec3(1.0, 0.82, 0.34), 0.5 + 0.5 * p.y + (facet - 0.5) * 0.45);
		col = mix(col, vec3(1.0, 0.95, 0.72), rim * 0.8);
		float sweep = p.x + p.y * 0.5 - (fract(t * 0.24) * 4.4 - 2.2);
		col += vec3(1.0, 0.96, 0.85) * exp(-sweep * sweep * 55.0) * 0.9;
		float halo = exp(-max(d, 0.0) * 8.5) * (0.42 + 0.12 * sin(t * 2.1));
		vec2 s = p - vec2(0.36, 0.34);
		float glint = max(0.0, 1.0 - 7.0 * abs(s.x) * (1.0 + 30.0 * abs(s.y))) + max(0.0, 1.0 - 7.0 * abs(s.y) * (1.0 + 30.0 * abs(s.x)));
		glint *= smoothstep(0.55, 0.0, length(s)) * pow(0.5 + 0.5 * sin(t * 1.7), 6.0);
		col = mix(vec3(1.0, 0.72, 0.25), col, inside) + glint * 0.7;
		alpha = max(max(inside, halo * (1.0 - inside)), glint * 0.8);
	} else {
		// Il fumo sale dalla stella e si sfilaccia
		vec2 q = vec2(p.x * 2.6, p.y * 1.9 - t * 0.55);
		float warp = fbm(q + vec2(0.0, 3.0)) - 0.5;
		float up = max(p.y + 0.1, 0.0);
		float body = star(vec2(p.x + warp * (0.25 + 0.7 * up), p.y * 0.8 - 0.08), 0.66, 0.5);
		float smoke = smoothstep(0.34, -0.06, body) * smoothstep(0.3, 0.72, fbm(q * 1.5 + warp * 2.0) + 0.16);
		smoke *= smoothstep(1.08, 0.5, p.y) * smoothstep(-0.75, -0.1, p.y);
		col = mix(vec3(0.015, 0.01, 0.03), vec3(0.11, 0.07, 0.17), 0.3 + 0.35 * p.y + (facet - 0.5) * 0.5);
		float pulse = 0.82 + 0.18 * sin(t * 1.6);
		float w = max(0.03, fwidth(d) * 2.4);   // in piccolo il bordo resta di un paio di pixel
		float edge = smoothstep(w, w * 0.3, abs(d + w * 0.45)) * inside;
		col += vec3(0.55, 0.25, 0.95) * edge * pulse + vec3(0.10, 0.05, 0.16) * rim;
		col += vec3(0.35, 0.12, 0.6) * smoothstep(0.55, 0.8, fbm(q * 1.2)) * inside * 0.5;
		vec3 haze = mix(vec3(0.07, 0.04, 0.11), vec3(0.46, 0.34, 0.66), smoke * 0.6 + warp * 0.5);
		float halo = exp(-max(d, 0.0) * 9.0) * 0.5 * pulse;
		col = mix(mix(vec3(0.42, 0.18, 0.75), haze, smoke), col, inside);
		alpha = max(inside, max(smoke * 0.85, halo) * (1.0 - inside));
	}
	if (earned < 0.5) {
		col = vec3(0.35, 0.4, 0.6) * (0.25 + rim);
		alpha = inside * 0.6;
	}
	vec2 e = smoothstep(vec2(0.0), vec2(0.07), UV) * smoothstep(vec2(0.0), vec2(0.07), 1.0 - UV);
	COLOR = vec4(col, alpha * e.x * e.y);
}
