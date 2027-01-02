// Was sich im nassen Boden der Gruft spiegelt: zweiter Durchgang über gruft_boden.gdshader. Flammen und Lampen rechnet er selbst;
// mit „#define MIRROR“ (Config.reflections) läuft dazu ein Strahl durch das Tiefenbild und holt die Farbe von dem, was er trifft.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled;
#include "res://shaders/gruft_nass.gdshaderinc"
#ifdef MIRROR
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#ifdef SPAR
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
const int STEPS = 16;
#else
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
const int STEPS = 28;
#endif
#endif
uniform vec4 lights[48];           // wie darkness.gdshader
uniform int light_count = 0;
varying vec3 wp;
varying vec3 w;
varying float top;
void vertex() {
	wp = VERTEX;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	top = step(0.5, NORMAL.y);
}
void fragment() {
	float n = texture(noise_tex, wp.xz*0.07).r;
	float n2 = texture(noise_tex, wp.xz*0.31+0.3).g;
	vec4 q = texture(stone_tex, wp.xz / 3.4 + COLOR.gb * 7.0);
	float groove = 1.0 - smoothstep(0.015, 0.09, UV.x - n2*0.05);
	float pool = pool_at(n, n2, q.b, groove) * (1.0 - ash_at(wp.xz, n, n2));
	if (top < 0.5) discard;
	vec3 v = -normalize(INV_VIEW_MATRIX[2].xyz);
	vec2 rip = (texture(noise_tex, wp.xz * 0.35 + TIME * vec2(0.010, 0.006)).rg - 0.5) * 0.035;
	vec3 mir = normalize(mix(normalize(vec3((q.r - 0.5) * 0.5, 1.0, (q.g - 0.5) * 0.5)), vec3(rip.x, 1.0, rip.y), pool));
	vec3 ray = reflect(v, mir);
	vec3 away = normalize(vec3(v.x, 0.0, v.z));
	vec2 side = vec2(-away.z, away.x);
	vec3 gloss = vec3(0.0);
	vec3 back = vec3(0.004, 0.005, 0.006);
	for (int i = 0; i < light_count; i++) {   // Flammen stehen kopf im Wasser, auf rauem Stein verwaschen
		vec2 dv = lights[i].xy - w.xz;
		float kind = lights[i].w;
		if (dot(dv, dv) > 64.0 || kind > 9.5) continue;
		vec3 c = kind > 2.5 ? vec3(0.78, 0.72, 0.62) : vec3(1.0, 0.42, 0.11);
		float att = pow(1.0 - length(dv) / 8.0, 2.0);
		float go = dot(dv, away.xz) / max(dot(ray.xz, away.xz), 0.05);
		if (kind < 2.5 && go > 0.0) {
			float y = (ray.y * go - 1.05) / 1.7;
			float soft = mix(0.5, 0.05, pool);
			float x = abs(dot(dv - ray.xz * go, side) + (texture(noise_tex, vec2(y * 0.3, y * 0.28 - TIME * 0.35)).r - 0.5) * 0.8 * clamp(y, 0.0, 1.0));
			float wide = 0.42 * mix(1.0, 0.12, clamp(y, 0.0, 1.0));
			gloss += c * smoothstep(wide + soft, wide * 0.25, x) * smoothstep(1.05 + soft * 0.5, 0.4, y) * smoothstep(-0.05 - soft, 0.12, y) * mix(0.10, 1.3, pool);
		}
		float hn = max(dot(mir, normalize(normalize(vec3(dv.x, 1.6, dv.y)) - v)), 0.0);
		gloss += c * att * (pow(hn, mix(24.0, 240.0, pool)) * mix(0.35, 1.1, pool) + pow(hn, 8.0) * 0.07);
	}
#ifdef MIRROR
	mat4 pv = PROJECTION_MATRIX * VIEW_MATRIX;
	vec3 at = (pv * vec4(w + vec3(0.0, 0.03, 0.0), 1.0)).xyz;
	vec3 by = (pv * vec4(ray, 0.0)).xyz;
	float per_m = (pv * vec4(v, 0.0)).z;
	float far = 0.0;
	float last = 0.0;
	float hit = 0.0;
	float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	for (int i = 0; i < STEPS; i++) {
		far = 0.06 + 9.0 * pow((float(i) + jit) / float(STEPS), 1.6);
		vec3 k = at + by * far;
		vec2 uv = k.xy * 0.5 + 0.5;
		if (uv.y > 1.0 || uv.x < 0.0 || uv.x > 1.0) break;
		float gone = (k.z - (textureLod(depth_tex, uv, 0.0).r * 2.0 - 1.0)) / per_m;
		if (gone > 0.0 && gone < 0.35 + (far - last) * 1.3) { hit = 1.0; break; }
		last = far;
	}
	if (hit > 0.5) {
		float past = 0.0;
		for (int i = 0; i < 5; i++) {
			float mid = (last + far) * 0.5;
			vec3 k = at + by * mid;
			float gone = (k.z - (textureLod(depth_tex, k.xy * 0.5 + 0.5, 0.0).r * 2.0 - 1.0)) / per_m;
			if (gone > 0.0) { far = mid; past = gone; } else last = mid;
		}
		hit = smoothstep(0.45, 0.15, past) * smoothstep(0.15, 0.4, ray.y);   // an Kanten geht der Strahl dahinter vorbei und trifft nichts
		vec2 uv = (at + by * far).xy * 0.5 + 0.5;
		back = mix(back, textureLod(screen_tex, uv, mix(2.5, 0.5, pool)).rgb * 1.5, hit * smoothstep(9.0, 6.0, far) * smoothstep(1.0, 0.92, uv.y));
	}
	float a = mix(0.18 * step(0.01, wet) * (1.0 - ash_at(wp.xz, n, n2)), 0.72, pool) * mix(0.3, 1.0, hit);
#else
	float a = 0.12 * pool;
#endif
	ALBEDO = back * a + gloss;
	ALPHA = a;
}
