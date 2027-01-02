// Stille vor einer Combo: der Bildrand sinkt ins Schwarz, kurzes Aufglühen beim Einschlag.
shader_type canvas_item;
uniform float dark = 0.0;
uniform float flash = 0.0;
uniform vec2 mid = vec2(0.5);
uniform vec2 aspect = vec2(1.0);   // Bildmaß ÷ kurze Seite

void fragment() {
	float d = length((UV - mid) * aspect);
	float a = dark * smoothstep(0.16, 0.75, d) * 0.92;
	float f = flash * (1.0 - smoothstep(0.0, 0.8, d)) * 0.35;
	COLOR = vec4(vec3(1.0, 0.62, 0.3) * f / max(a + f, 0.001), clamp(a + f, 0.0, 1.0));
}
