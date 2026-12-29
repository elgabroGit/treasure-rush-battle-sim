// Onda d'urto: deforma lo schermo e separa i colori lungo l'anello.
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 center = vec2(0.5);
uniform float t = 1.0;
uniform float strength = 0.03;
uniform float aspect = 1.7778;

void fragment() {
	vec2 d = (UV - center) * vec2(aspect, 1.0);
	float r = length(d);
	float ring = exp(-pow((r - t * 0.7) / 0.05, 2.0)) * (1.0 - t);
	vec2 off = r > 0.001 ? d / r * ring * strength / vec2(aspect, 1.0) : vec2(0.0);
	COLOR = vec4(texture(screen, SCREEN_UV - off * 1.3).r, texture(screen, SCREEN_UV - off).g,
		texture(screen, SCREEN_UV - off * 0.7).b, 1.0);
}
