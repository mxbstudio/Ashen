shader_type canvas_item;
// Das Bild des besten Augenblicks: unten und an den Seiten weggebrannt, schmaler Glutsaum an der Kante.
uniform float burn = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return n(p) * 0.5 + n(p * 2.1) * 0.27 + n(p * 4.3) * 0.15 + n(p * 9.1) * 0.08; }
void fragment() {
	float r = fbm(UV * vec2(7.0, 6.0)) - 0.5;
	float keep = (0.90 - UV.y) + r * 0.34;      // > 0 = Bild
	keep = min(keep, burn * 2.0 - 1.0 + r);
	vec3 c = texture(TEXTURE, UV).rgb;
	float side = smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.90, UV.x);
	c *= mix(0.55, 1.0, side) * smoothstep(-0.12, 0.30, UV.y);
	c *= smoothstep(0.0, 0.16, keep);
	float rim = exp(-abs(keep - 0.012) * 130.0) * smoothstep(0.35, 0.7, fbm(UV * vec2(15.0, 5.0) + 3.0));
	c += vec3(1.0, 0.30, 0.05) * rim * 0.9;
	COLOR = vec4(c, max(step(0.0, keep), rim));
}
