# Ritmo del capitolo 1

Base esclusiva dell'overlay `a399d77bdb74729c29958927d4dcf4871a56118b`. Il checkpoint del rifugio aggiunge un modulo narrativo e una stanza giocabile alla facciata Oasis già installata. Conserva gli ID `TRAIN…COMPLETE` (0–10). I nuovi ID `MOTEL_ACCESS`, `MOTEL_REST` e `MOTEL_EXIT` sono 11–13. Un salvataggio in qualsiasi fase da `VAN` a `COMPLETE` salta il rifugio.

Per Focus, leggere `chapter.rest_focus_target()` solamente quando il sistema di Dex è attivo. `Vector3.INF` segnala che manca una destinazione. Il punto restituito non è un pin pubblico. Il modulo non crea né aggiorna una scia.

Il primo checkpoint contiene la finestra fisica e lo staging narrativo di equivoco e riposo. Restano da verificare su Archipelago la manovra alla finestra, gli ingombri esterni, l'occupazione del parcheggio e lo slot della SUV arancione. L'inseguimento e l'aggancio QTE appartengono al secondo blocco.

## Verifica del rifugio

`test-rest-slice.gd` usa il corpo, l'HUD e la collisione Oasis dell'overlay in una fixture editor. `test-rest-live.gd` parte dal piazzale reale con un salvataggio isolato, poi percorre la finestra in entrambi i sensi via touch. Il replay Linux è passato con i dati geometrici originali 130 e i sorgenti 131 montati come patch di QA. Verifica porta, finestra, letto, riposo, ritorno della camera e sblocco del furgone solo fuori. La sosta seleziona unicamente `short_4x4` con metadato `Nuova sosta · Porto` presso `(-1932.689, 1.725, -817.9855)`. Il test reale l'ha ritrovato a `(-1926.689, 1.515, -814.9855)`. Il riposizionamento richiede terreno sotto i quattro angoli e carrozzeria libera, prima di cambiare il registro della sosta.

Avviare il replay su un pack candidato già assemblato con `godot --headless --main-pack candidato.pck --script /percorso/test-rest-live.gd -- --island-mobile --empty` e un `XDG_DATA_HOME` vuoto. `--overlay=/percorso/patch.pck` serve soltanto all'harness Linux con PCK originale. Con il renderer attivo, `--capture-dir` salva i frame della camera di gioco. Il test non equivale a installazione o collaudo su iPhone.

## Inseguimento e riconoscimento

Il nuovo percorso usa `VAN_CHASE=14` dopo la finestra e `VAN_ESCAPE=15` dopo l'urto. I vecchi checkpoint 2–10 restano sul percorso originale. La ripartenza da 14 ricrea il tratto; quella da 15 ricrea il cartellone danneggiato davanti alla posizione di riparo. La rapina conserva il suo checkpoint originale di ingresso.

Per il componente QTE di Dex, collegare `chapter.ribalta_requested(seconds, swipes)` e aprire il proprio pannello. Chiamare `chapter.resolve_ribalta(success)` una sola volta. Il controller possiede la scadenza, blocca temporaneamente i comandi e invia `ribalta_closed` quando il pannello deve essere rimosso, inclusi reset e admin. L'adattatore deve sospendere gli input mentre il menu pausa è aperto. Senza adattatore, usa un pannello locale per il replay touch.

La curva laterale di impatto usa raycast verticali e una forma corrispondente all'ingombro del furgone con un passeggero. Il tratto può essere installato sul mondo Archipelago. L'arte del cartellone continua a usare `res://assets/prologue/joanne_memory.jpg`, come la foto, con la composizione già presente.

Il replay `test-chase-live.gd` è il passo successivo di QA con lo stesso comando del replay del rifugio. Il primo passaggio ha verificato l'introduzione dallo sbocco del motel, l'installazione della traiettoria laterale e l'accesso alla corsia. Restano da chiudere salto sul tetto, retry, urto e raccordo fino alla scelta. Il montaggio prevede due flash freddi sul marchio. Manca uno stacco che mostri immagini del prologo.
