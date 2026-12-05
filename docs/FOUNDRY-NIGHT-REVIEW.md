# Foundry: revisione notturna, 4–5 dicembre 2026

Metodo: analisi del problema, modifica minima, verifica giocabile o riproducibile, seconda revisione, controllo dell’orario. Priorità all’esistente. Non rilasciare una build con test falliti; conservare la più recente che ha superato i controlli. Ore indicate in Italia.

| Finestra massima | Passata | Criteri |
| --- | --- | --- |
| fino alle 00:45 | Mappa | Accessi e carreggiate liberi, lotti con una funzione, viste prima/dopo dalla stessa camera |
| fino alle 01:45 | Animazione e combattimento | Piedi visibili a velocità bassa, appoggi e ripartenze, cambio direzione, salto durante corsa, continuità del controllo |
| fino alle 02:45 | Guida, camera e prologo | Pendii, telecamera entrando in auto, portiera bloccata, respawn con tocchi ancora attivi |
| fino alle 03:45 | Revisione incrociata | Percorso prologo → città → raccordi; recuperi dei comandi, collisioni, peso e fluidità da verificare separatamente |
| 03:45–04:30 se stabile | HUD | Reference visiva, leggibilità dei tasti in orizzontale, nessuna regressione delle aree touch |
| 04:30–05:00 | Ultimo collaudo | Test, SHA dell’IPA non firmata e problemi rimasti |

## Evidenze e punti da beta

- **Collegamenti ripetitivi tra quartieri.** La prima passata trovava solo tre piazzole su due strade: test fallito. Seconda passata: sette piazzole con accessi solidi e 24 istanze di asset, corsie testate libere. Visuale da rivedere sulle catture, non basta il numero di oggetti.
- **Camminata lenta e girata.** Confermati passo sostenuto, caviglia animata e ritorno della falcata dopo il piede piantato nella girata a 180°. Rivedere pendenze e continuità dello sprint dopo il salto.
- **Ripresa dopo morte nel prologo.** Un checkpoint ripetuto poteva conservare il dito assegnato al joystick se non cambiava modalità HUD. Test con due dita mantenute attraverso la morte e una nuova dopo il respawn.
- **Transizione dall’auto.** Una portiera bloccata mentre l’animazione è in corso poteva far finire l’uscita dall’altro lato. Verificare che il personaggio rientri invece del salto attraverso la carrozzeria. Verificare anche la fine dello zoom da sprint entrando.
- **Combattimento e guida.** Già coperti in CI movimento durante jab/pesante, piede d’appoggio a impatto, Focus, attacco interrotto, frenata su una discesa pavimentata e fuga del prologo. Ancora da osservare a schermo margini di contatto, colpo su pareti, camera su marciapiedi e reazione quando il nemico entra nella visuale.
- **Resa da gioco finito.** Da rivedere sui fotogrammi: omogeneità degli asset, texture ripetute, facciate laterali, continuità delle luci e leggibilità degli ingressi. Meglio rifinire zone già aperte prima di aggiungerne.
- **Prestazioni iPhone.** IPA misurabile e test Godot/macOS ripetibili; frame pacing, autonomia e resa su un iPhone fisico ancora non misurate.

## Seconda revisione

- Passata verificata: appoggio del tallone su pendenza laterale (45 fotogrammi di appoggio reale, nessun appoggio senza terreno) e 3 su 3 impatti simultanei udibili nel limite di sei voci.
- Ripresa del prologo, portiera ostruita, zoom residuo e 100 ripetizioni corsa-salto confermati nel collaudo.
- Lavoro sulle prestazioni senza cambiare l'aspetto: si separa il fondale statico della minimappa dai marcatori, così strade ed etichette non vengono ricostruite a ogni aggiornamento. Il test locale del motore registra 1 disegno statico nello stesso intervallo in cui i marcatori ne fanno 7, e un solo nuovo disegno statico al ridimensionamento.
- La presenza di terreno lungo un accesso non basta: la prova muove davvero il protagonista fino alla piazzola.
- La revisione del log ha scoperto che Godot poteva restituire codice zero su un test con errore di sintassi: la CI ora rifiuta esplicitamente gli errori GDScript. Corretto il test dei passi reali sulle piazzole, non contato come riuscito finché non stampa risultati.
- Riferimento tecnico esaminato: [geometria degli arredi licenziati](previews/island/night-prop-inspection.png). Non è uno screenshot del gioco. Le panchine, i contenitori e le recinzioni ricevono collisioni leggere; la pensilina aperta non viene tappata da una scatola invisibile.

- Riprodotto un taglio della telecamera attraverso il muro quando l'origine smussata parte già dentro la geometria. Nel test isolato la distanza risultava 4,115 m invece di 0,135 m; il recupero dell'ancora di camera ripristina 0,135 m. La verifica aggiuntiva viene eseguita solo vicino alle pareti o in caso di forte ritardo dell'ancora.
- Il prologo riconosce Rage e Focus già dimostrati nello stesso checkpoint, anche se il potere è terminato prima del suggerimento. Il test esaurisce davvero Rage prima della seconda ondata per controllare che non serva aspettare la ricarica a combattimento fermo.

- **Seconda lettura dei fotogrammi:** la sosta verso il deposito aveva vegetazione preesistente dentro l'inquadratura e sul bordo della piazzola. Il posizionamento ora considera anche la vegetazione già generata, senza cancellarla: controlla sia la superficie sia la corsia d'ingresso. Le aree di servizio hanno stalli più larghi, mentre le soste da picnic si riconoscono dai fermaruota in legno. Da rivedere con nuove catture a camera abbinata e col controllo delle sette soste percorribili.

- Le catture successive mostrano l'ingresso del deposito finalmente libero, ma la ricerca troppo ampia aveva collocato la sosta del bosco accanto a palazzi cittadini. La correzione limita la sosta alla zona boscosa e usa una piazzola più compatta. La prova d'accesso ora inizia dall'asfalto, non dal bordo della piazzola. Verificare entrambi con render e input reali.
- Sospensione dell'app: la prova riproduceva freno/joystick, rotazione della telecamera ed eventi di salto/entrata in auto rimasti in coda. La pulizia lascia funzionare i tocchi nuovi e conserva la preferenza dello sprint; i test Godot non sostituiscono una prova fisica su iPhone.

- **Impatto tra più rivali:** Godot troncava a 16 le zone rilevate nella stessa spazzata prima ancora di selezionare i contatti. Nella prova riproducibile, la stessa spazzata cattura ora 28 zone raggiungibili su 28, invece di 16. Il controllo addizionale gira solo quando il primo è pieno. L'ostacolo continua a bloccare i colpi dietro il muro, e l'apertura libera lascia colpire alla stessa distanza.

- **Respawn nel sandbox:** il ripristino del personaggio ora svuota gli input temporanei e annulla gli indici dei tocchi precedenti. Il collaudo attraversa una morte con il joystick ancora premuto, scarta gli input in coda e prova un nuovo dito senza aspettare il rilascio del primo.

- **Animazioni a confronto:** stessa arena, inquadratura e comandi nella versione di partenza e in quella notturna. Le immagini riguardano il passo lento, la girata, la transizione sulle quattro zampe, il salto e un colpo in movimento. Aggiunto anche uno stato numerico per distinguere una posa di passaggio da un difetto persistente; la cattura non è un test prestazioni iPhone.

- **Dopo la sconfitta:** fra l'ultimo colpo e il respawn il personaggio non può più accettare salto, movimento o artigli e annulla l'attacco in corso. Rimangono gravità e arresto naturale. Prova separata sul comportamento precedente e su quello corretto, con lo stesso scenario nell'arena.

- **Accesso all'auto:** una barriera sotto il vecchio raggio al petto poteva far attraversare un ostacolo durante la salita. Viene controllata anche la parte bassa del passaggio, lasciando passare un cordolo normale. Se la porta si ostruisce durante la salita, il personaggio torna sullo stesso lato; il collaudo mantiene il percorso e la guida dei 15 veicoli.

- **Inseguimento:** i pattugliatori condividono il punto su strada associato alla stessa ultima posizione. Un indice a blocchi salta i tratti che non possono contenere il punto più vicino, senza cambiare la scelta in caso di due punti equidistanti. Il test locale riproduce 1.800 ricerche identiche alla scansione completa: 52.091 confronti fra punti invece di 1.384.200. È una misura del lavoro di ricerca, non degli FPS iPhone.
- **Prologo giocato:** l'acquisizione nasce dalla prova touch già esistente e conserva cinque fotogrammi: risveglio, ritratto, campo largo nel bosco, inizio combattimento e fuga. Controllare che la scena sia leggibile nelle catture effettive.

- **Caduta prima del primo checkpoint:** il ritorno sulla terraferma non azzera il prologo. La prova simula la caduta in mare con il joystick ancora premuto, mantiene la foto da raccogliere e prosegue con un nuovo tocco fino alla fuga.

- **Guida: asfalto e sterrato.** Le verifiche a ogni aggiornamento ora saltano i tratti lontani, ma usano la stessa distanza reale dal bordo stradale ed esaminano le stesse piazze. Su 1.250 campioni di un tracciato di prova il risultato è identico (anche bordo esatto e lastricato), con 17.018 verifiche di segmento invece di 830.121. Il collaudo di tutti i veicoli e della discesa su asfalto resta attivo. Non è una misura FPS.

- **Cambio d'inquadratura al checkpoint:** tornando dalla fuga, l'inquadratura riparte dal nuovo personaggio senza conservare tremore, zoom o posizione dell'auto. Il rientro testato parte da una camera con braccio corto e scossa attiva; i normali passaggi a bordo restano smussati.

## Ultimo passaggio

- **Indicazioni del prologo:** l’imboscata chiede di resistere, senza indicare un’auto ancora inutilizzabile. «Raggiungi l’auto» e i marcatori arrivano insieme solo dopo l’ultimo scontro. Verificato giocando il percorso touch e ispezionando il fotogramma.
- **HUD mobile:** ritocco di contrasto, diciture più leggibili, indicatori di Rage e Focus riconoscibili anche a carica finita. Le posizioni dei tasti, le aree touch e la logica non cambiano. Il controllo dei font verifica anche Pesante, Sali/Scendi e Sprint, le diciture più strette.
- **Prima prova su iPhone:** avvia il prologo, raccogli la foto, muoviti durante un attacco e attiva Focus; poi prova a guidare in discesa, a frenare e a uscire dall’auto vicino a un ostacolo. Riprendi da pausa una volta. Installazione, fluidità e temperatura sul dispositivo sono da misurare fisicamente.
- **Rifiniture candidate per la prossima passata:** ridurre la ripetizione delle facciate più visibili, rivedere i dettagli cartografici ai diversi ingrandimenti e ottimizzare sulla base di misure su iPhone, senza tagliare contenuti alla cieca.
- **Leggibilità minimappa:** le etichette dei quartieri si spostano quando si sovrappongono, senza togliere luoghi o cambiare i marcatori. Il riposizionamento e il fondo leggibile sono statici; nessun costo per ogni aggiornamento della posizione del giocatore.
