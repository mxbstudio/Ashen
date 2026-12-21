// Basaltsäulen (Look-Prototyp 36. Chat, große Mauer 37. Chat). Seiten mit Säulenrillen (basalt_seite), Köpfe rau
// (basalt_kopf), dunkle Tusche-Kanten an jeder Säulenkante. Mesh aus scripts/look/basalt.gd:
// UV.x = Meter um die Säule (+ Zufall), UV.y = Breite der Seitenfläche,
// UV2.x = Abstand zur Kante (Seite: Meter quer, Kopf: Meter zum Rand), UV2.y = 1 auf dem Kopf, sonst −Kopfhöhe,
// COLOR.g = Helligkeit der Säule.
// Große Mauer: oberhalb cut_y abgeschnitten (Held draußen), die Schnittfläche ist dunkel (Rückseiten);
// Loch um den Helden (hole_r), wo die Mauer ihn verdecken würde – gerastert, damit sie undurchsichtig bleibt.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/basalt.gdshaderinc"
