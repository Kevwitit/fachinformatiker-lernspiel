# Fachinformatiker Prüfungs-Runner (AP1 / AP2)

[![Build](https://github.com/karoll187871-crypto/fachinformatiker-lernspiel/actions/workflows/build.yml/badge.svg)](https://github.com/karoll187871-crypto/fachinformatiker-lernspiel/actions/workflows/build.yml)
[![Release](https://img.shields.io/github/v/release/karoll187871-crypto/fachinformatiker-lernspiel)](https://github.com/karoll187871-crypto/fachinformatiker-lernspiel/releases/latest)
[![License: AGPL-3.0](https://img.shields.io/badge/license-AGPL--3.0-blue)](LICENSE)
![Flutter](https://img.shields.io/badge/Flutter-Dart-02569B?logo=flutter)
![Platforms](https://img.shields.io/badge/platforms-Web%20%7C%20Windows%20%7C%20macOS%20%7C%20Linux%20%7C%20Android-informational)

Ein Endless-Runner in 3D-Optik, in dem du für die Abschlussprüfung (AP1 und AP2) der Fachinformatiker lernst: Du läufst durch die richtige Antwort, statt sie anzuklicken.

> **English:** A cross-platform endless runner (Flutter) for German IT apprentices preparing for their AP1/AP2 exams. 433 built-in questions, generated calculation tasks, a live leaderboard, 2,965 flashcards, spaced repetition for wrong answers, cloud save via Netlify Functions, and CI builds for Web, Windows, macOS, Linux and Android.

**Technik:** Flutter/Dart (ca. 8.500 Zeilen), eigene 3D-Projektion auf Canvas ohne Game-Engine, synthetisch erzeugter Sound, Netlify Identity + Blobs für den Spielstand, GitHub Actions für Tests und Release-Builds.

Lizenz: AGPL-3.0 (siehe `LICENSE` und `NOTICE.md`).

**Spielen:**
- **Browser (PC und Handy):** https://fachinformatiker-lernspiel.netlify.app (auf dem Handy: „Zum Startbildschirm hinzufügen“)
- **Downloads** für Windows, Mac, Linux und Android: https://github.com/karoll187871-crypto/fachinformatiker-lernspiel/releases/latest

Ein **Konto** (im Spiel oben rechts) speichert deinen Spielstand online. Mit derselben E-Mail spielst du auf jedem Gerät weiter.

## Neu in Version 2.4

- **Rangliste (live):** Beim ersten Start fragt das Spiel nach einem Spitznamen. Nach jedem Lauf in AP1, AP2, Gemischt oder Rechnen wird der beste Punktestand eingetragen, egal ob im Browser, unter Windows, Mac, Linux oder Android. Die Rangliste aktualisiert sich alle 10 Sekunden. Gegen gefälschte Punkte sichern Einmal-Tickets, Plausibilitätsprüfung und Rate-Limits ab, siehe [SECURITY.md](SECURITY.md). Gespeichert werden nur Spitzname, Punkte und eine zufällige Spieler-ID, keine E-Mail und kein echter Name.
- **Rechentraining:** Unendlich viele Rechenaufgaben wie in der AP1 (Subnetting, Netz- und Broadcastadresse, Binär/Hex, Übertragungszeit, Speicherbedarf, KiB/MiB, RAID, Netto/Brutto). Die Falschantworten sind typische Rechenfehler (`lib/data/calc_questions.dart`).
- **Prüfungsreife:** Zeigt pro Thema, wie viel du schon gemeistert hast, und startet auf Knopfdruck einen Lauf mit deinen drei schwächsten Themen.
- **Fairere Fragen:** Bei vielen Fragen war die richtige Antwort deutlich länger als die falschen und damit leicht zu erraten. 150 Fragen haben neue, gleich lange Falschantworten bekommen, ein Test prüft das jetzt automatisch.
- **Lernkarten nicht mehr im Lauf:** Die Lernkarten hatten als Falschantworten zufällige Antworten anderer Karten (z. B. „::1“ als Antwort auf eine Subnetzmaske). Sie bleiben im Lernkarten-Modus, im Rennen laufen nur noch die geprüften Fragen.
- **32 neue Fragen** für Modellierung, KI & Trends, Programmierung und Datenbanken.

## Neu in Version 2.2

- Web-Version und Hochkant-Layout fürs Handy (Wischen und Tippen)
- Konto-System mit Cloud-Spielstand (Netlify Identity + Netlify Blobs, Funktion `netlify/functions/save.mts`)
- Builds für Linux (AppImage), macOS, Android (APK) und Windows über GitHub Actions (`.github/workflows/build.yml`). Ein Tag `v*` erzeugt ein Release.
- Zeitlupe bei Fragen, Abschlusstest, Himmel-Shop, YouTube in „Meine Musik“ (nur Windows)

## Neu in Version 2.1

- **Performance:** Die ganze 3D-Welt wird mit einem einzigen GPU-Aufruf pro Bild gezeichnet (`drawVertices`). Das HUD wird gedrosselt neu aufgebaut. Grafik „Auto“ misst die Bildrate und senkt bei Ruckeln die Qualität (Einstellungen → Grafik).
- **Rollen:** Die Figur rollt sich jetzt als Kugel zusammen und überschlägt sich, mit Staubwolke.
- **Musik & Sound:** Spielmusik und Effekte werden beim Start synthetisch erzeugt, daher gibt es keine großen Audiodateien. Musik lässt sich stummschalten (Noten-Knopf), eigene Musikdateien sind möglich, YouTube-Links öffnen sich im Browser.
- **Power-ups:** Münzmagnet, Schutzschild, 2× Punkte, Super-Sprung (über Züge).
- **XP, Level & Kapitel:** XP für richtige Antworten; eine kleine Story mit 8 Kapiteln.
- **Tagesquests** mit Prüfungsbezug (z. B. „3× richtig im Thema Netzwerk“).
- **Shop:** Skins (u. a. Tarnmuster), Laufspuren und Wissens-Kisten mit seltenen Belohnungen.
- **Lernkarten (cwillam, AGPL-3.0):** 2.965 Karten aus AP1, AP2 FIAE und AP2 FISI. 2.694 davon laufen als 3-Antworten-Fragen im Lauf mit (im Menü abschaltbar, AP2-Fachrichtung wählbar). Alle Karten gibt es im neuen Lernkarten-Modus mit Karteikasten-System. Import: `python tool/cwillam_import.py <ordner>`, Details in `NOTICE.md`.
- **Fragen:** 401 eingebaute Fragen. Eigene Fragen lassen sich als JSON importieren (Einstellungen → Eigene Fragen).

## Steuerung

| Taste | Aktion |
|---|---|
| A / D oder ← / → | Spur wechseln |
| W / ↑ / Leertaste | Springen |
| S / ↓ | Rollen / Ducken (endet automatisch, Sprung bricht es ab) |
| P / Esc | Pause |
| F11 oder Alt+Enter | Vollbild an/aus |
| Enter | Starten / Weiter |

## Spielregeln

- 3 Leben. Falsche Antwort = −1 Leben + Erklärung. Die Frage kommt kurz danach erneut.
- 3 richtige Antworten in Folge = +1 Leben (max. 5). Serie erhöht den Punkte-Multiplikator.
- Tempo **Entspannt**: Unfälle kosten kein Leben, nur falsche Antworten.
- Fragen, die du oft falsch hast, kommen häufiger dran. Fortschritt wird lokal gespeichert.

## Fragen bearbeiten

Neue Fragen kannst du in `tool/neue_fragen.py` ergänzen. Achte darauf, dass die falschen Antworten ungefähr so lang sind wie die richtige, sonst schlägt der Test fehl. Danach `python tool/neue_fragen.py` ausführen. Das Skript prüft doppelte und zu lange Antworten (max. 44 Zeichen, damit sie auf die Tore passen) und sortiert die Fragen in `fragen.json` ein.


Alle Fragen stehen in `assets/questions/fragen.json`:

```json
{"pruefung":"AP1","thema":"Netzwerk","frage":"…","richtig":"…","falsch":["…","…","…"],"erklaerung":"…"}
```

Antworten kurz halten (max. ca. 40 Zeichen), damit sie auf die Tore passen.
`flutter test` prüft den Katalog auf Fehler.

## Eine exe zum Weitergeben

```
powershell -ExecutionPolicy Bypass -File tool\package.ps1
```

Das ergibt `dist\Fachinformatiker-Lernspiel.exe` (ca. 14 MB), gepackt mit dem in Windows eingebauten IExpress. Ein Doppelklick installiert das Spiel ohne Admin-Rechte nach `%LOCALAPPDATA%\Programs\FachinformatikerLernspiel`. Dabei entstehen eine Desktop-Verknüpfung und ein Eintrag zum Entfernen im Startmenü, und das Spiel startet. Ein Spielstand ist nicht enthalten, jeder startet bei Null. Die VC++-Laufzeit und `Quellcode.zip` (AGPL) sind dabei.

## Bauen

```powershell
flutter build windows
```

Die EXE liegt danach in `build\windows\x64\runner\Release\`.

## Projektstruktur

```
lib/
├── main.dart                # Start, F11-Vollbild
├── ui.dart                  # Farben, Skalierung, Fenstersteuerung
├── platform.dart            # Unterschiede Web / Desktop / Handy
├── audio/                   # Synthesizer für Musik und Effekte, YouTube-Links
├── data/
│   ├── question_bank.dart   # Fragen laden, Fragen-Deck (Wiederholung)
│   ├── progress.dart        # Highscore, Statistik (shared_preferences)
│   ├── account.dart         # Konto und Cloud-Spielstand
│   ├── quests.dart          # Tagesquests
│   ├── calc_questions.dart  # Rechentraining (generierte Aufgaben)
│   ├── leaderboard.dart     # Rangliste (Client)
│   └── cosmetics.dart       # Skins, Laufspuren, Kisten
├── game/
│   ├── engine.dart          # Spiellogik, Physik, Kollision, Tore
│   ├── renderer.dart        # 3D-Perspektivprojektion auf Canvas
│   ├── quality.dart         # Grafik-Auto (misst FPS, senkt Qualität)
│   └── sky.dart             # Himmel und Hintergrund
└── screens/                 # Menü, Spiel + HUD, Katalog, Lernkarten, Shop, Konto, Einstellungen
netlify/functions/save.mts   # Spielstand speichern (Netlify Blobs)
netlify/functions/rangliste-*.mts  # Rangliste: Liste, Lauf-Ticket, Eintrag
netlify/lib/rangliste.mts    # Prüfungen gegen Betrug, Sperrliste
tool/rangliste_test/         # Angriffs-Tests für die Rangliste
test/                        # Spiellogik, Fragenkatalog, Rechenaufgaben, Rangliste
tool/                        # Fragen-Import, Linux-Build, Windows-Installer
windows/runner/              # Vollbild-Kanal "lernspiel/window"
```
