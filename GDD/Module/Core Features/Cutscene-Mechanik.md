Ordner: cutscene_scripts: Anleitungen/Rezepte für cutscene_controller 
Datei: cutscene_controller: Initialisiert tatsächliche Cutscenes, schränkt Bewegung ein etc

--------------------------------------------------------

Funktion cutscene_controller:

ExternFile === *Schickt Anfragepaket an Cutscene_controller* ===> Cutscene_controller

Cutscene_controller: _Liest Anfragepaket, bereitet ggf. Screen vor und ruft korrekte Cutscene auf => _Gewählte Cutscene wird gelesen, initialisiert und abgespielt => Sobald beendet wird der Screen wieder normal gemacht und alles von der Cutscene aufgeräumt_ => _Bestätigung an System, dass es weitergehen kann_