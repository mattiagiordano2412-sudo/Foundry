# Arrivo alle basi di Rod Swan e Duke

Base di partenza `cec840d3920b2364799c40671592b08b5e3caa6c`. Ramo `codex/chapter-one-base-arrival`. Primo checkpoint `a8578c002db842a862f3703bf6ad07bca6d01729`.

## Integrazione nel PCK 130

1. Copiare `scripts/story/chapter_one_base_arrival.gd`. Il modulo riceve il punto di interazione della porta, la direzione verso l'esterno e la fazione. Usa un piccolo scarto locale accanto alla porta. Sono mesh e testo 3D senza collisione.
2. Nel controller di Archipelago, passare al modulo la porta e l'orientamento già risolti dal ramo attivo. L'editor usa il punto a terra presso il +Z locale di `SwanServicesBase` o `DukeHoodBase`. Conservare il resolver e il punto di checkpoint della 130.
3. Nel solo percorso di arrivo alla base, istanziare il modulo entro 22 m e chiamare `install(entry, outward, faction)` dopo `add_child`. Accanto al contatto esistente, `face_contact(contact, player_position)` è la sola reazione al passaggio. Usare l'interazione della missione già disponibile e chiamare `set_engaged(true)` solo quando viene accettata. La spia dei Servizi diventa verde. Da Duke la lanterna si accende e oscilla l'insegna.
4. Chiamare `set_engaged(false)` se il giocatore si allontana durante la richiesta. Rimuovere il modulo e il contatto temporaneo all'uscita dal raggio, dopo il salvataggio riuscito di `COMPLETE` e quando un reset o una prova admin interrompe l'arrivo. Un caricamento di `COMPLETE` riparte in free roam. Mantenere l'ordine e il testo del dialogo già integrato e il suo salvataggio. Gli agganci dell'editor sono in `find_bases`, `advance_base`, `clear_base_arrival`, `on_world_respawn` ed `enter_debug_rehearsal`.

## Replay

Da un profilo di salvataggio isolato, usare `tests/chapter_one_base_arrival_test.gd` con `--swan` e `--duke` in directory `XDG_DATA_HOME` distinte. Dopo ciascun passaggio, rieseguire con la stessa directory e aggiungere `--reload`. In un progetto montato con le porte reali, aggiungere `--authored-only` per far fallire il test se il resolver non trova la porta. Il checkout editor usa la soglia del motel come punto di prova quando mancano gli ingressi. Dex può ripetere a mano il percorso sulla 130 partendo dal salvataggio di ciascuna fazione, avvicinandosi da entrambi i lati, uscendo durante l'interazione, poi riprovando e ricaricando dopo `COMPLETE`. Verificare anche la posizione laterale del segnale rispetto alla porta reale.
