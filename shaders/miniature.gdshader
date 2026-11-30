// Miniatur-Look (Wunsch Max): Die Mitte (um den Helden) ist scharf, nach außen wird das Bild unscharf –
// wie bei einem Foto von einer Modelleisenbahn (Tilt-Shift). Dazu etwas kräftigere Farben.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float inner = 0.22;      // bis zu diesem Abstand von der Mitte ist alles scharf (Anteil der Bildbreite)
uniform float outer = 0.55;      // ab hier volle Unschärfe
uniform float blur = 7.0;        // Unschärfe in Bildpunkten am Rand
uniform float saturation = 1.18;
uniform float contrast = 1.05;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 d = uv - vec2(0.5, 0.45);
	d.y *= px.x / px.y;            // Abstand in Bildbreiten (rund, nicht oval)
	float b = smoothstep(inner, outer, length(d));
	vec3 col = texture(screen_tex, uv).rgb;
	if (b > 0.01) {
		float r = b * blur;
		float lod = b * 1.5;
		vec3 sum = textureLod(screen_tex, uv, lod).rgb * 2.0;
		float w = 2.0;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.785398 + 0.39;
			vec2 o = vec2(cos(a), sin(a)) * px * r;
			sum += textureLod(screen_tex, uv + o, lod).rgb;
			sum += textureLod(screen_tex, uv + o * 0.5, lod).rgb;
			w += 2.0;
		}
		col = sum / w;
	}
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l), col, saturation);
	col = (col - 0.5) * contrast + 0.5;
	COLOR = vec4(col, 1.0);
}
