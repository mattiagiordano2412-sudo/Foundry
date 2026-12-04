# UNHINGED · Isola

Checkout `/workspace/Foundry`, ramo di lavoro `codex/unhinged-island`, base `6e4fea9` da `origin/codex/drivable-vehicles`. Il ramo iniziale `ios-build` contiene la sandbox precedente senza mezzi. La flotta, il controller e le scene Pine Creek/Hood provengono dal ramo con i mezzi.

Il brief mappa originale e il più recente hanno lo stesso SHA-256. I riferimenti letti in chat includono la concept map e sei viste ambientali. La concept map stabilisce l'orientamento, mentre le distanze verranno compresse per la guida. Il proxy ha restituito 403 per le pagine Kenney e Quaternius. Nessuna risorsa esterna importata.

Primo blocco in corso. Costruire costa, circuito, collegamenti e piattaforme, poi riprendere le stesse inquadrature dalla strada nelle fasi successive.

## Traguardi intermedi

- Scena `scenes/island/unhinged.tscn`, avvio predefinito dal progetto, con i distretti costruiti in `scripts/island/`. Il menu Pausa consente di tornare a Pine Creek/Hood. `scripts/vehicles/fleet.gd` e `road_surface.gd` riusano lo stesso montaggio della flotta su coordinate e superfici dell'isola.
- Passate Godot Compatibility su display X11 virtuale, con viste a circa 1,7 m e pianta dall'alto. Serie intermedie in `build/cloud/island-blockout`, `island-assembly` e `island-refinement`. Nel blockout il porto era coperto dai container, le superfici della piazza e del lido erano sovraesposte, il cartello copriva l'inquadratura della foresta. Nell'assemblaggio la rete copriva l'ingresso degli hangar. Container e recinzione sono stati arretrati, cartello spostato, luce e cielo corretti e colline alberate aggiunte.
- Il test usa la coupé del catalogo, entra con il comando veicolo, guida il circuito e scende dopo la frenata. Al primo giro la geometria all'imbocco delle scale impediva il passaggio. Con il raccordo rivisto sono passati salita, discesa, ponte e marciapiede.
- Prossimo blocco. Rifinire il gradino visibile e il litorale, migliorare gli scorci su gru, piazza, graffiti e hangar. Ripetere catture, prove a piedi e prova di guida con diramazioni prima della consegna.

## Consegna della prima mappa

- Base Git `6e4fea9`, con modifiche locali sul ramo `codex/unhinged-island`. File di scena e logica nuova in `scenes/island/` e `scripts/island/`, shader in `assets/island_*.gdshader`. I test sono in `tests/unhinged_map_test.gd` e la cattura ripetibile in `tools/validation/review_unhinged.gd`. `project.godot` apre l'isola con F5. `README.md`, `docs/isola.md` e `docs/crediti-isola.md` documentano avvio, percorso e provenienza. La scena precedente rimane raggiungibile da Pausa.
- Confronto finale a quota pedonale. Porto con seconda vista ravvicinata della nave e del bordo piastrellato, perché la prima vista descrive il piazzale. Foresta con conifere su più quinte, massi e cascata a strisce animate, con un ponte più lungo della reference. Centro con banca più bassa delle torri, fontana, fioriere e fughe nel pavimento. Officine con mattoni a tono variato, segnaletica a terra, rete, graffiti originali e furgone. Lido con profilo visibile dei gradini, palme, ombrelloni, barca e faro. Aerodromo con varco in primo piano e hangar distinti, più torre, radar e aereo da carico. Deposito Sud e Piccola Città hanno viste dedicate. Scala e densità di dettaglio sono quelle di una prima mappa compatta.
- Catture finali in `docs/previews/island/`. Il test di mappa ha completato 10 verifiche. L’ingresso tramite comando veicolo ha avviato il giro con la coupé, che ha completato il giro costiero in 6.955 tick di fisica. Ha poi percorso i raccordi interni fino a Piccola Città in 2.442 tick, frenato e permesso l'uscita. Il personaggio ha percorso le scale nei due sensi, il ponte e il marciapiede. Passati anche il test della flotta precedente (137 voci PASS) e il percorso di ritorno a Pine Creek/Hood (11 voci PASS).
- Prossimo blocco di mappa. Confermare le posizioni di motel e ferrovia rispetto alla topografia e provare i profili di rendering su dispositivo mobile. La proprietà narrativa della base militare e il percorso IA su scala isola restano aperti.

## Revisione guidata dalle reference

Le catture della prima consegna sono archiviate in `build/cloud/review-reference-pass/prima`. Il confronto ha evidenziato una banchina troppo larga, un ponte sproporzionato, una piazza priva di asse stradale nella vista principale, officine senza un vero varco in primo piano, una spiaggia con fondale troppo aperto e un aerodromo piatto. La concept map richiede anche più continuità fra i gruppi di edifici e la vegetazione.

Prima ricattura in `01-terreno`: confermata la scala più corta del ponte e una parete alta dietro l'acqua. Cartello troppo grande a sinistra, forestazione insufficiente sulla riva opposta. Al lido i gradini erano leggibili, ma il promontorio risultava tagliato a destra e la passeggiata spariva dal campo. Correzioni salvate su sagoma della baia, fronde, palme, passeggiata e cartello.

Seconda ricattura in `02-quartieri`: la strada in città crea la profondità voluta, ma l'auto in primo piano copriva la fontana; la gru del porto toccava il bordo mentre il magazzino era quasi fuori quadro. La camera delle officine cadeva nella parete del capannone e il piazzale dell'aerodromo aveva ancora poca profondità interna. Correzioni salvate su collocazione auto, banchina, posizione camera, retro degli hangar e densità degli isolati. L'intero test di percorrenza è passato nella seconda iterazione. Prossimo punto: ricatturare e ricontrollare le correzioni, poi rieseguire la guida e i percorsi a piedi.

## Consegna della revisione

- Ricatture in `04-rifinitura`, `05-consegna` e `finale`. La quarta serie ha chiarito la linea d’orizzonte della baia e la visibilità del faro. La quinta ha confermato i due hangar, il ritorno della guardiola in primo piano e la leggibilità dei graffiti. Nella serie finale il furgone è visibile dal varco e la passeggiata ha una vista dedicata. Le 13 immagini finali sono in `docs/previews/island/`. Il confronto per zona e gli scarti residui sono descritti in `docs/confronto-isola.md`.
- `port_access()` e `port_ramp_section()` collegano le quote del molo alla strada. Una prima versione del raccordo intercettava la carreggiata. La rampa a due pendenze scende sotto il piano stradale prima del circuito. Riprovata con il furgone in uscita e in ingresso. Il test finale ha 13 controlli riusciti. Test flotta Pine Creek/Hood con 137 voci PASS e test percorso Hood con 11 voci PASS.
- La concept map resta il riferimento per una futura espansione degli isolati, delle alture a est e della densità di dettaglio. Le posizioni di motel e ferrovia restano provvisorie. La configurazione mobile resta da misurare su dispositivo.

## Build 19 · Prestazioni, corsa e veicoli

L’isola usa un profilo mobile a 30 FPS con scala 3D 0,76, ombre più vicine, un solo passaggio direzionale, LOD anticipato e acqua semplificata. I gruppi di geometria sono divisi per quartiere per consentire il culling. La navigazione dell’isola viene cotta in parallelo al gioco. Per avviare lo stesso profilo su desktop, aggiungere `-- --island-mobile`.

Confronto a 1280 × 720, rendering software Mesa llvmpipe. I valori sono mediana del tempo di rendering per fotogramma, senza limite FPS per la misurazione.

| Vista | Build 18 | Build 19 con profilo mobile |
| --- | ---: | ---: |
| Centro | 718 ms | 110 ms |
| Porto | 465 ms | 77 ms |
| Foresta | 363 ms | 66 ms |

Le misure sono della macchina Linux. Il frame pacing e il consumo su iPhone richiedono un test su dispositivo.

Integrata la locomozione dal riferimento `pine-creek-rage-focus`, commit `1fca893`, conservando l’isola come scena iniziale. Il test di locomozione verifica le partenze interrotte, la ripresa della corsa, il cambio di direzione e l’alternanza dei due balzi ferali. La flotta usa una transizione procedurale con posa, rotazione e appoggi per la salita e la discesa. I modelli attuali hanno portiere statiche. I test su isola, locomozione e flotta hanno rispettivamente 15, 20 e 137 voci PASS; sono passate anche le regressioni su Hood, Pine Creek, combattimento, salto in sprint e ondate.
