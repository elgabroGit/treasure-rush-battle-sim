// Faccia della carta: angoli tondi, riflesso olografico, lampo, grigio e dissoluzione a fuoco.
shader_type canvas_item;
uniform vec2 tilt = vec2(0.5, 0.5);
uniform float hover = 0.0;
uniform float foil = 0.0;
uniform float gray = 0.0;
uniform float dim = 1.0;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float dissolve = 0.0;
uniform vec4 burn : source_color = vec4(1.0, 0.5, 0.1, 1.0);

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float luma = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float band = UV.x * 0.7 + UV.y * 0.45;
	float sweep = mix(fract(TIME * 0.16) * 2.6 - 0.6, tilt.x * 1.15, hover);
	float s = 1.0 - smoothstep(0.0, 0.2, abs(band - sweep));
	vec3 rainbow = 0.5 + 0.5 * cos(6.2831 * (band * 1.8 + tilt.y * hover * 0.6 + TIME * 0.05 + vec3(0.0, 0.33, 0.67)));
	c.rgb += rainbow * foil * (0.10 + s * 0.8) * (0.3 + luma);
	c.rgb += s * hover * 0.16;
	c.rgb = mix(c.rgb, vec3(luma), gray) * dim;
	c.rgb = mix(c.rgb, flash.rgb, flash.a);
	vec2 q = abs(UV - 0.5) * vec2(1.0, 1.4577) - vec2(0.5, 0.72885) + 0.05;
	c.a *= 1.0 - smoothstep(0.044, 0.05, length(max(q, 0.0)));
	if (dissolve > 0.0) {
		float n = noise(UV * vec2(9.0, 13.0)) * 0.65 + noise(UV * vec2(26.0, 38.0)) * 0.35;
		float e = n - dissolve * 1.15 + 0.08;
		c.rgb = mix(burn.rgb * 1.8, c.rgb, smoothstep(0.0, 0.13, e));
		c.a *= smoothstep(0.0, 0.02, e);
	}
	COLOR = c;
}
