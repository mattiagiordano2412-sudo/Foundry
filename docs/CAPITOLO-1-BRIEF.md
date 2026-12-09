# Brief persistenti del capitolo 1

Base editor `69748994214a346fd345f9a3e7ea85345bede883`. Il modulo `scripts/story/chapter_one_briefs.gd` produce solo il dettaglio della scheda HUD. La soglia di 180 m usa la distanza diretta già ricavabile tra giocatore e indicatore. Serve per scegliere quando suggerire un'auto. I brief non mostrano chilometraggi né calcolano la strada. Chi è già in auto riceve solo il richiamo all'indicatore.

## Agganci nel controller 131

Copiare il modulo in `res://scripts/story/` nell'overlay, aggiungere `const Briefs := preload("res://scripts/story/chapter_one_briefs.gd")` e sostituire solo il secondo argomento di `objective(...)` nei quattro punti verificati su `01b2646`.

| Dentro | Dettaglio da passare |
| --- | --- |
| `advance_crash`, scheda Il cartellone | `Briefs.crash(nearby, at.distance_to(saved_crash_mark), on_foot)` |
| `advance_robbery`, scheda di avvicinamento | `Briefs.robbery(close, at.distance_to(entrance), on_foot)` |
| `advance_return`, scheda Oasis Motel | `Briefs.motel_return(close, at.distance_to(motel), on_foot)` |
| `advance_base`, scheda della fazione | `Briefs.base(nearby, at.distance_to(pin_at), on_foot, offer_step >= 0)` |

I titoli restano quelli del controller. L'incontro installato seleziona Pine Fuel o Mercato del Ponte. La scelta salvata seleziona Base di Duke o Magazzino dei Servizi. Lasciare intatti gli argomenti del marker e del prompt, le zone d'interazione e i brief dell'incontro attivo e della prova admin. L'overlay 131 conserva i suoi agganci di salvataggio.

## Verifica

`tests/chapter_one_briefs_test.gd` misura i testi con `Cemento.BODY` a 15 px, i titoli con `Cemento.DISPLAY` a 16 px e la larghezza restituita dalla scheda HUD a 640×360. Il dettaglio più largo misura 232 px su 270,4. Tutti i dettagli rientrano in due righe.

Sul pacchetto Archipelago restano da ripetere la ripresa post-schianto, il viaggio sino a Pine Fuel e il primo tratto verso le due basi. Controllare il passaggio dal consiglio di prendere un'auto al solo indicatore mentre si guida, poi il dettaglio d'ingresso presso le soglie vere.
