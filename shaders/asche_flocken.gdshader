// Verkohlte Flocken mit Glutrand (MultiMesh), kreisen um den Sturm oder haften an der Kuppel (dome).
// Ohne Zustand: jede Flocke bewegt sich aus TIME und INSTANCE_CUSTOM (vier Zufallszahlen).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "asche_fx.gdshaderinc"
uniform bool dome = false;
uniform float form = 1.0;
uniform vec3 size = vec3(3.0, 3.5, 3.0);   // Halbmesser, Höhe, Halbmesser
varying flat vec4 rnd;

void vertex() {
	rnd = INSTANCE_CUSTOM;
	float v = fract(rnd.y + TIME * (dome ? 0.05 : 0.22 + 0.2 * rnd.z));
	float a = rnd.x * 6.28318 - TIME * (dome ? 0.5 : 2.6 + 2.0 * rnd.w) * (dome ? 0.5 + rnd.w : 1.0);
	float r = dome ? sqrt(max(1.0 - v * v, 0.0)) * 1.02 : mix(0.4, 0.8, pow(v, 1.5)) + 0.25 * rnd.w;
	vec3 at = vec3(cos(a) * r, v, sin(a) * r) * size;
	float tumble = cos(TIME * (4.0 + 5.0 * rnd.z) + rnd.w * 6.0);
	float s = mix(0.07, 0.24, rnd.z * rnd.z) * (dome ? 0.6 : 1.0) * form * smoothstep(0.0, 0.1, v) * (1.0 - smoothstep(0.85, 1.0, v));
	vec2 c = VERTEX.xy * s * vec2(max(abs(tumble), 0.15), 1.0);
	float ro = rnd.w * 6.0 + TIME * 2.0;
	c = mat2(vec2(cos(ro), sin(ro)), vec2(-sin(ro), cos(ro))) * c;
	vec3 world = (MODEL_MATRIX * vec4(at, 1.0)).xyz + INV_VIEW_MATRIX[0].xyz * c.x + INV_VIEW_MATRIX[1].xyz * c.y;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = texture(noise_tex, UV * 0.22 + rnd.xy).r;
	float d = length(p * vec2(1.0, 1.25)) + (n - 0.5) * 1.5;   // ausgefranst wie verbranntes Papier
	if (d > 0.75) {
		discard;
	}
	ALBEDO = glut(smoothstep(0.35, 0.75, d) * (0.45 + 0.45 * rnd.z)) + vec3(0.12, 0.11, 0.1) * n * rnd.x;
	ALPHA = 1.0;
}
