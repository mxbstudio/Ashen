# Aschen – Ressourcen (Repos, Skills, Assets)

> Sammlung vom 9.12.2026 (Max' Wunsch). **Nur ein Vorrat** – nichts davon ist eingebaut,
> nicht alles muss übernommen werden. Filter: kostenlos, Lizenz für einen Steam-Verkauf sicher (MIT, CC0,
> Unlicense), düster, Diablo-artig. Alle Lizenzen am 9.12. geprüft; Einträge mit unklarer Lizenz sind entfernt. Vor dem Einbau
> Lizenz nochmal ansehen; fremde Skills (`SKILL.md`) vor dem Installieren lesen.
> Grundsatz aus `CLAUDE.md`: Code schlank halten – lieber Ideen übernehmen als ganze Systeme danebenbauen.

## Passt jetzt (offene Etappen)

| Was | Lizenz | Wofür in Aschen |
|---|---|---|
| [Hex Strategy Map Free](https://store.godotengine.org/asset/javier-islas/hex-strategy-map/) | MIT | **Waben im Dorf** (34. Chat): Hex-Koordinaten, Wegsuche, Flow Fields (viele Bewohner/Gegner), Speichern; später „Jede Partie anders“ (prozedurale Karte). Nur die Logik nehmen – die Darstellung ist 2D und davon getrennt. |
| [HexGrid (David-Bambi)](https://godotengine.org/asset-library/asset/5586) | MIT | Schlanke Alternative: axiale/Würfel-Koordinaten, Nachbarn, Ringe, Linien. Passt zu „Code schlank“. |
| [Universal Inventory System](https://store.godotengine.org/asset/includespark/universal-inventory-system/) | MIT | Vorlage für **„Runen neu gestalten“**: Affix-Pool, Item-Tooltips, Itemisierung (Diablo-Beute). |
| [Inventory Forge](https://github.com/Menkos/inventory-forge) | MIT | Loot-Tables mit Gewichtung, Seltenheitsstufen, Untertabellen (Boss-Beute, Drops). |
| [Lootie](https://github.com/ninetailsrabbit/Lootie) | MIT | Nur Loot-Table-Logik – falls die beiden oben zu viel sind. |
| art-bible-Skill ([Claude-Code-Game-Studios](https://github.com/Donchitos/Claude-Code-Game-Studios)) | MIT | Legt Palette, Licht & Atmosphäre, Charakter-/Umgebungs-/UI-Stil fest – vor den **Blender-Modellen** und zusammen mit `iso-2d-in-3d-game-pipeline`. Nur diesen Skill, nicht das ganze Framework (kollidiert mit dem Ablauf in `CLAUDE.md`). |

## Klänge

| Was | Lizenz | Notiz |
|---|---|---|
| [Fantasy Ambient SFX Pack](https://kmontesdev.itch.io/fantasy-ambient-sound-effects-pack-cc0) | CC0 | 2 GB: Hits, Ambience, Foley, Monster, Waffen, Zauber. Ohne Lizenzrisiko, auch im öffentlichen Repo. |
| [OpenGameArt CC0-Bewegung](https://opengameart.org/content/railgun-cc0-sfx-movement) | CC0 | Schritte auf Holz/Stein/Laub/Kies/Schlamm, Leder/Stoff/Rüstung – für „Metall ist lauter“. |
| Splice (schon im Spiel) | Splice-Bedingungen | Im Spiel erlaubt (Splice nennt Videospiele ausdrücklich). **Vor Steam:** Samples dürfen nicht einzeln weitergegeben werden – Repo privat stellen oder `sounds/` herausnehmen. |

## Grafik / Assets (nur Platzhalter oder Texturen – der Look kommt aus Midjourney/Blender)

| Was | Lizenz |
|---|---|
| [Dark Ruins Tilesets (Cethiel)](https://opengameart.org/content/dark-ruins-tilesets-isometric) | CC0 |
| Kenney Isometric Dungeon Tiles | CC0 |
| [50+ Hand Drawn Isometric Dungeon Assets](https://itch.io/games-like/1983219/isometricdarksouls-monogon) | CC0 (graustufig) |

## Skills (Claude Code) – optional

| Skill | Notiz |
|---|---|
| `iso-2d-in-3d-game-pipeline` | **Schon im Repo** – Fundament für den Look. |
| art-bible | siehe oben. |

## Passt gerade nicht – im Hinterkopf behalten

Aussortiert für den **jetzigen** Stand von Aschen. Falls sich Richtung, Technik oder Ziel ändert, wieder ansehen.

| Was | Lizenz | Warum gerade nicht | Wieder interessant, wenn … |
|---|---|---|---|
| [Lit – 2D Lighting](https://store.godotengine.org/asset/fading-lantern-games/lit-2d-lighting-engine/) | MIT | Nur 2D; Aschen hat eine eigene 3D-Dunkelheits-Maske. | … Aschen auf reines 2D umsteigt oder die Maske an Grenzen stößt (Lichtzahl, weiche Schatten). |
| [Cat's Souls-like Template](https://github.com/fruitiestpunch/cats-godot4-modular-souls-like-template) | Unlicense / CC0 | Aschen hat eine automatische Skill-Leiste, keinen direkten Souls-Kampf. | … der Kampf direkter/langsamer werden soll (Ausweichen, Block, Ausdauer). |
| 2D-Isometrie-Tilesets (Dark Ruins, Kenney, monogon) | CC0 | Aschen ist 3D mit eigenen Blender-Modellen. | … Platzhalter, Texturen für Proxy-Meshes oder Karten-Bildschirme gebraucht werden. |
| [Fantasy Design System](https://github.com/bergside/awesome-design-skills) (Skill) | MIT | Bunt, „premium“ – Gegenteil von Aschen. | … nur die Struktur (UI-Tokens, Zustände) übernommen wird, mit eigener düsterer Palette. |
| [Godogen](https://github.com/htdt/godogen) (Skill) | MIT | Baut Projekte von null; Aschen gibt es schon. | … ein kleiner Prototyp nebenher (z. B. Look-Test, Spielidee) schnell entstehen soll. |
| [Claude-Code-Game-Studios](https://github.com/Donchitos/Claude-Code-Game-Studios) (ganzes Framework) | MIT | Kollidiert mit dem Ablauf in `CLAUDE.md`. | … mehr Struktur gebraucht wird – einzelne Skills: `adopt` (Bestandsaufnahme), `create-architecture`, `estimate`. |
| [Top-down Action RPG Template](https://github.com/noidexe/top-down-action-rpg-template) | MIT | Zu einfach. | … ein Quest-System kommt (nur zum Nachschauen). |
| [Hexagon TileMapLayer](https://github.com/Zehir/godot-hexagon-tile-map-layer) | MIT | Für 2D-TileMaps. | … eine 2D-Übersichtskarte aus Waben entsteht. |
| ItemVault (Patreon) | kommerziell, kostenpflichtig | Nicht kostenlos. | … Budget da ist und Inventar/Speichern viel Arbeit macht. |

## Für Steam (später)

- **[GodotSteam](https://github.com/GodotSteam/GodotSteam)** (MIT): Achievements, Cloud-Saves – kurz vor dem Release.
- **Hochformat → Querformat:** Projekt ist 720×1280 mit Touch. Steam am PC = Querformat, Maus/Tastatur. Eigene Etappe, früh einplanen.
- **KI-Inhalte:** Steam verlangt bei der Einreichung Angaben zu KI-generierten Inhalten (Midjourney).
- **Lizenzen:** Nur MIT/CC0/Unlicense einbauen. GPL, CC-BY-SA und alles mit unklarer Lizenz meiden (bewusst aus dieser Liste entfernt).
- **Leistung:** 15,9 ms Skript-Zeit bei 73 Bewohnern – dafür gibt es kein fertiges Repo (MultiMesh, Flow Fields, eigene Arbeit).
