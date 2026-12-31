// Gefallene am Boden (scripts/remains.gd): gemaltes Bild flach auf der Asche, aus der Kamera genau die Zeichnung.
// Multipliziert wie das Blut (blut_fleck.gdshader) das fertige Bild nach der Dunkelheit: die Asche überdeckt es sonst,
// und so liegt es von selbst im Licht des Bodens. Verwehte Stellen und ein weicher dunkler Saum betten es ein.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 size_m = vec2(2.0);   // Bildgröße in der Bildebene der Kamera (m)
uniform vec3 cam_right;
uniform vec3 cam_up;
uniform float flip = 1.0;
varying vec3 rel;

void vertex() {
	rel = VERTEX;
}

void fragment() {
	vec2 uv = vec2(flip * dot(rel, cam_right), -dot(rel, cam_up)) / size_m + 0.5;
	vec2 in_uv = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	vec4 c = texture(tex, uv);
	c.a *= in_uv.x * in_uv.y;
	float halo = textureLod(tex, uv, 4.5).a * (1.0 - smoothstep(0.42, 0.55, max(abs(uv.x - 0.5), abs(uv.y - 0.5))));
	vec2 wp = (rel + NODE_POSITION_WORLD).xz;
	float ash = smoothstep(0.52, 0.72, texture(noise_tex, wp * 0.55).r * 0.6 + texture(noise_tex, wp * 2.1).g * 0.4);
	vec3 body = mix(vec3(dot(c.rgb, vec3(0.3, 0.59, 0.11))), c.rgb, 0.85) * 1.4 + 0.03;
	body = mix(body, vec3(0.75), ash * 0.6);
	ALBEDO = mix(vec3(1.0 - 0.55 * halo), min(body, vec3(1.0)), smoothstep(0.3, 0.7, c.a));
}
