// Schnittlinie eines Dashs (builds/cuts.gd): ein haarfeiner dunkler Riss mit einem Glutfaden darin. Beim Schneiden blitzt er
// knochenweiß auf und reißt auseinander (flash 0 → 1 → 2).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/rune_boden.gdshaderinc"
uniform vec2 span = vec2(1.6, 5.0);   // m breit, m lang
uniform float grow = 1.0;
uniform float flash = 0.0;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	VERTEX.y -= senke(at);
}

void fragment() {
	vec4 e = relief(at);
	vec2 q = (UV - 0.5) * span;
	float along = q.y / (span.y * 0.5);                        // -1 … 1
	float torn = textureLod(noise_tex, at * 0.23, 1.0).r - 0.5;
	float tip = max(1.0 - along * along, 0.0);                  // läuft an beiden Enden spitz aus
	float live = smoothstep(0.0, 0.08, grow * 2.0 - (along + 1.0));   // zieht sich hinter dem Helden her
	float open = min(flash, 1.0) * (1.0 - smoothstep(1.0, 2.0, flash));
	float x = q.x + torn * 0.10 + e.x * 0.5;
	float d = abs(x);
	float px = max(fwidth(q.x), 0.001);
	float w = (0.018 + 0.030 * grow + 0.065 * open) * tip;       // Schlitz
	float slit = clamp((w - d) / px + 0.5, 0.0, 1.0) * live;
	float t = 0.010 * tip;
	float thread = clamp((t - d) / px + 0.5, 0.0, 1.0) * min(2.0 * t / px, 1.0) * live;
	float n = texture(noise_tex, at * 0.4 + vec2(0.0, TIME * 0.05)).r;
	vec3 glow = zeichen_glut(vec3(thread, exp(-d * 30.0) * tip * live, exp(-d * 8.0) * tip * live), 1.35 * grow, n);
	float white = min(flash, 1.0) * (1.0 - smoothstep(1.0, 1.7, flash));
	vec3 bone = vec3(0.95, 0.88, 0.70) * (clamp((w * 0.8 - d) / px + 0.5, 0.0, 1.0) * 1.5 + exp(-d * 9.0) * 0.45 * tip) * white * live;
	ALBEDO = glow * (1.0 - smoothstep(0.2, 1.0, flash)) + bone;
	ALPHA = clamp(slit * 0.85 * (1.0 - smoothstep(1.2, 2.0, flash)), 0.0, 1.0);
}
