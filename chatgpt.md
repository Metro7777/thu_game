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
- Journalpraxis des Autors: Bei neuem belegtem Entwicklungstag einen Eintrag `Journal/YYYY.MM.DD.md` anlegen. Nicht ständig denselben Tages-Eintrag überschreiben. Nachfolgende Arbeiten für den nächsten fälligen Journaleintrag vormerken. Vor Anlegen prüfen, ob eine Datei bereits existiert.

## Aktueller Entwicklungsfokus (aktualisiert 21.11.2026; bei jedem neuen Arbeitsbeginn GitHub erneut prüfen)

**Letzter am 21.11.2026 überprüfter Stand:** Commit `0.2.7` (`d4792ea8dca17fe7989a8b2cbe8c9675bacc1f5c`), Commit-Nachricht: `Finished first playable (raw) form of Scene 1. Moving on to Scene 2 in the next commits...`. **Das ist die veröffentlichte erste Rohfassung, keine unabhängige Bestätigung eines kompletten fehlerfreien Ingame-Durchlaufs.** Der Autor bestätigte zuvor, dass die TV-Stage grundsätzlich funktioniert, aber noch sehr roh ist. Die neueste Mutter-/Auto-Sequenz braucht bei Fortsetzung einen praktischen End-to-End-Test.

### Szene 1 – aktueller Story-/Codefluss

- Stage 1–3: Versteckspiel und Wiedervereinigung wurden bereits lokal durchgespielt; Stage 4 baut auf diesem Ablauf auf.
- TV-Rufer: zuerst `BRUBS!`, Kamera für den Auftritt auf `Keypoints/final + Vector2(0,-20)`, danach Alarm und Flucht. Sprecher-NPCs können über `dialogue_box.gd` zu Zeilenbeginn kurz visuell zittern; die vorhandene Implementierung ist beizubehalten.
- Abschied: Rvlin kommt zu Ari, verabschiedet sich (`Lass für immer beste Freunde bleiben!`), anschließend rennt **Rvlin allein** weg. Ari bleibt steuerbar, läuft eigenhändig über den oberen Rand von `BuildingBarrierOutside` und startet erst dort den Eintritt.
- Blackout: `Ein guter Freund...?` startet 1 Sekunde nach Beginn des ersten Schwarz-Fade; nach Dialogende bleibt das Schwarzbild 1,5 Sekunden. Dahinter wird Ari zu `SpawnPoints/buildinginsidespawn` versetzt und `interior_entered` ausgelöst.
- Innenraum: Ari läuft automatisch zu `Keypoints/buildinginsidefinish`, während die Schwarzblende bereits verschwindet; **Innenraum-Tween und Fade-in laufen parallel**. Kamera folgt Ari normal, keine komplizierte fixierte Kamera und kein dauerhafter zusätzlicher Offset.
- TV-Gruppe: `Scene1TVDirector` ist seit `0.2.6` in `room_1_0.tscn` eingebunden; `interior_entered` versetzt sieben Figuren zu `TvMarkers/rvlin` und `spot1` bis `spot6`, mit gemeinsamer TV-Interaktion. Die Kamera wird beim TV-Dialog auf `TvMarkers/tvroomcenter` fixiert. **Ari bleibt an exakt seiner TV-Interaktionsposition**, nicht auf einen Sitzmarker teleportieren.
- TV-Story: Werbung für **Dr. Prime's Ice Tea – Singularity Edition** (nicht alte Tigercards), Kommentieren/Schweigen-Choice, Erzieherinnen-/Aufstehen-Choices und Stats.
- Erzieherin: `Teacher.tscn` ist nun `CharacterBody2D` mit `teacher.png`; spawnt bei `TvMarkers/teacherspawn`, läuft rechts von Ari und spricht **erst nach Ankunft**. Danach Übergang via Blackscreen zu `TvMarkers/Ari_final`, Erzieherin links von Ari mit echter Kollision als Rückwegsperre.
- Mutter: wird zur Laufzeit als `CharacterBody2D` mit `mother.png` und `InteractionArea` bei `TvMarkers/mother_wait` erzeugt, muss **nicht** extra im Editor platziert werden. Nach Interaktion Mutter als neue Party-Führerin via `PartyFollowController.handoff_to()`; Ari folgt über `mother_corner` und `mother_finish`; auf der letzten Teilstrecke Schwarzblende, danach `textures/other/car.png`, Ja/Nein-Choice und `room_2_0.tscn`.
- Platzhaltertexturen `teacher.png`, `mother.png`, `car.png` und die sechs Marker wurden auf GitHub am 21.11. hinzugefügt. Exakte Positionen stehen in `room_1_0.tscn` unter `TvMarkers`, nicht raten oder Welt- und lokale Koordinaten verwechseln.

### Bekannte Tests, Risiken und nächste Schritte

1. Beim Wiedereinstieg **frisch GitHub lesen** und zuerst prüfen, ob der Benutzer seit `0.2.7` neu gepusht hat. Ein lokaler Godot-Test der gesamten `0.2.7`-Schlusssequenz ist *nicht* bestätigt. Insbesondere Erzieherin/Mutter, Collision, Party-Übergabe, Blackscreen/Car und tatsächliches Laden von Szene 2 testen.
2. `interaction_area.gd` emittiert `interacted` in `_unhandled_input()` momentan potenziell zweimal pro Tastendruck. Bei Gelegenheit gezielt korrigieren, ohne bestehende Interaktionen zu beschädigen.
3. `PartyFollowController.add_follower(ari)` deaktiviert Aris Collision Layer/Mask für den Mutterweg, speichert und restauriert sie im TV-Director; diese Übergabe im Laufzeittest prüfen. Die Texturgrösse der Teacher-Collision kann transparente Pixel mit einschliessen.
4. **Danach Szene 2** am bestehenden `Levels/room_2_0.tscn` weiterbauen. GDD zu Szene 2 zuerst lesen und nur unverzichtbare Story, Interaktionen, Choices und Übergänge implementieren. Keine frei wandernden NPCs, bis *alle* Szenen im Grundgerüst fertig sind.
5. Pixel-Art-Grastilesets wurden am 21.11. im Chat als PNG erstellt (3×3 Tiles à 40×40 Pixel, pastelliger Frutiger-Aero-Stil); daraus folgt **kein bestätigter Import ins Spiel-Repository**. Tileset-Ränder/Seamlessness nicht ohne Test garantieren.

### Journalstand

Bis einschliesslich 21.11.2026 existieren Journaldateien für alle in der Git-Historie belegten substanziellen Entwicklungstage. Nachträge vom 21.11.: `Journal/2026.09.23.md`, `Journal/2026.11.20.md`, `Journal/2026.11.21.md`. Kein Eintrag für 18.11. ohne belegte Thu-Game-Arbeit; der 01.09. zeigt nur verspätete August-Journal-Commits. Neue Entwicklungstage als `Journal/YYYY.MM.DD.md` dokumentieren, dabei reale Arbeit und GitHub-Commits von blossen Vorschlägen unterscheiden.

## Arbeitsstil

Mit dem Autor locker in Siech-/Bro-Vokabular kommunizieren, beim Coden jedoch präzise und zielorientiert. Keine unnötigen Nachfragen, wenn GDD und Repo die Antwort schon liefern; keine Annahmen über lokal nicht gepushte Änderungen. Prioritäten und bekannte Blocker kurz, konkret und handlungsorientiert erklären.
