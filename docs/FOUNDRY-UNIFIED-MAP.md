# Alpha Sandbox 0.7.1 · Un solo mondo esplorabile

Metropoli è l'unico mondo aperto nel menu della versione giocabile. Pine Creek
e l'Hood sono geografia statica dentro la stessa scena, non destinazioni
caricate separatamente. Le scene precedenti sono conservate per i test e non
compaiono nel menu del mondo aperto.

- Pine Creek e l'Hood conservano strade, edifici, Ponte del Pino, lago, baite,
  Pine Fuel, campetto e Piazzetta 17 alla loro scala originale. Il raccordo
  si immette sulla strada della Valle. La giunzione usa il terreno fisico
  dell'isola, senza due piastre sovrapposte che fermino il veicolo.
- La minimappa mostra tutti e tre i settori sullo stesso reticolo. Non si
  ricarica personaggio, auto, orario o simulazione attraversando il raccordo.
- I 15 modelli guidabili mantengono fisiche e colori locali. Rimangono i 15
  parcheggi della Metropoli e i 15 dei due quartieri, in un'unica gestione.
- Le 400 identità sono accessibili nel mondo unificato. Gli abitanti prima
  esclusivi del prototipo compatto sono stati assegnati a percorsi coerenti
  di Metropoli. Resta il tetto di 16 NPC attivi su mobile, 24 su desktop.
- Il prologo non è stato riscritto. L'uscita dal prologo continua a portare
  a Metropoli, che ora contiene anche i due quartieri.

Verifica in Godot:
```sh
godot --headless --path . --fixed-fps 60 --script tests/unified_world_test.gd -- --island-mobile
```
Il test controlla la pendenza, le collisioni stradali, i residenti, la
minimappa e attraversa Metropoli → Pine Creek → Hood e ritorno con i comandi
dell'auto nello stesso mondo, senza teletrasporti durante ciascun viaggio.
