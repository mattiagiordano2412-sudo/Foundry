# Rapina al Mercato del Ponte
Il protagonista non rapina il negozio: sorprende un rapinatore e interviene. Il Mercato Coperto del Ponte, nella Hood, è la sede di prova; l'inventario dei candidati serve alle scene future.

## Scorciatoia nella build iOS di prova
Nel prologo: **Pausa → Rapina · Mercato del Ponte**. Nell’isola libera: **Admin → Rapina · Mercato del Ponte**. Entrambe portano davanti al mercato e avviano la scena senza sbloccare la storia. Nel prologo, **Salta il prologo** è una voce distinta e mantiene lo sblocco dell’isola al prossimo avvio.

## Come provarla
Apri `res://scenes/island/unhinged.tscn` in Godot con l'argomento utente `--story-robbery-preview`, parti all'ingresso del Mercato Coperto del Ponte e premi «Avvia prova» (G su tastiera). La scena parte subito dopo il punto narrativo dello schianto, che non è riprodotto nella demo. Entra: il rapinatore prende di mira il commesso, il testimone si abbassa. Con gli artigli rientrati, usa «Blocca» vicino al rapinatore. Poi premi rapidamente il pulsante (G su tastiera): sei pressioni distinte in 2,8 secondi. Tenere premuto non basta. Se perdi la presa, il rapinatore continua a scappare; altrimenti puoi anche affrontarlo con il sistema di combattimento. Il testimone alza il telefono in entrambi gli esiti. Il protagonista non incassa nulla.

Nel normale free roam la scena resta spenta. La sequenza dello schianto col furgone, quando implementata, deve chiamare `begin_robbery_after_van_crash()` sulla mappa. Il signal `resolved(lethal)` espone l'esito al capitolo successivo; il resto della storia resta da collegare.

## Reference
- [GTA V: gameplay al minimarket](https://www.youtube.com/watch?v=Crx0bZ7O9Sw): ritmo breve, reazione immediata e leggibilità del bancone.
- [GTA VI: An Extended Look, 11:45](https://www.youtube.com/watch?v=tJbzMqJGH4k&t=705s): più personaggi nel negozio con reazioni distinte. La prospettiva in Unhinged è invertita: il giocatore interviene.

## Test
`godot --headless --path . --script tests/shop_robbery_test.gd -- --island-mobile --empty`
