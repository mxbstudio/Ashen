# Aschen – Fortschritt

**Dunkle Fläche an Tor und Gebäuden weg, Close rot (2.1., Max mit Bildern zu #655):** Die Aschewelt erkannte Figuren nur am Abstand, darum wurden Tor, Wände und Stämme im Umkreis von knapp 1 m mit abgedunkelt. Jetzt kennzeichnen die Figuren ihre eigenen Bildpunkte (Stencil 2, `Umriss.mark`), und nur die werden dunkel.
Bildzeit am Rechner ohne Grafikkarte unverändert (283 zu 282 ms). Knopf zum Schließen (auch „Back“ an derselben Stelle): rote Schrift (`UiStyle.RED`), ohne Glutfüllung. Geprüft: Vergleich alt/neu an Tor und Schmiede, Tag/Nacht, acht Gegnerarten, zwei Menüs. Offen: Rückmeldung.

**Bauzeit, ein Look für beide Grafikstufen, Intro ohne Schwarzbild (2.1., Rückmeldung Max zu #654):**
**Bauen:** Ausbau, Flügel, Geschoss und vierte Stufe waren mit dem Bezahlen fertig. Jetzt ist jeder Ausbau Bauarbeit: Gerüst ums Haus, Balken, bis zu drei Bauleute, der Held kann mitbauen. Das Gebäude arbeitet dabei weiter, Neues gibt es erst am Ende.
Arbeit = 25 s + 3 s je Einheit Material für einen Bewohner (`build_seconds`, `build_per_good`; vorher 35 s fest), gilt auch für Neubauten. Ein laufender Ausbau wird gespeichert; der Dorfrat plant erst weiter, wenn er steht.
**Grafik:** Full Glory hat jetzt denselben Look wie der Battery Saver (klares Bild ohne Unschärfe, Filmschein und Überstrahlen, gleiche Flocken, gleicher Nebel), nur mit voller Auflösung, freier Bildrate, feineren Schatten und mehr Funken. `look_bloom`, `miniature_blur` gestrichen.
**Intro:** Wer neben die Straße oder zu weit voraus läuft, watet wie gegen eine Strömung und wird sanft zurückgeschoben, statt Schwarzbild und Sprung. Er stirbt dort nicht mehr: Er geht in die Knie, die Laterne treibt alles zurück, er steht am selben Fleck auf. Auch „Stuck – back at the fire“ greift auf der Straße nicht mehr.
Geprüft: ganzes Intro ohne Sprung, Rand und Grenze mit Dash, zwei Läufe bis Tag 8 (14 von 14 Nächten gehalten), Speichern mitten im Ausbau, Bilder beider Grafikstufen. Offen: Rückmeldung zur Bauzeit, Handy-Bildrate in Full Glory.

**Intro „The Lantern Road“ und Talg im ganzen Lauf (2.1., Idee Max, Wahl „Intro und Talg zusammen“, Entwurf https://claude.ai/artifact/NzfZ3wBxcWCqwtFSDSb8M1):** Was nicht beleuchtet ist, hört auf zu existieren; nur Talg aus den Toten hält es fest.
**Intro** (ersetzt Gruft, Glut und Feuer der ersten Nacht): 196 m Straße von den Drowned Stones zum Tor, ängstliche Leute an den Laternen. Jede Laterne eine Lektion im Kampf: ein Skill, Light Arrow und Combo, Dash, Kartenwahl, Reihenfolge in der Leiste, Modifikator, Ernte an der Senke (bis 210 Kriecher in Wellen), einmal Daybreak,
dann heim, die Laternen gehen an, Talg ins Feuer, Tor, neun Angreifer. Erst stirbt die Flamme, dann bricht der Boden. Edda kommt als Rammbock-Träger wieder, die zwei Begleiter ziehen am Morgen ein. Gespeichert an sechs Laternen (Continue setzt dort an), Skip jederzeit, der Tod kostet nichts. Testspieler: 5 min bis zum Morgen.
**Normaler Lauf:** Ware Tallow: 0,06 je Gegner draußen, 2 je Boss (`tallow_*`). Jeden Abend geht ein Bewohner mit dem Kessel hinaus und zündet die Straße an, bei der Glocke rennt er heim, und es wird dunkel. Kosten je Nacht: Straße 1, gehaltene Orte 2 (nah) oder 4 (fern). Fehlt Talg, brennt die Laterne dort eine Nacht klein,
am zweiten Abend geht sie aus. Anzeige „Light for N nights“ am Dorffeuer, Warnung oben im Bild. Ersetzt „−1 m Feuerkreis je Laterne“. An der Straße hängt je gefallenem Helden eine kleine Laterne mit Namen und Nächten. Daybreak ist jetzt in allen Läufen wirklich hell.
Gemessen (drei Testspieler): 17 von 18 Nächten bis Tag 8 gehalten; Talg kam dort mit 0,1 je Gegner doppelt so viel wie nötig, darum 0,06 (ein ferner Ort deckt sich bei rund 85 Gegnern am Tag). Geprüft: ganzes Intro, Wiedereinstieg ab jeder gespeicherten Laterne, Skip und Tod an mehreren Stellen, Glocke, leerer Talg, Speichern, Bilder Handy und Breit.
**Vier Klänge aus Splice (Max: „Ja, 4 Credits“):** brechender Boden (`collapse`), Schluchzen der Leute (`sob`), Talg (`pour`), verlöschende Flamme (`snuff`), im Klang-Menü einstellbar. Einfacher geblieben: Begleiter kämpfen nicht, der Laternengänger geht nur die Straße am Tor, nicht bis zu den Orten. Offen: Rückmeldung, Handy-Bildrate, echter Neuling, Talg in späten Nächten.

**Nasser Boden mit echten Spiegelungen (2.1., Probe https://claude.ai/artifact/WTRULDJa8pQDA1PK5krHGX, Max: „Bau bitte beides ein und ein on/off- Button im Menü“):** Nasses Pflaster mit Pfützen ums Dorffeuer, auf dem Dorfweg und vor dem Tor;
in der Gruft rauer Stein mit Wasser in Mulden und Fugen, die Wände aus behauenem, feuchtem Mauerstein (Texturen aus Material Maker, kostenlos). Knopf oben im Werte-Menü: **Reflections On** (`reflections`, Standard) spiegelt wirklich, was im Bild steht; **Off** lässt nur Feuer und dunkle Umrisse schimmern und kostet weniger.
Bildzeit am Rechner ohne Grafikkarte gegenüber vorher: Dorf +8 % aus / +16 % an, Gruft +10 / +19 %. Im Battery Saver läuft der Strahl mit 16 statt 28 Schritten.
Einfacher geblieben: Spiegeln kann sich nur, was im Bild zu sehen ist; das Wasser der Drowned Nave und der Wald draußen sind unverändert. Geprüft mit Bildern: Dorf Tag/Nacht, Tor, Wald, vier Gruft-Räume, Drowned Nave, Monsterwelt, Battery Saver, beide Stellungen, Browser. Offen: Rückmeldung, Handy-Bildrate.

**Etappe 1: drei Portale gegen drei Angriffswellen (1.1., Idee Max, Wahl „Etappe 1 mit drei Portalen“, Entwurf https://claude.ai/artifact/6MJPpoJYAn7yfBoAjPkrfw):** The Ossuary (The March, vor dem Tor), The Drowned Nave (The Lost, neben dem Steinkreis)
und The Rookery (The Crows, am Crow Tree), je drei Etagen, darunter das Portal in die Monsterwelt: Die ganze Armee steht im Kreis, nur der Endboss tritt vor. Ist er besiegt, bleiben die Nächte dieser Welle still. Nachtarten werden gewichtet gezogen (leicht 4, mittel 2, schwer 1; `night_data` „often“);
höchstens zwei stille Nächte hintereinander (`hush_most`), dann ein Spähtrupp (`scouts_share` 33 %). Still wird nie angekündigt. Das Portal zahlt sofort Waren und die Erfahrung von zwei Belagerungen (`portal_xp`).
**Regeln:** Ossuary: Wächter nur von hinten verwundbar. Nave: knietiefes Wasser, Schritte machen Ringe, die Ertrunkene wecken, Stillstehen macht still. Rookery: Krähen tragen Licht davon (`rook_share`). **Bosse:** The Grave Warden (steht wieder auf, rammt den Schild, ruft Marschierer), The Choirmaster
(Orgel auf dem Rücken, zielt voraus; genug Schaden in einem Lied, und er verstummt), The Rook Mother (zerstiebt in 260 Krähen). **Rastfeuer** auf Etage 3 (`rest_every`): heilt, füllt die Laterne, speichert, danach Direktweg vom Dorffeuer. Es ersetzt das Ankerfeuer (alte Stände übernommen), auch dessen „10 % weniger Angreifer“ ist weg.
**Verschlungene Orte:** Der Eingang bleibt auf einem Grat erreichbar, die Welle wird 25 % stärker (`adrift_more`), Schließen holt den Ort für immer zurück. Karte der Portale am Dorffeuer. Kalter Dunst jetzt auch in der Tiefe. Die Eingänge waren seit dem kalten Dunst nicht mehr schwarz, behoben.
Gemessen (Testspieler, Tag 3, Stufe 8): ganzer Dungeon 3 bis 4 min, Boss 30 bis 65 s. Nave und Rookery schafft er meist, The Ossuary in 5 von 6 Anläufen ab Etage 3 mit voller Kraft; an einem Stück scheitert er dort öfter. Geprüft: 36 Grundrisse begehbar, ganzer Ablauf je Dungeon, Speichern, alte Stände, stille Nacht, Spähtrupp, Bilder Breit/Handy/Battery Saver.
Einfacher geblieben: Bosse haben vorhandene Klänge (die Räume eigene, selbst gerechnet), die Armee ist die Figur der Horde, Bossbilder fehlen noch (Midjourney). Offen: Rückmeldung, Handy-Bildrate in der Monsterwelt, Balance im ganzen Lauf.

**Kalter Dunst als neuer Grundlook (1.1., Max nach dem Vorbild offrealm, „Der vibe. Die Farben.“, Wahl „Nur der Dunst“, Probe https://claude.ai/artifact/Ux1NHHnHKshLPnA7hQ1WeQ):** Graugrüne Mitteltöne statt Schwarz, totes Gras unter flacher Asche, heller Nebel,
in dem die Ferne verschwindet; nachts verbirgt Nebel statt Schwarz, was das Licht nicht erreicht. Nur Feuer, Glut und Treffer haben Farbe. Gegner und Bewohner stehen dunkel davor, der Held ist unverändert, die Ringe um die Stämme sind weicher. Umrisse hinter Bäumen schmaler und gedämpft.
Kanten werden jetzt überall geglättet (FXAA), vor allem im Battery Saver, der die Welt gröber zeichnet und deshalb pixelig wirkte. Der Kampf ist unverändert (ruhiger Kampf nicht gewählt), die Gruft auch.
**Lichterer Wald:** draußen steht je nach Lage gut ein Drittel bis die Hälfte weniger Bäume (By the Brook: 45 %, am Kartenrand dicht wie bisher, im Lager unverändert; Holzfäller im Dorf merken nichts). Bis 45 m vor dem Tor bleiben dort 74 statt 137 Bäume, rund 3000 Holz. Alte Spielstände: gefällte Bäume bleiben gefällt (geprüft).
Regler: „Cold mist“ (`look_haze`, 0 = klar), „Dark corners and film grain“ (`look_grade`). Geprüft mit Bildern: Kampf am Tor, Wald, Dorf Tag/Nacht, weit herausgezoomt, Bach, Battery Saver mit 60 % Auflösung, Horde mit 299 Kriechern, zwei Gruft-Räume. Bildzeit am Rechner ohne Grafikkarte praktisch gleich (221 zu 213 ms, Battery Saver 95 zu 98 ms).
Offen: Rückmeldung, Handy-Bildrate.

**Dash unterbricht keine Attacken mehr (1.1., Max: „Der Dash soll nicht die Attacken unterbrechen“):** Das Ausholen läuft im Dash weiter, der Schlag fällt auch mitten in der Bewegung, und der Held dreht sich dabei zum Gegner. Endet der Dash außer Reichweite,
bleibt der angefangene Schlag geladen und holt beim nächsten Gegner nur noch den Rest aus. Ansturm und Enterhaken bewegen den Helden selbst und warten deshalb das Ende des Dashs ab (höchstens 0,33 s). Gemessen (15 s, Dash alle 0,75 s): vorher 0 bis 1 Schläge, jetzt 11 bis 17, genau so viele wie ohne Dash.
Geprüft: alle Angriffe, Combos, The Thousand Cuts. Kämpfe mit viel Dash werden dadurch leichter. Offen: Rückmeldung, Balance im echten Lauf.

**Starker Nebel, klarere Figuren (1.1., Max: „optisch noch zu unübersichtlich“, Wahl „Nebel mit klareren Figuren“, Probe https://claude.ai/artifact/Kv4HgF2rXVpGDfP5kuN88K):** Dichter Nebel zieht in Bänken über den Boden
und verschluckt Kleinkram; um den Held und um sichtbare Gegner reißt er auf (versteckte verrät er nicht), Bewohner stehen dunkel davor. Gegner sind bleich mit dunkelroter Glut. **Nach Max' Rückmeldung zu #645** sieht der Held wieder aus wie vorher, die Bäume stehen wieder ganz, und um jeden Stamm liegt
ein schwacher Ring: Mulde in der Asche mit hellem, freiem Rand (`nadelteppich.gdshader`). Umrisse hinter Bäumen sind im Nebel tags und nachts klar zu sehen. Schwarzen Nebel hat Max nach einer Probe abgelehnt, der helle bleibt. Gilt auch im Battery Saver (zwei statt drei Nebelschichten), bei der Horde und in der Gruft (dort nur kriechender Nebel am Boden, Figuren unverändert).
(Farben und Gegner-Bleiche davon am selben Tag durch den kalten Dunst ersetzt.) Geprüft mit Bildern: Kampf, Dorf Tag/Nacht, Battery Saver, Gruft (drei Räume), Horde, Holzfällen. Bildzeit am Rechner ohne Grafikkarte rund 7 % länger. In der Probe stieg der
Gegner-Kontrast von 5 auf 11 %. Offen: Rückmeldung, Handy-Bildrate.

**Dorf wieder frei vom Nichts (1.1., Max: „Die Dunkelheit ist bei mir aktuell auch im Dorf angekommen“):** Die Kartentextur des Randes wiederholte sich, deshalb lag ihr Nordrand über dem Dorf: Fiel dort ein
Ort, wurde es südlich vom Feuer schwarz (nur Bild, seit #637). Jetzt `repeat_disable`, und hinter der Mauer gilt die Welt immer als heil, egal wie groß das Dorf wird; auch der Südrand des Lagers wird nicht mehr schwarz. Geprüft mit Bildern bis „alle zehn Orte fort“, Tag und Nacht, und mit geladenem Stand.

**Große Betriebe (1.1., Max: „jedes Gebäude nur ein Mal … sodass richtig große Betriebe entstehen … in die Höhe oder in die Breite“, Wohnhäuser ausgenommen):** Jede Gebäudeart steht nur noch einmal. Ist sie auf Stufe 3, wächst sie im Menü unter Improve
weiter: **New wing** (+2 Plätze, bis 4 Flügel, Platz auf der Karte wählen, steht Wand an Wand) und **Another floor** (+1 Platz, alle dort 8 % schneller, bis 2 Geschosse auf Haupthaus und jedem Flügel; nur Häuser, nicht Höfe, Ställe und Gruben).
Mit Platz für bis zu 21 Leute statt 3; ab drei Erweiterungen neuer Name (Great Tavern, Timber Yard, Kiln Field …). Flügel haben eigene Modelle, Geschosse wachsen sichtbar aus dem Dach, in jedem Flügel arbeitet jemand. Farmflügel bringen eigene Beete, Stallflügel Platz für Tiere,
Friedhofflügel Gräber, Heilerflügel Betten, Lagerflügel Platz. Kosten steigen je Erweiterung (`grow_cost`, `grow_stone`, `grow_boards`). Der Dorfrat schlägt Erweiterungen vor, aber nur, wenn alle Plätze besetzt und zwei Leute frei sind. Versetzen nimmt alle Flügel mit.
**Alte Spielstände:** Doppelte werden zu Flügeln des besten; was nicht passt, wird erstattet. Der vierte Ausbau mit Wahl bleibt (ein Weg je Art). Geprüft: alle Arten mit vier Flügeln, keine unerreichbare Tür, Speichern, alter Stand mit 22 Gebäuden, Versetzen, Dorfleben.
Gerechnet (Testspieler ohne Belagerung, gleiche Karte vorher/nachher, 7 Tage, zwei Wälder): einmal gleich (29 zu 30 Leute), einmal 22 zu 18, weil der Dorfrat früh Holz in die Holzfäller steckte; niemand verhungert.
Offen: Rückmeldung, Handy-Bildrate mit mehreren Großbetrieben, Kosten im echten Lauf.

**Weniger Eisen aus Belagerungen (1.1., Max: „47 Iron aus einer Belagerung … viiiiel zu viel“):** Jeder Brecher und fast jeder zweite Schildträger ließ Eisen fallen, und seit „mehr statt zähere Gegner“ (#639) kommen zu starken
Dörfern bis zu 2,5-mal so viele. Jetzt hängt die Menge nicht mehr an der Gegnerzahl: Alle einfachen Angreifer einer Nacht zusammen lassen höchstens 6 Eisen fallen (`loot_night`, `rune_drops._scarce`; je mehr schon fiel, desto seltener), ein Boss
dazu 3. Dasselbe gilt je Ware für Holz, Stoff und Häute, die aus demselben Grund mitgewachsen waren. Asche, Runen, Talismane, Bosse, Beute bei Tag und in der Gruft unverändert; woher Eisen kommt, entscheidet Max noch.
Gerechnet mit 200 Nächten je Art: Schilde Nacht 14 im Mittel 44 → 6, Rammen 79 → 6, gewohnte Mischung Nacht 10 9 → 5, Nacht 4 unverändert.
Testspieler, je zwei Läufe alt und neu bis Nacht 11: Rammen-Nacht 11 mit Boss 43 → 9 Eisen; Torstufe 3 in Nacht 7 statt 6, drei bis vier Rüstungsteile bis Tag 10 wie vorher. Neu 20 von 21 Nächten gehalten (Nacht 4 verloren, bis dahin
war auch ohne Grenze kaum Eisen gefallen), alt 20 von 20. Offen: Rückmeldung, Torstufe 4 und 5 (18 und 32 Eisen) kamen in den Läufen nicht vor.

**Lager für alle Waren (1.1., Max: „kann Eisen und Stoff nicht ablegen … bei 60 voll, obwohl man 500 Holz lagern kann“):** Vorratslager gaben nur Holz, Stein, Nahrung und Getreide mehr Platz;
Bretter, Holzkohle, Erz, Eisen, Stoff, Häute, Leder und Heilkräuter blieben immer bei 60. Jetzt wachsen sie genauso mit (+30 je Stufe, `fortress.good_cap`, Liste `Transport.WARES`). Betriebe machen von selbst weiter nur bis 60 auf Vorrat
(sonst würde alles Holz zu Kohle), mehr über die Grenze im Gebäude-Menü. Bleibt etwas in der Trage, nennt eine Meldung die Ware (vorher bei Eisen gar keine); der Storage zeigt überall Menge/Platz. Offen: Rückmeldung.

**Endgame-Builds: Gerüst und die ersten drei (31.12., Max: „10 unique endgame-builds, sowohl für den Helden als auch für das Dorf“, Wahl: „Frei, erst drei Builds“, Entwurf https://claude.ai/artifact/KGwAxeRraSNWBpf1bkJdZb):**
Nichts Altes verschwindet. Ein Build hat **neun Teile** (Skill, Combo, Gebäude, Stabrunen, Talisman, Feuerrunen, Klinge, Rüstung, letzte Grenze); jedes wirkt allein und mischt sich frei. Neuer Abschnitt „What the fire could make of you“ im Menü am Dorffeuer:
was schon da ist, wie man an den Rest kommt, ein freiwilliges **Ziel** (jederzeit änderbar; lenkt eine von drei Karten, die Runenträger und ab Nacht 8 den Talisman eines Bosses) und die **Vision**: 20 s als voller Build in einem Saal, ohne Folgen.
**The Endless Pyre:** Tod trägt das Feuer weiter (Soot Lung, The Unquenched, Ember Arsenal). **The Second Harvest:** Erschlagene stehen auf, schützen den Helden und mähen rundum, morgens tragen sie Holz und Stein heim (Grave Dirt, The Gleaner,
House of the Risen). **The Thousand Cuts:** Jeder Dash lässt eine Linie stehen, ein Atemzug Stillstand, und alle schneiden zugleich (Ash Thread, The Needle, neuer Weg The Runners' Yard fürs Lagerhaus, Swiftbound/Echobound tragen Runen). Klingen: Schwert unter Gear für 1 Ember Heart + 60 Asche umschmieden.
Hält das Dorf die Avatar-Nacht, fallen zwei **Grenzen** (je 50 Asche). Ist die Leiste ausgelernt, kommen Karten, die Talisman oder Klinge vertiefen (bis 5). Voller Build = Siegel im Hauptmenü. **„Die Dunkelheit lernt“ bringt für alle mehr statt zähere Gegner** (`dread_size` 0,3 → 0,6, `dread_tough` 1,0 → 0,5; Schwarm nur halb so viel mehr).
**Behoben:** Kriecher, die im selben Bild starben, in dem ein Schwarm ins Lager brach, blieben mit 0 Leben unsichtbar am Tor stehen und nagten es am Tag durch. Bewohner, die am Altar der Stufe 4 beteten, lösten einen Fehler aus.
**Gemessen (Testspieler):** vier Läufe über 20 Nächte (je Build einer, einer ohne): Skill, Combo und Runen bis Nacht 9, Talisman Nacht 10 bis 12, Klinge Nacht 15; Harvest braucht die Heilerstube, die der Dorfrat nicht von selbst baute. Der Lauf mit Pyre endete
an Tag 20 durch die toten Kriecher (siehe Behoben). Volle Builds: Avatar-Nacht 16 von 17 gehalten (ohne Build 4 von 4). Schwarm Nacht 19: im kleinsten Dorf (34 Leute) hält Pyre mit 100 % Tor, Harvest erst mit gefallenen Grenzen (10 %), Cuts nicht, ohne Build auch nicht;
in einem Dorf mit 86 Leuten halten Harvest (69 %) und Cuts (32 %). Endlos ab Nacht 20: Pyre 9 von 10, Cuts 8 von 11, Harvest 6 von 7 Nächten, das Feuer ging nie aus. Hüter Tag 17: Pyre 38 s, Harvest 42 s, Cuts rund 20 s, ohne Build verloren (je ein bis zwei Kämpfe). Bonereach nur mit Harvest: Nacht 3 bis 5 gebrochen, 6 bis 10 gehalten.
Bewusst anders als der Entwurf: Das Feuer frisst bei Pyre nicht mehr Holz; in Bonereach können auch Verbrannte aufstehen; Klänge und Kartenbilder sind vorhandene. Werte `blade_cost`, `limit_ash`, `bar_lift`, `cut_damage`, `risen_*`. Offen: Rückmeldung, Handy-Bildrate, die anderen sieben Builds. Schwach: Cuts gegen Rammböcke.

**Ruine und Hüter, Teil 2 der verschwindenden Welt (31.12., Max: „Der beste letzte Lauf soll immer der Feind sein“):** Am Morgen nach dem ersten verlorenen Ort liegt am Rand der Welt das Dorf des
besten Laufs (Nächte × Glut-Bonus) eingestürzt in der Asche, je Lauf woanders, gut 250 m Weg vom Tor. An seinem kalten Feuer kniet der **Hüter** (z. B. „Osric, Keeper of 14 Nights“) mit der Totenmaske, Rüstung
und den Skills, Karten und Runen dieses Laufs. Bis Nacht 9 nutzt er zwei Skills, bis 14 vier und eine Rune, danach alle und die Geister seiner Wachen. Jeder Angriff zeigt seine Waben vorher blutrot; er zielt dorthin,
wohin der Held läuft. Flucht oder Tod: Er kniet sich hin und heilt. **Beute:** dritte Laterne, ein Ort zurück, eine von 2/3/4 seiner Kräfte zur Wahl; die fehlt ihm im nächsten Lauf, die Lücke füllt der Skill, der ihn
am härtesten traf. Nach Nacht 18 holt das Nichts die Ruine. Ohne eigenen Lauf wartet „The First Keeper“; Läufe von vor #637 bekommen ein gewürfeltes Dorf. Kein Erzfeind, wenn er derselbe wäre. Karte am Dorffeuer und
New Run zeigen, wer wartet. Werte `keeper_*`, `ruin_until`, `hp_shade`. Geprüft: alle Regeln, Speichern, alter Stand, jeder Skill und jede Karte einmal; Testkämpfe Nacht 6/12/16 mit rund 45/50/85 s: Wer meist ausweicht, gewinnt;
wer selten ausweicht, fällt ab Nacht 12 oft nach 4 bis 5 Treffern. Bild in der Ruine nicht teurer als Wald (Rechnung ohne Grafikkarte). Klänge sind vorhandene, keine neuen. Offen: Rückmeldung, Handy-Bildrate, ganzer Lauf mit Hüter.

**Die Welt verschwindet, Teil 1 (31.12., Max: „Beides, Welt zuerst“, Entwurf https://claude.ai/artifact/PYY3sAY2ijzDmKPEQCXih2):** Ab Nacht 4 fällt jede zweite Nacht eine der zehn Wegmarken
mit ihrem ganzen Gebiet ins Nichts, die äußeren zuerst, je Lauf in anderer Reihenfolge (The Captain's Pyre frühestens als vierte). Der Boden bricht in Schollen, Bäume zerfallen, dahinter ist nichts;
110 m ums Tor und der Weg zu jedem stehenden Ort bleiben. Wer über den Rand tritt, steht am Feuer: −25 % Leben (nie tödlich), +12 Wahnsinn. **Laterne** am Eisenhaken neben jeder Marke hält den Ort (eine von
Anfang an, eine zweite vom Captain), nimmt dem Dorffeuer 1 m und gibt eine Gabe (`Unmaking.GIFTS`; kein Eisen, das entscheidet Max noch). Am letzten Tag eines Ortes liegt dort alles neu und doppelt.
Eine gehaltene Avatar-Nacht gibt drei Orte zurück. **Aschekarte** im Menü am Dorffeuer (ab Tag 3): was noch steht, was als Nächstes fällt, Flamme heimrufen, Orte zurückholen. Alte Spielstände: erster Fall
nach zwei Tagen Vorlauf. Werte `unmake_*`, `gift_*`. **Vorarbeit für Teil 2:** Das Dorf des besten Laufs (Nächte × Glut-Bonus) mit Skills, Runen und Rüstung liegt ab jetzt im Erbe (`keeper`).
Geprüft: jede Regel und jede Gabe einzeln, Speichern und alter Stand, dazu die Uhr weitergedreht, bis alle zehn Orte fort sind; Testspieler 2 Läufe, Nächte 2 bis 10 mit vier gefallenen Orten: 18 von 18 gehalten. Am Rand kostet das Bild rund 2 % mehr (Rechnung ohne Grafikkarte).
Offen: Rückmeldung, Handy-Bildrate am Rand.

**Sechs neue Glutrunen für Stab und Feuer (31.12., Max' Steine-Bild; Wahl: „Erst Dorffeuer, dann neue Runen“):** Bone (Asche der Gefallenen, zerspringende Tote,
am Feuer schleppen je 30 Erschlagene Waren bis zum Morgen), Maw (zieht zusammen, macht satt), Chain (Schaden teilen, Häuser verbinden), Hush (verbirgt, Nebel vorm Tor), Hoard (Beute, Knappes heranschaffen) und Oath
(bei wenig Leben, Pfeile, Schwur der Wachen). Jede Rune passt an alle drei Stellen von Stab und Feuer. **Je Lauf liegen 10 von 15 Runen in der Welt**: Ember, Swift, Stone, Echo
und Thorn immer, fünf ausgelost (`RuneData.roll`, Reiter der Runen zeigt sie); ein alter Spielstand behält alle 15. Acht neue Runenwörter (Stab: Open Grave, Iron Choir, Held Breath,
Two Fires; Feuer: The Dead Shift, The Long Table, One Roof, Lost in the Ash) und das Geheimnis The Covenant: Oath als AND an beiden Orten, dann weckt jeder Satz den anderen
(höchstens alle 15 s, ohne Kettenreaktion). Runenträger tragen die neuen Runen ebenfalls, aber mit den fünf bekannten Zusatzkräften. Asche aus dem Feuer höchstens 6 am Tag (`rune_ash_day`).
Geprüft: alle 3.600 Sätze an Stab und Feuer ohne Fehler, jede Wirkung einzeln nachgemessen, Speichern und alter Stand; Testspieler 3 × 14 Nächte mit den neuen Runen: 37 von 39 gehalten, kein Lauf verloren. Das Feuer spricht je Tag: Hush 1×,
Maw 3×, Bone 2 bis 4×.
Offen: Rückmeldung, Handy-Bildrate.

**Close immer unten rechts (31.12., Max: „bei jedem Gebäude/Menü/sonst was“):** Ein Knopf für alles, 190 × 92, `UiStyle.close_button` (in einer Reihe immer der
letzte), `foot` (Fußleiste der Vollbild-Menüs), `corner_close` (freie Fläche). Heißt überall „Close“ (vorher Done/Next/Close), einen Schritt zurück „Back“. Gilt für
Residents, Storage, Build, Gear, Bar, Feuer, Sounds, Values, alle Gebäude, Bauplatz, Shapes, Armor bench, New Run/Legacy/Hand On, Chronik und Messkarte. Neue Menüs
nehmen dieselben Bausteine. In der Werkbank ist die Bank dafür etwas höher, „Let the smith do it“ steht unter „Make it“. Mitgefunden: Die Chronik blieb schwarz, wenn
eine Erinnerung nur Zeilen mit Platzhaltern hatte (`chronicle._quote`). Offen: Rückmeldung.

**Klang auf den Punkt (31.12., Max: „Der Dash und das Holzhacken sind ordentlich delayed“, „Dash smoother und leiser“):** Gemessen: Der Axtklang startet
höchstens ein Bild nach dem Treffer, die Datei hat keinen Vorlauf, im Browser liegen 3 ms zwischen Auslösen und Start (der 180-ms-Puffer gilt nur für die
Musik). Der Rest kommt aus dem Tonweg des Handys und den Bluetooth-Kopfhörern. Behoben: sieben Klänge hatten Vorlauf in der Datei (Treffer, Hieb, Schuss, Glutstoß,
Kette, Schrei, Schleuder, 35 bis 340 ms). Der Dash hat einen eigenen Klang (`dash`, Umhang-Dash aus Splice, nachdem der selbst geformte Luftzug Max nicht gefiel; rund 7 dB leiser als früher, im Klang-Menü einstellbar).
Offen: Rückmeldung, Vergleich ohne Bluetooth; mögliche Hilfe: Ausgleich, der vorhersehbare Klänge wie Axthiebe früher startet.

**The Gravecaller (31.12., Max' Bild, „Ja, so einbauen“):** Ab Nacht 8 kommt in 35 % der Nächte (nie mit Boss, nicht in Bonereach) 18 s nach dem Läuten ein Rufer, 27 m vor dem
Tor. Er zieht die Glut der Gefallenen in seine Kugel und ruft jeden einmal mit 60 % Leben zurück; sein Tod gibt alles heraus, am Morgen geht er damit. Wer näher als 9 m kommt, nach dem
greift er aus dem Boden. Werte `gravecaller_*`. **Figur:** Max' Bild selbst, in Lagen zerlegt, mit Tiefe versehen und im Shader bewegt (Federn, laufende Stoffwellen), Tod = leeres Gewand,
das zu Asche zerfällt. Er blickt immer zur Kamera und hat keine Rückseite. Geprüft: Nächte 10 und 18 mit ihm gehalten (Tor tiefster Stand 100 % und 54 %), davor 8 Nächte: sechsmal
erschlagen nach 16 bis 71 s. Offen: Rückmeldung, Handy-Bildrate.

**Update-Knopf im Hauptmenü reagiert wieder (31.12., Max: „Man kann den Update Button im Menü nicht drücken“):** Er wurde dort in jedem Bild
kurz aus- und wieder eingeblendet, das verschluckte jeden Tipp (seit #578; im Spiel ging er). Jetzt mit echten Fingertipps geprüft.

**Bäume fallen lebendig um (31.12., Max: „Die Bäume fallen sehr statisch um“):** Erst reißen die letzten Fasern (ruckweises Neigen mit
Spänen und rieselnden Nadeln), dann kippt er, große Bäume langsam (gut 3 s), kleine schnell. Die Krone hängt im Fahrtwind zurück und
peitscht beim Aufprall durch, der Stamm dreht sich vom Stumpf, der Fuß springt hoch, die Äste federn nach (`forest.Sturz`, Biegung im
`impostor.gdshader`). Beim Aufschlag rollt eine Aschewolke weg, Nadeln und Zweige fliegen, Nachbarbäume zittern, die Kamera stößt je nach
Größe. Der Splice-Klang ächzt genau so lange, wie der Baum fällt. Mitgefunden: Staub und Nadeln waren im neuen Look unsichtbar
(Farbe wie der Boden); alle Teilchen lagen anfangs kurz als schwarzer Fleck am Ursprung (`billboard_keep_scale`); Schnittkante jetzt
gerissene Fasern statt oranger Zacken. Offen: Bildrate am Handy.

**Späte Nächte mit echter Gefahr (31.12., Max: „Alle vier Bausteine“; der vierte ist The Gravecaller, oben):**
**Die Dunkelheit lernt** (`siege._learn`, ab Nacht 6): Blieb das Tor fast heil, kommt die nächste Nacht stärker, nach einem Einbruch schwächer (`dread` 0 bis 2,5 in
Schritten von 0,25, wirkt auf Zahl, Leben, Schaden, Truppabstand; steht im Spielstand, wird nie angezeigt). **Die Nacht kippt** (ab Nacht 8, 50 %): Hielt das Tor über
80 %, folgt auf die erste Nachtart eine zweite, halb so groß. **Einbruch** kostet höchstens ein Fünftel der Bewohner (`raid_deaths`), der Rest verbarrikadiert sich.
Alle Werte im Werte-Menü unter „Belagerung“. Gemessen (Testspieler, 3 Läufe, 40 Nächte ab Nacht 8): 8 Nächte Tor unberührt (vorher 32 von 48), 7 knapp gehalten (unter 50 %),
4 Einbrüche, danach immer wieder gehalten; kein Lauf verloren. Offen: Rückmeldung, Handy-Bildrate (weiter bis rund 40 Angreifer gleichzeitig).

**Musik wächst mit der Horde, große Momente, Splice-Klänge (31.12., Max: „nimm splice dafür. Auch für die anderen neuen Sounds“, Wahl: „Alles einbauen“):**
Über „The Wall“ legen sich nachts drei Lagen: Puls, Marsch, Sturm (`musicpulse/march/storm`, genauso lang wie die Musik, f-Moll, 85 BPM). `Sfx.tension` steigt mit
Gegnern am Tor, Horde und Boss, eine Lage setzt immer auf der nächsten Takt-Eins ein. Die alte Marschtrommel (75 BPM) ist gestrichen. Combo-Töne folgen dem laufenden Akkord
(`Sfx.note`), vorher d-Moll gegen f-Moll. **Drei Momente** (`moments.gd`): Boss (Schlag nach 1,9 s), Fall des Tors (Horde stockt 1,6 s, Sturm nach 3,4 s), erster Sonnenstrahl nach
gehaltener Nacht. Die Zeit läuft weiter, der Held bleibt lenkbar und ist kurz unverwundbar, die Oberfläche blendet 2 bis 5 s aus. **Klänge:** Lagen, Momente, Baumfällen (`creak`, `timber`),
Combo-Töne (`chime`, `toll`) und alle sieben Gruft-Räume bestehen jetzt aus Splice-Aufnahmen (`sounds/QUELLEN.md`), die gerechneten Fassungen sind entfernt.
Im Browser liefen die Lagen bis zu 1,4 s versetzt und der Musikstart hielt das Spiel an: Musik läuft dort jetzt als Strom (`playback_type`, Puffer im Workflow), gemessener Versatz 3 ms.
Offen: Rückmeldung zum Klang, Handy-Bildrate; ändert sich die Länge des Baumfalls (heute 2,5 s), muss `creak` mitwachsen.

**Menüs bebildert (31.12., Max: „Die alten Skills finde ich besser. Sonst passt es“, „Die alten Ressourcensymbole finde ich auch besser“):** Skill-Karten und Waren
behalten ihre bisherigen Symbole. Neu: Residents zeigt 48 Gesichter (`assets/ui/koepfe`: je Eigenschaft und Geschlecht zwei, der Name entscheidet, `ResidentData.portrait`),
Build ein Bild je Gebäude und den Preis in Symbolen, Storage Felder mit Menge und Füllstand, Level-up die Karten untereinander mit Text rechts, dahinter
überall Rauch und Glut (`UiStyle.backdrop`). Build kürzt die Beschreibung auf zwei Zeilen, beim Setzen steht sie ganz. Das Ember Heart bekam ein eigenes Symbol. Bausteine in `ui_style.gd`:
`art`, `picture`, `icon`, `price`, `section`. Kommt ein Gebäude oder eine Eigenschaft dazu oder ändert sich ein Hausmodell, muss das Bild neu gerendert werden
(Werkzeuge im Projektordner `look/menue_bilder/werkzeug`, Blender, nur CC0-Quellen: MakeHuman, Poly Haven, ambientCG). Geprüft: alle Bilder vorhanden, Hoch- und Querformat,
Kaufen im Gebäude-Menü. Offen: Rückmeldung, Handy; das Porträt zeigt nicht genau die Figur im Dorf, Gesichter können doppelt vorkommen.

**Geführte erste Nacht (31.12., Max: „Ja, so einbauen“):** Der allererste Lauf beginnt mit „The First Night“ (`first_night.gd`), später jederzeit unter „New Run“ zu
spielen. Der Held kommt allein aus der Gruft, schlägt Kriecher, weicht einem Verlorenen aus (Dash), nimmt dessen lebendige Glut, trägt sie heim, entzündet das fast tote Feuer
(das Licht läuft durchs Dorf), richtet das Tor auf und hält es gegen neun Angreifer und einen Rammbock-Träger; am Morgen kommen zwei Fremde. Höchstens drei Wörter je Hinweis,
am Ort selbst; Leiste, Meldungen und Knöpfe erscheinen erst, wenn man sie braucht (Menü-Reihe vollständig ab Tag 3). Nicht verlierbar: Das Tor fällt nicht unter 25 %, der Tod kostet
nichts. „Skip“ oben links. Gespeichert wird erst am Morgen, bis dahin bleibt ein alter Spielstand. Die Nacht zählt nicht als Belagerung, Nacht 2 bleibt bei 18 Angreifern.
Mitgift: 15 Holz, 14 Brei, 2 Bögen. Danach bittet der Rat in allen Läufen zuerst um Cookfire und Woodcutter. Die fünf Meldungen beim Start sind gestrichen (Bonereach behält eine).
Geprüft: Testspieler braucht rund 80 bis 100 s; Tod und Überspringen in mehreren Schritten, Speichern, Laden, normaler Start. Offen: Rückmeldung, ein echter Neuling, Handy.

**Runen am Dorffeuer (31.12., Max: „Baue auch welche für das Dorf mit ein“; Entwurf: „Erst Dorffeuer, dann neue Runen“):** Die neun Glutrunen sprechen am
Dorffeuer einen zweiten Satz mit eigener Bedeutung, z. B. „When the gate is struck, basalt grows over the gate and it tolls again a minute later“ (alle Texte:
`rune_data.gd`, „hearth“). Die drei Fassungen öffnen sich, sobald der Stab voll ist; gesetzt wird am Feuer („Open the hearth“, dort jetzt auch der Ausbau
zum Feast Ground), derselbe Beutel wie der Stab, in der Belagerung gesperrt. Erwachen kostet 12 Asche je Rune aus dem Lager; Ember als Auslöser: 8 Asche ins Feuer
werfen (`hearth_ash`). Seltene Auslöser wirken stark, häufige schwach (`might`, danach eingestellt: Träger 5× am Tag, neue Leute 2 bis 3×, Wachen 1 bis 3×, Tor 1 bis
4× je Nacht, Glocke und Morgen 1×). Hilfe fürs Tor wartet, bis dort gekämpft wird, höchstens 8× je Nacht (`hearth_war`). Zwei Runenwörter: Eternal Hearth, Basalt Crown.
Bild: Symbole ums Feuer, Glutlinie durch die Gassen zum Ort, dort das Siegel; in der Ferne ein leiser Glockenton, morgens ein Bericht. Beutel, Fassungen und Erwachen
teilen sich Stab und Feuer (`rune_sockets.gd`). Gemessen (Testspieler, je 20 Nächte): ohne Runen im Feuer, mit Basalt Crown und mit „hauler, workshop, dread“ alle
Nächte gehalten; tiefster Stand des Tors ab Nacht 9: 65 % ohne, 100 % mit Basalt Crown (fing 4 bis 131 Schaden je Nacht ab). Das Dorf wuchs mit Runen nicht schneller. Alte Spielstände
laufen weiter.
Offen: Rückmeldung.

**Chronik am Laufende (31.12., Max: „Ja, alles einbauen“):** Endet ein Lauf (Feuer aus oder übergeben), erscheint statt des Ergebnis-Kastens eine Seite:
Foto des besten Augenblicks, Palisade (ein Pfahl je Nacht, so hoch wie der tiefste Stand des Tors, rot = gefallen, Kreuze = Tote), wer das Tor hielt,
wer fiel, ein Satz eines Überlebenden aus seinen Erinnerungen, die neue Totenmaske. `chronicle.gd` schreibt im Spielstand mit; bester Augenblick = viele
Kills in 4 s, Boss, knapp gehaltenes Tor oder gerettetes Leben; höchstens drei Fotos je Lauf (`TIERS`), die Art des letzten Laufs zählt weniger. **Teilen:** Browser
= Teilen-Menü des Geräts, sonst Bild speichern; App = Galerie (Pictures/Ashen) und Teilen-Menü, ab Android 10. **Archiv:** „Read the chronicle“ an jeder Maske in
der Ahnengruft, verschwindet mit ihr. Geprüft: beide Enden im Spiel, Hoch- und Querformat, Speichern, alter Spielstand, Teilen im Browser. Offen: Teilen in der App
und Ruckeln beim Foto am Handy ungetestet, Rückmeldung.

**Endloser Modus und Bonereach (31.12., Max: „Mach den freien Modus dann aber unendlich lang“; Wahl: „Endlos und Bonereach zusammen“):**
(1) **Kein Ende mehr.** Der Avatar kommt in Nacht 20 und dann alle 20 Nächte, die vier Nacht-Bosse reihum alle 7 (Leben und Kraft wachsen mit der Nacht). Ab Nacht 30 legt sich
alle 10 Nächte ein Fluch auf den Pass, bis alle sechs wirken; alle 10 Nächte reicht das Licht des Feuers 1,5 m weiter. (2) **Das Feuer hat Leben.** Fällt das Tor, treten zwei Drittel
der Eindringlinge es aus (höchstens 2,5 % je Sekunde, also mindestens 40 s), der Rest plündert; geht es aus, ist der Lauf vorbei und die halbe Lager-Asche verloren. Bei Tag heilt es 0,3 % je
Sekunde. (3) **„Hand On the Fire“** im Menü, bei Tag ab Tag 2: freiwillig aufhören, die ganze Asche zählt (höchstens 10 je Nacht), nach Nacht 20 gilt die Maske als gewonnen. Rekord oben neben
dem Tag. (4) **Bonereach** (kostenlos wählbarer Ort): kein Baum, Mine fertig, Haus und Vorratslager halb fertig. Erschlagene bleiben liegen und sind Brennstoff und Baumaterial („Bone“ statt „Wood“);
der Held und freie Bewohner holen sie herein. Wer beim Läuten noch draußen liegt, steht wieder auf (höchstens 35 % der Angreifer dieser Nacht, `remains_rise`); The Bone Lord (Nacht 7) weckt
alle 12 s bis zu fünf. Behoben: Der Dorfrat wartete dort auf einen Holzfäller und baute nie das Tor aus.
Gemessen (Testspieler): Bonereach, drei Läufe bis Nacht 9/10: 24 von 27 Nächten gehalten, die Verluste alle in den ersten fünf Nächten, Vorrat 70 bis 140 Knochen.
Normaler Ort: Nächte 2 bis 18 gehalten, 19 und 20 gebrochen, das Feuer hielt, danach Nacht 21 wieder gehalten (Lauf bis Nacht 22). Unverteidigt ist das Feuer nach rund 50 s aus.
Offen: Rückmeldung, Kampagne selbst (Karte, Mitnehmen, weitere Orte) laut Entwurf.

**Orange nur für Glut (31.12., Max: „Ja, so einbauen“):** Orange sind in der Welt nur noch Feuer, Öfen, Glut und Treffer. Laternen und bewohnte Fenster leuchten
fahl wie Talg, die Torlaterne ist am Tag aus. Die Laterne des Helden wird erst orange, wenn Glut in sie strömt (`lantern.ember_light`, Lichtart 5 in
`aschewelt.gdshader`; Öfen und Feuerschalen in Häusern = Art 6). Holz fast farblos, rote Bodenflecken weg (nachts glimmen nur feine Risse), Pfeile „Gate“ und
„The Ossuary“ knochenfarben. Warme Bildfläche: Dorf nachts 10,7 → 5,6 %, Tor am Tag 4,3 → 1,0 %. Menüs und der goldene Umriss unverändert. Offen: Rückmeldung.

**Sieben Gruft-Räume mit eigener Form, Stimmung und eigenem Klang (31.12., Max: „Einbauen, mit eigenem Klang je Raum“):** Sie ersetzen die acht alten,
die sich nur in kleinen Dingen unterschieden. The Well (Rundgang um einen Glutschacht), The Span (Stege an Ketten über dem Nichts), The Nave
(Säulenschiff, Mondstrahlen, steinerner Riese), The Vigil (Kerzenaltar, versteinerte Beter), The Gibbets (Käfige, schwingende Glutschale), The Ashfall
(eingestürzte Decke, Asche), The Silent Guard (Ritterstatuen; je Etage 1 bis 3 davon sind echte Schildträger, der Stein platzt ab 3,4 m ab, `WAKE_STONE`;
vorher sind sie kein Ziel). Je Etage kein Raum doppelt; Etage 1 ohne Schacht und Stege, Etage 3 ohne Kerzen und Aschefall (`Gruft.ROOMS`). Klänge selbst
gerechnet, Grundton D, schon im Gang davor zu hören (17 m); unten Musik 7 dB und Wind 14 dB leiser, kein Heulen. Boden und Wand je Raum ein Netz (höchstens
acht Lichter je Netz). Nebenbei: Flammenschein nicht mehr durch Wände, rote Flecken an den Wänden schwächer. Geprüft: 81 Grundrisse, jeder Raum erreichbar;
Erwachen der Statuen; Zeichenaufrufe etwa wie vorher. Offen: Rückmeldung, Lautstärke am Handy, Bildrate am Handy.

**Bildrate am Handy messen (31.12., Max: „Mach alles“):** Knopf „Measure frame rate“ oben im Werte-Menü, standardmäßig aus (`perf_card`). An: Jede
Belagerung wird von der Glocke bis zum Ende gemessen, danach zeigt eine Karte Mittelwert, langsamstes 1 %, Anteil pünktlicher Bilder, Hänger, Verlauf mit
Gegnerzahl, schlechteste Sekunde (Rechenzeit, Zeichenaufrufe, 3D-Auflösung) und das Gerät (`ui/perf_card.gd`). Pausen zählen nicht. **Behoben:** Im Battery
Saver (höchstens 30 FPS) hielt die automatische Auflösung das Spiel immer für zu langsam (Grenze 40 FPS) und zeichnete die 3D-Welt nach wenigen Sekunden nur noch
mit 38 statt 75 %. Jetzt gelten dort 25 und 28 FPS; nach jedem Rückschritt wartet sie doppelt so lange. Geprüft: gleiche Szene bei 30 FPS vorher
38 %, jetzt 75 %. Offen: Max' Screenshot nach einer Horde, Wärme am Handy.

**Bewohner mit Bewusstsein, Etappe 1 (30.12., Max: „mehr Bewusstsein … Dopamin/Serotonin/Endorphin“; Entwurf: „Ja, so bauen“):** Jeder Bewohner hat vier
Botenstoffe (Antrieb, innere Ruhe, Rausch, Stress), daraus wird die Stimmung berechnet. An Freuden gewöhnt man sich (Bier, Wirtshaus, gehaltene Nacht), Rausch im Kampf
betäubt und kostet danach Antrieb. Dazu höchstens fünf Erinnerungen (gerettet, Versprechen gehalten oder gebrochen, Tod, Wunde, Hunger, Einbruch …): Sie heben
oder drücken die Ruhe und ergeben die Meinung über den Hüter (ersetzt die Treue). Wer gerettet wurde, meldet sich zuerst als Wache; wer umsonst wartete, bittet nicht mehr und
erzählt es zu Hause; Trauernde meiden einen Tag lang den Todesort; wer dem Hüter nichts mehr glaubt, dreht ihm am Feuer den Rücken zu. **Sprüche** nur über den Köpfen, höchstens einer
gleichzeitig, danach 25 bis 45 s Ruhe, nie im Kampf: rund 500 Bausteine (Tatsache + Reaktion nach Charakter), jeder nur, wenn er stimmt, kein Satz zweimal je
Lauf. **Beistand:** er selbst (merkt sich, was half), Angehörige (gehen hin, bringen Essen, springen am nächsten Tag ein; kann misslingen), für Einsame Prediger und Ruhige, und der Held: 6 s
bei ihm bleiben oder im Bewohner-Menü den Rest des Tages freigeben. Höchstens ein Drittel des Dorfs ist zugleich „am Ende“. Behoben: Nachtarbeit senkte die
Stimmung nie (jetzt Stress); neue Arbeit riss Bewohner aus der Freizeit; Neue bekamen Namen von Toten. Alte Spielstände laufen weiter. Gemessen (Testspieler, vier Läufe): alle vier
gewonnen, 75 von 76 Nächten gehalten; 249 Sprüche, kein Satz doppelt; Stimmung am Ende 71 bis 94 statt 78 bis 99, Dorf 54 bis 78 statt 70 bis 78 Bewohner.
Offen: Rückmeldung. Etappe 2: bleibende Prägung (Furchtlose, Zerbrochene), Zögern vor dem Wiedergänger eines Freundes, Aufhalten am Tor. Etappe 3: Freunde und Rivalen, Gerede.

**Dorf übersichtlicher (30.12., Max: „Ich kenne mich irgendwann gar nicht mehr richtig aus“; Entwurf: „Alle drei“):** Drei Teile. (1) Zeichen statt
Namen: Jedes Gebäude außer den Wohnhäusern trägt ein rundes Zeichen, Ringfarbe = Food / Crafts / Care and faith; einen Namen hat nur das nächste
Gebäude, Bewohner nur noch bei Trauer, Wahn oder Angst. Fehlt eine Zutat, glüht das Zeichen rot und zeigt sie (ersetzt die roten Waren über dem
Dach). (2) Dorfblick: im Lager über 24 m hinaus herauszoomen (jetzt bis 40 statt 32 m), dann alle Namen, Entferntes am Bildrand mit Spitze,
Engpässe oben als Zeile, Tippen öffnet das Menü (Abholen, Beten und Werkbank nur vor Ort). (3) „Move“ im Gebäude-Menü versetzt
Fertiges kostenlos: Stufe, Vorrat, Arbeiter und Beete bleiben, Bewohner bauen es in halber Bauzeit wieder auf (`move_share` 0.5); nachts baut
niemand, dann steht es bis zum Morgen still. Nicht versetzbar: Tor und Festplatz. Neu: `ui/village_signs.gd`, `BuildingData.SIGNS`, `construction.move`,
`building.take_down/settle`, `village_view` 24. Geprüft: zehn Gebäudearten versetzt, mittendrin gespeichert und geladen, 19 Zeichen angetippt.
Offen: Bildrate am Handy im Dorfblick, Rückmeldung.

**Angriffe klarer und wuchtiger (30.12., Max: „noch professionelleren Touch … Clean, übersichtlich, dopamin-triggernd“; Probe: „Alles einbauen“):**
Treffer landen jetzt, wenn die Klinge beim Gegner ankommt, nicht alle im selben Bild (`combat._deal`). Der Getroffene bleibt kurz stehen (`hit_stop`), der Hieb steckt
mit (`Kampfkunst.hold`, keine Zeitlupe), dann Rückstoß (`hit_push`); Tote fliegen weg (`kill_fling`). Ab drei Treffern eine hochzählende Summe statt vieler Zahlen (`hit_tally.gd`),
dazu steigt der Ton je Treffer (`NOTES`). Gerichtete Hiebe zielen dorthin, wo sie am meisten treffen (`_best_dir`). Steht niemand im Feld, bleibt der ausgeholte Schlag höchstens
0,6 s stehen (`strike_wait`, nicht bei „Hold“). Schmale helle Schneide, ruhige Waben, Vorwarnung schwerer Schläge als feiner roter Ring (`warnung.gdshader`). Kette und Rolle
zeigen weiter Einzelzahlen. Gemessen (12 Gegner, 40 s): Reaping Strike + Light Arrow +12 % Schaden, Scythe + Bell Toll −4 %; bei zwei Gegnern am Rand der Reichweite gehen dort 9 von 21
Schlägen ins Leere statt 20 von 22. Offen: Klang und Bildrate am Handy, Rückmeldung.

**Ställe bekommen verlässlich Tiere (30.12., Max: „Viele haben einfach keine Tiere … findet aber auch immer welche“):** Nachgestellt: vier neue Ställe
standen nach 6 Tagen alle leer. Ein leerer Stall „ruht“ und gibt seine Arbeiter ab, die Morgensuche brauchte aber zwei Arbeiter; und der erste Stall einer Art
nahm alle Tiere. Jetzt zieht für jeden Stall ohne Zuchtpaar von selbst jemand los (`livestock.pair_searches`), bringt es sicher mit (Rinder: Kuh und Ochse) und
ist einen Arbeitstag weg; wer erst nach der halben Arbeitszeit geht, kommt am nächsten Abend zurück. Jeder Stall schickt sofort seinen eigenen
Sucher, höchstens das halbe Dorf zugleich. Hat niemand frei, geht einer aus dem unwichtigsten Gebäude. Jeder Stall bekommt erst ein Paar, dann wird aufgefüllt. Wer sucht, verliert seinen Arbeitsplatz
nicht mehr. Weitere Tiere: Nachwuchs, Händler oder Suche mit Chance wie bisher. Geprüft: drei Testdörfer über 6 Tage, Speichern und Laden. Offen: Rückmeldung.

**Gebäudemenüs aufgeräumt (30.12., Max: „die ganzen Knöpfe … unübersichtlich“; Entwurf: „Das Menü ist nice“):** `ui/building_panel.gd` hat Reiter
statt einer langen Liste: Work, Eigenes der Art (Forge/Bows, Animals, Relics) und Improve mit der Zahl der bezahlbaren Verbesserungen. Käufe sind gleiche
Zeilen mit Preis als Symbol, Fehlendes rot (`_offer`, `_buy`); Schalter glimmen, wenn sie an sind (`_switches`); Erklärungen nur mit „?“ (`_hint`). Das Blatt ist
nur so hoch wie seine längste Seite. Die Armor bench steht oben im Reiter Forge. Neuer Inhalt: mit `_page(…)` eine Seite beginnen, leere Seiten bekommen
keinen Reiter. Geprüft: alle Käufe, Schalter und Reiter. Offen: Bedienung am Handy, Rückmeldung.

**Rüstung selbst machen (30.12., Max: „zur Schmiede gehen und dort seine eigene Rüstung herstellen“; Entwurf: „Ja, so einbauen“):** Schmiede
(Werkstatt ab Stufe 2) → „Armor bench“. Vier Teile (Chest, Shoulders, Bracer, Boots), jedes aus Futter (Stoff = mehr Glutheilung, Häute = mehr Leben) und
Schale (Leder, Kette, Lamellen, Platte). Drei Handgriffe je Teil: Futter nähen; Leder ziehen, Ringe schließen, Platten schnüren oder Blech treiben; anlegen. Güte
Rough/Clean/Masterwork = ×1/1,1/1,2, nichts misslingt. „Let the smith do it“ überspringt die Handgriffe: rough, oder clean, wenn der Held die Machweise einmal
sauber gezeigt hat (bleibt im Erbe). Trägt der halbe Körper eine Schale, wirkt ihre Eigenheit (Leder: Dash 15 % früher; Kette: −15 % von kleinen Gegnern; Lamellen:
erster Treffer nach 8 s −40 %; Platte: −25 % von schweren Gegnern, aber langsamer). Umbauen gibt das alte Material ganz zurück, bezahlt wird erst beim Anlegen, „Save up for
it“ lässt Eisen, Leder und Futter liegen. Fehlt Leder, zählen Häute eins zu eins. Die Teile sind am Helden zu sehen. Alte Mail Armor wird Kette an Brust, Schultern
und Armschiene, alte Stiefel werden Lederstiefel. Werte: `armor_data.gd` (`gear_armor_hp`, `gear_boots_speed` gestrichen). Eisen-Drops unverändert.
Gemessen (Testspieler, 20 Nächte): erstes Teil Tag 5 bis 8, alles angelegt Tag 5 bis 15 (alte Rüstung Tag 6 bis 9), Nächte 2 bis 18 in fünf Läufen alle gehalten,
kein Tod. Bevor Häute zählten, fehlte tagelang Leder. Offen: Bildrate am Handy, Rückmeldung.

**Dorfrat lässt Bäume auf dem Bauplatz fällen (30.12.):** Seit „erst fällen, dann bauen“ fand der Rat an der Mauer keinen Platz für den Steinbruch und
blieb hängen. Gibt es keinen Platz ohne Bäume, nimmt er jetzt den besten mit wenigen (`council.best_spot`), sagt im Vorschlag, wie viele fallen müssen, und
zeichnet sie an (`forest.marked`, `council.clearing`, im Spielstand). Wer Holz macht, fällt sie zuerst; dann entsteht die Baustelle. Nach 3 Tagen ohne Erfolg
gibt er den Platz auf (`council_clear_days`). Geprüft: drei Testdörfer, Platz nach rund einem Arbeitstag frei, danach Köhlerei und Rennofen von selbst.

**Eisenerz staut sich nicht mehr (30.12., Max: „60 Iron ore aber 0 Iron“):** Nachgestellt: Eisen entsteht nur in der Mine ab Stufe 2 und nur mit
Holzkohle; fehlte eins davon, lief das Erz auf 60 voll und das Schild sagte nur „storage full“. Jetzt: (1) 1 statt 2 Holzkohle je Eisen (`smelter_coal`), sie war der
Engpass. (2) Die Köhlerei bringt Kohle sofort und direkt zum Rennofen, auch wenn er ruht. (3) Ohne Kohle gräbt er nur bis 20 Erz weiter (`ore_stock`) und
zeigt das rote Kohle-Zeichen; das Schild nennt den Grund (Stufe 2 fehlt, Kohle fehlt, Kohle liegt fürs Tor zurück). (4) Fürs Tor bleibt nur noch dessen eigene Kohle
liegen; vorher schmolz er nach 4 Eisen gar nichts mehr, bis das Tor gebaut war. (5) Der Dorfrat schlägt ab 20 Erz Köhlerei bzw. Rennofen vor, auch wenn die Mine ruht
(vorher blockierte das den Ausbau). (6) Grenze im Menü der Mine ab Stufe 2 zählt Eisen statt Erz. Werkstätten zeigen „Wood missing“, wenn nur noch
die Reserve fürs Feuer da ist. Gemessen in 4 Tagen: rund 22 statt 13 Eisen (Köhlerei Stufe 1), 24 statt 19 (Stufe 2), ohne Erz im Lager 16 statt 8. Eisen von Gegnern
unverändert. Offen: Rückmeldung.

**Düngen mit Asche gestrichen (30.12., Max: „hinfällig, wenn es eh Asche regnet“):** Knopf der Farm, Wert `ash_fertilize` und Feld im Spielstand
sind weg. Der Ertrag bleibt 3 Getreide je Beet (gedüngt waren es 4, der Schalter war anfangs aus). Asche kauft weiter Formen und bleibt als Erbe.

**Gebäude wachsen zusammen (30.12., Max: „fließender aneinander bauen … neue Formen … Durchgänge … Höfe“; Entwurf: „Ja, mit einzelnen Wohnhäusern“):**
`fortress/quarter.gd`, alles folgt nur aus der Lage, im Spielstand steht nur die Türseite (`fx`). Beim Setzen rasten Häuser Wand an Wand oder mit 2,5 m Durchgang
ein (`construction.place`), Knopf „Turn“ (R) dreht die Tür. Wand an Wand = Dächer am Nachbarn abgeschnitten; Lücke bis 3,1 m = Torhaus (zeigt eine Tür hinein: Bogen oder
Leine); verdeckt ein Haus die Tür der Ecke, wird ein Treppenturm der Eingang; von drei Seiten umbaut ab 14 m² = Hof mit Platten, Brunnen oder Baum, Mauer mit Bogentor.
Regeln: jede Tür bleibt frei (2,5 m davor), Kochstelle und Heilerstube nie zugebaut, kein Hof ohne Ausgang, sonst Gasse ab 1,6 m. Es wachsen mit: `BuildingData.JOINS`
(Wohnhaus, Kochstelle, Holzfäller, Sammler, Vorratslager, Bäckerei, Heilerstube, Werkstatt, Zimmerei). Wohnhäuser einzeln statt als Gruppe am Brunnen: 5 Holz für 4 Plätze,
Stufe 2 (4 Holz, 2 Stein) 8 Plätze, Stufe 3 (3 Holz, 1 Stein, 4 Bretter) Fachwerk; drei ausgebaute kosten so viel wie vorher die Gruppe. Alte Gruppen werden beim Laden
zu einzelnen Häusern an denselben Stellen, gleich viele Plätze (`save_game._split_court`). Dorfrat baut ebenfalls angrenzend. Geprüft: Hof aus neun Häusern, 27 wild und
30 vom Rat gesetzte Häuser (jede Tür erreichbar), alter Stand, Speichertest, Bautest. Rechenzeit im Container: ein Schnitt rund 17 ms, je Haus auf eigene Bilder verteilt. Offen:
Bildrate am Handy, Rückmeldung.

**Bauen und Wege im Lager (30.12., Wunschliste Max):** Farm ohne trapezförmige Felder: Das Getreide wächst ohne Reihen und Kanten rings um den Hof
(`field_crops.gd`, `farming.bed_angle`), 8 Beete je Stufe wie vorher, an Baustelle und Vorschau keine Feldflächen mehr. Erst fällen, dann bauen: Steht
oder liegt auf dem Bauplatz ein Baum, geht es nicht (`forest.tree_on`, im Baumenü rot); Stümpfe räumt der Bau weg. Bäume vor Häusern verschwinden nicht mehr
von selbst, wachsen dort nur nicht nach. Ein einziger, gerader Weg vom Hain über das Feuer zum Tor (`Lanes.STREETS`), dafür rund 45 Bäume mehr im Lager. Mine und
Steinbruch passen Wand an Wand (7 statt 10,4 m Abstand). Fischerhütte auch im Lager am Westufer; dort sicher, fängt aber langsamer (`fisherhut_camp`
0,7, meine Wahl, damit draußen einen Sinn behält). Geprüft: Stand aus #602 geladen, Speichertest, 4 Tage Simulation (Holz 41 statt 39 je Tag). Offen: Rückmeldung.

**Eisenmine dreht sich nicht mehr weg (30.12., Max: „manchmal 90° verdreht und lässt sich nicht platzieren“):** Westlich des Tors drehte sich die Mine zum
Feuer und passte dort nirgends hin. Mine und Steinbruch (`BuildingData.AT_WALL`) stehen jetzt immer mit dem Rücken an der Mauer und rasten beim Setzen dort ein,
egal wohin man tippt (`construction.place_pos`). Freie Plätze für die Mine: 23 statt 10. Geprüft: ganze Mauer abgefahren, Ausbau bis Stufe 3.

**Häuser im richtigen Maßstab (29.12., Max: „proportional noch nicht ganz korrekt“; Entwurf: „Ja, so einbauen“):** Die Leute sind 1,85 m groß,
Haustüren waren aber nur 1,25 bis 1,6 m und Geschosse 1,35 m hoch. Jetzt: Türen rund 2 m, Erdgeschoss ab 2,3 m (Schweinestall 1,85 m), größere Fenster; Stufe 2 bekommt
einen Kniestock, Stufe 3 ein volles Obergeschoss mit Gaube statt zwei Zwergengeschossen (`baukasten.gd` `geschoss`). Grundflächen, Bauplätze und Wege gleich.
Stufe 1 ist rund 0,5 m höher, Stufe 3 etwa wie vorher; Häuser verdecken im Testdorf 34 statt 31 % des Bodens. Offen: Rückmeldung.

**Sechs neue Nadelbäume (29.12., Max: „dichte Nadelbäume … hochprofessionell und urig“; Entwurf: „Ja, alle sechs einbauen“):** Urfichte,
Lanzentanne, Wettertanne (mehrere Wipfel), Witwenfichte (halb tot, Flechten), Krummkiefer und Jungfichte ersetzen die Asche-Kiefern überall. Gebaut in
`tools/impostor/nadelbaum.gd`: jede Nadel einzeln, das Licht zwischen den Astlagen wird beim Backen ausgerechnet. Je Art ein eigener Atlas
(`assets/look/wald/baum0…5_*.webp`), Umrisse in `look/baum_umriss.gd`. Die Aschewelt beleuchtet Nadeln jetzt als ruhige Fläche statt als graues Rauschen, auch im
Sparmodus. Holz je Art (`forest.WOOD`): 60, 40, 60, 40, 24, 16, im Schnitt wie bisher 40. Kreis kahler Kronen um den Helden 5,5 bis 8,5 m (vorher 4,5 bis
7,5; `forest.CLEAR`). Stammdicke zählt für Kollision und Standplatz beim Fällen. Geprüft: alle Arten ganz gefällt, Speichern, Holz der Bewohner (27 statt 24 in 400 s),
Browser. Rechenzeit im Test: + 5 %, im Sparmodus + 9 %; Download + 3,4 MB. Offen: Bildrate am Handy, Rückmeldung.

**Runenträger (29.12., Max: „Ja, so einbauen“ zum Entwurf Elitegegner nach Diablo 4):** `enemies/elite.gd`. Ab Nacht 4 kommt ein Verlorener oder Schildträger
mit einer Glutrune, alle 4 Nächte einer mehr (`elite_night`, `elite_every`; nicht in der Horde), über den Angriff verteilt. 4× Leben, 1,3× Größe, 1,25× Schaden,
5× Glut. Die Rune schwebt über ihm, lädt sichtbar auf und bestimmt seine Kraft, immer mit Siegel am Boden als Vorwarnung: Cinderbound (Glutwelle, hindurchdashen),
Thornbound (Dornen unter dem Helden), Stonebound (Kette zieht heran), Wardbound (Kuppeln schützen die anderen), Nightbound (ruft Kriecher). Nicht bekehrbar.
Beute: Der erste jeder Nacht lässt genau seine Rune fallen, bei den anderen zerspringt sie. Einfache Gegner geben nur noch die ersten drei Runen (sonst wäre der Stab
bis Nacht 4 leer). Drei Testläufe über 20 Nächte: alle gewonnen, kein Tod, der Held verliert ab Nacht 9 rund doppelt so viel Leben wie vorher; Träger stehen
meist 15 bis 30 s; 21 bis 24 Runen je Lauf (vorher 18 bis 19). Bildrate am Handy ungemessen.

**Wachen und Schützen am Tor sterben nicht, solange es steht (29.12., Max: „Erst, wenn das Tor kaputt ist“):** Wer als Wache am Tor, in Eisen davor
oder als Schütze auf dem Steg steht, wird noch verletzt, fällt aber nie unter die Hälfte seines Lebens (`gate_guard_floor`) und bleibt auf seinem Platz.
Fällt das Tor, gilt das nicht mehr (`resident_fight.behind_gate`). Geprüft: 5 schwere Treffer je Mann, vorher tot, jetzt 50 %; nach Torbruch sterblich.

**Balancing nach Vorbild Diablo 4 (29.12., Max: „man stirbt sofort“, „einige Gegner halten zu viel aus“, „viel davon abschauen“):** Ursache
gemessen: Das Heldenleben wuchs kaum (100, mit Rüstung 170), der Gegnerschaden bis Tag 20 auf gut das Vierfache; wehrlos vor dem Tor war man in der
Horde Nacht 10 nach 0,5 s tot, Nacht 18 nach 0,2 s. Verlorene, Schildträger und Brecher brauchten spät 14, 15 und 25 Heldentreffer.
Jetzt: +5 Leben je Stufe (`hero_life_per_level`); alle Treffer zusammen nehmen auf einmal höchstens 35 % des Lebens (`burst_cap`, Bosse 60 %, je Sekunde
werden 18 % wieder frei), also mindestens gut 3,5 s bis zum Tod; ankommende Glut heilt (`ember_heal` 0,6 % je Erfahrungspunkt); feste
Heilungen, Schilde und das Feuer wachsen mit dem Höchstleben (`player.vital`). Gegnerleben: Verlorene 55 statt 80, Schildträger 50 statt 70,
Brecher 110 statt 150, und es wächst nur zu 45 % mit (`enemy_life_share`), ihr Schaden voll. Dafür mehr Angreifer (`siege_growth` 9 statt 7) und mehr
Torschaden (`gate_power_share` 0,8 statt 0,5).
Testläufe: Bot vorher 18 Tode, Nacht 19 und 20 verloren (ein ganzer Lauf); jetzt kein Tod in drei Läufen (zwei gewonnen, einer kurz vor
Schluss), wehrlos stehend 3,6 bis 5,4 s. Das Tor steht ab Nacht 8 meist bei 100 %: für einen sicheren Spieler eher zu leicht, Max soll es fühlen.
Offen: Ein vierter Lauf stürzte an Tag 14 einmal in der Engine ab (Pfeiltreffer, `arrow.gd` 45, Code dort unverändert), Ursache unbekannt.
Vorbild Diablo 4: Leben wächst mit der Stufe, Heilung in Anteilen vom Höchstleben, einfache Gegner fallen in 1 bis 3 Treffern, Starke in 3 bis 6.
Nicht übernommen: Rüstungswerte in Prozent, Tränke (im 28. Chat gestrichen).

**Horde (28.12., Max: „so ne richtige Horde fände ich mega nice“, „Mach das mal mit der Schwarmtechnik“):** Die Schwarm-Nacht bringt jetzt bis zu
`horde_max` 300 Kriecher zugleich (vorher 40), je Nacht sechsmal so viele wie sonst (Nacht 3: 150, Nacht 10: 444). Sie kommen in Wellen (erste
`horde_first` 60 %): sammeln sich fünf Sekunden im Dunkeln (rote Augen, ein paar Fackeln), brechen mit Hornstoß los, umringen den Helden, klettern am Tor übereinander und
zerfallen im Morgengrauen zu Asche. Ausgleich: wenig Leben (0,35), nur jeder vierte gibt Erfahrung (`horde_xp`), höchstens fünf springen den
Helden zugleich an (`horde_biters`), vier schaden dem Tor (`horde_gate`), nach einem Torbruch kommen 14 herein (`horde_raiders`). Rechenzeit für 300:
rund 2 ms je Bild (alte Bauart: gut 10), zwei Zeichenaufrufe.
Zum Ausprobieren im Werte-Menü (Siege): „Horde every night“ und „Horde: Crawlers per wave“. Bei Flächentreffern zeigen nur die ersten 12 (Handy 7)
Gegner je Bild Zahl, Funken und Blut. Offen: Bildrate am Handy.

**Enges, verwinkeltes Dorf (27.12., Max: „Gebäude brauchen zu viel Platz … uriger und verflochtener“, „Weg im Lager zu eintönig und groß“,
„Lichtung vor dem Tor“; Entwurf: „Ja, alles zusammen“):** Alle Häuser neu und schmal (Mauern 3,4 × 3 m), ausgebaut wird nach oben. Acht Arten
gibt es ab Stufe 2 hoch und niedrig: vor dem Feuer zur Kamera hin niedrig, sonst hoch (`BuildingData.tall`, folgt aus der Lage, nichts im Spielstand).
Wohnhäuser: drei im Winkel um den Brunnen, ab Stufe 3 wächst eins nach dem anderen um ein Geschoss (gleich viele Plätze wie vorher). Gassen
mindestens 1,6 m (`BuildingData.LANE`), dahinein Brücken, Bögen, Leinen (`fortress/lanes.gd`). Neue Bauregeln: Lichtung am Tor 11 m, kein Haus vor
dem Weg Tor–Feuer. Straßen ersetzt durch schmale gewundene Wege mit Platten und Laternen. Rund 75 statt 35 Bäume im Lager, bis ans Dorf; was auf dem
Bauplatz steht oder das Haus verdeckt, wird gerodet. Beim Setzen sind Bäume um den Bauplatz kahl. Wegsuche auf 1-m-Feldern mit
`AStarGrid2D` (0,15 ms je Suche). Alte Spielstände: Gebäude bleiben, wo sie stehen; die sechs Häuser einer Wabe werden drei mit
Geschossen, alle behalten ihr Haus. Geprüft: alle Arten bis Stufe 3, Speichern, alter Stand, 88 Wege, 4 Tage Simulation (Holz 52 statt 49 je Tag).
Farm, Stall, Mine, Steinbruch, Friedhof brauchen weiter ihren Hof. Offen: Bildrate am Handy, Spielgefühl.

**Deutlich weniger Beute, Häute statt Leder (27.12., Max: „Reduziere den loot nochmal ordentlich“, „statt Leder-Drops lieber Häute“):** Gemessen
gut halb so viel: Eisen, Asche, Stoff, Holz, Häute je Gegner seltener (`loot_*`), Talismane seltener, Runen von einfachen Gegnern nur alle
`rune_days` 2 Tage. Lichtfresser lassen Häute fallen; die Gerbgrube (Rinder- und Schweinestall ab Stufe 2) macht jetzt auch Häute aus dem Lager
zu Leder (`building_farming._stall_work`). Damit Ausrüstung nicht wieder zu lange dauert, kostet das Schwert 2 statt 3 und die Rüstung 3
statt 5 Eisen. Vier Testläufe bis Tag 10: Schwert zu Nacht 4 bis 5, Rüstung zu Nacht 5 bis 6 (wie vorher), alle Nächte 2 bis 9 gehalten. Ohne die
Preissenkung war beides 1 bis 2 Tage später und 4 von 21 Nächten verloren. Helme und Schilde der Wachen kommen etwa 1 bis 2 Tage später.

**Beute passt zum Gegner (27.12., Max: „soll nur dann was droppen, wenn es zum Gegner passt“):** Die pauschale Beute am Morgen ist weg. Was fällt,
steht je Gegner in `rune_drops._goods`: Verlorene Lumpen (Stoff) und Asche, Schleuderer Asche, Lichtfresser Häute, Schildträger
Eisen, Brecher Holz und Eisen, Bosse wie bisher. Kriecher, Krähen und wiedergekehrte Bewohner nichts. Runen nur noch von Gegnern mit Händen und Ausrüstung
(Verlorene, Schleuderer, Schildträger, Brecher) und Bossen. Geprüft mit je 100 Gegnern.
**Max überlegt noch, woher Eisen kommen soll.**

**Held hackt direkt Holz, Nächte ohne Ankündigung (27.12., Max: „Manchmal sammelt der Held food, bevor er Holz hackt“, „es braucht keine
Ankündigung, was für eine Art Angriff kommt“):** Pilze in Reichweite gingen immer vor, auch mitten beim Hacken, wenn er am Baum weiterging.
Jetzt bleibt er am angefangenen Baum bis zum Stumpf, sonst gilt Stein, Holz, Pilze (`player._gather_target`). Eine Baustelle daneben
unterbricht das Hacken auch nicht mehr. Nachgestellt vorher/nachher. Namen und Texte der Nachtarten sind ganz gestrichen, der Wind bleibt.

**Jede Nacht macht dich stärker, in drei Schritten (26.12., Max: „man fühlt sich so schwach“, „immer das gleiche“; zum Vorschlag: „Nächte …
random … gerne auch mehr als nur drei Optionen. Der Rest ist gut“):**
(1) Stärke: Verlorene (`loot_iron_lost`), Schildträger, Brecher und Bosse lassen Eisen fallen (`rune_drops._drop_iron`, braucht keinen Platz
in der Trage). Eine der drei Karten verbessert immer einen Skill aus der Leiste. Schwert und Rüstung brauchen nur Eisen + Kohle, Schwert
+ 30 %. Die Schmiede braucht keine Mine mehr vorher (`improve_blocker`). Schmiede rüstet die Wachen von selbst aus (Speere, dann Helm, Schild, Wams; `defense.guards_need`), Bestellknöpfe weg. Wachen,
Bögen und Steine treffen härter (`guard_damage` 4 → 10). Arbeitstag 225 statt 165 s, Nacht gleich. Dagegen: mehr Gegner
(`siege_size` 18, `siege_growth` 7, höchstens 140, gleichzeitig weiter höchstens 40), 60 % im Zug (`siege_column_share`), der Rest in Trupps von
den Seiten; stärker schon ab Tag 6 (`enemy_late_from` 5, `enemy_late_per_day` 0,15); Stufen brauchen mehr Erfahrung (`xp_level_step` 9);
Torstufe 4 und 5 kosten mehr Eisen (18 und 32).
(2) Kurze Wege: jedes Vorratslager ist ein zweiter Lagerplatz (`fortress.store_near`; der Vorrat bleibt einer). Der Dorfrat baut nah am Lager
und an Partnern (`council.best_spot`, `_partners`), will ein Vorratslager, wenn drei Werkstätten weiter als `council_store_dist` laufen, und
die Schmiede, sobald `council_iron` Eisen liegt. Bestehende Dörfer bleiben, wie sie sind. Platzsuche 8 statt bis 370 ms (kein Ruckeln).
(3) Zehn Nachtarten, zufällig (`night_data.gd`, `siege.night_type`: folgt aus dem Lauf-Zufall, keine der letzten drei kommt gleich wieder,
Boss-Nächte bleiben die gewohnte Mischung). 
Gemessen (Testspieler, 2 Läufe bis Nacht 19 mit den Endwerten, Vergleich 4 Läufe #589 bis Nacht 14): alle 36 Nächte gehalten, Tor meist unberührt, in
einem Lauf viermal unter 70 % (tiefster Stand 6 %). Schwert ab Tag 4, Rüstung ab Tag 6 (vorher in 14 Tagen nie). Treffer je Gegner bis Tag 9
rund 2 (vorher 2,2 bis 3,2), ab Tag 10 rund 3,4 (vorher 2,8 bis 4,3). Schmiede trägt 16 statt rund 46 % der Zeit. Alle zehn Nachtarten einzeln geprüft.
Fehler behoben (alt): Beim Fortsetzen eines Spielstands brach das Laden der Welt ab, Wald, Funde draußen und Gruft fingen neu an
(`main_menu._continue` lief vor `main.gd`). Nacht 20: einer der zwei Läufe gewann, einer verlor. Offen: Bildrate am Handy bei über 100 Gegnern je Nacht, Spielgefühl.

**Schmiede steht nicht mehr still, Eisen fließt wieder (26.12., Max: „kaum Eisen“, „Upgrades mega schwer zu bekommen“):** Zwei Fehler. (1) Eine
Bestellung, der Leder, Stoff oder Bretter fehlten, hielt alles andere auf: keine Speere, Helme, Werkzeuge, und die Schmiede zog dafür Eisen an
sich. Jetzt wird sie übersprungen, bis alles da ist (`crafting.lacks`), das Menü „Gear“ sagt, worauf sie wartet. (2) Die Bewohner trugen Leder
und Stoff auf, die für eine bestellte Rüstung im Lager lagen (`crafting.on_order` hält sie jetzt zurück). Ausrüstung lagert nur noch Eisen für
ein Stück an der Schmiede statt für zwei. Nachgestellt: vorher in 4 Tagen nichts geschmiedet bei 14 Eisen im Lager, jetzt 3 bis 4 Speere und 1
Helm; mit Leder und Stoff war das Kettenhemd vorher auch nach 4 Tagen nicht fertig, jetzt nach 1 bis 2. 

**Weicher Lichtrand „Mondlicht“ (26.12., Max: „ganz ganz weich … hochprofessionell und modern“, aus drei Entwürfen C gewählt):** Der
orangene Glutsaum zwischen Lichtkreis und Dunkel ist ganz weg. Feuerlicht verliert zum Rand hin seine Farbe und läuft in kühles Mondlicht
aus (`aschewelt.gdshader`), die Nacht ist rund ums Licht etwas heller, in Bossnächten rötlich. Der Dorfweg endet am Tor nicht mehr mit einer
geraden Kante (`ash_map_weg.gdshader`). Offen: Bildrate am Handy (es wird weniger gerechnet als vorher).

**Gegner ab Tag 8 stärker (26.12., Balance-Lauf #587, Max: „Ja, so einbauen“):** `enemy_late_per_day` 0,10: nach Tag 7 kommen je Tag 10
Punkte Leben und Schaden dazu (Nacht 19: × 3,3 statt × 2,1). Vorher hielt das Tor in Nacht 8 bis 19 im Mittel bei 91 bis 100 %, damit bei
66 bis 74 % (nur zwei Läufe, einer davon in Nacht 20 verloren). Offen: Spielgefühl, die sechs Wege einzeln gemessen.

**Vierte Gebäudestufe mit endgültiger Wahl (26.12., Max: „eine vierte Stufe … wo man sich für eine Sache entscheiden muss“, „Ja, alle
sechs so einbauen“):** Infirmary, Altar und Smithy gehen auf Stufe 3 einen von zwei Wegen (`BuildingData.PATHS`, Gebäude-Menü, zweimal
tippen). Kosten `path_cost`: 1 Ember Heart (Boss der Nacht 7 und 14, also höchstens zwei Wege vor Nacht 20) + 30 Bretter + 30 Stein. Das
neue Haus wächst 14 s aus dem Boden (`building.ascend`). Mercy Ward: 3 Tote je Tag überleben schwer verletzt und liegen einen Tag im Bett.
House of the Risen: Tote kämpfen bis zum Morgen weiter, Trauer × 1,5. Chapel of Dawn: Wahnsinn sinkt nachts, Laterne + 25 %. Black
Chapel: + 1 % Schaden je 2 Wahnsinn, kein Gebet mehr. Iron Guard: die zwei besten Kämpfer in Rüstung vor dem Tor (− 70 % Schaden, Hieb × 3).
Ember Arsenal: Pfeile zünden an, Brennende zerplatzen beim Tod. Werte in `config.gd` (path_/ward_/risen_/dawn_/black_/iron_/arsenal_).
Geprüft: 30 Logiktests, Speichern, Bilder. Offen: Bildrate am Handy.

**Mehr tragen, schneller bauen (26.12., Max: „mehr tragen … ein Esel … schnelleres Bauen“, Karte „Erst Lasttier, dann vierte Stufe“):**
Technik „Pack Frame“ (Werkstatt, 10 Holz + 8 Bretter): Trage 12 statt 6, sichtbar am Rücken samt Scheiten. Fehlt einer Baustelle Material,
gehen zwei statt einem los (`site_carriers`); ihr Schild sagt, was fehlt („needs 4 Wood“). Fehler behoben: war das Lager übervoll, gab
Abladen Ware daraus zurück in die Trage. Packtier (`fortress/pack_mule.gd`): blindes Maultier, folgt draußen, trägt 24, hört Gegner auf 17 m
(Ohren, Glocke), lädt im Dorf selbst an Baustellen und im Lager ab, kann sterben (Last bleibt liegen). Kaufbar im
Stall ab Stufe 2 (20 Bretter + 10 Getreide), Aussehen von Max freigegeben („Ja, so einbauen“). Danach vierte Gebäudestufe.

**Umrisse auch für Bewohner, an Mauer und Tor; Holzfällen (26.12., Max):** Bewohner bekommen einen fahlen, stahlgrauen Umriss, wenn etwas
vor ihnen steht (`Umriss.hidden`: Baum, Gebäude, bis 9 m hinter Mauer und Tor), Held und Gegner jetzt auch an Mauer und Tor. Die zwei
Basaltgrate direkt vor dem Tor sind weg; die übrigen Grate, Bäume und Funde stehen unverändert (kein neues `MAP_V`). Bäume fallen zu der
Seite, von der man kommt; liegt dort ein Gebäude, Fels oder die Mauer, zur nächsten freien Richtung (`forest._free_dir`), Stämme aus alten
Ständen drehen sich beim Weiterarbeiten heraus. Der Held geht beim Holzmachen normal schnell (vorher halb, 6 statt 3 m/s), Bewohner auch.
Mitgefunden: Zwischen dichten Bäumen schob ihn der Nachbarstamm immer wieder von seiner Stelle weg. Geprüft: 22 Bäume ganz gefällt, 11
davon mit zwei Häusern daneben, alle fertig nach rund 1 min (vorher blieb er neben Häusern meist hängen). Offen: Bildrate am Handy.

**Ashen V2 wieder ausgebaut (25.12., Max: „Es sieht nicht so geil wie auf dem Bild aus. Wir lassen die alte Version“, „Ja, raus damit“):**
Der Versuch, das ganze Spiel in den Stil von Max' gemaltem Waldbild zu bringen (#580 bis #582 und ein Entwurf), ist beendet: Seite `/v2/`,
Knopf im Hauptmenü, Shader, Bilder und Werkzeuge sind weg, das Spiel steht wieder genau auf dem Stand von #579. Der alte Spielstand war
immer getrennt und bleibt. Code aufgehoben: Commit `0678c0b` und Projektdateien `look/ashen_v2/code`. Erfahrung: Das Bild lebt davon, dass
jeder Fleck für einen festen Blick gemalt ist; mit freiem Bauen und Laufen ist das nicht zu erreichen.

**Feste Bäume, Umriss für Verdeckte (25.12., Max: „Bäume werden zu transparent … deutlich erkennbare Umrisse“, dann „Ja, so einbauen“):**
Stämme vor dem Helden werden nicht mehr weggerastert. Verdeckte Teile des Helden bekommen einen goldenen, die von Gegnern einen roten
Umriss (`look/umriss.gd`, `umriss.gdshader`, Stencil), nur wenn ein Baum (`forest.hides`) oder beim Helden auch ein Gebäude davor steht.
Tiefe der Bäume verlustfrei und feiner (+0,9 MB): keine Blöcke mehr auf der Rinde. Wurzeln draußen ohne Bodenasche. Rechenzeit je Bild im
Container rund 7 % mehr (fünf Gegner hinter Bäumen). Offen: Bildrate am Handy.

**Update-Symbol unter „Menu“ (25.12., Max: „kein Update Button“, „unten mit zu den drei Punkten … optisch angepasst“):** Fünftes Symbol
oben rechts, im Hauptmenü ganz oben. Immer da (nur App): Antippen sucht von Hand und sagt „Latest“ oder „No connection“, glühend mit
Build-Nummer = Update bereit. Vorher schwieg die Suche bei jedem Fehler und wartete dann 10 min; gefragt wird jetzt `update.json` im
Release statt der GitHub-Schnittstelle (die erlaubt nur 60 Abfragen je Stunde und Internet-Adresse, im Mobilfunk mit vielen geteilt).
Keine Neuinstallation nötig. Offen: Bestätigung am Handy.

**Gruft übersichtlicher (25.12., Max: „etwas unübersichtlich. Die Kristalle sieht man kaum“):** Boden hell wie Knochenstaub, Wände dunkel,
fahle Kante am Rand des Wegs, auch außerhalb der Laterne schwach zu sehen (`shaders/gruft_pfad.gdshader`). Schwarzglas mannshoch, mit
glühenden Kanten und Lichtsäule (`shaders/schwarzglas.gdshader`). Treppe mit glühenden Stufenkanten, Lichtsäule und, wo Platz ist,
Glutschalen. Entdeckte Ziele tragen ein Schild, außerhalb des Bilds zeigt ein Pfeil hin. Steht der Held an Glas, Treppe oder Ankerfeuer, wird
der Knopf groß und glüht; vorher sah er aus wie „Call the rift home“. Durchsichtige Karte um den Helden (`ui/gruft_karte.gd`, Knopf über
dem Zoom oder M, Wahl wird gemerkt): zeigt nur Entdecktes (`crypt_sight` 7 Platten), offene Kante = dort geht es weiter. Rückmeldung offen.

**Baumstumpf lässt sich wieder ausgraben (24.12., Max):** Ein Hieb bringt mit dem Startwerkzeug knapp unter 1 Holz, und am Stumpf wurde dieser
Rest nach jedem Hieb gelöscht – er kam nie voran (Bewohner auch nicht). Dazu macht der Held jetzt nach dem Stamm mit dem Stumpf weiter
und nimmt sonst das Nächste, ob Baum oder Stumpf (vorher ging jeder Baum in der Nähe vor).

**Tor, Feuerstelle, Aschefänger, Friedhof gotisch (24.12.):** Damit ist nichts Gemaltes und kein Kasten mehr am Dorf. Tor: Stufe 1 Stämme und
Bohlen, ab 2 steinerner Spitzbogen, 3 Zinnen und Geländer, 4 Eisenflügel mit Maßwerk, Banner und Steinfiguren, 5 Torhaus mit zwei Türmen und
Oberdeck; aufgebrochen liegen die Flügel im Dorf. Friedhof: Gruftkapelle, Eisenzaun, Bogentor; Gräber (vier Formen) stehen je Stufe in einem
eigenen Feld (Mitte, links, vorn) statt immer enger. Aschefänger: Eisenbecken auf vier Pfeilern. Alles in `aschenbau.gd`. Gestrichen:
`modelle_3d.gd`, `LookProp.model`, gemalte Tor-Bilder, alte Hof-Ausstattung (`DECO`), Zaun/Fässer/Bank in `holzbau.gd`.

**Nacht ruhiger (24.12., Max: „orangener Rand nachts … dezenter … alles außerhalb etwas dunkler“):** `aschewelt.gdshader`: Glutsaum nur
noch ein dünner dunkelroter Rand, außerhalb des Lichts rund 20 % dunkler. Figuren im Dunkeln dafür heller, Gegner bleiben erkennbar.

**Alle Gebäude gotisch (24.12.):** Erst waren sie riesige Gegenstände (#569), Max: „Neee, die Gebäude sollen schon ernst sein. So sind
sie zu albern. Mach sie düster, Gothic / Diablo Style. Aber halt irgendwie erkennbar, was es ist.“ Jetzt Bruchstein, Strebepfeiler,
Spitzbögen, steile Schieferdächer mit Eisenkamm; den Zweck zeigen Bauform und Arbeitsgerät in echter Größe: Klosterküche mit Feuerbögen,
Schmiede mit offener Esse, Hospitalkapelle mit grüner Rosette, Zehntscheuer mit Kran, Backhaus mit Kuppelofen und Turmmühle, Fachwerk über
Pilzgewölbe, Blockhaus, Sägehalle, Glashaus, Minenportal mit Förderturm, Schachtöfen, Kreuzgang-Ruine als Festplatz, Schrein, Ställe mit
Bogenreihe (Hühner: Taubenturm). 22 Arten, die meisten in 3 Stufen. Bausteine `tools/look/baukasten.gd`, Gebäude `aschenbau.gd [-- namen]`
(alles in rund 10 s gebacken); Lichter, Rauch, Standfläche, Arbeitsplatz, Sitze stehen als `meta` am Mesh. Wohnhäuser: weniger Asche auf dem
Dach. Max: „Gebäude sind ok.“ Offen: Bildrate am Handy.

**Rote Fehler in der App behoben (24.12., Max' Handybild #568):** Beim Zurückkehren in die App suchte der Update-Knopf nach Updates,
während Godot das Anhängen von Knoten sperrt. Folge: zwei rote Meldungen je Rückkehr, und die Suche lief dabei nie (nur beim Start). Jetzt
`call_deferred`. „Porters“ ist am schmalen Handy nicht mehr rechts abgeschnitten. Beim Holzhacken
steht „Cutting up: 6 wood“ jetzt über dem Helden statt unter seinem Lebensbogen, „+1 Wood“ darüber.

**Vierzehn neue Combos und das Leisten-Menü (24.12., Max: „mehr Combos … auch schwächere, aber coole. Auch utility oder
Support/defensive“):** Jetzt 17. Alles Nötige steht je Combo in `SkillData.COMBOS` (Form, Reichweite, Schadensfarben, Kraft, Text), Bild und
Wirkung in `skills/combo.gd`. Groß: Butcher's Wheel, Judgement, Harvest Moon, Ember Rosary, Firestorm. Klein (`minor`: 0,7 s Stille,
3 s Abstand, leiser): Grave Toll, Bastion, Pale Mercy, Dread Cry, Beacon, Parting Cut, Grave Thorns, Cauterize, Falling Star. Auch Segen
können eine Combo beginnen oder beenden. Gemessen (9 feste Gegner, 30 s, gegen dieselbe Leiste ohne Combo): große +25 bis +38 %, kleine
+13 bis +32 %; Bastion, Mercy, Beacon mehr, aber von sehr wenig. Mit Pyre Choir (sterbliche Gegner, 45 s) kein Aufschaukeln.
Leisten-Menü: Wischen scrollt jetzt auch über den Karten, zum Ziehen 0,2 s halten; „Clear slot“ und „Done“ stehen fest unten; Glutfaden mit
Name über den Feldern; Liste aller Combos. Offen: Bildrate am Handy, Rückmeldung.

**Aschewelt, der eigene Look (24.12., Max: „Ja, bauen“ zu Fassung 3; Entwürfe im Projektordner look/brennende_nacht/):** Das Licht brennt
Löcher in die Nacht (glühende Brandkante am Rand jedes Lichts), der Boden ist weiche Asche mit Verwehungen, Schwelbrand und echten Spuren
von Held, Bewohnern und Gegnern (nach 30 s zugeweht). Ein Shader (`aschewelt.gdshader`) beleuchtet das fertige Bild neu und ersetzt über
Tage die alte Dunkelheit samt Reglern (Moonlit night, Ash world, Wet ground); die Gruft behält ihre Finsternis (`darkness.gdshader`).
Bodenkarte: `ash_map.gd` (Spuren, Wege, Äcker, Asche an Wänden, Hausschatten). Blut und Nadeln werden auf die Asche multipliziert.
Wohnhäuser neu aus Code (`tools/look/aschenhaus.gd`, rund 6.000 Dreiecke): verkohltes Holz, Schindeldach unter Asche; ausgebaut mit
rauchendem Schlot. Gemessen im Container (Prozessor statt Grafikchip, Hochformat, Nacht, Dorf/Wald): Battery Saver 245/260 statt 268/282 ms je
Bild, Full Glory 648/512 statt 408/509. Am Handy ungemessen. Offen: Rückmeldung.

**Grafik-Verbesserungen 1 bis 4 (24.12., Max wählte „Punkte 1 bis 4“ aus der Analyse https://claude.ai/artifact/1CKEpgMb2w4bwsYiSFbXQD):**
*Kampf frei:* Bäume vor dem Helden bis 5 m durchsichtig (`impostor.gdshader`), Treffer und Tod glühen (`HIT_GLOW`) statt weiß zu blitzen,
Lebensbalken dünn und dunkelrot, Schadenszahlen kleiner und knochenfarben. *Text und Knöpfe* (`hud.gd`): ein großer Schriftzug zur
gleichen Zeit im oberen Viertel (Boss vor Stufe vor Combo vor Fund). Meldungen warten bis 2 s nach dem Kampf, kurze verfallen nach 20 s,
Antworten auf Knöpfe kommen sofort (`toast(…, now)`). Menü-Reihe im Kampf weg (`UiStyle.fight`), Tasten gehen weiter. Am PC keine
Handy-Knöpfe, Leiste tiefer (`UiStyle.bottom`), Symbole und Zoom am Bildrand (`UiStyle.right_edge`). *Held nachts:* kaltes Randlicht auf der
Rückseite, warmer Schein der Laterne auf der Kutte (`waechter.gdshader`), Schein ums Glas, dunklerer Boden unter ihm (`lantern.gd`).
*Klötze ersetzt:* `LookProp.flame/lantern/lamp_post` (Tor, Angreifer-Fackeln, Dorflaternen), `look/holzbau.gd` (Aschefänger, Übungsplatz,
Friedhof, Fässer, Gestelle, Zaun), Bruchkanten der Kiefern verkohlt (Atlas neu gebacken).
Offen aus der Analyse: 5 Menüs und Karten bebildern, 6 Orange nur für Glut, 7 Dorf nachts und Boden (neuer Gesamt-Look).
Bildrate am Handy ungemessen, Rückmeldung offen.

**Balance nach dem Bot-Lauf (24.12., Max: „Alle elf“; Messung: https://claude.ai/artifact/BzKGEcWht2poFQv5mxZbG3):**
Runen: `rune_damage` 1,8 → 1,2, Thorn-Kette springt nur noch 1- statt 6-mal weiter, Pyre Choir ohne ×1,5 und ohne wachsenden Kreis
(+405 → +117 % Schaden). Letzte Nacht: `final_siege_size` 90 → 70 (nach besiegtem Hauptmann 70 → 55), Avatar 4000 → 1500 Leben, Schaden
×2,5 → ×1,5. `fire_wood_reserve` 10 → 20, dafür `fire_wood_start` 20 → 30. Dorfrat: Tor Stufe 3 ab Tag 8 von sich aus (`council_gate_day`), ein schwaches Tor geht vor allem
anderen. Talisman von Verlorenen 12 → 4 %. Gruft: Gegner wachsen nur halb so schnell (`crypt_power_share`), Glut gibt dort 1 statt 2 s Öl
(`crypt_ember_oil`). Gemessen mit allem zusammen (4 Bot-Läufe, alle mit Pyre
Choir): Nächte 2–19 70 von 72 gehalten, letzte Nacht 3 von 4 (vorher 0 von 16), Tor Stufe 3 an Tag 9–10 in allen vier. Offen: Max' Gefühl,
ob die Nächte 8–18 jetzt zu ruhig sind.

**Erste Gruft „The Ossuary“ (24.12., Max: „Ok, lass das machen. Aber das Portal sieht noch nicht professionell genug aus“):** Eingang ist
ein Basalttor im Wald, 64 m genau nördlich vom Tor, einmal am Tag betretbar (nicht bei Glocke oder Belagerung). Drei Etagen, jedes Mal neu
gewürfelt (`look/gruft_bau.gd`, Ablauf `zones/gruft.gd`). Dunkelheit = Etage; je fehlende Laternen-Stufe Lichtkreis ×0,8. Stufen: Start 1,
Schwarzglas in der Werkstatt schleifen (`Config.lantern_glass` 4/6/9/13), wache Runen Wick/Dawn im Stab und Ankerfeuer je +1, Torchbearer +3. Glas liegt in
Seitenkammern (1/1/2 Kammerfunde), der Grabwächter auf Etage 3 (nur von hinten verwundbar) lässt 3 fallen; er bewacht das Ankerfeuer
(Laterne voll, Angreifer −10 %). Heimweg überall: Glutportal rufen (4 s knien, Treffer bricht ab, ⅓ Öl, bei der Glocke gratis). Beim Tod
bleibt das Glas auf der Etage liegen. Unten wird nicht gespeichert. Portal neu: Riss zwischen Basaltklauen (`look/glutportal.gd`).
**Alte Spielstände:** Dorf bleibt, die Außenwelt wird einmal neu ausgelegt (`Run.MAP_V` 3). Noch nicht drin: Portal vom Lagerfeuer zurück
zum Ankerfeuer, Tiefe 2 und 3, gerettete Bewohner, seltene Runen. Bildrate am Handy ungemessen (rund 80–110k Dreiecke je Bild).

**Glutrunen im Stab (24.12., Max: „Ok, passt. Aber optisch muss es noch professioneller und hochwertiger aussehen“):** Drei Runen im Stab
ergeben einen Satz: WHEN (Auslöser), THEN (Wirkung), AND (Steigerung, darf fehlen). Neun Runen, 729 Sätze (`rune_data.gd`, `runes.gd`).
Eingesetzte Runen sind kalt und erwachen durch die Glut toter Gegner (`Config.rune_wake` 12). Sechs geheime Runenwörter: passen zwei von
drei, schwanken die Symbole; gefundene stehen im Kodex (Erbe „words“). Funde: die ersten drei nach je 8 Gegnern, dann eine am Tag, dazu jeder
Boss (`rune_kills_*`). Einsetzen im Gear-Menü (`ui/rune_panel.gd`), während der Belagerung gesperrt. Braucht kein Ausrüstungsteil.
Look (Max 24.12.: „Ja, einbauen“): neun Steine aus Max' Midjourney-Bild (`docs/konzept/ki/runen.webp`) in Beute und Menü, am Stab nichts. Haarfeine Glutsymbole ziehen
um den Helden durch den Boden (`runes.gd` ORBIT/SYMBOL): kalt Aschespur, wach glimmend, spricht der Satz heller, nahe Gegner → schwächer.
Symbole, Siegel und die Glutlinie `RuneFx.ripple` (statt der Druckwelle) liegen im Gelände: `shaders/rune_boden.gdshaderinc` folgt Bachbett und
Ascherippen, Linien verschwinden stellenweise unter Asche. Bilder: `tools/runen/runen_backen.py`.
**Ersetzt** Prozent-Runen, verborgene Runen, Verschmelzen, Abrieb und Runenwörter beim Schmied;
alte Spielstände bekommen ihre passenden Runen in den Beutel. Gemessen (9 feste Gegner, 60 s, bei `rune_damage` 1): zwei Runen +2 bis
+9 %, drei +4 bis +36 %; jetzt 1,2 (Balance, oben). Offen: Rüstung und Stiefel, Bildrate am Handy, Rückmeldung.

**Skill-Combos, die ersten drei (24.12., Max: „Jo geil!“; Entwurf https://claude.ai/artifact/6L4MAHMasUR7szddU397Ya):** Liegen zwei
passende Angriffe hintereinander in der Leiste (`SkillData.COMBOS`), wird der zweite zur Combo (`skills/combo.gd`): Schlag 1 bleibt
liegen, 1,2 s Stille (Rand dunkel, Bild rückt heran, drei Töne), Einschlag mit Name. Ohne Knopf, Dash oder Zeitlupe, höchstens alle 5 s.
Reap → Arrow = **Ash Crescent** (Bahn, 6 Waben), Bell → Reap = **Silent Cut** (2 Ringe, hält fest), Ember → Bell = **Pyre Bell**
(3 Ringe). Modifikatoren und Auren dazwischen stören nicht. Dash: Combo bleibt 4 s geladen. Glutfaden zwischen den Feldern zeigt matt
„passt“, glühend „geladen“. Der Schwung 1-2-3 ist gestrichen; was er im Schnitt gab, steckt in `Config.attack_damage` 1,28. Gemessen an
neun festen Gegnern über 60 s: mit Combo rund ein Viertel bis ein Drittel mehr Schaden als ohne. Shatter und Kindle gelten für normale
Schläge weiter. Offen: Bildrate am Handy, Rückmeldung.

**Asche von Bossen und starken Gegnern (24.12., Max: „Ja“):** Nacht-Bosse lassen 10 Asche fallen, Rottenführer und Erzfeind 5 (immer),
Verlorene und Brecher mit 25 % Chance 1 (`Config.loot_ash_*`, `RuneDrops._drop_ash`, `LootDrop` Art „ash“: glimmende Brocken mit kurzer
Lichtsäule). Sie liegt in der Trage, ohne Platz zu brauchen, und muss heim ans Feuer. Bot (3 Läufe, erste Tage): etwa 1–2 Asche am Tag.

**Formen im Lauf kaufen (24.12., Max: „etwas stark, wenn man direkt die halbe Map trifft“):** Legacy → Shapes schaltet mit Erbe-Asche nur
noch frei, welche Form bis zu welcher Stufe es gibt (Preise wie bisher). Jeder Lauf beginnt mit den Grundformen auf Stufe I; Freigeschaltetes
kauft man im Leisten-Menü („Buy shapes“ oder Form-Karte antippen) mit Asche aus dem Lager, nur für diesen Lauf (`skill_bar.run_forms`, im
Spielstand). `Config.run_form_price` 5/8/12, `run_raise_price` 12/24. Gemessen (Simulation): ein Aschefänger Stufe 1 bringt etwa 6 Asche am
Tag. Ausgegebene Asche fehlt am Ende im Erbe. Alte Spielstände starten ohne gekaufte Formen, Freischaltungen bleiben.

**Unterschiedliche Bewohner, die stärker werden (24.12., Max: „Ja, alle acht einbauen“, „Übung, dann Glut-Ritual“; Entwürfe im
Projektordner look/bewohner/):** Die erste Eigenschaft bestimmt den Körper: elf Arten als Mann und Frau, dazu Junge und Mädchen, alle aus
Formeln (`tools/figur/bewohner_formen.py`, um 5500 Dreiecke); der Name streut Größe und Stoffton. Der alte Einheitsbauer ist gelöscht.
Stufen (`Resident.rank`): Newcomer → **Proven**, sobald ein Können Stufe 3 erreicht (`Config.proven_*`: Leben ×1,25, Aufsatz am Körper) →
**Emberforged** im Glut-Ritual (Residents-Menü, „Forge in embers“): Er geht ans Lagerfeuer, der Held muss dabeistehen und gibt 75 %
der Erfahrung, die sein nächstes Level kostet (`forge_share`). Leben und Schaden ×2, Arbeit ×1,5, höchstens drei zugleich, ihr Tod ist
endgültig. Wachhelm, Schild und Lederwams (auch am Boden liegend) sind jetzt richtige Stücke statt Grundkörper. Gemessen am Feuer mit
acht Bewohnern: 90 statt 180 Zeichenaufrufe, 202k statt 258k Dreiecke; Bildrate am Handy ungemessen.
**Nachgebessert (Max: „sehen mir zu sehr nach Helden aus … halbwegs normale Bewohner“):** schmale Schultern, lockerer Kittel und Hose oder
langes Kleid, je Eigenschaft nur ein, zwei Alltagsmerkmale (Schürze, Wolldecke, Tasche, Augenbinde …) und ein eigener Stoffton. Proven =
Lederkragen statt Schulterplatte, Emberforged = angekohlter Kragen mit glimmendem Saum und Glutanhänger statt Brustpanzer. Werte unverändert.

**Dorfrat entscheidet über Zimmerei und Tor (24.12., Max; Einbrüche bleiben, wie sie sind):** `council._gate`: Die erste Torverstärkung
will der Rat immer (sobald eine Kochstelle steht, vor neuen Häusern), die zweite ab Tag 8, sonst, wenn das Tor in der letzten Belagerung unter die
Hälfte fiel (`gate.low`, im Spielstand). Er baut dafür selbst, was fehlt (Holzfäller, Steinbruch, Zimmerei; für Stufe 3 Köhlerei, Mine 2,
Werkstatt 2). Bis das Tor sein Eisen und seine Kohle hat, fangen Schmiede und Rennofen damit nichts anderes an (`council.saves`). Es gilt
der Schalter im Lager-Menü: „Suggestions“ fragt, „Acts alone“ baut. Bot, 4 Läufe mit „Acts alone“: Stufe 2 an Tag 3–4 (vorher nie),
Stufe 3 an Tag 9–10 in drei Läufen; ab Nacht 6 fällt das Tor beim Bot weiter oft, mit Stufe 3 hielt es 3 von 5 Nächten.

**Nacht-Look mit Glutstrom (24.12., Max: „Ja, alles einbauen“, Vergleich im Projektordner look/glutstrom/):** Getötete Gegner zerfallen zu
Glut, die in den Helden jagt (`ember_stream.gd`, ein MultiMesh, höchstens 220 Körner). Bei der Ankunft zählt sie: Erfahrung in der Leiste,
Öl für die Laterne (`Config.ember_oil` 2 s je Erfahrungspunkt, in der Gruft 1 s) und Auflodern (`ember_flare` 0,45, nur im Bild: für Gegner und Sicht gilt
weiter `get_light_radius`). Laternenlicht 2,4 → 5,5 und zur Kamera versetzt, Baumschatten löschen den Lichtkreis nicht mehr. Lagerfeuer aus
drei weichen Flammenzungen. Bewohner mit Kapuzen und dunklerer Haut. Glut überstrahlt (`look_bloom`, nur Full Glory). Offen: Bildrate am Handy.

**Fehler Kette (24.12.):** Starb der Gegner, während die Asche-Kette flog, warf das Spiel jedes Bild eine Fehlermeldung (102 je Kette,
`ash_fx.chain`, jetzt `weakref`). **Balance-Messung mit Bot** (Projektordner werkzeuge/bot/): Mit Holztor (200) hält das Dorf Nacht 2–5
etwa jede zweite Belagerung, ab Nacht 6 fiel das Tor in jeder gemessenen Nacht. Ein Tor mit 350 half nur
wenig; gelöst über den Dorfrat (oben).

**Düstere Pilze (23.12., Max' Wahl aus drei Entwürfen, Projektordner look/pilze/):** Die flachen türkisen Scheiben sind weg. In den Beeten
der Sammlerhütte und in ihren Körben wachsen „Wundkappen“ (dunkle, aufgerissene Hüte, aus den Rissen glimmt es türkis), an wilden Stellen
„Schädelbrut“ (graue Pilze um einen Schädel mit glimmenden Höhlen). Alles aus Code (`look/mushrooms.gd`, `shaders/pilz*.gdshader`), je drei
Formen, einmal gebaut und geteilt (4–7 Tsd. Dreiecke je Stelle). Fünf Teile verschwinden beim Pflücken nacheinander; der Schädel bleibt
auch an leeren Stellen liegen. Offen: Bildrate am Handy.

**Abholzen wie in echt (23.12., Max: „der Baum wackelt nicht dann, wenn die Axt einschlägt“, „gesamter Ablauf, wie er in echt wäre“,
„man steigt immer dort ein, wie der Baum gerade ist“):** Neue beidhändige Axthiebe aus Code (`look/axthieb.gd`); gearbeitet, gezittert
und geklungen wird genau im Treffer-Bild (`forest.hit`), für Held und Bewohner (auch Feuerholz und Dolch). Ablauf je Baum (40 Holz wie
bisher): Fallkerb (5), Fällschnitt von der Gegenseite (3), kippen, entasten vom Fuß zur Spitze (`Config.tree_limb` 10), Stamm von der
Spitze her in 7 Stücke hacken (22), Stumpf (2). Der Zustand samt Fallrichtung und angefangenem Holz steckt im Baum und im Spielstand;
`forest.work_at` sagt, wo und wie es weitergeht, Held und Bewohner gehen von selbst dorthin. Bewohner machen angefangene Bäume zuerst
fertig und nehmen sich möglichst je einen eigenen. Der Ladekreis am Baum ist weg. Ertrag der Bewohner in der Simulation wie vorher (41–45
statt 44 Holz in 800 s), der Held braucht wegen der Wege etwas länger. Offen: Bildrate am Handy, Klang.

**Pilze gegen Getreide, Pilz-Wahn, Feldarbeit (23.12., Max):** Pilze sind sofort da und stetig, aber wenig; Getreide kommt erst zur Ernte,
bringt dann mehr. Das Feld reift als Ganzes (`farming._phase`: säen → warten → mähen), dazwischen sind die Bauern frei. Gemessen
(Simulation, Stufe 1): Sammlerhütte + Hain 21–23 Pilze/Tag (davon ~11 auch ohne Hütte), Farm + Kochstelle ~26 Brei/Tag (vorher 25 zu 18).
`mushroom_bed_seconds` 60 → 90, `kitchen_porridge` 2 → 3, Brot 5 → 8, mit Mühle 7 → 10, `field_sow/harvest_seconds` 10/12.
**Pilz-Wahn** je Bewohner (`resident.madness`, `digest`): +6 je Pilz, −12 je anderer Mahlzeit; Stufen 25/50/75 drücken die Stimmung um
6/15/30. Nur Pilze: erste Stimmen Tag 4, halbes Dorf Tag 6, gezeichnet ab Tag 9, bis Tag 12 niemand verloren; gemischt: niemand. Wer
Stimmen hört, meidet Pilze, wenn anderes da ist. **Altar** ab Stufe 1: Betroffene beten von selbst, einmal am Tag, −4/−8/−14.
**Bewegungen** (`tools/figur/feld_backen.tscn` → `look/figur/feld.res`): mit der Sense mähen (der Bestand fällt mit), Garbe binden und auf den
Armen einbringen, von Hand säen, knien und pflücken (der Pilz verschwindet beim Griff, `body.picked`). Jeder Bauer hat sein eigenes Beet.

**Knöpfe im Stil „Glutlinie“ (23.12., Max' Wahl aus drei Entwürfen, Projektordner look/knoepfe/):** Alle Knöpfe sind weiche dunkle
Bänder mit feiner Linie (`ui/glut_box.gd`, `UiStyle.dress`), gedrückt/gewählt steigt Glut auf, der wichtigste Knopf ist glutgefüllt.
Menü-Reihe und die vier Knöpfe oben rechts haben Linien-Symbole (`assets/ui/symbole/`), dort untereinander (`place_corner`).
Dash/Attack und leere Skill-Felder sind feine Ringe. Die alten Midjourney-Steinknöpfe und ihre Werkzeuge sind gelöscht. Der
Rahmen des Gebäude-Menüs und das Hauptmenü (Max' Bilder) bleiben.

**Lebensbogen links, Knopf „Menu“ (23.12., Max):** Der Bogen steht jetzt wie eine Klammer links neben dem Helden (füllt sich von unten,
Verstand-Linie außen), die Trage bleibt unter den Füßen. „Menu“ unter „Save“ führt ins Hauptmenü (`main_menu.open_from_game`):
speichert automatisch, der Lauf wartet angehalten dahinter, „Continue“ macht genau dort weiter. In der Belagerung kann nicht
gespeichert werden; dafür wird bei der Warnung 5 s vorher gespeichert (`save_game.save_soon`), dort landet man nach dem Schließen.

**Nur Kluge führen den Dorfrat (23.12., Max):** Vorsteher wird nur, wer Klugheit ≥ `council_wits` 4 hat (vorher
`council_foresight`), der Rat plant dadurch immer voraus. Ist niemand klug genug, ruht er: keine Vorschläge, kein eigenes
Bauen, kein eigener Holz/Essen-Vorrang; Meldung + Hinweis im Lager-Menü. Von den vier Ersten ist immer mindestens einer klug
(vorher in rund jedem vierten Lauf keiner).

**Statistik der oberen Leiste und Trage am Helden (23.12., Max):** Antippen der Leiste zeigt acht Rohstoffe (`GOODS_SHOWN`: Holz, Essen,
Stein, Bretter, Getreide, Werkzeug, Pfeile, Heilkräuter) mit Vorrat und +/− pro Tag; Glocken-Knopf, Belagerung und Bitten
rutschen solange nach unten (`hud.top_end`). Was der Held trägt, steht mit Symbolen direkt unter dem Lebensbogen statt oben rechts.

**Pilzzucht ab Stufe 1 (23.12., Max: „muss direkt losgehen und halbwegs kontinuierlich funktionieren“).** Die Sammlerhütte
legt beim Bau eigene Beete im Hof an (`building._plant_beds`, `resource_node.gd`), 3 je Hütte, jede Stufe 2 mehr, gleich voll
(5 Pilze). Danach wächst laufend Pilz für Pilz nach, je Stelle einer alle `mushroom_bed_seconds` 60 s; das gilt auch für wilde
Stellen in 16 m. Vorher war eine Stelle erst leer und kam nach 200 s zurück, ohne Hain in der Nähe gab es nichts. Name
„Mushroom Farm“, Bedingung Kräutergarten und ×4 auf Stufe 3 gestrichen. Beete stehen im Spielstand (`beds`).

**Update-Knopf ohne Installation (23.12., Max: „alles von alleine updaten“):** Die App lädt nur noch die Spieldaten (~37 MB,
`Aschen-<Build>-<Hülle>.pck` im Release „android“), prüft die Prüfsumme und startet neu. `scripts/boot.gd` (erstes Autoload)
legt sie beim Start über die App, `ui/update_button.gd` fragt beim Start und beim Zurückkehren nach dem neuesten Build. Zwei
Fehlstarts → Update wird gelöscht, die App läuft mit ihren eigenen Daten. Spielstände bleiben. **Eine neue APK von Hand ist nur nötig,
wenn sich die Hülle ändert:** Godot-Version, `project.godot` (auch neue Autoloads), `boot.gd`, `assets/ui/fonts/`, Android-Teil
von `export_presets.cfg`. Also diese Dateien nur ändern, wenn es sein muss, und Max dann sagen, dass er neu installieren muss.

**Große Kiefern und echtes Baumfällen (23.12., Max: „so groß wie in echt“, „dass er umkippt und da dann liegt“; freigegeben):**
Bäume 8–15 m statt rund 3 m, mit Bartflechten, Nadelteppich und glimmendem Baumrest. Im Umkreis von 4,5–7,5 m um den Helden
werden Kronen kahl (jeder Baum liegt belaubt und kahl im Atlas), damit man Held und Gegner sieht. Nach `Config.tree_fell` 8 Hieben
kippt der Baum weg vom Helden, schlägt auf (Staub, Klang, Kamerastoß) und bleibt liegen; die übrigen 32 Holz kommen aus dem Stamm,
der dabei erst die Nadeln verliert und dann kürzer wird. Holzmenge gleich, Spielstände bleiben gültig (`forest.standing`). Der Held
schwingt beim Hacken Axt bzw. Spitzhacke. Bildzeit im Container wie vorher. Clip: Projektordner look/kiefern_gross/.
Offen: Bildrate am Handy, Klang (`creak`, `timber`), Gegner unter Kronen weiter weg.

**Sichtbares Getreide (23.12., Max: „Man sieht nicht, wie das Getreide wächst“; reif = fahles Stroh, seine Wahl).**
`fortress/field_crops.gd` (`FieldCrops`, ein MultiMesh + ein Boden-Netz je Farm): Furchen und Halme je Beet nach der echten
Reife (`cell_state`/`cell_t`): leer, Keim, halbhoch, Ähren, reif, Stoppeln bis zur neuen Saat. Beim Wachsen ändert sich nur
der Shader-Wert `cells` (`getreide.gdshader`, Boden `acker.gdshader`). Battery Saver: weniger Büschel.

**Geist des Ahnen (23.12., Max: „Fahler Geist“; Ahnenmasken Build 3 von 3):** In der Schicksalsnacht der getragenen Maske
(gefallen: Nacht seines Todes, Sieg: jede Boss-Nacht) tritt er beim Helden aus der Asche und kämpft bis zum Morgen mit seinem
Lieblings-Skill (Grundform, Karte I). `ancestor.gd` = Verhalten, `look/ahne.gd` = Aussehen. Schaden `Config.ancestor_damage`
0,5 des Helden (wächst mit dessen höchster Angriffsstufe), alle `ancestor_interval` 1,9 s; Rache-Bonus gilt auch für ihn.
Unverwundbar, Gegner beachten ihn nicht. Test: 4 Kriecher in 13 s teils bis ganz erledigt, je nach Skill.

**Aschkrähe im Stil der neuen Gegner (23.12., Max: „Krähen an Gegner angleichen“; freigegeben):** Körper aus Formeln
(`crow`, `crow_wing`, `crow_sack` in `gegner_formen.py`): aufgerissener Rücken mit Glut, nackter Schädel, verkohlte Federspitzen,
Beutel als Beute. Flügel aus Arm und Hand, `crow._flap` schlägt, segelt und rüttelt beim Stehlen. Kein Randlicht (`EnemyBase.rim`),
an Federn flimmert es. Augenkugeln leuchten nur noch im Dunkeln (auch beim Lichtfresser). Werte unverändert.

**Mehr Nahrung (23.12., Max: „recht wenig Nahrung“).** Engpass war die Kochstelle: ihr Koch trägt Getreide und Brei
selbst, schneller kochen half in der Simulation kaum. Jetzt 1 Getreide → `Config.kitchen_porridge` 2 Brei (vorher 1, auch
beim Kochen in der Freizeit), Brot 3 → 5, mit Mühle 4 → 7. Simulation Tag 9 mit je einer Kochstelle, Farm und
Sammlerhütte (18–22 Bewohner): 83–120 Nahrung statt 50–56, Bilanz deutlich positiv.

**Obere Leiste und Lebensbogen (23.12., Max: „weniger Symbole oben“, „Lebensleiste wie links oben“ = sein Midjourney-Bild):**
Oben stehen nur noch Tagesuhr (Tag, Phase, Belagerung rot), Holz, Essen in Tagen und Bewohner (`hud.gd` `_draw_topbar`), mit Pfeil
steigt/fällt; Antippen zeigt 8 s Feuerzeit, Bilanz, Zuzug, Wind. Andere Waren nur im Lager. „Carrying“ nur beim Tragen.
Leben = roter Bogen am Boden um die Füße (`_draw_player_bars`), Schild weiß; dünner Außenbogen = Verstand (Glut), der Wahn frisst
ihn von rechts violett. Zahl und Stufenname am Helden sowie `hero_bar_width` gestrichen. Offen (Entwurf, ohne Max' OK): Touch-Knöpfe nur bei Touch.
Belagerung, Boss-Balken und Meldungen stapeln sich jetzt von oben nach unten (vorher übereinander), Angreiferzahl steht im Titel.

**Dash-Nachbild repariert (23.12., Max: Fehlermeldung „source mesh must be a valid ArrayMesh“):** Seit den Kampfbewegungen (#528)
griff der Dash statt des Heldenkörpers die Stabspur, das Nachbild blieb leer. Jetzt fest `Figur.body`. Das Nachbild friert nur noch
die Knochen ein statt das ganze Netz neu zu rechnen (`ImpactFx.ghost`): 0,16 statt 9,5 ms im Container, dreimal je Dash.

**Blut (22.12., Max: „bring blutsplatter mit ins Spiel“).** `scripts/blood.gd` (`Blood.hit` bei Treffern, `Blood.burst` beim Tod):
Tropfen und Schwaden fliegen in Schlagrichtung (`blut_tropfen.gdshader`, neu gemalt wie der Pinselschlag), Flecken und
Lachen am Boden (`blut_fleck.gdshader`, Formen `assets/look/blut.png` aus `tools/look/blut_backen.py`), erst nass und
dunkelrot, nach ~25 s geronnen. Held und Bewohner bluten auch; Steinkoloss nicht (`enemy.bleeds` 0), Wiedergänger wenig (0,7).
Zwei Zeichenaufrufe für alles; feste Plätze: 320 Flecken / 400 Tropfen (Battery Saver 160 / 200), der älteste zerbröselt.
Regler „Blood“ (`Config.blood`, 0 = aus, 2 = doppelt). `miniature.gdshader` lässt tiefes Blutrot stehen (wurde zu Schwarz
entsättigt), Glut bleibt unberührt. Blut brennt nicht (Brandschaden ohne Spritzer), im Bach bleibt kein Fleck.

**Bell Toll als Pinselschlag (22.12., Max: gemalter Kampf-Clip als Vorbild, erste Probe „zu statisch und sauber“; zweite
freigegeben):** Nur Bild, Schaden unverändert. `AshFx.slam()` ersetzt bei Bell Toll Fahnen und Wellen: Der Boden reißt an der
Stabspitze auf (`asche_riss.gdshader`, Umriss und Uhr vom Wabenfeld), rund 140 Pinseltupfer fliegen in ungleichen Garben auf
eigenen Bahnen und werden 14-mal je Sekunde neu gemalt (`asche_strich.gdshader`), danach bricht es viermal aus den Rissen nach.
Battery Saver halbiert die Tupfer. Clip: Projektordner look/pinselschlag/. Offen: Bildrate am Handy.

**Asche-Kiefern (22.12., Max: „Erstelle solche Bäume, nutze nur Code“, Vorbild Kiefern-Reel von Gab3D; gewählt: Asche-Farben):**
Der Wald besteht aus Kiefern statt toter Stämme: dicht, halb tot (rostrote Krone), abgebrochen, schief; dazu passende
Stümpfe. Form (`tools/impostor/tree_hd.gd`), Rindenplatten und Nadeln (`tree.gdshader`, Farben `bake.gd` PALETTE) sind rein
gerechnet, die Poly-Haven-Rinde ist raus, `tree_mesh.gd` auch (Stumpf = fünfte Atlas-Zeile). `impostor.gdshader`: Wind
(`wind`), Kronen vor dem Helden werden gerastert durchsichtig (`hero`), Licht trifft die echte Tiefe. Bäume etwa ein Viertel
höher. Bildzeit im Container wie vorher, Download +1,5 MB. Bilder: Projektordner look/kiefern/. Offen: Bildrate am Handy.

**Kampfbewegungen aus Code (22.12., Max: „genau solche smoothen Animationen“, drei Vorbild-Clips; freigegeben):**
`scripts/look/kampfkunst.gd` ersetzt die fertigen Angriffs-Animationen des Helden. Eine Pose sind Zahlen (Hüfte, Drehung, Rücken,
Griff, Stab, Füße), ein Angriff 3–6 Schlüsselposen um den Treffmoment; Arme/Beine per IK. Sieben Bewegungen: Hieb/Rückhand/Wirbel
(Sichel im Wechsel), Wirbel (Scythe, Ash Storm), Sprungschlag mit Drehung (Bell), Aufwärtshieb (Shadowrend), Stoß (Lance, Light
Arrow, Hook), Wurf (Ember, Seeds, Bind), Stab rammen (Segen, Purge, Scream). Jeder Hieb klingt 0,12 s aus und fließt in die nächste
Ausholpose; im Laufen schlägt nur der Oberkörper. Stabspur `shaders/stab_spur.gdshader`; bei der Rückhand fegt das Bodenfeld
andersherum. Stehen/Laufen wechselt weich (`Figur._pace`). Schaden und Tempo unverändert. ~0,16 ms je Bild im Container.
Clip: Projektordner look/smooth/.

**Neue Gegner-Körper (22.12., Max: „viel zu unprofessionell … richtig nice modern und brutal“; freigegeben 23.12.):** Alle acht Gegner sind
eigene Figuren, komplett aus Formeln: `tools/figur/gegner_formen.py` (Baukasten `form.py`: Abstandsfelder → feines Netz → Spielnetz mit
UV, Gewichten und gebackenen Texturen), dann `gegner_bauen.gd` → `assets/look/gegner/`. `Figur.enemy(art, glut, größe, rollen)`, starre
Teile `EnemyBase.add_part`. Glut steckt in der Leuchttextur, ein Durchgang statt zwei. Fleck unter den Füßen (`ground_shadow`). Boss-Farbton
je Stufe in `boss.gd TIERS`. Ranger-Gewand gelöscht. Ersetzt auch den alten Steinkoloss (Blender); der Weg
über starre Blender-Teile ist gelöscht (`blender_model.gd` liefert nur noch die Kiste). Werte, Tempo und Trefferflächen unverändert.

**Rammbock-Träger (22.12., Max: „wirre Konstruktion … viel zu viel Schaden, ohne Vorwarnung“; freigegeben 23.12.):** Die Ramme hängt rechts an
vier Ketten an einem Gerüst auf seinem Buckel (`rig` in `gegner_formen.py`), links ein Gegengewicht; `Breaker.Carry` lässt sie pendeln und
führt beide Hände per IK (`Figur.reach`, auch für den Stab des Helden). Gegen den Helden: 1,3 s Ausholen mit Warnstreifen am Boden
(`breaker_windup`), Richtung steht ab Beginn fest, Schaden 11 statt 18 (`breaker_damage`), Pause 1,5 s. Vorher traf er sofort bei
Berührung. Nebenbei behoben: im Lager brach `_physics_process` das Ausholen von Verlorenem, Schildträger, Wiedergänger und Nacht-Boss in jedem Bild ab, sie
schlugen dort nie zu (`_raid_fights`).

**Gegner-Bewegungen im selben Stil (22.12., Max: „danach auch Gegner“; freigegeben 23.12.):** `tools/figur/gegner_backen.gd` rechnet
Posen mit `Kampfkunst` und backt sie in `assets/look/figur/gegner_kunst.res` (kostet im Spiel nichts extra). Wiedergänger: beide
Fäuste/Kralle, Kriecher: Sprung vor dem Biss, Schleuderin: Wurf mit Ausholen (Geschoss fliegt im Treffmoment), Schildträger:
Schildstoß, Boss: Schwerthieb und Sprungschlag (Fläche). `Figur.enemy_act(rolle, zeit)`: `zeit` = Sekunden bis zum Treffer, nur das
Ausholen dehnt sich. Treffer ab 3 Schaden: Zurückzucken (nicht Boss, Ramme, Kriecher; unterbricht keinen Angriff). Schaden,
Vorwarnung und Tempo unverändert.

**Asche-Skills (22.12., Max: Effekte aus dem Reel „Aurea Fyllo“ als dunkle Asche; „Einbauen, Lanze fahl“; dann „mach die
anderen skills, pass es dem Hexagonfeld an, das kannst du smoother“):** Nur Bild, Schaden unverändert. Wabenfeld und Effekt
teilen eine Uhr (`HexField.clock` in `scripts/hex_field.gd`): Beim Ausholen kriecht Glimmen vom Helden nach außen, beim Schlag
läuft in 0,2 s eine Front über die Waben, dann verglühen sie (0,95 s). `skills/ash_fx.gd` füllt genau diese Waben:
`slash` (Sichel, Schneide folgt dem Wabenrand), `beam` (Lance, Light Arrow, Purge), `thorns` (Shadowrend, Binding Light),
`plumes` (alle übrigen), `meteors` (ferne Formen), `wave` (Rundum-Formen, Explosionen), `chain` (Chain Hook). Lichtskills in
Knochenlicht (`pale`). Ash Storm = Trichter, Bulwark = `ash_dome.gd`. Ersetzt und entfernt: `bell_wave.gd`, `hex_glow.gdshader`.
Bilder und Clip: Projektordner look/asche_skills/. Offen: Bildrate am Handy.

**Große Karte (22.12., Max: „mindestens ne halbe Minute laufen, bevor man einen neuen besonderen Ort sieht“; gewählt: 30 s
Abstand + Heimweg-Schrein):** `scripts/zones/outland.gd` – Halbkreis um das Tor, Radius 405 m (rund 25-mal so groß), je Lauf
ausgewürfelt. Vier Wegmarken 195 m, sechs (mit Boss) 382 m vom Tor, alle mind. 183 m auseinander. Ausgetretene Pfade (`TRAILS`,
Boden-Shader `trail`), etwa alle 6–10 s ein kleiner Fund (Pilze, Erzader, Feuerstelle, Gerippe, Grab mit Hinterhalt:
`small_find.gd`), dichter Wald als Rand. Gegner erscheinen bis 55 m um den Helden und verschwinden ab 75 m. Randschein 215 m.
Heimweg-Schrein je Wegmarke (`home_shrine.gd`): einmal am Tag 3 s knien → Lagerfeuer, Treffer bricht ab. Bäume (~11 000),
Felsen, Funde und Bodenkacheln gibt es nur rund um den Helden; gemessen gegen #524: gleiche Ladezeit, Bild etwas schneller.
Alte Spielstände: Dorf bleibt, draußen wird neu angelegt (`Run.MAP_V` 2). Die Zonen draußen (`ZoneDefs.ZONES`) sind weg.

**Rückmeldung zu #523 (22.12., Max: „Kutte etwas zappelig, sonst nice“):**
- `Figur.Cloth` ruhiger: Tempo in m/s (unabhängig von der Bildrate), Stoff macht 80 % der Körperbewegung sofort mit
  (`FOLLOW`), Bein-Druck kommt/geht weich (`PUSH`/`FALL`) und gibt keinen Schwung. Zittern der Säume im Test (120 Hz
  Bild, 60 Hz Bewegung): Stand 231 → 10, Gehen 399 → 104, Rennen 1201 → 276, Dash 1192 → 244 m/s².
- Laternen-Leiste im HUD gestrichen. Das Glas am Gürtel zeigt das Öl (`lantern.gd` FLAME → EMBER → SOOT = aus) und
  hängt immer aufrecht; Lichtstärke fällt stärker mit (0,6–1,6). Im Wahn lügt jetzt das Glas statt der Leiste.
- `dash_duration` 0,18 → 0,21 (gut 15 % weiter: Dash 3,6 → 4,2 m plus Ausrutschen).

**Held „Wächter“ neu aufbereitet (22.12., Max: „Ja, einbauen“).** Max: „cleaner, professioneller, ähnlich wie
Diablo 4“. Ursache des alten Looks: Bilder saßen ~25 px neben dem Modell, Seiten waren verschmiert, Ärmel/Kutte verwachsen.
- `tools/figur/waechter_backen.py` (trennt Rumpf, Ärmel, Beine; Bettrolle als Form; backt Farbe/Relief/Rauheit aus drei
  Ansichten in `quelle/ansicht_*.png`) → `waechter_bauen.gd` → `waechter.res` + `waechter_{farbe,normal,orm}.png`.
- Stoff: `Figur.Cloth` (Pendel an 28 eigenen Knochen, Beine schieben die Kutte), ~0,06 ms je Bild im Container.
- `shaders/waechter.gdshader` (ersetzt moench): eigenes Randlicht mit Relief (`Lights.set_rim`), Saum glimmt (`ember`).
- Laterne am Gürtel (`Figur.hang_lantern`) statt gelber Scheibe an der Hand; Stab gedrechselt (`_turned`).
- `rim.gdshader`: abgewandte Flächen leuchten nicht mehr weiß (gilt für alle Figuren).

*Kurz halten. Älteres steht in `docs/FORTSCHRITT_ARCHIV.md`; wie alles zusammenhängt in `docs/SYSTEME.md`.*

**Licht lesbarer (22.12., Lupe Schritt 1, Max „Ja“):** Tag kühl-grau und deutlich heller (`day_night.gd` DAY_* Ambient
0,95 / Sonne 0,95, `Config.darkness_day` 0,6 → 0,2, Tagesschleier + Dunst kühl, Boden draußen `out_dim` 0,85), Nacht
unverändert. Tag-Sicht im Spiel davon entkoppelt (`Lights.DAY_SIGHT_NIGHT` 0,625 = alter Wert). Randlicht
`readable_rim` 0,6 mit pow 3,5 (schmaler Saum). Pfützen spiegeln fahl grau mit Kräuseln + nassem Saum
(`look_ground.gdshader`). Asche 650 Flocken, nahe Flocken höchstens 1,3× groß, vor dem Helden nur jede dritte.
Bilder: Projektordner look/licht_lesbar/.

**Kupferstich ganz raus (22.12., Max: „ist eigentlich schon lange draußen“):** Die Schraffur am Lichtrand
(`darkness.gdshader` `engrave`, `Config.look_engrave`, Regler im Werte-Menü) war noch an und lag als schräges
Streifenmuster über dem Boden. Komplett gestrichen, samt Shader-Wert `fade` (nur für die Striche).

**Wald als Impostor (22.12., Max: „wir versuchen es mal“, Idee aus Video „Octahedral Impostor“):** Bäume sind je ein Viereck
zur festen Kamera (`shaders/impostor.gdshader`), Bilder aus `assets/look/wald/baum_{farbe,normale,tiefe}.webp` (je Wuchsart
8 Drehungen), gebacken mit `tools/impostor/bake.gd`, danach `saum.py`. Normalenbild = Laterne beleuchtet mit Relief,
Tiefenbild = Figuren stehen richtig hinter Stamm/Ästen. `forest.IMPOSTOR_RECT` kommt aus der Ausgabe des Bäckers.
Wegmarken-Bäume bleiben 3D. Später möglich: Felsen, Ruinen.

**Karte lesbar (21.12., Max: „einzigartig, düster, hochprofessionell“, Glutader gestrichen):** Entwurf
https://claude.ai/artifact/VFiA5jmqpW3nB8JJRwTFGG. `scripts/look/wegmarken.gd`: Torschlucht vor dem Tor (zwei Basaltgrate,
am Tor niedrig, je ein Schleichpfad), zehn Wegmarken je Zone mit eigener Silhouette und Akzentfarbe (Glut/Mond/Grün/Rot),
gezeichnet über der Dunkelheit (22.12.: Max' Midjourney-Bilder `assets/look/wegmarken/`, `LookProp.make(…, over)` →
`shaders/look_prop_mond.gdshader`, gemeinsamer Teil `look_prop.gdshaderinc`; Helligkeit DAY_TINT 0,75 / NIGHT_TINT 0,6 /
MOON_LIFT 0,7, Kollision je Marke in MARKS) mit
eigenem Schein (`darkness._update_cold`, Gruppe „wegmarke“, nur Bild). Gebietstitel über `hud.found` (einmal je Besuch,
11 m), Randschein für Wegmarken außerhalb des Bildes (`shaders/randschein.gdshader`). „Food N“ nur bis 7 m.
Arena-Schild weg (Speere mit Bannern). Bäume/Felsen weichen Graten und Wegmarken. Offen: Regionen
mit eigener Handschrift (Boden, Dichte), Krähen fliegen auf, Rauch aus dem Schlot.

**Battery Saver (21.12., Max: Handy wird warm):** `Config.power_save` (am Handy Standard an), Werte über `Config.eco(voll, sparen)`.
Sparen: höchstens 30 FPS, pausiert/Menüs 15 (`Config._process`), 3D-Auflösung ×0,75, Lichtkarte ×1,7 gröber, Schatten nur an
den 4 nächsten Lichtern (8 Werfer je Licht), Lichtschein 4, keine Tilt-Shift-Unschärfe, Asche/Funken/Treffer-/Rauch-Teilchen
halb. Knopf ganz oben im Werte-Menü „Graphics: Battery Saver / Full Glory“. Renderer Compatibility: kein FSR/SSAO/Glow.

**Große Dorf-Dateien aufgeteilt (20.12., Max):** Spiel unverändert. `fortress.gd` 3.529 → 846 Zeilen, `resident.gd`
3.031 → 1.369, `building.gd` 2.697 → 1.056; die Teile liegen in 18 eigenen Dateien (Übersicht in `docs/SYSTEME.md`,
Abschnitt „Teilsysteme“). Nebenbei: `class_name` für Festung/Bewohner/Gebäude statt Preload-Konstanten,
`is_outside_kind` = `is_outwork`, ungenutztes `armed_target` gestrichen. Neue Prüfungen: `tools/pruefen/speichern.tscn`
(Speichern + Laden) und `SIEGE=1` für die Simulation.

**Rat „Acts alone“ fragt nichts mehr (20.12., Max):** Steht der Dorfrat auf „Acts alone“, kommen keine Bitten-Karten
mehr (auch keine Gespräche, Trauer, Botengänge, Wahn-Verdächtigungen). Holz/Essen-Vorrang ruft der Vorsteher
selbst aus und meldet es nur (`pleas._act_alone`). Bei „Suggestions“ bleibt alles wie bisher.

**Ahnenmasken nach Lauf, Build 1 von 3 (20.12., Max):** Entwurf https://claude.ai/artifact/DtexmZftLzmaDSiQPkDHDK.
Maske speichert jetzt Herkunft, Lage, Glut, Flüche, Töter (`stats.last_foe`). Segen-Stärke `p` = (0,4 + `mask_per_night`
0,055 × Nächte) × (1 + `mask_per_glut` 0,1 × Glut), Last-Stärke `bp` 0,5–1,5 nach Messwert (`Run._scaled`, Zahlen im Text
wachsen mit, `_scale_text`; alte Masken 1,0). Vermächtnis: Rache +`mask_vengeance` 30 % gegen die Gegnerart des Töters
(`combat.hit`), Fluchbrecher (Sieg-Masken: Flüche des Ahnen wirken halb). Stimme `Run.whisper` beim Aufheben und in der
Schicksalsnacht (gefallen: Nacht danach; Sieg: Boss-Nächte, `siege._night_step`). Build 2: Masken-Bild `MaskArt.texture(m)` (scripts/mask_art.gd): Grundmaske je Herkunft
(assets/ui/masken/, aus Max' Raster docs/konzept/ki/masken_raster.png; alte Masken fest nach id), darüber Risse (Sieg
Gold, Niederlage dunkel + ausgebrochenes Stück), Kerben je Nacht, Segen-/Last-Zeichen, Old Wound je Gegnerart,
Glutadern, Fluch- und Lage-Spuren. Zu sehen in der Gruft (Bild neben dem Knopf), vor dem Tor (Sprite3D) und im Gesicht
des Erzfeinds (hängt an seinen Augen). Build 3 siehe oben.

**Feinschliff (20.12., Max):** Asche fällt beim Dash nicht mehr kurz schneller (Flocken-Kasten richtet sich nach
`camera_width`, nicht nach dem Dash-Zoom-Kick). Dash-Klang startet 0,06 s in die Datei (`Sfx.play(…, from)`), knallt sofort.
Holzfäller/Steinhauer: Hack-Klang genau beim Auftreffen der Axt/Hacke (`Figur.tool_hit`, rechte Hand fällt unter 1,2 m),
nicht mehr beim Abschluss des Sammelns (`take_one(…, false)`). Farm: flache Acker-Keile und grüne Wachstums-Klötze
gestrichen (flackerten auf dem unebenen Boden), Pflöcke bleiben; was wächst, steht im Schild. Held klemmte nach dem
Bauen zwischen zwei Häusern: `player.unstick` sucht jetzt einen Fleck mit 0,8 m Luft und befreit ihn auch, wenn er ringsum
eingeschlossen ist: drückt er 1 s gegen etwas, ohne voranzukommen, prüft `_check_pocket`, ob er von dort 6 m weit
kommt (0,5-m-Felder), sonst springt er aus der Ecke (Zäune ab 0,1 m Höhe zählen). Prüfungen nutzen jetzt die echte Körperbreite
(`BODY_R` 0,39 statt 0,3 m). Notausgang (Max): kommt er 3 s lang beim Laufen keine 0,5 m pro Sekunde voran, steht er
wieder neben dem Lagerfeuer („Stuck – back at the fire“).

**Starke Karten holen länger aus (20.12., Max):** Wabenwert = Summe der Schadensanteile (Gelb 0,25 … Lila 1); je Punkt
über `form_windup_free` 3 kommen `form_windup_per_point` 0,1 s Ausholzeit dazu (`SkillData.form_windup`, `skill_bar.cast_time`).
Pfeil+Linie 0,65/0,95/1,33 s, Reap+Fächer 0,85/1,15/1,62 s, Glocke+Nova 1,6/1,9/2,35 s. Karten zeigen „+x s wind-up“.

**Formen im Legacy (20.12., Max):** Kampfschule gestrichen. Formen-Karten kauft man im Hauptmenü unter Legacy → Shapes
mit Erbe-Asche, sie bleiben für alle Läufe (Erbe "forms": {Form: Stufe}, `ui/shapes_page.gd`, `skill_bar.legacy_forms`).
Preise `legacy_form_price` 20/35/50 (einfach/mittel/stark), `legacy_raise_price` 30 (II) / 60 (III). Alte Spielstände:
Gekauftes wandert einmal gratis ins Erbe, Kampfschulen verschwinden. Heilerstube braucht nur noch den Kräutergarten.

**Grundformen = Karten (20.12., Max):** Kein Angriff hat mehr eine eigene Reichweite; auch die Grundform trifft nur die
Waben ihrer Karte (Stufe aus der Kampfschule, Schadensfarben). Neue Grundkarten: Sense Sichel, Glut + Fessel Ferner Kreis,
Saat Streuregen, Läutern Stern, Schrei Fächer (Rest wie vorher). Linie jetzt 7/9/11 Waben, vorn lila, hinten gelb.
Long Cut/Far Shot/Maw = Karte eine Stufe größer (über III: +25 % Schaden); Lance a = Dawn Ray (Laternenlicht), Hook b =
Heavy Chain, Bind a = Searing Light. Eigenes Bild: Welle (Glocke/Läutern/Schrei), Strahl auf der Linie. Alte Reichweiten-
Werte (bell_radius, rift_length …), Glut-Geschoss und Grundform-Funktionen gestrichen.

**Kampfschule (20.12., Max):** Ausbau-Knopf direkt oben auf der Bildseite (`school_page.UP`, vorher nur hinter
„‹ Building“ zu finden). Form-Karten zeigen alle passenden Angriffe als Zeichen (bis 5 je Zeile, 2 Zeilen): eigene hell
und vorn, übrige grau (`FormCard.users/owned`, „+N“ gestrichen).

**Absturz-Fix (19.12.):** Kräutergarten setzen ließ die App abstürzen (Platzberechnung lud die fehlende Datei
`kraeutergarten_3` statt `obstgarten_3`). Jetzt `Building.look_file()`; neuer Bautest `tools/pruefen/bauen.tscn`.

**Verschlanken, Runde 2 (19.12.)** (Max' Wahl nach dem Whiteboard).
- **Gestrichen:** Combo-/Übergangs-Knopf (Nachsetzen, Ketten-Boni), Wachturm besteigen samt Wachtürmen/Außenposten,
  Fackelpfähle + Laternen-Ausbau + Feuerstellen draußen (Bewohner arbeiten nur noch im Hain und an Hütten; Torchbearer füllt
  jetzt die Laterne), Patrouillen + Wachstube (Begleitschutz weg; Heiler warten an der Heilerstube), Schmelze, Gerberei,
  Brauerei, Obstgarten als eigene Art, Ausrüstung Kopf/Handschuhe/Beine. Alte Spielstände: gestrichene Arten fallen weg,
  Obstgarten → Kräutergarten St. 2, Runenwörter wandern auf den neuen Platz.
- **Tor = ein Stufenweg:** Holz → Bohlen → beschlagen (Feuerpfeile, +6 Holzkohle) → Eisen → **Torhaus** (St. 5, braucht
  Werkstatt, 14 Bretter + 16 Stein + 6 Eisen, `gate_health_5` 1300): zweiter Steg oben mit 4 Plätzen (12 Schützen).
  Steinwerk-Technik weg. Der zweite Steg ist ein Platzhalter aus Kästen (`gate._upper_deck`) – Vorlage für Midjourney offen.
- **Ausbau statt eigener Gebäude:** Eisenmine St. 2 = Rennofen (mit Holzkohle direkt Eisen, Lager-Erz zuerst), Rinder-/
  Schweinestall St. 2 = Gerbgrube (Häute → Leder), Wirtshaus braut jeden 3. Gang 2 Bier, solange < `inn_beer_stock` 8,
  Kräutergarten St. 2 = jede 2. Ernte Obst (Bild `obstgarten_2/3`). Schmiede braucht Eisenmine St. 2.
- **Ausrüstung 3 Plätze:** Waffe, Rüstung (`gear_armor_hp` 70), Stiefel; Fassungen 4/4/3. **Talismane öfter:**
  Rottenführer 40 %, Bosse 75 %, davon 75 % Talisman; Verlorene 12 %.
- **Träger:** kommen sofort nach dem Tippen, warten bis die Trage voll ist, der Erste nimmt Holz/Essen/Stein komplett mit.
- **Bewohner-Menü** = reine Liste; Besetzen −/+ nur im Gebäude-Menü.
- **Token sparen:** Prüf-Werkzeuge im Repo (`tools/pruefen/`, siehe `docs/SYSTEME.md` „Prüfen“).
- **Paranoide Bitten** (Max' Idee): ab Wahnstufe 1 andere Gespräche je Stufe (`pleas.TALK`), unter jeder Bitte flüstert
  der Wahn (`VOICE`); ab Stufe 2 Verdächtigungen gegen andere Bewohner („Watch them“ = Verdächtigter −16 Stimmung/Treue,
  „You're imagining it“ = Treue +2). Kloster-Bilder `kirche*` gelöscht (Max).

**Verschlanken, Runde 1 (19.12.)** (Thread „Spiel analysieren und verschlanken“, Whiteboard
https://claude.ai/artifact/Nm3nSbxRPZadudqF9fwLAL; Max' Wahl). Systemkarte für neue Chats: `docs/SYSTEME.md`.
- **Fokus-Netz + Mindestvorrat gestrichen** (`ui/focus_matrix.gd` weg; Dorfrat und Pflichten übernehmen). Die
  Warnungs-Bitten „Wood first“/„Food first“ setzen jetzt `fortress.rush` bis zum nächsten Morgen (mehr Helfer holen das,
  Transport +2,5 Vorrang). Baustellen: nur freie Bewohner bauen (`Config.builders_per_site`).
- **Ereigniskarten gestrichen** (`ui/event_panel.gd` weg, samt Rationen kürzen und „Verwandte suchen“; `fortress.away`
  ist nur noch die Tiersuche). Wahn-Entscheidungen sollen in paranoide Bitten übergehen (Max' Idee, offen).
- **Altar und Kloster sind eins** (Art `church` gestrichen, alte Stände: Kloster → Altar). Altar St. 1: Held betet,
  Reliquien kommen hierher · ab St. 2: Stimmung +`church_mood` 8 für alle (+2 auf St. 3), Trauer doppelt so schnell,
  Bewohner beten dort · St. 3: kaltes Licht. Kloster-Bilder gelöscht.
- Runen und Runenwörter bleiben (Max will sie später schön machen).

**Feedback-Runde nach Build #494 (19.12.).**
- Schrift: `assets/ui/fonts/Symbole.ttf` (DejaVu-Teilmenge ✓ ✕ ✗ ● ○ ★ ▸ ▾) als 2. Ersatzschrift in `text.tres` – das ✓
  fehlte überall (Legacy, Priority, Night work …). Legacy: Freigeschaltetes „✓ … – unlocked“ leuchtet wie Gewähltes.
- Roter Kreis: `EnemyBase._interrupt()` (Verlorener/Boss überschreiben) bricht das Ausholen ab, sobald ein Gegner
  nicht mehr in `_think` ist (Angst, Bekehren, Bewohner jagen, Belagerung, Tag …).
- Reap/Nahkampf setzt nicht mehr von selbst nach (Combo-Knopf in Runde 2 ganz gestrichen).
- Lichtkuppel filigran: feines Wabennetz, schmaler Saum, aufsteigendes Lichtband, haarfeiner Bodenring.
- Ressourcenleiste: Waren-Symbole (`assets/ui/waren`, Bewohner = `mensch.svg` in Stimmungsfarbe, Nahrung = Brot),
  wird bei Platzmangel bis 70 % kleiner; Statuszeile kürzt „per day“ → „/day“ und verkleinert die Schrift bis 13.
- Sicht: Gegner bis `Config.sight_min_radius` 6 m immer sichtbar (auch ohne Laterne/Feuer), Augen bis `eyes_range` 9 m.
- Ahnenmaske: die gewählte (Standard: jüngste) Maske liegt draußen vor dem Tor (`Run.offered`, `Run.place_mask`,
  `LootDrop.place` Art "mask" mit Text darüber). Aufheben = tragen (`Run.wear`: Wirkung ab da, verlässt die Gruft),
  Banner „Brother X's Death Mask – Fury“. Liegenlassen = Lauf ohne Maske, sie bleibt in der Gruft.

**Denkende Bewohner, Schritt 3 + 4 – Dorfrat und Bitten an den Hüter (19.12.).**
- **Dorfrat** (`fortress/council.gd`, `fortress.council`): alle `Config.council_interval` 15 s Engpass-Kette aus dem
  Dorfgedächtnis: Essen negativ + Getreide da → Kochstelle; sonst Farm, sonst Sammler · Holz negativ und Vorrat < 2 Tage
  → Holzfäller · Getreide stapelt sich → Kochstelle · alle Betten belegt und Essen positiv → Wohnwabe.
  `_grow`: erst ausbauen, neu nur wenn alle besetzt und höchstens 1 + Bewohner/`council_per_kind` 12 je Art; fehlt
  Material → warten, fehlt Stein/Bretter und niemand stellt sie her → Steinbruch/Zimmerei. Bauplatz-Wertung `best_spot`
  (Viertel der Art, Nähe zu Hain/Feuer/Feldern, Straße). Vorsteher = klügster Erwachsener (seit 23.12. nur
  ab Klugheit `council_wits` 4); stirbt er, meldet das Spiel den Nachfolger.
  Schalter im Lager-Menü „Village council: Off / Suggestions / Acts alone“ (Standard Suggestions, Spielstand).
  Vorschläge: blasses Sechseck + „Council: Farm?“ am Bauplatz bzw. über dem Gebäude; vorgetragen vom Vorsteher.
- **Bitten** (`fortress/pleas.gd`, Karte `ui/request_card.gd`, hält das Spiel nicht an): Held tagsüber im Dorf, keine
  Belagerung, kein Gegner in 16 m → alle 120–180 s geht ein Bewohner (≤ 25 m) zu ihm, ruft „Keeper!“, die Karte zeigt
  2–3 Antworten. Arten: Vorschlag des Rats (Vorsteher, Ja = bauen), Warnung Feuer/Essen (Vorrang Holz/Nahrung bis zum
  nächsten Morgen), Trost (Trauer halb), Dach für ein Paar (Versprechen, 2 Tage), Botengang (Held bringt 8
  Stein/Holz/Nahrung ins Lager, 2 Tage), sonst ein paar Worte (Einfältige öfter). Keine Belohnung für den Held (Max):
  nur Stimmung und Treue (`resident.loyalty` 0–100, Spielstand; erfüllt +8/+8, abgelehnt −1, vergessen −2, gebrochen
  −4/−6). Treue: Fluchtchance × (1,5 − Treue/100), Kampf ±10 %, Ängstliche mit Treue ≥ 70 verweigern nicht.
  Versprechen sind nicht im Spielstand.
- Simulation „Dorf baut allein“ (SCEN=D, Rat auf „Acts alone“, Held vor der Mauer, niemand baut sonst): bis Tag 21
  baut der Rat Kochstellen, Holzfäller, Farmen, Sammler, Steinbruch und 5 Wohnwaben; 70 Bewohner, 155 Nahrung, Feuer
  stabil, keine Toten. Werkzeug: Projektordner werkzeuge/dorf_sim/ (SCEN=A|B|C|D).

**Denkende Bewohner, Schritt 2 – Nutzen-KI und Klugheit (19.12.).** Jeder Bewohner hat `wits` 1–5 (unsichtbar, Max;
im Spielstand, gewürfelt 10/20/40/20/10 %, Kinder erben den Schnitt der Eltern ±1). `resident._choose_act` ist jetzt eine
Nutzen-Rechnung: jede Tätigkeit bekommt Punkte (Hunger 0,95, Nacht-Schlaf 0,8, Pflicht 0,5 + 0,45 × Dringlichkeit …),
`_best` nimmt die höchste, plus Zufall `Config.wits_noise` 0,12 je Stufe unter 5. `fortress.duty_for` gibt
[Tätigkeit, Dringlichkeit, Gedanke]: Klugheit 1 merkt nichts, 2 erst wenn es brennt, 3 wenn es heute knapp wird, 4–5 schauen
½–1 Tag (Holz) bzw. 2–3 Tage (Essen, wenn die Bilanz negativ ist) voraus. Wer keine feste Arbeit hat, hilft auch
tagsüber (`_jobless`). Bewohner-Menü: aufgeklappt steht oben in Anführungszeichen, was er denkt (`thought_text`, z. B.
„The woodpile shrinks faster than it grows. Better now than in the dark.“). Simulation 30 Tage: A (nichts gebaut) lebt
bis Tag 30 mit 15 Bewohnern, niemand geht; B 22 Bewohner, 145 Nahrung; C 22 Bewohner, 350 Nahrung.

**Denkende Bewohner, Schritt 1 – Sofort-Paket (19.12.)** (Max: Bewohner sollen Feuer und Essen im Blick haben;
Entwurf „Denkende Bewohner“, 4 Schritte). Dorfgedächtnis `fortress/ledger.gd` (`fortress.ledger`): je Gut herein/hinaus
der letzten `Config.ledger_days` 2 Tage, alles Essbare zusätzlich als "food"; gezählt in `add_good`, Holz/Stein-Setter,
`_set_food`, Verderben. HUD-Statuszeile: „Fire 4:20 +12/-15 per day · Food 3 days +20/-23 per day“ (rot, wenn mehr
hinausgeht). Kinder brauchen jetzt einen freien Wohnplatz (auch Kinder zählen bei `places()`) und eine positive
Essens-Bilanz. Freizeit-Pflicht (`fortress.duty_for`, resident `duty_wood/duty_cook/duty_food`): brennt das Feuer nicht
bis zum Morgen + 60 s oder reicht das Essen < 2 Tage, holen Bewohner in der Freizeit Holz (nachts nur im Hain), kochen
Getreide zu Brei (Kochstelle, sonst Lagerfeuer) oder sammeln Pilze fürs Lager; höchstens 15 % je Pflicht, Fleißige eher,
Energie ≥ 35, kostet 1 Stimmung. Dorf-Simulation 30 Tage: A (nichts gebaut) Feuer brennt bis Tag 31 (vorher aus an Tag
13), Essen erst Tag 22 alle (kein Feld); B stabil bei 22 Bewohnern (vorher alle tot ab Tag 21); C 22 Bewohner, 390
Nahrung (vorher Boom auf 95 und leer). Staub-Fix: `ImpactFx._burst` startet mit `emitting = false`.

**Gegner im Laternenkreis immer sichtbar (19.12.)** (Max: „wie bei Diablo“). `Lights.in_hero_lantern` (Kreis ohne
Schatten) zählt in `hero_can_see`; `enemy_sight` prüft keine Sichtlinie mehr. Wer im Laternenkreis im Schatten
eines Baums/Felsens steht, wird über der Dunkelheit gezeichnet. Angriffe brauchen weiter freie Bahn (`has_line_of_sight`).
Kriecher lauern im Rücken jetzt 0,8 m innen am Laternenrand (vorher 1,2 m außerhalb, mind. 2 m).

**Boss-Auftritt, Heilen, Knöpfe saftig (18.12.)** (Max, drei Reels; düster, kein Einfrieren).
- Boss (`boss._intro`, `hud.boss_intro`): beim ersten Herankommen dunkler Rand, schwarzes Band mit Name + Rang
  (RANKS, z. B. „First Lord of Night“), Stampfen + Druckwelle + Brüllen, ~3,3 s. Lebensleisten (`hud._smooth_frac`):
  Boss füllt sich beim Auftritt, Schaden hinterlässt hellen Rest (0,35 s, dann 0,7/s).
- Heilen (`ImpactFx.heal_glow`, `hud._heal_step`): goldene Funken + schwacher Lichtschein ab 8 Heilung, „+N“ zählt
  links der Heldenleiste hoch, Leiste füllt weich.
- Knöpfe (`UiStyle._juice`): Hover 1,03, Drücken 0,95 + dunkler, Loslassen Glutblitz (additiv) + 16 Funken.

**Beute, Erscheinen, Abbauen saftig (18.12.)** (Max, drei Videos „Make … juicy“; düster, nicht comichaft).
- Beute (`loot_drop.gd`, `shaders/loot_beam.gdshader`): Boss-Fund fliegt im Bogen heraus, schwebt und dreht sich,
  Lichtsäule (Rune mittel silbern, selten blutrot, Talisman gold), Glutfunken; Held ≤ 2,6 m oder nach 20 s → fliegt zu
  ihm, `hud.found` zeigt Art + Namen in der Mitte. Erst dann gutgeschrieben (`rune_drops.gd`).
- Erscheinen (`spawn_rift.gd`, `shaders/rift.gdshader`): 1 s Glutrisse, Aschestrudel saugt Funken, Gegner steigen auf
  (`EnemyBase.rise`, RISE_UP 0,55 s, Augen/Glutrisse glühen auf, ~1 s still), Aschering + Kamerastoß ≤ 12 m. Für
  Spawner-Gruppen und Wiedergänger, nicht für Kriegszüge.
- Abbauen (`rock_node._hit`, instance uniforms crack/crack_glow/hit_flash in `look_prop.gdshader`): Wackeln + Aufhellen,
  Risse je Stein, letzter Stein glüht, `ImpactFx.chunks` (Brocken hüpfen 3×), `ImpactFx.splinters` zum Helden (≤ Reichweite+0,8 m).
- Alles aus mit Wucht 0. Bilder: Projektordner look/juicy/.

**Dash saftiger (18.12.)** (Max, Video „Make dashes juicy“, 5 Schritte). Nur der eigene Dash (`player.try_dash`),
nicht Nachsetzen/Ansturm. Ausholen: Figur kurz gestaucht (1,25/0,72), im Dash gestreckt (z 1,4), `player._dash_shape`.
Nachbilder: 3 Stück (`ImpactFx.ghost`, `bake_mesh_from_current_skeleton_pose`, `shaders/ghost.gdshader` dunkel mit
Glutrand, 0,35 s). Speedlines: 8 Aschestriche (`ImpactFx.streaks`). Kamera: `camera_rig.kick()` zoomt 5 % heraus
(statt FOV-Kick, Kamera orthografisch). Ende: Kamerastoß 0,3, Aschestaub (`ImpactFx.dust`), Ausrutschen
`Config.dash_skid` 0,12 s (Rest-Schwung 30 %, ~0,4 m weiter). Klang „swing“ höher. Kein Einfrieren (Max 17.12.).
Alles aus mit Wucht 0. Probebild: Projektordner look/dash/probe.jpg.

**Wirtschaft effektiver (18.12.)** (Max: „Bewohner, die nicht müde sind, auch nachts arbeiten lassen“ + „X freie
Bewohner folgen dem Helden und bringen die Rohstoffe ins Lager“ + eigene Vorschläge, „setz alles direkt um“).
- **Träger:** Knopf „Porters 0/3“ neben dem Sammel-Knopf (Taste G, `ui/gather_button.gd`), `fortress.porters_wanted`
  (Spielstand). Freie Bewohner (`fortress.transport._porter_step`, die dem Helden nächsten) folgen ihm (`State.FOLLOW`); hat er
  `Config.porter_take` 3 von einer Sorte und ist im Lager Platz, nimmt einer sie ab (`player.porter_load/hand_over`) und
  bringt sie zum Lagerplatz. Volle Trage stoppt das Sammeln nicht mehr, solange ein Träger kommt. Nur zur Arbeitszeit.
  Träger zählen nicht als frei (`is_free`), bekommen also keine Arbeit.
- **Nachtarbeit** je Gebäude (Gebäude-Menü, nicht draußen/Hütten): wer zum Feierabend ≥ `overtime_min_energy` 40
  Energie hat, arbeitet weiter (`resident._overtime`, `_ph()` bleibt "work", keine Pause), bis Energie < 18 → schlafen.
  Tempo × `overtime_speed` 0,75; `overwork` senkt die Stimmung (ganze Nacht −`overtime_mood` 12, Fleißige halb, Ängstliche
  doppelt, klingt je Tag um 6 ab). Getragen wird jetzt auch nachts (nur wer Arbeitszeit hat).
- **Vorrang** je Gebäude (Gebäude-Menü): Material-Aufträge dorthin +4, freie Arbeiter zuerst; fehlen welche, kommt einer
  aus einem Gebäude ohne Vorrang (`fortress._spare_worker`, Küche/Backhaus zuletzt, Wachstube nie).
- **Engpass-Symbol:** fehlt einer Werkstatt/Küche eine Zutat, steht ihr Waren-Symbol rot mit „!“ über dem Dach
  (`building.lacking`, `_show_lack`).
- **Ansporn:** Bewohner ≤ `hero_spur_range` 6 m vom Helden arbeiten +`hero_spur` 20 % (`resident.spurred`), kurz „+20 %“.
- Tragekörbe nicht gebaut: gibt es schon (Technik Schubkarre +50 %, Karren je Gebäude).
- Lücken: Träger nehmen nur Holz/Nahrung/Stein (keine Waren aus Gebäuden); niemand frei → Knopf zeigt „no free residents“.

**Lichtkuppel (18.12.)** (Max: „knallweiße, leuchtende Halbkugel um den Helden“, als eigener Skill). Neuer Segen
`dome` „Dome of Light“: `Config.dome_time` 6 s (+1 s/Stufe) Schild `dome_amount` 25 (+8/Stufe), Halbmesser
`dome_radius` 2 m (Max: mindestens so hoch wie der Held) + `dome_radius_per_level` 0,35 m (Stufe 5 = 3,4 m). Gegner laufen
hinein (19.12., Max: kein Wegstoßen mehr), nur Schleuder-Geschosse zerschellen am Rand. Abzweigungen:
Mirror Dome (Geschosse treffen den Werfer), Wide Dome (Radius +50 %, Schild −30 %). Bild: `shield_dome.gd` +
`shaders/shield_dome.gdshader` (additiv, Fresnel-Rand, Lichtschlieren, Bodensaum; Halbkugel-Deckel verworfen), blitzt
bei Treffern, blasser mit dem Schild-Rest, grell beim Brechen. Schutzwall bleibt ohne Kuppel (Max). Lücke: kein eigenes
Skill-Zeichen (Midjourney-Bild fehlt), Schleuderer zielen nie auf den Helden, nur auf Bewohner in der Kuppel.

**Holzaltar (18.12.)** (Max: „kleiner Holzaltar, bei dem man beten kann und so Wahn reduzieren“). Gebäude „Wooden Altar“
(`altar`, Baumenü „Basic Supply“, von Anfang an): 6 Holz, Ausbau + `Config.cost_altar_boards` Bretter (Stufe 3 wie immer
+ Stein). Im Gebäude-Menü „Pray“: der Held kniet `Config.pray_seconds` 3 s zum Altar gedreht, der Wahnsinn sinkt dabei gleichmäßig
um 25/35/50 je Stufe (Weglaufen bricht ab, Gesunkenes bleibt, Gebet verbraucht) (`Config.altar_madness`), **1 Gebet pro Tag auf jeder Stufe** (Max), `prayed_day` im Spielstand.
Ab Stufe 3 beten Bewohner dort wie im Kloster (Stimmung + Trauer, `fortress.altar_level`). Bild: Max' Midjourney-Blatt
(`docs/konzept/ki/3d/altar_stufen.png`, `freistellen.py altar_stufen=altar,altar_2,altar_3`), alle Stufen 5 m breit.
Neu in `modelle_3d.gd` (inzwischen gelöscht): `_canvas` = dünne Leinwand zur Kamera, zeigt nur Gemaltes (Laternen, Gebetsbänder).

**Bauen nur mit Material im Lager (18.12.)** (Max: Eisenmine ließ sich ohne Bretter anfangen). Neue Bausteine
`fortress.cost_missing` / `missing_text` (Holz: Feuerreserve bleibt; bei Baustellen zählt, was offene Baustellen noch
brauchen, schon als verplant). Gilt jetzt überall: Baumenü (fehlt etwas → grau „Missing: 4 Planks“, `place_blocker`),
Verbessern (auch Holz), Umbauen, Torverstärkung (prüfte vorher nur das Gebäude), Techniken (nahmen vorher auch die
Feuerreserve). „needs: Carpentry, Carpentry“ doppelt behoben. Lücke: Holz/Stein in der Trage des Helden zählt nicht.

**Wahnsinn ohne wandernde Kästen (18.12.)** (Max: Rechtecke wandern übers Bild). `miniature.gdshader`: `vnoise` ist
jetzt Gradienten-Rauschen (Wert-Rauschen zeigte sein Gitter als Kästen, die mit der Zeit trieben: Negativ-Rand,
Schlieren-Länge) und läuft seitengerecht (`da`, vorher hochkant gestreckt). Schlieren je Bildpunkt versetzt
(`jit`) statt 4 harter Kopien (Namensbalken wurden zu Kästen-Reihen).

**Neuer Held „Wächter“ mit Kampfstab (18.12.)** (Max: Figur aus dem Hauptmenü als Hauptfigur). Körper = Max' Bild-zu-3D-
Modell (weiß, 39k Dreiecke, `tools/figur/quelle/waechter_weiss.glb`), mit `tools/figur/waechter_bauen.gd` (headless) auf
1,83 m gebracht, Bodenplatte weg, an das Puppen-Skelett gebunden (Bindehaltung = Arme 65° gesenkt wie im Modell;
Kutte unter der Hüfte = Becken/Oberschenkel gemischt, Ärmel nur nah am Arm, Gewichte geglättet) und Max' Vorder-/
Rückansicht (`assets/look/figur/moench_*.jpg`) als UV/UV2 projiziert → `waechter.res` + `waechter_skin.res` (mit LODs).
`shaders/moench.gdshader`, keine Umrisslinie (Max). Waffe = Kampfstab (`_staff`, quer durch die rechte Faust),
linke Hand greift per eigener Zwei-Knochen-IK (`Figur.Grip`, aus beim Laufen; TwoBoneIK3D bewegte nichts).
**Kampfanimationen** (Max: meine Schlüsselposen gefielen nicht): Kevin Iglesias „Human Melee Animations FREE“
(Standard-Asset-Store-EULA: frei im Spiel, kein Weiterverkauf, keine Nennung nötig; Original-FBX NICHT im öffentlichen
Repo) mit `tools/figur/kampf_uebertragen.gd` auf das UAL-Skelett übertragen → `assets/look/figur/kampf.res`:
Polearm_Idle (Stehen), Polearm_Attack (Stoß, Treffer 0,40 s: sickle, rift), TwoHand_Attack (Hieb von oben, 0,57 s:
sickle2, bell, ashstorm); Rundschlag (scythe) = Stoß + eine Drehung (`STAFF_MOVES`). Lücke: Kutte verzieht sich bei
großen Bewegungen (Ärmel mit Rumpf verwachsen). Geprüft und verworfen: Sketchfab „Lowpoly Monk Costume“ (bunt, ohne
Kopf), „Shadow Monk Assassin“ (1,9 Mio. Dreiecke).


## Nächster Chat
Nächster Schritt: große Dateien aufteilen (fortress/resident/building je ~3000 Zeilen → Teilsysteme wie `council.gd`).
Offen vom Whiteboard: Startbildschirm, Abzweigungen, Einstieg schrittweise, Torhaus-Bild (Midjourney). Treue/Stimmung: Max noch unentschieden. Danach Balance-Durchlauf.
Testen: Werkzeuge in `tools/pruefen/` (siehe `docs/SYSTEME.md`). Ältere Hinweise:
- Testszenen (nicht im Git, bei Bedarf neu anlegen): `tests/t.tscn` (34. Chat, headless: alle Dorf-Waben mit Grund,
  Wohnwabe 1→5, Farm-Keile, Kanten-Wege, Wegsuche um Waben, Turm auf Ecke, Speichern/Laden, alter Stand → Neustart,
  2 Spieltage), `tests/s.tscn` (Bilder: Dorf von oben, Wohnwabe, Farm, Stall, Setzen im Baumenü).
  Bilder: `xvfb-run` + Lavapipe (`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`), für helle Bilder `Config.brightness = 0.9`.
  Wichtig in Testszenen: `process_mode = ALWAYS` und `get_tree().paused = false` (das Weiterspielen-Fenster pausiert),
  alten Spielstand vorher löschen. Ganze Spielszene mit Software-Grafik ~7 FPS – lange Läufe headless.
  Godot 4.7.2 muss im Container erst geladen werden (GitHub-Release); nach neuen `class_name`-Skripten erst `--import`.
  **Achtung:** fehlende `Config.xxx` meldet der Ladetest nicht – dafür kurz per Python alle `Config.xxx` gegen
  `config.gd` prüfen.


## Die Mauer (v0.7) – Entscheidungen und Etappenplan
Max' Whiteboard „Aufbausimulation – Ausbaureihenfolge“: https://claude.ai/artifact/Afr561m4CJMBpXi3Z1Wyv4

**Entschieden mit Max (Chat vom 29.11.):**
- **Aschen wird umgebaut** (kein zweiter Modus). Festung → Lager/Dorf am Fuß der Mauer, Hüter → **Held**.
  v0.6 bleibt unter `/v06/` unverändert.
- **Ziel: die Anstürme überleben.** Ein voll ausgebautes Dorf hilft dabei, ist aber nicht selbst das Ziel.
  Die Anstürme werden mit der Zeit stärker, am Ende kommt ein letzter großer Sturm.
- **Bleibt:** Held selbst steuern + Kampf (Skills, Level), Licht und Dunkelheit, Wahnsinn, Tag und Nacht.
- **Bauen:** Kern fest (Tor, Ruinen, Lagerplatz an der Mauer), alles andere (Häuser, Werkstätten, Ställe,
  Felder) frei auf einem Raster.
- **Waren: alles wird sichtbar getragen** (wie bei Siedler).
- **Einwohnerzahlen verkleinert**, dafür ist jeder sichtbar:
  Stufe 1: 5–10 · 2: 10–18 · 3: 15–25 · 4: 20–32 · 5: 28–40 · 6: 35–50 · 7: 45–62 · 8: 55–80.
- **Partie ca. 3–4 Stunden** (40–50 Tage à 5 min), Spielstand bleibt erhalten.
- **Lage:** Das Dorf liegt **hinter** der Mauer (Süden), Gegner kommen von draußen (Norden) durchs Tor.
  Holz, Erz, Felder usw. gibt es auch **vor** der Mauer im Dunkeln – nur mit Licht und Begleitschutz.
- **Wachen** aus den Reservewaffen (Speere, Bögen) ab Stufe 2, sobald der Hauptzug da ist.
- **Hund** warnt vor Angriffen (Vorwarnung kommt früher).
- **Wahnsinn** steigt weiter im Dunkeln draußen vor der Mauer, Licht hilft dagegen.
- Speicherstand bekommt einen eigenen Namen: `user://mauer_spielstand.json`.

**Etappenplan (10 Etappen):**

| # | Etappe | Aufwand | Status |
|---|---|---|---|
| 1 | Schauplatz Mauer: riesige Mauer mit großem Tor, Lager dahinter, Ruinen, Held statt Hüter, eigener Speicherstand, Leistungstest am Handy (80 Träger) | groß | fertig, am Handy getestet (120 Träger: Ø 67 FPS) |
| 2 | Warensystem: ca. 15 Güter, Lager/Lagerplatz, Werkzeug nutzt sich ab | mittel | fertig, von Max getestet |
| 3 | Träger: Transportaufträge „bring X von A nach B“, Wege, Vorrang | groß | fertig, von Max getestet |
| 4 | Bauen: Raster am Handy, Baustellen (Material wird hingetragen), Ruinen reparieren | groß | fertig, von Max getestet |
| 5 | Trupps + Stufe 1: 3 Trupps mit Startgütern, Schonfrist, Essen/Hunger, Ausbaustufen-Anzeige, Gebäude Stufe 1 | mittel | zum Testen (Build #80) |
| 6 | Stufe 2 Felder: Felder frei aufziehen, säen/ernten, Saatgut, Scheune, Kornspeicher, Brei, Hausgarten | groß | zum Testen (Build #84) |
| 7 | Stufe 3 Vieh: Heu, Ställe, Mist → Ertrag, Ochsen pflügen, Zucht, Tiere als Reserve | groß | zum Testen (Build #86) |
| 8 | Stufen 4–5: Brot, Bier, Zimmerei, Köhlerei, Mine, Rennofen, Schmiede, Fachwerkhaus | groß | zum Testen |
| 9 | Stufen 6–7: Schlachter, Räucherkammer, Salz, Textil, Leder, Steinbruch → Mühle, Kirche, Vielfalt-Bonus | groß | zum Testen |
| 10 | Stufe 8 + Endsturm: Anstürme an Stufen/Tage gekoppelt, Wachen, Balance im Werte-Menü | mittel | zum Testen: 50 Nächte, Nacht-Bosse, Avatar, Tor ausbauen, Wachen (#104), Stufe 8 Vollversorgt (#108) |

**Erster Meilenstein = Etappen 1–5:** Ankunft an der Mauer spielbar (3 Trupps, getragene Waren, Stufe 1).
Bis die neuen Systeme stehen, laufen die alten Festungs-Systeme (Holz/Nahrung/Stein, Gebäude, Zonen)
übergangsweise weiter, damit jeder Build spielbar bleibt.


## Für eine spätere Etappe gemerkt (Max)

- **Zehn Portale, Etappen 2 bis 4** (1.1.): vier mittlere (Garrison Below, Gallows Pit, The Unlit, Weeping Quarry), drei schwere (Red Vein, Ram Foundry, The Maw), elftes Portal unter dem Dorffeuer, wenn alle zehn zu sind.
- **Universität, Zeitalter, Wunder als Siegziel** (Claude-Vorschlag aus AoE2, 59. Chat; Max hat noch nicht entschieden).
  Turm-Techniken für den kleinen Wachturm wollte Max nicht.
*Aufgeräumt im 25. Chat (6.12.): oben was noch offen ist, unten kurz was erledigt ist.*

**Noch offen:**
- **Leuchtpfeile vom Tor** (Max, 39. Chat): die Bogenschützen am Tor schießen ab und zu Leuchtpfeile, damit man die
  Gegner besser sieht.
- **Skill-Kombos** (Max, 39. Chat): Kette + Übergänge sind da (42. Chat); offen: Übergänge im Leisten-Menü zeigen.
- **Ressourcen-Vorrat** (Max, 9.12.): `docs/RESSOURCEN.md` – kostenlose Repos, Skills, Klänge, Assets (MIT/CC0) und
  Steam-Hinweise. Nur Vorrat, nichts eingebaut. Claudes Bewertung steht oben in der Datei (was zu welcher Etappe passt).
- **Beakman-Methode als Skill** (Max, 9.12.): `.claude/skills/iso-2d-in-3d-game-pipeline/SKILL.md` (gemalte Assets auf
  Proxy-Meshes, Outline, Dissolve-Tod, Input Queue, modulare Abilities, Ground-Effekte). Noch nicht umgesetzt – bei Bedarf
  als eigene Etappe mit Look-Prototyp zuerst.
- **Kartendesign für Skills und Dorf-Ereignisse** (Max, 16.12.): Skills selbst als Karten wie die Formen; zufällige
  Dorf-Ereignisse jeden (oder jeden 2.) Morgen als Karte. Max hat noch eine Idee zur Übersicht – erst abwarten.
- **Jede Partie anders** (Max): zufällige Karte, klares Ziel, Fortschritt zwischen Partien (Herkünfte, „Asche“ zum
  Freischalten). Groß – zuerst Entwurf, eigener Chat. (Karte größer ist erledigt, zufällig noch nicht.)
- **Mehr Skills** (Max, 13. Chat: „sind eigentlich immer gut“). 11 neue + Ultimate kamen im 20. Chat – weitere nach Entwurf.
- **Feinschliff der Gegner mit Zahlen**: Schleuderer, Brecher, Krähen, Trupps – erst nach Max' Test.
- **Midjourney → 3D** (Max' Frage, 27. Chat): per Code nur mit Bild-zu-3D (TripoSR/TRELLIS/Hunyuan3D, braucht
  `huggingface.co` im Container-Netz, langsam ohne Grafikkarte) – oder Max erzeugt das Modell auf Tripo/Meshy und schickt die glb.
- **Ersatz für die Talente** (Max, 28. Chat: „dafür überlege ich mir etwas anderes“).
- **Runen und Talismane neu gestalten** (Max, 28. Chat; beim Ausmisten 15.12. bewusst behalten, später verbessern).
- **Balance-Durchlauf über 50 Nächte** (Claude-Vorschlag): passen Essen, Holz, Belagerungen und Bosse über die ganze Partie?
- **Weitere Klänge (Splice)**: Max (25. Chat) – ja, Max gibt eine Gesamtzahl an Credits frei, nicht jeden Klang einzeln.
  Lizenz: Max hat entschieden, die Dateien trotz öffentlichem Repo in `sounds/` abzulegen (kleines Restrisiko).
- **Echte Grafik** – 26. Chat: KayKit ausprobiert und verworfen; weiter mit **eigenen, extrem düsteren Modellen per
  Blender** (siehe „Nächster Chat“).

**Erledigt:**
- ~~Bewohner mit eigenständigem Leben~~ (v0.4) · ~~Alchemist/Tränke~~ (8. Chat) · ~~Runen und Runenwörter~~ (10. Chat)
  · ~~Patrouillen~~ (11. Chat) · ~~Aura „Bekehren“ + Unterstützungs-Skills~~ (12. Chat) · ~~Klänge von Splice +
  Klang-Menü~~ (14. Chat; Claude lädt selbst über den Splice-Connector) · ~~Gebäudestufen abschaffen~~ (15. Chat,
  Freischalten nach Gebäuden) · ~~Patrouillen-Ausrüstung~~ (15. Chat) · ~~Mehr Gegner, abwechslungsreichere
  Belagerungen~~ (18. Chat, ohne Untergraben) · ~~Dunkelheits-Look~~ (19./20. Chat, inkl. kaltes Licht + Funken)
  · ~~Mehr Skills, Teil 1~~ (20. Chat) · ~~Karte größer, Totengräber, kleine Wachtürme besteigen~~ (21. Chat) · ~~Arbeit
  vor der Mauer, Wehrgang, Trank-Sorten, weitere Klänge~~ (22. Chat) · ~~Erz, Kies/Pflaster, Knopf „Angriff“, Sammeln
  per Knopf~~ (17./23. Chat) · ~~Belagerung als Trupp aus dem Dunkeln~~ (24. Chat) · ~~Holz pro Baum~~ (gestrichen, 23. Chat)
  · ~~Schutzwall-Schild weiß auf der Lebensleiste~~ (25. Chat)
