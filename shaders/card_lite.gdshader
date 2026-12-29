// Faccia della carta senza riflessi, al posto di card quando "Riflessi sulle carte" e' spento. Stessi parametri.
shader_type canvas_item;
uniform vec2 tilt = vec2(0.5, 0.5);
uniform float hover = 0.0;
uniform float foil = 0.0;
uniform float gray = 0.0;
uniform float dim = 1.0;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float dissolve = 0.0;
uniform vec4 burn : source_color = vec4(1.0, 0.5, 0.1, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.rgb = mix(c.rgb, vec3(dot(c.rgb, vec3(0.3, 0.59, 0.11))), gray) * dim;
	c.rgb = mix(c.rgb, flash.rgb, flash.a);
	vec2 q = abs(UV - 0.5) * vec2(1.0, 1.4577) - vec2(0.5, 0.72885) + 0.05;
	c.a *= 1.0 - smoothstep(0.044, 0.05, length(max(q, 0.0)));
	c.rgb = mix(c.rgb, burn.rgb, min(1.0, dissolve * 1.5));
	c.a *= 1.0 - dissolve;
	COLOR = c;
}
