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

## AKTUELLER ÜBERGABESTAND – 0.5.7 / RAW GAMEPLAY COMPLETE (29.11.2026)

**Dieser Abschnitt hat Vorrang vor allen älteren Momentaufnahmen.** Gameplay-Stand master: `cd7b3a6a3fdc4d3b1a5b9d7f539e5463595f58d3` (0.5.7, 29.11. 14:32:19 MEZ). [Journal 28.11.](Journal/2026.11.28.md), [Journal 29.11.](Journal/2026.11.29.md). Frühere Blocker sind historisch.

- Vollständiger Autoren-Laufzeittest (Godot 4.7.2) am 29.11. 03:12:36–03:30:28 MEZ: nach initialem Dev-Start hide_and_seek durch Kindergarten/TV, Einkauf 4/4, Mutter-Battle (none), IV-Tutorial, erstes Staubsaugen, Elektronik, Vater, zweites Staubsaugen, Szene 3.5, Flucht, Bahnhof, Finale bis get_tree().quit(). 17:52 Gesamtzeit; Finale 45 s. Keine weiteren Dev-Eingriffe oder Engine-Fehler im vorgelegten Log erkennbar. Nicht alle Alternativen oder Startmenü/Export separat getestet.
- **Grundaufbau abgeschlossen, Polishing begonnen.** Scope-Regel vom 19.11. erfüllt; frei wandernde Szene-2-NPCs jetzt nach Absprache zulässig. Keine ungefragte Umfangserweiterung. Abgabe rechnerisch 30.11.2026 aus Aussage 19.11. + elf Tage; genaue Uhrzeit unbekannt. Priorität Stabilität, Abgabeversion, Tests, Dokumentation.
- Szene 3: talk(pages: Array, options: Array = []) behebt typisierten Array-Fehler; intern typisierte Messages. Vertikale Choices und IV-Mimik korrigiert. Beide Calculator-Choices zur Steckdose (bei Schicksal akzeptieren IV-Einwurf), dort kein realer 30-s-Timer. Rote Kabelrouten unverändert lassen. `scene3_father_story.gd`: Konfrontation, zweites Staubsaugen mit Countdown, Widerstand, zeitbegrenzte Choice, Zerstörung, Tisch beim Heben +90°, Kamera-Risse und IV-Überleitung. Alte Chemiehandlung ersetzt.
- Room 4.0: `scene4_wrongway.gd`, `scene4_ground_collision.gd`, `scene4_rain.gd`, `scene4_puddle.gd`: Hausausgang, Regen/Pfützen, Wegwarnungen, Gasse/Deckung, Bahnhoflicht, Weissübergang. Fourth-Wall-Eskalation mit lokalem Username/Fenster-Inszenierung; keine Datenübertragung behaupten. Sprint/Ausrutschen/Packen nicht im Grundablauf.
- Room 4.1: `scene4_station_director.gd`, 1474-px-Zug, acht Türen, Einfahrt 5 s, Einstieg 30 px/s und 15 px tief, Abfahrt 3,5 s, Regen-Fade, IV-Wink. Horizontale Parallaxe 0,3 über `scene4_mountain_parallax.gd`, Landschaft (-320,-100), BahnsteigAdditions z=-1, Türen -1 px. Interieur/Sitzplatzwahl ausdrücklich gestrichen.
- Room 4.2: `scene4_finale_director.gd`, 320×240, Kamera (160,120), Schlusslichttextur `textures/credits/train_above_behind.png`. 800 Bäume, 55 % vorzeitiger Despawn erst nach 0,67 s, Exponent 3, seitlicher Faktor 4,5, geringe HSV-Variation. Drei Gebäudeebenen 38+38+70. _process muss queue_redraw() enthalten. Dawn an geschriebenen Dialogfortschritt gekoppelt; Skyline maximal 0,055/s. Alte Timing-Exports nicht mit aktueller Steuerung verwechseln.
- IV-Finaldialog mittig ohne Panel/Porträt, T2-Schatten, Rate 2,5, unskippable, Interact nach fertiger Seite. Einstellungen restaurieren. Tatsächlicher letzter Satz „Bin ich du.“. Main.enter_scene4_finale über persistente Schwarzblende CanvasLayer 130. _run_finale_ending wartet auf Skyline, Zug fährt zum Horizont, Titel, Schwarz/Musikfade, eigenständiger Writer „Zurück zur Realität.“, Interact und reguläres Quit. Titel THU GAME und there_was_nothing.mp3 vorläufig/exportierbar. Neue Finale-/Übergangslogs mit Systemzeit.
- Dev: Shift+0 → room_1_2_3_4 → Roomnummer → dynamische Varianten; Shift+9/Cmd+9 nur lokale Subscenes. Persistenter Ari, DialogueBox, LevelLoader; keine Cross-Room-Sonderlösung. Vor Patch aktuellen Repo-Code lesen. Tabs, Godot 4, genaue Funktionen, keine eigenmächtigen Gameplay-Commits. Rvlins Wegzug/IV-Tigergard-Argument noch offen; keine erfundene Umsetzung behaupten.
- Journalstand bis 29.11. aktualisiert; ältere Momentaufnahmen nicht als aktuelle Blocker verwenden. Nur auf ausdrückliche Anweisung Journal/chatgpt.md schreiben; keine Gameplay-Dateien bei Dokumentationsupdates ändern.

---

## Historischer Übergabestand – Szene 3 (28.11.2026, 00:36 MEZ)

**Historische Momentaufnahme; durch den aktuellen Abschnitt 29.11. überholt.** Letzter verifizierter Gameplay-Commit: `0.4.4b`, `68df074db3702eac84d3c39d5872abdb32c78646` (master). Die heutige Sitzung lief vom 27.11. über Mitternacht. Siehe [Journal 27.11.](Journal/2026.11.27.md) und [Journal 28.11.](Journal/2026.11.28.md) für Details, aktuelle Bugs und Vater-Storyboard.

- Szene 2 Mutter-Bossfight ist seit 0.3.5f als im Grundaufbau fertig beschrieben; Szene 2.5 laut 0.3.6h und Autor im Rohzustand abgeschlossen, Übergang zu Szene 3 funktioniert. Nicht behaupten, dass sämtliche normalen Szenenpfade/Choices unabhängig vollständig getestet wurden.
- **Aktuelle Arbeit: Szene 3 fertigstellen, danach Szene 4.** Altes Chemieexperiment und zweites Staubsaugen aus Urfassung sind durch Elektronik-Hobby und Vater-Zerstörung ersetzt. Ari 13, Heimkehr nach Schule, Staubsaugen 13→90 %, danach selbst zum Zimmer; Tisch hat zwei Board-Areas. `scene3_director.gd` verwaltet Story/Weigerungen und `electronics_story` Dev-Subscene. Shift+9 → Electronics überspringt Staubsaugen; einfaches Terminate tut das nicht.
- Elektrik-Kernmechaniken vom Autor bestätigt fertig (0.4.3h). **Rote Kabelrouten unangetastet lassen.** `electronics_minigame.gd` Lampe, `calculator_minigame.gd` zehn Kabel (drei lose), Schalter, Gamecard auf Reader, Steckdose/Stecker 2×, jeweils Kabel nach aussen. Keine unaufgeforderten Geometrie-/Farbänderungen. Texturen können via GitHub fetch_file encoding=base64 gelesen werden. Keine Godot-Laufzeit im Chat verfügbar.
- Storyintegration: `scene3_electronics_story.gd` lokaler Controller mit `talk`, `handle_event`, Porträt, IV-Audio. `DialogueBox.start_local_dialogue` und `main.start_story_electronics` verbinden Story. Dev-Shortcuts weiterhin storyfrei. `story_busy` verhindert Minigame-Eingabeverbrauch bei Dialog; CanvasLayers 100/101. IVs Zögern-Erinnerung: `main.scene3_repair_hesitated` (und Director-Zähler). Die vier Nein-Stufen und 3-s-Retry stehen im Code.
- **Aktuelle Blocker:** Nach Lampenabschluss crasht sowohl Elecboard-Reminder als auch Calcboard-Start wegen untypisierter Array-Literale bei dynamischem `story.talk` und Signatur `Array[String]`. Chat-Fix: `pages: Array, options: Array = []`; internes `messages: Array[String]` beibehalten. Vertikale Choices reagieren rechts, nicht runter: in `DialogueWriter._start_choice` nach start(options) bei `story_vertical_choices` `dialogue_choice.command.columns = 1`. Beide Fixes noch nicht als lokal angewandt/gepusht/getestet bestätigt. Autor möchte zusätzlich wechselnde IV-Mimik (vorhandene Spritevarianten), bisher Mundanimation. Details in Journal 28.11.
- Lampen-Story bis Rückkehr ins Zimmer vom Autor gespielt; Calculator-Story noch nicht vollständig getestet. Nach drei Kabeln, Schalter, Karte: Choice Schicksal akzeptieren/Stromversorgung prüfen; Steckdosenweg mit 30-s-Warnung, kein realer Timer; Vater unterbricht IVs „Okay, zählen wir ab jet-“ sofort. Beide Wege `ARI!!!!` und `father_subscene_requested` (Signal, noch kein angeschlossener Vater). Danach Vater-Crashout inkl. Glitches, Interact-Spam, zeitbegrenzte Choice, Kamera-Risse und hartem Schwarz; **vollständiger festgelegter Ablauf im Journal 27.11.** Szene 4 Flucht, Zug nach Tigergard, IV-Ende.
- Autor will Code als **gezielte kopierbare GDScript-Patches mit Tabs, Godot 4.7.2**, nicht ungefragt Git-Änderungen. Bei dynamischen Node-Referenzen keine `:=`-Inferenz auf Variant-Ausdrücken. `Control` hat kein Node2D-`to_global`. Nur Journal/Projektübergabe auf ausdrückliche Anweisung schreiben. Vor jedem weiteren Patch aktuellen Repo-Code prüfen, nicht veralteten Chat-Code voraussetzen.
- Altes Prototyp-Verzeichnis `Das Loch/Game Prototyp (NICHT ANFASSEN)` nicht ändern. Keine zusätzlichen ambient NPCs Szene 2 bis alle Hauptszenen funktionieren.

---

## Historischer Arbeitsstand: Szene 2 und Muettoh-Bossfight (22.11.2026)

**Zuletzt vor dieser Dokumentationsaktualisierung verifizierter Spielstand:** `master`, Commit `0.3.2f` (`0544f7a0edbcbfa63e226e84e8fe5540e8dd7acf`, 22.11.2026). Vor jeder neuen Implementierung erneut GitHub prüfen; dieser Eintrag ist eine Momentaufnahme, keine Behauptung über spätere lokale Änderungen.

### Heute im Code und durch den Autor bestätigt

- **Szene 2, Supermarkt, Haupt-Einkaufsphase ist spielbar:** Mutter beginnt am Prelude, führt Ari mit `PartyFollowController` und läuft anschliessend selbständig durch vier Halt-Point-Levels. Ari findet und trägt die vier Bois einzeln zur Mutter. Die Mutter zeigt per Item-Bubble den verlangten Gegenstand, nach Abgabe den nächsten, und der Levelwechsel erfolgt erst nach ihrem Weg zum nächsten Bereich. Der Autor meldete einen erfolgreichen Ingame-Durchlauf mit **4/4 Items** und den zugehörigen Logs.
- **Universelles Bubble-Asset:** `res://system/bubbles/Bubble.tscn`, mit `BubbleSprite`, `ItemIcon` und `itempos`. Ari und Mutter haben eigene `BubbleAnchor`-Marker; `Scene2ItemsController` instanziiert die gemeinsame Bubble-Szene. **Keine automatische Textur-/Icon-Skalierung** und keine ungefragten visuellen Größenänderungen; Positionen sollen im Editor/Marker konfigurierbar bleiben.
- **Post-Shopping funktioniert über Dev-Menü:** `Shift+9` in `room_2_0` bietet `Shopping` und `Post-Shopping`. Letzteres initialisiert Level 4 direkt bei `HaltPoints/Level4/10_f`, überspringt Prelude/Einkauf und startet `Scene2AfterShopping`. Der Autor bestätigte nach einem früheren Crash den funktionierenden Skip und die Bewegung der Mutter bis `Checkout/3`.
- **Checkout:** `room_2_0.tscn/Checkout/1`, `2`, `3`; Mutter läuft nach der ersten Post-Shopping-Entscheidung die feste Route ab und wartet bei `Checkout/3`. `Checkout/cameracenter` ist ein zusätzlicher Marker. Keine pauschalen Änderungen an den übrigen Halt-Points vornehmen.
- **Post-Shopping-Dialog:** `scene2_after_shopping.gd` zeigt `Ich bin fertig. Wir gehen zum Ausgang`, die Choice `Ja, unbedingt` / `Ne, ist egal`, Mutters Ablehnung oder Aris Blockade samt roter Vignette bei Bewegungsversuchen. Ohne Bewegungsversuch sollen `Stats.fatalism` und `Stats.apathy` um je 2 steigen. Existenz im Code ist belegt, aber nicht jede Choice wurde separat als vollständig getestet bestätigt.
- **Pre-Bossfight-Konfrontation:** Der Dev-Skip darf die noch fehlende Ice-Tea-Episode überspringen. Bei `Checkout/3`, sobald Mutter an der Endposition steht, in Aris **normalem** Kamerabild sichtbar ist und **Ari rechts von ihr** steht, wird nach Freischaltung die Konfrontation ausgelöst. Der Autor bestätigte zuletzt `Jo jetzt gehts` nach dem Fix der Trigger-Verkabelung. Drei Dialog-/Choice-Wege existieren im Code; `bossfight_requested(accusation)` gibt die Kennungen `none`, `stress` oder `suppression` aus. Dies startet **noch keinen implementierten Bossfight**.
- **Dialogtextstand:** Im aktuellen `dialogue_database.gd` spricht Ari ausdrücklich vom **limitierten Dr. Prime's Ice Tea – Singularity Edition**. In der IV-Passage steht derzeit `???` als Sprecherplatzhalter. Textstand immer frisch prüfen.

### Nicht fertig / nicht als fertig behaupten

- **Normaler Storypfad zwischen Checkout und Pre-Bossfight fehlt noch:** Platzierung und Interaktion des Ice-Tea-Objekts, Entdeckungsereignis (!-Bubble, Ari-Reaktion), vorbereitete fixierte Kamera bei `Checkout/cameracenter`, Fokusbegrenzung für Ari, Flashback aus Szene 1, Abschluss und `arm_pre_bossfight()`. Die Kamera-Funktionen `begin_ice_tea_focus()` / `end_ice_tea_focus()` sowie `Ari.set_screen_bounds()` sind **vorbereitet**, aber noch **nicht** als funktionierende durchgängige Cutscene angeschlossen/getestet.
- **Keine Camera-Walls für die Ice-Tea-Cutscene:** ausdrückliche neuere Entscheidung des Autors. Stattdessen CameraCenter-Fokus; Ari darf währenddessen nicht aus dem sichtbaren Bildschirm laufen.
- **Mutter-Bossfight selbst fehlt:** `bossfight_requested` ist derzeit nur ein Signal/Übergabepunkt. Kampfsystem, UI, Gegnerzüge, Sieg/Niederlage, Start-Accusations und Rückkehr in den Storyfluss müssen anhand des vorhandenen Game-Codes und der GDD noch gebaut werden. `GDD/Module/Battle/Argument-Battle/Gegner.md` ist bislang unvollständig; daraus keine Regeln erfinden. Die **drei GDD-Startvarianten** stehen in `GDD/Gameplay/Szene 2 - Supermarkt/Ebene 1/Ablauf.md`: `none` (Ari erster Zug), `stress` (Mutter wirft Stress vor der Kasse vor) und `suppression` (IV-/Willensunterdrückungsroute, stärkere Mutter-Accusation).
- **Battle-Grundkonzept vorhanden, aber noch nicht programmiert:** `Konzept/09 Argument-Battle.md` beschreibt einen rundenbasierten Argument-Kampf: abwechselnde Zuege, maximal vier waehbare Argumente, geplante Gegenargumente/Konter, Sieg/Niederlage bei Ueberzeugung unter 15 %, HP-Zuwachs bei Sieg bzw. leichter HP-Verlust bei Niederlage. Dies ist ein **Konzeptdokument**, keine bestaetigte lauffaehige Battle-Implementierung und keine spezifische Muettoh-Attackenliste. Die eigentliche `GDD/Module/Battle/Argument-Battle/Gegner.md` bleibt unvollstaendig.
- **Testgrenzen:** Der vollständige Einkauf (4/4) und der reparierte Dev-Skip/Pre-Bossfight-Trigger wurden vom Autor lokal bestätigt. Weder der normale Ice-Tea-zu-Battle-Pfad noch tatsächliche Bossfight-Mechanik oder alle Alternativ-Choices sind dadurch bestätigt.
- **Technischer Hinweis:** Der zuvor fehlerhafte Post-Shopping-Start konnte an alten Scene2Director-Instanzen mit nach dem Room-Reset verbleibenden Subscene-Signalverbindungen liegen. Der aktuelle Director prüft `is_inside_tree()`/`is_queued_for_deletion()` und trennt die Verbindung in `_exit_tree()`. Bei erneutem Fehlverhalten zunächst aktuelle Signalverbindungen und Godot-Log prüfen. Dass `Mother waiting at Checkout/3` zweimal ausgegeben wird, ist aktuell in Director **und** Story-Controller programmiert und für sich allein kein Nachweis doppelter NPC-Instanzen.

### Nächste Priorität / Zusammenarbeit

1. **Nächste Etappe: Muettoh-Bossfight.** Vor dem Coden die aktuelle Battle-Architektur und die GDD prüfen. Vorhandene `bossfight_requested(accusation)`-Schnittstelle und die drei Storyzweige beibehalten; keine frei erfundenen Kampfregeln als Kanon ausgeben.
2. Den bisher nur via Dev-Skip erreichbaren normalen Ice-Tea-/Flashback-Übergang als **separate offene Storyaufgabe** mitführen und nach Absprache fertigstellen.
3. **Keine frei wandernden Supermarkt-NPCs**, bevor alle Szenen im Grundablauf fertig sind. Kein Feinschliff auf Kosten der Deadline.
4. Dem Autor **GDScript direkt im Chat als kopierbare Codeblöcke** liefern, keine ungefragten herunterladbaren Ersatzdateien. Nur gezielte Änderungen an tatsächlich gelesenen Scripts, **Godot 4 und Tabs**, keine globale Änderung der Pixel-Snap-Einstellungen. Funktionierende NPC-Bewegungen nicht wegen Spekulationen über Pixel-Snap umstellen.
5. Weitere substantielle Fortschritte desselben IRL-Tages bei Bedarf im Gespräch vormerken; das Journal bleibt tagesbasiert und wird nicht bei jeder Codeänderung reflexartig überschrieben.

--- 

## Archivierter Entwicklungsfokus (Stand 21.11.2026; historischer Referenzabschnitt)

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
