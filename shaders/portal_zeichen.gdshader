// Zeichen eines Portals in der Karte am Dorffeuer (ui/portal_map.gd): offen ein brennender Riss, zu eine kalte Narbe im Stein.
shader_type canvas_item;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float open = 1.0;
uniform float seed = 0.0;
uniform float aspect = 0.62;       // Breite / Höhe

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0 * aspect, -2.0);
	float t = TIME;
	float y = p.y / 0.86;
	float axis = (texture(noise_tex, vec2(seed, p.y * 0.19 + seed * 3.0)).r - 0.5) * 0.42;
	float lens = pow(max(1.0 - y * y, 0.0), 0.8) * (1.0 - 0.18 * y);
	float w = lens * mix(0.012, 0.25, open) + lens * open * (texture(noise_tex, vec2(sign(p.x - axis) * 0.3 + seed, p.y * 0.4 - t * 0.05)).g - 0.5) * 0.13;
	float d = abs(p.x - axis) - w + step(1.0, abs(y)) * 0.4;
	float n = texture(noise_tex, vec2(p.x * 0.5 + seed, p.y * 0.35 - t * 0.09)).r;
	float inside = smoothstep(0.02, -0.03, d);
	vec3 stone = vec3(0.020, 0.023, 0.025) + 0.022 * texture(noise_tex, UV * vec2(0.5, 0.8) + seed).b;
	vec3 fire = vec3(0.015, 0.008, 0.006) + vec3(0.75, 0.16, 0.025) * smoothstep(0.35, 0.8, n) * smoothstep(-0.28, 0.0, d);
	vec3 c = mix(stone, fire, inside * open);
	c += (vec3(1.0, 0.74, 0.44) * exp(-abs(d) * 75.0) + vec3(0.85, 0.24, 0.04) * exp(-abs(d) * 16.0) * 0.55) * open * smoothstep(1.06, 0.8, abs(y));
	c += vec3(0.40, 0.085, 0.014) * exp(-max(d, 0.0) * 6.5) * open * (0.35 + 0.9 * n) * smoothstep(1.25, 0.7, abs(y));
	c += vec3(0.24, 0.30, 0.33) * exp(-abs(d) * 48.0) * (1.0 - open) * lens * (0.4 + 0.8 * n);   // Narbe
	vec2 b = abs(UV - 0.5) * 2.0;
	float frame = smoothstep(1.0, 0.86, b.x) * smoothstep(1.0, 0.93, b.y);
	COLOR = vec4(c, frame);
}
