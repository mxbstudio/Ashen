# Aschen – Systemkarte (für neue Chats: erst das hier lesen, dann gezielt die Dateien)

Stand 19.12. (Build nach #496). Ein Lauf = `Config.nights_to_win` 20 Nächte × `day_length` 300 s ≈ 100 min.
Whiteboard mit Bewertung: https://claude.ai/artifact/Nm3nSbxRPZadudqF9fwLAL

## Die vier Bereiche und wie sie zusammenhängen
- **Held ⇄ Dorf:** Held sammelt (Trage, `player`), Träger folgen ihm (`fortress._porter_step`), spornt Arbeiter an,
  erfüllt Bitten (`fortress/pleas.gd`). Dorf liefert Ausrüstung (Schmiede, `gear_data.gd`), Formen (Kampfschule,
  `ui/school_page.gd`), Wachen/Bögen.
- **Held ⇄ Licht/Wahn:** Laterne (`lantern.gd`), Wahnsinn (`madness.gd`), Beten am Altar (`player.pray`).
- **Dorf → Licht:** Holz hält das Lagerfeuer (`fire.gd`, `fortress.wood_seconds_left`), Altar + Reliquien (`relics.gd`).
- **Licht → Nacht:** Kriecher meiden feste Lichter (`light_system.gd` = `Lights`), Lichtfresser saugen Fackeln leer.
- **Nacht ⇄ Dorf:** Belagerung aufs Tor (`siege.gd`, `fortress/gate.gd`), Wachen/Steg (`gate_nest.gd`), Einbruch
  plündert, Tote → Trauer → Wiedergänger (`enemies/wiedergaenger.gd`, Friedhof verhindert es).
- **Lauf-Rahmen:** `run.gd` (Herkunft, Lage, Glut-Grad/Flüche, Asche-Erbe, Ahnenmaske, Erzfeind) ändert Config-Werte
  aller Bereiche; Startfenster `ui/main_menu.gd`.

## Dateien je System
| System | Dateien |
|---|---|
| Held, Steuerung, Dash | `player.gd`, `touch_controls.gd`, `camera_rig.gd`, Figur `look/figur.gd` |
| Skills, Leiste, Combos | `skill_data.gd` (DEFS, BRANCHES, TRANSITIONS, FORMS), `skill_bar.gd`, `combat.gd`, `skills/*`, `ui/levelup_panel.gd`, `ui/bar_editor.gd` |
| Ausrüstung, Runen, Talismane | `gear_data.gd`, `rune_data.gd`, `rune_drops.gd`, `talisman_data.gd`, `ui/talent_panel.gd` (= Ausrüstungs-Menü) |
| Gegner, Sicht | `enemies/*` (`enemy_base.gd` Grundlage), `enemy_spawner.gd`, `spawn_rift.gd`, `enemies/enemy_sight.gd` |
| Belagerung, Tor | `siege.gd`, `enemies/squad.gd`, `fortress/gate*.gd` |
| Dorf-Kern | `fortress/fortress.gd` (Waren, Transport, Arbeit, Bauen, Stimmung, Tag/Nacht-Phasen, Ställe …) |
| Gebäude | `fortress/building.gd` (NAMES, recipe, Kosten, Stufen, Gebäude-Bild), `ui/build_panel.gd`, `ui/building_panel.gd` |
| Bewohner | `fortress/resident.gd` (Nutzen-KI `_choose_act`, Pflichten, Bedürfnisse), `resident_data.gd`, `hut.gd` |
| Denken im Dorf | `fortress/ledger.gd` (Bilanz), `council.gd` (Dorfrat), `pleas.gd` + `ui/request_card.gd` (Bitten) |
| Waren | `goods.gd`; Händler `fortress/trader.gd`; Lager-Menü `ui/stock_panel.gd` |
| Licht, Dunkelheit, Look | `light_system.gd`, `darkness.gd`, `day_night.gd`, `miniature.gd`, `ash_fall.gd`, `look/*`, `shaders/*` |
| Zonen draußen | `zones/*` (Fackelpfähle, Feuerstellen), `forest.gd`, `rock_node.gd`, `resource_node.gd` |
| Wucht/Effekte | `impact_fx.gd`, `damage_number.gd`, `loot_drop.gd`, `shield_dome.gd` |
| UI allgemein | `hud.gd`, `ui/ui_style.gd`, `ui/worker_panel.gd`, `ui/tuning_panel.gd` (Werte-Menü), `ui/sound_panel.gd`, `sfx.gd` |
| Speichern | `save_game.gd` (Spielstand), `run.gd` (Erbe `user://aschen_erbe.json`) |
| Zahlen | `config.gd` (alle Werte, im Werte-Menü einstellbar) |

## Faustregeln
- Neue Spieltexte englisch, Antworten an Max deutsch. Gestrichenes ganz entfernen (auch Config-Werte, Spielstand-Felder
  mit Übergang für alte Stände in `save_game.gd`).
- Gebäude-Sonderfunktion per Stufe statt neuer Art (Muster: Werkstatt St. 2 = Schmiede, Kochstelle St. 2 = Wirtshaus).
- Diese Datei aktuell halten, wenn ein System dazukommt oder wegfällt.
