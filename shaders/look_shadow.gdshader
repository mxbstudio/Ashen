// Schatten eines gemalten Einzelstücks (39. Chat, gegen „aufgeklebt“): flaches Viereck am Boden. Jeder Bodenpunkt
// schaut entlang der Sonne zurück auf eine senkrechte Ebene durchs Stück (wie ein Pappaufsteller) und fragt dort
// die Zeichnung (Alpha) ab – so hat der Schatten die Form der Zeichnung. Dazu ein weicher dunkler Fleck am Fuß.
// Billig (kein Schatten-Pass), läuft auch im Kompatibilitäts-Renderer am Handy.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D tex : filter_linear_mipmap;
uniform float width_m = 4.0;
uniform float aspect = 1.0;
uniform vec2 anchor = vec2(0.5, 0.75);
uniform vec3 cam_right;
uniform vec3 cam_up;
uniform float flip = 1.0;
uniform vec3 sun = vec3(-0.83, 0.49, 0.25);   // Richtung zur Sonne (≈30° hoch): Licht von links, Schatten fällt nach rechts
uniform vec3 plane_n = vec3(0.7071, 0.0, 0.7071);
uniform float strength = 0.7;
uniform float foot_r = 1.0;                    // Halbmesser des dunklen Flecks am Fuß
uniform float blur = 2.5;                      // weich (Mip-Stufe)

varying vec3 rel;
varying float k;

void vertex() {
	k = length(MODEL_MATRIX[0].xyz);
	rel = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - NODE_POSITION_WORLD;
}

void fragment() {
	vec3 p = vec3(rel.x, 0.0, rel.z);
	float t = -dot(p, plane_n) / dot(sun, plane_n);
	float a = 0.0;
	if (t > 0.0) {
		vec3 q = p + sun * t;
		float w = width_m * k;
		vec2 uv = vec2(flip * dot(q, cam_right) / w, -dot(q, cam_up) / (w * aspect)) + anchor;
		if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0)
			a = smoothstep(0.2, 0.7, textureLod(tex, uv, blur).a) * (1.0 - smoothstep(0.5, 1.0, t / (w * 2.5)));
	}
	float blob = 1.0 - smoothstep(0.5, 1.2, length(p.xz) / (foot_r * k));
	ALBEDO = vec3(0.02, 0.03, 0.035);
	ALPHA = max(a * strength, blob * 0.55);
}
