# Foundry · Verifica dell’ovest

Ramo `codex/foundry-west-rebuild`, a partire da `codex/foundry-street-polish` (`633121c`). La scena da aprire per giocare è `scenes/island/unhinged.tscn`.

## Percorsi

- **Auto, attraverso Downtown.** Banchina → rampa est → strada regionale → nuovo raccordo d’ingresso → viale civico → Via del Mercato → collegamento ferroviario → salita → cresta delle Colline. La traccia centrale misura 2.337 m. L’auto ha percorso 2.392 m con le manovre.
- **Auto, variante.** Dallo svincolo nord, la dorsale occidentale raggiunge le Colline passando lungo il bordo di Downtown. Il tratto dalla banchina allo svincolo è comune al primo itinerario. La prova della variante dallo svincolo ha percorso 1.190 m.
- **A piedi.** Banchina → rampa → atrio pubblico → percorso sul lato dell’arteria occidentale → margine di Downtown → cammino di salita → cresta. La traccia misura 1.776 m. Il personaggio ha percorso circa 1.812 m.
- **Scorciatoie.** Dal margine ovest di Downtown verso gli isolati del Mercato e dalla cresta verso il Belvedere. Le due verifiche coprono rispettivamente circa 157 m e 89 m.
- **Soste civili.** Galleria del Mercato, Belvedere delle Terrazze e Atrio del Molo Ovest vengono registrati nel sistema civile esistente. La prova verifica continuità del suolo e spazio libero alle altezze del busto e delle gambe su ciascun percorso.

Il passaggio sui fronti aggiunge 44 lotti lungo le strade già percorribili, di cui 11 a Downtown, 22 nelle Colline e 11 al Porto. Il conteggio esclude gli interventi della fase precedente sui tre nuclei e i loro arredi.

## Prove ripetibili

```bash
godot --headless --path . --script res://tests/west_connections_test.gd --fixed-fps 60 -- --island-mobile
godot --headless --path . --script res://tests/unhinged_region_test.gd --fixed-fps 60 -- --island-mobile --empty
godot --headless --path . --script res://tests/prologue_test.gd --fixed-fps 60 -- --island-mobile
```

La prova ovest usa gli assi del comando di movimento, il personaggio normale e una delle 30 auto della flotta. Il personaggio e l’auto vengono posizionati all’inizio di ogni prova. Durante un tragitto avanzano con il controller e le collisioni di gioco. Gli NPC restano attivi nella prova ovest. Le prove sono eseguite su Godot Linux con il preset mobile.

La regressione regionale include guida nei due sensi fra valle e città costiera, salita e discesa della scala del Lido, attraversamenti sul canale, collegamento Downtown–Porto e animazioni di entrata e uscita dall’auto. Il test di prologo completa anche la fuga e la sequenza finale del treno.

## Catture

```bash
godot --path . --rendering-method gl_compatibility --resolution 1280x720 \
  --script res://tools/validation/review_west.gd -- --capture /tmp/foundry-west-capture
```

Le sette coppie usano le stesse coordinate assolute, direzioni, FOV e ora di gioco (11:15). Le camere delle Colline restano alla stessa quota assoluta anche nella versione precedente. Per la baseline si usa `b5a5fdc`, che differisce da `633121c` soltanto per il ripristino di sei modelli ferroviari Kenney troncati. L’importazione di quei file ripristinati permette a entrambi i checkout di avviare la scena.

## Nota visiva

Il confronto mostra il cambiamento più netto alla spina del Mercato e sull’altura, dove cambia anche il profilo del suolo. La banchina operativa conserva gru, nave e magazzini della base. Il nuovo atrio e le soglie pedonali rendono più leggibile il passaggio dal lato pubblico. Alcune facciate laterali e i piazzali di servizio restano essenziali nelle viste da terra.
