# UNHINGED | Regione v5

La scena principale apre la regione v5. Il personaggio parte in centro, vicino a un veicolo guidabile. Il tasto **E** e il comando touch avviano le transizioni di salita e discesa. I percorsi stradali collegano il centro, il porto, il lido, l’aerodromo, la collina, il canale, il borgo e la marina. La mappa compatta è disponibile con il parametro `--island-legacy`.

## Scala e movimento

| Misura | Build 5dcc1bd | Regione v5 |
| --- | ---: | ---: |
| Terreno connesso campionato | 0,096 km² | 8,110 km² |
| Somma delle mezzerie stradali registrate | 2,232 km | 31,352 km |
| Percorsi pedonali dedicati registrati | Inventario incompleto | 13,269 km |
| Velocità nella prova di corsa bipede | 6,10 m/s | 6,10 m/s |
| Escursione avanti e indietro della mano destra | 32,2 cm | 34,2 cm |
| Componente laterale massima dell’asse verticale del petto | 0,078 | 0,062 |

L’area è una stima su reticolo da 8 m. Un raycast verifica il suolo, rispetto al livello dell’acqua. La misura segue celle adiacenti dallo spawn e scarta salti maggiori del grado 0,47 fra celle. Il risultato dipende dalla risoluzione e sottostima o sovrastima passaggi stretti e bordi. Le lunghezze seguono le mezzerie registrate. Il test di guida esercita il downtown e il collegamento valle–costa nelle due direzioni. Passano anche la discesa e risalita del lido e l’attraversamento del ponte del lago con le sue rampe in entrambi i sensi.

La nuova corsa è integrata nel GLB del personaggio caricato in gioco. Gli interventi riguardano il ciclo di corsa, lo sprint bipede e le transizioni che li usano. Il test del personaggio ha ritrovato gli stessi tre errori del puntamento ravvicinato già presenti in 5dcc1bd. Anche il test intensivo di salto in sprint ferale interrompe la prima ripetizione allo stesso punto in entrambe le versioni. Le verifiche di aggancio della corsa, arresto, cambi di input e appoggio delle mani nello sprint a quattro appoggi passano.

L’inventario regionale registra edifici, dettagli, arredi, strutture e gruppi di paesaggio. La build compatta manca di un inventario equivalente per categoria. Il conteggio regionale registra 464 edifici, 489 gruppi di dettagli, 211 gruppi di arredi, 34 strutture e 656 gruppi paesaggistici. Il confronto quantitativo di elementi e dettagli resta aperto.

## Revisione visiva

| Inquadratura | Cosa si legge in Godot | Differenza dalla reference |
| --- | --- | --- |
| Isola dall’alto | Due skyline separati, baia a nord, aeroporto, rilievi a nord-est e canale verso sud | La v5 illustrata ha più isolati di raccordo e una costa con rientranze più marcate. Il gioco ha ancora fasce aperte fra i quartieri. |
| Porto | Gru arancione, magazzini numerati e nave, con accesso alla seconda banchina | Le strutture occupano una quota minore della vista aerea. |
| Downtown | Torri in vetro di altezze diverse, banca bassa e piazza con fontana | Dalla corsia la fontana copre meno campo che nella reference da strada. |
| Collina | Osservatorio, strade in pendenza, case basse e campo da basket | La collina della tavola ha più terrazze abitate e più verde lungo le strade. |
| Lido | Schiuma, ombrelloni, scalinata e faro | Nella reference i negozi, le palme e la balaustra incorniciano maggiormente la discesa. |
| Città costiera | Balconi e fronti arrotondati, fasce Art Déco, pontili e svago sul lungomare | La reference mostra un tessuto più compatto e più vicino ai pontili. |
| Valle | Stadio, capannoni degli studi, stazione e attraversamenti del canale | Il canale è più regolare e le strutture hanno facciate più semplici. |
| Bosco | Due bacini, cascata, ponte, sentieri e cime con speroni rocciosi | Mancano la densità del sottobosco e il primo piano più chiuso della reference. |
| Aerodromo | Hangar, radar, velivolo statico e pista | La rampa e le facciate di servizio sono più essenziali. |
| Foce | Rive basse, passerella e vegetazione umida | La foce è un primo allestimento, con meno diramazioni e pontili della tavola. |

Il profilo mobile conserva la scala di rendering ridotta e le ombre a corto raggio. Usa facciate a shader con instancing, conifere semplificate e distanza visiva ridotta. Il benchmark locale usa llvmpipe con rendering in software, il preset mobile e viste fisse. Il frame time p95 varia fra 67,4 ms in centro e 94,5 ms sulla costa. L’avvio ha richiesto circa 5,4 s e la memoria statica Godot al termine dell’avvio era 342 MiB. La mappa compatta richiedeva circa 1,2 s e 96 MiB nello stesso ambiente. La verifica del budget di 33,3 ms e dei picchi durante un intero giro su iPhone resta aperta. La navigazione IA è limitata al settore urbano di partenza. I settori grafici sono separati per la visibilità e vengono generati all’avvio.

## Riproduzione

```bash
godot --path .
godot --headless --path . --fixed-fps 60 --script tests/unhinged_region_test.gd
godot --headless --path . --script tools/validation/measure_unhinged_area.gd
godot --headless --path . --script tools/validation/measure_unhinged_area.gd -- --island-legacy
godot --path . --rendering-method gl_compatibility --audio-driver Dummy --script tools/validation/review_unhinged.gd -- --capture /percorso/assoluto
godot --path . --rendering-method gl_compatibility --audio-driver Dummy --script tools/validation/benchmark_unhinged.gd -- --island-mobile
```

I test registrano i risultati e salvano un inventario JSON nella cartella dati del gioco. Le prove visive richiedono un display.
