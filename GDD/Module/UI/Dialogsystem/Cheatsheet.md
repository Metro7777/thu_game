Dieses "Cheatsheet" enthält alle Spezialcodes für die DialogWriter-Formattierung in Godot.

- `&` → manueller Zeilenumbruch
- `^1` bis `^9` → Pause unterschiedlicher Länge
- `/` → Dialog anhalten und auf Weiter-Input warten
- `/%` → Dialog nach dem Halt beenden
- `\s0` → Skip deaktivieren
- `\s1` → Skip aktivieren
- `\c#RRGGBB` → Textfarbe als Hex-Code setzen, z. B. `\c#FF0000`
- `\c0` → Textfarbe auf Standard zurücksetzen
- `\a…` → Textausrichtung ändern
- `\C2` / `\C3` / `\C4` → Auswahl mit 2 / 3 / 4 Optionen starten; Choice-Texte werden separat gespeichert
- `\I0` bis `\I9` → Inline-Bild/Sprite anzeigen
- `\*…` → Button-/Input-Icon im Text anzeigen
- `\M0` bis `\M9` → Gameplay-/State-Befehl auslösen
- `\F…` → Portrait-Charakter wechseln
- `\E…` → Portrait-Ausdruck wechseln
- `\T…` → Text-Type/Sprecher-Preset wechseln
- `\S0` bis `\S9` → einmaligen Sound abspielen
