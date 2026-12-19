// Erscheinen (18.12.): erst glimmen Glutrisse im Boden (Warnung), dann öffnet sich ein dunkler Aschestrudel.
// open 0 … 1: Risse wachsen; ab 1 öffnet sich der Strudel (swirl 0 … 1). fade blendet alles aus.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float open = 0.0;
uniform float swirl = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;

float h1(float x) { return fract(fract(x * 0.1031) * (x * 0.1031 + 33.33) * 7.13); }   // ohne sin() (Handy-Flackern)

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853 + 0.5;   // 0 … 1
	// Risse: 9 gezackte Strahlen, die mit open nach außen wachsen
	float n = 9.0;
	float id = floor(a * n);
	float f = fract(a * n);
	float wob = (h1(id + seed) - 0.5) * 0.5 + 0.12 * (fract(r * 5.0 + h1(id * 3.0 + seed)) - 0.5);
	float line = 1.0 - smoothstep(0.0, 0.07 * (1.0 - r * 0.6), abs(f - 0.5 - wob * 0.8) / n * 7.0);
	float reach = open * (0.55 + 0.45 * h1(id + 17.0 + seed));
	line *= step(r, reach) * smoothstep(0.0, 0.08, r);
	float ember = line * (1.0 - smoothstep(0.5, 1.0, r / max(reach, 0.01)) * 0.7);   // nach außen verglimmend
	// Strudel: dunkle Scheibe mit Spirale, Glutsaum am Rand
	float d = 0.62 * swirl;
	float disc = 1.0 - smoothstep(d * 0.55, d, r);   // weicher, rauchiger Rand
	float spiral = fract(a * 3.0 + r * 3.5 - TIME * 1.6);
	float rim = (1.0 - smoothstep(0.0, 0.03, abs(r - d * 0.8))) * step(0.01, swirl) * 0.35;
	vec3 dark = mix(vec3(0.02, 0.015, 0.015), vec3(0.16, 0.06, 0.03), smoothstep(0.6, 1.0, spiral) * (r / max(d, 0.01)));
	vec3 hot = vec3(0.95, 0.34, 0.09) * (1.1 + 0.25 * sin(TIME * 9.0));   // gedämpfte Glut, kein Neon
	vec3 c = mix(hot * ember, dark, disc);
	c += hot * rim;
	float alpha = max(max(ember * 0.85, rim), disc * 0.85) * fade;
	ALBEDO = c;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
