// Gemalte Landschaft (scripts/look/riesen.gd, nur Ashen V2): Stücke aus Max' Vorbild als flache Bilder. Licht, Linien und Dunst legt
// tusche.gdshader darüber. INSTANCE_CUSTOM: Ausschnitt im Atlas; COLOR: r gespiegelt, g gehört zur Mauer, b Dunst, a im Boden versenkt
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D bild : filter_linear_mipmap;
uniform float weg = 0.0;           // 1 = Held ist draußen: Die Mauer löst sich auf, sonst verdeckt sie ihn (world.gd)
varying flat vec4 rect;
varying flat vec4 col;
varying float hoch;                 // m über dem Boden
uniform vec3 dunst = vec3(0.22, 0.33, 0.34);

void vertex() {
	rect = INSTANCE_CUSTOM;
	col = COLOR;
	hoch = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	if (col.g * weg >= 1.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec2 uv = rect.xy + vec2(mix(UV.x, 1.0 - UV.x, step(0.5, col.r)), UV.y) * rect.zw;
	vec4 c = texture(bild, uv);
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	float zacken = 0.55 * abs(fract(UV.x * 7.3) * 2.0 - 1.0) + 0.35 * abs(fract(UV.x * 19.7) * 2.0 - 1.0);   // kein gerader Strich am Boden
	if (c.a < 0.5 || hoch < zacken * col.a || grain < weg * col.g) {
		discard;
	}
	ALBEDO = mix(c.rgb, dunst, col.b * smoothstep(-1.0, 9.0, hoch + 5.0));
}
