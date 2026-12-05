# Revisione build 33: fuga, isolati e pedoni

## Perché il prologo si svuotava
La pattuglia del primo prologo poteva allontanarsi dalla superficie stradale e la ricerca poteva perdere il giocatore in modo definitivo, molto prima dello scalo. I blocchi visivi non comunicavano la presenza della Task Force. Ora la pressione comincia a piedi, esistono agenti visibili presso i posti di blocco e la pattuglia segue il dislivello della pista. Lo scalo resta un punto in cui fermare la macchina e scendere normalmente. Il treno conserva la presa animata, con il protagonista che gira testa e busto verso il marciapiede che si lascia alle spalle. Pulsazione sonora originale, composta per il gioco; sorgente riproducibile in `tools/audio/prologue_pulse.py`.

## Perché i quartieri sembravano vuoti o identici
Prima i residenti di ciascun quartiere venivano instradati sullo stesso tratto molto corto. La regola che evitava la comparsa in vista poteva lasciare vuota un’altra strada anche a distanza ravvicinata. La nuova consegna sceglie marciapiedi, sentieri e più isolati vicini; verifica l’appoggio e separa le quote di partenza. Mantiene i 400 residenti persistenti e il limite mobile di 16 corpi attivi.

Le facciate generiche riusavano principalmente volumi rettangolari e numeri di stile. Il nuovo sistema mantiene gli stessi lotti e assi stradali, ma distribuisce otto linguaggi architettonici, con altezza e volume riconoscibili e dettagli legati a uso e zona. La Hood ha cinque silhouette di copertura legate ai suoi edifici reali; le riparazioni dei marciapiedi saltano gli incroci anziché galleggiarvi. Le tre sedute della Piazza delle Maree sono in nicchie laterali, con un inlay attorno alla fontana e senza aggiungere ostacoli sul percorso principale.

## Verifiche
Vedere i replay di prologo, NPC, architettura e continuità del mondo. Le immagini comparative usano la geometria della scena in Godot con un renderer offline, non un iPhone fisico. Fluidezza, volume percepito e senso di pressione vanno ancora verificati sul dispositivo del giocatore.
