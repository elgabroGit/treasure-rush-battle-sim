// Attacco cosmico: un buco nero piega lo schermo (t 0-0.55), collassa ed esplode in supernova (0.55-1).
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 center = vec2(0.5);
uniform float t = 0.0;
uniform float aspect = 1.7778;
const float BANG = 0.55;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// Rumore attorno a un cerchio, con n celle: si richiude senza tagli.
float around(float a, float n, float y) {
	float x = (a / 6.2831853 + 0.5) * n; float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f);
	float j = floor(y); float g = fract(y); g = g * g * (3.0 - 2.0 * g);
	float k = mod(i + 1.0, n); i = mod(i, n);
	return mix(mix(hash(vec2(i, j)), hash(vec2(k, j)), f), mix(hash(vec2(i, j + 1.0)), hash(vec2(k, j + 1.0)), f), g);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p = p * 2.03 + 11.3; a *= 0.5; } return v; }
mat2 rot(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }

void fragment() {
	vec2 p = (UV - center) * vec2(aspect, 1.0);
	float r = max(length(p), 0.0001);
	vec2 dir = p / r;
	float grow = smoothstep(0.0, 0.38, t) * (1.0 - smoothstep(BANG - 0.05, BANG, t));
	float e = clamp((t - BANG) / (1.0 - BANG), 0.0, 1.0);
	float boom = step(BANG, t);
	float hole = 0.13 * grow;

	// Lente gravitazionale, poi onda d'urto.
	float pull = hole * hole * 1.5 / r;
	float front = e * 1.9;
	float wave = boom * exp(-pow((r - front) / 0.09, 2.0)) * (1.0 - e);
	vec2 q = rot(pull * 2.2) * p - dir * pull * 0.4 - dir * wave * 0.10;
	vec2 suv = center + q / vec2(aspect, 1.0);
	vec2 ca = dir * (pull * 0.03 + wave * 0.02) / vec2(aspect, 1.0);
	vec2 off = suv - UV;
	vec3 col = vec3(texture(screen, SCREEN_UV + off - ca).r, texture(screen, SCREEN_UV + off).g, texture(screen, SCREEN_UV + off + ca).b);
	col *= 1.0 - 0.82 * max(grow, boom * (1.0 - smoothstep(0.45, 1.0, e)));

	// Materia risucchiata a spirale.
	float a = atan(p.y, p.x);
	float lr = log(r);
	vec2 sp = rot(lr * 1.8 + TIME * 1.2) * dir;
	float flow = fbm(sp * 3.5 + vec2(lr * 2.2 + TIME * 2.4));
	vec3 violet = vec3(0.55, 0.22, 1.0); vec3 gold = vec3(1.0, 0.72, 0.28); vec3 cyan = vec3(0.2, 0.8, 1.0);
	float fall = exp(-r * 2.1);
	col += mix(violet, cyan, noise(sp * 2.0 + 4.0)) * pow(flow, 3.0) * 3.2 * fall * grow;
	float streak = pow(around(a, 138.0, lr * 1.6 + TIME * 5.0), 9.0);
	col += vec3(0.8, 0.85, 1.0) * streak * grow * smoothstep(0.05, 0.4, r) * 1.6;

	// Disco di accrescimento inclinato e orizzonte degli eventi.
	if (grow > 0.001) {
		vec2 dp = rot(-0.32) * p * vec2(1.0, 3.4);
		float dr = length(dp) / hole;
		float da = atan(dp.y, dp.x);
		float ring = smoothstep(0.85, 1.25, dr) * (1.0 - smoothstep(2.0, 3.6, dr));
		float grain = 0.45 + 0.9 * fbm(rot(TIME * 5.0 / max(dr, 0.6)) * vec2(cos(da), sin(da)) * 3.0 + dr * 2.0);
		float doppler = 0.65 + 0.55 * cos(da + 0.4);
		vec3 disk = mix(vec3(1.0, 0.95, 0.85), mix(gold, violet, smoothstep(1.8, 3.4, dr)), smoothstep(1.2, 2.0, dr)) * ring * grain * doppler * 2.0;
		float inside = 1.0 - smoothstep(hole * 0.93, hole, r);
		float in_front = step(0.0, dp.y);
		col = mix(col, vec3(0.0), inside);
		col += disk * mix(1.0 - inside, 1.0, in_front) * grow;
		col += mix(gold, vec3(1.0), 0.5) * exp(-abs(r - hole * 1.04) * 170.0) * 1.3 * grow;
	}

	// Supernova.
	if (boom > 0.5) {
		float left = 1.0 - e;
		float rays = pow(around(a, 56.0, 1.0) * 0.6 + around(a, 194.0, 7.0) * 0.4, 2.5);
		col += vec3(1.0, 0.96, 0.9) * exp(-r * (3.0 + e * 16.0)) * left * 3.0;
		col += mix(gold, cyan, around(a, 18.0, 2.0)) * rays * exp(-r * 1.1) * left * left * 3.4;
		float cloud = fbm(dir * 2.4 + vec2(r * 3.0 - e * 4.0, e)) * fbm(p * 5.0 / (0.35 + e) + 9.0);
		float shell = smoothstep(front - 0.75, front - 0.05, r) * (1.0 - smoothstep(front - 0.05, front + 0.02, r));
		vec3 neb = mix(mix(violet, vec3(1.0, 0.25, 0.6), noise(dir * 2.0 + 3.0)), cyan, smoothstep(0.2, 0.9, noise(p * 3.0)));
		col += neb * cloud * shell * 6.0 * left;
		col += vec3(1.0, 0.95, 1.0) * exp(-abs(r - front) * 34.0) * left * 1.5;
		vec2 g = p * 60.0 / (0.4 + e); vec2 cell = floor(g); float h = hash(cell);
		float sd = length(fract(g) - 0.5 - (vec2(hash(cell + 3.1), hash(cell + 7.7)) - 0.5) * 0.5);
		float spark = step(0.95, h) * (exp(-sd * 14.0) * 2.0) * shell;
		col += vec3(1.0) * spark * left;
		col = mix(col, vec3(1.0), exp(-e * 15.0));
	}
	COLOR = vec4(col, 1.0);
}
