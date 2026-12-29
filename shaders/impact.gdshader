// Impatto a stella nel punto dello scontro.
shader_type canvas_item;
render_mode blend_add;
uniform float t = 0.0;
uniform float seed = 0.0;
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p); float a = atan(p.y, p.x) + seed;
	float spikes = pow(0.5 + 0.5 * sin(a * 7.0 + sin(a * 3.0) * 2.0), 6.0);
	float star = exp(-r * mix(11.0, 3.2, spikes)) * (1.0 - t);
	float ring = exp(-pow((r - t * 0.85) / 0.06, 2.0)) * (1.0 - t);
	float fade = 1.0 - smoothstep(0.8, 1.0, r);
	COLOR = vec4(mix(tint.rgb, vec3(1.0), star * 0.7) * (star * 2.2 + ring) * fade, 1.0);
}
