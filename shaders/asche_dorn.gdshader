// Dornen aus verkohltem Basalt (MultiMesh): stoßen glühend aus dem Boden, erkalten von der Spitze her und zerfallen.
// INSTANCE_CUSTOM: x Verzögerung (s), y Zufall. Eigene Schattierung, damit sie auch über der Dunkelheit Form haben.
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_always, shadows_disabled;
#include "asche_fx.gdshaderinc"
uniform float age = 0.0;
uniform float life = 0.9;    // s bis zum Zerfall
varying flat vec2 inst;
varying vec3 lp;

void vertex() {
	inst = INSTANCE_CUSTOM.xy;
	float g = clamp((age - inst.x) / 0.11, 0.0, 1.0);
	g = g * (1.0 + 0.55 * sin(g * 3.14159));   // schießt kurz über
	lp = VERTEX;
	VERTEX *= vec3(mix(0.4, 1.0, g), g, mix(0.4, 1.0, g));
}

void fragment() {
	float own = age - inst.x;
	vec2 q = vec2(UV.x * 0.10 + inst.y, lp.y * 0.24 + inst.y * 3.0);
	float n = texture(noise_tex, q).r;
	float fine = texture(noise_tex, q * 2.7).r;
	float gone = (own - life - 0.25 * (1.0 - lp.y)) / 0.4;
	if (own <= 0.0 || fine < gone) {
		discard;
	}
	float cool = exp(-max(own, 0.0) * 1.7);
	vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));   // Fläche aus der Ansicht (Instanzen sind ungleich skaliert)
	fn *= sign(fn.z);
	float light = 0.3 + 0.7 * smoothstep(0.1, 0.95, dot(fn, normalize(vec3(-0.65, 0.4, 0.65))));
	vec3 stone = vec3(0.30, 0.28, 0.27) * light * light * (0.55 + 0.9 * fine);
	float crack = (1.0 - smoothstep(0.0, 0.03, abs(n - 0.5))) * (0.45 + 0.55 * (1.0 - lp.y));
	float rim = 1.0 - smoothstep(0.0, max(0.05, 1.5 * fwidth(UV.x)), min(UV.x, 1.0 - UV.x) - 0.5 * lp.y);   // Kanten
	float heat = max(crack * (0.68 + 0.4 * cool), rim * (0.30 + 0.55 * cool));
	heat = max(heat, cool * (1.0 - 2.2 * lp.y) * (0.6 + 0.8 * fine));
	heat = max(heat, (1.0 - smoothstep(0.0, 0.14, fine - gone)) * 0.85 * step(0.0, gone));
	ALBEDO = stone * (1.0 - smoothstep(0.1, 0.5, heat)) + glut(heat) * smoothstep(0.05, 0.4, heat);
	ALPHA = 1.0;
}
