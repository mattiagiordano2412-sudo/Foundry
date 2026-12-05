# Revisione della mappa dal livello giocatore (5 dicembre)
Base: build 35, meteo e prologo conservati. Ramo di lavoro: codex/foundry-street-polish.
Criterio: un isolato deve distinguersi per uso, forma, materiali e connessioni pedonali; più oggetti da soli non sono un miglioramento. Vice City Stories come metro di densità e leggibilità, niente asset copiati.
Foto iPhone IMG_3241–3244: spiaggia piatta con percorso bianco che finisce a taglio; cubo rosa con solette nude e retro cieco; casa moderna in pendenza senza ingresso leggibile e tetto che si legge come ali staccate; lago con sagoma blu troppo regolare, conifere e vegetazione irregolari a terra. Non assumere che tutto sia un errore dello shader: le foto sono prova sul dispositivo, le cause vanno riprodotte.
Ordine: (1) riva reale e geometria, (2) ingressi e facciate in tutte le direzioni, (3) percorsi e identità locale oltre i punti delle foto, (4) confronto da terra, conservazione delle rotte e test del pacchetto.
## Checklist per i passaggi successivi
- Lido: leggere uscita dai marciapiedi, varchi e accessi alla sabbia; controllare anche hotel da dietro, camminamenti, servizi.
- Foresta: separare fondali e specchi d'acqua, specie e quote, controllare salita, frana e ritagli pendenza, margini del ponte.
- Colline/Piccola Città: porte o accessi rivolti a un cammino, basi adattate alla quota, varietà dei tetti, scale e muretti agganciati.
- Downtown/Porto/Marina/Hood/Pine Creek/Deposito/Studi/Aerodromo: catture da strada in punti ordinari, non solo landmark; annotare ingressi, suolo, silhouette, uso, ripetizioni, transizioni e collisioni. 
- Mantieni spazi per NPC, auto e prologo; rispetta le dimensioni e i costi della build mobile; non dichiarare giocato su iPhone un confronto renderizzato sul computer.

## Passaggio 1, build 36
- Il difetto blu in Foresta era geometria: i vecchi ellissi dell'acqua penetravano la valle. Due bacini raccordati alla stessa triangolazione del terreno, con bordo e profondità fisici; il test misura la loro superficie e confronta ogni vertice.
- Lido: pavimentazione meno bianca e stretta, 15 accessi dalla passeggiata alla sabbia, due pergolati, docce, dune e materiali meno ripetitivi. La foto del retro rosa è riproducibile guardando verso nord da (-162, -914): sei edifici Art déco hanno ora quattro lati leggibili, con zoccoli e balconi abbinati alle aperture.
- 190 case delle Colline: falde collegate, variazione di silhouette, finestre laterali e posteriori, basamenti su quote reali e percorsi d'ingresso stretti. Usare l'audit dei passaggi, non contare semplicemente le mesh. Tutta la distribuzione architettonica precedente resta.
- 120 piccole aree a margine della passeggiata, 12 per ciascuna delle 10 zone del sistema stradale. Funzioni diverse in base al contesto (bacheche, panchine/fontanelle, carico e cassette, armadi ferroviari e di servizio). I passaggi non occupano le corsie. Nuovi margini degli Studi e gruppi di sassi e vegetazione lungo i laghi.
- Primo giro a terra: facciata rosa e lastra d'acqua cambiano nettamente; non tutte le camere delle strade più larghe mostrano di più. Le Colline hanno ancora grandi triangoli inutilizzati tra rampe/curve, il Porto ha grandi facce di servizio neutre nel primo giro, gli Studi molti piazzali stradali senza bordo leggibile e il Deposito lunghi marciapiedi senza rapporto con gli ingressi. I vuoti volutamente mantenuti (campagna, piazzali logistici attivi) non sono equivalenti alle strade commerciali.
- La scansione ripetibile del test street_finish contiene 2.152 lati campionati e 969 candidati iniziali (mancanza a distanza utile di edificio/arredo/paesaggio registrato). Sono tracce per il controllo in scena, non 969 bug confermati. I dati includono posizione, strada, direzione e distretto. Ripetere dopo ogni passaggio; non usare un punteggio numerico per coprire i difetti visivi.
- Priorità prossima: attraversamenti reali alle giunzioni dei marciapiedi; transizioni parcheggio/ingresso/retro; porte, numeri e segnaletica funzionale alle cause; rivedere la vicinanza delle tre zone presso Colline (-1214, 689), Porto (-1431, -778), Deposito (-534,476), Studi (223,677). Aggiungere una sezione per Hood e Pine Creek (scene integrate, non girate nel primo set di camere).
- Il render di confronto usa geometria e trasformazioni effettive della scena in Godot ed è passato a una cattura offline per la grafica; non equivale al test del renderer completo sul telefono.

Secondo controllo a camera fissa prima di consegnare: rimossi i tronchi che nella nuova riva risultavano immersi, anche quando venivano dal bosco generale. Spostata da davanti alla porta la panchina sul retro dei blocchi del Lido. Sul pendio a valle dei laghi, inserite chiazze di pietrisco senza invadere il sentiero o il ponte.

## Passaggio strutturale
Il giocatore ha chiarito che la mappa è ancora lontanissima dal livello finale. La revisione diventa una revisione di struttura e sequenze, non l'aggiunta di una nuova mano di arredo. Primo checkpoint: [Hood e Pine Creek](FOUNDRY-COUNTY-REWORK.md). Si prosegue nel resto della giornata senza chiedere al giocatore di installare una nuova IPA a ogni ritocco.

Per il giro successivo vedere [forma dei quartieri e dettagli](FOUNDRY-MAP-LANGUAGE.md).
