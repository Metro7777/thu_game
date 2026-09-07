# Dialogue System Notes

> Dauerhafte ChatGPT-/Entwicklungsreferenz für das Thu-Dialogsystem. Bei Architekturänderungen aktuell halten. Aktueller Spielstand bei letzter Pflege: **0.1.6c, 2026.09.07**.

## Core rule

Thu orientiert sich beim Writer-/Dialogbox-Verhalten so nah wie praktisch sinnvoll an DELTARUNE Chapter 1, übersetzt GameMaker-spezifische Mechaniken aber in saubere Godot-4.7.x-Logik. Bewusste Thu-Abweichungen sind erlaubt und müssen explizit bleiben.

Die verwendete `TeamBlossomDevs/DeltaruneDecomp` ist eine **Community-Decompilation**, keine offizielle Source-Veröffentlichung von Toby Fox.

## Current architecture

```text
Main
├── RoomContainer
├── Ari
├── LevelLoader
├── ChoiceManager
├── GameActions
└── DialogueBox
    ├── Panel
    └── DialogueWriter
```

Aktuell sind `ChoiceManager`, `GameActions` und `DialogueBox` persistent unter `Main`.

Die frühere Notiz, `DialogueBox` müsse final zwingend für jeden Dialog neu erzeugt und danach zerstört werden, entspricht **nicht mehr dem aktuellen Implementierungsstand**. Der momentane funktionierende Aufbau hält die Box persistent, versteckt sie außerhalb von Dialogen und setzt Writer-State bei jedem Start zurück. Ein späterer Lifecycle-Umbau wäre eine neue Designentscheidung und kein bereits gelocktes Muss.

## Core dialogue files

```text
system/dialogue/
├── DialogueBox.tscn
├── DialogueWriter.tscn
├── dialogue_box.gd
├── dialogue_choice.gd
├── dialogue_database.gd
├── dialogue_effects.gd
├── dialogue_markup.gd
├── dialogue_text_types.gd
└── dialogue_writer.gd
```

### DialogueBox

Zuständig für:

- Dialogstart über `dialogue_id`
- Laden von Messages und Choice-Daten aus `DialogueDatabase`
- Show/Hide der Box
- `current_dialogue_id`
- Movement-Lock von Ari über `set_can_move(false/true)`
- Empfang des Writer-`choice_selected`-Signals
- Auflösung des Choice-Sets zu einer semantischen Choice-ID
- Weitergabe der Choice an `ChoiceManager`
- Empfang von Paketen an Adresse `dialogue_box`
- Queue eines Folgedialogs über `pending_dialogue_id`
- Versand von `on_finish`-Paketen nach Writer-Ende

Wichtig: Aris Bewegung wird gesperrt, **nicht** die globalen InputMap-Aktionen. Dadurch können dieselben Richtungsaktionen während eines Dialogs für Choices verwendet werden.

### DialogueWriter

Bleibt ein `Node2D`; **kein RichTextLabel**.

Zuständig für:

- mehrere Messages
- Typewriter-State
- per-character Drawing über CanvasItem
- `pos`, `rate`, `hspace`, `vspace`, `charline`
- Pause/Halt/End-Halt
- Skip/Reveal
- Textsound
- One-Shot-Sound
- Alignment
- TextType-Wechsel
- sichtbare Character-Daten
- Choice-Text zeichnen
- Choice-Auswahl an höhere Schicht melden

Der Writer soll **keine Gameplay-Bedeutung einer Choice interpretieren**.

### DialogueMarkup

Reine Syntax-/Parsing-Schicht:

- `format_message()`
- token-aware Command-Erkennung
- `read_command()`
- `read_token()`
- sichtbare Zeilenlänge
- Alignment-Erkennung

Variable Command-Längen müssen berücksichtigt werden. Insbesondere `\c#RRGGBB` ist länger als die normalen Drei-Zeichen-Commands.

### DialogueEffects

Zuständig für:

- Shake
- Special 1
- Special 2
- Special 3
- Effekt-Zeit
- Special-3-Trails
- Zeichnen der Effektvarianten

Effekte müssen auch im Writer-Halt weiter animieren. Deshalb läuft `effects.process(delta)` vor dem `halted`-Return.

### DialogueTextTypes

Zentrale Presets analog zur Idee von `scr_texttype()`.

Aktuelle **temporäre Debug-Presets**:

- `T0`: Default
- `T1`: Slow, `rate = 3.0`
- `T2`: Special 1
- `T3`: Special 2
- `T4`: Special 3
- `T5`: Shake, `shake = 1.0`

Noch keine finalen Character-/Speaker-Presets.

### DialogueDatabase

Aktuell Dictionary-basiert.

Ein Dialog kann enthalten:

- `messages`
- `choices`
- optional `on_finish`

Choice-Eintrag:

```gdscript
{
    "id": "semantic_choice_id",
    "options": ["Option A", "Option B"]
}
```

`on_finish` enthält Pakete, die `DialogueBox` nach dem Writer-Ende durch den `ChoiceManager` versendet.

## Choice architecture

```text
system/choice/
├── choice_command.gd
├── choice_database.gd
└── choice_manager.gd
```

### ChoiceCommand

Generischer Auswahlkern:

- `options`
- `selected_index`
- `columns`
- `move_left/right/up/down`
- `confirm`
- Selection-/Confirm-Signale

Nicht grundsätzlich auf vier Optionen beschränkt.

### DialogueChoice

Dialog-spezifische Wrapper-Schicht:

- maximal vier Optionen
- aktuell zwei Spalten
- nutzt `move_left`, `move_right`, `move_up`, `move_down`
- `dialog_advance` bestätigt
- reicht Navigation an `ChoiceCommand` weiter

### Thu choice layout rules

Bewusste Abweichung von DELTARUNE Chapter 1 `obj_choicer_neo`:

```text
A    B
C    D
```

statt Cross-Layout.

Kein Heart-/Pointer-Cursor. Aktive Option wird aktuell gelb gezeichnet.

**C2:**

- Frage und Choice dürfen in derselben Message stehen.
- A links unten, B rechts unten.

**C3/C4:**

- Frage muss in einer vorherigen Message stehen.
- `\C3`/`\C4` benutzt eine eigene Message ohne sichtbaren Fragetext.
- A/B oben, C/D unten.
- Writer erzwingt diese Regel und warnt bei sichtbarem Text in derselben C3/C4-Message.

Formatierung:

- linke Optionen: Einzug entsprechend `"* "`
- rechte Optionen: rechtsbündig, gleicher Abstand vom rechten Rand
- kein Wraparound bei Navigation

Choice-Option-Strings werden aktuell **nicht** selbst durch den normalen Markup-Tokenizer geparst. Sie werden vom Writer Zeichen für Zeichen gezeichnet und erben den aktiven Writer-State beim Choice-Start.

## Packet / routing system

### Philosophy

Choice-Auswirkungen werden nicht im Writer gebrancht.

Flow:

```text
DialogueChoice confirms index
→ DialogueWriter emits choice_selected
→ DialogueBox resolves semantic choice ID
→ ChoiceManager.submit_choice()
→ ChoiceDatabase.get_packets()
→ ChoiceManager routes packet by address
→ receiver.receive_choice_packet(packet)
```

### Packet structure

Minimal:

```gdscript
{
    "from": "choice:example",
    "to": "object:example",
    "action": "do_something"
}
```

Optional:

```gdscript
"payload": {
    "key": "value"
}
```

`ChoiceManager` validiert mindestens `from`, `to`, `action`.

Receiver registrieren sich über eine eindeutige Adresse und implementieren:

```gdscript
func receive_choice_packet(packet: Dictionary) -> void:
    ...
```

Der Router interpretiert die Empfängeraktion nicht selbst.

### Current receiver addresses

- `dialogue_box`
- `game`
- `object:schuhschrank`

`game` wird aktuell von `GameActions` empfangen.

## Schuhschrank POC

Geschlossener Zustand:

- Dialog `schuhschrank`
- Choice `schuhschrank_closed`
- Ja → `open`
- Nein → keine Pakete

Offener Zustand:

- Dialog `schuhschrank_open`
- Choice `schuhschrank_open`
- Ja → `close`
- Nein → keine Pakete
- Vielleicht → Folgedialog `schuhschrank_maybe`
- Reinklettern → Folgedialog `schuhschrank_enter`

Schuhschrank:

- `is_open`
- offene Textur `res://textures/objects/furniture/schuhschrank_open.png`
- ursprüngliche Texture wird als `closed_texture` gespeichert
- `AudioStreamPlayer` vorhanden
- exportierte `open_sound` / `close_sound`

Aktueller Remote-Stand: Audio-Slots sind nicht mit Soundressourcen belegt.

`schuhschrank_maybe`:

- `on_finish` → `game / quit`

`schuhschrank_enter`:

- `on_finish` → `object:schuhschrank / close`

## Current implemented writer markup

- `&` → manual line break
- `^1` ... `^9` → pause
- `/` → halt
- `/%` → end halt
- `\s0` / `\s1` → skippable off/on
- `\c#RRGGBB` → hex color
- `\c0` → color reset
- `\ac` → centered alignment
- `\T0` ... currently `\T5` → TextType preset
- `\S0` ... `\S9` syntax/one-shot sound path
- `\C2` / `\C3` / `\C4` → dialogue choice

Parser recognizes planned three-character command families for `I`, `*`, `M`, `F`, `E`, but Writer execution for those features is not yet implemented. Do not treat parser recognition as completed feature support.

## Reference geometry / rendering

Internal viewport: **320x240**.

Current reference:

- dialogue box bottom: `(16, 160)`
- dialogue box top reference: `(16, 5)`
- box size: `289x76`
- border: 3 px white
- interior: black
- Thu deviation: small rounded corners
- writer bottom: `(29, 170)`
- writer top reference: `(29, 15)`
- `charline = 33`
- `hspace = 8`
- `vspace = 18`
- current temporary font: 8bitoperator JVE
- Godot font size currently 16

Current font import principles:

- antialiasing off
- mipmaps off
- MSDF off
- subpixel positioning off
- nearest/pixel-style filtering

## Important current caveats

1. `T5` is currently **shake only**. The latest `schuhschrank_enter` line therefore is not slow unless the TextType is changed.
2. Shoe-cabinet audio hooks exist but no audio resources are assigned in current remote scene.
3. `object:schuhschrank` assumes one receiver. Multiple simultaneous instances need unique addressing later.
4. `is_open` is instance-local and resets after room unload/reload. Persistent world state needs GameState/save logic later.
5. `.obsidian/workspace.json` remains tracked and may cause cross-device/editor churn. Do not change this automatically unless explicitly requested.

## Locked / remaining dialogue scope

Already working core:

- messages / Typewriter
- `pos`, `rate`, timing
- per-character Writer Draw
- `&`
- `charline`
- text sound path
- one-shot sound path
- Pause
- second-input reveal
- Skippable Toggle
- Halt
- message progression
- hex colors
- centered alignment
- TextTypes
- shake
- all three specials
- choices `\C2`-`\C4`
- Ari movement lock during dialog
- basic dialog lifecycle
- semantic choice → packet routing
- dialog `on_finish` actions

Still open / not final:

- `side` automatic top/bottom placement based on Ari
- portraits / face state / portrait object
- Face Character `\F...`
- Face Expression `\E...`
- inline images `\I...`
- input/button icons `\*...`
- gameplay/state command `\M...`
- `autoaster`
- final speaker TextTypes
- final text sounds
- final Thu font
- Debug/Automash
- broader persistent GameState/save-state integration

## DELTARUNE reference behavior retained

- separate dialoguer/writer philosophy
- individual character drawing
- manual `&` plus automatic `charline` wrapping
- authored message/page progression rather than invented vertical auto-pagination
- text type concept
- text sound skipping spaces/punctuation
- separate choice strings from `\C...` markup

Deliberate Thu deviations:

- hex colors instead of fixed Toby single-letter palette commands
- 2x2 row-major choice layout
- no Heart pointer
- selected choice via color
- packet-based semantic action routing

## Sources / references

### DELTARUNE Chapter 1 community decomp

`TeamBlossomDevs/DeltaruneDecomp`, Branch `chapter1`.

Relevant reference files include:

- `scripts/scr_dbox/scr_dbox.gml`
- `objects/obj_dialoguer/Create_0.gml`
- `objects/obj_dialoguer/Draw_0.gml`
- `objects/obj_dialoguer/Destroy_0.gml`
- `objects/obj_writer/Create_0.gml`
- `objects/obj_writer/Draw_0.gml`
- `objects/obj_writer/Alarm_0.gml`
- `scripts/scr_texttype/scr_texttype.gml`
- `scripts/scr_textsetup/scr_textsetup.gml`
- `scripts/scr_textsound/scr_textsound.gml`
- `scripts/scr_nextmsg/scr_nextmsg.gml`
- `scripts/scr_facechoice/scr_facechoice.gml`
- `objects/obj_choicer_neo/Create_0.gml`
- `objects/obj_choicer_neo/Draw_0.gml`
- `objects/obj_choicer_neo/Step_0.gml`
- `objects/obj_choicer_neo/Other_10.gml`
- `fonts/fnt_main/fnt_main.yy`

### Godot documentation

Use **Godot 4.7.x** documentation. Never substitute Godot 3.x APIs/tutorial logic.

Relevant topics:

- CanvasItem custom drawing / `draw_char()`
- Font metrics
- Color HTML parsing
- AudioStreamPlayer / AudioStreamWAV
- InputMap and InputEvent actions
- SceneTree groups
- `call_deferred()`
- SceneTree quit

Root:

- https://docs.godotengine.org/en/4.7/

## Journal rule

Development journal entries should include technical sources used for meaningful architecture decisions, especially Godot documentation and the DELTARUNE community decomp reference files.
