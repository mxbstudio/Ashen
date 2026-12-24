// Bach (Schritt 3, 15.12.: statt flacher blauer Kiste): dunkles, fließendes Wasser auf einem Band (UV.x quer 0…1,
// UV.y längs in m, in Fließrichtung). Wellen aus zwei verschobenen Rauschlagen (Glanz vom Feuer), heller Saum am
// Ufer, nasser Schlamm, der ausgefranst in den Boden ausläuft. Billig: 3 Bildabfragen, kein Spiegel-Pass.
shader_type spatial;
render_mode blend_mix, cull_back, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float water_k = 0.5;      // Anteil Wasser an der Bandbreite (Rest = Ufer)
uniform float speed = 0.35;       // m/s
uniform vec3 deep : source_color = vec3(0.045, 0.055, 0.06);
uniform vec3 shallow : source_color = vec3(0.15, 0.145, 0.13);
uniform vec3 mud : source_color = vec3(0.24, 0.2, 0.165);
uniform vec3 foam : source_color = vec3(0.45, 0.44, 0.41);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = texture(noise_tex, wpos.xz / 4.0).r;
	float a = abs(UV.x * 2.0 - 1.0) + (n - 0.5) * 0.18;   // 0 Mitte, 1 Rand
	float t = TIME * speed;
	vec2 q = vec2(UV.x * 2.0, UV.y);
	float w1 = texture(noise_tex, q * vec2(0.6, 0.35) + vec2(0.0, -t * 0.35)).r;
	float w2 = texture(noise_tex, q * vec2(1.3, 0.8) + vec2(0.37, -t * 0.8)).r;
	float wet = 1.0 - smoothstep(water_k - 0.04, water_k + 0.02, a);
	float depth = 1.0 - smoothstep(0.0, water_k, a);
	vec3 water = mix(shallow, deep, depth * depth);
	water += vec3(0.03) * smoothstep(0.55, 0.8, w2) * depth;            // Strömungsstreifen
	float edge = smoothstep(water_k - 0.12, water_k - 0.02, a) * wet;
	water = mix(water, foam, edge * smoothstep(0.5, 0.75, w1) * smoothstep(0.35, 0.65, n) * 0.7);   // Saum am Ufer
	float b = (a - water_k) / (1.0 - water_k);                            // Ufer 0 … 1
	vec3 bank = mud * (0.75 + 0.5 * n) * mix(0.7, 1.0, b);
	ALBEDO = mix(bank, water, wet);
	vec2 wn = vec2(w1 - 0.5, w2 - 0.5) * 1.2 * wet;
	NORMAL_MAP = vec3(wn * 0.5 + 0.5, 1.0);
	ROUGHNESS = mix(0.95, 0.12, wet);
	SPECULAR = mix(0.2, 0.7, wet);
	ALPHA = 1.0 - smoothstep(0.55, 1.0, b + (n - 0.5) * 0.5);
	ALPHA_SCISSOR_THRESHOLD = 0.5;   // undurchsichtig, sonst fehlt der Bach in aschewelt.gdshader
}
