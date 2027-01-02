// Aschefahnen (MultiMesh, Karten zur Kamera): schießen aus der Wabe, wenn die Front ankommt, unten Glut, oben Rauch.
// INSTANCE_CUSTOM: x Ankunft (s), y Zufall, z Glut 0 … 1. fall > 0: Glutbrocken, die in `fall` s vom Himmel stürzen.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "asche_fx.gdshaderinc"
uniform float age = 0.0;
uniform float life = 0.65;
uniform float fall = 0.0;
varying flat vec4 inst;
varying float k;

void vertex() {
	inst = INSTANCE_CUSTOM;
	if (fall > 0.0) {   // Karte liegt in Flugrichtung (local y), kommt zur Zeit x am Fuß an
		k = clamp((age - inst.x + fall) / fall, 0.0, 1.0);
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX.x, VERTEX.y + (1.0 - k) * 4.0, VERTEX.z, 1.0));
	} else {
		k = clamp((age - inst.x) / life, 0.0, 1.0);
		float up = 1.0 - pow(1.0 - k, 3.0);
		vec3 base = MODEL_MATRIX[3].xyz;
		float w = length(MODEL_MATRIX[0].xyz) * mix(0.55, 1.25, up);
		float h = length(MODEL_MATRIX[1].xyz) * (0.15 + up);
		vec3 world = base + INV_VIEW_MATRIX[0].xyz * VERTEX.x * w + vec3(0.0, VERTEX.y * h, 0.0);
		POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
	}
}

void fragment() {
	if (k <= 0.0 || k >= 1.0) {
		discard;
	}
	float x = UV.x * 2.0 - 1.0;
	float y = 1.0 - UV.y;   // 0 unten, 1 oben
	float n = texture(noise_tex, vec2(UV.x * 0.32 + inst.y, y * 0.30 - age * 0.55 + inst.y * 5.0)).r;
	float fine = texture(noise_tex, vec2(UV.x * 0.8 + inst.y * 2.0, y * 0.7 - age * 1.1)).r;
	float m = n * 0.6 + fine * 0.4;
	if (fall > 0.0) {   // Kopf unten glühend, Schweif aus Asche
		float body = 1.0 - smoothstep(0.15, 1.0, abs(x) / max(0.15 + 0.85 * (1.0 - y), 0.01));
		float heat = (1.0 - smoothstep(0.0, 0.55, y + (fine - 0.5) * 0.5)) * (0.4 + 0.7 * body);
		ALBEDO = glut(heat) + vec3(0.09, 0.08, 0.075) * fine * (1.0 - heat);
		ALPHA = body * smoothstep(0.25, 0.5, m + 0.3 * (1.0 - y)) * smoothstep(0.0, 0.2, k);
	} else {
		float wide = mix(0.45, 1.0, y);
		float body = 1.0 - smoothstep(0.05, 1.0, abs(x + (n - 0.5) * 0.7) / wide);
		float thick = body * (1.0 - smoothstep(0.25, 0.95, y)) * smoothstep(0.0, 0.18, y);
		float dens = smoothstep(0.0, 0.4, thick * (0.25 + 1.6 * m) - 0.35 - 0.4 * k);
		float heat = inst.z * (1.0 - smoothstep(0.0, 0.75, y + k * 0.7 + (fine - 0.5) * 0.6)) * (1.2 - k);
		ALBEDO = glut(heat) + vec3(0.12, 0.108, 0.1) * smoothstep(0.35, 0.7, fine) * (1.0 - heat);
		ALPHA = clamp(dens * (1.0 - k * k), 0.0, 0.85);
	}
}
