# Abschnitt A2:

Konzept: Man hilft seiner Mutter beim Einkaufen im Supermarkt. Dabei nennt sie jedes mal ein Item, wenn man sie anspricht. Dieses Item muss man im Supermarkt finden und zur Mutter bringen. Sie Mutter bewegt sich währenddessen langsam im Supermarkt herum und schleicht sich zwischen Regalen herum. 

Movement Mutter: Feste Halt-Points. Wenn sich Mutter an einem Halt-Point befindet, können zwei Sachen passieren: 1. Sie macht sie dort eine kurze Pause und stöbert entweder im Einkaufswagen, in den Regalen oder im Einkaufswagen. 2. Sie läuft direkt zum nächsten Halt-Point weiter. 50/50 Chance. Wenn sie fertig mit ihrer Pause bei Fall 1 ist, located sie die nächsten möglichen Halt Points in drei Richtungen NOS. In den Westen geht sie grundsätzlich NICHT, sie soll schließlich durch die Map progressen. Sobald sie weiß, welche Halt-Points verfügbar sind, wählt sie zufällig einen aus und bewegt sich zu dem. Sollte ihr Halt-Point NICHT östlich von ihr sein, so soll die Chance, dass der nächste Halt-Point östlich von ihr ist, um 50% steigen. Falls kein östlicher Halt-Point verfügbar ist, wird diese Chancezahl auf den nächsten Halt-Point aufgespart, bei dem sie östlich gehen kann. Sollte sie in einer Sackgasse stecken, in der sie nur nach Westen gehen kann, so darf die Mutter in dem Fall nach Westen gehen, darf aber danach nicht beim nächsten Halt-Point halten, sondern direkt zum nächsten Weiterlaufen. Die Mutter öffnet in dieser Movement-Phase grundsätzlich KEINE Dialog-Boxen, sondern eine Art Sprechblase mit einem icon/Bild vom Item, welches Ari holen soll. Sie bleibt während der Interaktion NICHT stehen, was symbolisieren soll, dass sie selber entscheidet, wann sie sich bewegt und wann nicht und nur geringen Respekt für ein Kind empfindet. Für IHR Kind. 

Halt-Point-Levels: Halt-Points haben Levels. Da man insgesamt vier Items sammeln muss, gibt es vier Halt Pont Stufen. Diese schalten sich mit jedem gesammelten Item frei. Dies bewirkt, dass die Mutter nicht schon am Ende der Karte ist, wenn man noch nicht mal das erste Item gesammelt hat. Es werden grundsätzlich nur weiter östliche Halt-Points blockiert, denn die Map progressed in den Osten. Sobald man alle vier Items in den Warenkorb gelegt hat, hält die Mutter erst an und ihr Default Movement, welches oben definiert wurde, wird beendet. Sie hält einen Dialog "Ich bin fertig. Wir gehen zum Ausgang" (Erfordert Mutter-Sprech Icon btw also noch etwas, das ich implementieren muss) => Dann Frage an Ari selbst aus eigenem Kopf: "Fragen ob ich noch etwas kaufen möchte?"
Ja, unbedingt / Ne, ist egal

Ja, unbedingt => Mutter antwortet: "Nein. Du hast genug zuhause." => Proceed
Ne, ist egal => Kurze Pause. Mutter geht weiter. Ari kann sich für ein paar Sekunden nicht bewegen (Sollte der SPieler versuchen Ari zu bewegen, wächst mit jedem Movement-Versuch eine dunkelrote, zitternde Vignette um den Bildschirm herum)(Sollte der Spieler sich nicht bewegen, kriegen die Stast Fatalism und Apathy +2%) => Dialog: "Stimmt. (Langsam typen ab hier:) Ist doch egal." => Proceed

Danach:
Mutter geht via den nächsten Halt-Points in Richtung Kasse. Ari muss selber folgen. Kurz vor der Kasse angekommen entdeckt Ari jedoch das "Ding" (Ich muss mir langsam wirklich überlegen, was dieses "Ding" sein könnte. Entweder Dr. Prime's Ice Tea oder irgendwas, das weggenommen werden kann und wichtig genug für Ari ist, dass diese Wegnahme sehr weh tut. Sorry Ari.)
Bei der Entdeckung vom Ding zittert Ari kurz und bleibt auf der Stelle stehen, Ausrufezeichen-Sprechblase/Symbolblase von Ari aus, bei jeglichem Tastendruck taucht dann das "Ding" in seiner Sprechblase auf. Parallel dazu hat die Mutter genug Zeit, sich so weit östlich zu bewegen, dass sie nicht mehr im Screen ist. Dort hält sie bei einem Halt-Point an, bei dem sie bis zur nächsten Interaktion stehen bleibt und schaut sich irgendwelche Schmückstücke oder whatever aus einem Regal oder Ausstellung an. Movement-Lock löst sich, Sprechblase bleibt. Camera-Walls sollten spawnen und den Sichtbereich einschränken, sodass das Ding im Zentrum ist. Ari darf den Bereich nicht mehr verlassen. Wenn der Spieler zu dumm ist, glänzt das "Ding" in Sprechblase sowie im Regal nochmal deutlich
Wenn man dann mit dem "Ding" endlich interagiert, sollten Flashbacks (als Cutscenes) von der Kindergarten-Szene kommen, wo über das "Ding" geredet wurde. Nach den Flashbacks Dialog: "Das... Das ist das "Ding"..." => "Ich..." => "Ich brauche das! (Kurze Pause, dann laut:) SOFORT!" => Dialog endet, Ari bewegt sich von alleine zur Mutter, die Sicht- und Bewegungsbarrieren werden wieder despawned, Dialog mit Mutter beginnt:

Ari: "Mama-!"
Mutter: "Nein, nicht vor der Kasse." => Hört auf, Schmuck anzuschauen und beginnt Wagen zur Kasse zu bewegen.
Ari: "Da war das "Ding"! Ich brauche es, ich brauche es!"
Mutter: "Ari, du hast das "Ding" doch schon zuhause..."
Ari: "M-" (Sofort unterbrochen)
Mutter: Brauchst du es (langsam ab hier + highlight farbe:) WIRKLICH? 
Ja, unbedingt! / ...

Ja, unbedingt! => Mutter: \*Sigh* => (Langsam ab hier:) Immer das selbe mit diesen Kindern... => Boss-Fight beginnt => Start-Accusation von Mutter: Keine, der Spieler hat First Turn.

... => Mutter: \*Sigh* => Dialog: I-Ich brauche es doch...! 
J-Ja! Ich brauche es! / Nein. Ich höre auf meine Mutter.

J-Ja! Ich brauche es! => Mutter: "Nein Ari. Du brauchst es (langsam ab hier + highligt farbe:) NICHT." => Boss-Fight beginnt => Start-Accusation von Mutter: "Immer musst du mir diesen Stress vor der Kasse anstellen! Du weißt doch, wie ich das HASSE!"

Nein. Ich höre auf meine Mutter. => Leere Dialogbox => IVs Grinsen bildet sich animiert im Sprecher-Head-Tab links => Dialog von IV: (Zitternd ab hier:) "DANN UNTERDRÜCKST DU DEINEN EIGENEN WILLEN." => Choice: Nur eine Choice und diese ist "..." => Boss-Fight beginnt => Start-Accusation von Mutter: "Immer musst du mir diesen Stress vor der Kasse anstellen! Nein! Es reicht mir!!!"