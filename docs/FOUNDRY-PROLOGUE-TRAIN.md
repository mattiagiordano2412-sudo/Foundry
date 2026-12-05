# Prologo · La fuga sul merci

La scena riprende dalla fotografia e dall'imboscata già esistenti. Dopo aver
preso il pick-up il giocatore guida normalmente. Tre posti di blocco con
furgoni e cartelli chiudono le diramazioni secondarie; la strada aperta è
indicata in scena e in minimappa come Scalo Merci.

All'arrivo si deve frenare, usare la vera animazione di discesa, camminare
sulla rampa e aggrapparsi al vagone. La cutscene parte solo a quel punto.
La posa è vincolata al corrimano del vagone mentre il convoglio parte,
con una ripresa vicina e un campo largo. Il finale non dipende più solo
dall'azzeramento del livello di ricerca.

Lo scalo è visibile nello stesso punto della mappa unica anche dopo il
prologo. Il riferimento sulla foto era il risveglio in (1002, -329); la
stazione implementata è in (1042, -260). L'itinerario successivo del treno
e un sistema ferroviario dinamico in free-roam restano fuori da questa
sequenza narrativa.

La luce del prologo usa una sola scena di illuminazione ambientale: alba
fredda nella radura, luce stretta sulla fotografia, controluce durante
l'imboscata e toni ambra al binario, con practical lights senza ombre
aggiuntive su mobile.

Il convoglio usa i modelli CC0 del [Train Kit di Kenney](https://kenney.nl/assets/train-kit).
Nessun asset di GTA è incluso. I dettagli sono in [FOUNDRY-FREIGHT-ASSETS.md](FOUNDRY-FREIGHT-ASSETS.md).

```sh
godot --headless --path . --fixed-fps 60 --script tests/prologue_test.gd -- --island-mobile
```
Il test ripete il prologo con input touch simulati, compresi la guida,
la frenata, la discesa, la camminata al vagone e l'aggancio in movimento.
