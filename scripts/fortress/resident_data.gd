## Bewohner mit Eigenleben (v0.3): Namen, Eigenschaften, Stimmung (nur Daten und kleine Helfer).
class_name ResidentData
extends RefCounted

const NAMES := ["Edith", "Jory", "Maud", "Tobin", "Gwen", "Anselm", "Wynne", "Conrad", "Isolde", "Bertram",
		"Lettice", "Rupert", "Agnes", "Wat", "Freya", "Godric", "Elsa", "Oswin", "Martha", "Hob",
		"Bridget", "Lawrence", "Hilda", "Matthew", "Odelia", "Jasper", "Rose", "Aldric", "Wendel", "Ivy",
		"Ottilie", "Robin", "Joan", "Florian", "Thea", "Edwin"]
const WOMEN := ["Edith", "Maud", "Gwen", "Wynne", "Isolde", "Lettice", "Agnes", "Freya", "Elsa", "Martha", "Bridget",
		"Hilda", "Odelia", "Rose", "Ivy", "Ottilie", "Joan", "Thea"]

## 24.12.: Körper in assets/look/bewohner – die erste Eigenschaft bestimmt ihn, dazu Mann oder Frau; Kinder haben einen eigenen.
static func look(n: String, traits: Array, child: bool) -> String:
	return ("kind" if child else (str(traits[0]) if not traits.is_empty() and TRAITS.has(traits[0]) else "flink")) + ("_w" if is_woman(n) else "_m")


## Gesicht im Bewohner-Menü (assets/ui/koepfe): je Körper zwei, der Name entscheidet, welches.
static func portrait(n: String, traits: Array, child: bool) -> String:
	return "koepfe/" + look(n, traits, child) + ("2" if n.hash() % 2 else "")


## 42. Chat: Frau oder Mann (für den Körper), „Hanna II“ zählt wie „Hanna“.
static func is_woman(n: String) -> bool:
	return n.get_slice(" ", 0) in WOMEN


## Eigenschaften: [Name, Wirkung]
const TRAITS := {
	"flink": ["Swift", "walks 15 % faster"],
	"kraeftig": ["Strong", "carries 2 more per trip"],
	"zaeh": ["Tough", "+50 % health"],
	"schuetze": ["Good Shot", "bow and wall: double damage"],
	"fleissig": ["Diligent", "works 25 % faster"],
	"genuegsam": ["Frugal", "eats only half as much"],
	"vielfrass": ["Glutton", "eats twice as much"],
	"prediger": ["Preacher", "lifts everyone's mood, calms the hero by the fire"],
	"kraenklich": ["Sickly", "−25 % health, heals slowly"],
	"feuerhueter": ["Firekeeper", "the fire needs 10 % less wood"],
	"aengstlich": ["Fearful", "won't go outside when the mood is bad"],
}

## Häufigkeit beim Würfeln (gute und schlechte Eigenschaften gemischt)
const WEIGHTS := {"flink": 3, "kraeftig": 3, "zaeh": 3, "schuetze": 3, "fleissig": 3, "genuegsam": 2,
		"vielfrass": 2, "prediger": 1, "kraenklich": 2, "feuerhueter": 1, "aengstlich": 2}

const OPPOSITES := [["genuegsam", "vielfrass"], ["zaeh", "kraenklich"]]


static func trait_name(t: String) -> String:
	return TRAITS[t][0] if TRAITS.has(t) else t


static func trait_desc(t: String) -> String:
	return TRAITS[t][1] if TRAITS.has(t) else ""


## Ein Name, der in der Festung noch nicht vergeben ist.
static func pick_name(rng: RandomNumberGenerator, taken: Array) -> String:
	var free := NAMES.filter(func(n): return not taken.has(n))
	for n in [" II", " III", " IV", " V"]:
		if free.is_empty():
			free = NAMES.map(func(x): return x + n).filter(func(x): return not taken.has(x))
	return free[rng.randi() % free.size()]


## 1 Eigenschaft, manchmal 2 (nie zwei gegensätzliche).
static func roll_traits(rng: RandomNumberGenerator) -> Array:
	var out := [_weighted(rng)]
	if rng.randf() < 0.35:
		var second := _weighted(rng)
		var clash: bool = second == out[0]
		for pair in OPPOSITES:
			if pair.has(second) and pair.has(out[0]):
				clash = true
		if not clash:
			out.append(second)
	return out


## 19.12.: Klugheit 1–5 (die meisten 2–4, selten ganz klug oder ganz einfältig).
static func roll_wits(rng: RandomNumberGenerator) -> int:
	var r := rng.randf()
	return 1 if r < 0.1 else (2 if r < 0.3 else (3 if r < 0.7 else (4 if r < 0.9 else 5)))


static func _weighted(rng: RandomNumberGenerator) -> String:
	var total := 0
	for k in WEIGHTS:
		total += WEIGHTS[k]
	var r := rng.randi() % total
	for k in WEIGHTS:
		r -= WEIGHTS[k]
		if r < 0:
			return k
	return "flink"


static func mood_word(mood: float) -> String:
	if mood >= 75.0:
		return "confident"
	if mood >= 45.0:
		return "composed"
	if mood >= 25.0:
		return "downcast"
	return "desperate"


static func mood_color(mood: float) -> Color:
	if mood >= 75.0:
		return Color(0.6, 1, 0.6)
	if mood >= 45.0:
		return Color(0.95, 0.9, 0.8)
	if mood >= 25.0:
		return Color(1, 0.75, 0.45)
	return Color(1, 0.35, 0.3)
