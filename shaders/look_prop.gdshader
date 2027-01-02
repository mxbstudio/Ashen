// Look-Prototyp: gemaltes Bild auf grobem Proxy, "Project from View" in Echtzeit.
// Das Bild wird entlang der (festen) Kamerarichtung auf den Proxy gelegt: aus Kamerasicht sieht man genau
// die Zeichnung, der Proxy liefert Tiefe (Verdeckung), Licht und Schatten.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/look_prop.gdshaderinc"
