# Revisione visiva di UNHINGED

Confronto fra le sei reference ambientali mostrate in chat, la concept map e le catture a quota giocatore eseguite nel renderer Compatibility di Godot. Le viste confrontano la composizione e la scala percepita. La geometria e i materiali sono quelli della scena giocabile.

| Zona | Evidenza nella reference | Correzione fatta dopo le ricatture | Differenza residua |
| --- | --- | --- | --- |
| [Porto](previews/island/01-porto.png) | Magazzino vicino a sinistra, strada in fuga, gru e prua a destra | Accostato il fronte del magazzino alla banchina, ristretto l’asse stradale, ruotata la nave e liberato l’imbocco laterale. Aggiunti cassoni, scaffali, silos e segnaletica a scala umana. | La nave occupa meno campo dalla strada. La [vista dal molo](previews/island/01b-nave.png) mostra la sua scala più da vicino. |
| [Foresta](previews/island/02-foresta.png) | Cartello e sentiero in primo piano, ponte obliquo, cascata contro una parete alta | Accorciato il ponte da 45 a 35 m, ridotto il cartello, rialzata e sfaccettata la parete. Aggiunte conifere su più quinte, massi e acqua animata. | Il ponte ha un impalcato più largo e la riva dietro il ponte è più aperta. |
| [Città ricca](previews/island/03-citta-ricca.png) | Facciata vicina a sinistra, corsia con auto, banca più bassa delle torri, fontana ciano ravvicinata a destra | Inserito il viale fra i due lati, arretrata l’auto che occludeva la fontana, ricostruite le vasche e variate le torri con podi, arretramenti e corone. | La fontana è più lontana dal punto di vista e le torri formano una skyline più bassa della concept map. |
| [Officine](previews/island/04-officine.png) | Graffiti vicini a sinistra, cancello aperto, furgone bianco vicino al capannone in fondo | Aggiunti graffiti originali, mattoni, fusti, finestre, recinzione e arredo di carico. Riposizionati il furgone e la vista perché fossero leggibili insieme al cortile. | Il piazzale ha meno oggetti di servizio e i dettagli della facciata sono semplificati. |
| [Spiaggia](previews/island/05-spiaggia.png) | Scale in primo piano, ombrelloni e acqua nella baia, promontorio ben visibile | Aggiunti balaustrata, fronde sagomate, spiaggia più profonda, promontorio con rocce sfaccettate e acqua bassa con schiuma. Spostata la palma che copriva il faro. La [passeggiata](previews/island/05b-passeggiata.png) mostra negozi, tende e parapetto. | La baia è più corta, e i negozi si leggono meglio dalla passeggiata che dalla scalinata. |
| [Aerodromo](previews/island/06-aerodromo.png) | Guardiola a sinistra, due hangar, torre e radar contro una collina | Accostata la guardiola al varco, aggiunti spessore e vetri agli hangar, arretrata la torre e rialzato il radar. Rimossa la chioma che copriva metà vista. | Il versante dietro gli hangar ha meno rilievo e vegetazione rispetto alla reference. |
| [Isola](previews/island/09-isola.png) | Porto a nord-ovest, nucleo urbano dominante, foresta e rilievi a est, borghi a sud | Estesi la baia, i gruppi di edifici e la vegetazione. Verificata la continuità del circuito e dei raccordi, inclusi i due sensi di accesso al porto. | La pianta è più compatta, con meno isolati e pendii più bassi a est. |

Le serie intermedie sono state eseguite dopo gli interventi sul terreno e dopo il riallestimento dei quartieri. Per ripetere le inquadrature di consegna con un display disponibile:

```bash
godot --path . --rendering-method gl_compatibility --audio-driver Dummy \
  --script tools/validation/review_unhinged.gd -- --capture /percorso/assoluto
```
