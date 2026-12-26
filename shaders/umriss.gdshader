// Umriss verdeckter Figuren (25.12., Max: „deutlich erkennbare Umrisse“ statt durchsichtiger Bäume). Zwei Durchgänge nach der
// Aschewelt (scripts/look/umriss.gd): erst die Fläche (der Stencil merkt sich, wo die Figur ist), dann mit „#define LINE“
// die um wenige Bildpunkte aufgeblasene Figur ohne diese Fläche – übrig bleibt eine saubere Linie außen herum.
// Sichtbar ist beides nur dort, wo etwas deutlich vor der Figur steht (Tiefe des fertigen Bilds).
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#ifdef LINE
stencil_mode read, compare_not_equal, 1;
#else
stencil_mode read, write, compare_not_equal, 1;   // je Bildpunkt nur einmal, auch wo Teile übereinander liegen
#endif

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 color : source_color = vec3(1.0);
uniform float width = 3.0;        // Bildpunkte bei 1080 Höhe
uniform float veil = 0.14;

void vertex() {
	vec4 c = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
#ifdef LINE
	vec2 n = (MODELVIEW_NORMAL_MATRIX * NORMAL).xy;
	c.xy += n / max(length(n), 0.001) * width * 2.0 / 1080.0 * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * c.w;
#endif
	POSITION = c;
}

void fragment() {
	ivec2 q = ivec2(FRAGCOORD.xy);   // das Nächste von vier Bildpunkten: vor dem Helden ist die Mauer gerastert (basalt.gdshader)
	float d = max(max(texelFetch(depth_tex, q, 0).r, texelFetch(depth_tex, q + ivec2(1, 0), 0).r),
			max(texelFetch(depth_tex, q + ivec2(0, 1), 0).r, texelFetch(depth_tex, q + ivec2(1, 1), 0).r));
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
	float front = v.z / v.w - VERTEX.z;   // m: so weit steht etwas davor
	ALBEDO = color;
#ifdef LINE
	ALPHA = step(0.45, front);
#else
	ALPHA = veil * step(0.45, front);
#endif
}
