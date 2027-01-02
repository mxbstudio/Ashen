// Der Hüter des besten Laufs (enemies/keeper.gd): die Heldenfigur (waechter.gdshader) als Kohle. Der Stoff ist unten in Fetzen gebrannt,
// durch die Risse der Kohle schimmert kaltes Licht, beim Ausholen (heat) hell. ash: zerfällt von oben her.
shader_type spatial;
render_mode cull_disabled;
stencil_mode write, compare_always, 2;   // Figur, siehe Umriss.mark

uniform sampler2D farbe : source_color, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D orm : filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform bool plain = false;       // Stab, Laterne, Splitter: ohne Texturen
uniform float bright = 1.0;
uniform float steel = 0.0;        // Rüstung
uniform float heat = 0.0;
uniform float flash = 0.0;
uniform float ash = 0.0;
uniform float ground = 0.0;
uniform vec3 cold = vec3(0.45, 0.62, 1.0);
varying vec3 at;
varying float h;

void vertex() {
	at = VERTEX;
	h = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - ground;
}

void fragment() {
	vec2 q = plain ? at.xy * 1.7 + at.z : UV * 3.0;
	float n = texture(noise_tex, q).r;
	float fine = texture(noise_tex, q * 3.3 + 0.4).g;
	float mixd = n * 0.6 + fine * 0.4;
	if (!plain && steel < 0.5 && mixd < 0.56 - 0.36 * smoothstep(0.15, 1.25, h)) {
		discard;                                   // Fetzen
	}
	float gone = ash * 1.5 - 0.25 - (1.0 - clamp(h / 2.8, 0.0, 1.0)) * 0.55 - (mixd - 0.5) * 0.9;
	if (ash > 0.0 && gone > 0.0) {
		discard;
	}
	vec3 m = plain ? vec3(1.0, 0.85, 0.0) : texture(orm, UV).rgb;
	vec3 c = plain ? vec3(0.06) : texture(farbe, UV).rgb;
	float grey = dot(c, vec3(0.35, 0.45, 0.2));
	vec3 coal = mix(vec3(0.012, 0.012, 0.014), vec3(0.40, 0.39, 0.39), clamp(grey * 2.2 + (fine - 0.5) * 0.5, 0.0, 1.0));
	coal = mix(coal, vec3(0.55, 0.55, 0.57), smoothstep(0.50, 0.72, mixd) * clamp(NORMAL.y, 0.0, 1.0) * 0.8);   // Asche auf Schultern und Falten
	ALBEDO = coal * bright * mix(0.4, 1.0, m.r) * (FRONT_FACING ? 1.0 : 0.3);
	if (!plain) {
		vec3 r = texture(relief, UV).rgb * 2.0 - 1.0;
		NORMAL = normalize(TANGENT * r.x + BINORMAL * r.y + NORMAL * r.z);
	}
	AO = m.r;
	ROUGHNESS = mix(0.95, 0.45, steel);
	SPECULAR = 0.2;
	float crack = (1.0 - smoothstep(0.0, 0.03 + 0.015 * heat, abs(n * 0.65 + fine * 0.35 - 0.47))) * (1.0 - steel);
	float puls = 0.65 + 0.35 * sin(TIME * 1.3 + at.y * 4.0);
	EMISSION = cold * crack * (0.8 * puls + 0.7 * heat) * m.r;
	EMISSION += cold * smoothstep(-0.10, 0.0, gone) * step(0.001, ash) * 1.6;   // Saum beim Zerfallen
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.8);
	float back = smoothstep(-0.1, 0.8, dot(NORMAL, vec3(-0.62, 0.78, 0.0)));
	EMISSION += cold * rim * mix(0.2, 1.3, back) * m.r;
	EMISSION += vec3(0.75, 0.82, 1.0) * flash * 0.6;
}
