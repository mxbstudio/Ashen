## Schützensteg über dem Tor (37. Chat, ersetzt den Wehrgang): ein Holzsteg in der Schlucht, 6,8 m hoch, an der
## Außenseite der Klippe. Für Bewohner wie ein Wachturm: unten work_spot() (Leiter), oben die Posten.
## Plätze: 2 je Torstufe (fortress.nest_posts). 48. Chat: zu sehen ist der Steg im Tor-Modell (gate.gd, wächst je Stufe).
extends Node3D

const TOP := 6.8                   # Höhe des Stegs (knapp über dem Tor, unter der Schnitthöhe draußen)
const FRONT_Z := -12.9             # vordere Reihe (Norden)
const BACK_Z := -12.1
const POST_X := [-0.8, 0.8, -2.2, 2.2]

var kind := "gatenest"
var built := true
var level := 1


## Fuß der Leiter (im Tordurchgang, innen).
func work_spot() -> Vector3:
	return Vector3(-2.3, 0, -10.9)


## Platz i oben auf dem Steg: erst die vordere Reihe.
func post(i: int) -> Vector3:
	return Vector3(POST_X[i % 4], TOP, FRONT_Z if i < 4 else BACK_Z)
