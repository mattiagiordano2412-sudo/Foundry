# Ritmo del capitolo 1

Base esclusiva dell'overlay `a399d77bdb74729c29958927d4dcf4871a56118b`. Il checkpoint del rifugio aggiunge un modulo narrativo e una stanza giocabile alla facciata Oasis già installata. Conserva gli ID `TRAIN…COMPLETE` (0–10). I nuovi ID `MOTEL_ACCESS`, `MOTEL_REST` e `MOTEL_EXIT` sono 11–13. Un salvataggio in qualsiasi fase da `VAN` a `COMPLETE` salta il rifugio.

Per Focus, leggere `chapter.rest_focus_target()` solamente quando il sistema di Dex è attivo. `Vector3.INF` segnala che manca una destinazione. Il punto restituito non è un pin pubblico. Il modulo non crea né aggiorna una scia.

Il primo checkpoint contiene la finestra fisica e lo staging narrativo di equivoco e riposo. Restano da verificare su Archipelago la manovra alla finestra, gli ingombri esterni, l'occupazione del parcheggio e lo slot della SUV arancione. L'inseguimento e l'aggancio QTE appartengono al secondo blocco.

## Verifica del rifugio

`test-rest-slice.gd` usa il corpo, l'HUD e la collisione Oasis dell'overlay in una fixture editor. `test-rest-live.gd` parte dal piazzale reale con un salvataggio isolato, poi percorre la finestra in entrambi i sensi via touch. Il replay Linux è passato con i dati geometrici originali 130 e i sorgenti 131 montati come patch di QA. Verifica porta, finestra, letto, riposo, ritorno della camera e sblocco del furgone solo fuori. La sosta seleziona unicamente `short_4x4` con metadato `Nuova sosta · Porto` presso `(-1932.689, 1.725, -817.9855)`. Il test reale l'ha ritrovato a `(-1926.689, 1.515, -814.9855)`. Il riposizionamento richiede terreno sotto i quattro angoli e carrozzeria libera, prima di cambiare il registro della sosta.

Avviare il replay su un pack candidato già assemblato con `godot --headless --main-pack candidato.pck --script /percorso/test-rest-live.gd -- --island-mobile --empty` e un `XDG_DATA_HOME` vuoto. `--overlay=/percorso/patch.pck` serve soltanto all'harness Linux con PCK originale. Con il renderer attivo, `--capture-dir` salva i frame della camera di gioco. Il test non equivale a installazione o collaudo su iPhone.
