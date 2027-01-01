// Ritaglio tondo dell'illustrazione di una carta, con un bordo.
shader_type canvas_item;
uniform vec4 area = vec4(0.13, 0.12, 0.66, 0.453);   // parte della carta: angolo e misura
uniform vec4 rim : source_color = vec4(1.0, 0.776, 0.302, 1.0);
uniform vec4 plain : source_color = vec4(0.0);        // senza carta: colore pieno

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float aa = fwidth(d);
	vec3 col = plain.a > 0.0 ? plain.rgb * (1.25 - 0.6 * UV.y) : texture(TEXTURE, area.xy + UV * area.zw).rgb;
	col = mix(col, rim.rgb, smoothstep(0.90 - aa, 0.90 + aa, d));
	COLOR = vec4(col, smoothstep(1.0, 1.0 - 2.0 * aa, d));
}
