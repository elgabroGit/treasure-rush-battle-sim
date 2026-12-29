// Titolo in metallo dorato con un riflesso che scorre.
shader_type canvas_item;
uniform float width = 700.0;
uniform float height = 110.0;
varying vec2 local;

void vertex() { local = VERTEX; }
void fragment() {
	float y = clamp(local.y / height, 0.0, 1.0);
	vec3 col = mix(vec3(1.0, 0.93, 0.66), vec3(0.86, 0.45, 0.12), smoothstep(0.2, 0.85, y));
	float s = local.x / width + y * 0.25 - fract(TIME * 0.22) * 2.2 + 0.4;
	col += vec3(1.0) * exp(-pow(s / 0.05, 2.0)) * 0.8;
	COLOR = vec4(col, COLOR.a);
}
