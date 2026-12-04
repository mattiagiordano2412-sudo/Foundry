# UNHINGED v5 | Densità e percorsi

La scena principale apre la versione più densa dell’isola v5. In questa revisione il contorno, le dimensioni, la dislocazione dei quartieri e la rete stradale principale conservano le coordinate della build di partenza. I lotti sono occupati da fronti commerciali, abitazioni, servizi, piccoli giardini e fasce alberate. Sono stati aggiunti raccordi pedonali locali e una terrazza al lido.

Le misure sono ottenute nella scena di Godot. Le mezzerie registrate restano a 31,352 km. L’area percorribile stimata su reticolo da 8 m è di circa 8,0 km². L’inventario precedente contava 464 edifici. La prova finale con il preset mobile ne registra 940, con 963 gruppi di dettagli. L’inventario conta le unità logiche registrate nella scena.

## Confronto delle inquadrature

| Scena | Intervento verificato nelle catture | Differenza residua |
| --- | --- | --- |
| Piazza | Vasche ciano a destra, banca in pietra a sinistra, torri, fioriere, palme, panchine e stendardi | Il lato civico ha una fronte più larga e la pavimentazione è più chiara della reference. |
| Vicolo | Due facciate in mattone, portoni, tubazioni, cassonetti, varchi e furgone bianco | Scritte e rilievi delle facciate sono più semplici. La profondità della strada fa apparire il furgone più piccolo. |
| Porto | Magazzino numerato a sinistra, gru arancione a destra, container su più livelli e piazzale retrostante | La prua è meno dominante e il profilo dei depositi più basso. |
| Hangar e radar | Hangar grigi, piazzale striato, strutture di servizio e unica cupola sferica in quota | L’altezza percepita della torre è minore. |
| Ponte e cascata | Sentiero in diagonale, albero e cartello in primo piano, parapetto di legno e cascata in campo | Nel fondale gli alberi sono più radi della reference. |
| Discesa al lido | Gradini, balaustre, palme, zone ombrelloni e faro visibile lungo la costa | Il faro rimane più piccolo e la baia meno racchiusa dai rilievi. |

La composizione si basa sulle sei immagini originali e sulla mappa aerea v5. L’aerea evidenzia ancora più discontinuità tra alcuni gruppi edificati rispetto alla concept map.

## Asset e verifiche

Entrambi i kit Quaternius e il kit industriale Kenney sono integrati. Gli asset sono normalizzati per ingombro, accostati alla palette della scena e disegnati per gruppi di istanze. Sono riportati i [crediti e le licenze](../assets/island_packs/SOURCES.md). Le copie dei due pacchetti Poly Molly non erano accessibili dal Cloud. Il terminal e l’aerodromo riusano anche modelli e geometrie del progetto.

Il test con preset mobile ha verificato la guida dal downtown al porto, dal raccordo del lido all’accesso dell’aerodromo e tra valle e costa nelle due direzioni. Ha verificato inoltre i 15 veicoli, le transizioni di salita e discesa, il passaggio a piedi nella piazza e nel vicolo, la scala del lido e i ponti del bosco. Durante la verifica si sono risolti due punti di arresto del veicolo sulla strada dell’aerodromo, rimuovendo un bordo di collisione superfluo e livellando il bordo della pista.

Il benchmark con preset mobile su Linux usa llvmpipe e rimane sopra il budget di 33,3 ms per frame. Il p95 delle quattro viste misurate è compreso fra circa 69 e 123 ms. La prova non misura un iPhone. Il PCK esportato è stato avviato fuori dal repository con Godot 4.7.2 su Linux. Il pacchetto distribuito contiene il runtime ufficiale per Windows x64 e il PCK.

## Comandi

```bash
godot --path .
godot --headless --path . --fixed-fps 60 --script tests/unhinged_region_test.gd -- --island-mobile
godot --headless --path . --script tools/validation/measure_unhinged_area.gd
godot --path . --rendering-method gl_compatibility --audio-driver Dummy --script tools/validation/review_unhinged_density.gd -- /cartella/assoluta/catture
```
