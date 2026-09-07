# DialogWriter Cheatsheet

Dieses Cheatsheet enthält die aktuell relevanten Spezialcodes für die DialogWriter-Formatierung in Godot.

> **GDScript-Hinweis:** In einem GDScript-String muss ein sichtbarer Backslash escaped werden. Writer-Code `\C2` wird im Source-String deshalb als `"\\C2"` geschrieben.

## Aktuell implementiert

- `&` → manueller Zeilenumbruch
- `^1` bis `^9` → Pause unterschiedlicher Länge
- `/` → Dialog anhalten und auf Weiter-Input warten
- `/%` → Dialog nach dem Halt beenden
- `\s0` → Skip deaktivieren
- `\s1` → Skip aktivieren
- `\c#RRGGBB` → Textfarbe als Hex-Code setzen, z. B. `\c#FF0000`
- `\c0` → Textfarbe auf Standard zurücksetzen
- `\ac` → Message zentrieren
- `\T…` → TextType-/Speaker-Preset wechseln
- `\S0` bis `\S9` → einmaligen Sound aus dem One-Shot-Slot abspielen
- `\C2` / `\C3` / `\C4` → Auswahl mit 2 / 3 / 4 Optionen starten; Choice-Texte und semantische Choice-ID stehen separat in den Dialogdaten

## Aktuelle temporäre TextTypes

Diese IDs sind **Debug-/Prototyp-Presets**, noch keine finalen Character-IDs:

- `\T0` → Default
- `\T1` → Slow (`rate = 3.0`)
- `\T2` → Special 1
- `\T3` → Special 2
- `\T4` → Special 3
- `\T5` → Shake (`shake = 1.0`)

## Choice-Layoutregeln

### `\C2`

Frage und Auswahl dürfen in derselben Message stehen.

- Option A links unten
- Option B rechts unten
- links Einzug entsprechend `"* "`
- rechts rechtsbündig mit demselben Abstand vom Rand

### `\C3` / `\C4`

Die Frage muss in einer vorherigen Message stehen. Die Choice-Message enthält nur die Auswahl.

```text
A    B
C    D
```

- A/B oben
- C/D unten
- aktive Option gelb
- kein Heart-/Pointer-Cursor
- kein Wraparound bei Navigation

Der Writer warnt, wenn `\C3` oder `\C4` in einer Message verwendet wird, die bereits sichtbaren Text enthält.

## Parser kennt Syntax, Feature aber noch nicht fertig

Die folgenden Command-Familien werden vom Markup-Tokenizer bereits als Steuer-Tokens erkannt, sind im Writer aber noch **nicht als fertige Features implementiert**:

- `\I0` bis `\I9` → Inline-Bild/Sprite
- `\*…` → Button-/Input-Icon
- `\M0` bis `\M9` → Gameplay-/State-Befehl
- `\F…` → Portrait-Charakter
- `\E…` → Portrait-Ausdruck

Nicht als „funktioniert bereits“ behandeln, nur weil der Parser die Syntax überspringen kann.

## Noch offene größere Dialogfeatures

- automatische `side`-Wahl top/bottom
- Portrait-System
- `autoaster`
- finale Speaker-TextTypes und Textsounds
- finaler Thu-Font
- Debug/Automash
