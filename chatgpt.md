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

## Aktueller Arbeitsstand: Szene 2 und Muettoh-Bossfight (22.11.2026)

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
