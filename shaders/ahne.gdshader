// Geist des Ahnen (scripts/look/ahne.gd): die Heldenfigur aus loser Asche. Von unten her löst sie sich in Fetzen auf,
// am Rand glimmt das Licht seiner Maske. `depth` = Vorlauf, der nur die Tiefe schreibt (sonst schimmern die Arme durch den Leib).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled;

uniform sampler2D farbe : source_color, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D orm : filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable;
uniform bool depth = false;
uniform bool plain = false;       // Stab: Punktfarben statt Texturen
uniform vec3 low = vec3(0.012, 0.012, 0.015);
uniform vec3 high = vec3(0.34, 0.34, 0.36);
uniform vec3 glow = vec3(1.0, 0.4, 0.12);
uniform float rim_power = 0.5;
uniform float cracks = 0.0;
uniform float body = 0.9;
uniform float form = 1.0;         // 0 = verweht, 1 = da
uniform float ground = 0.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = at.y - ground;
	vec2 up = vec2(0.0, TIME);   // Fahnen: schmal in der Breite, lang in der Höhe
	float n = texture(noise_tex, vec2(at.x + at.z * 0.6, at.y * 0.35) * 0.9 - up * 0.07).r * 0.4
			+ texture(noise_tex, vec2(at.z - at.x * 0.6, at.y * 0.35) * 1.3 - up * 0.1).r * 0.35
			+ texture(noise_tex, vec2(at.x - at.z, at.y) * 3.1 - up * 0.25).r * 0.25;
	float keep = h * 1.05 + 0.08 - (1.0 - form) * 3.2 - n * 1.25;   // > 0 = noch Asche
	if (keep < 0.0) {
		discard;
	}
	if (depth) {
		ALBEDO = vec3(0.0);
		ALPHA = 0.0;
	} else {
		vec3 m = plain ? vec3(1.0) : texture(orm, UV).rgb;
		vec3 c = plain ? COLOR.rgb * 2.2 : texture(farbe, UV).rgb;
		vec3 nn = NORMAL;
		if (!plain) {
			vec3 r = texture(relief, UV).rgb * 2.0 - 1.0;
			nn = normalize(TANGENT * r.x + BINORMAL * r.y + NORMAL * r.z);
		}
		float lit = pow(clamp(dot(nn, normalize(vec3(-0.45, 0.75, 0.5))) * 0.6 + 0.4, 0.0, 1.0), 2.2);
		float grey = clamp(dot(c, vec3(0.4, 0.4, 0.2)) * 1.8 + 0.25, 0.0, 1.0) * mix(0.35, 1.0, m.r);
		vec3 col = mix(low, high, lit * grey) * (0.7 + 0.6 * n);
		float rim = pow(1.0 - clamp(abs(dot(nn, VIEW)), 0.0, 1.0), 3.0) * m.r;
		col += glow * rim * rim_power;
		float edge = 1.0 - smoothstep(0.0, 0.05, keep);
		col += glow * edge * edge * 0.55;
		float line = texture(noise_tex, plain ? at.xy : UV * 2.3).r;
		float where = smoothstep(0.42, 0.62, texture(noise_tex, UV * 0.9 + 0.3).r);
		col += glow * cracks * where * (1.0 - smoothstep(0.0, 0.02, abs(line - 0.5))) * (0.65 + 0.35 * sin(TIME * 1.6 + h * 5.0));
		ALBEDO = col;
		ALPHA = body * smoothstep(0.0, 0.22, keep);
	}
}
