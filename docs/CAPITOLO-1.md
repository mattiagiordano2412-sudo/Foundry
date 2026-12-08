# Capitolo 1

Base completa `origin/codex/unhinged-shop-robbery` · `8bbe8334356beeb7f717b1eacdbac82b31f3ea77`.
Ramo `codex/unhinged-chapter-one`. Progetto Godot `/workspace/Unhinged-Chapter-One/project.godot`.
La versione del progetto è 0.9.38. Il checkpoint IPA 130 contiene quattro sorgenti animazione e un runtime esportato. Il lavoro di animazione è conservato sul suo ramo.

## Checkpoint di partenza

Prologo, caricatore, salvataggio dello sblocco, HUD Cemento Vivo e rapina al Mercato del Ponte sono presenti nel checkout. Il motel e le basi devono essere collegati a luoghi esistenti della regione. La rapina del Mercato è l’incontro giocabile già implementato. La base offre un distributore come elemento della mappa, senza una seconda scena di rapina dedicata.

Verifica Godot del capitolo da eseguire. Prossimo passaggio: collegare l’arrivo e la progressione nella scena dell’isola, poi provare gli accessi e salvare il percorso comune prima dei bivi.

## Arrivo e motel

Il caricatore della storia attiva il capitolo nell’isola sbloccata. La ripresa avviene sulla piattaforma merci esistente, accanto al vagone. Il percorso a piedi fino al parcheggio salva l’arrivo. La missione individua l’insegna Oasis Motel più vicina allo scalo e mostra la foto nella scena dello scambio di persona. La modalità pratica della rapina resta separata.

Godot ha importato i sorgenti. Replay dell’arrivo in corso. Il checkpoint termina all’uscita dalla gag del motel. Prossimo passaggio: collegare il furgone, il cartellone e il segnale di risoluzione della rapina.

## Punto di ripresa: molo, motel e avvio del furgone

Il personaggio del motel viene configurato prima di entrare nell'albero della scena; evita l'errore del suo rig non ancora inizializzato. Il furgone Task Force ora appare su una strada esistente fuori dall'Oasis Motel, parte quando il giocatore si avvicina e viene tracciato dalla minimappa. La prima tratta usa il manto stradale rilevato con raycast, un collider e un punto di presa sul tetto. Non fa avanzare il capitolo da solo: la salita, il combattimento sul furgone, lo schianto, il cartellone e le scene successive sono ancora da collegare.

Due prove in Godot coprono l'arrivo e il movimento iniziale del furgone nella scena reale, e la lettura/scrittura dei salvataggi per entrambi i valori di fazione. Il test di salvataggio non implica che i due rami siano già giocabili. Eseguire i test con XDG_DATA_HOME isolata, per non usare il salvataggio personale:

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path . --script res://tests/chapter_one_arrival_test.gd -- --empty
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path . --script res://tests/chapter_one_save_test.gd
```

Per l'IPA finale non sovrascrivere il mondo della build 130 con quello della 86: la build 130 espone una rapina a Pine Fuel con intro cinematica, mentre questo checkout ospita la prova al Mercato del Ponte. Collegare la progressione usando l'incontro già installato nel mondo di destinazione.

## Ponte narrativo della rapina e mappa della build 130

La macchina a stati ora è pronta per attivare la rapina dopo il futuro cartellone. Il capitolo apre il negozio solo con il giocatore a piedi davanti all'ingresso; poi restituisce il controllo all'incontro esistente (intro, comandi contestuali, QTE, reazioni). Entrambi gli esiti salvano il rientro e permettono di raggiungere l'offerta di Swan al motel. Il test di collegamento parte volutamente dal checkpoint ROBBERY, perché il tratto sul tetto del furgone, lo schianto e il cartellone non sono ancora implementati.

Sul pacchetto della build 130, la mappa Archipelago non contiene l'Oasis del checkout precedente: il piccolo sito Oasis è quindi un'aggiunta circoscritta presso lo scalo merci, con marciapiede, segnaletica e parcheggio. Il controller accetta un marker d'arrivo già piazzato e un punto del motel definito dal mondo. In questa versione la rapina installata è Pine Fuel, non il mercato. Non sostituire i sistemi del mondo della 130 con quelli della 86.

I test simulano posizioni e ingressi missione e controllano le risposte vere dei nodi Godot. Non sono un playtest umano o un test su iPhone.

## Bivio e la prima notizia su Joanne

Il ritorno al motel apre due incontri separati: prima Rod Swan, poi il reclutatore di Duke. La scelta, anche touch, usa Cemento Vivo e può essere chiusa senza decidere. Entrambe le fazioni offrono una base e protezione dalla Task Force; la scelta è persistente. I marker interni usano i pavimenti reali della base di Duke e del magazzino di Swan in Archipelago. Il protagonista mostra la foto, la fazione indaga e risponde in modo distinto per ciascuna strada: Joanne è in vacanza. Il capitolo restituisce il controllo alle attività libere.

Il test `tests/chapter_one_factions_test.gd` richiede il pacchetto Archipelago con entrambi i luoghi ed entra dal checkpoint SWAN. Non è sostitutivo di una prova dell'intero episodio. Il checkout editor precedente non contiene queste due basi e non va usato per dichiararle mancanti nella 130. Il riferimento al video è per ora testuale: la sequenza filmata e la differenziazione della regia delle offerte richiedono ancora lavoro. Il blocco principale resta il tratto sul furgone, lo schianto, il cartellone e il collegamento naturale alla rapina.

## Cartellone MaxiCorp

Il cartellone usa la stessa foto di Joanne del prologo. `mark_task_force_crash(inspection_position)` è l'aggancio per la sequenza del furgone, da chiamare soltanto a collisione e azione sul tetto completate. Salva il punto di osservazione, rende il cartellone riconoscibile anche da ricarica e richiede al giocatore di confrontarlo con la foto. Solo a quel punto si sblocca il negozio. Il test copre la separazione fra schianto, rivelazione e rapina, non ancora il combattimento sul furgone.

## Ritocchi prima del passaggio a Codex

Il furgone attende che finisca lo scambio di persona al motel. Foto e sottotitoli si nascondono insieme quando si apre la pausa, tornano se la battuta è ancora attiva e vengono rimossi allo scadere. Ricaricando il salvataggio dopo l'intervento a Pine Fuel, rimangono il punto di rientro e il richiamo del motel. Allontanarsi mentre si ascolta un'offerta o si chiede di Joanne non chiude di nascosto la scena; il dialogo si può riprendere. Al termine non rimane un segnaposto della storia sulla minimappa.

## Ripresa dopo una sconfitta

Il reset normale dell'isola rimuove il furgone consumato e fa ripartire l'incontro dal motel senza duplicazioni. Aprendo Pine Fuel si salva subito l'ingresso: se si perde o si ricarica, non si ripercorre la strada dal cartellone. Il reset si appoggia alla chiusura nativa della rapina per liberare telecamera e comandi, e conserva soltanto una risoluzione già ottenuta. Il test copre respawn, nuova attivazione del furgone e due partenze di Pine Fuel nello stesso salvataggio.

## Comandi touch del bivio

La scheda di scelta ora gestisce pressioni e rilasci touch direttamente, perché la build non emula il mouse a partire dal tocco. Un trascinamento fuori dal pulsante annulla la scelta, una scheda nascosta non intercetta input, e mouse/tastiera mantengono il comportamento nativo. Il test inietta veri eventi ScreenTouch di Godot per entrambi i pulsanti e per l'annullamento.

Il salvataggio del capitolo ora include anche l'orientamento. Le vecchie partite senza questa informazione conservano l'inquadratura prevista dalla scena. Il punto di ripresa di Pine Fuel orienta il personaggio verso l'ingresso, non verso la strada appena percorsa.

## Prova separata e verifica della corsia

La prova facoltativa di Pine Fuel resta libera dal capitolo anche se viene aperta nel mondo del salvataggio: il capitolo non si prende i comandi e un successo nella prova non avanza il salvataggio. Si può avviare poi l'intervento della storia normalmente. La corsia già predisposta del furgone, circa 63,5 m sul pacchetto Archipelago, ha superato 65 campioni di ingombro di fiancate e altezza tetto: questa misura verifica gli ostacoli statici, non l'aggancio o il combattimento.

## Tratto del furgone · ramo Codex

Base Dex `e4bd595da153ded525ff76f4b78ade72f1e2ec57`, tree `fccf075f7833c00e06355ec5169108abe248b0ff`. Il ramo `codex/chapter-one-van` conserva il checkpoint `6fb8c46` del predellino e dell’appoggio sul tetto. La salita usa il salto normale e richiede tre tick di appoggio sulla piattaforma nativa. L’interazione vicino al retro rallenta il furgone.

Il checkpoint seguente collega un agente Task Force, la ripresa dopo una caduta e il cartellone. Il furgone si avvicina al cartellone quando l’agente è neutralizzato. L’urto salva il punto di osservazione accanto alla corsia. Il confronto con la foto mantiene il passaggio già previsto verso Pine Fuel. Nel checkout editor l’incontro presente è quello del Mercato del Ponte.

Il replay `tests/chapter_one_van_replay.gd` apre un salvataggio prima dell’interazione al motel e usa movimento, salto, attacco e interazione per i passaggi successivi. Avviarlo con `XDG_DATA_HOME` isolata e `-- --island-mobile --empty`; aggiungere `--touch` per gli eventi touch e `--motel=x,y,z` per il salvataggio iniziale nel pacchetto Archipelago. La prova editor è in corso. Il prossimo passaggio è verificare l’intera sequenza con input e ricarica sull’overlay Archipelago di Dex.

La prova isolata del seguito usa il personaggio e lo spawner normali di Godot. Ha raggiunto l’appoggio sul tetto con salto e movimento, neutralizzato l’agente con gli attacchi normali e raggiunto l’urto. È servita a correggere il gradino sul bordo del tetto e la caduta prematura dell’agente. La verifica nella scena editor resta distinta. Il riavvio a schianto salvato ricostruisce l’orientamento del cartellone dal salvataggio.

Il replay touch nell’editor ha raggiunto il tetto, abbandonato la presa, verificato la rimozione dell’agente e ripetuto l’aggancio. La prova isolata completa anche il combattimento e l’urto. La prova sul percorso editor ha poi perso l’appoggio durante il combattimento. La correzione distingue il controllo stretto della salita dal rilevamento durante la corsa sul tetto. Il replay esteso è in corso con `--touch --retry --reload`. Il PCK 130 originale disponibile in questa sessione precede l’overlay Archipelago di Dex con gli agganci di capitolo. Per la verifica di consegna occorre lanciare questo stesso replay con il suo PCK adattato e le coordinate di ingresso dell’Oasis.

### Verifica del checkpoint 274ee56

Il replay touch è terminato con codice 0 in Godot 4.7.2 sulla scena dell’isola dell’editor. Parte da un salvataggio prima della foto al motel. Sale sul furgone, scende di proposito per verificare la pulizia del tentativo, risale senza duplicare gli agenti, completa il combattimento, arriva allo schianto, interagisce con il cartellone e ricarica. Il riavvio conserva lo stato della rapina con controlli attivi. Una volta neutralizzato l’agente, il giocatore può scendere prima dell’urto e seguirlo lungo la strada.

Progetto editor: `/workspace/Chapter-Van/project.godot`. Il percorso verificato si ferma allo sblocco della rapina. Il prossimo passaggio è applicare il diff da `e4bd595` al pacchetto Archipelago di Dex e ripetere `tests/chapter_one_van_replay.gd` con `--touch --retry --reload --motel=x,y,z` sull’Oasis di quel pacchetto, poi proseguire verso Pine Fuel. Il PCK 130 originale presente nel workspace non contiene quell’overlay.
