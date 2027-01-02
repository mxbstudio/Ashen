// Ein Glutkorn des Glutstroms (scripts/ember_stream.gd): weißglühender Kopf, roter Schweif. COLOR.r = Hitze, COLOR.g = 1: Talg, fahl statt glühend.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, UV.y);            // UV.y 0 = Kopf, 1 = Schweif
	float along = max(p.y - 0.22, 0.0) / 0.78;
	float r = length(vec2(p.x, min(p.y - 0.22, 0.0) * 4.5)) / mix(1.0, 0.25, along);
	float m = exp(-r * r * 4.0) * (1.0 - along) * (1.0 - along);
	float core = exp(-r * r * 26.0) * (1.0 - smoothstep(0.0, 0.5, along));
	vec3 c = mix(vec3(0.75, 0.09, 0.01), vec3(1.0, 0.34, 0.05), COLOR.r) * m * 1.3 + vec3(1.0, 0.72, 0.38) * core * COLOR.r;
	c = mix(c, vec3(0.62, 0.52, 0.38) * m * 0.9 + vec3(1.0, 0.92, 0.76) * core, COLOR.g);
	ALBEDO = c;
}
