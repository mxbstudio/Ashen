---
name: iso-2d-in-3d-game-pipeline
description: Gemalter 2D-Look in echter 3D-Welt für Aschen (Methode von Beakman Studios), umgesetzt in Godot: Illustrationen auf Proxy-Meshes, Charakter-Outline, Kampf-Feel, Todes-Dissolve, modulare Abilities, Ground-Effekte. Nutzen bei Assets, Look, Kampf- und Effekt-Systemen.
---

# Aschen: 2D-Look in 3D-Welt (Godot)

Quelle: ausgewertete Reels von @beakman.studios (Untertitel und Bild, kein Ton). Beakman nutzt Unreal; hier ist alles auf **Godot 4.7, GL-Compatibility-Renderer, Web-Export** übertragen. Stellen mit (?) sind aus Fragmenten interpretiert oder in Godot ungeprüft.

Idee: Es sieht gezeichnet aus, ist aber echte 3D-Geometrie. Dadurch gehen Kollision, Licht, Schatten und Kamerawinkel von allein.

## Vor dem Bauen
- Zuerst vorhandene Bausteine ansehen und erweitern statt daneben neu zu bauen (CLAUDE.md: Code schlank): `scripts/blender_model.gd`, `scripts/mesh_merge.gd`, `scripts/darkness.gd`, `scripts/combat.gd`, `scripts/camera_rig.gd`, `shaders/`.
- Aufwand und Grenzen nennen: Blender-Grundkenntnisse nötig; Kamerawinkel muss vor den Assets feststehen; Kampf-, Tod- und Ground-Effekte sind je eine eigene Etappe.
- Compatibility-Renderer kann weniger als Forward+ (u. a. bei Post-Processing und Decals) (?). Jeden Effekt im Web-Export prüfen, nicht nur im Editor.
- Warum die Methode existiert: Reine flache 2D-Sprites "fallen auseinander" (Beispiel: Statue mit Sockel neben der Spielfigur wirkt flach und passt nicht zur Perspektive). Keine Umgebung aus losen Sprites bauen.
- Stilvorbild im Reel ist Mignolas Hellboy (hart, kontrastreich, comichaft). Aschen soll ernst und düster sein, kein Comic: Technik übernehmen, Look entsättigt und weicher halten. Vorbilder nur als Referenz, keine Motive kopieren.

## 1. Umgebung: Illustration auf Proxy-Meshes
1. Kamera festlegen (Winkel, FOV, orthogonal oder Perspektive) und erst danach Assets machen. Spätere Änderung entwertet alle Illustrationen.
2. Asset-Sheets auf Isometrie-Raster im passenden Winkel zeichnen oder per Midjourney erzeugen (weißer Hintergrund, ein Objekt pro Zelle, feste Stil-Referenz `--sref`), dann freistellen.
3. Pro Asset in Blender ein Proxy bauen (Box, Zylinder, grobes Low-Poly).
4. Illustration per "Project from View" als Textur auf den Proxy legen; als `.glb` exportieren (bestehender Weg über `blender_model.gd`).
5. In Godot: `MeshInstance3D` mit `StandardMaterial3D` (Alpha-Scissor, damit die Silhouette scharf bleibt) oder eigenem Shader. Kollision aus dem Proxy (`CollisionShape3D`).
6. Level aus Boden-, Wand- und Prop-Schichten bauen; viele gleiche Teile mit `mesh_merge.gd` bündeln (Web-Leistung).
7. Look vereinheitlichen: `WorldEnvironment` (Farbkorrektur, Nebel, ggf. Glow) und `DirectionalLight3D`/`OmniLight3D` mit Schatten. Fackeln und Glut als farbige Lichter.

## 2. Charaktere: echtes 3D, gemalte Kante
- Echte 3D-Modelle mit Skelett-Animationen (`AnimationPlayer`/`AnimationTree`).
- Outline per Inverted Hull: Zweites Material als `next_pass` mit schwarzer Farbe, `cull_mode = front` und Vertices entlang der Normalen leicht nach außen (im Shader). Das Reel zeigt ein schwarzes Material mit versetzten Vertices (?).
- Schatten über die Engine-Schatten; Proxys und Charaktere werfen echte Schatten. Sichtkegel und Verdeckung passen zur geplanten Sichtfeldeinschränkung.

## 3. Kampf-Feel
1. Angriffsanimationen straffen: Anticipation kürzen, Impact-Frame früh, Recovery kürzen. Treffer-VFX und Schadenszahlen (`damage_number.gd`) exakt auf den Impact-Frame.
2. Input Queue: Wird während eines Angriffs erneut Angriff gedrückt, ein Input speichern (ein Slot, nicht verwerfen). Endet der laufende Angriff, startet der gespeicherte sofort. Weitere Eingaben bei vollem Slot verwerfen (?).
3. Bewegung und Angriff abstimmen, damit bewusstes Abbrechen möglich bleibt (?).
4. Aschen hat langsamere Kämpfe mit Gewicht: Queue-Fenster enger als bei Beakman, Werte ins Werte-Menü (`config.gd`).

## 4. Gegner-Tod: Keyframe plus Dissolve statt Ragdoll
- Ragdoll sah im Reel schlecht aus und wurde verworfen.
- Death-Animation per Keyframes, danach Dissolve per `ShaderMaterial`: Uniform `death_progress` (0 bis 1, per Tween oder AnimationPlayer), Noise-Textur gegen den Wert vergleichen, bei Unterschreiten `discard`/Alpha 0; optional leuchtender Rand knapp vor der Kante.
- Dazu Partikel (`GPUParticles3D`/`CPUParticles3D`), für Aschen als Asche- oder Glutflocken passend zum Namen. Im Web-Export `CPUParticles3D` bevorzugen, wenn GPU-Partikel Probleme machen (?).

## 5. Abilities modular
- Eine Ausführungslogik, viele Datensätze: `Resource`-Klasse (z. B. `AbilityData`) mit Animation, Projektil-Szene, Abschuss-Socket, Ziel-Art (Position/Homing), Schaden, Effekt.
- Ablauf: Animation starten, auf Animations-Event (Call-Method-Track) warten, Projektil spawnen, beenden. Ein wiederverwendbarer Spawn-Aufruf (Ziel-Position, Socket, Homing-Ziel).
- Neue Zauber entstehen nur durch neue Datensätze, nicht durch neuen Code. Vorhandene Skills (`arrow.gd`, `skills/ash_fx.gd`, `combat.gd`) prüfen und darauf aufbauen.

## 6. Ground-Effekte performant
- Nicht pro Spur-Stück eine Node spawnen.
- Stattdessen Position und Startzeit der Punkte speichern (Array) und an einen Boden-Shader übergeben (Uniform-Array oder kleine Textur); der Shader malt die Spur und lässt sie nach Zeitkurve ausblenden.
- Pro Bodenbereich ein eigener Effekt, damit mehrere unabhängig laufen. Decals nur nutzen, wenn der Compatibility-Renderer sie im Web-Export unterstützt (?).

## Reihenfolge (jeweils eigene Etappe, vorher Entwurf)
1. Look-Prototyp: ein Raum, 5 Assets, Charakter mit Outline, Schatten, Umgebung. Erst weiter, wenn der Look im Web-Export steht.
2. Asset-Pipeline festlegen (Raster-Vorlage, Blender-Template für Proxys).
3. Kampf: Angriff, Input Queue, Treffer-VFX.
4. Gegner-Tod (Dissolve).
5. Ability-Daten.
6. Ground-Effekte, Optimierung.

## Fallstricke
- Kamerawinkel nachträglich ändern.
- Zu detaillierte Proxys: der Zeitvorteil geht verloren.
- Dissolve nicht mit der Death-Animation synchronisieren.
- Nur im Editor testen: Compatibility und Web verhalten sich anders.
