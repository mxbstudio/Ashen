// Horde (28.12., Max: „so ne richtige Horde“): Hunderte Kriecher in einem Zeichenaufruf. Die Bewegung steht als Knochen-Matrizen in
// bones_tex (tools/figur/horde_backen.gd: je Zeile ein Bild, je Knochen drei Punkte), jede Figur bringt nur ihre Zeile mit.
// Gezeichnet nach der Aschewelt, darum rechnet der Körper sein Licht selbst: Lichtkarte (darkness.gd) und Mondlicht.
// Mit „#define EYES“ davor: nur die glühenden Augen.
// INSTANCE_CUSTOM: x Zeile, y Aufblitzen beim Treffer, z Zerfall 0…1, w Zustand (Horde.TINT), +10 = immer sichtbar.
shader_type spatial;
#ifdef EYES
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#else
render_mode unshaded, depth_draw_always, shadows_disabled;
#endif

uniform sampler2D bones_tex : filter_nearest, repeat_disable;
uniform sampler2D light_map : filter_linear, repeat_disable;
uniform vec2 map_center;
uniform vec2 map_right;
uniform vec2 map_fwd;
uniform vec2 map_size;
uniform float night = 1.0;
uniform float moon = 1.0;
uniform vec4 veil = vec4(0.0);   // erstarrte Armee (zones/monsterwelt.gd): Mitte x, z, ab hier verschluckt sie der Dunst, bis hier ganz
uniform sampler2D color_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : filter_linear_mipmap;
uniform sampler2D orm_tex : filter_linear_mipmap;
uniform sampler2D glow_tex : source_color, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

const vec3 SKY = vec3(-0.697, 0.486, 0.528);    // zum Mond, wie in aschewelt.gdshader

varying flat vec4 v_state;
varying flat vec4 v_fire;      // Richtung zum Licht, Helligkeit
varying flat float v_seed;
varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_t;
varying float v_spot;
varying flat float v_far;

float light_at(vec2 p) {
	vec2 d = p - map_center;
	return textureLod(light_map, vec2(dot(d, map_right) / map_size.x + 0.5, 0.5 - dot(d, map_fwd) / map_size.y), 0.0).r;
}

mat4 bone(int b, int row) {
	int x = b * 3;
	return transpose(mat4(texelFetch(bones_tex, ivec2(x, row), 0), texelFetch(bones_tex, ivec2(x + 1, row), 0),
			texelFetch(bones_tex, ivec2(x + 2, row), 0), vec4(0.0, 0.0, 0.0, 1.0)));
}

void vertex() {
	v_state = INSTANCE_CUSTOM;
	v_seed = fract(length(MODEL_MATRIX[0].xyz) * 97.3);
	int row = int(INSTANCE_CUSTOM.x + 0.5);
	int pair = int(UV2.x + 0.5);   // zwei Knochen, UV2.y = Anteil des ersten (2 = Schattenfleck)
	mat4 m = bone(pair & 63, row);
	vec3 at = MODEL_MATRIX[3].xyz;
	float L = light_at(at.xz);
	v_far = veil.w > 0.0 ? smoothstep(veil.z, veil.w, distance(at.xz, veil.xy)) : 0.0;
#ifdef EYES
	vec3 w = (MODEL_MATRIX * (m * vec4(VERTEX, 1.0))).xyz;
	float blink = step(0.06, fract(TIME * (0.21 + 0.1 * v_seed) + v_seed * 7.0));
	float size = mix(0.085, 0.05, smoothstep(0.1, 0.6, L)) * blink * (1.0 - smoothstep(0.0, 0.5, INSTANCE_CUSTOM.z));
	w += (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * size + INV_VIEW_MATRIX[2].xyz * 0.3;   // zur Kamera hin, sonst verdeckt sie der gesenkte Kopf
	v_fire = vec4(L);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
#else
	v_spot = step(1.5, UV2.y);
	float share = min(UV2.y, 1.0);
	m = m * share + bone(pair >> 6, row) * (1.0 - share);
	float along = light_at(at.xz + map_right * 0.6) - L;
	float ahead = light_at(at.xz + map_fwd * 0.6) - L;
	v_fire = vec4(normalize(vec3(map_right.x * along + map_fwd.x * ahead, 0.0, map_right.y * along + map_fwd.y * ahead) * 6.0 + vec3(0.0, 0.55, 0.0)), L);
	vec4 w = MODEL_MATRIX * (m * vec4(VERTEX, 1.0));
	w.y = mix(w.y, 0.03, v_spot);   // der Schattenfleck bleibt am Boden, wenn sie übereinander klettern
	v_pos = w.xyz;
	v_n = mat3(MODEL_MATRIX) * (mat3(m) * NORMAL);
	v_t = mat3(MODEL_MATRIX) * (mat3(m) * TANGENT);
	VERTEX = (VIEW_MATRIX * w).xyz;
	NORMAL = mat3(VIEW_MATRIX) * v_n;
#endif
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

vec3 film(vec3 c) {
	return clamp((c * (2.51 * c + 0.03)) / (c * (2.43 * c + 0.59) + 0.14), 0.0, 1.0);
}

void fragment() {
#ifdef EYES
	float r = length(UV);
	ALBEDO = (vec3(1.0, 0.10, 0.03) * pow(max(1.0 - r, 0.0), 2.0) + vec3(1.0, 0.45, 0.25) * smoothstep(0.34, 0.12, r))
			* mix(1.0, 0.45, smoothstep(0.1, 0.6, v_fire.x) * night) * (1.0 - 0.55 * v_far);
#else
	if (v_spot > 0.5) {
		ALBEDO = vec3(0.0);
		ALPHA = 0.62 * smoothstep(1.0, 0.25, length(UV)) * (1.0 - v_state.z) * (1.0 - v_far);
	} else {
		float gone = v_state.z;
		float n = texture(noise_tex, vec2(v_pos.x + v_pos.y * 0.7, v_pos.z - v_pos.y * 0.7) * 0.45 + v_seed).g;
		float edge = n - gone * 1.15 + 0.12;
		if (gone > 0.0 && edge < 0.0) {
			discard;
		}
		vec3 src = texture(color_tex, UV).rgb;
		src *= src * 0.55 + 0.38;                                    // dunkler und kräftiger, sonst wird die Menge im Feuer weiß
		src = mix(src, dot(src, vec3(0.3, 0.59, 0.11)) * vec3(0.80, 0.84, 0.80), 0.60);   // dunkel wie die anderen Gegner vor dem hellen Dunst
		src *= mix(0.65, 1.15, v_seed);
		vec3 orm = texture(orm_tex, UV).rgb;
		vec3 nt = texture(normal_tex, UV).xyz * 2.0 - 1.0;
		vec3 N0 = normalize(v_n);
		vec3 T = normalize(v_t);
		vec3 N = normalize(T * nt.x + cross(N0, T) * nt.y + N0 * nt.z);
		vec3 V = INV_VIEW_MATRIX[2].xyz;

		float state = mod(v_state.w, 10.0);
		src = mix(src, vec3(0.36, 0.12, 0.02), 0.6 * step(0.5, state) * step(state, 1.5));      // brennt
		src = mix(src, vec3(0.30, 0.06, 0.36), 0.5 * step(1.5, state) * step(state, 2.5));      // markiert
		src = mix(src, vec3(0.14, 0.24, 0.36), 0.5 * step(2.5, state) * step(state, 3.5));      // erschüttert
		src = mix(src, vec3(0.36, 0.30, 0.12), 0.5 * step(3.5, state) * step(state, 4.5));      // gefesselt
		src = mix(src, vec3(0.08, 0.075, 0.07), 0.6 * step(4.5, state));                        // verlangsamt

		float L = max(v_fire.w, step(9.5, v_state.w) * 0.35);
		float in_light = smoothstep(0.0, 0.6, L);
		float nl = max(dot(N, v_fire.xyz) * 0.75 + 0.25, 0.0);
		vec3 warm = mix(vec3(0.36, 0.46, 0.62), mix(vec3(1.0, 0.40, 0.17), vec3(1.0, 0.62, 0.36), smoothstep(0.4, 1.0, L)), smoothstep(0.05, 0.5, L));
		vec3 H = normalize(v_fire.xyz + V);
		float spec = pow(max(dot(N, H), 0.0), 18.0) * (1.0 - orm.g) * 0.9;
		vec3 fire = warm * in_light * (nl * nl * 1.7 + spec);
		float sky = pow(max(dot(N, SKY) * 0.72 + 0.28, 0.0), 1.4);
		vec3 amb = mix(vec3(0.16, 0.19, 0.235) + vec3(0.54, 0.55, 0.55) * sky, (vec3(0.046, 0.055, 0.060) + vec3(0.120, 0.145, 0.155) * sky) * moon, night);
		float rim = pow(1.0 - clamp(dot(N0, V), 0.0, 1.0), 3.0) * smoothstep(-0.1, 0.4, dot(N, SKY));
		vec3 col = src * (amb + fire) * mix(0.45, 1.0, orm.r) * 1.6;
		col += vec3(0.13, 0.155, 0.165) * rim * moon * mix(1.0, 0.45, in_light) * night;         // Mond am Umriss: die Masse bleibt lesbar
		col *= mix(0.35, 1.0, smoothstep(0.0, 0.75, v_pos.y));                                    // unten im Gedränge dunkel
		col = mix(col, mix(vec3(0.190, 0.222, 0.212), vec3(0.090, 0.110, 0.115) * moon + warm * in_light * 0.08, night), 0.55 * smoothstep(0.7, 0.0, v_pos.y));   // die Füße stehen im Nebel
		vec3 glow = texture(glow_tex, UV).rgb;
		col += glow * mix(1.1, 2.2, in_light) * (1.0 - gone);
		col = mix(col, vec3(1.0, 0.42, 0.12), v_state.y * 0.55);
		col = mix(col, vec3(0.12, 0.115, 0.11) * (0.3 + in_light), smoothstep(0.0, 0.35, gone));
		col += vec3(1.6, 0.45, 0.08) * smoothstep(0.10, 0.0, edge) * step(0.001, gone);         // Glutkante beim Zerfall
		col = mix(col, vec3(0.088, 0.110, 0.114), v_far * 0.95 * (1.0 - step(0.001, gone)));
		ALBEDO = film(col * 1.12);
		ALPHA = 1.0;
	}
#endif
}
