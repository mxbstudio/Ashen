// 16.12. (Gegner als Figuren): glimmende Risse auf dem Körper – zweiter Durchgang über dem Gewand (next_pass),
// addiert nur Licht. Risse aus Rauschen im Modellraum (die Figuren haben keine brauchbaren UVs), unten dichter
// (verkohlt von den Füßen her), pulsieren langsam. energy = Stärke (Glut = Gefahr), vom Gegner gesetzt
// (Zerfall blendet sie aus). Zufall ohne sin() – sin()-Hashes flackern auf Handy-Chips (15.12.).
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled;

uniform float energy = 1.0;
uniform vec3 ember : source_color = vec3(1.0, 0.36, 0.08);
varying vec3 op;

float hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	op = VERTEX;
}

void fragment() {
	float r = noise(op * 9.0) * 0.6 + noise(op * 23.0) * 0.4;
	float line = 1.0 - smoothstep(0.0, 0.05, abs(r - 0.5));
	float low = 1.0 - smoothstep(0.0, 0.9, op.y);
	float pulse = 0.8 + 0.2 * sin(TIME * 3.0 + op.y * 4.0);
	ALBEDO = ember * line * (0.45 + low) * energy * pulse;
}
