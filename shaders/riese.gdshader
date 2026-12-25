// Riesenstämme aus Max' Vorbild (scripts/look/riesen.gd, nur Ashen V2): Die gemalte Rinde liegt so auf dem Stamm, wie man sie im Bild
// sieht: quer von der linken bis zur rechten Stammkante, denn die Kamera dreht nie. UV: x Halbmesser hier (0 = Ast/Pilz), y Ton
// INSTANCE_CUSTOM: x Bahn in rinde.webp, y abgebrochen in dieser Höhe (0 = ganz)
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D rinde_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 cam_right = vec3(1.0, 0.0, 0.0);
uniform float cut_y = 10000.0;      // Klippe abgeschnitten (world.gd)
const float LONG[4] = float[](3.58, 14.67, 1.83, 3.58);   // Höhe je Breite der Bahnen
varying vec3 wpos;
varying float across;
varying flat float lane;
varying flat float size;
varying flat float broken;
varying flat float cut;

void vertex() {
	size = length(MODEL_MATRIX[1].xyz);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	across = dot(wpos - MODEL_MATRIX[3].xyz, cam_right) / (size * max(UV.x, 0.01));
	lane = INSTANCE_CUSTOM.x;
	broken = INSTANCE_CUSTOM.y;
	cut = MODEL_MATRIX[3].z > -14.0 ? cut_y : 10000.0;
}

void fragment() {
	float jag = 0.9 * abs(fract(across * 2.3) * 2.0 - 1.0) + 0.5 * fract(across * 7.7);
	if (wpos.y > cut || (broken != 0.0 && wpos.y > broken - jag)) {
		discard;
	}
	vec3 c = vec3(0.075, 0.07, 0.085);   // Äste
	if (UV.x > 0.02) {
		float k = 1.0 / (2.0 * size * LONG[int(lane + 0.5)]);
		c = textureGrad(rinde_tex, vec2((lane + 0.5 + 0.44 * clamp(across, -1.0, 1.0)) / 4.0, -wpos.y * k + lane * 0.31),
				vec2(dFdx(across) * 0.11, -dFdx(wpos.y) * k), vec2(dFdy(across) * 0.11, -dFdy(wpos.y) * k)).rgb * 1.3;
	} else if (UV.y > 0.5) {
		c = vec3(0.34, 0.235, 0.20) * UV.y;   // Baumpilze
	}
	ALBEDO = FRONT_FACING ? pow(c, vec3(2.2)) * 1.9 : vec3(0.004);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
