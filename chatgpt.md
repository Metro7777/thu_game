# ChatGPT-Projektübergabe – Thu Game 2

> **Zweck:** Dauerhafte, kurze Projektregeln und Prioritäten für spätere ChatGPT-Sitzungen. Diese Datei ist eine Arbeitsnotiz, kein Ersatz für die GDD oder den tatsächlich aktuellen Code. Vor Entwicklungsarbeiten immer neueste Dateien im Repository prüfen.

## VERBINDLICHE SCOPE-REGEL (vom Autor am 19.11.2026 ausdrücklich festgelegt)

**Szene 2: Die frei herumlaufenden / umherwandernden NPCs NICHT während des Grundaufbaus implementieren.**

**Erst wenn ALLE Szenen im grundlegenden, funktionierenden Zustand fertiggestellt sind, werden die umherwandernden NPCs in Szene 2 nachträglich hinzugefügt.**

Diese Regel gilt ausdrücklich auch unter Zeitdruck. Sie soll verhindern, dass Nebenfeatures die Fertigstellung der eigentlichen Szenen verdrängen. Eine Szene ist für den Grundaufbau auf ihre durchspielbaren Hauptabläufe, Übergänge und unverzichtbaren Choices zu begrenzen; Umgebungspopulation und Polishing kommen später. Andere grundlegende NPCs, die für die eigentliche Handlung zwingend erforderlich sind (z. B. Mutter, Erzieherin), sind **nicht** von dieser Verschiebung betroffen.

## Abgabedruck und Priorisierung

Am **19.11.2026** sagte der Autor, die Abgabe sei **in elf Tagen**. Er berichtete erheblichen Prokrastinationsdruck und Schwierigkeiten, trotz wiederholter Absicht ins Arbeiten zu kommen. Diese Information ist als Dringlichkeitskontext zu verstehen, **nicht** als Grund für endloses Polishing oder Überforderung.

**Priorität:** Alle Szenen bis zu einem funktionsfähigen, durchspielbaren Ende entwickeln. Erst danach nicht essentielle NPCs, optionale Animationen, Kulissen-Details und sonstiger Feinschliff. In kleinen, testbaren Schritten arbeiten; Fehler beheben, bevor neue Systeme dazukommen. Kein Feature-Creep.

## Technische Regeln und Arbeitsweise

- Repository: `Metro7777/thu_game`, Projekt: `maturaarbeit-game/`.
- **Godot 4**, aktuell vom Autor mit **Godot 4.7.2.stable.steam** getestet. Keine Godot-3.5-APIs verwenden; GDScript mit **TAB-Einrückungen**.
- Bestehende Scripts, Scenes und Dialog-/Choice-Paketsysteme aus dem jeweils **aktuellen** Repository lesen, bevor Architekturvorschläge oder Änderungen erfolgen.
- Nichts als umgesetzt, gepusht oder in Godot getestet deklarieren, solange es nicht anhand des Codes/Commits oder des Autorenlogs bestätigt ist.
- Kanonische Handlung: `GDD/Gameplay/Szene 1 - Kindergarten/Ebene 1/Ablauf.md`; GDD kann sich ändern. Nicht aus alten Chatantworten ungeprüft übernehmen.
- Journalpraxis des Autors: Bei neuem Entwicklungstag einen Eintrag `Journal/YYYY.MM.DD.md` anlegen. Nicht ständig denselben Tages-Eintrag überschreiben. Nachfolgende Arbeiten für den nächsten fälligen Journaleintrag vormerken. Vor Anlegen prüfen, ob eine Datei bereits existiert.

## Aktueller Entwicklungsfokus (Stand der Absprache am 19.11.2026; beim Wiederlesen verifizieren)

**Szene 1, Stage 4 (Kindergarten / Fernsehalarm):**
- Stage 1–3 wurde in einem lokalen Godot-Test vollständig durchlaufen. Stage 4 startete lokal Rvlins Schlussrede und den TV-Alarm-Dialog; Log enthielt `[STAGE 4] TV alarm dialogue completed!`.
- Letzter damals bekannter Spiel-Push war `0.2.3` vom 19.11.2026. Das bedeutet **nicht**, dass spätere Stage-4-Vorschläge bereits umgesetzt sind.
- Gemäß neuerer GDD besteht die TV-Werbung aus **Dr. Prime's Ice Tea – Singularity Edition**, nicht aus den älteren Tigercards. `Singularity` als späterer Battle-Verstärkungszustand ist bislang nur eine Idee.
- Der Autor möchte **mehr Gespräche der Kinder im Kreis** vor der Unterbrechung.
- **Generelle Dialog-Präsentationsregel:** Der jeweils sprechende NPC soll zu Beginn einer gesprochenen Dialogzeile ganz kurz und leicht an Ort und Stelle zittern/rütteln. Das möglichst wiederverwendbar für NPC-Interaktionen und geskriptete Gespräche lösen, nicht jedes Mal händisch. Für Charaktere mit `CharacterBody2D` den visuellen Sprite versetzen, nicht die Physik-/Kollisionsposition.
- **Fernsehalarm-Choreografie:** Ein Kind ruft zunächst einzeln **„BRUBS!“**. Dann soll sich die Kamera vorübergehend von Ari lösen und an eine feste Position fahren, damit man den Auftritt des Rufers sieht. Kameraziel: **`Keypoints/final.global_position + Vector2(0, -20)`**. Der TV-Rufer kommt ins Bild und spricht dort **erst danach den Rest seines Dialogs**.
- **Endmarker des TV-Rufers:** bereits vorhandener Marker **`Keypoints/final`**. Keine gesonderte `TVKidShout`-Endmarke erfinden. Für den Start ggf. Offscreen-Spawnposition definieren; noch keine verbindliche konkrete Startkoordinate.
- Nach Fernsehalarm: Die sechs anderen Kinder zucken zusammen, reagieren mit ihren Dialogen und rennen Richtung Kindergarten. Ari folgt, dann TV-Sequenz, Erzieherin/Mutter-Choices und Übergang zu Szene 2.

## Arbeitsstil

Mit dem Autor locker in Siech-/Bro-Vokabular kommunizieren, beim Coden jedoch präzise und zielorientiert. Keine unnötigen Nachfragen, wenn GDD und Repo die Antwort schon liefern; keine Annahmen über lokal nicht gepushte Änderungen. Prioritäten und bekannte Blocker kurz, konkret und handlungsorientiert erklären.
