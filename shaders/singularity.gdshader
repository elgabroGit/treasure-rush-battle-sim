// Il premio "The Winner Takes it All": il buco nero dell'attacco cosmico (cosmic.gdshader), sempre acceso e con i
// colori dell'arcobaleno. Non legge lo schermo, quindi sta su qualunque sfondo. Con "earned" a zero resta la sagoma.
shader_type canvas_item;
uniform float earned = 1.0;
uniform float seed = 0.0;
const float HOLE = 0.25;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.3 + noise(p * 4.3 + 1.7) * 0.15; }
mat2 rot(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }
vec3 rainbow(float h) { return clamp(abs(fract(h + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0) * 0.88 + 0.12; }

void fragment() {
	float t = mod(TIME, 1000.0) + seed;
	vec2 p = (UV - 0.5) * 2.0;
	float r = max(length(p), 0.0001);
	float px = fwidth(r);   // in piccolo i bordi restano larghi almeno un pixel
	float a = atan(p.y, p.x) / 6.2831853;
	float lr = log(r);
	vec3 col = vec3(0.0);

	// Luce risucchiata a spirale
	vec2 sp = rot(lr * 2.2 + t * 0.9) * (p / r);
	float flow = fbm(sp * 3.0 + vec2(lr * 2.2 + t * 1.3));
	float fade = smoothstep(1.0, 0.45, r);
	col += rainbow(a + lr * 0.35 - t * 0.1) * (pow(flow, 2.5) * 2.3 + 0.16) * exp(-r * 1.3) * fade;

	// Disco inclinato: ogni giro contiene tutto l'arcobaleno, che scorre
	vec2 dp = rot(-0.32) * p * vec2(1.0, 3.2);
	float dr = length(dp) / HOLE;
	float da = atan(dp.y, dp.x);
	float ring = smoothstep(0.9, 1.3, dr) * (1.0 - smoothstep(2.1, 3.7, dr));
	float grain = 0.5 + 0.9 * fbm(rot(t * 1.6 + dr * 1.5) * vec2(cos(da), sin(da)) * 3.0 + dr * 2.0);
	vec3 disk = mix(rainbow(da / 6.2831853 + dr * 0.16 - t * 0.16), vec3(1.0), smoothstep(1.7, 1.05, dr) * 0.55);
	disk *= ring * grain * (0.95 + 0.35 * cos(da + 0.4)) * 1.5;

	// Orizzonte degli eventi: il disco passa dietro in alto e davanti in basso
	float w = max(0.012, px);
	float inside = 1.0 - smoothstep(HOLE - w, HOLE + w * 0.3, r);
	col = mix(col, vec3(0.0), inside) + disk * mix(1.0 - inside, 1.0, step(0.0, dp.y));
	float edge = exp(-abs(r - HOLE * 1.07) / max(0.022, px * 1.2));
	col += mix(rainbow(a - t * 0.22), vec3(1.0), 0.45) * edge * (1.15 + 0.2 * sin(t * 1.9));

	float light = max(col.r, max(col.g, col.b));
	float alpha = max(clamp(light, 0.0, 1.0), inside);
	col /= max(alpha, 0.001);
	if (earned < 0.5) {
		col = mix(vec3(0.35, 0.4, 0.6) * 0.75, vec3(0.03, 0.035, 0.07), inside * (1.0 - step(0.0, dp.y) * ring));
		alpha = max(max(inside, ring * 0.5), edge * 0.6);
	}
	COLOR = vec4(min(col, vec3(1.0)), alpha * smoothstep(1.0, 0.86, r));
}
