// Randschein (21.12., Max): Liegt eine Wegmarke außerhalb des Bildes, schimmert ihre Farbe schwach am Bildrand in
// ihrer Richtung – wie Licht, das von dort herüberfällt. spot[i] = (x, y in Bildanteilen, Stärke, Halbmesser).
shader_type canvas_item;
render_mode blend_add;

uniform vec4 spot[3];
uniform vec4 col[3] : source_color;

void fragment() {
	vec2 asp = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec3 c = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		float d = length((SCREEN_UV - spot[i].xy) * asp) / max(spot[i].w, 0.001);
		c += col[i].rgb * pow(max(1.0 - d, 0.0), 2.2) * spot[i].z;
	}
	COLOR = vec4(c, 1.0);
}
