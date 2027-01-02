// Gemeinsam für pilz.gdshader (Körper) und pilz_glut.gdshader (Leuchten). UV.x = Nässe, UV2.y = 1 auf dem Hut.
varying vec3 w;
// Risse vom Rand zur Mitte: UV.y = Winkel (0…1), UV2.x = Abstand von der Mitte (0…1), warp = Verzerrung
float crack(vec2 uv, vec2 uv2, float warp, out float edge){
	float k=uv.y*5.0+warp+w.x*3.0;
	float s=abs(fract(k)-0.5)*2.0;
	float len=fract(sin(floor(k)*12.9+3.0)*437.5);   // jeder Riss verschieden lang
	float r=smoothstep(0.35+0.5*len,1.0,uv2.x);
	float open=0.015+0.17*r*r;
	edge=smoothstep(open+0.22,open,s)*uv2.y*smoothstep(0.25+0.45*len,0.6+0.4*len,uv2.x);
	return smoothstep(open,open*0.2,s)*uv2.y*smoothstep(0.3+0.45*len,0.5+0.45*len,uv2.x);
}
