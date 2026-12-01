# Sicherheit der Rangliste

Die Rangliste läuft über drei Netlify Functions (`netlify/functions/rangliste-*.mts`, gemeinsame Logik in `netlify/lib/rangliste.mts`).

## Schutzmaßnahmen

| Angriff | Schutz |
|---|---|
| Punkte direkt an die API schicken | Jeder Lauf braucht ein **Einmal-Ticket** von `/api/leaderboard/start`. Ohne gültiges Ticket wird nichts eingetragen. |
| Ticket mehrfach benutzen (Replay) | Das Ticket wird beim Einreichen sofort gelöscht. Ein Spieler hat immer nur ein offenes Ticket. |
| Riesige Fantasie-Punkte | Der Server kennt die **echte Laufzeit** (Startzeit beim Ticket). Strecke, Anzahl Antworten, Münzen und Punkte müssen zu den Spielregeln und dieser Zeit passen (max. Tempo, max. Multiplikator, Boni). |
| Ticket stundenlang liegen lassen | Tickets laufen nach 45 Minuten ab. |
| Leichte Themen auswählen und farmen | Nur volle Modi zählen (AP1, AP2, Gemischt, Rechnen), kein Themenfilter. |
| Sich als jemand anderes ausgeben | Namen sind eindeutig, auch bei anderer Schreibweise („Turbo Byte“ = „turbobyte“). |
| Fremden Eintrag übernehmen | Die Spieler-ID ist ein 128-Bit-Zufallswert und wird nie herausgegeben. Öffentlich ist nur ein nicht umkehrbares Kürzel (SHA-256). |
| Beleidigungen, HTML, Script im Namen | Nur Buchstaben, Zahlen, Leerzeichen und `_ . -`, 2–16 Zeichen, Wortfilter. Flutter zeigt Namen nur als Text an. |
| Spam, Kosten hochtreiben (DoS) | Rate-Limits pro IP direkt an der Netlify-Edge (60 Einträge/Starts pro Minute, 600 Abrufe pro Minute). Die Liste wird 5 Sekunden im CDN gecacht. Anfragen über 1 KB werden abgelehnt. IP-Adressen werden dabei nicht gespeichert. |
| Fremde Webseiten nutzen Besucher-Browser | CORS nur für die eigene Seite, fremde `Origin` wird mit 403 abgewiesen. |
| Kaputte Eingaben | Strenge Typprüfung (nur ganze Zahlen in festen Grenzen, nur JSON-Objekte). |

## Sperren

Cheater oder unpassende Namen sperrt man in `netlify/lib/sperrliste.mts` (Kürzel aus der Spalte `tag` von `/api/leaderboard` oder den Namen). Auf `main` pushen, dann ist es live.

## Was nicht geht

Die Punkte entstehen im Spiel auf dem Gerät. Wer das Spiel selbst umbaut, kann deshalb einen Lauf vortäuschen, der **innerhalb** der Grenzen eines echten Laufs liegt. Komplett verhindern ließe sich das nur, wenn der Server das ganze Spiel selbst nachrechnet. Durch die Grenzen bleibt so ein Fake aber auf dem Niveau eines sehr guten echten Laufs und lässt sich über die Sperrliste entfernen.

## Tests

`bash tool/rangliste_test/run.sh` spielt 26 Fälle durch (echte Läufe und Angriffe). GitHub Actions führt die Tests bei jedem Push aus.

## Sicherheitslücke melden

Bitte nicht öffentlich als Issue posten, sondern über „Report a vulnerability“ im Security-Tab des Repos.
