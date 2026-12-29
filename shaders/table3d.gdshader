// Tavolo in prospettiva. Per ogni pixel segue lo sguardo della camera fino al tavolo e alle carte,
// che stanno su piani ad altezze diverse. La stessa matematica, al contrario, e' in ui/table3d.gd.
shader_type canvas_item;
render_mode blend_premul_alpha;
uniform sampler2D ground : filter_linear, repeat_disable;
uniform sampler2D cards : filter_linear, repeat_disable;
uniform mat3 turn;                // rotazione del tavolo
uniform vec2 view_center;         // dove cade il centro del tavolo sullo schermo
uniform float zoom = 0.92;
uniform float focal = 1100.0;
uniform float card_height = 12.0;
uniform vec2 table_size = vec2(1176.0, 800.0);
const vec2 SCREEN = vec2(1920.0, 1080.0);
const vec2 MIDDLE = vec2(960.0, 540.0);

vec4 pick(sampler2D t, vec2 p) {
	vec2 uv = (p + MIDDLE) / SCREEN;
	vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	return textureLod(t, uv, 0.0) * inside.x * inside.y;
}
vec4 over(vec4 below, vec4 top) { return top + below * (1.0 - top.a); }

void fragment() {
	vec2 q = (UV * SCREEN - view_center) / zoom;
	vec3 from = vec3(0.0, 0.0, focal) * turn;
	vec3 dir = vec3(q, -focal) * turn;
	vec4 col = vec4(0.0);
	if (dir.z < -1.0) {
		vec2 slope = dir.xy / dir.z;
		vec2 base = from.xy - slope * from.z;
		// Spessore del tavolo.
		for (float i = 0.0; i < 6.0; i++) {
			vec2 p = base + slope * (i * 6.0 - 36.0);
			vec2 b = abs(p) - table_size * 0.5;
			float cut = abs(p.x) + abs(p.y) - (table_size.x + table_size.y) * 0.5 + 60.0;
			float inside = 1.0 - smoothstep(-1.5, 0.0, max(max(b.x, b.y), cut * 0.7071));
			vec3 side = mix(vec3(0.03, 0.03, 0.09), mix(vec3(0.45, 0.1, 0.3), vec3(0.06, 0.4, 0.55), step(0.0, p.y)), i / 5.0);
			col = over(col, vec4(side, 1.0) * inside);
		}
		col = over(col, vec4(0.018, 0.02, 0.055, 1.0) * col.a * 0.92);
		col = over(col, pick(ground, base));
		// Ombra delle carte sul tavolo.
		float dark = 0.0;
		for (float i = 0.0; i < 5.0; i++) {
			vec2 o = vec2(mod(i, 2.0) * 2.0 - 1.0, floor(i / 2.0) - 1.0) * 6.0;
			dark += pick(cards, base - vec2(12.0, 16.0) + o).a;
		}
		col = over(col, vec4(0.0, 0.0, 0.0, dark * 0.11));
		// Bordo delle carte: solo dove sono piene, cosi' l'alone non fa spessore.
		for (float i = 1.0; i < 5.0; i++) {
			float solid = smoothstep(0.9, 1.0, pick(cards, base + slope * card_height * i / 5.0).a);
			col = over(col, vec4(vec3(0.42, 0.40, 0.58) * (0.45 + 0.13 * i), 1.0) * solid);
		}
		col = over(col, pick(cards, base + slope * card_height));
	}
	COLOR = col;
}
