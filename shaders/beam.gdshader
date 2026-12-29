// Raggio d'attacco verticale. t: 0 parte, 1 svanito.
shader_type canvas_item;
render_mode blend_add;
uniform float t = 0.0;
uniform float up = 1.0;
uniform float rough = 1.0;
uniform vec2 size = vec2(100.0, 400.0);
uniform vec4 tint : source_color = vec4(1.0);

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float noise(float x) { float i = floor(x); float f = fract(x); return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f)); }
void fragment() {
	float along = mix(UV.y, 1.0 - UV.y, up) * size.y;
	float x = (UV.x - 0.5) * 2.0;
	float head = clamp(t * 5.0, 0.0, 1.0) * size.y;
	float body = (1.0 - smoothstep(head - 40.0, head, along)) * smoothstep(0.0, 30.0, along);
	float life = 1.0 - smoothstep(0.45, 1.0, t);
	float w = life * (0.75 + 0.25 * noise(along * 0.02 - TIME * 30.0));
	float bend = (noise(along * 0.012 - TIME * 14.0) - 0.5) * 0.25 * rough;
	float d = abs(x + bend) / max(w, 0.001);
	float core = exp(-pow(d * 5.0, 2.0));
	float halo = exp(-d * 3.6);
	float arc = 0.0;
	for (float i = 0.0; i < 3.0; i++) {
		float path = (noise(along * 0.03 + i * 31.0 + floor(TIME * 24.0) * 7.0) - 0.5) * 1.3;
		arc += exp(-abs(x - path) * 38.0) * rough;
	}
	float edge = 1.0 - smoothstep(0.75, 1.0, abs(x));
	COLOR = vec4((vec3(1.0) * core * 1.6 + tint.rgb * (halo * 1.3 + arc * 0.8 * life)) * body * edge * life, 1.0);
}
