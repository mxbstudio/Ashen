// Gemeinsamer Teil der Asche-Skills (22.12.): Farbverlauf kalte Asche → Glut → Weißglut und das Rauschen.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float pale = 0.0;   // 1: fahles Knochenlicht statt Glut (Licht-Skills)

vec3 glut(float h) {
	vec3 c = mix(vec3(0.014, 0.012, 0.012), vec3(0.24, 0.022, 0.006), smoothstep(0.05, 0.4, h));
	c = mix(c, vec3(0.9, 0.2, 0.025), smoothstep(0.4, 0.75, h));
	c = mix(c, vec3(1.0, 0.72, 0.36), smoothstep(0.8, 1.0, h));
	vec3 bone = mix(vec3(0.014, 0.013, 0.012), vec3(0.17, 0.145, 0.105), smoothstep(0.05, 0.45, h));
	bone = mix(bone, vec3(0.62, 0.55, 0.42), smoothstep(0.45, 0.8, h));
	return mix(c, mix(bone, vec3(1.0, 0.97, 0.88), smoothstep(0.8, 1.0, h)), pale);
}
