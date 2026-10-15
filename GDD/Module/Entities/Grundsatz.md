Definition einer "Entity": Ein Objekt oder NPC, welches nicht Teil der Map ist und nachträglich als eigenes Objekt oder NPC in die Welt gesetzt wird.
Unterschied zwischen NPC und Objekt: NPCs können sich in gewissen Fällen von selbst bewegen. In den meisten Fällen kann man mit NPCs und Objekten interagieren. Objekte können sich niemals bewegen.
Entities können oder müssen folgende Eigenschaften besitzen:

- MUSS: Collision Box: Durch diese kann der Spieler nicht laufen. Diese ist ungefähr so gross wie die Entity selbst.
- DARF: Interaction Box: Ein ein wenig grösserer, vorläufig runder Bereich um die Entity herum, in welchem der Spieler mit der Entity interagieren kann. Wenn zwei Interaction Boxes überlappen und der Spieler in dem Bereich steht und interagiert, wird die Interaction Box bevorzugt, deren Radius der nächste zum Spieler ist.

Der Spieler kann nur mit einer Entity interagieren, wenn seine Bewegungsrichtung auf die Entity zeigt.

Größere Objekte wie z.B Bäume, bei denen die textur so hoch nach oben reicht, dass der spieler vollständig dahinter verschwindet, sollten semi-transparent werden, damit man den Spieler & die Umgebung dahinter sieht.