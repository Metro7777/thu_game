# Dialogue System Notes

> ChatGPT reference note for the Thu Game dialogue system. Keep this file updated when the dialogue architecture or locked feature scope changes.

## Core rule

The dialogue system should stay as close as practical to DELTARUNE Chapter 1's `obj_dialoguer` + `obj_writer` architecture, while translating GameMaker-specific mechanics into clean Godot 4.7.x equivalents. Deliberate Thu-specific deviations are allowed, but they must be explicit.

## Current architecture / implementation state

- Internal game viewport: **320x240**.
- `DialogueBox.tscn` exists under `res://system/dialogue/`.
- `DialogueWriter.tscn` exists under `res://system/dialogue/`.
- `DialogueWriter` root is **Node2D**.
- **Do NOT use RichTextLabel for the writer.** DELTARUNE's writer renders characters individually, and Thu should preserve that model so per-character timing/effects remain possible.
- `DialogueBox` and `DialogueWriter` are separate systems, analogous to DELTARUNE's `obj_dialoguer` and `obj_writer`.
- Current box reference geometry follows DELTARUNE Light World:
  - outer box position bottom: `(16, 160)`
  - outer box position top: `(16, 5)`
  - outer box size: `289x76`
  - 3 px white border, black interior
- Thu-specific visual deviation: box corners are slightly rounded instead of DELTARUNE's hard corners.
- Writer reference positions:
  - bottom: `(29, 170)`
  - top: `(29, 15)`
- Current temporary font: **8bitoperator JVE**. It is only a reference/prototyping font and will later be replaced by a custom Thu font with compatible metrics/style.
- Godot font test currently uses **font size 16** because it visually matches the target better in Godot than source resource size 12. This is a deliberate engine-specific rendering adjustment, not a claim that DELTARUNE uses size 16.
- Pixel-font import settings currently established:
  - Antialiasing: None
  - Generate Mipmaps: Off
  - Multichannel SDF: Off
  - Subpixel Positioning: None
  - Hinting: Normal
  - pixel-style texture filtering / Nearest where applicable
- Writer currently draws characters individually with Godot's CanvasItem drawing API. Temporary baseline spacing is based on DELTARUNE values, especially `hspace = 8`.
- Current writer core has working typewriter timing, pause commands, advance/halt behavior, multiple messages and `charline` wrapping at word boundaries.
- `DialogueBox` may currently be instanced in `Main` only for visual testing. **Final architecture should create the dialoguer dynamically when a dialogue begins and destroy it at the end.**

## Important corrected findings

These corrections exist because earlier discussion briefly drifted away from the decomp. Do not regress them.

1. **No RichTextLabel-based writer.** The writer is a Node2D-style draw system, not a normal Godot text control.
2. DELTARUNE supports **both** explicit manual newlines (`&`) and automatic wrapping through `charline` (default 33 characters, with preferred wrapping at spaces).
3. `DialogueBox` should not be a permanent always-on UI system in the final implementation. The dialoguer lifecycle is dynamic.
4. GameMaker Alarms should be reproduced by behavior, not literally. In Godot use timers / delta accumulation / state logic appropriate for Godot 4.7.x.
5. `DialogueBox` and `DialogueWriter` remain separate, and the dialoguer owns/creates the writer.
6. DELTARUNE's standard writer does **not** automatically create a new page when too many wrapped lines exist. `linecount` is tracked, but normal page progression is authored through separate messages / halts (`global.msg[]`, `/`, `scr_nextmsg()`). Therefore long content should be split into messages instead of inventing vertical auto-pagination unless Thu deliberately chooses otherwise.
7. The formatter/parser must be **token-aware**. A fixed assumption that every backslash command is exactly three characters is invalid once variable-length commands such as Thu hex colors (`\c#RRGGBB`) exist. Formatting and `charline` counting must skip complete command tokens rather than blindly doing `i += 3`.

## Locked feature scope

The user explicitly wants the following DELTARUNE dialogue features ported or adapted. Treat this as the locked target scope unless the user changes it.

- `side`
  - automatic top/bottom dialogue positioning based on Ari's position
- `global.msg[]` / `nstring[]`
  - multiple dialogue pages/messages
- `pos`, `rate`, Alarms
  - character reveal index, typing speed, timing behavior
- Writer Draw
  - individual character rendering
- `&`
  - explicit manual line break
- `charline`
  - automatic wrapping / character-line limit
- `global.fc`
  - current face/portrait-character state
- `obj_face`
  - separate portrait object/system
- Face Character
  - change portrait character via inline command/state
- Face Expression
  - change facial expression via inline command/state
- Text Type
  - inline/preset speaker typing style
- `scr_texttype()`
  - centralized text-type presets
- `textsound`
  - speaker/text-type voice blip
- `scr_textsound()`
  - logic deciding when a text blip should play
- One-shot Sound
  - inline sound command
- Pause
  - inline typing pause
- second input behavior
  - while text is writing, second/skip input reveals the current message immediately
- Skippable Toggle
  - inline ability to enable/disable skipping
- Halt
  - wait for advance input before progressing
- `scr_nextmsg()`
  - advance to next message and reset per-page writer state
- Colors
  - keep color-changing capability, but **use hex color codes rather than Toby's fixed single-letter color codes**
- `\a...`
  - alignment control
- `\C...`
  - **IMPORTANT / HIGH PRIORITY** choice system
- `\I0...9`
  - inline images/sprites
- `\*...`
  - inline input/button icons
- `\M0...9`
  - gameplay/state command. Preserve the concept, but Godot implementation should avoid unsafe direct mutation of arbitrary globals where a cleaner event/state interface is possible.
- `shake`
  - per-character shake
- all three `special` text effects
- `autoaster`
  - automatic dialogue-star continuation behavior
- Debug Input
  - automash / dialogue debug convenience
- Lifecycle
  - dialoguer creates writer, writer completion ends dialoguer
- Destroy
  - clean teardown of writer, portrait, dialoguer, interaction lock etc.

## DELTARUNE reference behavior already adopted / accepted

- Light World dialogue box reference size and positions.
- Dynamic top/bottom placement behavior.
- Separate dialoguer/writer philosophy.
- Per-character drawing model.
- `hspace = 8` and `vspace = 18` as source reference metrics for standard text types.
- Portrait presence reduces text capacity from `charline = 33` to `charline = 26` and shifts writing X by 58 source pixels.
- Text types can configure font, color, typing rate, text sound, horizontal spacing, vertical spacing, shake and special effect.
- Text sounds skip spaces and various punctuation/control characters.
- Writer can contain many messages and move to the next one via reset logic.
- `\C2`, `\C3`, `\C4` create 2, 3 or 4-choice flows respectively in the Chapter 1 neo choice path; actual option text lives separately in `global.choicemsg[]`, and the selected result is written to `global.choice`.

## Planned Godot-native translation

Keep the behavior close to DELTARUNE, but do not emulate GameMaker internals literally.

- `obj_dialoguer` -> `DialogueBox` scene/script
- `obj_writer` -> `DialogueWriter` scene/script
- GameMaker Alarms -> Godot timing/state machine using `_process(delta)`, timers or equivalent
- `global.msg[] / nstring[]` -> `Array[String]` or equivalent dialogue message storage
- `global.fc` -> explicit current face/portrait state
- text type table -> structured Godot data / constants / resources, centralized like `scr_texttype()`
- choice objects -> dedicated Godot choice UI/state, triggered by the writer parser
- `\M...` -> controlled game-state/event command rather than arbitrary global mutation where possible
- colors -> inline hex notation, e.g. conceptually `\c#FF3B30` and a reset command
- formatter/parser -> command-token-aware parser that can report each command's complete length and prevent control syntax from affecting `charline` counts

## Choice system priority

`\C...` is specifically marked by the user as important. It should be treated as a first-class part of the dialogue architecture, not an afterthought. Choices should integrate with the writer's halt/input flow and later support the game's decision/argument mechanics.

For the Chapter 1 neo choice reference, Toby stores option strings separately in `global.choicemsg[]`, navigates them with directional input, highlights the active option, and writes the selected index to `global.choice`. Thu should preserve the separation between dialogue markup and choice text/data rather than inventing an inline `\C[Yes|No]` syntax unless deliberately changed later.

## Sources / references

### DELTARUNE Chapter 1 decomp (TeamBlossomDevs)
Community decompilation used as a behavioral/architectural reference, not official Toby Fox source publication.

- `scripts/scr_dbox/scr_dbox.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/scripts/scr_dbox/scr_dbox.gml
- `objects/obj_dialoguer/Create_0.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/objects/obj_dialoguer/Create_0.gml
- `objects/obj_dialoguer/Other_10.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/objects/obj_dialoguer/Other_10.gml
- `objects/obj_dialoguer/Draw_0.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/objects/obj_dialoguer/Draw_0.gml
- `objects/obj_dialoguer/Destroy_0.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/objects/obj_dialoguer/Destroy_0.gml
- `objects/obj_writer/Create_0.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/objects/obj_writer/Create_0.gml
- `objects/obj_writer/Draw_0.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/objects/obj_writer/Draw_0.gml
- `objects/obj_writer/Alarm_0.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/objects/obj_writer/Alarm_0.gml
- `scripts/scr_texttype/scr_texttype.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/scripts/scr_texttype/scr_texttype.gml
- `scripts/scr_textsetup/scr_textsetup.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/scripts/scr_textsetup/scr_textsetup.gml
- `scripts/scr_textsound/scr_textsound.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/scripts/scr_textsound/scr_textsound.gml
- `scripts/scr_nextmsg/scr_nextmsg.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/scripts/scr_nextmsg/scr_nextmsg.gml
- `scripts/scr_facechoice/scr_facechoice.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/scripts/scr_facechoice/scr_facechoice.gml
- `objects/obj_choicer_neo/Create_0.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/objects/obj_choicer_neo/Create_0.gml
- `objects/obj_choicer_neo/Draw_0.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/objects/obj_choicer_neo/Draw_0.gml
- `objects/obj_choicer_neo/Step_0.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/objects/obj_choicer_neo/Step_0.gml
- `objects/obj_choicer_neo/Other_10.gml`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/objects/obj_choicer_neo/Other_10.gml
- `fonts/fnt_main/fnt_main.yy`
  - https://github.com/TeamBlossomDevs/DeltaruneDecomp/blob/chapter1/fonts/fnt_main/fnt_main.yy

### Godot documentation
Use Godot 4.7.x documentation when implementing. Never substitute Godot 3.x APIs/tutorial logic.

Relevant topics:
- CanvasItem custom drawing / `draw_char()`
- Dynamic font import settings / pixel font rendering
- Node2D / CanvasItem rendering lifecycle
- input actions / InputMap for rebindable controls

Godot docs root:
- https://docs.godotengine.org/en/4.7/

## Journal rule

When later documenting this work in the development journal, include the technical sources used for decisions (Godot documentation, DELTARUNE decomp files, etc.) rather than only listing implementation changes.
