# Densificazione di UNHINGED

La revisione parte dal ramo `codex/unhinged-island` al commit `5dcc1bd`. Il profilo dell’isola, il terreno fisico, le coordinate dei quartieri, le strade principali e i punti di parcheggio dei 15 veicoli sono quelli della build di partenza. I marciapiedi, gli accessi pedonali e i piazzali nuovi occupano gli spazi fra raccordi e lotti esistenti.

## Percorso

- **Piazza**. Dal punto di partenza percorri il marciapiede verso nord fino al viale della banca. La fontana si trova sul lato sud del viale, tra la banca e i negozi.
- **Vicolo**. Segui il raccordo ovest verso le Officine. Il passaggio tra il muro ONDA e i container conduce al cortile del furgone bianco.
- **Porto**. Entra dal varco a nord-ovest. La gru arancione è tra la banchina e le corsie di movimentazione. Il piazzale centrale permette l’inversione.
- **Hangar e radar**. Prendi il raccordo nord-sud a est del centro. L’accesso agli hangar si trova sul lato meridionale del piazzale. Il radome è sulla torre reticolare dietro le due arcate.
- **Ponte e cascata**. Dal raccordo centrale prendi il sentiero a est della base. Il ponte in legno attraversa la riva meridionale del bacino. Il sentiero continua sulla sponda orientale.
- **Spiaggia**. Sul circuito nord, segui l’indicazione del Lido e scendi per la scalinata centrale. Gli ombrelloni restano accessibili dalla sabbia.

La prima panoramica mostrava un vuoto continuo fra il centro e il raccordo degli hangar e un secondo fra le Officine e il Deposito Sud. La seconda ha guidato un passaggio aggiuntivo sui lotti occidentali, sul raccordo sud della base e lungo il margine di costa vicino al porto. Le fasce alberate riempiono le scarpate e i bordi fra zone costruite. Banchina, piazza, piazzali e spiaggia mantengono aree sgombre per il loro uso in gioco.

## Composizione a quota giocatore

Le sei immagini originali sono state confrontate con le catture nella build aggiornata dopo il primo controllo dall’alto.

| Scena | Intervento sulla composizione |
| --- | --- |
| Porto | La prua è stata riavvicinata alla gru. Il magazzino blu e i fusti marcano l’imbocco della banchina. |
| Piazza | La fontana inquadra il lato destro in primo piano. Vetrine, lampioni e fioriere accompagnano il percorso verso la banca. |
| Officine | Il passaggio conserva il muro con graffiti a sinistra e il furgone oltre il varco. Il taglio alberato chiude lo sfondo del piazzale. |
| Aerodromo | Il radome sale sopra il profilo dei due hangar, con l’altura e la guardiola a incorniciare il piazzale. |
| Bosco | Le rocce sulla riva e la schiuma sotto la cascata rendono leggibile il bacino dietro il ponte. |
| Lido | I due lati della discesa sono segnati da palme e fioriere, con la passeggiata a sinistra e il faro oltre la spiaggia. |

## Sorgenti e verifiche

- `scripts/island/infill.gd` definisce i lotti in metri. Le verifiche di ingombro leggono le collisioni preesistenti, i sentieri, le piazzole dei veicoli e gli assi stradali prima delle nuove collocazioni.
- `scripts/island/infill_models.gd` raggruppa le superfici per materiale e le istanze per settore di 52 m. Usa livelli di dettaglio per i gruppi importati, ingombri fisici per gli oggetti principali e una distanza ridotta per i dettagli fini nel profilo mobile.
- `tools/blender/build_unhinged_radar.py` ricrea il radome con pannelli, guarnizioni e collare. Il sorgente modificabile è in `tools/blender/sources/unhinged_radome.blend`.
- `tools/validation/review_unhinged.gd` riprende la scena reale. Usa `--six` per la serie principale e `--overview-only` per la panoramica di avanzamento.

```bash
godot --headless --path . --fixed-fps 60 --script tests/unhinged_map_test.gd
godot --headless --path . --resolution 844x390 --fixed-fps 60 --script tests/unhinged_map_test.gd -- --island-mobile
godot --path . --rendering-method gl_compatibility --audio-driver Dummy \
  --script tools/validation/review_unhinged.gd -- --capture /percorso/assoluto --six
```

La risoluzione e il profilo touch provati in Godot simulano l’uso mobile. Il framerate su iPhone va misurato su un dispositivo fisico.
