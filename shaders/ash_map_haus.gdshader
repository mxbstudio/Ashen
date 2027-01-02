// Aschekarte (ash_map.gd): ein Gebäude, Fels oder Baum am Boden. G = Asche, die an der Wand hochweht, B = weicher Schatten
// vom Mond her. UV = Abstand zur Mitte (m / 32 + 0,5), COLOR = halbe Breite, halbe Tiefe, Höhe (m / 16), Verwehung.
shader_type canvas_item;
render_mode blend_add;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
const vec2 SKY = vec2(-1.434, 1.086);   // waagerechter Weg zum Mond je m Höhe (SKY in aschewelt.gdshader)

varying vec2 at;

void vertex() {
	at = VERTEX;
}

float box(vec2 p, vec2 h) {
	vec2 q = abs(p) - h;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * 32.0;
	vec4 c = COLOR * 16.0;
	float d = max(box(p, c.xy), 0.0);
	float n = textureLod(noise_tex, at * 0.055, 4.5).r * 0.6 + textureLod(noise_tex, at * 0.10, 5.0).g * 0.4;
	float drift = mix(0.2, 1.0, smoothstep(0.34, 0.66, n)) * exp(-d * d / 1.5) * COLOR.a;
	float shadow = 0.0;
	for (int i = 0; i < 9; i++) {
		float h = c.z * (float(i) + 0.5) / 9.0;
		float soft = 0.15 + h * 0.22;
		shadow = max(shadow, 1.0 - smoothstep(-soft, soft, box(p + SKY * h, c.xy * (1.0 - 0.5 * float(i) / 9.0))));
	}
	COLOR = vec4(0.0, drift, shadow, 1.0);
}
