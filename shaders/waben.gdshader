// Wabenfeld eines Angriffs (22.12., Max: „noch nicht smooth“): ein zusammenhängendes Feld statt einzelner Kacheln.
// Beim Ausholen (t < 0) kriecht Glut vom Helden her in Umriss und Bodenrisse, beim Schlag läuft EINE Front darüber
// (arrive, gleiche Uhr wie die Effekte in ash_fx.gd), danach verglüht der Boden und bleibt kurz verkohlt.
// COLOR.rgb Schadensfarbe, COLOR.a eigene Verzögerung (s, Sprungkette); UV.x Abstand zur Kante, UV.y 1 = Außenrand.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "asche_fx.gdshaderinc"
uniform float t = -1.0;        // s seit dem Schlag, < 0: holt noch aus
uniform float charge = 0.0;    // 0 … 1 Ausholen
uniform float fade = 1.0;
uniform float foe = 0.0;       // 1: Angriff eines Gegners – Umriss blutrot und sofort ganz da, wie warnung.gdshader
uniform bool lines = false;    // nur feine weiße Linien (Stufenaufstieg)
uniform vec2 origin;
uniform vec2 dir = vec2(1.0, 0.0);
uniform bool sweep_angle = false;   // Front dreht sich um den Helden, sonst läuft sie nach außen
uniform float lo = 0.0;
uniform float hi = 1.0;
uniform float sweep = 0.2;
uniform float hit = 0.0;
varying vec2 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = wp - origin;
	float key = sweep_angle ? atan(dir.y * p.x - dir.x * p.y, dot(dir, p)) : length(p);
	float k = clamp((key - lo) / (hi - lo), 0.0, 1.0);
	float s = t - (hit + sweep * k + COLOR.a);   // s seit die Front hier war
	float e = UV.x;
	if (lines) {
		float env = smoothstep(0.0, 0.05, s) * (1.0 - smoothstep(0.05, 0.5, s));
		ALBEDO = vec3(1.0);
		ALPHA = env * (1.0 - smoothstep(0.015, 0.05, e));
	} else {
		float n = texture(noise_tex, wp * 0.13).r;
		float fine = texture(noise_tex, wp * 0.41 + 0.3).r;
		float crack = 1.0 - smoothstep(0.0, 0.05, abs(n * 0.6 + fine * 0.4 - 0.5));
		float rag = e + (fine - 0.5) * 0.10;
		float line = mix(0.10 * (1.0 - smoothstep(0.0, 0.04, e)), 1.0 - smoothstep(0.015, 0.065, rag), UV.y);
		float halo = UV.y * exp(-e * 3.5);
		vec3 tier = COLOR.rgb;
		float tier_heat = 0.55 + 0.45 * smoothstep(0.0, 1.0, tier.b * 1.4 + (1.0 - tier.g));   // mehr Schaden: heißer
		// Ausholen: die Glut kriecht mit dem Laden nach außen und atmet
		float lit = smoothstep(0.0, 0.35, charge * 1.35 - k);
		float wind = lit * (0.35 + 0.65 * charge * charge) * (1.0 - smoothstep(0.0, 0.10, s));
		float heat = wind * (line * 0.72 + halo * 0.22);
		// Schlag: helle Front, dahinter kühlt der Boden ab
		float on = smoothstep(-0.05, 0.02, s);
		float front = smoothstep(-0.07, 0.0, s) * exp(-max(s, 0.0) * 22.0);
		float cool = on * exp(-max(s, 0.0) * 6.0);
		heat = max(heat, front * (0.20 + 0.45 * fine + crack * 0.4) * tier_heat);
		heat = max(heat, cool * (crack * 0.55 + line * 0.6 + halo * 0.15) * tier_heat);
		vec3 hot = glut(clamp(heat, 0.0, 1.0));
		hot = mix(hot, tier * tier * (heat * 1.5) + hot * 0.25, 0.55 * (1.0 - smoothstep(0.75, 1.0, heat)));   // Schadensfarbe bleibt lesbar
		float scorch = on * 0.32 * (1.0 - smoothstep(0.15, 0.85, s)) * smoothstep(0.3, 0.6, n * 0.5 + fine * 0.5);
		float a = smoothstep(0.02, 0.45, heat);
		if (foe > 0.0) {
			float near = smoothstep(0.75, 1.0, charge);
			float rim = UV.y * (1.0 - smoothstep(0.03, 0.09, e));
			float wave = k < charge ? exp(-(charge - k) * 6.0) : 0.0;
			float before = (1.0 - smoothstep(-0.02, 0.05, s)) * smoothstep(0.0, 0.12, charge);
			vec3 red = mix(vec3(0.42, 0.012, 0.03), vec3(1.0, 0.16, 0.14), max(rim * 0.75, near * wave));
			hot = mix(hot, red, before);
			a = mix(a, clamp(rim * (0.7 + 0.3 * near) + 0.10 + 0.05 * fine + 0.5 * wave * charge, 0.0, 0.9), before);
		}
		ALBEDO = hot;
		ALPHA = clamp(max(a, scorch), 0.0, 0.95) * fade;
	}
}
